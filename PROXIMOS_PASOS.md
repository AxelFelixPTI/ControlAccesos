# PROXIMOS_PASOS.md · Control de Accesos · Grupo Trianon

Fecha: 2026-12-03. Complementa `ESTADO_PROYECTO.md` y `CLAUDE.md`.

## 1. Última tarea trabajada

**D-286b — nombres de personas en mayúsculas** (conductores, ayudantes, visitantes, contacto responsable, nombre del transportista). Entregada y con todas las suites SQL en verde. No hay trabajo a medias.

Antes: D-286 (reglas del formulario) y D-285 (envío por Resend y guía Render/Neon). En paralelo, el usuario estaba probando Resend en local (variables de entorno ya configuradas; reenvío manual a la cuenta de Resend vía `Correo:RedirigirA`).

## 2. Completado en esta etapa

- Resend por API HTTPS, modo `Correo:Modo=Resend`, `render.yaml`, guía de despliegue.
- Reglas de formulario D-286 (script 52 + SP + .NET + JS + 13 pruebas).
- Mayúsculas en nombres de personas (D-286b).
- Respuestas aclaratorias: retención/intervalo de correo, `RedirigirA`, límites de Resend, pegado múltiple de OF/OV/OC y modelo analítico propuesto.

## 3. Falta implementar

1. **D-287** (acordado, sin iniciar) — tabla hija `CAF_Solicitud_Documento`:
   - Columnas propuestas: `ID`, `ID_Solicitud` (FK), `Tipo` (OC/OF/OV/ORDEN), `Numero` (normalizado), `Orden`, `Eliminado` + auditoría; índices `(Tipo, Numero)` y `ID_Solicitud`; único por solicitud.
   - Migrar el texto existente; los SP escriben la tabla hija **y mantienen** las columnas de texto unidas durante la transición.
   - Subir el límite (propuesto 50) en JS y SP; ampliar VARCHAR(200)→~2000 donde corresponda.
   - Pegado múltiple (separadores coma/espacio/salto de línea/Excel) con campo que crece en alto (chips con wrap y contador).
   - SP de conteo/reporte por rango de fechas, tipo y empresa; pantalla de reporte/Excel **no confirmada** por el usuario.
   - Compatible con HANA.
2. **Entrega C (P-98):** el Coordinador corrige personas de una solicitud ya aprobada.
3. **Entrega D:** P-96 (móvil) y P-97 (cambio de rol).
4. **Entrega E:** P-95 hilo de correo y «responder a todos» (Resend: cabeceras de hilo no verificadas).
5. Pantalla de transporte por empresa y plantillas de correo de despacho (P-181).
6. Asignar licencia `LIC_CAF_COORD_DESPACHO` a coordinadores.
7. Otros: P-175 «Ceder atención», P-125 tiempo real, P-145, P-133; migración a HANA.

## 4. Archivos involucrados

- **D-287 (previsible):** nuevo `NN_CAF_SOLICITUD_DOCUMENTO.sql` (siguiente número libre tras 52 — revisar carpeta), SP `SP_CAF_SOLICITUD_ALL.sql`, `SP_CAF_SOLICITUD_DESPACHO_ALL.sql`, `SP_CAF_SOLICITUD_PROVEEDOR_DATOS_ALL.sql`, SP de lectura (`LECTURA_ALL`), `SP_CAF_CORREO_PLANTILLA_ALL.sql`, `PlantillaCorreo.cs`, `Dto_Despacho.cs`/`Dto_Solicitud_*`, `Repo_Solicitud.cs`, `wwwroot/js/solicitudes/comun.js` (`ofCampo`, `ovCampo`, validación, normalización), `nueva.js`, `detalle.js`, `PRUEBAS_FASE1_HITO2_DESPACHO.sql` y `…ESCRITURA.sql`, `restaurar_bd` (autodescubre).
- **Resend/correo:** `EnviadorResend.cs`, `OpcionesCorreo.cs`, `ServiciosControlAccesos.cs`, `render.yaml`, `GUIA_DESPLIEGUE_RENDER_NEON_RESEND.md`.
- **Mayúsculas (P-189, si se amplía):** `usuarios.js`, `personal.js`, SP de usuario/personal, SP de transportista.
- Documentación a actualizar en cada entrega: `DECISIONES_ARRANQUE.md`, `Docs_Cerebro/WORKING_CONTEXT.md`, `PENDIENTES_VALIDACION.md`, `LEEME_ENTREGA.md`, `INDICE_CODIGO.md`, `COMMIT_MESSAGE.txt`.

## 5. Errores y riesgos pendientes

- **C# sin compilar** (acumulado desde varias entregas) → compilar primero: `dotnet build src/ControlAccesos.slnx`.
- **Web sin verificación en navegador** → recorrer: solicitud de despacho (OF/OV, sin OF, OTRO), contratista (correo opcional, teléfono obligatorio), campos en mayúsculas, pantalla de Parámetros (fila «Despacho sin OF · empresa»).
- Flaky HITO2_LECTURA 216/217 en la primera corrida.
- P-189 (alcance de mayúsculas), P-190 (empresa nueva sin parámetro), P-187/P-188/P-191 (Resend real, Render dormido, verificación visual).
- Datos antiguos en minúsculas no se convierten (decidir si se necesita un script de normalización).
- Confirmar que las entregas D-276…D-286b están en `main-remoto` y que la BD (local/Neon) tiene los scripts hasta el 52.

## 6. Próxima tarea recomendada

1. **Sanear la base de código con Claude Code (sin cambiar funcionalidad):** `git log` + contrastar con `DECISIONES_ARRANQUE.md`; `dotnet build`; corregir errores de compilación mínimos; reconstruir una base nueva y correr todas las suites `PRUEBAS_FASE1_*`; arrancar la web y hacer el recorrido de navegador de la sección 5. Entregar como commit propio.
2. Probar Resend en local con `Correo:RedirigirA` (reenvío manual) y registrar el resultado en P-187.
3. Luego **D-287** (el usuario ya aprobó la idea de la tabla hija). Antes de codificar, presentar el plan y confirmar con el usuario: máximo por campo (propuesta 50), tipos a cubrir (OC/OF/OV/orden) y si quiere pantalla de reportes o solo la preparación de la BD.
4. Después, el orden del encargo original: **Entrega C (P-98) → D (P-96/P-97) → E (P-95)**.
