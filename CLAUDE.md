# CLAUDE.md · Control de Accesos · Grupo Trianon (sede VES)

Guía permanente para Claude Code. Léela completa antes de tocar nada. El estado actual está en `ESTADO_PROYECTO.md` y lo que sigue en `PROXIMOS_PASOS.md`.

## 1. Qué es esto

Sistema de control de ingreso y salida de visitantes externos de la sede VES (Etapa 1 = visitante externo: proveedor, contratista, visitante normal y despacho), basado en los procedimientos G-PSCA-002 y G-PSCA-003. Es una **continuación** de un trabajo largo (más de 280 decisiones registradas), **no un proyecto nuevo**.

- **Piloto:** PostgreSQL. **Destino:** SAP HANA. Todo lo que se escriba debe poder portarse a HANA.
- **Repositorio:** `AxelFelixPTI/ControlAccesos`, rama **`main-remoto`** (vigente). `main` está desactualizada: no usarla.
- Perfil del usuario: trabaja en Windows con PowerShell y PostgreSQL local; aprende mientras construye; decide él el alcance y los nombres. Responder **en español, claro y paso a paso**.

## 2. Arquitectura

ASP.NET Core MVC (.NET 10) + Razor + JavaScript vanilla, **sin ORM**. Todo acceso a datos pasa por procedimientos almacenados `ERP_*`; ninguna capa .NET escribe SQL.

Flujo de una operación: `Controller` → `Srv_*` (Application.Services) → `Repo_*` (Infrastructure.Repositories) → `EjecutorSp` → `ConexionPostgres` (único que conoce Npgsql) → SP `ERP_CAF_*`.

Proyectos en `src/` (solución `ControlAccesos.slnx`):

| Proyecto | Contenido |
| --- | --- |
| `Web.ControlAccesos` | MVC: `Controllers/`, `Views/`, `Menu/`, `Seguridad/` (`ExigirPermisoAttribute`, `SesionClaims`, `ExigirCambioPasswordMiddleware`), `wwwroot/` (JS/CSS), `appsettings*.json` |
| `Application.Contracts` | Interfaces `ISrv_*` |
| `Application.DTOs` | `Dto_*` |
| `Application.Services` | `Srv_*`, `PlantillaCorreo`, validadores |
| `Infrastructure.Contracts` | Interfaces `IRepo_*`, `IEnviadorCorreo`, `IConexionFactory` |
| `Infrastructure.Persistence` | `EjecutorSp`, `ConexionPostgres`, `ParametrosSp`, `RepoHelpers` |
| `Infrastructure.Repositories` | `Repo_*` |
| `Infrastructure.ExternalServices` | Correo (`EnviadorSmtp`, `EnviadorSimulado`, `EnviadorResend`, `ProcesadorCorreos`), workers (`CorreoWorker`, `CierreProveedorWorker`) |
| `Composicion` | Registro de DI (`ServiciosControlAccesos.cs`) |
| `Shared.Results` | `Result`, `ResultSp` |
| `Consola` | Utilidad de consola |

Base de datos y documentación:

- `Docs_BD/` — export por schema (**fuente de verdad, se regenera, nunca se edita a mano**) + `EQUIVALENCIAS_POSTGRESQL_HANA.md` + `_tools/`.
- `Docs_Modulos/HITO_0x_*/00_BD/` — scripts `NN_*.sql` (DDL/ALTER/seed, **una vez por base**), `SP_*.sql` (rutinas, re-aplicables), `PRUEBAS_FASE1_*.sql`, `DATOS_DEMO_*.sql` / `LIMPIAR_DEMO_*.sql` (manuales, solo PostgreSQL).
- `Docs_Cerebro/WORKING_CONTEXT.md` — contexto vivo. `DECISIONES_ARRANQUE.md` — decisiones D-nnn, pendientes P-nnn, tareas T-nn. `PENDIENTES_VALIDACION.md`. `INDICE_CODIGO.md`. `LEEME_ENTREGA.md`.
- `restaurar_bd.ps1` / `scripts/restaurar_bd.sh` — reconstruyen la BD descubriendo solos los `NN_*.sql` y los SP.
- `Dockerfile`, `render.yaml`, `GUIA_DESPLIEGUE_RENDER_NEON_RESEND.md` — despliegue.

## 3. Tecnologías y versiones

