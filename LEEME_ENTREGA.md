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

## Ajuste D-288b · Subcarpetas en Drive
- Adjuntos: `ControlAccesos/Adjuntos/SOL-00512 - EMPRESA - Tipo de ingreso - 2026-12-04` (contratista: `fecha a fecha`). Documentos de ingreso: `ControlAccesos/DocumentosIngreso/2026-12-04`.
- Si la carpeta de la solicitud ya existe, solo se agrega el archivo; si cambió la empresa o las fechas, se renombra.
- Para aplicarlo en una base existente: `restaurar_bd.ps1 -SoloRutinas` (función nueva `ERP_CAF_ARCHIVO_CARPETA_SOLICITUD`; sin script nuevo).
- Probado: compilación, nombres en PostgreSQL y Drive real (reutiliza y renombra). Falta: correo con adjuntos en Drive, documentos de ingreso en navegador, ESCRITURA en base limpia.

## Ajuste D-288c · Visor de documentos
- Botón «Ver» en adjuntos y documentos de ingreso: PDF e imágenes se previsualizan (anterior/siguiente, abrir en otra pestaña, descargar); Word/Excel solo se descargan. Sin cambios de base de datos.

## Ajuste D-289 · Reenvío manual con documentos y archivos extra
- **Script nuevo (una vez por base): `54_ALTER_CORREO_ADJUNTOS.sql`**, y luego `restaurar_bd.ps1 -SoloRutinas` (cambia la firma de `ERP_CAF_SOLICITUD_CORREO_REENVIAR`; nuevas `ERP_CAF_CORREO_ADJUNTO_*`).
- La ventana «Reenviar correo» ahora ofrece «Incluir los documentos de la solicitud» y «Archivos adicionales para este correo»; la casilla de destinatarios es más visible.
