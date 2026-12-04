// Piezas compartidas de las pantallas de solicitudes: estados, formulario de datos de la visita, buscador de
// responsable, formulario de persona externa. Todo texto entra con textContent (CAF.el); nada de innerHTML.
var SOL = (function () {
    'use strict';
    var el = CAF.el;

    var ESTADOS = {
        PENDIENTE: ['Pendiente', 'c-pend'], OBSERVADA: ['Observada', 'c-obs'], APROBADA: ['Aprobada', 'c-ok'],
        APROBADA_PARCIAL: ['Aprobada parcial', 'c-par'], RECHAZADA: ['Rechazada', 'c-rec'], CANCELADA: ['Cancelada', 'c-can'], VENCIDA: ['Vencida', 'c-venc']
    };
    function chipEstado(e) { var x = ESTADOS[e] || [e, 'c-pend']; return el('span', { class: 'chip ' + x[1], text: x[0] }); }

    // D-251: una solicitud que nadie decidió a tiempo pasa a «Vencida» y muestra los días de atraso; una franja (contratista de varios días)
    // que ya empezó y sigue sin aprobar muestra una advertencia, porque aún puede decidirse pero ya perdió días.
    function plural(n, uno, varios) { return n + ' ' + (n === 1 ? uno : varios); }
    function chipAtraso(dias) { return dias > 0 ? el('span', { class: 'chip c-atraso', text: plural(dias, 'día', 'días') + ' de atraso', title: 'Días transcurridos desde el último día de la visita.' }) : null; }
    function chipFranja(dias) {
        return dias > 0 ? el('span', { class: 'chip c-franja', text: 'Franja en curso (sin aprobar)',
            title: 'Ya pasaron ' + plural(dias, 'día', 'días') + ' desde que empezó la franja y aún no se aprueba. Si la franja termina sin aprobarse, la solicitud vencerá.' }) : null;
    }
    // Estado + etiquetas de plazo, para la columna «Estado» de los listados
    function estadoNodo(s) {
        return el('div', {}, [el('div', { class: 'chips' }, [chipEstado(s.estado), s.estado === 'VENCIDA' ? chipAtraso(s.diasAtraso) : null, chipFranja(s.franjaSinAprobar)]), notaCorreo(s.correoEstado)]);
    }
    // D-254: nota pequeña con el resultado del último correo de la solicitud (solo dentro del sistema).
    // «ESTADO:A» = envío automático, «ESTADO:M» = reenvío manual. Si falló, invita a reenviarlo con el botón del correo.
    function notaCorreo(ce) {
        if (!ce) return null;
        var p = String(ce).split(':'), est = p[0], manual = p[1] === 'M';
        var m = est === 'ENVIADO' ? ['nc-ok', 'Correo enviado con éxito' + (manual ? ' (manual)' : ''), 'El último aviso por correo salió bien.']
              : est === 'ERROR' ? ['nc-err', manual ? 'Error en el reenvío del correo' : 'Error en el envío del correo', 'No se pudo enviar el correo (posible problema del servidor). Inténtelo de nuevo con el botón «Reenviar correo».']
              : ['nc-cola', 'Correo en cola', 'El correo está esperando su turno para salir.'];
        return el('div', { class: 'nota-correo ' + m[0], text: m[1], title: m[2] });
    }
    // Aviso largo para el detalle de la solicitud (solicitante y Coordinador)
    function avisoPlazo(s) {
        if (s.estado === 'VENCIDA') return el('div', { class: 'aviso a-warn', text: 'Esta solicitud venció: nadie la aprobó ni la rechazó a tiempo' + (s.diasAtraso > 0 ? ' (' + plural(s.diasAtraso, 'día', 'días') + ' de atraso)' : '')
            + '. Ya no se puede aprobar ni modificar; para volver a pedirla use «Reutilizar» con una fecha nueva.' });
        if (s.franjaSinAprobar > 0) return el('div', { class: 'aviso a-warn', text: 'Franja en curso sin aprobar: ya pasaron ' + plural(s.franjaSinAprobar, 'día', 'días')
            + ' desde que empezó y aún no se decide. Si la franja termina sin aprobarse, la solicitud vencerá.' });
        return null;
    }

    // Estado de una persona dentro de la solicitud: aprobación + lo que ocurrió en portería.
    function chipPersona(p) {
        var m = { PENDIENTE: ['Pendiente de aprobación', 'c-pend'], APROBADA: ['Autorizada', 'c-ok'], OBSERVADA: ['Observada', 'c-obs'], RECHAZADA: ['Rechazada', 'c-rec'], RETIRADA: ['Retirada', 'c-ret'] };
        var x = m[p.aprobacion] || [p.aprobacion, 'c-pend'];
        return el('span', { class: 'chip ' + x[1], text: x[0] });
    }
    function textoIngreso(estado) {
        return { DENTRO: 'Está dentro de la sede', SALIO: 'Ya salió', DENEGADA: 'Se le denegó el ingreso', NO_SE_PRESENTO: 'No se presentó' }[estado] || '';
    }

    function hoy() { var d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
    /* Horario de ingreso programado (lista): un día, «a – b» si los días son consecutivos, «a … b» si hay huecos (el detalle sale al pasar el mouse) */
    function diasDe(s) { return s.diasFechas ? String(s.diasFechas).split(',').filter(Boolean) : []; }
    function consecutivos(ds) {
        for (var k = 1; k < ds.length; k++) {
            var a = new Date(ds[k - 1] + 'T00:00:00'), b = new Date(ds[k] + 'T00:00:00');
            if (Math.round((b - a) / 86400000) !== 1) return false;
        }
        return true;
    }
    function fechaVisita(s) {
        var ds = diasDe(s);
        if (ds.length < 2) return fechaLarga(s.fecha);
        return fechaLarga(ds[0]) + (consecutivos(ds) ? ' – ' : ' … ') + fechaLarga(ds[ds.length - 1]);
    }
    function tituloDias(s) {
        var ds = diasDe(s);
        return ds.length < 2 ? '' : ds.length + ' días de trabajo: ' + ds.map(fechaLarga).join(', ');
    }
    /* Celda «Horario de ingreso programado»: fecha(s) + hora, y si hay varios días la nota «Revisar detalle» que abre el detalle */
    function celdaHorario(s, abrir, extra) {
        var multi = diasDe(s).length > 1;
        var nodos = [el('span', { text: fechaVisita(s) + ' · ' + s.hora, title: tituloDias(s) })];
        if (extra) nodos.push(extra);
        if (multi) nodos.push(el('div', {}, [el('button', { type: 'button', class: 'nota-correo nc-detalle', text: 'Revisar detalle', title: tituloDias(s), onclick: abrir })]));
        return el('td', {}, nodos);
    }
    function fechaLarga(f) { var p = String(f).split('-'); return p.length === 3 ? p[2] + '/' + p[1] + '/' + p[0] : f; }
    function campo(etiqueta, control, ayuda) { return el('label', { class: 'field' }, [el('span', { class: 'field-l', text: etiqueta }), control, ayuda ? el('span', { class: 'field-h', text: ayuda }) : null]); }
    // D-237: filas compactas. Cada campo se dimensiona según su dato: f-xs 120 px (placa), f-s 170 (fecha, hora), f-m 280 (listas), f-l ocupa lo que quede (textos).
    function fila(hijos) { return el('div', { class: 'fila' }, hijos); }
    function w(cls, nodo) { nodo.classList.add(cls); return nodo; }
    function texto(valor, max, ph) { var i = el('input', { type: 'text', maxlength: String(max), autocomplete: 'off', placeholder: ph || '' }); i.value = valor || ''; return i; }
    // D-286: campos de nombre/empresa/cliente en mayúsculas (se convierte al escribir sin mover el cursor; el servidor también las normaliza).
    function mayus(i) {
        i.style.textTransform = 'uppercase';
        i.addEventListener('input', function () {
            var a = i.selectionStart, b = i.selectionEnd, u = i.value.toUpperCase();
            if (u !== i.value) { i.value = u; try { i.setSelectionRange(a, b); } catch (e) { /* tipos sin selección */ } }
        });
        i.value = i.value.toUpperCase();
        return i;
    }
    function errores(r) {
        var det = (r.errors || []).map(function (e) { return e.message; }).filter(Boolean);
        return det.length ? det.join(' ') : (r.message || 'No se pudo completar la operación.');
    }

    var placaObl = true;   // D-239: parámetro PLACA_OBLIGATORIA, lo trae la lista de opciones
    // D-276: filas de detalle de una entrega (proveedor) o despacho. contacto = rótulo de la fila de contacto.
    var NOMBRE_TRANSPORTE = { SERVICIO_APP: 'Servicio por aplicación', PROPIO_CLIENTE: 'Propio del cliente', CONTRATADO: 'Contratado', OTRO: 'Otro' };
    function esEntrega(cod) { return cod === 'PROVEEDOR' || cod === 'DESPACHO'; }
    function filasEntrega(s, contacto) {
        var tel = (s.contactoTelefonos || '').split(';').filter(Boolean).join(', ');
        var cont = (s.contactoNombre || tel) ? [contacto, (s.contactoNombre || '—') + ' · ' + (tel || '—')] : [contacto, '—'];
        var emp = s.empresaTransportista ? s.empresaTransportista + (s.empresaTransportistaRuc ? ' (RUC ' + s.empresaTransportistaRuc + ')' : '') : '';
        if (s.tipoCodigo === 'DESPACHO') {
            var filas = [s.sinOf ? ['Despacho sin OF', s.descripcionDespacho || '—'] : ['N.º de OF', (s.numerosOf || []).join(', ') || '—']];
            if ((s.numerosOv || []).length) filas.push(['N.º de OV', s.numerosOv.join(', ')]);
            if ((s.numerosOrden || []).length) filas.push(['N.º de orden', s.numerosOrden.join(', ')]);
            filas.push(['Transporte', (NOMBRE_TRANSPORTE[s.transporte] || s.transporte || '—') + (emp ? ' · ' + emp : '')], ['Empresa(s) que despachan', s.empresaDestino || '—'], [contacto.replace('la entrega', 'el despacho').replace('de el', 'del'), cont[1]]);
            return filas;
        }
        return [['N.º de OC', (s.numerosOc || []).join(', ') || '—'], ['Transporte', emp || 'El mismo proveedor'], ['Empresa(s) receptora(s)', s.empresaDestino || '—'], cont];
    }

    function cargarOpciones(url) {
        return CAF.pedir(url).then(function (r) {
            if (!r.success) { CAF.aviso(r.message || 'No se pudieron cargar las listas.', 'warn'); return null; }
            if (r.data && typeof r.data.placaObligatoria === 'boolean') placaObl = r.data.placaObligatoria;
            return r.data;
        });
    }

    // ── Datos de la visita ───────────────────────────────────────────────────────────────────
    // Lista de sugerencias bajo un campo de texto. cargar(q) devuelve una promesa con [{t: texto, s: subtexto, v: valor}]; alElegir(v) recibe el valor.
    function sugerencias(input, minimo, cargar, alElegir) {
        var caja = el('div', { class: 'sug' }), temp = null, ult = '';
        caja.hidden = true;
        function ocultar() { caja.hidden = true; caja.textContent = ''; }
        input.addEventListener('input', function () {
            clearTimeout(temp);
            var q = input.value.trim();
            if (q.length < minimo) { ocultar(); return; }
            temp = setTimeout(function () {
                ult = q;
                cargar(q).then(function (items) {
                    if (q !== ult) return;
                    caja.textContent = '';
                    if (!items || !items.length) { caja.hidden = true; return; }
                    caja.hidden = false;
                    items.forEach(function (it) {
                        var b = el('button', { type: 'button' }, [el('span', { text: it.t })]);
                        if (it.s) b.appendChild(el('small', { class: 'sug-sub', text: ' ' + it.s }));
                        b.addEventListener('mousedown', function (e) { e.preventDefault(); ocultar(); alElegir(it.v); });
                        caja.appendChild(b);
                    });
                });
            }, 250);
        });
        input.addEventListener('blur', function () { setTimeout(ocultar, 150); });
        return caja;
    }

    // D-237: campo opcional compactado. Muestra un botón pequeño «+ …»; el campo aparece solo al pulsarlo y «Quitar» lo oculta y lo limpia.
    // Devuelve {nodo, abierto(), abrir()}. Si abierto = true (el campo ya trae valor) se muestra desplegado.
    function opcional(textoBoton, nodoCampo, abierto, limpiar) {
        var btn = el('button', { type: 'button', class: 'btn-mas', text: '+ ' + textoBoton, 'aria-expanded': 'false' });
        var quitar = el('button', { type: 'button', class: 'link opc-quitar', text: 'Quitar' });
        var cuerpo = el('div', { class: 'opc-cuerpo' }, [nodoCampo, quitar]);
        var abre = false;
        function poner(x) { abre = !!x; cuerpo.hidden = !abre; btn.hidden = abre; btn.setAttribute('aria-expanded', abre ? 'true' : 'false'); }
        btn.addEventListener('click', function () { poner(true); var f = cuerpo.querySelector('input,textarea,select'); if (f) f.focus(); });
        quitar.addEventListener('click', function () { if (limpiar) limpiar(); poner(false); });
        poner(abierto);
        return { nodo: el('div', { class: 'opc' }, [btn, cuerpo]), abierto: function () { return abre; }, abrir: function () { poner(true); } };
    }

    // D-237: lista de textos como etiquetas (teléfonos, números de OC). cfg: {norm(x) → texto normalizado o null si no vale, sep (RegExp), max, msg(x), inputmode}.
    // Enter, «;» o «,» agregan; la × quita. Expone .value («a;b», incluye lo escrito y no confirmado), lista(), confirmar() (true si no quedó nada inválido).
    function chipsTexto(valor, ph, cfg) {
        var lista = [];
        var caja = el('div', { class: 'chips-box' }), input = el('input', { type: 'text', autocomplete: 'off', placeholder: ph || '', inputmode: cfg.inputmode || 'text' });
        var aviso = el('p', { class: 'field-h' }), raiz = el('div', { class: 'sug-wrap' });
        function partir(t) { return String(t || '').split(cfg.sep).map(function (x) { return x.trim(); }).filter(Boolean); }
        function pintar() {
            caja.textContent = '';
            lista.forEach(function (c) {
                var x = el('button', { type: 'button', class: 'link', text: '×', 'aria-label': 'Quitar ' + c });
                x.addEventListener('click', function () { lista = lista.filter(function (y) { return y !== c; }); aviso.textContent = ''; pintar(); });
                caja.appendChild(el('span', { class: 'chip c-line' }, [el('span', { text: c }), x]));
            });
            caja.appendChild(input);
        }
        function agregar(t) {
            var malos = [];
            partir(t).forEach(function (x) {
                var n = cfg.norm(x);
                if (n === null) { aviso.textContent = cfg.msg(x); malos.push(x); return; }
                if (lista.indexOf(n) >= 0) { aviso.textContent = n + ' ya está en la lista.'; return; }
                if (lista.length >= cfg.max) { aviso.textContent = 'Máximo ' + cfg.max + ' en la lista.'; malos.push(x); return; }
                lista.push(n); aviso.textContent = '';
            });
            input.value = malos.join(' ');
            pintar();
            return malos.length === 0;
        }
        input.addEventListener('keydown', function (e) {
            if (e.key === 'Enter' || e.key === ';' || e.key === ',') { if (input.value.trim()) { e.preventDefault(); agregar(input.value); input.focus(); } else if (e.key === 'Enter') e.preventDefault(); }
            else if (e.key === 'Backspace' && !input.value && lista.length) { lista.pop(); pintar(); input.focus(); }
        });
        input.addEventListener('paste', function (e) { var t = (e.clipboardData || window.clipboardData).getData('text'); if (cfg.sep.test(t.trim())) { e.preventDefault(); agregar(t); input.focus(); } });
        input.addEventListener('blur', function () { setTimeout(function () { if (input.value.trim()) agregar(input.value); }, 200); });
        caja.addEventListener('click', function () { input.focus(); });
        raiz.appendChild(caja); raiz.appendChild(aviso);
        // Valor inicial (p. ej. al editar): lo que no cumple la regla queda escrito en el campo, con su aviso.
        agregar(valor);
        Object.defineProperty(raiz, 'value', {
            get: function () { var r = lista.slice(), t = input.value.trim(); if (t) r = r.concat(partir(t)); return r.join(';'); }
        });
        raiz.lista = function () { return lista.slice(); };
        raiz.confirmar = function () { return input.value.trim() ? agregar(input.value) : true; };
        return raiz;
    }

    // Reglas de las listas de D-237 (iguales a las de la base de datos).
    function normTelefono(x) { var d = x.replace(/\D/g, ''); return /^[0-9 +()-]+$/.test(x) && d.length >= 9 && d.length <= 15 ? d : null; }
    function normOc(x) { var o = x.toUpperCase().replace(/\s+/g, ''); return /^[A-Z0-9][-A-Z0-9\/.]{2,19}$/.test(o) ? o : null; }
    function chipsTelefonos(valor, ph) {
        return chipsTexto(valor, ph, { norm: normTelefono, sep: /[;,\n]+/, max: 5, inputmode: 'tel', msg: function (x) { return '«' + x + '» no es un celular válido: indique al menos 9 dígitos.'; } });
    }
    function chipsOc(valor, ph) {
        return chipsTexto(valor, ph, { norm: normOc, sep: /[;,\s]+/, max: 5, msg: function (x) { return '«' + x + '» no parece un número de OC (3 a 20 letras, números, guion, punto o barra).'; } });
    }

    // D-276: N.º de OF / OV / orden del despacho (misma regla de formato que la OC).
    function chipsDoc(valor, ph, nombre, max) {
        return chipsTexto(valor, ph, { norm: normOc, sep: /[;,\s]+/, max: max || 5, msg: function (x) { return '«' + x + '» no parece un número de ' + nombre + ' (3 a 20 letras, números, guion, punto o barra).'; } });
    }

    // D-217: lista de correos como etiquetas. Escriba 2 letras para ver usuarios y correos ya usados; Enter, «;» o «,» agregan;
    // la × quita uno. Sin repetidos. El nodo expone .value (texto «a; b») igual que un campo de texto.
    function chipsCorreo(valor, urlSug, ph) {
        var lista = [], RX = /^[^\s@;,]+@[^\s@;,]+\.[^\s@;,]+$/;
        var caja = el('div', { class: 'chips-box' }), input = el('input', { type: 'text', autocomplete: 'off', placeholder: ph || '' });
        var aviso = el('p', { class: 'field-h' }), raiz = el('div', { class: 'sug-wrap' });
        function partir(t) { return String(t || '').split(/[;,\s]+/).map(function (x) { return x.trim().toLowerCase(); }).filter(Boolean); }
        function pintar() {
            caja.textContent = '';
            lista.forEach(function (c) {
                var x = el('button', { type: 'button', class: 'link', text: '×', 'aria-label': 'Quitar ' + c });
                x.addEventListener('click', function () { lista = lista.filter(function (y) { return y !== c; }); aviso.textContent = ''; pintar(); });
                caja.appendChild(el('span', { class: 'chip c-line' }, [el('span', { text: c }), x]));
            });
            caja.appendChild(input);
        }
        function agregar(t) {
            var ok = true;
            partir(t).forEach(function (c) {
                if (!RX.test(c)) { aviso.textContent = '«' + c + '» no parece un correo válido.'; ok = false; return; }
                if (lista.indexOf(c) >= 0) { aviso.textContent = c + ' ya está en la lista.'; return; }
                lista.push(c); aviso.textContent = '';
            });
            if (ok) input.value = '';
            pintar();
            return ok;
        }
        input.addEventListener('keydown', function (e) {
            if (e.key === 'Enter' || e.key === ';' || e.key === ',') { if (input.value.trim()) { e.preventDefault(); agregar(input.value); input.focus(); } else if (e.key === 'Enter') e.preventDefault(); }
            else if (e.key === 'Backspace' && !input.value && lista.length) { lista.pop(); pintar(); input.focus(); }
        });
        input.addEventListener('paste', function (e) { var t = (e.clipboardData || window.clipboardData).getData('text'); if (/[;,\s]/.test(t.trim())) { e.preventDefault(); agregar(t); input.focus(); } });
        input.addEventListener('blur', function () { setTimeout(function () { if (input.value.trim()) agregar(input.value); }, 200); });
        caja.addEventListener('click', function () { input.focus(); });
        // D-282: los alias del usuario (listas de correos) se ofrecen primero; al elegir uno se agregan todos sus correos.
        var alias = null;
        function aliasPropios() {
            if (alias) return Promise.resolve(alias);
            return CAF.pedir('/AliasCorreo/Listar').then(function (r) { alias = r.success ? r.data : []; return alias; });
        }
        var sug = sugerencias(input, 2, function (q) {
            var qn = q.toLowerCase();
            return Promise.all([aliasPropios(), CAF.pedir(urlSug + '?q=' + encodeURIComponent(q))]).then(function (res) {
                var ali = res[0].filter(function (a) { return a.nombre.toLowerCase().indexOf(qn) >= 0; }).map(function (a) { return { t: '👥 ' + a.nombre, s: 'Alias · ' + a.cantidad + (a.cantidad === 1 ? ' correo' : ' correos'), v: a.correos }; });
                var r = res[1];
                return ali.concat(r.success ? r.data.filter(function (c) { return lista.indexOf(c.correo) < 0; }).map(function (c) { return { t: c.correo, s: c.nombre || 'usado antes', v: c.correo }; }) : []);
            });
        }, function (c) { agregar(c); input.focus(); });
        raiz.appendChild(caja); raiz.appendChild(sug); raiz.appendChild(aviso);
        lista = partir(valor).filter(function (c, i, a) { return RX.test(c) && a.indexOf(c) === i; });
        pintar();
        // Lo escrito y no confirmado se lee también (si no es un correo válido, la base lo rechaza con su mensaje).
        Object.defineProperty(raiz, 'value', {
            get: function () { var p = input.value.trim(); return lista.concat(p ? [p] : []).join('; '); },
            set: function (t) { lista = partir(t).filter(function (c, i, a) { return RX.test(c) && a.indexOf(c) === i; }); input.value = ''; pintar(); }
        });
        return raiz;
    }

    // ── Selector de días de la franja del contratista (D-227): rango consecutivo y/o días sueltos, combinables ──
    // Devuelve {nodo, dias(), horaDesde(), horaHasta(), poner(lista)}. La web expande todo a una lista explícita «AAAA-MM-DD».
    var DIAS_MAX = 92;
    function sumaDias(f, n) { var p = f.split('-'); var d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]) + n); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
    function nombreDia(f) { var p = f.split('-'); var d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])); return ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'][d.getDay()] + ' ' + p[2] + '/' + p[1]; }
    function textoHoras(d, h) {
        if (!d && !h) return 'sin horas indicadas';
        return [d ? 'ingreso aprox. ' + d : null, h ? 'salida aprox. ' + h : null].filter(Boolean).join(' · ');
    }
    // ini: lista de días «AAAA-MM-DD» ya elegidos. Se guardan como tramos (un rango o un día suelto) y cada tramo se quita de una vez.
    function selectorDias(ini, hd, hh) {
        var tramos = [];   // {f: ['AAAA-MM-DD', ...], t: texto}
        var corr = null;
        (ini || []).slice().sort().forEach(function (f) { if (corr && sumaDias(corr.f[corr.f.length - 1], 1) === f) corr.f.push(f); else if (!corr || corr.f[corr.f.length - 1] !== f) { corr = { f: [f] }; tramos.push(corr); } });
        tramos.forEach(function (t) { t.t = t.f.length === 1 ? nombreDia(t.f[0]) : 'Del ' + nombreDia(t.f[0]) + ' al ' + nombreDia(t.f[t.f.length - 1]) + ' (' + t.f.length + ' días)'; });
        // Filtros del rango (se cruzan): frecuencia × fines de semana. getDay: 0 dom ... 6 sáb
        var FRECUENCIAS = [['todos', 'Todos los días', null], ['lmv', 'Interdiario desde lunes (lun, mié, vie)', [1, 3, 5]], ['mjs', 'Interdiario desde martes (mar, jue, sáb)', [2, 4, 6]]];
        var FINES = [['incl', 'Incluidos', null], ['sin', 'Sin fines de semana', [1, 2, 3, 4, 5]], ['sab', 'Con sábados (sin domingos)', [1, 2, 3, 4, 5, 6]]];
        var frec = el('select'); FRECUENCIAS.forEach(function (p) { frec.appendChild(el('option', { value: p[0], text: p[1] })); });
        var fines = el('select'); FINES.forEach(function (p) { fines.appendChild(el('option', { value: p[0], text: p[1] })); });
        function diaSemana(f) { var p = f.split('-'); return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])).getDay(); }
        var desde = el('input', { type: 'date', min: hoy() }), hasta = el('input', { type: 'date', min: hoy() }), suelto = el('input', { type: 'date', min: hoy() });
        var horaD = el('input', { type: 'time' }), horaH = el('input', { type: 'time' }); horaD.value = hd || ''; horaH.value = hh || '';
        var msg = el('p', { class: 'field-h' }), lista = el('ul', { class: 'dias-lista' }), total = el('p', { class: 'field-h' }), quitarTodos = el('button', { type: 'button', class: 'btn btn-sm btn-danger-o', text: 'Quitar todos' });
        function expandir() {
            var set = {};
            tramos.forEach(function (t) { t.f.forEach(function (f) { set[f] = true; }); });
            return Object.keys(set).sort();
        }
        function pintar() {
            lista.textContent = '';
            tramos.slice().sort(function (x, y) { return x.f[0] < y.f[0] ? -1 : 1; }).forEach(function (t) {
                var x = el('button', { type: 'button', class: 'btn btn-sm', 'aria-label': 'Quitar este tramo', text: 'Quitar' });
                x.addEventListener('click', function () { tramos = tramos.filter(function (y) { return y !== t; }); msg.textContent = ''; pintar(); });
                lista.appendChild(el('li', {}, [el('span', { text: t.t }), x]));
            });
            if (!tramos.length) lista.appendChild(el('li', { class: 'field-h', text: 'Aún no agregó ningún día.' }));
            var nt = expandir().length;
            total.textContent = nt ? 'Total: ' + nt + (nt === 1 ? ' día' : ' días') : '';
            quitarTodos.hidden = tramos.length < 2;
        }
        function agregar(fechas, texto) {
            var antes = expandir().length;
            tramos.push({ f: fechas, t: texto });
            var despues = expandir().length;
            if (despues > DIAS_MAX) { tramos.pop(); msg.textContent = 'Máximo ' + DIAS_MAX + ' días por solicitud.'; return false; }
            if (despues === antes) { tramos.pop(); msg.textContent = 'Esos días ya estaban en la lista.'; return false; }
            msg.textContent = ''; pintar(); return true;
        }
        quitarTodos.addEventListener('click', function () { tramos = []; msg.textContent = ''; pintar(); });
        var bRango = el('button', { type: 'button', class: 'btn btn-sm', text: 'Agregar rango' }), bDia = el('button', { type: 'button', class: 'btn btn-sm', text: 'Agregar día' });
        bRango.addEventListener('click', function () {
            if (!desde.value || !hasta.value) { msg.textContent = 'Indique el primer y el último día del rango.'; return; }
            if (desde.value < hoy()) { msg.textContent = 'No se admiten días anteriores a hoy.'; return; }
            if (hasta.value < desde.value) { msg.textContent = 'El último día no puede ser anterior al primero.'; return; }
            var pf = FRECUENCIAS.filter(function (p) { return p[0] === frec.value; })[0], pw = FINES.filter(function (p) { return p[0] === fines.value; })[0], fs = [], f = desde.value;
            while (f <= hasta.value && fs.length <= 400) {
                var dw = diaSemana(f);
                if ((!pf[2] || pf[2].indexOf(dw) >= 0) && (!pw[2] || pw[2].indexOf(dw) >= 0)) fs.push(f);
                f = sumaDias(f, 1);
            }
            if (!fs.length) { msg.textContent = 'En ese rango no hay días con los filtros elegidos.'; return; }
            var filtros = [pf[2] ? pf[1].split(' (')[0] : null, pw[2] ? pw[1] : null].filter(Boolean).join(', ');
            var tx = 'Del ' + nombreDia(desde.value) + ' al ' + nombreDia(hasta.value) + (filtros ? ' · ' + filtros : '') + ' (' + fs.length + (fs.length === 1 ? ' día)' : ' días)');
            if (agregar(fs, tx)) { desde.value = ''; hasta.value = ''; frec.value = 'todos'; fines.value = 'incl'; }
        });
        bDia.addEventListener('click', function () {
            if (!suelto.value) { msg.textContent = 'Elija el día que desea agregar.'; return; }
            if (suelto.value < hoy()) { msg.textContent = 'No se admiten días anteriores a hoy.'; return; }
            if (agregar([suelto.value], nombreDia(suelto.value))) suelto.value = '';
        });
        pintar();
        var izq = el('div', { class: 'stack' }, [
            fila([w('f-s', campo('Rango: desde', desde)), w('f-s', campo('Rango: hasta', hasta))]),
            fila([w('f-s', campo('Frecuencia', frec)), w('f-s', campo('Fines de semana', fines))]),
            el('div', {}, [bRango]),
            fila([w('f-s', campo('Día suelto', suelto)), el('div', { class: 'fila-btn' }, [bDia])])]);
        var der = el('div', { class: 'field' }, [el('span', { class: 'field-l', text: 'Días autorizados *' }), lista, total, el('div', {}, [quitarTodos]), msg]);
        var nodo = el('div', { class: 'stack' }, [
            el('div', { class: 'dias-sel' }, [izq, der]),
            opcional('Indicar horas aproximadas de ingreso y salida', el('div', { class: 'stack' }, [fila([w('f-s', campo('Ingreso aprox.', horaD)), w('f-s', campo('Salida aprox.', horaH))]), el('span', { class: 'field-h', text: 'Es solo referencia para Vigilancia: no restringe el ingreso ni la salida. Se aplica a todos los días.' })]), !!(hd || hh), function () { horaD.value = ''; horaH.value = ''; }).nodo
        ]);
        return { nodo: nodo, dias: expandir, horaDesde: function () { return horaD.value; }, horaHasta: function () { return horaH.value; } };
    }

    // v: valores iniciales {fecha,hora,empresa,responsableId,responsable,motivoId,motivoDetalle,observaciones,zonasIds,copias,
    //    tipoId,sedeId,cochera,placa,areaDetalle,contactoNombre,contactoTelefonos,contactoCorreos}
    // modo: 'crear' (tipo y sede se eligen) | 'editar' (tipo y sede quedan fijos, solo se muestran).
    // El tipo de ingreso decide qué campos se muestran y cuáles se envían (Entrega H): los datos de un tipo no pasan al otro.
    function formDatos(op, urlResp, v, modo) {
        v = v || {};
        var editar = modo === 'editar';
        var CONTRATISTA = 'CONTRATISTA';

        // ── Tipo de ingreso y sede ──
        var usables = op.tipos.filter(function (t) { return t.usable; });
        var tipoSel = el('select');
        op.tipos.forEach(function (t) {
            var o = el('option', { value: String(t.id), text: t.texto + (t.usable ? '' : ' — ' + (t.leyenda || 'Próximamente')) });
            if (!t.usable) o.disabled = true;
            tipoSel.appendChild(o);
        });
        var tipoIni = op.tipos.filter(function (t) { return t.id === v.tipoId && (t.usable || editar); })[0] || usables[0];
        tipoSel.value = tipoIni ? String(tipoIni.id) : '';
        var tipoAyuda = el('span', { class: 'field-h' });
        var sedeSel = el('select');
        op.sedes.forEach(function (s) { sedeSel.appendChild(el('option', { value: String(s.id), text: s.texto })); });
        var sedeIni = op.sedes.filter(function (s) { return s.id === v.sedeId; })[0] || (editar ? { id: v.sedeId, texto: v.sede || '', cochera: !!v.cochera, zonas: [] } : op.sedes[0]);
        if (!op.sedes.some(function (s) { return s.id === sedeIni.id; })) { op.sedes.push(sedeIni); sedeSel.appendChild(el('option', { value: String(sedeIni.id), text: sedeIni.texto })); }
        sedeSel.value = String(sedeIni.id);
        if (editar) { tipoSel.disabled = true; sedeSel.disabled = true; }
        function tipoActual() { return op.tipos.filter(function (t) { return String(t.id) === tipoSel.value; })[0] || { id: 0, codigo: '', texto: '' }; }
        function sedeActual() { return op.sedes.filter(function (s) { return String(s.id) === sedeSel.value; })[0] || { id: 0, texto: '', cochera: false, zonas: [] }; }
        function esContratista() { return tipoActual().codigo === CONTRATISTA; }
        function esDespacho() { return tipoActual().codigo === 'DESPACHO'; }                       // D-276: salida de productos
        function esProveedor() { return tipoActual().codigo === 'PROVEEDOR' || esDespacho(); }     // «entrega»: comparte la ruta del proveedor

        // ── Campos comunes ──
        var fecha = el('input', { type: 'date', min: hoy() }); fecha.value = v.fecha || '';
        var hora = el('input', { type: 'time' }); hora.value = v.hora || '';
        // D-227: el contratista se solicita por días (franja). Al editar una solicitud que ya tiene días, se muestran y no se cambian.
        var diasFijos = editar && (v.dias || []).length > 0;
        var selDias = selectorDias(v.dias && !editar ? v.dias.map(function (d) { return d.fecha; }) : [], '', '');
        function usaDias() { return esContratista() && !diasFijos && !(editar && !(v.dias || []).length); }
        var empresa = mayus(texto(v.empresa, 250, ''));
        var motivo = el('select'); motivo.appendChild(el('option', { value: '', text: 'Elija el motivo' }));
        op.motivos.forEach(function (m) { motivo.appendChild(el('option', { value: String(m.id), text: m.texto })); });
        motivo.value = v.motivoId && op.motivos.some(function (m) { return m.id === v.motivoId; }) ? String(v.motivoId) : '';
        var detalle = mayus(texto(esContratista() ? '' : v.motivoDetalle, 250, 'Describa el motivo'));
        var detalleCampo = campo('Detalle del motivo *', detalle);
        var obs = el('textarea', { rows: '2', maxlength: '500', placeholder: 'Opcional. Se incluye en el correo que reciben Coordinación, Vigilancia y las personas en copia' }); obs.value = v.observaciones || '';
        var sugEmpresa = sugerencias(empresa, 2, function (q) {
            return CAF.pedir(urlResp.replace(/Responsables$/, 'Empresas') + '?q=' + encodeURIComponent(q)).then(function (r) {
                return r.success ? r.data.map(function (e) { return { t: e, v: e }; }) : [];
            });
        }, function (e) { empresa.value = e; });
        var urlCorreos = urlResp.replace(/Responsables$/, 'Correos');
        var copias = chipsCorreo(v.copias, urlCorreos, 'Escriba un correo o nombre y elija de la lista');

        function sincMotivo() {
            var m = op.motivos.filter(function (x) { return String(x.id) === motivo.value; })[0];
            detalleCampo.hidden = !(m && m.esOtro);
        }
        motivo.addEventListener('change', sincMotivo); sincMotivo();

        // ── Campos del contratista ──
        var actividades = el('textarea', { rows: '3', maxlength: '250', placeholder: 'Ej.: mantenimiento de aire acondicionado, cableado de red…' }); actividades.value = esContratista() ? (v.motivoDetalle || '') : '';
        var areaDetalle = mayus(texto(v.areaDetalle, 300, 'Opcional. Ej.: sala de servidores, segundo piso'));
        var cNombre = mayus(texto(v.contactoNombre, 200, 'Persona de contacto de la empresa contratista'));
        var cTel = texto(v.contactoTelefonos, 100, '999 111 222; 01 555 0000');
        var cCorreos = chipsCorreo(v.contactoCorreos, urlResp.replace(/Responsables$/, 'Correos'), 'contacto@contratista.com');

        // ── Proveedor de abastecimiento (D-223): empresa que recibe y responsable de la entrega (contacto). Los datos de cada
        //    transportista se piden en el paso «Personas». No tiene responsable de atención (lo define Almacén), zonas ni cochera. ──
        // D-236: una solicitud puede estar ligada a 1 a 4 empresas del grupo (casillas)
        var empresasSel = {};
        (v.empresasIds && v.empresasIds.length ? v.empresasIds : (v.empresaDestinoId ? [v.empresaDestinoId] : [])).forEach(function (i) { empresasSel[i] = true; });
        var grupo = el('div', { class: 'chk-fila' });
        (op.empresasGrupo || []).forEach(function (g) {
            var cb = el('input', { type: 'checkbox' }); cb.checked = !!empresasSel[g.id];
            cb.addEventListener('change', function () { if (cb.checked) empresasSel[g.id] = true; else delete empresasSel[g.id]; if (typeof sincTransporte === 'function' && esDespacho()) { sincTransporte(); sincSinOf(); } });
            grupo.appendChild(el('label', { class: 'chk' }, [cb, el('span', { text: g.texto })]));
        });
        function empresasElegidas() { return (op.empresasGrupo || []).filter(function (g) { return empresasSel[g.id]; }); }
        var pNombre = mayus(texto(v.contactoNombre, 200, 'Quién responde por esta entrega'));
        // D-237: teléfonos celulares como etiquetas (mínimo 1, cada uno de 9 dígitos o más), OC como etiquetas (mínimo 1), campos opcionales compactados.
        var pTel = chipsTelefonos(v.contactoTelefonos, 'Escriba un celular y pulse Enter');
        var ocChips = chipsOc((v.numerosOc || []).join(';'), 'Escriba la OC y pulse Enter');
        var horaFin = el('input', { type: 'time' }); horaFin.value = v.horaHasta || '';
        var opcFranja = opcional('Indicar franja horaria (informativa)', w('f-s', campo('Franja: hasta', horaFin)), !!v.horaHasta, function () { horaFin.value = ''; });
        // D-279: empresa de transporte = nombre + RUC, que van juntos (opcionales). Sugiere las ya registradas: al elegir una por nombre se completa el RUC,
        // y al escribir el comienzo de un RUC aparece su nombre. Solo letras en el nombre; el RUC solo admite dígitos.
        function empresaTransporte(nombreIni, rucIni) {
            var nom = mayus(texto(nombreIni, 200, 'Nombre o razón social')), ruc = texto(rucIni, 11, '11 dígitos');
            ruc.setAttribute('inputmode', 'numeric');
            var url = urlResp.replace(/Responsables$/, 'EmpresasTransporte');
            function buscar(q) { return CAF.pedir(url + '?q=' + encodeURIComponent(q)).then(function (r) { return r.success ? r.data : []; }); }
            function items(q) { return buscar(q).then(function (l) { return l.map(function (e) { return { t: e.nombre, s: 'RUC ' + e.ruc, v: e }; }); }); }
            function elegir(e) { nom.value = e.nombre; ruc.value = e.ruc; }
            var sugN = sugerencias(nom, 2, items, elegir);
            var sugR = sugerencias(ruc, 3, function (q) { return /^\d+$/.test(q) ? items(q) : Promise.resolve([]); }, elegir);
            ruc.addEventListener('input', function () { var l = ruc.value.replace(/\D/g, ''); if (l !== ruc.value) ruc.value = l; });
            return {
                nodo: fila([w('f-m', campo('Nombre de la empresa de transporte', el('div', { class: 'sug-wrap' }, [nom, sugN]), 'Escriba 2 letras para ver las ya registradas.')),
                            w('f-s', campo('RUC', el('div', { class: 'sug-wrap' }, [ruc, sugR]), 'Obligatorio si indica el nombre.'))]),
                nombre: function () { return nom.value.trim(); }, ruc: function () { return ruc.value.trim(); },
                validar: function () {
                    var n = nom.value.trim(), r = ruc.value.trim();
                    if (!n && !r) return '';
                    if (!n) return 'Indique el nombre de la empresa de transporte del RUC escrito.';
                    if (!/^\d{11}$/.test(r)) return 'Indique el RUC de la empresa de transporte (11 dígitos).';
                    return '';
                },
                limpiar: function () { nom.value = ''; ruc.value = ''; }
            };
        }
        var etP = empresaTransporte(v.empresaTransportista, v.empresaTransportistaRuc);
        var opcTransp = opcional('Añadir empresa transportista', etP.nodo, !!(v.empresaTransportista || v.empresaTransportistaRuc), etP.limpiar);
        // D-276/D-279: despacho = OF (o, sin OF, una descripción), OV y orden retráctiles, y transporte según lo que permitan las empresas
        var ofChips = chipsDoc((v.numerosOf || []).join(';'), 'Escriba la OF y pulse Enter', 'OF');
        var ovChips = chipsDoc((v.numerosOv || []).join(';'), 'Escriba la OV y pulse Enter', 'OV');
        var ordChips = chipsDoc((v.numerosOrden || []).join(';'), 'Escriba la orden y pulse Enter', 'orden');
        var opcOrd = opcional('Añadir N.º de orden', campo('N.º de orden', ordChips, 'Enter agrega; hasta 5.'), (v.numerosOrden || []).length > 0, null);
        var sinOf = el('input', { type: 'checkbox' }); sinOf.checked = !!v.sinOf;
        var sinOfNodo = el('label', { class: 'chk' }, [sinOf, el('span', { text: 'Despacho sin OF' })]);
        var descSinOf = mayus(texto(v.descripcionDespacho, 300, 'Qué se despacha (ej.: muestras para feria)'));
        // D-286: al menos una OF o una OV; «sin OF» solo si todas las empresas marcadas lo permiten (parámetro DESPACHO_SIN_OF:<empresa>)
        var ofCampo = w('f-m', campo('N.º de OF', ofChips, 'Enter agrega; hasta 5. Indique al menos una OF o una OV.'));
        var ovCampo = w('f-m', campo('N.º de OV', ovChips, 'Enter agrega; hasta 5.'));
        var descCampo = w('f-m', campo('Descripción del despacho *', descSinOf, 'Como no hay OF, indique qué se despacha.'));
        function sinOfPermitido() {
            var cfg = op.despachoConfig || [], ids = empresasElegidas().map(function (g) { return g.id; });
            return ids.length > 0 && ids.every(function (id) { var c = cfg.filter(function (x) { return x.empresaId === id; })[0]; return !!(c && c.sinOf); });
        }
        function sincSinOf() {
            var ok = sinOfPermitido();
            if (!ok) sinOf.checked = false;
            sinOfNodo.hidden = !ok; ofCampo.hidden = sinOf.checked; descCampo.hidden = !sinOf.checked;
        }
        sinOf.addEventListener('change', sincSinOf); sincSinOf();
        var NOMBRE_TRANSP = { SERVICIO_APP: 'Servicio de transporte por aplicación', PROPIO_CLIENTE: 'Transporte propio de cliente', CONTRATADO: 'Transporte contratado', OTRO: 'Otro (indicar cuál)' };
        var ORDEN_TRANSP = ['SERVICIO_APP', 'PROPIO_CLIENTE', 'CONTRATADO', 'OTRO'], REALES_TRANSP = ['SERVICIO_APP', 'PROPIO_CLIENTE', 'CONTRATADO'];
        var transpSel = el('select');
        var servicioApp = el('input', { type: 'text', readonly: 'readonly', tabindex: '-1' }); servicioApp.value = op.servicioAppNombre || 'Cabify';
        var servicioCampo = w('f-s', campo('Servicio', servicioApp));
        // D-286: «Otro» pide un detalle libre (se guarda junto a la empresa de transporte)
        var otroTransp = mayus(texto(v.transporte === 'OTRO' ? v.empresaTransportista : '', 200, 'Indique qué transporte se usará'));
        var otroCampo = w('f-m', campo('Detalle del transporte *', otroTransp));
        var etD = empresaTransporte(v.empresaTransportista, v.empresaTransportistaRuc);
        var opcEtD = opcional('Indicar empresa de transporte', etD.nodo, !!(v.empresaTransportista || v.empresaTransportistaRuc), etD.limpiar);
        // Transportes que permiten TODAS las empresas marcadas; si ninguno es común, todos los que permite alguna (el solicitante elige).
        // «Otro» no entra en el cálculo de transportes en común (si no, sería siempre el único común); se agrega al final si TODAS lo permiten.
        function transportesPermitidos() {
            var cfg = op.despachoConfig || [], ids = empresasElegidas().map(function (g) { return g.id; });
            var inter = null, union = {}, otroTodas = ids.length > 0;
            ids.forEach(function (id) {
                var c = cfg.filter(function (x) { return x.empresaId === id; })[0]; var t = c ? c.transportes : ORDEN_TRANSP;
                var reales = t.filter(function (x) { return REALES_TRANSP.indexOf(x) >= 0; });
                reales.forEach(function (x) { union[x] = true; });
                inter = inter === null ? reales.slice() : inter.filter(function (x) { return reales.indexOf(x) >= 0; });
                if (t.indexOf('OTRO') < 0) otroTodas = false;
            });
            var lista = (inter && inter.length) ? inter : REALES_TRANSP.filter(function (x) { return union[x]; });
            lista = REALES_TRANSP.filter(function (x) { return lista.indexOf(x) >= 0; });
            if (otroTodas) lista.push('OTRO');
            return { lista: lista, pred: (cfg.filter(function (x) { return ids.length && x.empresaId === ids[0]; })[0] || {}).predeterminado || '' };
        }
        var transpPrevio = v.transporte || '';
        function sincVisTransporte() { servicioCampo.hidden = transpSel.value !== 'SERVICIO_APP'; opcEtD.nodo.hidden = transpSel.value !== 'CONTRATADO'; otroCampo.hidden = transpSel.value !== 'OTRO'; }
        function sincTransporte() {
            var t = transportesPermitidos(), actual = transpSel.value || transpPrevio;
            transpSel.textContent = '';
            t.lista.forEach(function (c) { transpSel.appendChild(el('option', { value: c, text: NOMBRE_TRANSP[c] || c })); });
            transpSel.value = t.lista.indexOf(actual) >= 0 ? actual : (t.lista.indexOf(t.pred) >= 0 ? t.pred : (t.lista[0] || ''));
            transpSel.disabled = t.lista.length <= 1;
            sincVisTransporte();
        }
        transpSel.addEventListener('change', function () { transpPrevio = transpSel.value; sincVisTransporte(); });
        var pCorreo = chipsCorreo(v.contactoCorreos, urlCorreos, 'responsable@empresa.com');
        var opcCorreo = opcional('Añadir correo del responsable', campo('Correo del responsable', pCorreo, 'Solo es un dato de contacto: no recibe los avisos.'), !!(v.contactoCorreos && String(v.contactoCorreos).trim()), function () { pCorreo = chipsCorreo('', urlCorreos, 'responsable@empresa.com'); opcCorreo.nodo.querySelector('.opc-cuerpo').replaceChild(campo('Correo del responsable', pCorreo, 'Solo es un dato de contacto: no recibe los avisos.'), opcCorreo.nodo.querySelector('.opc-cuerpo').firstChild); });
        // D-279: el responsable de contacto es opcional; si se registra, se exigen al menos su nombre y un teléfono.
        var opcContacto = opcional('Añadir responsable de contacto', el('div', { class: 'stack' }, [
            el('p', { class: 'field-h', text: 'Persona a quien llamarán Vigilancia, Almacén o Coordinación. No tiene que ser el conductor.' }),
            fila([w('f-l', campo('Nombre completo del responsable *', pNombre)), w('f-m', campo('Teléfono celular *', pTel, 'Mínimo 9 dígitos. Enter agrega; hasta 5.'))]),
            opcCorreo.nodo]),
            !!(v.contactoNombre || v.contactoTelefonos || v.contactoCorreos), function () { pNombre.value = ''; });

        // ── Cochera ──
        var cochera = el('select', {}, [el('option', { value: 'N', text: 'No' }), el('option', { value: 'Y', text: 'Sí' })]);
        cochera.value = v.cochera ? 'Y' : 'N';
        var placa = texto(v.placa, 8, 'Ej.: ABC123'); placa.style.textTransform = 'uppercase';
        var placaCampo = campo('Placa del vehículo *', placa, 'De 5 a 8 letras o números.');
        var cocheraBloque = fila([w('f-s', campo('¿Requiere cochera?', cochera)), w('f-s', placaCampo)]);
        function sincCochera() { placaCampo.hidden = cochera.value !== 'Y'; }
        cochera.addEventListener('change', sincCochera); sincCochera();

        // ── Responsable de atención: se busca desde 2 letras ──
        var resp = { id: v.responsableId || 0, nombre: v.responsable || '' };
        var caja = el('div'), busca = texto('', 80, 'Escriba 2 letras del nombre'), sug = el('div', { class: 'sug' }), temp = null;
        sug.hidden = true;
        function pintarResp() {
            caja.textContent = '';
            if (resp.id) {
                caja.appendChild(el('div', { class: 'sel-box' }, [el('span', { text: resp.nombre }),
                    el('button', { type: 'button', class: 'btn btn-sm', text: 'Cambiar', onclick: function () { resp = { id: 0, nombre: '' }; pintarResp(); } })]));
            } else { caja.appendChild(busca); caja.appendChild(sug); }
        }
        busca.addEventListener('input', function () {
            clearTimeout(temp);
            var q = busca.value.trim();
            if (q.length < 2) { sug.hidden = true; return; }
            temp = setTimeout(function () {
                CAF.pedir(urlResp + '?q=' + encodeURIComponent(q)).then(function (r) {
                    sug.textContent = ''; sug.hidden = false;
                    if (!r.success || !r.data.length) { sug.appendChild(el('p', { class: 'vacio', text: 'Nadie coincide. Si no aparece, pida que lo agreguen en Personal.' })); return; }
                    r.data.forEach(function (p) {
                        sug.appendChild(el('button', { type: 'button', text: p.nombre + (p.area ? ' — ' + p.area : ''), onclick: function () { resp = { id: p.id, nombre: p.nombre }; pintarResp(); } }));
                    });
                });
            }, 250);
        });
        pintarResp();

        // ── Zonas (dependen de la sede) ──
        var zonasSel = {}; (v.zonasIds || []).forEach(function (id) { zonasSel[id] = true; });
        var aviso = el('div', { class: 'aviso a-warn' }); aviso.hidden = true;
        var zonasLegend = el('legend');
        var zonasNodo = el('fieldset', { class: 'zonas' }, [zonasLegend]);
        function sincZonas() {
            var sctr = false, epp = false;
            sedeActual().zonas.forEach(function (z) { if (zonasSel[z.id]) { sctr = sctr || z.sctr; epp = epp || z.epp; } });
            aviso.hidden = !(sctr || epp);
            aviso.textContent = (sctr || epp) ? 'Para estas zonas Vigilancia verificará ' + [sctr ? 'el SCTR' : '', epp ? 'el uso de EPP' : ''].filter(Boolean).join(' y ') + ' al ingreso.' : '';
        }
        function pintarZonas() {
            while (zonasNodo.childNodes.length > 1) zonasNodo.removeChild(zonasNodo.lastChild);
            zonasLegend.textContent = esContratista() ? 'Área donde se ejecutará el trabajo *' : 'Zonas que visitarán *';
            var zs = sedeActual().zonas;
            Object.keys(zonasSel).forEach(function (k) { if (!zs.some(function (z) { return String(z.id) === k; })) delete zonasSel[k]; });
            zs.forEach(function (z) {
                var chk = el('input', { type: 'checkbox' }); chk.checked = !!zonasSel[z.id];
                var fila = el('label', { class: 'zona' + (chk.checked ? ' on' : '') }, [chk, el('span', { text: z.texto })]);
                chk.addEventListener('change', function () { zonasSel[z.id] = chk.checked; fila.classList.toggle('on', chk.checked); sincZonas(); });
                zonasNodo.appendChild(fila);
            });
            if (!zs.length) zonasNodo.appendChild(el('p', { class: 'vacio', text: 'Esta sede no tiene zonas configuradas. Pida al administrador que las agregue en Catálogos.' }));
            sincZonas();
        }

        // D-237: opcionales del contratista compactados
        var opcArea = opcional('Añadir detalle del área', campo('Detalle del área', areaDetalle), !!(v.areaDetalle && String(v.areaDetalle).trim()), function () { areaDetalle.value = ''; });
        var OBS_PH = obs.placeholder;

        // ── Diseño según el tipo ──
        var nodo = el('div', { class: 'stack form-c' });
        function armar() {
            var c = esContratista(), t = tipoActual();
            tipoAyuda.textContent = editar ? 'El tipo de ingreso y la sede no se pueden cambiar. Si se equivocó, cancele y cree otra solicitud.' : '';
            nodo.textContent = '';
            var filaTop = fila([w('f-m', campo('Tipo de ingreso *', tipoSel, editar ? null : (t.codigo ? null : 'Elija el tipo de ingreso.'))), w('f-m', campo('Sede *', sedeSel))]);
            nodo.appendChild(filaTop);
            if (editar) nodo.appendChild(tipoAyuda);
            if (c && diasFijos) {
                var hd = textoHoras(v.dias[0].desde, v.dias[0].hasta);
                nodo.appendChild(el('div', { class: 'field' }, [el('span', { class: 'field-l', text: 'Días autorizados' }),
                    el('p', { text: v.dias.map(function (x) { return nombreDia(x.fecha); }).join(', ') + ' · ' + hd }),
                    el('span', { class: 'field-h', text: 'Los días no se cambian. Si se equivocó, cancele la solicitud y cree otra.' })]));
            } else if (usaDias()) {
                nodo.appendChild(selDias.nodo);
            } else {
                // Fecha y hora suben a la fila de arriba si caben; si no, la fila se parte sola según el ancho de la pantalla.
                [w('f-s', campo(c ? 'Fecha del servicio *' : esProveedor() ? 'Fecha de la entrega *' : 'Fecha de la visita *', fecha)), w('f-s', campo(c ? 'Hora prevista del servicio *' : esProveedor() ? 'Hora de entrega prevista *' : 'Hora prevista *', hora))].concat(esProveedor() ? [w('alin', opcFranja.nodo)] : []).forEach(function (x) { filaTop.appendChild(x); });
            }
            var prov = esProveedor(), desp = esDespacho();
            obs.placeholder = desp ? 'Ej.: 12 equipos, requiere montacargas' : prov ? 'Ej.: carga 1.671 TN, requiere montacargas' : OBS_PH;
            empresa.placeholder = c ? 'Nombre de la empresa contratista' : desp ? 'Cliente o destino del despacho' : prov ? 'Empresa proveedora que realiza la entrega' : 'Empresa o procedencia de los visitantes';
            var campoEmpresa = w('f-l', campo(c ? 'Empresa contratista *' : desp ? 'Cliente *' : prov ? 'Empresa proveedora *' : 'Empresa o procedencia *', el('div', { class: 'sug-wrap' }, [empresa, sugEmpresa])));
            if (desp) {
                nodo.appendChild(fila([campoEmpresa, w('alin', sinOfNodo)]));
                nodo.appendChild(fila([ofCampo, ovCampo, descCampo]));
                nodo.appendChild(opcOrd.nodo);
            }
            else if (prov) { nodo.appendChild(fila([w('f-m', campo('N.º de OC de la entrega *', ocChips, 'Enter agrega; hasta 5.')), campoEmpresa])); nodo.appendChild(opcTransp.nodo); }
            else nodo.appendChild(fila([campoEmpresa]));
            if (esProveedor()) {
                nodo.appendChild(campo(desp ? 'Empresa(s) que despachan *' : 'Empresa(s) receptora(s) de la entrega (Cliente(s)) *', grupo, 'Marque una o varias (hasta 4).'));
                if (desp) { sincTransporte(); nodo.appendChild(fila([w('f-m', campo('Transporte *', transpSel, 'Si las empresas marcadas no coinciden, elija entre todos los posibles.')), servicioCampo])); nodo.appendChild(otroCampo); nodo.appendChild(opcEtD.nodo); sincSinOf(); sincVisTransporte(); }
                nodo.appendChild(opcContacto.nodo);
                nodo.appendChild(el('hr', { class: 'sep' }));
                nodo.appendChild(campo('Correos en copia (opcional)', copias, 'Reciben copia de los avisos de la solicitud.'));
                nodo.appendChild(campo('Detalles adicionales para el correo (opcional)', obs));
                return;
            }
            // D-268: el contratista también lo pide siempre (antes iba escondido tras «Indicar responsable»); su nombre es «Responsable designado del área usuaria»
            nodo.appendChild(fila([w('f-l', el('div', { class: 'field' }, [el('span', { class: 'field-l', text: c ? 'Responsable designado del área usuaria *' : 'Responsable de atención *' }),
                caja, c ? el('span', { class: 'field-h', text: 'Persona del área que recibe el servicio y responde por la visita del contratista.' }) : null]))]));
            if (c) {
                nodo.appendChild(campo('Actividad(es) a realizar *', actividades));
                nodo.appendChild(zonasNodo); nodo.appendChild(aviso);
                nodo.appendChild(opcArea.nodo);
                nodo.appendChild(el('h4', { text: 'Contacto de la empresa contratista' }));
                nodo.appendChild(fila([w('f-l', campo('Nombre del contacto *', cNombre)), w('f-m', campo('Teléfonos *', cTel, 'Varios, separados por «;».')), w('f-l', campo('Correos (opcional)', cCorreos, 'Solo es un dato de contacto: no recibe los avisos.'))]));
            } else {
                nodo.appendChild(fila([w('f-m', campo('Motivo de la visita *', motivo)), w('f-l', detalleCampo)]));
                nodo.appendChild(zonasNodo); nodo.appendChild(aviso);
            }
            if (sedeActual().cochera) nodo.appendChild(cocheraBloque);
            nodo.appendChild(campo('Detalles adicionales (opcional)', obs));
            nodo.appendChild(campo('Correos en copia (opcional)', copias, 'Reciben copia de los avisos de la solicitud (nueva, decisiones, cancelación). Escriba 2 letras para ver usuarios y correos usados antes; Enter agrega un correo y la × lo quita.'));
            pintarZonas();
        }
        tipoSel.addEventListener('change', armar);
        sedeSel.addEventListener('change', armar);
        armar();

        function leer() {
            var c = esContratista(), p = esProveedor(), conCochera = !p && sedeActual().cochera && cochera.value === 'Y';
            return {
                tipoId: Number(tipoSel.value) || 0, tipoCodigo: tipoActual().codigo, tipoTexto: tipoActual().texto, sedeId: Number(sedeSel.value) || 0, sedeTexto: sedeActual().texto,
                fecha: usaDias() ? (selDias.dias()[0] || '') : diasFijos ? v.fecha : fecha.value, hora: usaDias() ? '00:00' : diasFijos ? v.hora : hora.value,
                dias: usaDias() ? selDias.dias() : [], horaDesde: usaDias() ? selDias.horaDesde() : '', horaHasta: usaDias() ? selDias.horaHasta() : p && opcFranja.abierto() ? horaFin.value : '',
                numerosOc: p && !esDespacho() ? ocChips.lista() : null, sinOf: esDespacho() && sinOf.checked, descripcionDespacho: esDespacho() && sinOf.checked ? descSinOf.value : '',
                numerosOf: esDespacho() ? (sinOf.checked ? [] : ofChips.lista()) : null, numerosOv: esDespacho() ? ovChips.lista() : [], numerosOrden: esDespacho() && opcOrd.abierto() ? ordChips.lista() : [],
                transporte: esDespacho() ? transpSel.value : '',
                empresaTransportista: esDespacho() ? (transpSel.value === 'CONTRATADO' && opcEtD.abierto() ? etD.nombre() : transpSel.value === 'OTRO' ? otroTransp.value : '') : p && opcTransp.abierto() ? etP.nombre() : '',
                empresaTransportistaRuc: esDespacho() ? (transpSel.value === 'CONTRATADO' && opcEtD.abierto() ? etD.ruc() : '') : p && opcTransp.abierto() ? etP.ruc() : '',
                empresa: empresa.value, responsableId: resp.id, responsable: resp.nombre,
                motivoId: c || p ? null : (motivo.value ? Number(motivo.value) : null),
                motivoDetalle: p ? '' : c ? actividades.value : detalle.value, observaciones: obs.value,
                zonasIds: p ? [] : sedeActual().zonas.filter(function (z) { return zonasSel[z.id]; }).map(function (z) { return z.id; }), copias: copias.value,
                empresaDestinoId: p && empresasElegidas().length ? empresasElegidas()[0].id : null, empresasIds: p ? empresasElegidas().map(function (g) { return g.id; }) : [],
                empresaDestino: p ? empresasElegidas().map(function (g) { return g.texto; }).join(' / ') : '',
                cochera: conCochera, placa: conCochera ? placa.value.toUpperCase().replace(/[\s-]/g, '') : '',
                areaDetalle: c ? areaDetalle.value : '', contactoNombre: c ? cNombre.value : p && opcContacto.abierto() ? pNombre.value : '', contactoTelefonos: c ? cTel.value : p && opcContacto.abierto() ? pTel.value : '', contactoCorreos: c ? cCorreos.value : p && opcContacto.abierto() && opcCorreo.abierto() ? pCorreo.value : ''
            };
        }
        // Validación mínima de formulario; las reglas de fondo las valida el servidor.
        function validar() {
            if (esProveedor()) {
                if (esDespacho()) {
                    if (!ofChips.confirmar() || !ovChips.confirmar() || !ordChips.confirmar()) return 'Corrija el número de OF, OV u orden escrito (o bórrelo).';
                } else if (!ocChips.confirmar()) return 'Corrija el número de OC escrito (o bórrelo).';
                if (opcContacto.abierto() && !pTel.confirmar()) return 'Corrija el celular escrito (mínimo 9 dígitos) o bórrelo.';
            }
            var d = leer(), c = esContratista();
            if (!d.tipoId) return 'Elija el tipo de ingreso.';
            if (!d.sedeId) return 'Elija la sede.';
            if (usaDias()) {
                if (!d.dias.length) return 'Elija al menos un día de trabajo.';
                if (d.horaDesde && d.horaHasta && d.horaHasta <= d.horaDesde) return 'La hora de salida debe ser posterior a la de ingreso.';
            } else if (!d.fecha || !d.hora) return c ? 'Indique la fecha y la hora del servicio.' : esProveedor() ? 'Indique la fecha y la hora de entrega prevista.' : 'Indique la fecha y la hora de la visita.';
            if (!usaDias() && !diasFijos && d.fecha < hoy()) return c ? 'La fecha del servicio no puede ser anterior a hoy.' : esProveedor() ? 'La fecha de la entrega no puede ser anterior a hoy.' : 'La fecha de la visita no puede ser anterior a hoy.';
            if (!d.empresa.trim()) return c ? 'Indique la empresa contratista.' : esDespacho() ? 'Indique el cliente.' : esProveedor() ? 'Indique la empresa proveedora.' : 'Indique la empresa o procedencia.';
            if (esProveedor()) {
                if (esDespacho()) { if (!sedeActual().despacho && !editar) return 'Esa sede no realiza despachos. Elija otra sede.'; }
                else if (!sedeActual().proveedor && !editar) return 'Esa sede no recibe proveedores de abastecimiento. Elija otra sede.';
                if (!d.empresasIds.length) return 'Elija al menos una empresa del grupo que recibe la entrega.';
                if (esDespacho()) {
                    if (d.sinOf) { if (d.descripcionDespacho.trim().length < 3) return 'Describa qué se despacha (el despacho es sin OF).'; }
                    else if (!d.numerosOf.length && !d.numerosOv.length) return 'Indique al menos un número de OF o de OV del despacho.';
                    if (!d.transporte) return 'Elija el transporte del despacho.';
                    if (d.transporte === 'OTRO' && otroTransp.value.trim().length < 3) return 'Indique el detalle del transporte (opción «Otro»).';
                    if (d.transporte === 'CONTRATADO' && opcEtD.abierto()) { var eD = etD.validar(); if (eD) return eD; }
                } else {
                    if (opcTransp.abierto()) { var eP = etP.validar(); if (eP) return eP; }
                    if (!d.numerosOc.length) return 'Indique el número de la OC de la entrega (al menos una).';
                }
                if (d.horaHasta && d.horaHasta <= d.hora) return 'La hora final de la franja debe ser posterior a la hora de entrega prevista.';
                if (opcContacto.abierto()) {
                    if (!d.contactoNombre.trim()) return 'Indique el nombre completo del responsable (o quite el responsable de contacto).';
                    if (!pTel.lista().length) return 'Indique al menos un teléfono celular del responsable (mínimo 9 dígitos).';
                }
                return '';
            }
            if (!d.responsableId) return c ? 'Elija al responsable designado del área usuaria.' : 'Elija al responsable de atención.';
            if (c) {
                if (!d.motivoDetalle.trim()) return 'Describa la(s) actividad(es) a realizar.';
            } else {
                if (!d.motivoId) return 'Elija el motivo de la visita.';
                if (!detalleCampo.hidden && !d.motivoDetalle.trim()) return 'Describa el motivo de la visita.';
            }
            if (!d.zonasIds.length) return c ? 'Marque al menos un área de trabajo.' : 'Marque al menos una zona.';
            if (c) {
                if (!d.contactoNombre.trim()) return 'Indique el nombre del contacto de la empresa contratista.';
                if (d.contactoTelefonos.replace(/\D/g, '').length < 6) return 'Indique al menos un teléfono de contacto.';
            }
            if (d.cochera && d.placa.length < 5) return 'Indique la placa del vehículo (de 5 a 8 letras o números).';
            return '';
        }
        return { nodo: nodo, leer: leer, validar: validar };
    }

    // ── Persona externa ──────────────────────────────────────────────────────────────────────
    // ini: persona a editar {tipoDocId, doc, apellidoPaterno, apellidoMaterno, nombres} (opcional).
    // Devuelve {nodo, guardar()}; guardar() registra/corrige la persona y entrega {id, nombreCompleto, doc} a la promesa.
    function formPersona(op, urlBuscar, urlGuardar, ini) {
        ini = ini || {};
        var tipo = el('select'); op.tiposDoc.forEach(function (t) { tipo.appendChild(el('option', { value: String(t.id), text: t.texto })); });
        tipo.value = String(ini.tipoDocId || (op.tiposDoc[0] && op.tiposDoc[0].id) || '');
        var doc = texto(ini.doc, 20, 'Número de documento');
        var ap = mayus(texto(ini.apellidoPaterno, 100)), am = mayus(texto(ini.apellidoMaterno, 100)), nom = mayus(texto(ini.nombres, 200));   // D-286
        var nota = el('p', { class: 'field-h' });
        var hallada = null;
        var auto = false; // true cuando los nombres vinieron de una persona ya registrada

        // Si cambia el documento tras un autocompletado, esos nombres ya no corresponden: se limpian.
        function limpiarAuto() {
            if (!auto) return;
            auto = false; hallada = null; ap.value = ''; am.value = ''; nom.value = ''; nota.textContent = '';
        }
        function buscar() {
            limpiarAuto(); hallada = null; nota.textContent = '';
            if (doc.value.trim().length < 4) return;
            CAF.pedir(urlBuscar + '?tipoDocId=' + encodeURIComponent(tipo.value) + '&doc=' + encodeURIComponent(doc.value.trim())).then(function (r) {
                if (!r.success || !r.data) { if (r.success) nota.textContent = 'No está registrada: complete sus datos y quedará registrada.'; return; }
                hallada = r.data; auto = true; ap.value = r.data.apellidoPaterno || ''; am.value = r.data.apellidoMaterno || ''; nom.value = r.data.nombres || '';
                nota.textContent = 'Ya está registrada. Si su nombre está mal, corríjalo aquí y se actualizará.';
            });
        }
        doc.addEventListener('input', limpiarAuto); doc.addEventListener('change', buscar); tipo.addEventListener('change', buscar);
        if (ini.doc) hallada = { id: ini.id || 0 };

        // Autocompletar por nombre: al elegir una persona registrada se llenan documento y nombres.
        var sugPersona = sugerencias(ap, 3, function (q) {
            return CAF.pedir(urlBuscar.replace(/PersonaPorDocumento$/, 'PersonasBuscar') + '?q=' + encodeURIComponent(q)).then(function (r) {
                return r.success ? r.data.map(function (p) { return { t: p.nombreCompleto, s: (p.tipoDoc || '') + ' ' + p.doc, v: p }; }) : [];
            });
        }, function (p) {
            tipo.value = String(p.tipoDocId); doc.value = p.doc;
            hallada = { id: p.id, apellidoPaterno: p.apellidoPaterno, apellidoMaterno: p.apellidoMaterno, nombres: p.nombres, nombreCompleto: p.nombreCompleto };
            auto = true; ap.value = p.apellidoPaterno || ''; am.value = p.apellidoMaterno || ''; nom.value = p.nombres || '';
            nota.textContent = 'Ya está registrada. Si su nombre está mal, corríjalo aquí y se actualizará.';
        });
        var nodo = el('div', { class: 'stack pform' }, [
            fila([w('f-s', campo('Tipo de documento', tipo)), w('f-m', campo('Número *', doc))]),
            fila([w('f-l', campo('Apellido paterno *', el('div', { class: 'sug-wrap' }, [ap, sugPersona]), 'Escriba 3 letras para ver personas ya registradas.')), w('f-l', campo('Apellido materno', am)), w('f-l', campo('Nombres *', nom))]),
            nota
        ]);

        function guardar() {
            if (!doc.value.trim() || !ap.value.trim() || !nom.value.trim()) return Promise.resolve({ success: false, message: 'Complete el documento, el apellido paterno y los nombres.' });
            var id = hallada && hallada.id ? hallada.id : 0;
            var sinCambios = hallada && hallada.id && hallada.apellidoPaterno === ap.value.trim() && (hallada.apellidoMaterno || '') === am.value.trim() && hallada.nombres === nom.value.trim();
            if (sinCambios) return Promise.resolve({ success: true, data: { id: id, nombreCompleto: hallada.nombreCompleto, doc: doc.value.trim() } });
            return CAF.pedir(urlGuardar, { method: 'POST', body: { id: id, tipoDocId: Number(tipo.value) || 0, doc: doc.value, apellidoPaterno: ap.value, apellidoMaterno: am.value, nombres: nom.value } });
        }
        // Antes de guardar se consulta el documento por si la persona ya existe aunque no se haya salido del campo.
        function listo() {
            if (hallada || doc.value.trim().length < 4) return guardar();
            return CAF.pedir(urlBuscar + '?tipoDocId=' + encodeURIComponent(tipo.value) + '&doc=' + encodeURIComponent(doc.value.trim())).then(function (r) {
                if (r.success && r.data) {
                    hallada = r.data;
                    if (!ap.value.trim() && !nom.value.trim()) { auto = true; ap.value = r.data.apellidoPaterno || ''; am.value = r.data.apellidoMaterno || ''; nom.value = r.data.nombres || ''; }
                }
                return guardar();
            });
        }
        return { nodo: nodo, guardar: listo };
    }

    // Filtro por tipo de solicitud (solo en pantalla; las consultas al servidor no cambian). Muestra una casilla por cada tipo
    // que llegó en los datos, así que cada persona ve solo los tipos que su licencia le permite. Con un solo tipo no se muestra.
    // clave: nombre de la pantalla (recuerda la elección en este navegador). Marcado = se ve; no se puede quitar el último.
    function filtroTipos(clave, despuesDe, alCambiar) {
        var ALM = 'caf.tipos.' + clave, quitados = {}, vistos = [];
        try { var g = JSON.parse(localStorage.getItem(ALM) || '[]'); if (Array.isArray(g)) g.forEach(function (t) { quitados[t] = true; }); } catch (e) { /* sin almacenamiento */ }
        var caja = el('div', { class: 'filtro-tipos', hidden: '' });
        despuesDe.parentNode.insertBefore(caja, despuesDe.nextSibling);
        function guardar() { try { localStorage.setItem(ALM, JSON.stringify(Object.keys(quitados))); } catch (e) { /* sin almacenamiento */ } }
        function pintar() {
            caja.textContent = '';
            caja.hidden = vistos.length < 2;
            if (caja.hidden) return;
            caja.appendChild(el('span', { class: 'field-l', text: 'Tipo de solicitud' }));
            vistos.forEach(function (t) {
                var c = el('input', { type: 'checkbox' }); c.checked = !quitados[t];
                c.addEventListener('change', function () {
                    if (!c.checked && vistos.filter(function (x) { return !quitados[x]; }).length <= 1) { c.checked = true; return; }
                    if (c.checked) delete quitados[t]; else quitados[t] = true;
                    guardar(); alCambiar();
                });
                caja.appendChild(el('label', { class: 'chk' }, [c, el('span', { text: t })]));
            });
        }
        return {
            // Anota los tipos que llegaron (una vez cada uno) y vuelve a pintar las casillas si apareció uno nuevo.
            registrar: function (tipos) {
                var nuevo = false;
                tipos.forEach(function (t) { if (t && vistos.indexOf(t) < 0) { vistos.push(t); nuevo = true; } });
                if (nuevo) { vistos.sort(); pintar(); }
            },
            pasa: function (t) { return !t || !quitados[t]; }
        };
    }

    // Proveedor (D-223): tarjetas de los transportistas de una solicitud (detalle del solicitante y revisión del Coordinador).
    // lista = [{principal,nombrePersona,tipoDoc,doc,ruc,nombre,direccion,placa,marca,licencia,completos}]
    function transportistasNodo(lista) {
        var CAMPOS = [['ruc', 'RUC'], ['nombre', 'Empresa transportista'], ['direccion', 'Dirección'], ['placa', 'Placa'], ['marca', 'Marca'], ['licencia', 'Licencia']];
        var caja = el('div', { class: 'stack' }, [el('h3', { text: 'Conductores (' + (lista || []).length + ')' })]);
        if (!lista || !lista.length) { caja.appendChild(el('p', { class: 'vacio', text: 'Sin conductores registrados.' })); return caja; }
        caja.appendChild(el('ul', { class: 'plist' }, lista.map(function (t) {
            var datos = CAMPOS.filter(function (c) { return t[c[0]]; }).map(function (c) { return c[1] + ': ' + t[c[0]]; }).join(' · ');
            return el('li', {}, [el('div', { class: 'plist-m' }, [
                el('div', { class: 'pn', text: t.nombrePersona + (t.principal ? ' (principal)' : '') }),
                el('div', { class: 'field-h', text: (t.tipoDoc ? t.tipoDoc + ' ' : '') + (t.doc || '') }),
                el('div', { class: 'field-h', text: datos || 'Sin más datos del vehículo.' }),
                t.completos ? null : (datos ? el('div', { class: 'field-h', text: 'Los datos que faltan constan en los documentos adjuntos.' }) : null)])]);
        })));
        return caja;
    }

    // Etiqueta de tipo de ingreso (D-233): mismo color en todo el ciclo de vida. El color sale del código del tipo (CSS .tp-*);
    // un tipo creado desde Administración sin color propio usa el neutro.
    function chipTipo(codigo, texto) {
        var cl = 'tp-' + String(codigo || 'otro').toLowerCase().replace(/[^a-z0-9]+/g, '-');
        return el('span', { class: 'chip tp ' + cl, title: 'Tipo de ingreso: ' + (texto || codigo || ''), text: texto || codigo || '' });
    }

    // Etiqueta abreviada de la empresa del grupo que recibe (proveedor): mismas siglas y colores que el calendario de proveedores.
    var EMPRESAS = { TRIANON_ENERGO: ['Trianon Energo', 'TE', 'em-te'], POWER_TECHNOLOGY: ['Power Technology', 'PT', 'em-pt'],
                     TRIANON_ASCENSORES: ['Trianon Ascensores', 'TA', 'em-ta'], TRIANON_SOSTENIBLE: ['Trianon Sostenible', 'TS', 'em-ts'] };
    // Acepta un código o una lista de códigos (preparado para que una solicitud tenga más de una empresa que recibe).
    function chipEmpresa(codigos) {
        var lista = Array.isArray(codigos) ? codigos : (codigos ? String(codigos).split(',') : []);   // D-236: varias empresas = códigos separados por coma
        var nodos = lista.map(function (c) {
            var e = EMPRESAS[c];
            return e ? el('span', { class: 'chip-em ' + e[2], title: 'Recibe: ' + e[0], text: e[1] }) : null;
        }).filter(Boolean);
        return nodos.length ? el('span', { class: 'chips-em' }, nodos) : null;
    }

    // Personas que ingresan, una por línea con su documento («Apellidos, Nombres · DNI 123»): las primeras «max» y «+N más».
    // El texto completo queda en el tooltip y en el buscador del listado.
    function personasLista(resumen, max) {
        var lim = max || 3, items = String(resumen || '').split(' | ').filter(Boolean);
        if (!items.length) return el('span', { class: 'field-h', text: '—' });
        var caja = el('div', { class: 'pers-mini', title: items.join('\n') });
        items.slice(0, lim).forEach(function (t) { caja.appendChild(el('div', { class: 'pers-linea', text: t })); });
        if (items.length > lim) caja.appendChild(el('div', { class: 'field-h', text: '+' + (items.length - lim) + ' más' }));
        return caja;
    }

    // ── D-252: correos de la solicitud (resultado del envío) y reenvío manual ─────────────────────────────────────────────
    var TIPOS_CORREO = { SOLICITUD_NUEVA: 'Solicitud nueva', SOLICITUD_EDITADA: 'Solicitud modificada', SOLICITUD_DECISION: 'Decisión',
        SOLICITUD_OBSERVADA: 'Observación', SOLICITUD_APROBADA: 'Aprobación', PERSONA_POR_APROBAR: 'Personas por aprobar',
        SOLICITUD_CORRECCION: 'Corrección de emergencia', SOLICITUD_VIGILANCIA: 'Aviso a Vigilancia', SOLICITUD_CANCELADA: 'Cancelación',
        SOLICITUD_REENVIO: 'Reenvío manual', PROVEEDOR_AVISO: 'Aviso de entrega' };

    function fechaHoraCorta(t) { var m = /^(\d{4})-(\d{2})-(\d{2}) (\d{2}:\d{2})/.exec(t || ''); return m ? m[3] + '/' + m[2] + '/' + m[1] + ' ' + m[4] : (t || ''); }

    function estadoCorreo(c) {
        if (c.estado === 'ENVIADO') return el('span', { class: 'chip c-ok', text: 'Enviado' });
        if (c.estado === 'ERROR') return el('span', { class: 'chip c-rec', text: 'Error' });
        return el('span', { class: 'chip c-obs', text: 'En cola' });
    }

    // Ventana de reenvío: casilla «mismos destinatarios» y correos adicionales (mismo campo que «Correos en copia»).
    function reenviarCorreo(o, despues) {
        var mismos = el('input', { type: 'checkbox', class: 'opt-chk' }); mismos.checked = true;
        var conDocs = el('input', { type: 'checkbox', class: 'opt-chk' });
        var adic = chipsCorreo('', o.urlSugerir, 'Escriba un correo o nombre y elija de la lista');
        var error = el('p', { class: 'field-e' });
        var ayuda = el('p', { class: 'field-h' });
        var estM = el('span', { class: 'opt-est' }), estD = el('span', { class: 'opt-est' });
        function texto() {
            estM.textContent = mismos.checked ? 'Sí' : 'No'; estM.className = 'opt-est ' + (mismos.checked ? 'on' : 'off');
            estD.textContent = conDocs.checked ? 'Sí' : 'No'; estD.className = 'opt-est ' + (conDocs.checked ? 'on' : 'off');
            ayuda.textContent = mismos.checked
                ? 'Se envía el estado actual de la solicitud a todos los que ya recibieron avisos de ella (solicitante, Coordinación, Vigilancia y copias), más los correos que agregue.'
                : 'Se envía el estado actual de la solicitud solo a los correos que indique abajo (obligatorio al menos uno).';
        }
        mismos.addEventListener('change', texto); conDocs.addEventListener('change', texto);

        // Archivos extra: solo viajan en este correo (no pasan a ser documentos de la solicitud).
        var EXT = ['pdf', 'doc', 'docx', 'xls', 'xlsx'], MAX_EXTRA = 5, MAX_B = 5 * 1024 * 1024;
        var extras = [], lista = el('ul', { class: 'plist' }), errExtra = el('p', { class: 'field-e' });
        var entrada = el('input', { type: 'file', multiple: true, hidden: true, accept: '.pdf,.doc,.docx,.xls,.xlsx' });
        function kb(b) { return b >= 1048576 ? (b / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(b / 1024)) + ' KB'; }
        function pintarExtras() {
            lista.textContent = '';
            extras.forEach(function (f, i) {
                lista.appendChild(el('li', {}, [el('div', { class: 'plist-m' }, [el('div', { class: 'pn', text: f.name }), el('div', { class: 'field-h', text: kb(f.size) })]),
                    CAF.btn({ icono: 'papelera', texto: 'Quitar', clase: 'btn-sm btn-danger-o', onclick: function () { extras.splice(i, 1); errExtra.textContent = ''; pintarExtras(); } })]));
            });
            if (!extras.length) lista.appendChild(el('li', {}, [el('span', { class: 'vacio', text: 'Sin archivos adicionales.' })]));
            botonExtra.disabled = extras.length >= MAX_EXTRA;
        }
        var botonExtra = CAF.btn({ icono: 'adjunto', texto: 'Añadir archivos', modo: 'texto', clase: 'btn-sm', onclick: function () { entrada.click(); } });
        entrada.addEventListener('change', function () {
            errExtra.textContent = '';
            Array.prototype.forEach.call(entrada.files, function (f) {
                var n = f.name || '', p = n.lastIndexOf('.'), ext = p > 0 ? n.slice(p + 1).toLowerCase() : '', e = null;
                if (EXT.indexOf(ext) < 0) e = '«' + n + '»: solo PDF, Word (DOC, DOCX) y Excel (XLS, XLSX).';
                else if (!f.size) e = '«' + n + '» está vacío.';
                else if (f.size > MAX_B) e = '«' + n + '» supera el máximo de 5 MB.';
                else if (extras.length >= MAX_EXTRA) e = 'Máximo ' + MAX_EXTRA + ' archivos adicionales.';
                else if (extras.some(function (x) { return x.name === f.name && x.size === f.size; })) e = '«' + n + '» ya está en la lista.';
                if (e) { errExtra.textContent = (errExtra.textContent ? errExtra.textContent + ' ' : '') + e; return; }
                extras.push(f);
            });
            entrada.value = ''; pintarExtras();
        });
        pintarExtras(); texto();

        function opcion(chk, est, titulo, detalle) {
            return el('label', { class: 'opt-card' }, [chk, el('span', { class: 'opt-t' }, [el('b', { text: titulo }), el('span', { class: 'field-h', text: detalle })]), est]);
        }
        var cuerpo = el('div', { class: 'stack' }, [
            opcion(mismos, estM, 'Reenviar a los mismos destinatarios', 'Quienes ya recibieron avisos de esta solicitud.'), ayuda,
            el('label', { class: 'field' }, [el('span', { class: 'field-l', text: 'Correos adicionales' }), adic]),
            opcion(conDocs, estD, 'Incluir los documentos de la solicitud', 'Se adjuntan al correo los documentos que tiene la solicitud (hasta 20 MB en total).'),
            el('div', { class: 'stack' }, [el('span', { class: 'field-l', text: 'Archivos adicionales para este correo (opcional)' }),
                el('p', { class: 'field-h', text: 'Solo viajan en este correo; no se agregan a la solicitud. Hasta ' + MAX_EXTRA + ' archivos de 5 MB: PDF, Word y Excel.' }),
                lista, errExtra, el('div', { class: 'row-end' }, [botonExtra]), entrada]),
            error]);

        // Sube un archivo extra a la vez; devuelve el primer error o null
        function subirExtras(token) {
            var cadena = Promise.resolve(null);
            extras.forEach(function (f) {
                cadena = cadena.then(function (fallo) {
                    if (fallo) return fallo;
                    var fd = new FormData(); fd.append('solicitudId', o.solicitudId); fd.append('token', token); fd.append('archivo', f, f.name);
                    var ti = document.querySelector('input[name="__RequestVerificationToken"]');
                    return fetch(o.urlReenviar.replace(/Reenviar$/, 'AdjuntarReenvio'), { method: 'POST', body: fd, credentials: 'same-origin', headers: { 'RequestVerificationToken': ti ? ti.value : '', 'X-Requested-With': 'fetch' } })
                        .then(function (r) { return r.json(); })
                        .then(function (r) { return r.success ? null : '«' + f.name + '»: ' + errores(r); })
                        .catch(function () { return '«' + f.name + '»: no se pudo subir el archivo.'; });
                });
            });
            return cadena;
        }
        function nuevoToken() {
            var a = new Uint8Array(16); (window.crypto || window.msCrypto).getRandomValues(a);
            return Array.prototype.map.call(a, function (b) { return ('0' + b.toString(16)).slice(-2); }).join('');
        }
        var enviando = false;
        CAF.modal('Reenviar correo', cuerpo, [
            { texto: 'Cancelar', onclick: function (c) { c(); } },
            { texto: 'Reenviar', tipo: 'primary', onclick: function (c) {
                if (enviando) return;
                error.textContent = '';
                if (!mismos.checked && !adic.value.trim()) { error.textContent = 'Si no reenvía a los mismos destinatarios, indique al menos un correo adicional.'; return; }
                enviando = true;
                var token = extras.length ? nuevoToken() : '';
                (extras.length ? subirExtras(token) : Promise.resolve(null)).then(function (fallo) {
                    if (fallo) { enviando = false; error.textContent = fallo; return; }
                    return CAF.pedir(o.urlReenviar, { method: 'POST', body: { solicitudId: o.solicitudId, mismos: mismos.checked, adicionales: adic.value, conAdjuntos: conDocs.checked, token: token } }).then(function (r) {
                        enviando = false;
                        if (!r.success) { error.textContent = errores(r); return; }
                        c(); CAF.aviso(r.message || 'Reenvío en cola.'); despues(); if (o.alReenviar) o.alReenviar();
                    });
                });
            } }
        ], 'ancho');
    }

    // Panel «Correos» del detalle: cada aviso de la solicitud con su resultado (solo dentro del sistema; nada de esto va en el correo)
    // y el botón «Reenviar correo». o = { solicitudId, urlListar, urlReenviar, urlSugerir }
    function panelCorreos(o) {
        var nodo = el('section', { class: 'card' });
        var lista = el('div', {});
        function cargar() {
            return CAF.pedir(o.urlListar + '?solicitudId=' + o.solicitudId).then(function (r) {
                lista.textContent = '';
                if (!r.success) { lista.appendChild(el('p', { class: 'vacio', text: r.message || 'No se pudieron cargar los correos.' })); return; }
                if (!r.data.length) { lista.appendChild(el('p', { class: 'vacio', text: 'Todavía no se envió ningún correo de esta solicitud.' })); return; }
                var filas = r.data.map(function (c) {
                    var det = [c.esReenvio && c.enviadoPor ? 'Reenviado por ' + c.enviadoPor : null,
                               c.estado === 'ERROR' ? c.intentos + ' intento(s)' : null].filter(Boolean).join(' · ');
                    return el('tr', {}, [
                        el('td', { text: fechaHoraCorta(c.estado === 'ENVIADO' && c.enviado ? c.enviado : c.creado) }),
                        el('td', {}, [el('div', { text: TIPOS_CORREO[c.tipo] || c.tipo }), det ? el('div', { class: 'field-h', text: det }) : null]),
                        el('td', { text: c.destinatarios + (c.copia ? ' · Cc: ' + c.copia : '') }),
                        el('td', {}, [estadoCorreo(c), c.estado === 'ERROR' && c.error ? el('div', { class: 'field-e', text: c.error }) : null])
                    ]);
                });
                lista.appendChild(el('div', { class: 'tw' }, [el('table', { class: 'tabla-simple' }, [
                    el('thead', {}, [el('tr', {}, [el('th', { text: 'Fecha' }), el('th', { text: 'Aviso' }), el('th', { text: 'Destinatarios' }), el('th', { text: 'Resultado' })])]),
                    el('tbody', {}, filas)])]));
            });
        }
        nodo.appendChild(el('div', { class: 'card-hd' }, [el('h3', { text: 'Correos' }),
            CAF.btn({ icono: 'reenviar', texto: 'Reenviar correo', titulo: 'Reenviar el estado actual de la solicitud', clase: 'btn-sm', onclick: function () { reenviarCorreo(o, cargar); } })]));
        nodo.appendChild(lista);
        cargar();
        return { nodo: nodo, recargar: cargar };
    }

    return { mayus: mayus, chipsCorreo: chipsCorreo, fechaVisita: fechaVisita, celdaHorario: celdaHorario, panelCorreos: panelCorreos, reenviarCorreo: reenviarCorreo, notaCorreo: notaCorreo, chipTipo: chipTipo, chipEmpresa: chipEmpresa, personasLista: personasLista, textoHoras: textoHoras, selectorDias: selectorDias, nombreDia: nombreDia, transportistasNodo: transportistasNodo, filtroTipos: filtroTipos, el: el, chipEstado: chipEstado, chipAtraso: chipAtraso, chipFranja: chipFranja, estadoNodo: estadoNodo, avisoPlazo: avisoPlazo, chipPersona: chipPersona, textoIngreso: textoIngreso, hoy: hoy, fechaLarga: fechaLarga, campo: campo, fila: fila, w: w, opcional: opcional,
             errores: errores, esEntrega: esEntrega, filasEntrega: filasEntrega, cargarOpciones: cargarOpciones, placaObligatoria: function () { return placaObl; }, formDatos: formDatos, formPersona: formPersona };
})();
