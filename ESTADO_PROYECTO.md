# ESTADO_PROYECTO.md · Control de Accesos · Grupo Trianon

Fecha del handoff: 2026-12-03. Última decisión registrada: **D-286b** (nombres de personas en mayúsculas). Fuente completa y vigente: `DECISIONES_ARRANQUE.md` y `Docs_Cerebro/WORKING_CONTEXT.md`. Este documento es un resumen; ante discrepancia manda el repositorio.

> Nota de procedencia: este resumen se preparó desde la sesión de chat y una copia de trabajo del repo cuyo último commit visible era D-275. Las entregas D-276 a D-286b se entregaron por ZIP; el usuario confirmó haber aplicado y subido A y B (mejoras iniciales) pero **no se verificó en esa copia que D-276…D-286b estén ya en `main-remoto`**. Primer paso: `git log` y comparar con `DECISIONES_ARRANQUE.md`.

## 1. Implementado (por módulo)

Etapa 1 = visitante externo, cuatro tipos de acceso: **Proveedor**, **Contratista**, **Visitante normal** y **Despacho**.

- **Base y catálogos (Hito 0/1):** seguridad, usuarios, licencias/permisos, personal, sedes/empresas/zonas, catálogos administrables, persona externa, parámetros del administrador (pantalla Catálogos/Parámetros), tipos y subtipos de ingreso administrables (D-232), checklist de portería administrable (D-230).
- **Solicitud y aprobación (Hito 2):** crear/editar/aprobar/rechazar/corregir solicitudes; coordinación; «Mis solicitudes»; adjuntos; Proveedor con transportistas y ayudantes múltiples (D-223/D-225); Contratista por franja de días (`CAF_Solicitud_Dia`, D-227); correcciones de emergencia y agregar persona con rol (D-215, D-226); dashboard de proveedor y calendario con refresco automático.
- **Portería/Vigilancia (Hito 3):** verificación, ingreso, retiro y salida por persona o en grupo con un solo checklist (D-225, D-275: equipos/herramientas por persona, RN-14 intacta); exclusa con capacidad configurable (`EXCLUSA_CAPACIDAD`); desviaciones; cierre forzado del día (`CierreProveedorWorker`, D-218).
- **Almacén:** atención por empresa, cupos (`CUPO_EMPRESA:<codigo>`, D-281), coordinación de ingreso vehicular entre almaceneros (D-260), plazas por entrega y liberación temprana (D-261/D-263), «Cerrar sin atención» (D-259/D-266), historial de Almacén (D-273/D-274), «Atendido por» (D-264), documentos de ingreso (D-265, D-269, D-272).
- **Incidencias y reportes (Hito 4):** incidencias (incl. post-salida por parámetro `INCIDENCIA_POST_SALIDA`, D-257), reportes con CSV/impresión.
- **Despacho (D-276…D-286):** flujo completo en SQL (script 46–48, 52); capa .NET/web (D-278/D-279); transportes `SERVICIO_APP|PROPIO_CLIENTE|CONTRATADO|OTRO` con configuración por empresa (`CAF_Despacho_Config_Empresa.Transportes_Permitidos`); reglas D-286: al menos un OF u OV (o «sin OF» solo si `DESPACHO_SIN_OF:<EMPRESA>`=Y: Power Technology y Trianon Ascensores), OTRO con detalle libre 3–200 car., contacto de contratista con teléfono obligatorio y correo opcional.
- **Roles y correo:** roles compuestos (D-280), alias de correo (D-282), licencias nuevas (`LIC_CAF_COORD_ALMACEN`, `LIC_CAF_COORD_DESPACHO`, `LIC_CAF_CONFIGURACION`, `LIC_CAF_DOC_INGRESO_CONSULTA`…).
- **Correo:** plantillas por tipo (`PlantillaCorreo`, `SP_CAF_CORREO_PLANTILLA_ALL.sql` V1.4), cola con reintentos, `CorreoWorker`, reenvío manual, nota de estado del correo (D-254), envío automático como parámetro (`CORREO_ENVIO_AUTOMATICO`, defecto **N**, D-271).
- **Ayuda:** bombilla por pantalla con manual (5 pantallas piloto) y ficha técnica generada (D-256).
- **Mayúsculas (D-286/D-286b):** empresa, contacto, detalles libres, nombres/apellidos de personas externas y transportista se guardan en MAYÚSCULAS (SQL `UPPER(TRIM())` + JS `SOL.mayus`).