- .NET `net10.0` (todos los proyectos). Paquetes: `Npgsql 9.0.3`, `MailKit 4.18.2`.
- PostgreSQL (el usuario usa 18; los scripts piden 14+). Lenguaje de rutinas: plpgsql.
- Schemas: `CAF_GOVERNANCE` (seguridad, usuarios, licencias, catálogos de gobierno) y `TRIANONSATELITAL_CAF_PRODD` (negocio). Prefijo de tablas `CAF_`.
- Front: Razor + JS vanilla (patrón IIFE), sin framework SPA.
- Correo: SMTP (MailKit), Simulado, o **Resend** (API HTTPS; D-285).
- Despliegue de prueba: Render (Docker, plan gratuito) + Neon (PostgreSQL) + Resend. **Nunca desplegado/verificado contra los servicios reales** (ver ESTADO_PROYECTO).

## 4. Convenciones de desarrollo

**Base de datos**
- Rutas de trabajo: **tablas → SP → .NET → web**.
- Parámetros de SP con prefijo `HV_`; respuesta con `HV_Codigo_Resp` ∈ {100, 101, 400, 404, 409, 500} y `HV_Mensaje`.
- Borrado lógico (`Eliminado = 'Y'`), nunca `DELETE`. Auditoría en columnas estándar (`UsuarioID_Update`, `UpdateDate`…).
- Antes de proponer una tabla o SP, revisar `Docs_BD/` (puede existir).
- `_DETALLE` repite el SELECT de `_LISTAR` (D-27); `search_path` por rutina (D-28).
- **Compatibilidad HANA:** sin sobrecargas ni parámetros por defecto; al cambiar una firma, `DROP` de la firma anterior antes del `CREATE`; usar `UPPER(x) LIKE`; sin triggers; sin construcciones exclusivas de PostgreSQL sin dejar nota en `EQUIVALENCIAS_POSTGRESQL_HANA.md`.
- El ejecutor .NET **enlaza los parámetros por POSICIÓN**: cambiar el orden o la cantidad de parámetros de un SP exige cambiar Repo/DTO a la vez.
- Scripts `NN_*.sql` (ALTER/seed): **idempotentes**, numeración consecutiva (último: 52; el 38 y el 44 existen en otra carpeta/entrega, revisar antes de numerar), una sola ejecución por base. Rutinas: re-aplicables con `restaurar_bd.ps1 -SoloRutinas`.
- Parámetros de negocio en `CAF_Parametro` (Clave VARCHAR(60), Valor VARCHAR(200)); patrón por empresa `CUPO_EMPRESA:<codigo>`, `DESPACHO_SIN_OF:<CODIGO_EMPRESA>`; validación por clave en `ERP_CAF_PARAMETRO_GUARDAR`.

**.NET**
- El servicio **no duplica reglas del SP** (D-40): la regla vive en SQL.
- Patrón por entidad: `Dto_*`, `IRepo_*`/`Repo_*`, `ISrv_*`/`Srv_*`, controller con `ExigirPermiso`.
- Capas de catálogos generadas con `Docs_BD/_tools/gen_capas_catalogos.py` desde las firmas reales; tras cambiar un SP regenerar `firmas_rutinas.txt`, las capas y re-verificar con `verificar_llamadas.py`.

**Web**
- Un módulo JS por pantalla en `wwwroot/js/…`; helper común en `solicitudes/comun.js` (objeto `SOL`).
- Textos y nombres en español; términos formales (ver glosario/ayuda: `ayuda/manual.js`, `ayuda/tecnica.js` generado con `herramientas/generar_ayuda_tecnica.py`).
- Campos de nombre/empresa/contacto/detalle libre: **se fuerzan a MAYÚSCULAS** (en JS con `SOL.mayus` y en SP con `UPPER(TRIM())`; D-286/D-286b). Textos largos y descripciones de actividades NO.
- Iconos automáticos (`caf.js` autoIconos), acciones no disponibles se **ocultan**.

**Pruebas**
- Suites `PRUEBAS_FASE1_*.sql` (HITO0, HITO1, HITO2_LECTURA/ESCRITURA/DESPACHO, HITO3, HITO4, ROLES, PERMISOS, ALIAS, REENVÍO, CHECKLIST_ADMIN…). Deben quedar **todas en verde** tras cada cambio de SQL. Referencias recientes: HITO1 143, DESPACHO 130, ESCRITURA 1037, LECTURA 217 (la primera corrida tras reconstruir puede dar 216; repetir).
- Base nueva de pruebas: `restaurar_bd.sh` con `DATABASE_URL='postgresql:///<db>'` (Linux) o `restaurar_bd.ps1 -Database <db> -Crear` (Windows).
- Web: jsdom + `node --check`. Ver “Honestidad” abajo.

