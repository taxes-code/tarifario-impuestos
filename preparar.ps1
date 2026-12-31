<#
  Cifra la carpeta "fuente" en contenido.enc, o la recupera desde ahi.

    pwsh -File preparar.ps1              fuente/        -> contenido.enc
    pwsh -File preparar.ps1 -Recuperar   contenido.enc  -> fuente/

  Pide la clave al ejecutarse (o la toma de $env:TARIFARIO_CLAVE).
  La clave que se usa aca es la que se pide para entrar a la pagina.
  Requiere PowerShell 7.4 o superior.

  Formato de contenido.enc: sal (16) + iv (12) + etiqueta (16) + datos
  (AES-256-GCM, clave PBKDF2-SHA256, contenido JSON comprimido con gzip).
#>
param([switch]$Recuperar)
$ErrorActionPreference = 'Stop'

$Iteraciones = 600000   # tiene que coincidir con acceso.js
$fuente = Join-Path $PSScriptRoot 'fuente'
$salida = Join-Path $PSScriptRoot 'contenido.enc'
$utf8 = [Text.UTF8Encoding]::new($false)

$clave = $env:TARIFARIO_CLAVE
if (-not $clave) { $clave = Read-Host 'Clave' -MaskInput }
if (-not $clave) { throw 'Falta la clave.' }

function Get-Aes([byte[]]$sal) {
  $k = [Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2($clave, $sal, $Iteraciones, 'SHA256', 32)
  [Security.Cryptography.AesGcm]::new($k, 16)
}

if ($Recuperar) {
  if (Test-Path $fuente) { throw "Ya existe $fuente. Renombrala o movela antes de recuperar." }
  $b = [IO.File]::ReadAllBytes($salida)
  $plano = [byte[]]::new($b.Length - 44)
  (Get-Aes $b[0..15]).Decrypt([byte[]]$b[16..27], [byte[]]$b[44..($b.Length - 1)], [byte[]]$b[28..43], $plano)
  $gz = [IO.Compression.GZipStream]::new([IO.MemoryStream]::new($plano), [IO.Compression.CompressionMode]::Decompress)
  $doc = [Text.Json.JsonDocument]::Parse([IO.StreamReader]::new($gz, $utf8).ReadToEnd())
  foreach ($a in $doc.RootElement.EnumerateObject()) {
    $p = Join-Path $fuente $a.Name
    [void][IO.Directory]::CreateDirectory((Split-Path $p))
    [IO.File]::WriteAllText($p, $a.Value.GetString(), $utf8)
  }
  "Listo: se recupero la carpeta $fuente"
  return
}

$archivos = [Collections.Generic.SortedDictionary[string, string]]::new([StringComparer]::Ordinal)
foreach ($f in Get-ChildItem $fuente -Recurse -File) {
  $rel = [IO.Path]::GetRelativePath($fuente, $f.FullName).Replace('\', '/')
  $txt = [IO.File]::ReadAllText($f.FullName)
  if ($f.Extension -eq '.json') {
    try { [void][Text.Json.JsonDocument]::Parse($txt) }
    catch { throw "Error de formato en ${rel}: $($_.Exception.InnerException.Message)" }
  }
  $archivos[$rel] = $txt
}

$ms = [IO.MemoryStream]::new()
$gz = [IO.Compression.GZipStream]::new($ms, [IO.Compression.CompressionLevel]::SmallestSize)
$gz.Write([Text.Json.JsonSerializer]::SerializeToUtf8Bytes($archivos, $archivos.GetType()))
$gz.Dispose()
$plano = $ms.ToArray()

$sal = [Security.Cryptography.RandomNumberGenerator]::GetBytes(16)
$iv = [Security.Cryptography.RandomNumberGenerator]::GetBytes(12)
$tag = [byte[]]::new(16)
$cif = [byte[]]::new($plano.Length)
(Get-Aes $sal).Encrypt($iv, $plano, $cif, $tag)
[IO.File]::WriteAllBytes($salida, [byte[]]($sal + $iv + $tag + $cif))
"Listo: contenido.enc ($([math]::Round($cif.Length / 1KB)) KB, $($archivos.Count) archivos). Ahora subilo a GitHub."