## 2. Planificado / NO implementado

- **D-287 (acordado, sin empezar):** tabla hija `CAF_Solicitud_Documento` para OC/OF/OV/orden por solicitud (analítica y conteos), ampliar el límite de valores y soportar pegado múltiple desde Excel/documentos con campo que crece en alto (chips con salto de línea).
- **Entrega C (P-98):** el Coordinador corrige personas de una solicitud ya aprobada.
- **Entrega D (P-96 móvil, P-97 cambio de rol)** y **Entrega E (P-95 hilo de correo y «responder a todos»).**
- Pantalla de transporte por empresa (UI) y plantillas de correo de despacho (P-181); «Ceder atención» (P-175); tiempo real (P-125); pantalla para hora de corte (P-145); «No se presentó» automático (P-133); asignar licencia `LIC_CAF_COORD_DESPACHO` a coordinadores.
- Migración real a **SAP HANA** (traducir scripts, ver T-39, `(VALUES …)` del script 05).

## 3. Decisiones técnicas importantes (no cambiar sin aprobación)

- D-01/D-02: proyecto independiente con convenciones Trianon; PostgreSQL piloto, HANA destino.
- D-03…D-05: dos schemas (`CAF_GOVERNANCE`, `TRIANONSATELITAL_CAF_PRODD`), prefijo `CAF_`.
- D-37: `EjecutorSp` arma toda llamada; solo `ConexionPostgres` conoce Npgsql. D-39: capas de catálogos generadas desde firmas reales. D-40: el servicio no duplica reglas del SP.
- D-26/D-29: seguridad de cuentas (ver CLAUDE.md §6). D-23: bitácora con único escritor. D-27/D-28: `_DETALLE` = SELECT de `_LISTAR`; `search_path` por rutina.
- Sin ORM, sin SQL fuera de SP; borrado lógico; HANA-compatible (sin sobrecargas, sin parámetros por defecto, DROP de firma anterior, sin triggers).
- D-271: correo automático apagado por defecto; solo salen reenvíos manuales mientras `CORREO_ENVIO_AUTOMATICO='N'`.
- D-285: Resend por API HTTPS (el plan gratuito de Render bloquea SMTP 25/465/587).
- D-286: OTRO se excluye de la intersección/unión de transportes entre empresas y se añade al final solo si todas las empresas seleccionadas lo permiten; empresa nueva sin parámetro `DESPACHO_SIN_OF` cuenta como N.
- Reglas de mayúsculas: ver CLAUDE.md §4.

## 4. Base de datos PostgreSQL

- Scripts `NN_*.sql` hasta el **52** (`52_ALTER_DESPACHO_REGLAS.sql`, idempotente, probado dos veces). Carpeta principal `Docs_Modulos/HITO_02_Solicitud_Aprobacion_2026-10-09/00_BD/`.
- Rutinas ≈ 300+ (la ficha técnica citaba 306 SP en D-265, antes de Despacho); ≈ 54 en governance.
- Tablas relevantes añadidas recientemente: `CAF_Solicitud_Dia`, `CAF_Solicitud_Transportista`, `CAF_Documento_Ingreso(_Persona)`, `CAF_Solicitud_Ingreso_Vehicular`, `CAF_Despacho_Config_Empresa`, `Tipo_Acceso_Subtipo`. Columnas de despacho en `CAF_Solicitud` (`Empresa_Transportista`, `Despacho_Descripcion`, etc.).
- `Docs_BD/` (export consolidado) puede estar **desactualizado** respecto a las últimas entregas: regenerarlo con `Docs_BD/_tools/generar_docs_bd.sh|ps1` tras aplicar todo en una base real.
- Estado de la base del usuario (local y Neon): **no verificable desde el chat**. Para actualizar una base existente: `restaurar_bd.ps1 -SoloRutinas` (SP) y ejecutar una sola vez los `NN_*.sql` que falten (hasta 52). Los datos ya guardados en minúsculas **no** se convierten.
- Últimas pruebas (base nueva `rt12`, PostgreSQL en Linux): todas las suites verdes — HITO1 143, DESPACHO 130, ESCRITURA 1037, LECTURA 217 (216 en la primera corrida tras reconstruir), HITO3, HITO4, ROLES, PERMISOS, ALIAS, REENVÍO. Demo V2 carga 96 solicitudes y el limpiador deja 0.

