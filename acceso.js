// Pide la clave, descifra contenido.enc en el navegador y muestra el tarifario.
// La clave no esta guardada en ningun archivo: si es incorrecta, el descifrado falla.
(() => {
  const ITERACIONES = 600000; // tiene que coincidir con preparar.ps1
  const SESION = 'tarifario-llave';
  const $ = id => document.getElementById(id);

  const contenido = fetch('contenido.enc', { cache: 'no-cache' }).then(r => {
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return r.arrayBuffer();
  });
  contenido.catch(() => {}); // el error se informa al intentar entrar

  async function derivar(clave, sal) {
    const base = await crypto.subtle.importKey('raw', new TextEncoder().encode(clave), 'PBKDF2', false, ['deriveBits']);
    return crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: sal, iterations: ITERACIONES }, base, 256);
  }

  async function descifrar(datos, bits) {
    const llave = await crypto.subtle.importKey('raw', bits, 'AES-GCM', false, ['decrypt']);
    // WebCrypto espera la etiqueta al final: datos + etiqueta
    const cifrado = new Uint8Array(datos.byteLength - 28);
    cifrado.set(new Uint8Array(datos, 44));
    cifrado.set(new Uint8Array(datos, 28, 16), cifrado.length - 16);
    const plano = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: new Uint8Array(datos, 16, 12) }, llave, cifrado);
    const flujo = new Blob([plano]).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Response(flujo).json();
  }

  function mostrar(archivos) {
    const estilos = document.createElement('style');
    estilos.textContent = archivos['app/estilos.css'];
    document.head.append(estilos);
    document.body.innerHTML = archivos['app/pagina.html'];
    const codigo = Object.keys(archivos).filter(k => k.startsWith('app/js/')).sort().map(k => archivos[k]).join('\n');
    new Function('ARCHIVOS', codigo)(archivos);
  }

  // La llave derivada se recuerda solo mientras la pestana siga abierta
  const guardar = bits => sessionStorage.setItem(SESION, btoa(String.fromCharCode(...new Uint8Array(bits))));
  const guardada = () => {
    const s = sessionStorage.getItem(SESION);
    return s && Uint8Array.from(atob(s), c => c.charCodeAt(0));
  };

  $('acceso').addEventListener('submit', async e => {
    e.preventDefault();
    $('aviso').textContent = '';
    $('entrar').disabled = true;
    let archivos;
    try {
      const datos = await contenido;
      const bits = await derivar($('clave').value, new Uint8Array(datos, 0, 16));
      archivos = await descifrar(datos, bits);
      guardar(bits);
    } catch (err) {
      const incorrecta = err.name === 'OperationError';
      $('aviso').textContent = incorrecta ? 'Contraseña incorrecta.' : 'No se pudo cargar el tarifario. Recargá la página.';
      $('entrar').disabled = false;
      $('clave').select();
      return;
    }
    mostrar(archivos);
  });

  (async () => {
    const bits = guardada();
    if (!bits) return;
    let archivos;
    try { archivos = await descifrar(await contenido, bits); }
    catch { sessionStorage.removeItem(SESION); return; } // cambio la clave o el contenido
    if ($('acceso')) mostrar(archivos);
  })();
})();
