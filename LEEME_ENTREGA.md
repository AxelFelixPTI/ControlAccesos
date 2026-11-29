# Entrega D-279 · Despacho: ajustes de la revisión

Aplicar con `restaurar_bd.ps1` (hay SQL nuevo: `48_ALTER_DESPACHO_AJUSTES.sql` y `SP_CAF_SOLICITUD_EMPRESA_TRANSPORTE_ALL.sql`; cambian varios SP) y copiar los archivos del ZIP respetando carpetas.

## Qué verá
- Calendario siempre en vista **Día**; barra fija al pie con filtros rápidos y contadores (Almacén: En espera / En atención / Pausado; Vigilancia: Programado / Atención culminada; todos: Ocupa exclusa).
- Estado «Atención culminada». Tarjetas de proveedor y despacho claramente distintas.
- Formulario: «Datos principales» con empresa de transporte (nombre + RUC, opcional, autocompletado desde empresas ya registradas); despacho sin OF; OV/orden y contacto retráctiles (también en proveedor); transporte con todas las opciones y campo «Servicio» (Cabify).
- Confirmar disponibilidad: «Sin ingreso vehicular» bloqueado en despacho mientras el parámetro lo prohíba.

## Probado
- Reconstrucción completa de la BD y todas las suites SQL (Despacho 116/116, escritura 1037/1037, permisos 45/45, etc.; la falla conocida de orden en Lectura pasa al repetir).
- `node --check` de todos los JS y prueba del formulario en un DOM simulado (jsdom): opciones de transporte, sin OF, RUC obligatorio con nombre, contacto.
## NO probado
- **C# sin compilar** (sin dotnet). Nada visto en navegador (barra fija, estilos, modal). Correos; HANA.
## Falta
- Pantalla de transporte por empresa y de parámetros nuevos, plantillas de correo (P-181), asignar licencia `LIC_CAF_COORD_DESPACHO`.