## 5. Integraciones

- **Correo:** `IEnviadorCorreo` con tres modos (`Correo:Modo` = Smtp | Simulado | Resend). Opciones en `OpcionesCorreo`: `Remitente`, `NombreRemitente`, `ResendApiKey`, `RedirigirA`, `UrlBase`, `RetencionSegundos` (defecto 15, en SP como `HV_Retener_Segundos`), `IntervaloSegundos` (appsettings 5, mínimo 5), `MaxIntentos`, `Lote`. Resend: `POST https://api.resend.com/emails`, `Idempotency-Key` = MessageId, adjuntos base64; plan gratuito 100/día y 3000/mes; con dominio sin verificar solo entrega a la cuenta dueña de Resend → usar `RedirigirA`.
- **Render:** `render.yaml` (web, Docker, plan free, rama `main-remoto`, `autoDeploy`, health check `/Cuenta/Ingresar`). Variables en el panel: `ConnectionStrings__CAF_GOVERNANCE`, `ConnectionStrings__TRIANONSATELITAL_CAF_PRODD`, `Correo__Modo`, `Correo__ResendApiKey`, `Correo__Remitente`, `Correo__NombreRemitente`, `Correo__RedirigirA`, `Correo__UrlBase`. Plan gratuito duerme por inactividad (afecta workers).
- **Neon:** PostgreSQL de despliegue; cadena de **endpoint directo, sin `-pooler`**. Guía: `GUIA_DESPLIEGUE_RENDER_NEON_RESEND.md`.
- Estado real: el usuario estaba configurando variables de entorno para probar Resend **en local** (reenvío manual a `trianon.accesos@gmail.com` vía `RedirigirA`). **No hay confirmación de que Resend, Render ni Neon se hayan probado de extremo a extremo.**
- Credenciales: ninguna se documenta aquí; viven en variables de entorno.

## 6. Problemas conocidos y limitaciones

- **El C# reciente nunca se ha compilado** en las sesiones de chat (cambios pequeños en `Dto_Despacho`, `Repo_Solicitud`, `SolicitudesController`, `ParametrosController`, `PlantillaCorreo`, `EnviadorResend`, `OpcionesCorreo`, `ServiciosControlAccesos` y anteriores). Puede haber errores de compilación.
- **La web nunca se vio en un navegador real** desde D-255 aprox.; solo jsdom (21 checks D-286 + campos de nombre).
- Suite HITO2_LECTURA: 216/217 intermitente en la primera corrida tras reconstruir.
- P-189: no se fuerzan a mayúsculas usuarios del sistema, personal interno ni dirección/marca/licencia del transportista (pendiente decidir).
- P-190: empresa nueva sin `DESPACHO_SIN_OF:<codigo>` = N.
- P-187/P-188/P-191: verificación real de Resend (hilos, dominio), Render (sleep) y visual de D-286.
- Límite de valores OF/OV/OC y columnas VARCHAR(200) estrechas (se atenderá en D-287).
- Traducción a HANA pendiente (T-39, script 05, `Docs_BD/EQUIVALENCIAS…`).

## 7. Últimos cambios (más reciente primero)

- **D-286b (2026-12-03):** nombres de personas en mayúsculas (SQL en `SP_CAF_PERSONA_EXTERNA_ALL`, `SP_CAF_SOLICITUD_PERSONA_ALL`, `…DESPACHO_ALL`, `…TRANSPORTISTA_ALL`; JS `comun.js`, `nueva.js`; pruebas HITO1/HITO2_LECTURA/ESCRITURA/HITO3/HITO4 ajustadas). ZIP `Entrega_D-286b_nombres_mayusculas.zip`.
- **D-286 (2026-12-02):** reglas del formulario: mayúsculas, correo opcional en contratista, OF u OV obligatorio, transporte OTRO, `DESPACHO_SIN_OF` por empresa; script 52; 13 pruebas nuevas.
- **D-285:** Resend + guía de despliegue Render/Neon (`EnviadorResend.cs`, `render.yaml`).
- D-282 alias de correo; D-281 cupos Almacén; D-280 roles compuestos; D-278/D-279 despacho .NET/web; D-276 despacho en BD; D-275 equipos por persona.
- Ver `Docs_Cerebro/WORKING_CONTEXT.md` para la cronología completa.
