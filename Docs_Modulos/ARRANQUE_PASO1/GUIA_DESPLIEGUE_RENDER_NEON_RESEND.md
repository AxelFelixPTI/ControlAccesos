# Guía de despliegue de prueba: Render + Neon + Resend (con envío real de correos)

Hecha para el repositorio tal como está (corte D-285). Ya existen `Dockerfile`, `render.yaml` y `scripts/restaurar_bd.sh`; esta guía los usa y añade el envío de correo por **Resend** (API HTTP), porque Render gratis bloquea el SMTP.

> **Honestidad primero:** el código nunca se ha compilado ni desplegado desde donde yo trabajo (no hay .NET ni Docker). El primer despliegue puede fallar por un error de compilación o de configuración; el paso 8 dice cómo leer el error y qué enviarme.

## 0. Qué necesitas antes
- Cuentas gratuitas en **GitHub** (el repo ya está), **Neon**, **Render** y **Resend**.
- En tu computadora: **Git** y el cliente **`psql`** (PostgreSQL). En Windows lo más fácil es **Git Bash** (viene con Git) y instalar PostgreSQL solo para tener `psql` (en el instalador marca "Command Line Tools"). Comprueba: `psql --version`.
- Decide qué correo usarás para la cuenta de Resend: **ese será el único destinatario real** mientras pruebas sin dominio propio (paso 4).

## 1. Subir el código al repositorio
1. Copia los ZIP de entrega (D-279 a D-285) sobre tu carpeta local del repo, **en orden**, respetando carpetas.
2. Confirma el nombre de la rama que Render va a desplegar: en `render.yaml` dice `branch: main-remoto`. Si trabajas en otra (por ejemplo `main-remoto-desarrollo-estable`), **cambia esa línea** o crea el servicio a mano (paso 5B).
3. `git add -A && git commit -F COMMIT_MESSAGE.txt && git push`.

## 2. Neon: crear la base de datos (PostgreSQL)
1. Entra a neon.com → **Sign up** (sin tarjeta) → **Create project**.
2. Nombre: `control-accesos`. **Región**: elige la más cercana a donde pondrás Render (si Render va en *Ohio*, elige AWS **US East (Ohio)**; así hay menos latencia). Versión de Postgres: 16 o 17.
3. Al crear, Neon muestra los datos de conexión. Pulsa **Connect** y:
   - **Desactiva el interruptor "Connection pooling"** (queremos el host **sin** `-pooler`; la aplicación usa SPs con transacciones y sesiones).
   - Copia la cadena `postgresql://USUARIO:CLAVE@ep-xxxx.region.aws.neon.tech/neondb?sslmode=require`. Guarda aparte `USUARIO`, `CLAVE`, `HOST` y la base (`neondb`).
4. Límites del plan gratuito (a noviembre de 2026, según la documentación de Neon): 1 GB de almacenamiento por proyecto, 100 horas de cómputo al mes, la base se **suspende a los 5 min** sin uso y despierta en menos de un segundo al primer acceso. Los adjuntos de las solicitudes se guardan **dentro** de la base, así que consumen ese 1 GB.

## 3. Cargar la estructura y los datos iniciales en Neon
En **Git Bash**, dentro de la carpeta del repo:
```bash
export DATABASE_URL='postgresql://USUARIO:CLAVE@HOST/neondb?sslmode=require'
./scripts/restaurar_bd.sh            # base vacía: tablas (hasta el script 51) + procedimientos + usuarios demo
```
- Tarda unos minutos. Se detiene al primer error: si falla, copia la última línea y envíamela.
- Comprueba: `psql "$DATABASE_URL" -Atc "select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname like 'TRIANON%' or n.nspname like 'CAF%'"` debe dar unos **380** (procedimientos y funciones).
- **Datos de ejemplo (opcional):** `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f Docs_Modulos/HITO_02_Solicitud_Aprobacion_2026-10-09/00_BD/DATOS_DEMO_INTEGRAL_V2.sql` carga 96 solicitudes (con despachos). Para volver a cargarlo antes corre `LIMPIAR_DEMO_INTEGRAL_V2.sql`.
- La clave de Neon **solo** en tu terminal y en el panel de Render; nunca en un archivo del repo.

