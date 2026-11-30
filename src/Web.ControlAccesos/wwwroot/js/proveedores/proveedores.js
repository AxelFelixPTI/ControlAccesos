// Calendario de entregas de proveedores. Semana: tarjetas completas con sus acciones. Mes: conteo por día (un clic abre esa semana).
// Todos los que tienen el permiso del dashboard lo ven; solo Almacén tiene botones. Cada acción la vuelve a validar la base de datos
// (estado, día, exclusa única), así que aquí solo se decide qué botón mostrar y se refresca el estado.
// Almacén tiene un único botón dinámico por entrega: Confirmar disponibilidad → Iniciar atención → Terminar atención (+ Cancelar disponibilidad).
(function () {
    'use strict';
    var raiz = document.getElementById('caf-prov');
    if (!raiz) return;
    var el = CAF.el, d = raiz.dataset, almacen = d.puedeAlmacen === 'Y';
    // D-276: pestañas Proveedores / Despachos / Todas según las licencias de quien mira (una sola → sin pestañas)
    var verProv = d.verProv !== 'N', verDesp = d.verDesp === 'Y', conPestanas = verProv && verDesp;
    var vista = 'DIA', ancla = new Date(), permite = { proveedor: true, despacho: false },   // D-279: por defecto la vista Día; «permite» = sin ingreso vehicular por tipo
         anclado = false, hoy = null, datos = [], exclusa = null, cupos = [], ingresoVeh = [], plazasVeh = [], avisadas = {}, cargado = { desde: '', hasta: '' }, secuencia = 0;
    var cal = document.getElementById('pv-cal'), titulo = document.getElementById('pv-titulo'), hora = document.getElementById('pv-hora');
    var avExc = document.getElementById('pv-exclusa');

    var DIAS = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    var MESES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
    // [rótulo, clase del chip, punto de la vista mensual, ayuda para la leyenda]
    var ESTADO = {
        PROGRAMADO: ['Programado', 'st-prog', 'st-prog', 'Aprobada y agendada; el proveedor aún no llega o no pasó la verificación.'],
        EN_ESPERA: ['En espera', 'st-esp', 'st-esp', 'Vigilancia verificó sus datos; espera que Almacén confirme disponibilidad y se valide el ingreso.'],
        INGRESO: ['Ingreso', 'st-ing', 'st-ing', 'Ya ingresó físicamente; espera que Almacén inicie la atención.'],
        EN_ATENCION: ['En atención', 'st-aten', 'st-aten', 'Almacén lo está recibiendo en la exclusa.'],
        PAUSADA: ['Pausada', 'st-pau', 'st-pau', 'En atención, pero todas las empresas que ya se iniciaron están detenidas; falta reanudarlas o terminarlas.'],
        RECEPCIONADO: ['Atención culminada', 'st-rec', 'st-rec', 'Almacén terminó; sigue dentro hasta que Vigilancia registre su salida.'],
        SALIO: ['Salió', 'st-sal', 'st-sal', 'Entrega cerrada.'],
        NO_SE_PRESENTO: ['No se presentó', 'st-nop', 'st-nop', 'No llegó en el día.'],
        CIERRE_FORZADO: ['Cierre forzado', 'st-cie', 'st-cie', 'El día terminó sin registrar su salida: el sistema la cerró y liberó la exclusa.'],
        INGRESO_DENEGADO: ['Ingreso denegado', 'st-den', 'st-den', 'El coordinador denegó su ingreso en la verificación.'],
        RETIRO_SIN_INGRESO: ['Retiró sin ingresar', 'st-ret', 'st-ret', 'Fue verificado pero se retiró sin ingresar (lo registra Vigilancia).']
    };
    // D-238: estado de la atención por empresa [rótulo, clase]
    var ATENCION = { PENDIENTE: ['Pendiente', 'at-pen'], EN_ATENCION: ['En atención', 'at-ing'], DETENIDA: ['Detenida', 'at-pau'], ATENDIDA: ['Atendida', 'at-ok'], CERRADA_SIN_ATENCION: ['Sin atención', 'at-sin'] };
    var EMPRESAS = {
        TRIANON_ENERGO: ['Trianon Energo', 'TE', 'em-te'], POWER_TECHNOLOGY: ['Power Technology', 'PT', 'em-pt'],
        TRIANON_ASCENSORES: ['Trianon Ascensores', 'TA', 'em-ta'], TRIANON_SOSTENIBLE: ['Trianon Sostenible', 'TS', 'em-ts']
    };
    var filtro = leerFiltro();

    function leerFiltro() {
        var q = new URLSearchParams(location.search);
        return { rap: '', tipo: ['PROVEEDOR', 'DESPACHO'].indexOf(q.get('tipo')) >= 0 ? q.get('tipo') : '', q: (q.get('q') || '').slice(0, 60), emp: q.get('emp') || '', est: q.get('est') || '', fec: /^\d{4}-\d{2}-\d{2}$/.test(q.get('fec') || '') ? q.get('fec') : '' };
    }
    function guardarFiltro() {
        var q = new URLSearchParams(location.search);
        ['tipo', 'q', 'emp', 'est', 'fec'].forEach(function (k) { if (filtro[k]) q.set(k, filtro[k]); else q.delete(k); });
        try { history.replaceState(null, '', location.pathname + (q.toString() ? '?' + q : '')); } catch (x) { /* sin historial: no pasa nada */ }
    }
    // Búsqueda libre: OC, empresa (proveedor o transportista), solicitante, conductor (nombre o documento) y placa. Sin tildes ni mayúsculas;
    // la placa y las OC también coinciden sin guiones ni espacios («abc 123» encuentra «ABC-123»).
    function norm(t) { return String(t || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); }
    function compacto(t) { return norm(t).replace(/[^a-z0-9]/g, ''); }
    function coincideTexto(e) {
        var q = norm(filtro.q).trim();
        if (!q) return true;
        var oc = (e.numerosOc || []).concat(e.numerosOf || [], e.numerosOv || [], e.numerosOrden || []).join(' ');
        var pajar = norm([oc, e.empresa, e.solicitante, e.empresaTransportista, e.transportista, e.documento, e.placa, e.descripcionDespacho].join(' | '));
        if (pajar.indexOf(q) >= 0) return true;
        var qc = compacto(q);
        return qc.length >= 2 && compacto([oc, e.placa, e.documento].join(' ')).indexOf(qc) >= 0;
    }
    // D-279: filtros rápidos fijos en pantalla, según quién mira. Almacén (y quien no es solo Vigilancia): lo que requiere su acción; Vigilancia: programadas y con atención culminada.
    var vigilar = d.puedeVigilar === 'Y';
    function enReserva(e) { return !!(exclusa && (exclusa.plazas || []).some(function (z) { return z.id === e.id; })); }
    var RAPIDOS = [].concat(
        (almacen || !vigilar) ? [['ESP', 'En espera', function (e) { return e.estado === 'EN_ESPERA' || e.estado === 'INGRESO'; }, 'st-esp'],
                                 ['ATE', 'En atención', function (e) { return estadoVisual(e) === 'EN_ATENCION'; }, 'st-aten'],
                                 ['PAU', 'Pausado', function (e) { return estadoVisual(e) === 'PAUSADA'; }, 'st-pau']] : [],
        vigilar ? [['PRO', 'Programado', function (e) { return e.estado === 'PROGRAMADO'; }, 'st-prog'],
                   ['CUL', 'Atención culminada', function (e) { return e.estado === 'RECEPCIONADO'; }, 'st-rec']] : [],
        [['EXC', 'Ocupa exclusa', enReserva, 'st-exc']]);
    function rapido(e) { var r = RAPIDOS.filter(function (x) { return x[0] === filtro.rap; })[0]; return !r || r[2](e); }
    function pasaSinRapido(e) {
        return (!conPestanas || !filtro.tipo || e.tipo === filtro.tipo) && (conPestanas || (verDesp ? e.tipo === 'DESPACHO' : e.tipo !== 'DESPACHO')) && coincideTexto(e) && (!filtro.emp || codigos(e).indexOf(filtro.emp) >= 0) && (!filtro.est || estadoVisual(e) === filtro.est) && (!filtro.fec || e.fecha === filtro.fec);
    }
    function pintarRapido() {
        var c = document.getElementById('pv-rapido');
        if (!c) { c = el('div', { class: 'pv-rapido', id: 'pv-rapido', role: 'toolbar', 'aria-label': 'Filtros rápidos' }); document.body.appendChild(c); raiz.classList.add('pv-con-rapido'); }
        c.textContent = '';
        RAPIDOS.forEach(function (r) {
            var n = datos.filter(function (e) { return pasaSinRapido(e) && r[2](e); }).length;
            var on = filtro.rap === r[0];
            c.appendChild(el('button', { type: 'button', class: 'pv-rap ' + r[3] + (on ? ' on' : ''), 'aria-pressed': on ? 'true' : 'false', title: on ? 'Quitar el filtro' : 'Ver solo: ' + r[1],
                onclick: function () { filtro.rap = on ? '' : r[0]; pintar(); } }, [el('span', { text: r[1] }), el('b', { text: String(n) })]));
        });
        if (filtro.rap) c.appendChild(el('button', { type: 'button', class: 'pv-rap-x', text: '✕ Ver todas', onclick: function () { filtro.rap = ''; pintar(); } }));
    }
    function pasa(e) {
        return rapido(e) && (!conPestanas || !filtro.tipo || e.tipo === filtro.tipo) && (conPestanas || (verDesp ? e.tipo === 'DESPACHO' : e.tipo !== 'DESPACHO')) && coincideTexto(e) && (!filtro.emp || codigos(e).indexOf(filtro.emp) >= 0) && (!filtro.est || estadoVisual(e) === filtro.est) && (!filtro.fec || e.fecha === filtro.fec);
    }
    // D-244: «Pausada» no es un estado de la base: es la entrega en atención cuyas empresas iniciadas están todas detenidas
    function estadoVisual(e) { return e.pausada && e.estado === 'EN_ATENCION' ? 'PAUSADA' : e.estado; }
    // D-236: una entrega puede estar ligada a 1 a 4 empresas (destinoCodigo = códigos separados por coma)
    function codigos(e) { return String(e.destinoCodigo || '').split(',').filter(Boolean); }
    function emp(e) { return EMPRESAS[codigos(e)[0]] || [e.destino || '—', '··', 'em-xx']; }
    function chipsEmp(e) {
        var l = codigos(e).map(function (c) { var x = EMPRESAS[c]; return x ? el('span', { class: 'pv-em ' + x[2], title: x[0], text: x[1] }) : null; }).filter(Boolean);
        return l.length ? l : [el('span', { class: 'pv-em em-xx', text: '··' })];
    }

    // ── fechas (texto yyyy-MM-dd; el «hoy» lo manda el servidor) ─────────────────────────────
    function aFecha(t) { var p = t.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
    function aTexto(f) { function z(n) { return (n < 10 ? '0' : '') + n; } return f.getFullYear() + '-' + z(f.getMonth() + 1) + '-' + z(f.getDate()); }
    function sumar(f, n) { var r = new Date(f.getFullYear(), f.getMonth(), f.getDate() + n); return r; }
    function lunes(f) { return sumar(f, -((f.getDay() + 6) % 7)); }
    function rangoVisible() {
        var primero = new Date(ancla.getFullYear(), ancla.getMonth(), 1), ultimo = new Date(ancla.getFullYear(), ancla.getMonth() + 1, 0);
        return { desde: aTexto(lunes(primero)), hasta: aTexto(sumar(lunes(ultimo), 6)) };
    }

    // ── datos ────────────────────────────────────────────────────────────────────────────────
    function cargar(silencioso) {
        var mi = ++secuencia, r = rangoVisible();
        return CAF.pedir(d.urlDatos + '?desde=' + r.desde + '&hasta=' + r.hasta).then(function (res) {
            if (mi !== secuencia) return;
            if (!res.success) { if (!silencioso) CAF.aviso(res.message || 'No se pudo cargar el calendario.', 'warn'); return; }
            hoy = res.hoy; if (res.permiteSinIngreso) permite = res.permiteSinIngreso; datos = res.data || []; exclusa = res.exclusa; cupos = res.cupos || []; ingresoVeh = res.ingresoVeh || []; plazasVeh = res.plazasVeh || []; cargado = r;
            if (!anclado) {
                // Primera carga: el «hoy» es el del servidor. Si cambia el rango visible, se vuelve a pedir.
                anclado = true; ancla = vista === 'SEMANA' ? lunes(aFecha(hoy)) : aFecha(hoy);
                var rr = rangoVisible();
                if (rr.desde !== r.desde || rr.hasta !== r.hasta) return cargar(true);
            }
            hora.textContent = 'Actualizado a las ' + res.ahora;
            pintar();
            avisarIngresoVeh();
        });
    }

    function navegar(paso) {
        if (!ancla) return;
        ancla = vista === 'SEMANA' ? sumar(ancla, 7 * paso) : vista === 'DIA' ? sumar(ancla, paso) : new Date(ancla.getFullYear(), ancla.getMonth() + paso, 1);
        var r = rangoVisible();
        if (r.desde !== cargado.desde || r.hasta !== cargado.hasta) cargar(); else pintar();
    }

    function irHoy() { ancla = vista === 'SEMANA' ? lunes(aFecha(hoy)) : aFecha(hoy); cargar(); }
    function alinear(f) { return vista === 'SEMANA' ? lunes(f) : vista === 'DIA' ? new Date(f.getFullYear(), f.getMonth(), f.getDate()) : new Date(f.getFullYear(), f.getMonth(), 1); }

    // ── pintado ──────────────────────────────────────────────────────────────────────────────
    function pintarVistas() {
        var c = document.getElementById('pv-vistas'); c.textContent = '';
        [['MES', 'Mes'], ['SEMANA', 'Semana'], ['DIA', 'Día']].forEach(function (v) {
            c.appendChild(el('button', { type: 'button', class: v[0] === vista ? 'on' : '', text: v[1], onclick: function () { cambiarVista(v[0]); } }));
        });
    }

    function cambiarVista(v) {
        if (v === vista) return;
        var previa = ancla || aFecha(hoy), h = aFecha(hoy), fin = vista === 'SEMANA' ? sumar(previa, 6) : new Date(previa.getFullYear(), previa.getMonth() + 1, 0);
        var contieneHoy = h >= previa && h <= fin || (vista === 'DIA' && aTexto(previa) === hoy);
        // Al pasar a Día se queda en hoy si el período que se miraba lo incluye; si no, en el primer día de ese período.
        vista = v; ancla = alinear(v === 'DIA' && contieneHoy ? h : previa);
        pintarVistas(); cargar();
    }

    function pintarExclusa() {
        avExc.textContent = '';
        var x = exclusa || {}, plazas = x.plazas || [], cap = x.capacidad || 1;
        if (!plazas.length) {
            avExc.className = 'aviso pv-exc-off';
            avExc.appendChild(el('span', {}, [el('b', { text: 'Exclusa libre. ' }), 'No hay ninguna entrega reservada ni en atención' + (cap > 1 ? ' (capacidad: ' + cap + ').' : '.')]));
            return;
        }
        // D-247: la esclusa admite varias entregas a la vez, hasta su capacidad. Una línea por plaza ocupada.
        var activa = plazas.some(function (z) { return z.estado === 'EN_ATENCION' || z.estado === 'POR_SALIR'; });
        avExc.className = 'aviso ' + (activa ? 'pv-exc-on' : 'pv-exc-res');
        if (cap > 1 || plazas.length > 1) avExc.appendChild(el('div', {}, [el('b', { text: 'Esclusa: ' + (x.usadas || plazas.length) + ' de ' + (cap >= 2147483647 ? 'sin límite' : cap) + ' plazas ocupadas.' })]));
        // D-261: una entrega puede tener varias plazas: se muestra una sola línea con «(n plazas)»
        var porEntrega = {}, unicas = [];
        plazas.forEach(function (z) { var k = z.id || ('p' + unicas.length); if (porEntrega[k]) { porEntrega[k].n++; } else { z.n = 1; porEntrega[k] = z; unicas.push(z); } });
        unicas.forEach(function (z) {
            var quien = (z.empresa || '') + (z.codigo ? ' (' + z.codigo + ')' : '') + (z.n > 1 ? ' · ' + z.n + ' plazas' : ''), t, m;
            if (z.estado === 'RESERVADA') { t = 'Exclusa reservada: '; m = quien + (z.desde ? ' desde las ' + z.desde : '') + '. Almacén confirmó su disponibilidad y espera que ingrese.' + (cap === 1 ? ' Para atender a otro proveedor, cancele esa disponibilidad.' : ''); }
            else if (z.estado === 'DENTRO') { t = 'Proveedor dentro, esperando atención: '; m = quien + '. La plaza sigue reservada para esa entrega.'; }
            else if (z.estado === 'POR_SALIR') { t = 'Plaza ocupada, esperando la salida: '; m = quien + '. Almacén ya terminó; el camión sale por la misma exclusa y solo cuando Vigilancia registre su salida se liberará la plaza.'; }
            else { t = 'Atención en curso en la exclusa: '; m = quien + (z.desde ? ' desde las ' + z.desde : '') + (z.atiende ? ', atiende ' + z.atiende : '') + (cap === 1 ? '. No se puede reservar para otra entrega hasta que se termine.' : '.'); }
            avExc.appendChild(el('div', {}, [el('b', { text: t }), m]));
        });
    }

    // D-244: panel de cupos. Muestra quién ocupa qué solicitud (como la exclusa) y cuántos cupos hay usados por almacenero y por empresa.
    function pintarCupos() {
        var c = document.getElementById('pv-cupos'); if (!c) return;
        c.textContent = '';
        if (!almacen || !cupos.length) return;
        var alm = cupos.filter(function (t) { return t.tipo === 'ALMACENERO'; }), ems = cupos.filter(function (t) { return t.tipo === 'EMPRESA'; });
        function lim(t) { return t.sinLimite ? 'sin límite' : String(t.limite); }
        var guardado = null; try { guardado = localStorage.getItem('pv-cupos'); } catch (x) { /* sin almacenamiento: queda abierto */ }
        var det = el('details', guardado === 'cerrado' ? {} : { open: '' });
        det.addEventListener('toggle', function () { try { localStorage.setItem('pv-cupos', det.open ? 'abierto' : 'cerrado'); } catch (x) { /* nada */ } });
        det.appendChild(el('summary', { text: 'Cupos de atención' + (alm.length ? ' · ' + alm.length + (alm.length === 1 ? ' entrega ocupa cupo de almacenero' : ' entregas ocupan cupo de almacenero') : '') }));
        var izq = el('div', {}, [el('h4', { text: 'Almaceneros' })]), der = el('div', {}, [el('h4', { text: 'Empresas' })]);
        if (!alm.length) izq.appendChild(el('p', { class: 'pv-cupo-vacio', text: 'Nadie tiene una entrega reservada ni en atención.' }));
        else izq.appendChild(el('ul', {}, alm.map(function (t) {
            var chips = (t.detalle || []).map(function (a) {
                var x = EMPRESAS[a.codigo], s = ATENCION[a.estado] || [a.estado, ''];
                return el('span', { class: 'pv-aten-i ' + s[1], title: (x ? x[0] : a.codigo) + ': ' + s[0] }, [el('span', { class: 'pv-em ' + (x ? x[2] : 'em-xx'), text: x ? x[1] : '··' }), ' ' + s[0]]);
            });
            return el('li', {}, [el('span', { class: 'pv-cupo-n', text: t.nombre }), el('span', { class: 'pv-cupo-tag' + (t.ocupa === 'ATENCION' ? ' at' : ''), text: t.ocupa === 'ATENCION' ? 'atendiendo' : 'reservó' }), el('span', { text: t.solicitud || '' })].concat(chips, [el('span', { class: 'small muted', text: '(' + t.usados + ' de ' + lim(t) + ')' })]));
        })));
        der.appendChild(el('ul', {}, ems.map(function (t) {
            var x = EMPRESAS[t.codigo], lleno = !t.sinLimite && t.usados >= t.limite;
            return el('li', {}, [el('span', { class: 'pv-em ' + (x ? x[2] : 'em-xx'), text: x ? x[1] : '··', title: t.nombre }),
                el('span', { class: lleno ? 'pv-cupo-lleno' : '', text: (x ? x[1] : t.codigo) + ': ' + (t.sinLimite ? t.usados + ' ocupados (sin límite)' : t.usados + ' de ' + t.limite + ' ocupados') }),
                t.solicitud ? el('span', { class: 'small muted', text: t.solicitud }) : null]);
        })));
        det.appendChild(el('div', { class: 'pv-cupos-g' }, [izq, der]));
        c.appendChild(det);
    }

    function pintarFiltros() {
        var c = document.getElementById('pv-filtros'); c.textContent = '';
        function sel(rot, k, ops) {
            var s = el('select', { 'aria-label': rot }, [el('option', { value: '', text: rot + ': todas' })].concat(ops.map(function (o) { return el('option', { value: o[0], text: o[1] }); })));
            s.value = filtro[k]; s.addEventListener('change', function () { filtro[k] = s.value; guardarFiltro(); pintar(); }); return s;
        }
        if (conPestanas) {
            var tabs = el('div', { class: 'pv-tabs', role: 'tablist' });
            [['', 'Todas'], ['PROVEEDOR', 'Proveedores'], ['DESPACHO', 'Despachos']].forEach(function (t) {
                tabs.appendChild(el('button', { type: 'button', role: 'tab', class: 'pv-tab' + (filtro.tipo === t[0] ? ' on' : ''), 'aria-selected': filtro.tipo === t[0] ? 'true' : 'false', text: t[1],
                    onclick: function () { filtro.tipo = t[0]; guardarFiltro(); pintarFiltros(); pintar(); } }));
            });
            c.appendChild(tabs);
        }
        var b = el('input', { type: 'search', class: 'pv-buscar', id: 'pv-buscar', maxlength: '60', placeholder: 'OC, empresa, placa…', autocomplete: 'off', 'aria-label': 'Buscar por OC, empresa, conductor o placa', title: 'Buscar por OC, empresa, conductor o placa' });
        b.value = filtro.q;
        b.addEventListener('input', function () { filtro.q = b.value; guardarFiltro(); pintar(); });
        c.appendChild(b);
        c.appendChild(sel('Empresa', 'emp', Object.keys(EMPRESAS).map(function (k) { return [k, EMPRESAS[k][0]]; })));
        c.appendChild(sel('Estado', 'est', Object.keys(ESTADO).map(function (k) { return [k, ESTADO[k][0]]; })));
        var f = el('input', { type: 'date', 'aria-label': 'Fecha' }); f.value = filtro.fec;
        f.addEventListener('change', function () {
            filtro.fec = f.value; guardarFiltro();
            if (f.value) { var dia = aFecha(f.value); ancla = alinear(dia); var r = rangoVisible(); if (r.desde !== cargado.desde || r.hasta !== cargado.hasta) { cargar(); return; } }
            pintar();
        });
        c.appendChild(el('label', { class: 'pv-fec' }, [el('span', { class: 'small muted', text: 'Fecha' }), f]));
        c.appendChild(el('button', { type: 'button', class: 'btn btn-sm', id: 'pv-limpiar', text: 'Quitar filtros', onclick: function () { filtro = { rap: '', tipo: filtro.tipo, q: '', emp: '', est: '', fec: '' }; guardarFiltro(); pintarFiltros(); pintar(); } }));
        c.appendChild(el('span', { class: 'small muted', id: 'pv-cuenta', 'aria-live': 'polite' }));
    }

    function pintarLeyenda() {
        var c = document.getElementById('pv-leyenda'); c.textContent = '';
        var det = el('details', { class: 'pv-ley' });
        var guardado = null; try { guardado = localStorage.getItem('pv-leyenda'); } catch (x) { /* sin almacenamiento: queda abierta */ }
        if (guardado !== 'cerrada') det.open = true;
        det.addEventListener('toggle', function () { try { localStorage.setItem('pv-leyenda', det.open ? 'abierta' : 'cerrada'); } catch (x) { /* nada */ } });
        det.appendChild(el('summary', { text: 'Leyenda: estados, empresas y marcas' }));
        function grupo(titulo, items) { return el('div', { class: 'pv-ley-g' }, [el('b', { text: titulo }), el('ul', {}, items)]); }
        function fila(marca, texto) { return el('li', {}, [marca, el('span', { class: 'small muted', text: texto })]); }
        det.appendChild(el('div', { class: 'pv-ley-cols' }, [
            grupo('Estados', Object.keys(ESTADO).map(function (k) { return fila(el('span', { class: 'pv-st ' + ESTADO[k][1], text: ESTADO[k][0] }), ESTADO[k][3]); })),
            el('div', {}, [
                grupo('Empresas (la que recibe la entrega)', Object.keys(EMPRESAS).map(function (k) { return fila(el('span', { class: 'pv-em ' + EMPRESAS[k][2], text: EMPRESAS[k][1] }), EMPRESAS[k][0]); })),
                grupo('Marcas', [
                    fila(el('span', { class: 'pv-leyres', text: 'Borde grueso' }), 'EXCLUSA RESERVADA: la entrega tiene la exclusa, desde que Almacén confirma disponibilidad hasta que Vigilancia registra su salida.'),
                    fila(el('span', { class: 'pv-leyres', text: 'POR SALIR' }), 'Atención culminada: el camión sigue dentro y la exclusa sigue ocupada hasta su salida.'),
                    fila(el('span', { class: 'pv-marca pv-m-ok', text: 'Almacén listo' }), 'Almacén confirmó disponibilidad.'),
                    fila(el('span', { class: 'pv-marca pv-m-dev', text: 'Con desviación' }), 'Se verificó con datos distintos a la solicitud; el coordinador decidió en el acto.')
                ])
            ])
        ]));
        c.appendChild(det);
    }

    function pintar() {
        pintarVistas(); pintarExclusa(); pintarCupos(); pintarRapido();
        var n = datos.filter(pasa).length, cu = document.getElementById('pv-cuenta');
        if (cu) cu.textContent = n + (n === 1 ? ' entrega' : ' entregas') + (filtro.rap || filtro.q || filtro.emp || filtro.est || filtro.fec ? ' con los filtros' : ' en el rango');
        cal.textContent = '';
        if (vista === 'SEMANA') pintarSemana(); else if (vista === 'DIA') pintarDia(); else pintarMes();
    }

    function delDia(texto) { return datos.filter(function (e) { return e.fecha === texto && pasa(e); }); }

    function pintarSemana() {
        var fin = sumar(ancla, 6);
        titulo.textContent = ancla.getDate() + ' ' + MESES[ancla.getMonth()].slice(0, 3) + ' – ' + fin.getDate() + ' ' + MESES[fin.getMonth()].slice(0, 3) + ' ' + fin.getFullYear();
        var cont = el('div', { class: 'pv-semana' });
        for (var i = 0; i < 7; i++) {
            var f = sumar(ancla, i), t = aTexto(f), lista = delDia(t);
            var col = el('section', { class: 'pv-dia' + (t === hoy ? ' hoy' : ''), 'aria-label': DIAS[i] + ' ' + f.getDate() }, [
                el('div', { class: 'pv-dia-h' }, [el('span', { text: DIAS[i] + ' ' + f.getDate() }), el('small', { text: lista.length ? lista.length + (lista.length === 1 ? ' entrega' : ' entregas') : '' })])
            ]);
            if (!lista.length) col.appendChild(el('div', { class: 'pv-vacio', text: 'Sin entregas' }));
            else { var rejilla = el('div', { class: 'pv-rejilla' }); lista.forEach(function (e) { rejilla.appendChild(tarjeta(e)); }); col.appendChild(rejilla); }
            cont.appendChild(col);
        }
        cal.appendChild(cont);
    }

    function pintarDia() {
        var t = aTexto(ancla), lista = delDia(t), i = (ancla.getDay() + 6) % 7;
        titulo.textContent = DIAS[i] + ' ' + ancla.getDate() + ' de ' + MESES[ancla.getMonth()] + ' ' + ancla.getFullYear();
        var col = el('section', { class: 'pv-dia' + (t === hoy ? ' hoy' : ''), 'aria-label': titulo.textContent }, [
            el('div', { class: 'pv-dia-h' }, [el('span', { text: t === hoy ? 'Hoy' : '' }), el('small', { text: lista.length ? lista.length + (lista.length === 1 ? ' entrega' : ' entregas') : '' })])
        ]);
        if (!lista.length) col.appendChild(el('div', { class: 'pv-vacio', text: 'Sin entregas' }));
        else { var rejilla = el('div', { class: 'pv-rejilla' }); lista.forEach(function (e) { rejilla.appendChild(tarjeta(e)); }); col.appendChild(rejilla); }
        cal.appendChild(el('div', { class: 'pv-semana' }, [col]));
    }

    function pintarMes() {
        titulo.textContent = MESES[ancla.getMonth()] + ' ' + ancla.getFullYear();
        var cont = el('div', { class: 'pv-mes' }), r = rangoVisible(), f = aFecha(r.desde), fin = aFecha(r.hasta);
        DIAS.forEach(function (n) { cont.appendChild(el('div', { class: 'pv-mes-dow', text: n })); });
        for (; f <= fin; f = sumar(f, 1)) {
            (function (dia) {
                var t = aTexto(dia), lista = delDia(t);
                var celda = el('button', { type: 'button', class: 'pv-celda' + (dia.getMonth() !== ancla.getMonth() ? ' fuera' : '') + (t === hoy ? ' hoy' : ''), 'aria-label': dia.getDate() + ' de ' + MESES[dia.getMonth()] + ': ' + lista.length + ' entregas',
                    onclick: function () { vista = 'SEMANA'; ancla = lunes(dia); var rr = rangoVisible(); if (rr.desde !== cargado.desde) cargar(); else pintar(); } },
                    [el('span', { class: 'pv-celda-n', text: String(dia.getDate()) })]);
                lista.slice(0, 3).forEach(function (e) {
                    celda.appendChild(el('span', { class: 'pv-mini' }, [el('span', { class: 'pv-punto ' + (ESTADO[estadoVisual(e)] ? ESTADO[estadoVisual(e)][2] : '') })].concat(chipsEmp(e), [el('span', { text: e.hora + ' ' + e.empresa })])));
                });
                if (lista.length > 3) celda.appendChild(el('span', { class: 'pv-mas', text: '+' + (lista.length - 3) + ' más' }));
                cont.appendChild(celda);
            })(f);
        }
        cal.appendChild(cont);
    }

    function tarjeta(e) {
        var est = ESTADO[estadoVisual(e)] || [e.estado, 'st-prog', '', ''], em = emp(e);
        // Reserva = la regla que ya existe: la entrega es la titular de la exclusa. Se mantiene hasta que Vigilancia registra la salida (el camión sale por la misma exclusa).
        var reserva = !!(exclusa && (exclusa.plazas || []).some(function (z) { return z.id === e.id; })), porSalir = reserva && e.estado === 'RECEPCIONADO';
        var marcas = el('div', { class: 'pv-marcas' });
        if (e.disponible && !e.modoIngreso && (e.estado === 'EN_ESPERA' || e.estado === 'INGRESO')) marcas.appendChild(el('span', { class: 'pv-marca pv-m-ok', text: 'Almacén listo' + (e.disponibleDesde ? ' ' + e.disponibleDesde : '') }));
        if (e.conDesviacion) marcas.appendChild(el('span', { class: 'pv-marca pv-m-dev', text: 'Con desviación' }));
        var desp = e.tipo === 'DESPACHO';
        var c = el('article', { class: 'pv-card ' + em[2] + (desp ? ' pv-despacho' : '') + ' e-' + estadoVisual(e).toLowerCase() + (reserva ? ' pv-reserva' : '') }, [
            reserva ? el('div', { class: 'pv-cinta' }, [porSalir ? 'POR SALIR · EXCLUSA OCUPADA' : 'EXCLUSA RESERVADA']) : null,
            el('div', { class: 'pv-tipo-fila' }, [el('span', { class: desp ? 'pv-tipo pv-tipo-desp' : 'pv-tipo pv-tipo-prov', title: desp ? 'Salida de productos' : 'Ingreso de mercadería de un proveedor', text: desp ? '↗ DESPACHO' : '↙ PROVEEDOR' })]),
            el('div', { class: 'pv-card-h' }, chipsEmp(e).concat([el('b', { text: e.empresa, title: e.ruc ? 'RUC del proveedor: ' + e.ruc : '' }), el('span', { class: 'pv-hora', text: e.hora })])),
            el('div', { class: 'pv-estado' }, [el('span', { class: 'pv-st ' + est[1], text: est[0] })].concat(e.modoIngreso ? [el('span', { class: 'pv-modo ' + (e.modoIngreso === 'CON' ? 'pv-modo-con' : 'pv-modo-sin'), title: e.modoIngreso === 'CON' ? 'El vehículo ingresa por la esclusa' : 'El vehículo no ingresa; las personas entran a pie', text: e.modoIngreso === 'CON' ? 'Con ingreso vehicular' : 'Sin ingreso vehicular' })] : [])),
            marcas
        ]);
        if (!marcas.firstChild) c.removeChild(marcas);
        function linea(rotulo, valor) { if (valor) c.appendChild(el('div', { class: 'pv-linea' }, [el('b', { text: rotulo + ' ' }), valor])); }
        // D-225: con varios transportistas o con ayudantes de descarga se muestra el avance por persona
        var porPersona = e.transportistas > 1 || e.ayudantes > 0;
        // D-241: solo lo útil para atender; la OC sin el prefijo, el conductor con su documento, sin repetir la empresa que recibe (ya va en la etiqueta) ni el RUC (queda en el título del proveedor)
        if (desp) {
            linea(e.sinOf ? 'Sin OF:' : 'OF:', e.sinOf ? e.descripcionDespacho : (e.numerosOf || []).join(', '));
            linea('OV:', (e.numerosOv || []).join(', '));
            linea('Orden:', (e.numerosOrden || []).join(', '));
        }
        else linea('OC:', (e.numerosOc || []).map(function (x) { return String(x).replace(/^\s*OC[\s-]*/i, ''); }).join(', '));
        linea('Solicitante:', e.solicitante);
        linea('Transporte:', e.empresaTransportista);
        linea('Conductor:', e.transportista + (e.documento ? ' · ' + e.documento : '') + (e.apoyo && !porPersona ? ' (+' + e.apoyo + ' apoyo)' : ''));
        if (e.modoIngreso === 'Y' && e.transportistas > 0) {   // D-260: el vehículo se cuenta aparte de la atención
            var porIng = Math.max(0, e.transportistas - e.dentro - e.salieron);
            linea('Vehículos:', (e.dentro + e.salieron) + ' de ' + e.transportistas + (e.transportistas === 1 ? ' ingresado' : ' ingresados') + ' · ' + e.dentro + ' dentro' + (e.salieron ? ' · ' + e.salieron + ' salió' : '') + (porIng ? ' · ' + porIng + ' por ingresar' : ''));
        }
        if (porPersona) linea('Personas:', e.transportistas + (e.transportistas === 1 ? ' conductor' : ' conductores') + ' · verificados ' + e.verificados + ' · dentro ' + e.dentro +
            (e.salieron ? ' · salieron ' + e.salieron : '') + (e.ayudantes ? ' · ' + e.ayudantes + (e.ayudantes === 1 ? ' ayudante' : ' ayudantes') + ' de descarga' : ''));
        // D-238: con varias empresas, el estado de la atención de cada una
        if (e.atencion && e.atencion.length) {
            var chips = el('span', { class: 'pv-aten' }, e.atencion.map(function (a) {
                var x = EMPRESAS[a.codigo], t = ATENCION[a.estado] || [a.estado, ''];
                return el('span', { class: 'pv-aten-i ' + t[1], title: (x ? x[0] : a.codigo) + ': ' + t[0] }, [el('span', { class: 'pv-em ' + (x ? x[2] : 'em-xx'), text: x ? x[1] : '··' }), ' ' + t[0]]);
            }));
            linea('Atención:', chips);
        }
        // D-244: quién tiene la reserva (confirmó la disponibilidad) mientras la atención no empieza; si la cedió, queda libre para tomar
        if (almacen && e.disponible && !e.inicio && (e.estado === 'EN_ESPERA' || e.estado === 'INGRESO')) linea('Reserva:', e.reservaNombre ? e.reservaNombre : el('span', { class: 'pv-cupo-n', text: 'cedida · cualquier almacenero de la empresa puede tomarla' }));
        linea('Vehículo:', [e.placa, e.marca].filter(Boolean).join(' · '));
        linea('Detalle:', e.observaciones);
        c.appendChild(el('div', { class: 'pv-resp' }, [
            // D-264: todos los almaceneros que atendieron (uno por empresa o varios); si aún no hay detalle por empresa, el último que pasó la entrega a atención
            (e.atendidoPor && e.atendidoPor.length)
                ? el('div', { class: 'pv-linea' }, [el('b', { text: (e.estado === 'EN_ATENCION' ? 'Atiende: ' : 'Atendió: ') }),
                    e.atendidoPor.map(function (a) { return a.nombre + (e.atendidoPor.length > 1 || codigos(e).length > 1 ? ' (' + a.empresas.split(',').map(function (c) { var x = EMPRESAS[c]; return x ? x[1] : c; }).join(', ') + ')' : ''); }).join(' · ')])
                : (e.efectivo ? el('div', { class: 'pv-linea' }, [el('b', { text: 'Atiende: ' }), e.efectivo]) : null)
        ]));
        var tiempos = [];
        if (e.llegada) tiempos.push((e.estado === 'INGRESO_DENEGADO' ? 'Verificado ' : 'Verificado ') + e.llegada); if (e.ingreso) tiempos.push('Ingresó ' + e.ingreso);
        if (e.inicio) tiempos.push('Atención ' + e.inicio); if (e.recepcion) tiempos.push('Culminó ' + e.recepcion);
        if (e.salida) tiempos.push('Salió ' + e.salida);
        if (e.resultado === 'CON_OBSERVACION') tiempos.push('Con observación');
        if (tiempos.length) c.appendChild(el('div', { class: 'pv-tiempos', text: tiempos.join(' · ') }));
        var acc = acciones(e);
        if (acc) c.appendChild(acc);
        var ir = enlaces(e);
        if (ir) c.appendChild(ir);
        return c;
    }

    // Accesos directos a las pantallas originales, donde se hace el trabajo con sus propias reglas. Cada pantalla abre la entrega ya aplicada.
    function enlaces(e) {
        var l = [];
        var pie = null;
        if (d.puedeSolicitar === 'Y' && e.esMia) {
            // Los mismos botones de la solicitud: Ver, Duplicar y Cancelar (solo mientras la entrega siga PROGRAMADA).
            l.push(['Ver solicitud', d.urlSolDetalle.replace('__ID__', e.id), 'Abre el detalle de su solicitud']);
            l.push(['Duplicar', d.urlSolNueva + '?reutilizar=' + e.id, 'Crea una solicitud nueva a partir de esta']);
            pie = e;
        }
        // D-243: nombres y colores propios por acción (Coordinador: Revisar solicitud / Ver solicitud (en curso) / Ver solicitud)
        if (d.puedeCoordinar === 'Y') {
            var estC = e.estado;
            var rev = estC === 'PROGRAMADO' || estC === 'EN_ESPERA';
            var cur = estC === 'INGRESO' || estC === 'EN_ATENCION' || estC === 'RECEPCIONADO';
            l.push([rev ? 'Revisar solicitud' : (cur ? 'Ver solicitud (en curso)' : 'Ver solicitud'), d.urlCoord + '?solicitud=' + e.id,
                    rev ? 'Abre la solicitud para revisarla o corregir personas en emergencia' : (cur ? 'Abre la solicitud con la entrega en curso (se consulta y se corrige en emergencia)' : 'Abre la solicitud (solo consulta)'),
                    rev ? 'pv-b-rev' : (cur ? 'pv-b-cur' : 'pv-b-ver')]);
        }
        // D-246: Almacén consulta la solicitud del proveedor (datos, personas, historial y documentos), solo lectura.
        if (almacen && !l.some(function (x) { return /^Ver solicitud|^Revisar solicitud/.test(x[0]); }))
            l.push(['Ver solicitud', d.urlSolVer.replace('__ID__', e.id), 'Abre la solicitud del proveedor y sus documentos (solo consulta)', 'pv-b-ver']);
        if (d.puedeVigilar === 'Y') {
            var sinAt = e.modoIngreso === 'SIN' && e.disponible && (e.estado === 'EN_ATENCION' || e.estado === 'INGRESO');   // D-243: sin vehículo Vigilancia sigue validando ingresos mientras Almacén atiende
            var t = { PROGRAMADO: 'Verificar datos', EN_ESPERA: 'Validar ingreso', RECEPCIONADO: 'Registrar salida', CIERRE_FORZADO: 'Registrar salida (tardía)' }[e.estado];
            var cls = { 'Verificar datos': 'pv-b-vf', 'Validar ingreso': 'pv-b-vi' }[t] || (e.estado === 'CIERRE_FORZADO' ? 'btn-warn' : 'pv-b-vs');   // la salida tardía va en ámbar, no en verde
            if (e.estado === 'EN_ESPERA' && e.transportistas > e.verificados) { l.push(['Verificar datos', d.urlVig + '?solicitud=' + e.id, 'Falta verificar a un conductor agregado', 'pv-b-vf']); }   // D-243: conductor agregado con otro ya verificado
            if (t) l.push([t, d.urlVig + '?solicitud=' + e.id, 'Abre Control de accesos con esta entrega', cls]);
            else if (sinAt) l.push(['Validar ingreso', d.urlVig + '?solicitud=' + e.id, 'Registra el ingreso de las personas (no depende de la atención de Almacén)', 'pv-b-vi']);
        }
        if (!l.length) return null;
        var ICO = { 'Ver solicitud': 'ver', 'Ver solicitud (en curso)': 'ver', 'Revisar solicitud': 'aprobar', 'Duplicar': 'reutilizar', 'Verificar datos': 'verificar', 'Validar ingreso': 'ingreso', 'Registrar salida': 'salida', 'Registrar salida (tardía)': 'salida' };
        var caja = el('div', { class: 'pv-ir' }, l.map(function (x) { return CAF.btn({ icono: ICO[x[0]], texto: x[0], titulo: x[0], clase: 'btn-sm' + (x[3] ? ' ' + x[3] : ''), href: x[1], modo: 'auto' }); }));
        l.forEach(function (x, i) { if (x[2]) caja.children[i].title = x[2]; });
        if (pie) {
            // Lo que no se puede usar no se muestra (solo aparece Cancelar cuando la solicitud todavía se puede cancelar).
            if (e.puedeCancelarSol) caja.appendChild(CAF.btn({ icono: 'cancelar', texto: 'Cancelar', titulo: 'Cancelar la solicitud', clase: 'btn-sm btn-danger-o', onclick: function () { modalCancelarSolicitud(e); } }));
        }
        return caja;
    }

    // Cancelar la solicitud (la misma confirmación y regla de «Mis solicitudes»; la base vuelve a validar).
    function modalCancelarSolicitud(e) {
        var motivo = el('textarea', { rows: '2', maxlength: '300', placeholder: 'Motivo (opcional)' });
        var err = el('p', { class: 'field-e' });
        var cuerpo = el('div', { class: 'stack' }, [el('p', { text: '¿Cancelar la solicitud ' + e.codigo + '? Sus invitados ya no podrán ingresar con ella.' }), motivo, err]);
        var env = false;
        CAF.modal('Cancelar solicitud', cuerpo, [
            { texto: 'Volver', icono: 'atras', onclick: function (c) { c(); } },
            { texto: 'Cancelar solicitud', icono: 'cancelar', tipo: 'primary', onclick: function (c) {
                if (env) return; env = true;
                CAF.pedir(d.urlSolCancelar, { method: 'POST', body: { solicitudId: e.id, motivo: motivo.value } }).then(function (r) {
                    env = false;
                    if (!r.success) { err.textContent = (r.errors && r.errors[0] && r.errors[0].message) || r.message || 'No se pudo cancelar.'; return; }
                    c(); CAF.aviso('Solicitud cancelada.'); cargar(true);
                });
            } }
        ]);
    }

    // D-263: datos de plazas de la entrega (solo existen para entregas de más de 1 vehículo con plaza en la esclusa)
    function plazaDe(e) { for (var i = 0; i < plazasVeh.length; i++) if (plazasVeh[i].solicitudId === e.id) return plazasVeh[i]; return null; }

    function modalLiberarPlaza(e, pz) {
        var cuerpo = el('div', { class: 'stack' }, [
            el('p', { class: 'pv-modal-p', text: 'La entrega reserva ' + pz.plazas + ' plazas de la esclusa. Se libera UNA para que otra entrega pueda reservarla.' }),
            el('p', { class: 'pv-modal-p', text: 'La salida real del vehículo la sigue registrando Vigilancia, que verifica las placas. Si la esclusa está llena, el siguiente camión espera a que salga uno.' })
        ]), env = false;
        CAF.modal('Liberar plaza vehicular · ' + e.empresa, cuerpo, [
            { texto: 'Volver', icono: 'atras', onclick: function (cerrar) { cerrar(); } },
            { texto: 'Liberar plaza', icono: 'ceder', tipo: 'primary', onclick: function (cerrar) {
                if (env) return; env = true;
                enviar(d.urlPlazaLiberar, { solicitudId: e.id }, { disabled: false }, cerrar).then(function () { env = false; });
            } }
        ], 'chico');
    }

    function acciones(e) {
        if (!almacen) return null;
        var caja = el('div', { class: 'pv-acc' }), hay = false;
        var ICA = { 'Liberar plaza vehicular': 'ceder', 'Tomar reserva': 'tomar', 'Confirmar disponibilidad': 'confirmar', 'Iniciar atención': 'iniciar', 'Detener atención': 'pausa', 'Reanudar atención': 'iniciar', 'Terminar atención': 'terminar' };
        // Lo que el usuario no puede hacer ahora NO se muestra (se explica con la nota pequeña de abajo, si corresponde).
        function boton(texto, fn, primario, off, ayuda, extra) {
            if (off) return;
            hay = true;
            caja.appendChild(CAF.btn({ icono: ICA[texto], texto: texto, clase: 'btn-sm' + (primario ? ' btn-primary' : '') + (extra ? ' ' + extra : ''), modo: 'texto', onclick: fn }));
        }
        // D-239/D-242: antes del ingreso, Confirmar disponibilidad; ya dentro, los botones dependen de lo que el almacenero puede hacer sobre esta entrega:
        //   Iniciar (verde) mientras queden empresas por iniciar · Detener o Reanudar (ámbar, según el estado) · Terminar (rojo).
        var sinVeh = e.modoIngreso === 'SIN' && e.disponible;                    // D-243: sin vehículo Almacén atiende sin esperar el ingreso
        var textos = [];
        // D-244: reserva cedida → «Tomar» (bloqueado con su motivo si ya tiene su cupo ocupado)
        if (e.puedeTomar) boton('Tomar reserva', function () { accionReserva(e, 'TOMAR'); }, true, false, '', 'pv-b-ini');
        else if (e.motivoTomar) { boton('Tomar reserva', null, true, true, e.motivoTomar, 'pv-b-ini'); textos.push(e.motivoTomar); }
        if (e.estado === 'PROGRAMADO' || (e.estado === 'EN_ESPERA' && !sinVeh)) {
            if (e.puedeConfirmar) boton('Confirmar disponibilidad', function () { modalConfirmar(e); }, true);
            else if (!(e.estado === 'EN_ESPERA' && e.disponible)) boton('Confirmar disponibilidad', null, true, true, motivo(e));
            if (e.puedeCeder) { hay = true; caja.appendChild(CAF.btn({ icono: 'ceder', texto: 'Ceder reserva', titulo: 'Libera su cupo para que otro almacenero de la empresa tome esta entrega', clase: 'btn-sm', modo: 'texto', onclick: function () { accionReserva(e, 'CEDER'); } })); }
        } else if (e.estado === 'EN_ESPERA' || e.estado === 'INGRESO' || e.estado === 'EN_ATENCION') {
            // D-243: lo que no se puede usar ahora se ve bloqueado (con su razón), no habilitado
            var dsp = e.tipo === 'DESPACHO';   // D-276: en un despacho Almacén «entrega» el producto
            if (e.puedeAtender) boton(dsp ? 'Iniciar entrega' : 'Iniciar atención', function () { accionAtencion(e, 'INICIAR'); }, true, false, '', 'pv-b-ini');
            else if (e.motivoIniciar) { boton(dsp ? 'Iniciar entrega' : 'Iniciar atención', null, true, true, e.motivoIniciar, 'pv-b-ini'); textos.push(e.motivoIniciar); }
            if (e.puedeDetener) boton('Detener atención', function () { accionAtencion(e, 'DETENER'); }, false, false, '', 'btn-warn');
            if (e.puedeReanudar) boton('Reanudar atención', function () { accionAtencion(e, 'REANUDAR'); }, false, false, '', 'btn-warn');
            else if (e.motivoReanudar) { boton('Reanudar atención', null, false, true, e.motivoReanudar, 'btn-warn'); textos.push(e.motivoReanudar); }
            if (e.puedeTerminar) boton(dsp ? 'Terminar entrega' : 'Terminar atención', function () { accionAtencion(e, 'TERMINAR'); }, false, false, '', 'btn-danger');
            // D-263: entrega de más de 1 vehículo con varias plazas: Almacén libera una (la salida real la sigue registrando Vigilancia)
            var pz = plazaDe(e);
            if (pz && pz.puede) boton('Liberar plaza vehicular', function () { modalLiberarPlaza(e, pz); }, false, false, '');
            if (!hay) boton('Iniciar atención', null, true, true, motivo(e) || 'Ninguna empresa de esta entrega es de las que usted atiende.', 'pv-b-ini');
            if (e.puedeCeder) { hay = true; caja.appendChild(CAF.btn({ icono: 'ceder', texto: 'Ceder reserva', titulo: 'Libera su cupo para que otro almacenero de la empresa tome esta entrega', clase: 'btn-sm', modo: 'texto', onclick: function () { accionReserva(e, 'CEDER'); } })); }
            if (e.puedeCerrar) {
                hay = true;
                caja.appendChild(CAF.btn({ icono: 'sin-atencion', texto: 'Cerrar sin atención', titulo: 'Una empresa de la entrega no será atendida (queda registrado con el motivo)', clase: 'btn-sm', modo: 'texto', onclick: function () { modalCerrarSin(e); } }));
            }
        }
        var m = textos.length ? textos[0] : ((e.estado === 'PROGRAMADO' || e.estado === 'EN_ESPERA' || e.estado === 'INGRESO') && !(e.puedeConfirmar || e.puedeAtender) ? motivo(e) : '');
        if (m) caja.appendChild(el('div', { class: 'pv-motivo', text: m }));
        return (hay || m) ? caja : null;
    }

    // D-244: ceder la reserva (con confirmación) o tomar la que cedieron
    function accionReserva(e, tipo) {
        if (tipo === 'TOMAR') { enviar(d.urlTomar, { solicitudId: e.id }, { disabled: false }, function () { }); return; }
        var cuerpo = el('div', { class: 'stack' }, [el('p', { text: 'Va a ceder su reserva de ' + e.codigo + ' (' + e.empresa + '). Quedará libre para que otro almacenero de esas empresas la tome y la inicie; usted dejará de ocupar su cupo con ella.' })]);
        var env = false;
        CAF.modal('Ceder reserva', cuerpo, [
            { texto: 'Volver', icono: 'atras', onclick: function (cerrar) { cerrar(); } },
            { texto: 'Ceder reserva', icono: 'ceder', tipo: 'primary', onclick: function (cerrar) { if (env) return; env = true; enviar(d.urlCeder, { solicitudId: e.id }, { disabled: false }, cerrar).then(function () { env = false; }); } }
        ]);
    }

    function motivo(e) {
        if (e.motivoBloqueo) return e.motivoBloqueo;
        if (e.estado === 'PROGRAMADO') return 'Vigilancia aún no verifica los datos del proveedor.';
        if (e.estado === 'EN_ESPERA') return e.disponible ? 'Esperando que Vigilancia valide el ingreso.' : 'No disponible por ahora.';
        if (e.estado === 'INGRESO') return 'No disponible por ahora.';
        return '';
    }

    // ── acciones ─────────────────────────────────────────────────────────────────────────────
    function enviar(url, cuerpo, boton, cerrar) {
        boton.disabled = true;
        return CAF.pedir(url, { method: 'POST', body: cuerpo }).then(function (r) {
            boton.disabled = false;
            if (r.success) { CAF.aviso(r.message || 'Listo.'); cerrar(); } else { CAF.aviso(r.message || 'No se pudo completar la acción.', 'warn'); if (/ya|otra|aún|no está|no tiene/i.test(r.message || '')) cerrar(); }
            return cargar(true);
        });
    }

    function botonDe(ev) { return ev && ev.currentTarget ? ev.currentTarget : { disabled: false }; }

    // D-239/D-242/D-260: la disponibilidad no es anticipada (solo tras la verificación de Vigilancia) y Almacén decide si el vehículo ingresa o no. No se puede deshacer.
    // D-260: al abrir se consulta el estado de la esclusa. Caso B (completa): «Con ingreso vehicular» queda gris y bloqueada. Caso A (hay cupo, pero otra entrega aún tiene
    // vehículos por ingresar): tarjeta naranja con el aviso y el botón principal pasa a «Solicitar ingreso vehicular»; se espera la conformidad de ese almacenero.
    function modalConfirmar(e) {
        CAF.pedir(d.urlIngvehEstado + '?id=' + e.id).then(function (r) {
            if (!r.success) { CAF.aviso(r.message || 'No se pudo consultar el estado de la esclusa.', 'warn'); return; }
            abrirConfirmar(e, r.data || []);
        });
    }

    function abrirConfirmar(e, filas) {
        var caso = filas.length ? filas[0].caso : 'LIBRE';
        var otras = filas.filter(function (f) { return f.otraId; });
        var pend = otras.filter(function (f) { return f.solicitudEstado === 'PENDIENTE'; });
        var espera = pend.length > 0;
        var avisos = otras.filter(function (f) { return f.requiere; });
        var rechazo = otras.filter(function (f) { return f.solicitudEstado === 'RECHAZADA'; })[0];
        var bloqueada = caso === 'COMPLETA';
        var advertir = caso === 'ADVERTENCIA' && avisos.length > 0;
        // D-261: el selector de plazas solo aparece con ingreso vehicular, si la entrega tiene varios vehículos y quedan varias plazas libres; con 1 vehículo se reserva 1 plaza sin preguntar
        var vehPropios = filas.length ? filas[0].vehPropios : 1, libres = filas.length ? filas[0].plazasLibres : 1;
        var maxPlazas = Math.max(1, Math.min(vehPropios, libres));
        var pidePlazas = !bloqueada && !advertir && vehPropios > 1 && libres > 1;
        var selPlazas = null, cajaPlazas = null;
        if (pidePlazas) {
            selPlazas = el('select', { id: 'pv-plazas', 'aria-label': 'Plazas de la esclusa a reservar' });
            for (var k = 1; k <= maxPlazas; k++) selPlazas.appendChild(el('option', { value: String(k), text: k === 1 ? '1 plaza (los vehículos entran uno a uno)' : k + ' plazas (' + (k === vehPropios ? 'entran todos a la vez' : 'entran ' + k + ' a la vez') + ')' }));
            cajaPlazas = el('div', { class: 'pv-plazas', hidden: '' }, [el('label', { for: 'pv-plazas', text: 'Plazas de la esclusa a reservar' }), selPlazas,
                el('span', { class: 'pv-opcion-a', text: 'Esta entrega tiene ' + vehPropios + ' vehículos. Con más plazas entran juntos, pero las demás entregas tendrán menos cupo; puede liberar plazas luego.' })]);
        }
        var elegido = null, err = el('span', { class: 'field-e' }), cajas = [], btnPrim = null;
        function opcion(valor, titulo, ayuda, glifo, extra) {
            var inp = el('input', { type: 'radio', name: 'pv-modo', value: valor });
            var sinNo = valor === 'N' && !(e.tipo === 'DESPACHO' ? permite.despacho : permite.proveedor);   // D-279: la administración no lo permite para este tipo
            var deshab = (valor === 'Y' && bloqueada) || sinNo;
            if (deshab) inp.disabled = true;
            var lab = el('label', { class: 'pv-opcion' + (deshab ? ' pv-opcion-off' : '') + (valor === 'Y' && advertir && !deshab ? ' pv-opcion-warn' : ''), 'aria-disabled': deshab ? 'true' : 'false' },
                [inp, el('span', { class: 'pv-opcion-i', 'aria-hidden': 'true', text: glifo }), el('b', { text: titulo }), el('span', { class: 'pv-opcion-a', text: ayuda })].concat(sinNo ? [el('span', { class: 'pv-opcion-n', text: (e.tipo === 'DESPACHO' ? 'Un despacho exige ingreso vehicular.' : 'No disponible por ahora.') + ' La administración puede habilitarlo.' })] : [], extra || []));
            inp.addEventListener('change', function () { elegido = valor; err.textContent = ''; cajas.forEach(function (c) { c.classList.toggle('sel', c === lab); }); if (cajaPlazas) cajaPlazas.hidden = (valor !== 'Y'); rotularPrincipal(); });
            cajas.push(lab); return lab;
        }
        var extraY = [];
        if (bloqueada) {
            extraY.push(el('span', { class: 'pv-opcion-n', text: 'Esclusa completa (' + filas[0].reservas + ' de ' + filas[0].capacidad + ' plazas' + (otras.length ? ': ' + otras.map(function (f) { return f.otraCodigo; }).join(', ') : '') + ').' }));
        } else if (advertir) {
            avisos.forEach(function (f) {
                extraY.push(el('span', { class: 'pv-opcion-n' }, [el('b', { text: f.otraCodigo }), ' (' + (f.otraEmpresas || 'empresa') + ') · almacenero: ' + (f.otraAlmacenero || 'sin asignar') + ' · vehículos pendientes: ' + f.vehPorIngresar + ' de ' + f.vehTotal + '.']));
            });
            if (espera) extraY.push(el('span', { class: 'pv-opcion-n pv-esperando', text: 'Esperando conformidad de ' + pend.map(function (f) { return f.otraAlmacenero || f.otraCodigo; }).join(', ') + '.' }));
            else if (rechazo) extraY.push(el('span', { class: 'pv-opcion-n pv-rechazo', text: 'Solicitud rechazada' + (rechazo.motivoRechazo ? ': ' + rechazo.motivoRechazo : '.') }));
        }
        var cuerpo = el('div', { class: 'stack' }, [
            el('p', { class: 'pv-modal-p', text: 'Elija cómo se atenderá ' + (e.tipo === 'DESPACHO' ? 'este despacho' : 'a este proveedor') + '. Los conductores ya fueron verificados por Vigilancia.' }),
            el('div', { class: 'pv-opciones', role: 'radiogroup', 'aria-label': 'Ingreso vehicular' }, [
                opcion('Y', 'Con ingreso vehicular', 'El vehículo entra por la esclusa, que queda reservada para esta entrega hasta su salida.', '🚚', extraY),
                opcion('N', 'Sin ingreso vehicular', 'No se usa la esclusa; las personas ingresan a pie.', '🚶')])
        ]);
        if (cajaPlazas) cuerpo.appendChild(cajaPlazas);
        if (!(e.tipo === 'DESPACHO' ? permite.despacho : permite.proveedor) && !bloqueada) {   // D-279: única opción posible: queda marcada
            var ya = cuerpo.querySelector('input[value="Y"]'); if (ya) { ya.checked = true; ya.dispatchEvent(new Event('change')); }
        }
        if (advertir && !espera) cuerpo.appendChild(el('p', { class: 'pv-aviso-warn', text: 'Hay entregas con vehículos por ingresar. Para confirmar con ingreso vehicular debe solicitarlo y esperar la conformidad de su almacenero.' }));
        cuerpo.appendChild(el('p', { class: 'pv-aviso-irrev', text: advertir && elegido !== 'N' ? 'Al confirmar no se puede deshacer. Esperará la conformidad del otro almacenero.' : 'Esta decisión no se puede deshacer.' }));
        cuerpo.appendChild(err);
        var env = false;
        function rotularPrincipal() {
            if (!btnPrim) return;
            var solicitar = advertir && !espera && elegido === 'Y';
            CAF.rotular(btnPrim, solicitar ? 'confirmar' : 'confirmar', solicitar ? 'Solicitar ingreso vehicular' : 'Confirmar disponibilidad');
        }
        var botones = [{ texto: 'Volver', icono: 'atras', onclick: function (cerrar) { cerrar(); } }];
        if (espera) botones.push({ texto: 'Retirar solicitud', icono: 'cancelar', tipo: 'warn', onclick: function (cerrar) {
            if (env) return; env = true; enviar(d.urlIngvehRetirar, { solicitudId: e.id }, { disabled: false }, cerrar).then(function () { env = false; });
        } });
        botones.push({ texto: 'Confirmar disponibilidad', icono: 'confirmar', tipo: 'primary', onclick: function (cerrar) {
            if (env) return;
            if (!elegido) { err.textContent = 'Elija con o sin ingreso vehicular.'; return; }
            if (elegido === 'Y' && bloqueada) { err.textContent = 'La esclusa está completa: elija «Sin ingreso vehicular» o espere a que se libere una plaza.'; return; }
            if (elegido === 'Y' && espera) { err.textContent = 'Su solicitud espera la conformidad. Puede retirarla y elegir «Sin ingreso vehicular».'; return; }
            env = true;
            var url = elegido === 'Y' && advertir ? d.urlIngvehSolicitar : d.urlConfirmar;
            var cuerpoEnv = elegido === 'Y' && advertir ? { solicitudId: e.id } : { solicitudId: e.id, conVehiculo: elegido === 'Y', plazas: (elegido === 'Y' && selPlazas) ? parseInt(selPlazas.value, 10) : 1 };
            enviar(url, cuerpoEnv, { disabled: false }, cerrar).then(function () { env = false; });
        } });
        CAF.modal('Confirmar disponibilidad · ' + e.empresa, cuerpo, botones);
        btnPrim = document.querySelector('.modal-back:last-of-type .modal-f .btn-primary');
    }

    // D-260: al almacenero a cargo de la entrega en curso le salta un aviso Confirmar / Rechazar (una sola vez por solicitud; «Después» la deja en el aviso fijo).
    // El Coordinador de Almacén ve las solicitudes sin respuesta en el aviso fijo y puede decidir por el almacenero que no responde.
    function avisarIngresoVeh() {
        var c = document.getElementById('pv-ingveh'); if (!c) return;
        c.textContent = '';
        if (!almacen) return;
        var mias = ingresoVeh.filter(function (s) { return s.estado === 'PENDIENTE' && s.puedeDecidir; });
        var espero = ingresoVeh.filter(function (s) { return s.estado === 'PENDIENTE' && s.esSolicitante; });
        var resp = ingresoVeh.filter(function (s) { return s.estado !== 'PENDIENTE' && s.esSolicitante; });
        if (!mias.length && !espero.length && !resp.length) return;
        var caja = el('section', { class: 'aviso pv-ingveh-caja', 'aria-label': 'Solicitudes de ingreso vehicular' });
        mias.forEach(function (s) {
            caja.appendChild(el('div', { class: 'pv-ingveh-fila' }, [
                el('span', {}, [el('b', { text: s.codigo }), ' (' + (s.empresas || 'empresa') + ', ' + (s.solicitante || 'almacenero') + ') pide ingreso vehicular' + (s.esResponsable ? '' : ' · a cargo de ' + (s.responsable || 'la entrega en curso') + ' (usted decide como Coordinador de Almacén)') + '.']),
                el('button', { type: 'button', class: 'btn btn-sm btn-primary', text: 'Responder', onclick: function () { modalResponder(s); } })]));
        });
        espero.forEach(function (s) { caja.appendChild(el('div', { class: 'pv-ingveh-fila' }, [el('span', {}, [el('b', { text: s.codigo }), ' · Esperando conformidad de ' + (s.responsable || s.otraCodigo) + '.'])])); });
        resp.forEach(function (s) { caja.appendChild(el('div', { class: 'pv-ingveh-fila' }, [el('span', {}, [el('b', { text: s.codigo }), s.estado === 'CONFIRMADA' ? ' · Conforme: ya puede confirmar con ingreso vehicular.' : ' · Rechazada' + (s.motivo ? ': ' + s.motivo : '.')])])); });
        c.appendChild(caja);
        var nueva = mias.filter(function (s) { return s.esResponsable && !avisadas[s.id]; })[0];
        if (nueva && !document.querySelector('.modal-back')) { avisadas[nueva.id] = true; modalResponder(nueva); }
    }

    function modalResponder(s) {
        var motivo = el('input', { type: 'text', maxlength: '200', placeholder: 'Motivo del rechazo (opcional, corto)' }), env = false;
        var cuerpo = el('div', { class: 'stack' }, [
            el('p', { class: 'pv-modal-p' }, [el('b', { text: s.codigo }), ' (' + (s.empresas || 'empresa') + ') solicita ingreso vehicular por la esclusa. Su entrega ' + (s.otraCodigo || '') + ' tiene ' + s.vehPorIngresar + ' de ' + s.vehTotal + ' vehículos por ingresar.']),
            el('p', { class: 'pv-modal-p', text: 'Si confirma, esa entrega podrá confirmar su disponibilidad con ingreso vehicular. Si no responde, el Coordinador de Almacén puede decidir.' }),
            motivo]);
        function responder(accion, cerrar) {
            if (env) return; env = true;
            enviar(d.urlIngvehResponder, { solicitudIngresoId: s.id, accion: accion, motivo: accion === 'rechazar' ? motivo.value : null }, { disabled: false }, cerrar).then(function () { env = false; });
        }
        CAF.modal('Solicitud de ingreso vehicular', cuerpo, [
            { texto: 'Después', icono: 'atras', onclick: function (cerrar) { cerrar(); } },
            { texto: 'Rechazar', icono: 'cancelar', tipo: 'danger', onclick: function (cerrar) { responder('rechazar', cerrar); } },
            { texto: 'Confirmar', icono: 'confirmar', tipo: 'primary', onclick: function (cerrar) { responder('confirmar', cerrar); } }
        ], 'chico');
    }

    // D-242/D-267: Iniciar / Detener / Reanudar / Terminar. Iniciar SIEMPRE pide confirmar en el modal (aunque quede una sola empresa) para evitar iniciar por accidente; con una sola empresa posible, Reanudar se ejecuta de inmediato; con varias, un modal pequeño
    // deja elegir una, varias o todas. Detener y Terminar piden además un texto opcional (motivo / observación). Solo quien inició puede detener, reanudar o terminar.
    var ACC = {
        INICIAR:  { titulo: 'Iniciar atención',  flag: 'puedeAtender',     estado: 'PENDIENTE', url: 'urlAtenderEmpresas',  tipo: 'primary', vacio: 'No hay empresas pendientes que usted pueda iniciar.',
                    intro: 'Confirme las empresas cuya atención va a iniciar usted. Se inician las que tienen cupo; de las demás se le avisa.' },
        DETENER:  { titulo: 'Detener atención',  flag: 'puedeDetener',     estado: 'EN_ATENCION', url: 'urlDetenerEmpresas',  tipo: 'warn', vacio: 'No tiene empresas en atención (iniciadas por usted) para detener.',
                    intro: 'Se libera el cupo de la empresa para otra entrega urgente. Luego podrá reanudarla.', campo: ['motivo', 'Motivo (opcional)'] },
        REANUDAR: { titulo: 'Reanudar atención', flag: 'puedeReanudar',    estado: 'DETENIDA', url: 'urlReanudarEmpresas', tipo: 'warn', directo: true, vacio: 'No tiene empresas detenidas por usted para reanudar.',
                    intro: 'Elija las empresas cuya atención va a reanudar. Solo se reanuda si la empresa tiene cupo.' },
        TERMINAR: { titulo: 'Terminar atención', flag: 'puedeRecepcionar', estado: 'EN_ATENCION', url: 'urlTerminarEmpresas', tipo: 'danger', vacio: 'No tiene empresas en atención (iniciadas por usted) para terminar.',
                    intro: 'Cuando todas las empresas terminan, Vigilancia puede registrar la salida.', campo: ['observacion', 'Observación de la recepción (opcional; vacía = conforme)'] }
    };

    function accionAtencion(e, tipo) {
        var cfg = ACC[tipo];
        CAF.pedir(d.urlAtencion + '?id=' + e.id).then(function (r) {
            if (!r.success) { CAF.aviso(r.message || 'No se pudo cargar la atención.', 'warn'); return; }
            var todas = r.data.empresas || [];
            var cand = todas.filter(function (a) { return a.autorizado && a.estado === cfg.estado; });
            var libres = cand.filter(function (a) { return a[cfg.flag]; });
            if (!libres.length) {
                var m = cand.map(function (a) { return a.motivoNo; }).filter(Boolean)[0];
                CAF.aviso(m || cfg.vacio, 'warn'); return;
            }
            if (cfg.directo && cand.length === 1) { enviar(d[cfg.url], { solicitudId: e.id, empresasIds: [libres[0].id] }, { disabled: false }, function () { }); return; }
            modalAtencion(e, tipo, cfg, cand);
        });
    }

    function modalAtencion(e, tipo, cfg, cand) {
        var cuerpo = el('div', { class: 'stack' }), checks = [], extra = null, env = false, err = el('span', { class: 'field-e' });
        cuerpo.appendChild(el('p', { class: 'pv-modal-p', text: cfg.intro }));
        var libres = cand.filter(function (a) { return a[cfg.flag]; }), varias = cand.length > 1;
        if (varias && libres.length > 1) {
            var todas = el('input', { type: 'checkbox' });
            cuerpo.appendChild(el('label', { class: 'pv-opc pv-opc-todas' }, [todas, el('b', { text: 'Todas' })]));
            todas.addEventListener('change', function () { checks.forEach(function (c) { if (!c.disabled) c.checked = todas.checked; }); });
        }
        cand.forEach(function (a) {
            var x = EMPRESAS[a.codigo], ok = !!a[cfg.flag];
            var c = el('input', { type: 'checkbox', value: String(a.id) }); c.checked = ok && cand.length === 1; c.disabled = !ok; checks.push(c);
            var fila = el('label', { class: 'pv-opc' + (ok ? '' : ' off') }, [c, el('span', { class: 'pv-em ' + (x ? x[2] : 'em-xx'), text: x ? x[1] : '··' }), el('span', { text: a.nombre })]);
            if (!ok && a.motivoNo) fila.appendChild(el('span', { class: 'pv-opc-n', text: a.motivoNo }));
            cuerpo.appendChild(fila);
        });
        if (cfg.campo) { extra = el('textarea', { rows: '2', maxlength: '500', placeholder: cfg.campo[1] }); cuerpo.appendChild(extra); }
        // D-263: casilla opcional «Liberar plaza vehicular» (solo al terminar, con más de 1 vehículo y plazas por liberar). Con 2+ vehículos dentro se listan sus placas.
        var pzT = tipo === 'TERMINAR' ? plazaDe(e) : null, libPlaza = null;
        if (pzT && pzT.puede) {
            libPlaza = el('input', { type: 'checkbox' });
            cuerpo.appendChild(el('label', { class: 'pv-opc pv-opc-plaza' }, [libPlaza, el('b', { text: 'Liberar plaza vehicular' }), el('span', { class: 'pv-opc-n', text: 'Opcional. Libera una plaza de la esclusa; Vigilancia registra la salida real.' })]));
            var lista = el('div', { class: 'pv-placas' }); cuerpo.appendChild(lista);
            CAF.pedir(d.urlVehiculos + '?id=' + e.id).then(function (rv) {
                var dentro = (rv.success ? rv.data || [] : []).filter(function (v) { return v.estado === 'DENTRO'; });
                if (dentro.length < 2) return;
                lista.appendChild(el('span', { class: 'pv-placas-t', text: 'Vehículos dentro ahora:' }));
                dentro.forEach(function (v) { lista.appendChild(el('span', { class: 'pv-placa', text: (v.placa || 'sin placa') + ' · ' + v.nombre })); });
            });
        }
        cuerpo.appendChild(err);
        CAF.modal(cfg.titulo + ' · ' + e.empresa, cuerpo, [
            { texto: 'Volver', icono: 'atras', onclick: function (cerrar) { cerrar(); } },
            { texto: cfg.titulo, tipo: cfg.tipo, onclick: function (cerrar) {
                if (env) return;
                var ids = checks.filter(function (c) { return c.checked && !c.disabled; }).map(function (c) { return +c.value; });
                if (!ids.length) { err.textContent = 'Elija al menos una empresa.'; return; }
                var body = { solicitudId: e.id, empresasIds: ids };
                if (cfg.campo) body[cfg.campo[0]] = extra.value;
                if (libPlaza && libPlaza.checked) body.liberarPlaza = true;
                env = true; enviar(d[cfg.url], body, { disabled: false }, cerrar).then(function () { env = false; });
            } }
        ], 'chico');
    }

    // D-238/D-242: una empresa de la entrega no será atendida (motivo de la lista; detalle obligatorio si es «Otro»)
    function modalCerrarSin(e) {
        var cuerpo = el('div', { class: 'stack' }, [el('p', { class: 'pv-modal-p', text: 'Cargando…' })]), env = false, empSel = null, motSel = null, det = null, err = el('span', { class: 'field-e' });
        CAF.pedir(d.urlAtencion + '?id=' + e.id).then(function (r) {
            cuerpo.textContent = '';
            if (!r.success) { cuerpo.appendChild(el('p', { class: 'field-e', text: r.message || 'No se pudo cargar.' })); return; }
            var libres = (r.data.empresas || []).filter(function (a) { return a.puedeCerrar; }), motivos = r.data.motivos || [];
            if (!libres.length) { cuerpo.appendChild(el('p', { class: 'pv-modal-p', text: 'No hay empresas que usted pueda cerrar sin atención.' })); return; }
            empSel = el('select', {}, libres.map(function (a) { return el('option', { value: String(a.id), text: a.nombre }); }));
            motSel = el('select', {}, [el('option', { value: '', text: '— Elija el motivo —' })].concat(motivos.map(function (m) { return el('option', { value: String(m.id), text: m.texto, 'data-otro': m.otro ? 'Y' : 'N' }); })));
            det = el('textarea', { rows: '2', maxlength: '300', placeholder: 'Detalle (obligatorio si elige «Otro»)' });
            cuerpo.appendChild(el('p', { class: 'pv-modal-p', text: 'La empresa no será atendida en esta entrega. Queda registrado con el motivo.' }));
            if (libres.length > 1) cuerpo.appendChild(el('label', { class: 'field' }, [el('span', { class: 'field-l', text: 'Empresa' }), empSel]));
            cuerpo.appendChild(el('label', { class: 'field' }, [el('span', { class: 'field-l', text: 'Motivo' }), motSel])); cuerpo.appendChild(det); cuerpo.appendChild(err);
        });
        CAF.modal('Cerrar sin atención · ' + e.empresa, cuerpo, [
            { texto: 'Volver', icono: 'atras', onclick: function (cerrar) { cerrar(); } },
            { texto: 'Cerrar sin atención', icono: 'sin-atencion', tipo: 'danger', onclick: function (cerrar) {
                if (env || !motSel) return;
                if (!motSel.value) { err.textContent = 'Elija el motivo.'; return; }
                if (motSel.options[motSel.selectedIndex].getAttribute('data-otro') === 'Y' && det.value.trim().length < 3) { err.textContent = 'Describa el motivo.'; return; }
                env = true; enviar(d.urlCerrarSin, { solicitudId: e.id, empresaId: +empSel.value, motivoId: +motSel.value, detalle: det.value }, { disabled: false }, cerrar).then(function () { env = false; });
            } }
        ], 'chico');
    }

    function modalAsignar(e) {
        var sel = el('select', {}, [el('option', { value: '', text: 'Cargando…' })]);
        var cuerpo = el('div', { class: 'stack' }, [
            el('label', { class: 'field' }, [el('span', { class: 'field-l', text: 'Responsable de atención programado' }), sel,
                el('span', { class: 'field-h', text: 'Es informativo: cualquier trabajador de Almacén autorizado puede atender, esté o no asignado.' })])
        ]);
        var listo = false, env = false;
        CAF.pedir(d.urlResponsables).then(function (r) {
            sel.textContent = '';
            sel.appendChild(el('option', { value: '', text: '— Sin responsable programado —' }));
            if (!r.success) { CAF.aviso(r.message || 'No se pudo cargar al personal de Almacén.', 'warn'); return; }
            (r.data || []).forEach(function (p) {
                var o = el('option', { value: String(p.id), text: p.nombre + (p.cargo ? ' · ' + p.cargo : '') });
                if (e.programadoId === p.id) o.selected = true;
                sel.appendChild(o);
            });
            listo = true;
        });
        CAF.modal('Responsable de atención · ' + e.empresa, cuerpo, [
            { texto: 'Cancelar', onclick: function (cerrar) { cerrar(); } },
            { texto: 'Guardar', tipo: 'primary', onclick: function (cerrar) {
                if (!listo || env) return; env = true;
                enviar(d.urlProgramar, { solicitudId: e.id, personalId: sel.value ? +sel.value : null }, { disabled: false }, cerrar).then(function () { env = false; });
            } }
        ]);
    }

    // ── arranque ─────────────────────────────────────────────────────────────────────────────
    document.getElementById('pv-ant').addEventListener('click', function () { navegar(-1); });
    document.getElementById('pv-sig').addEventListener('click', function () { navegar(1); });
    document.getElementById('pv-hoy').addEventListener('click', irHoy);
    document.getElementById('pv-act').addEventListener('click', function () { cargar().then(function () { CAF.aviso('Calendario actualizado.'); }); });
    // Sin tiempo real (IIS/WebSocket sin confirmar): se vuelve a consultar cada 10 s mientras la pestaña está a la vista y sin ventanas abiertas.
    CAF.autoRefrescar(function () { if (ancla) cargar(true); }, 10);
    pintarVistas(); pintarFiltros(); pintarLeyenda();
    cargar();
})();
