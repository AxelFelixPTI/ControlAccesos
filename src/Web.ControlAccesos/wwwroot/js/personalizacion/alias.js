// D-282: pantalla «Alias de correo» (Personalización). Todo texto entra con textContent (CAF.el); nada de innerHTML.
(function () {
    'use strict';
    var el = CAF.el, filas = document.getElementById('al-filas'), lista = [];

    function cargar() {
        CAF.pedir('/AliasCorreo/Listar').then(function (r) {
            if (!r.success) { CAF.aviso(r.message || 'No se pudo cargar.', 'warn'); return; }
            lista = r.data || []; pintar();
        });
    }

    function pintar() {
        filas.textContent = '';
        if (!lista.length) { filas.appendChild(el('tr', {}, [el('td', { colspan: '3', class: 'vacio', text: 'Aún no tiene alias. Cree el primero con «+ Nuevo alias».' })])); return; }
        lista.forEach(function (a) {
            var correos = a.correos.split(';');
            filas.appendChild(el('tr', {}, [
                el('td', { class: 'stk' }, [el('b', { text: a.nombre })]),
                el('td', { title: a.correos, text: correos.slice(0, 3).join(', ') + (correos.length > 3 ? ' … (' + correos.length + ' correos)' : '') }),
                el('td', { class: 'acc' }, [
                    el('button', { type: 'button', class: 'btn', text: 'Editar', onclick: function () { formulario(a); } }),
                    el('button', { type: 'button', class: 'btn', text: 'Eliminar', onclick: function () { eliminar(a); } })
                ])
            ]));
        });
    }

    function formulario(a) {
        var nombre = el('input', { type: 'text', maxlength: '40', placeholder: 'Correos_Ventas', value: a ? a.nombre : '' });
        var correos = SOL.chipsCorreo(a ? a.correos : '', '/CorreosSolicitud/Sugerir', 'Escriba o pegue correos (separados por «;» o coma)');
        var aviso = el('p', { class: 'field-h' });
        var cuerpo = el('div', { class: 'stack' }, [
            SOL.campo('Nombre del alias', nombre, 'Letras, números, espacio, guion, guion bajo y punto (hasta 40).'),
            SOL.campo('Correos', correos, 'Hasta 100 correos. Puede pegar una lista completa.'),
            aviso
        ]);
        var m = CAF.modal(a ? 'Editar alias' : 'Nuevo alias', cuerpo, [
            { texto: 'Cancelar', onclick: function () { m.cerrar(); } },
            { texto: 'Guardar', tipo: 'primary', onclick: function () {
                CAF.pedir('/AliasCorreo/Guardar', { method: 'POST', body: { id: a ? a.id : 0, nombre: nombre.value, correos: correos.value } }).then(function (r) {
                    if (!r.success) { aviso.textContent = r.message || 'No se pudo guardar.'; return; }
                    m.cerrar(); CAF.aviso(r.message || 'Alias guardado.'); cargar();
                });
            } }
        ]);
    }

    function eliminar(a) {
        var m = CAF.modal('Eliminar alias', el('p', { text: '¿Eliminar el alias «' + a.nombre + '»? Las solicitudes ya enviadas no cambian.' }), [
            { texto: 'Cancelar', onclick: function () { m.cerrar(); } },
            { texto: 'Eliminar', tipo: 'primary', onclick: function () {
                CAF.pedir('/AliasCorreo/Eliminar', { method: 'POST', body: { id: a.id } }).then(function (r) {
                    m.cerrar(); CAF.aviso(r.message || 'Listo.', r.success ? undefined : 'warn'); cargar();
                });
            } }
        ]);
    }

    document.getElementById('al-nuevo').addEventListener('click', function () { formulario(null); });
    cargar();
})();