## 5. Reglas que debe respetar Claude Code

1. **No reescribir ni regenerar la aplicación.** Trabajo iterativo e incremental: leer el archivo real, cambiar lo mínimo.
2. El código del repositorio es la fuente de verdad; este documento y los resúmenes pueden estar desactualizados. Ante duda, `git log` y leer el archivo.
3. No cambiar decisiones de arquitectura vigentes (ver `ESTADO_PROYECTO.md` §Decisiones) sin proponerlo y que el usuario lo apruebe.
4. Antes de actuar en una tarea nueva: resumir lo entendido y **proponer el plan**, esperar confirmación si el alcance es ambiguo o caro de rehacer.
5. Cada entrega al usuario: ZIP con **solo** archivos nuevos o modificados (completos, con estructura del repo) + `restaurar_bd.ps1`, `LEEME_ENTREGA.md`, `DECISIONES_ARRANQUE.md`, `Docs_Cerebro/WORKING_CONTEXT.md` actualizados, `PENDIENTES_VALIDACION.md` si cambia (un punto resuelto pasa a «Resueltos», no se borra) y `COMMIT_MESSAGE.txt`. Trabajando directo sobre el repo local, mantener igual la actualización de esos documentos en el mismo commit.
6. Mensaje de commit: una línea de resumen + viñetas, terminando con las líneas de atribución que indique el entorno de la sesión (`Co-Authored-By: …` y `Claude-Session: …`).
7. Si cambia un SP: actualizar `INDICE_CODIGO.md`/ficha técnica cuando corresponda y mover pruebas.
8. **Honestidad:** decir siempre qué se probó y qué no (SQL en PostgreSQL, compilación, navegador). A la fecha del handoff **el C# reciente nunca se compiló en las sesiones de chat** y la web solo se verificó con jsdom: la primera tarea con Claude Code debería compilar y recorrer en navegador.
9. Responder en español.

## 6. Seguridad y operaciones que requieren autorización

- **Nunca** pedir, escribir, registrar ni commitear contraseñas, tokens, claves de API (`Correo__ResendApiKey`), cadenas de conexión de Neon ni contenido de `appsettings.Local.json`. Van en variables de entorno / user-secrets / panel de Render. No imprimir sus valores en logs ni en documentos.
- Pedir confirmación explícita antes de: `git push` (en especial a `main-remoto`, que autodespliega en Render), `git reset --hard`/force-push, borrar ramas; cualquier operación contra una base que no sea una de pruebas local; **DROP/TRUNCATE/DELETE masivos**, recrear una base usada, ejecutar `LIMPIAR_DEMO_*` o `DESCARTAR_CORREOS_PENDIENTES.sql` sobre datos reales; cambiar el modo de correo a uno que envíe correos reales; activar `CORREO_ENVIO_AUTOMATICO`; tocar Neon/Render/Resend (despliegue, variables, dominios); instalar o actualizar paquetes NuGet.
- Los scripts `NN_*.sql` se ejecutan una sola vez por base: `restaurar_bd` rechaza una base ya usada; no forzarlo.
- Los `DATOS_DEMO_*` son solo PostgreSQL local; no combinar `DATOS_DEMO_PROVEEDOR` con `DATOS_DEMO_ESCENARIOS` (exclusa única).
- Con `Correo:Modo=Resend` y dominio sin verificar, Resend solo entrega a la cuenta dueña; usar `Correo:RedirigirA` para pruebas (todo el correo sale a esa dirección). Gmail no puede ser remitente en Resend.
- Seguridad de cuentas (D-26/D-29): `_LISTAR`/`_DETALLE` nunca devuelven hash ni token; nadie se desactiva a sí mismo; nunca queda el sistema sin un administrador activo.
- Un permiso/licencia nueva se registra por script y se asigna a roles; no hardcodear accesos.

## 7. Qué leer al retomar (orden)

1. `ESTADO_PROYECTO.md` y `PROXIMOS_PASOS.md`.
2. `Docs_Cerebro/WORKING_CONTEXT.md`, `DECISIONES_ARRANQUE.md`, `PENDIENTES_VALIDACION.md`, `INDICE_CODIGO.md`.
3. `Docs_BD/EQUIVALENCIAS_POSTGRESQL_HANA.md` antes de escribir un SP.
4. Patrón de SP: `SP_GOVERNANCE_CATALOGO_SEDE_ALL.sql`, `SP_CAF_PERSONA_EXTERNA_ALL.sql`, `PRUEBAS_FASE1_HITO1.sql`.
