# Entrega D-286b · Nombres de personas en mayúsculas (complemento de D-286)

Se aplica **encima** de la entrega D-286. No hay script de tablas nuevo.

## Qué cambia
Conductores, visitantes de todo tipo, ayudantes, contacto/responsable y nombre del transportista se guardan **en mayúsculas** (y se escriben así en pantalla):
- Persona externa: apellido paterno, materno y nombres (alta, edición y corrección de emergencia).
- Nombre o razón social del transportista (crear proveedor, despacho, transportistas y agregar persona).
- Contacto/responsable de la entrega y del contratista (ya iba en D-286).

**No incluye** (decisión pendiente P-189): usuarios del sistema, personal interno, y dirección, marca y licencia del transportista. Los datos ya guardados no se cambian.

## Cómo aplicarlo
- Base ya usada: `./restaurar_bd.ps1 -SoloRutinas` (o `scripts/restaurar_bd.sh --rutinas`). Sin recrear la base.
- Copiar los archivos del ZIP sobre el repo y recompilar (solo cambian dos JS).

## Probado
- **SQL (base nueva desde cero):** todas las suites en verde: HITO1 143/143, DESPACHO 130/130, ESCRITURA 1037/1037, LECTURA 217/217 (la primera corrida tras reconstruir puede dar 216/217; la repetición da 217), HITO3 100 y 140, HITO4 151 y 115, VENCIDA 94, ROLES 28, PERMISOS 48, ALIAS 18, REENVÍO 37. Se actualizaron expectativas que comparaban nombres en minúsculas (11 pruebas) y los filtros `LIKE 'Apellido…'` del reporte.
- **jsdom:** los campos apellido paterno, materno y nombres de «formPersona» pasan a mayúsculas al escribir; sigue en verde la prueba de D-286 (21 comprobaciones).
## NO probado
- Navegador real; el campo «nombre» del transportista en la pantalla (solo se revisó que el JS compila); el C# (este complemento no lo cambia).
