# Entrega D-282 · Alias de correo personales

Aplicar con `restaurar_bd.ps1` (SQL nuevo: `51_ALTER_CORREO_ALIAS.sql`, `SP_CAF_CORREO_ALIAS_ALL.sql`) y copiar los archivos del ZIP respetando carpetas.

## Qué verá
- Menú **Personalización → Alias de correo**: crear, editar y eliminar alias (nombre + hasta 100 correos; se puede pegar una lista completa). Cada usuario ve solo los suyos.
- En «Correos en copia» (solicitudes y demás campos con el selector de correos): al escribir el nombre aparece el alias primero (👥, «Alias · N correos»); al elegirlo se agregan todos sus correos como etiquetas, que se pueden quitar una a una.
- Importante: el alias se **expande al elegirlo**. La solicitud guarda los correos individuales; si luego cambia el alias, las solicitudes ya creadas no cambian.

## Probado
- Reconstrucción completa de la BD y todas las suites SQL, incluida la nueva `PRUEBAS_FASE1_CORREO_ALIAS.sql` (18/18: validaciones, unicidad por usuario, aislamiento entre usuarios, edición, baja, reutilizar nombre).
- `node --check` y prueba en DOM simulado (jsdom): el alias aparece primero al escribir, al elegirlo agrega sus correos, la pantalla lista y abre el formulario.
## NO probado
- **C# sin compilar**; nada visto en navegador; que el menú «Personalización» se vea como se espera con distintos roles activos; HANA.
