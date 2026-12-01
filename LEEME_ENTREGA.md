# Fix D-284 · Correo con todas las fechas de la franja del contratista

Aplicar: `restaurar_bd.ps1 -Database TU_BASE -SoloRutinas` (cambia `ERP_CAF_CORREO_SOLICITUD_DATOS`, que gana la columna `Dias_Texto`) y copiar los archivos del ZIP respetando carpetas. Sin script de tablas nuevo.

## Qué cambia
- El correo de un contratista con varios días muestra «Días de servicio (2): 30/11/2026, 01/12/2026 · ingreso aprox. 08:00» en lugar de solo la primera fecha. Un solo día: igual que antes.
- La lista y el detalle en pantalla ya mostraban el rango; no se tocaron.

## Probado
- Con el demo cargado, la función devuelve las fechas de las franjas de 2 y 3 días (SOL-00452: 26/11, 27/11) y vacío en las demás; todas las suites SQL pasan (Lectura 217/217 al repetir, la falla de orden conocida).
## NO probado
- **C# sin compilar** (`PlantillaCorreo.cs`, `Repo_Correo.cs`, `Dto_Correo_Solicitud.cs`); no vi el correo renderizado. Los correos ya enviados no cambian: use «Reenviar correo» para verlo.
