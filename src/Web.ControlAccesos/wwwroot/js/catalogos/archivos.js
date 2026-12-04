// Sección «Archivos y Google Drive» de la pantalla Catálogos (D-288): cuántos archivos hay en la base y en Drive, y botón para
// trasladar a Drive lo que sigue en la base. Solo la administración. Cada clic traslada hasta 20 archivos; se puede repetir.
(function () {
    'use strict';
    var raiz = document.getElementById('caf-catalogos');
    var cuerpo = document.getElementById('ar-filas');
    if (!raiz || !cuerpo) return;
    var urlResumen = raiz.getAttribute('data-url-ar-resumen'), urlTrasladar = raiz.getAttribute('data-url-ar-trasladar');
    var el = CAF.el, estado = document.getElementById('ar-estado'), boton = document.getElementById('ar-trasladar'), resultado = document.getElementById('ar-resultado');
    var ORIGEN = { ADJUNTO: 'Documentos adjuntos de las solicitudes', DOC_INGRESO: 'Documentos de ingreso (Vigilancia)' };

    function mb(b) { return b < 1048576 ? Math.max(1, Math.round(b / 1024)) + ' KB' : (b / 1048576).toFixed(1) + ' MB'; }

    function cargar() {
        return CAF.pedir(urlResumen).then(function (r) {
            if (!r.success) { CAF.aviso(r.message || 'No se pudo leer el resumen de archivos.', 'warn'); return; }
            estado.textContent = r.driveActivo
                ? 'Google Drive está activado: los archivos nuevos se guardan en Drive. Si Drive no responde, quedan en la base y se avisa.'
                : 'Google Drive no está activado en esta instalación: todos los archivos se guardan en la base de datos.';
            var pendientes = 0;
            cuerpo.textContent = '';
            (r.data || []).forEach(function (x) {
                pendientes += x.enBd;
                cuerpo.appendChild(el('tr', {}, [
                    el('td', { class: 'stk', text: ORIGEN[x.origen] || x.origen }),
                    el('td', { text: String(x.enBd) + (x.enBd ? ' (' + mb(x.bytesBd) + ')' : '') }),
                    el('td', { text: String(x.enDrive) })
                ]));
            });
            boton.hidden = !r.driveActivo;
            boton.disabled = pendientes === 0;
            boton.textContent = pendientes === 0 ? 'No hay archivos por trasladar' : 'Trasladar a Drive (' + pendientes + ' en la base)';
        });
    }

    boton.addEventListener('click', function () {
        boton.disabled = true; resultado.textContent = 'Trasladando… puede tardar unos segundos.';
        CAF.pedir(urlTrasladar, { method: 'POST', body: {} }).then(function (r) {
            if (!r.success) { resultado.textContent = r.message || 'No se pudo trasladar.'; CAF.aviso(resultado.textContent, 'warn'); return cargar(); }
            var t = r.trasladados + ' archivo(s) trasladado(s) a Drive' + (r.fallidos ? ', ' + r.fallidos + ' con error' : '') + '.';
            resultado.textContent = t + (r.errores && r.errores.length ? ' ' + r.errores.join(' ') : '');
            CAF.aviso(t, r.fallidos ? 'warn' : undefined);
            return cargar();
        });
    });

    cargar();
})();
