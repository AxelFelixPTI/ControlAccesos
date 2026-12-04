# Entrega D-288 · Archivos en Google Drive (con respaldo provisional en la base)

## Qué cambia
Los adjuntos de las solicitudes y los documentos de ingreso pueden guardarse en Google Drive (carpetas `ControlAccesos/Adjuntos` y `ControlAccesos/DocumentosIngreso`). Todo archivo se guarda primero en la base; si Drive está activo se pasa a Drive, y si Drive falla queda en la base con aviso y se traslada después. Por defecto todo sigue en la base.

## Cómo aplicarlo
1. **Base nueva:** `./restaurar_bd.ps1 -Database <base> -Crear` (descubre el script 53 y los SP nuevos).
2. **Base ya usada:** ejecutar una vez `Docs_Modulos/HITO_02_.../00_BD/53_ALTER_ARCHIVOS_DRIVE.sql` y luego `./restaurar_bd.ps1 -Database <base> -SoloRutinas`.
3. **Activar Drive** (variables de entorno, nunca en archivos): `Archivos__Modo=GoogleDrive`, `Archivos__Drive__ClientId`, `Archivos__Drive__ClientSecret`, `Archivos__Drive__RefreshToken`. Sin `Archivos__Modo` todo sigue en la base.
4. Administración → Catálogos → «Archivos y Google Drive»: ver cuántos archivos hay en cada lugar y «Trasladar a Drive» los que sigan en la base.

## Aviso importante
Con la app de Google en modo Prueba el token de renovación caduca a los 7 días: si Drive deja de responder, generar otro en el OAuth Playground y actualizar `Archivos__Drive__RefreshToken`.

## Probado / no probado
Ver D-288 en `DECISIONES_ARRANQUE.md`. Suites SQL en verde (ESCRITURA 1058/1058; LECTURA 216/217 por la prueba 185 ya conocida), compilación sin errores y subida/lectura reales contra Drive. Falta recorrer la web en navegador (P-192).