## 4. Resend: crear la cuenta y la clave de API
1. resend.com → **Sign up** con el correo que recibirá las pruebas.
2. **API Keys → Create API Key**: nombre `control-accesos`, permiso **Sending access**. Copia la clave (`re_...`): **solo se muestra una vez**.
3. Elige cómo vas a enviar (dos caminos):

**Camino A: probar ya, sin dominio (recomendado para empezar).**
- Remitente: `onboarding@resend.dev` (lo da Resend para pruebas).
- Mientras no verifiques un dominio, Resend solo entrega a **la dirección de tu propia cuenta**. Por eso en Render pondrás `Correo__RedirigirA = tu-correo-de-resend`: el sistema envía **todo** a esa dirección con un aviso arriba que lista a quién habría llegado. Así pruebas el flujo completo sin enviar a terceros.

**Camino B: correo real a los destinatarios de las solicitudes (necesita un dominio tuyo).**
1. En Resend: **Domains → Add Domain**. Usa un **subdominio** (por ejemplo `accesos.grupotrianon.com`), no el dominio principal, para no mezclar con el correo de las personas.
2. Resend te da registros DNS (SPF, DKIM y otros). Quien administre el DNS de grupotrianon.com debe **crearlos tal cual**. Pulsa **Verify** (puede tardar desde minutos hasta horas).
3. Con el dominio en **Verified**: remitente `accesos@accesos.grupotrianon.com` y deja `Correo__RedirigirA` **vacío**.
4. Resend permite **un solo dominio** en el plan gratuito.

**Límites del plan gratuito de Resend:** 100 correos por día y 3 000 al mes, y **cada destinatario (Para y copia) cuenta como un correo**. Una solicitud con 1 destinatario y 3 en copia gasta 4. Si llegas al tope, el envío se detiene hasta el día siguiente (los correos quedan en cola y se reintentan, `MaxIntentos`).

## 5. Render: publicar la aplicación
### 5A. Con el Blueprint (`render.yaml`)
1. render.com → **Sign up** con GitHub → **New → Blueprint** → elige el repo → confirma que la rama es la correcta.
2. Render lee `render.yaml` y pide los valores marcados `sync: false`:

| Variable | Valor |
|---|---|
| `ConnectionStrings__CAF_GOVERNANCE` | `Host=HOST;Port=5432;Database=neondb;Username=USUARIO;Password=CLAVE;SSL Mode=Require;Maximum Pool Size=10;Connection Idle Lifetime=60` |
| `ConnectionStrings__TRIANONSATELITAL_CAF_PRODD` | **el mismo valor** que la anterior |
| `Correo__ResendApiKey` | la clave `re_...` |
| `Correo__Remitente` | Camino A: `onboarding@resend.dev` · Camino B: `accesos@tu-subdominio.com` |
| `Correo__RedirigirA` | Camino A: tu correo de Resend · Camino B: vacío |
| `Correo__UrlBase` | déjalo vacío por ahora (se completa en el paso 6) |

   (Si Render se queja de la validación del certificado, añade `;Trust Server Certificate=true` a las cadenas.)
3. **Apply**. Render construye la imagen Docker (3 a 8 minutos la primera vez).

### 5B. A mano (si no usas el Blueprint)
**New → Web Service** → repo → *Language*: **Docker** → rama → *Instance type*: **Free** → *Health Check Path*: `/Cuenta/Ingresar` → agrega las variables de la tabla anterior más `ASPNETCORE_ENVIRONMENT=Production` y `Correo__Modo=Resend` y `Correo__NombreRemitente=Control de Accesos`.

## 6. Completar la URL base
Cuando Render termine, copia la URL (`https://control-accesos-xxxx.onrender.com`). Ve a **Environment** y pon `Correo__UrlBase` = esa URL (sin barra final) → **Save, rebuild and deploy**. Con eso el botón «Ver solicitud» de los correos apunta a tu sitio.

