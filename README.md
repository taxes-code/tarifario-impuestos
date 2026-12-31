# Tarifario de Impuestos

Página con ingreso por contraseña. El contenido está cifrado en `contenido.enc`; en este repositorio no hay datos legibles.

| Archivo | Qué es |
|---|---|
| `index.html`, `acceso.css`, `acceso.js` | Pantalla de ingreso |
| `contenido.enc` | Tarifario cifrado (datos, diseño y código) |
| `preparar.ps1` | Cifra la carpeta `fuente`, o la recupera |

## Actualizar

1. Editar los archivos de la carpeta `fuente`:
   - `datos/paises/`: tablas de cada país
   - `datos/reglas/`: CIF, falsos DDP, estados y botón de pago
   - `datos/hs/`: HS Code por país
   - `datos/alertas.json`: alertas regulatorias
   - `app/`: diseño y código (las calculadoras están en `js/04-boton-pago.js`)
2. Ejecutar `pwsh -File preparar.ps1` y escribir la contraseña.
3. Subir **solo** `contenido.enc` (Add file → Upload files).

**No subir nunca la carpeta `fuente`**: tiene los datos sin cifrar.

## Recuperar la carpeta `fuente`

Descargar el repositorio y ejecutar `pwsh -File preparar.ps1 -Recuperar`.

## Cambiar la contraseña

Ejecutar `preparar.ps1` con la contraseña nueva y subir `contenido.enc`. Las versiones anteriores del historial se siguen abriendo con la contraseña vieja.