## 7. Probar que sale un correo
1. Abre la URL (la primera carga tarda 30 a 60 s si estaba dormida). Entra con un usuario demo (usuarios y claves en `Docs_Modulos/.../11_SEED_DEMO_USUARIOS.sql`, por ejemplo `admin.demo@trianon.test`).
2. En **Logs** de Render debe aparecer: `Envío de correos activo (modo Resend, ...)`. Si dice `Simulado`, la variable `Correo__Modo` no se aplicó.
3. Crea una solicitud como solicitante. Los correos esperan unos 15 s en cola y salen en la siguiente vuelta del proceso (hasta ~30 s).
4. Revisa: tu bandeja (Camino A: la del correo de Resend), el panel de Resend → **Emails** (estado *Delivered*), y en la pantalla de la solicitud la sección **Correos** (estado *Enviado*).
5. Para repetir un envío: en la solicitud, **Reenviar correo**.

## 8. Si algo falla
| Síntoma | Causa probable | Qué hacer |
|---|---|---|
| El build de Render falla | Error de compilación de C# (nunca se ha compilado aquí) | Copia las líneas `error CS...` del log y envíamelas |
| La web da 500 o no abre | Cadena de conexión mal escrita | Revisa `Host`, `Username`, `Password`; prueba `psql "$DATABASE_URL" -c "select 1"` |
| Error de certificado SSL | Verificación del certificado de Neon | Añade `;Trust Server Certificate=true` |
| Log: `Resend rechazó el correo (403)` o *testing emails to your own address* | Sin dominio verificado y sin `RedirigirA` | Pon `Correo__RedirigirA` o verifica el dominio (Camino B) |
| `(401)` | Clave de API mal pegada o borrada | Crea otra y actualiza `Correo__ResendApiKey` |
| `(422)` | Remitente con dominio no verificado o dirección inválida | Revisa `Correo__Remitente` |
| `(429)` | Demasiados envíos por segundo o cuota diaria | Se reintenta solo; espera |
| Los correos no salen hasta que abres la web | El plan gratis **duerme** a los 15 min y el envío corre dentro de la web | Abre la web, o usa un monitor gratuito (UptimeRobot) que visite `/Cuenta/Ingresar` cada 5 min. Un servicio gratis tiene 750 horas al mes, alcanza para uno despierto todo el mes |
| Se cierra la sesión tras cada despliegue | Las claves de la cookie viven en disco efímero | Esperado en pruebas |
| Los avisos no se agrupan en un hilo en tu cliente de correo | Resend asigna su propio *Message-ID* | Prueba `Correo__ResendMessageId=true` (si Resend lo rechaza, quítalo) |

## 9. Cómo se actualiza
- **Código:** `git push` → Render reconstruye solo.
- **Procedimientos cambiados:** `./scripts/restaurar_bd.sh --rutinas`.
- **Script de tablas nuevo (`NN_*.sql`):** `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f archivo.sql`, una sola vez.

## 10. Seguridad (antes de compartir la URL)
- La URL es pública y los usuarios demo tienen **claves públicas**: cámbialas o ejecuta `LIMPIAR_DATOS_PRUEBA.sql` dejando un administrador.
- La clave de Resend y la de Neon van **solo** en el panel de Render y en tu terminal. Si se filtran: bórralas y crea otras.
- No cargues datos reales de personas en esta base de prueba.

## 11. Qué quedó probado y qué no
- **Probado:** la base se reconstruye desde cero con todos los scripts y pasan las pruebas SQL; el demo V2 y su limpiador funcionan.
- **No probado:** el código C# nuevo (`EnviadorResend`) y todo el C# en general no se ha compilado; el build de la imagen Docker; la conexión a Neon; el despliegue en Render; el envío real por Resend (los campos de la API se tomaron de su documentación pública: `from`, `to`, `cc`, `reply_to`, `subject`, `html`, `text`, `headers`, `attachments`, clave `Authorization: Bearer`); la verificación de dominio.
