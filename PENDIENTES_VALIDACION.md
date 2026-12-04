# Pendientes de validación · Control de Accesos

Actualizado: 2026-10-28 · ordenado por relevancia para el MVP

Este archivo reúne lo que el sistema necesita que **una persona del negocio confirme o decida**, y lo que queda por construir. Está ordenado de lo más importante a lo menos: primero lo que hay que resolver para usar el sistema con datos reales, y al final lo que puede esperar. Dentro de cada grupo, de lo más antiguo a lo más nuevo cuando tienen la misma importancia.

Cómo usarlo:

1. Antes de cada reunión, filtra la columna **Con quién**.
2. Los puntos P-01 a P-11 tienen su explicación y pregunta sugerida en la sección 3. Los demás se explican en la propia tabla.
3. Anota la respuesta en **Estado** y avísame en la siguiente sesión; yo ajusto el sistema y el documento técnico.

La columna **Registrado** es la fecha de la entrega en que apareció cada punto. Los códigos **D-xx** son decisiones del documento técnico y **T-xx** son tareas internas.

> **Nota:** las preguntas P-12 a P-39 del documento «Preguntas pendientes de afinación» (39 preguntas) no están integradas aquí porque ese documento no está entre los archivos del proyecto. Si quieres que las ordene junto con estas, compártelo.

---

## 1. Resumen por grupo

| Grupo | Qué contiene | Puntos |
| --- | --- | --- |
| A | Por construir antes de cerrar el MVP | 4 |
| B | Necesario para operar con datos reales | 12 |
| C | Reglas de portería e incidencias a confirmar | 21 |
| D | Mejoras del prototipo que pueden esperar | 11 |
| E | Para instalar en producción o en HANA | 7 |
| F | Postergado, fuera del MVP | 2 |

---

## 2. Lista ordenada

### A. Por construir antes de cerrar el MVP

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-72 | **«No se presentó» automático:** hoy la rutina existe pero ningún proceso la dispara. Hay que programar un proceso diario que marque, después de medianoche (hora de Lima), a las personas aprobadas de ayer que no ingresaron. Con P-44 se confirma si es al cierre del mismo día o a primera hora del siguiente. | 2026-10-21 | Equipo (construir) y Sandra (P-44) | Piloto con usuarios | Por construir |
| P-95 | **Hilo con días de diferencia:** si la aprobación llega días después, Gmail puede no agrupar el correo con el original; y se quiere que la respuesta use «Responder a todos» (que los copiados desde el asistente, por ejemplo gerencia, sigan al tanto) y que el hilo permita seguir conversando (proveedores, almacén…). Hoy los correos llevan `In-Reply-To`; falta definir cómo mantener la conversación y quién puede escribir en ella. | 2026-10-25 | Sandra | Piloto con usuarios | Construido en la entrega E (D-179, D-180); falta probar con Gmail real |
| P-107 | **Celular y rol activo (revisar en teléfonos reales):** probar Vigilancia, Coordinación y Mis solicitudes en Android e iPhone; confirmar si el selector de rol va en la barra superior (como ahora) o en una página de perfil. | 2026-10-28 | Equipo | Piloto con usuarios | Por confirmar |
| P-106 | **Corrección de emergencia (revisar con Sandra):** quién va en copia del correo; si `APROBADA_PARCIAL` también admite corrección; qué hacer cuando es la única persona de la solicitud; si se puede quitar a quien ya salió. Hoy: aprobadores + correos del asistente; sí; solo el solicitante cancela; no. | 2026-10-27 | Sandra | Piloto con usuarios | Por confirmar |

### B. Necesario para operar con datos reales

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-77 | **Primer administrador real en producción.** Hoy se entra con el administrador demo, se crea el real y se corre la limpieza. Alternativa: un procedimiento de arranque que lo cree con contraseña temporal que obligue a cambiarla. | 2026-10-23 | Equipo y TI | Salida a producción | Pendiente |
| P-01 | Listas reales de áreas, cargos, motivos de visita y tipos de incidencia (detalle en la sección 3). | 2026-10-13 | Sandra, con Control de Activos y SST | Cargar datos reales | Pendiente |
| P-02 | Zonas reales de VES y cuáles exigen SCTR y EPP (sección 3). | 2026-10-13 | SST, con Control de Activos | Cargar datos reales | Pendiente |
| P-51 | **Correo saliente:** servidor SMTP, puerto, SSL y cuenta remitente del grupo. Ya existe el envío real por SMTP (Gmail de prueba `trianon.accesos@gmail.com`, ver `GUIA_CORREO.md`); falta definir la cuenta corporativa. | 2026-10-18 | TI | Piloto con usuarios | Pendiente |
| P-54 y P-63 | **Enlace para definir contraseña por correo.** Hecho para «¿Olvidó su contraseña?» en el ingreso (D-159); falta probarlo con usuarios reales. | 2026-10-18 | Sandra y TI | Piloto con usuarios | Hecho, por probar |
| P-52 y P-53 | **Política de contraseñas del grupo:** largo, vigencia, complejidad, y si el bloqueo de 5 intentos por 15 minutos es la regla. Hoy: mínimo 10 caracteres. | 2026-10-18 | TI / Seguridad | Piloto con usuarios | Pendiente |
| P-58 | **Datos personales (Ley 29733):** cuánto tiempo se conservan los datos de los visitantes y qué aviso de privacidad se les muestra. Hoy se guardan sin límite de tiempo. | 2026-10-19 | Legal (consulta ya enviada en P-31) y Sandra | Piloto con usuarios | Pendiente |
| P-08 | Razón social y RUC de las cuatro empresas del grupo (sección 3). | 2026-10-13 | Contabilidad (sugerido) | Cargar datos reales | Pendiente |
| P-09 | Dirección de las sedes (sección 3). | 2026-10-13 | Administración (sugerido) | Cargar datos reales | Pendiente |
| P-76 | Los usuarios de demostración tienen correos ficticios: con el envío real activo (P-51) esos avisos no llegarán a nadie. Usarlos solo en piloto y borrarlos con la limpieza antes de usar datos reales. | 2026-10-23 | Equipo | Cargar datos reales | Pendiente |
| P-50 | Correos: máximo de reintentos (propuesta: 5) y espera entre intentos (propuesta: 5 minutos). | 2026-10-18 | TI | Piloto con usuarios | Pendiente |
| P-47 | ¿Una incidencia confirmada debe avisar por correo y a quién? Hoy no se envía ninguno; agregarlo requiere un tipo de correo nuevo. | 2026-10-18 | Sandra | Piloto con usuarios | Pendiente |
| P-88 | **Destinatarios de cada aviso (D-150):** confirmar que Vigilancia solo recibe copia cuando la solicitud queda Aprobada. | 2026-10-24 | Sandra | Piloto con usuarios | Pendiente |
| P-89 | **Hilo de correos en Gmail:** probar en un envío real que los avisos de una solicitud se agrupan en una conversación (asunto estable y «Responder a todos»: ver `GUIA_CORREO.md`). | 2026-10-24 | Equipo | Piloto con usuarios | Pendiente |
| P-90 | **Respuestas al correo:** la casilla del sistema no se lee; decidir si se agrega «Responder a» o basta el aviso del pie. | 2026-10-24 | Sandra | Piloto con usuarios | Pendiente |
| P-91 | **Dirección real de la web** (`UrlBase`) y cuenta de correo corporativa definitiva. | 2026-10-24 | TI | Publicar en internet | Pendiente |

### C. Reglas de portería e incidencias a confirmar

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-04 | Qué pasa con la persona en cada tratamiento de desviación (entra, entra restringida, no entra; sale o se retiene un elemento). Detalle en la sección 3. | 2026-10-13 | Vigilancia | Piloto con usuarios | Pendiente |
| P-40 | ¿El respaldo de equipos o herramientas debe existir **antes** del ingreso (supuesto actual) o puede registrarse después? | 2026-10-17 | Sandra | Piloto con usuarios | Pendiente |
| P-41 | Si se deniega el ingreso y luego se corrige (por ejemplo, trae el DNI): hoy no reingresa en la misma visita; habría que anular el registro o crear otra solicitud. | 2026-10-17 | Vigilancia | Piloto con usuarios | Pendiente |
| P-42 | Registro tardío: ¿lo puede hacer cualquier vigilante o solo con visto bueno? ¿Hasta cuántos días después? | 2026-10-17 | Sandra y Vigilancia | Piloto con usuarios | Pendiente |
| P-43 | ¿Se acepta como «Coordinador consultado» a cualquier usuario con permiso de conformidad en la sede (supuesto actual)? | 2026-10-17 | Sandra | Piloto con usuarios | Pendiente |
| P-44 | «No se presentó»: ¿se marca al cierre del mismo día o al día siguiente? (hoy: visitas anteriores al corte, normalmente ayer). | 2026-10-17 | Sandra | Al construir P-72 | Pendiente |
| P-45 y P-79 | Desviación e incidencia: hoy están separadas. Confirmar cuándo una desviación debe convertirse en incidencia y si la pantalla debe enlazarlas. | 2026-10-17 | Sandra | Piloto con usuarios | Pendiente |
| P-46 | ¿Un Coordinador puede decidir una incidencia que él mismo registró (supuesto actual: sí)? | 2026-10-18 | Sandra | Piloto con usuarios | Pendiente |
| P-48 | ¿Una incidencia puede corregirse o anularse después de registrada? Hoy solo se decide (confirmar o desestimar). | 2026-10-18 | Sandra | Piloto con usuarios | Pendiente |
| P-81 y P-83 | Incidencias: hoy solo se registran para personas que **ya ingresaron hoy** y con la hora de hoy. No se puede registrar la de alguien que no llegó a entrar ni la de un día anterior. | 2026-10-24 | Vigilancia y Sandra | Piloto con usuarios | Pendiente |
| P-07 | Pasaporte y carné de extranjería: mayúsculas y largo mínimo y máximo (sección 3). | 2026-10-13 | Vigilancia y RRHH (sugerido) | Piloto con usuarios | Pendiente |
| P-11 | Estados de la visita y empresa del visitante (¿lista o texto libre?) (sección 3). | 2026-10-13 | Vigilancia y Sandra | Piloto con usuarios | Pendiente |
| P-03 | Copias de correo: ¿reciben todos los avisos de la solicitud o solo algunos? (sección 3). | 2026-10-13 | Sandra | Piloto con usuarios | Pendiente |
| P-05 | Nombre del visitante en tres casillas en vez de una (sección 3). | 2026-10-13 | Sandra (quien aprobó el mockup) | Presentación del prototipo | Pendiente |
| P-71 | Respaldo para varias personas a la vez (un grupo con una sola guía de remisión): la base lo admite, la pantalla lo registra de a una persona. | 2026-10-21 | Vigilancia | Piloto con usuarios | Pendiente |
| P-73 | La lista de hoy no se actualiza sola entre varios vigilantes (hay que volver a buscar). ¿Se quiere actualización automática cada cierto tiempo? | 2026-10-21 | Vigilancia | Piloto con usuarios | Pendiente |
| P-49 y P-86 | Reporte: ¿92 días de rango máximo es suficiente? ¿Qué columnas necesita el Excel del G-FSCA-008? ¿Falta un filtro por resultado (ingresa, restringido, no ingresa)? | 2026-10-18 | Sandra y Vigilancia | Piloto con usuarios | Pendiente |
| P-84 | Reporte: el prototipo muestra la columna «Atendió» (responsable de la solicitud); la base no la devuelve y por eso no está. | 2026-10-24 | Sandra | Después del piloto | Pendiente |
| P-69 | Vista de solo lectura para quien puede ver todas las solicitudes pero no aprobar (por ejemplo, gerencia): ¿qué roles la tendrán? | 2026-10-21 | Sandra | Piloto con usuarios | Pendiente |
| P-68 | Bandeja de solicitudes del coordinador: hoy lista todas las que cumplen el filtro. Confirmar el volumen esperado antes de agregar páginas. | 2026-10-21 | Sandra | Después del piloto | Pendiente |
| P-80 | Desviaciones: sin filtro por fechas en la pantalla (la base lo admite). ¿Hace falta? | 2026-10-23 | Sandra | Después del piloto | Pendiente |

### D. Mejoras del prototipo que pueden esperar

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-85 | **Descargar PDF del Reporte de accesos.** Hoy solo existe la exportación a CSV (se abre en Excel). **Tanto el CSV como el PDF deben responder a los mismos filtros de la pantalla** (fechas, persona/DNI/empresa, ingresos o salidas, solo con desviación). El CSV ya lo cumple. Para el PDF hay que decidir librería o impresión del navegador, y si lleva membrete. | 2026-10-24 | Sandra (formato) y Equipo | Después del piloto | Por construir |
| P-59 | Aviso «está en uso» al editar un catálogo (ejemplo: «lo usan 12 solicitudes, por eso se desactiva y no se elimina»). El prototipo lo muestra; falta una rutina que cuente usos. Hoy el aviso es general. | 2026-10-19 | Sandra | Después del piloto | Pendiente |
| P-62 | «Importar desde Excel» del prototipo (carga masiva de personal): no construido. ¿Entra en el MVP? | 2026-10-19 | Sandra | Decidir alcance del MVP | Pendiente |
| P-65 | El prototipo avisa cuando una persona ya está aprobada el mismo día en otra solicitud. No está construido. | 2026-10-19 | Sandra | Después del piloto | Pendiente |
| P-66 | Correos en copia: hoy se escriben separados por «;» en un solo campo; el prototipo los muestra como etiquetas. | 2026-10-19 | Sandra | Después del piloto | Pendiente |
| P-67 | Insignia con el número de solicitudes por decidir junto a «Solicitudes» en el menú (hoy el número aparece solo dentro de la pantalla). | 2026-10-21 | Sandra | Después del piloto | Pendiente |
| P-78 | Desviaciones: el prototipo muestra la columna «No cumplió» (ítems fallidos) en la lista; hoy solo se ve en el detalle. | 2026-10-23 | Sandra | Después del piloto | Pendiente |
| P-61 | Renombrar «trabajador» a «personal» también en el código del permiso y en los mensajes internos de la base. | 2026-10-19 | Equipo | Antes de traducir a HANA | Pendiente |
| P-60 | Autogestión de contraseña («olvidé mi contraseña» por correo). Se evalúa después del MVP. | 2026-10-19 | Sandra y TI | Después del MVP | Pendiente |
| P-06 | Preparar el checklist de contratistas antes de habilitarlos (sección 3). | 2026-10-13 | Sandra (sugerido) | Etapa 2 (contratistas) | Pendiente |
| P-64 | Selector de tipo de acceso en la solicitud cuando se habiliten Contratista, Proveedor o Interno visitante. | 2026-10-19 | Sandra | Etapa 2 | Pendiente |

### E. Para instalar en producción o en HANA

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-10 | Nombres de los esquemas (bases) en el servidor de producción HANA y en qué servidor se instala (sección 3). | 2026-10-13 | TI | Instalación en HANA | Pendiente |
| P-55 y P-75 | **Hora:** la aplicación y la base deben estar en la misma zona horaria. La conexión ya fuerza hora de Lima (D-129); confirmar cómo está el servidor de producción. Los datos de prueba guardados antes del ajuste pueden tener horas corridas 5 horas. | 2026-10-18 | TI | Instalación en HANA | Pendiente |
| T-05 | **Riesgo para HANA:** si un procedimiento de escritura falla a medias, HANA no deshace solo; la aplicación debe abrir una transacción por cada escritura y revertirla si hay error. Probar con una falla provocada. | 2026-10-13 | Equipo | Instalación en HANA | Por probar |
| T-06 a T-22 | **Traducción a HANA** de todas las rutinas (Hitos 2 a 4, login, personal, pantallas). Las pantallas no cambian; sí las rutinas (cursores, tablas temporales, `RETURN QUERY`, etc.). Reglas en `EQUIVALENCIAS_POSTGRESQL_HANA.md`. | 2026-10-13 | Equipo | Instalación en HANA | Por hacer |
| T-02 | Traducir a HANA la carga inicial de zonas (script 05). | 2026-10-13 | Equipo | Instalación en HANA | Por hacer |
| T-03 y T-04 | **Decisiones técnicas del usuario:** separar «TABLAS» de las rutinas en `Docs_BD` (T-03) y mantener o no el proyecto `Infrastructure.Contracts` (T-04). | 2026-10-13 | Axel | Cuando quiera | Por decidir |
| T-07 | Confirmar con Sandra: el sistema no deja retirar a la última persona de una solicitud (pide cancelarla); el prototipo sí lo permitía. | 2026-10-17 | Sandra | Presentación del prototipo | Pendiente |

### F. Postergado, fuera del MVP

| # | Tema | Registrado | Con quién | Se necesita antes de | Estado |
| --- | --- | --- | --- | --- | --- |
| P-87 | **Pantalla «Autorizados por zona»** (quién estaba autorizado a una zona en una fecha y si llegó a entrar). No está en el prototipo y no se tiene claro para qué se usaría. La rutina de la base ya existe. Se retoma solo si el negocio la pide. | 2026-10-24 | Sandra | Sin fecha (fuera del MVP) | Postergado |
| P-57 y P-74 | Selección de sede activa al entrar (hoy VES fija). Se retoma cuando se contemple la sede Magdalena. | 2026-10-19 | Sandra | Etapa con sede MAG | Postergado |

---

## 3. Detalle de los puntos P-01 a P-11 (por persona)

### Sandra

**P-01 · Listas reales de los catálogos**

- **Qué significa:** las listas desplegables del sistema (áreas, cargos, motivos de visita, tipos de incidencia) tienen hoy valores de ejemplo. Hacen falta las listas que la empresa usa de verdad.
- **Pregunta sugerida:** *"¿Me puedes pasar la lista oficial de áreas y cargos, y junto con Control de Activos y SST, los motivos de visita y los tipos de incidencia que quieren registrar? Si hay un motivo 'Otro', ¿debe pedir que la persona escriba el detalle?"*
- **Si no se resuelve:** el piloto arranca con listas de ejemplo y luego hay que reemplazarlas.

**P-03 · Copias de correo**

- **Qué significa:** al crear una solicitud se pueden poner personas "en copia". No está decidido si esas personas reciben **todos** los avisos (creada, aprobada, rechazada, ingresó, salió) o solo algunos.
- **Pregunta sugerida:** *"Si pongo a alguien en copia de una solicitud de visita, ¿debe enterarse de todo lo que pasa con ella, o solo de cuándo se aprueba o rechaza?"*
- **Si no se resuelve:** se envían todos, que es lo más seguro pero puede saturar bandejas.

**P-06 · Preparar el checklist de contratistas por adelantado** *(sugerido: Sandra)*

- **Qué significa:** cada tipo de visitante tiene su lista de verificación en portería (por ejemplo, "trae EPP", "SCTR vigente"). El sistema permite armar la lista de **contratistas** ahora, aunque ese tipo de visita todavía no se pueda usar.
- **Pregunta sugerida:** *"¿Les sirve poder preparar desde ya qué se le revisa en portería a un contratista, aunque los contratistas empiecen a usar el sistema más adelante?"*
- **Si no se resuelve:** queda permitido. Es fácil de cambiar.

**P-05 · Nombre en tres campos en la solicitud** *(confirmar quién aprobó el mockup)*

- **Qué significa:** el diseño de la pantalla de solicitud tiene un solo campo "Nombre". El sistema lo guarda en tres (apellido paterno, apellido materno y nombres) para buscar mejor, distinguir personas con el mismo nombre y poder conectarse a RENIEC en el futuro.
- **Pregunta sugerida:** *"En la pantalla de solicitud, ¿está bien pedir el nombre del visitante en tres casillas (apellido paterno, materno y nombres) en lugar de una sola?"*
- **Si no se resuelve:** la pantalla se construye con tres casillas.

### Vigilancia

**P-04 · Qué pasa con la persona en cada tratamiento de desviación**

- **Qué significa:** cuando en portería algo no cumple (por ejemplo, el SCTR vencido), el vigilante elige un "tratamiento". Cada tratamiento define qué pasa: al **entrar** (ingresa, ingresa solo a zona administrativa, no ingresa) y al **salir** (sale, o sale pero se le retiene algo). Para el tratamiento "Otro", el vigilante decide en el momento qué pasa. El sistema exige tres reglas:
  1. Todo tratamiento sirve para la entrada, para la salida o para ambas.
  2. Si sirve para la entrada, debe decir qué pasa al entrar; lo mismo para la salida.
  3. "Otro" no tiene un resultado fijo: lo elige el vigilante cada vez.
- **Pregunta sugerida:** *"Cuando algo no cumple en portería, ¿cada solución que ustedes aplican tiene siempre el mismo efecto? Por ejemplo, 'ingresa con escolta' ¿siempre significa que la persona entra? Y cuando eligen 'Otro', ¿deciden ustedes en ese momento si entra o no?"*
- **Si no se resuelve:** quedan las tres reglas de arriba.

**P-07 · Pasaporte y carné de extranjería** *(junto con RRHH, sugerido)*

- **Qué significa:** el DNI solo tiene números, pero el pasaporte y el carné de extranjería pueden llevar letras. Hoy el sistema guarda el documento tal como se escribe, así que "ab12345" y "AB12345" quedarían como **dos personas distintas**. Además falta saber el largo mínimo y máximo de esos documentos.
- **Pregunta sugerida:** *"¿Un mismo pasaporte puede escribirse con minúsculas y mayúsculas y ser el mismo? ¿Cuántos caracteres tienen como mínimo y como máximo un pasaporte y un carné de extranjería?"*
- **Recomendación:** guardar siempre en mayúsculas, en visitantes y en trabajadores. Basta con un sí para aplicarlo.

**P-11 · Estados de la visita y empresa del visitante** *(junto con Sandra)*

- **Qué significa:** para los próximos hitos, el sistema usa estados como "Pendiente", "Aprobada", "Dentro", "Salió" o "Por revisar". Además, la empresa de donde viene el visitante se escribe a mano: no se elige de una lista.
- **Pregunta sugerida:** *"¿Estos nombres de estado reflejan cómo hablan ustedes de una visita? ¿Les falta alguno? ¿Necesitan elegir la empresa del visitante de una lista, o basta con escribirla?"*
- **Si no se resuelve:** se mantienen los estados del modelo y la empresa como texto libre.

### SST (con Control de Activos)

**P-02 · Zonas de Villa El Salvador y lo que exige cada una**

- **Qué significa:** el sistema tiene 7 zonas de ejemplo para VES. Cada zona es **administrativa** u **operativa**, y puede exigir SCTR, EPP o ambos. De eso depende qué se le revisa a un visitante en portería.
- **Pregunta sugerida:** *"¿Cuáles son las zonas reales de la sede VES a las que puede ir un visitante? En cada una, ¿se exige SCTR? ¿Se exige EPP?"*
- **Si no se resuelve:** portería revisa según las zonas de ejemplo.

### TI

**P-10 · Nombres de las bases en el servidor de producción**

- **Qué significa:** el sistema guarda su información en dos "contenedores": uno con lo común a la empresa (usuarios, sedes) y otro solo de Control de Accesos. Sus nombres en el servidor final tienen que acordarse con TI para que no choquen con lo que ya existe.
- **Pregunta sugerida:** *"Para instalar Control de Accesos en HANA, ¿podemos usar los schemas `CAF_GOVERNANCE` y `TRIANONSATELITAL_CAF_PRODD`, o prefieren otros nombres? ¿En qué servidor se instalaría?"*
- **Si no se resuelve:** no bloquea el piloto en PostgreSQL. Bloquea la instalación en HANA.

### Por definir

**P-08 · Razón social y RUC de las cuatro empresas del grupo** *(sugerido: Contabilidad)*

- **Qué significa:** cada trabajador pertenece a una de las empresas del grupo. Faltan sus datos oficiales.
- **Pregunta sugerida:** *"¿Me confirmas la razón social y el RUC de las cuatro empresas del grupo?"*

**P-09 · Dirección de las sedes** *(sugerido: Administración)*

- **Qué significa:** las sedes (VES y, más adelante, Magdalena) se registran sin dirección.
- **Pregunta sugerida:** *"¿Cuál es la dirección oficial de cada sede, como debe aparecer en los documentos?"*

---

## 4. Tareas internas T-01 a T-07 (no requieren preguntar a nadie)

| # | Qué es | Cuándo |
| --- | --- | --- |
| T-01 | **D-35.** Cuando existan las tablas de solicitudes, portería e incidencias, los procedimientos que **eliminan** zonas, motivos, tratamientos, tipos de incidencia, tipos de acceso e ítems deben revisar también esas tablas, para que no se borre algo que está en uso. El lugar está marcado en el código. | Fase 1 de los Hitos 2, 3 y 4 |
| T-02 | Traducir a la forma de HANA la carga inicial de zonas (script 05), que hoy usa una construcción que HANA no tiene. | Antes de instalar en HANA |
| T-03 | **Decisión técnica del usuario.** Los archivos de `Docs_BD` que dicen "TABLAS" traen también las rutinas, y cada rutina aparece en dos archivos. No rompe nada, pero un buscador encuentra cada rutina duplicada y el archivo de tablas del módulo pasará de 21 KB a unos 120 KB. Se puede separar para que "TABLAS" tenga solo tablas. | Cuando quiera; conviene antes de la Fase 2 |
| T-04 | **Decisión técnica del usuario (D-38).** Se agregó el proyecto `Infrastructure.Contracts` para las interfaces de los repositorios, como hace Trianon; no estaba en la estructura aprobada. La alternativa es guardarlas dentro de `Application.Contracts` (un proyecto menos). | Antes de la Fase 6 |
| T-05 | **Riesgo para HANA (D-48).** En PostgreSQL, si un procedimiento de escritura falla a medias, no queda nada escrito. En HANA no ocurre solo: la capa .NET debe abrir una transacción por cada llamada de escritura y revertirla si el código de respuesta es 500. Hay que probarlo con una falla provocada antes de instalar. | Fase 2 de .NET del Hito 2, y antes de instalar en HANA |
| T-06 | Traducir a HANA los procedimientos del Hito 2 siguiendo la sección 3-quater de `EQUIVALENCIAS_POSTGRESQL_HANA.md` (alias en `UPDATE`, bucle `WHILE`, `LIKE_REGEXPR`, `LOCATE`, funciones escalares). | Antes de instalar en HANA |
| T-07 | **Confirmar con Sandra (D-50).** El procedimiento no permite retirar a la última persona de una solicitud: pide cancelarla. El prototipo sí lo permitía y mostraba «sin personas». Si prefiere lo del prototipo, se cambia en un solo lugar. | Presentación del prototipo |

---

## 5. Resueltos

| # | Tema | Registrado | Resolución |
| --- | --- | --- | --- |
| P-96 | Móvil (responsive): revisar cada pantalla en celular. | 2026-10-25 | Construido (D-177); falta probar en teléfonos reales (P-107) |
| P-97 | Varios roles: cambiar de rol desde la aplicación. | 2026-10-25 | Construido (D-176) |
| P-98 | Coordinador: agregar o quitar personas después de aprobar (corrección de emergencia con sustento, reflejada en Vigilancia). | 2026-10-25 | Construido (D-169 a D-175); ver P-106 |
| P-99 | Incidencias: una sola pantalla; lo que registra el Coordinador queda confirmado; botón de Control de accesos lleva a ella con la persona. | 2026-10-25 | Construido (D-165 a D-167) |
| P-105 | Catálogos de Área y Cargo editables desde la aplicación. | 2026-10-26 | Construido (D-168) |
| P-100 | Reporte de accesos: «Sale» → «Salió». | 2026-10-25 | Construido (D-160) |
| P-101 | Autocompletado de empresa y de personas al crear la solicitud. | 2026-10-25 | Construido (D-162) |
| P-102 | Limpiar nombres al cambiar un DNI autocompletado. | 2026-10-25 | Construido (D-161) |
| P-103 | Correos en copia del asistente: sí se envían; en modo prueba salen todos a una sola dirección. | 2026-10-25 | Aclarado (D-164) |
| P-104 y P-94 | Quitar el botón «Contraseña» de la barra superior. | 2026-10-25 | Construido (D-163) |
| P-70 y P-82 | Botón «Registrar incidencia» en cada persona de Control de accesos (como el prototipo). | 2026-10-24 | Construido (D-146) |
| P-56 | Estilo de la web: se construyó con el diseño del prototipo aprobado. | 2026-10-19 | Construido (según prototipo) |
| P-108 | **Conversación por correo:** quien responde por correo no deja rastro en el sistema, y `References` apunta solo a la raíz del hilo. Decidir si hace falta registro o cadena completa. | 2026-10-29 | Equipo | Piloto con usuarios | Pendiente |
| P-109 | **Aviso a Vigilancia en aprobación parcial:** confirmar si lista solo a las personas que esa decisión autoriza (hoy) o a todas las aprobadas hasta el momento, y si 2 minutos bastan para fusionar los avisos de decisión. | 2026-10-29 | Sandra | Piloto con usuarios | Pendiente |
| P-110 | **Correo con adjuntos en Gmail real:** comprobar que llegan los 2 archivos y que se mantiene el hilo. `EnviadorSmtp` con MailKit no se compiló ni ejecutó en el entorno de pruebas. | 2026-10-29 | Equipo | Piloto con usuarios | Pendiente |
| P-111 | **Seguridad de adjuntos:** la firma del archivo confirma su familia, no que esté sano ni libre de virus. Decidir si hace falta antivirus/escaneo antes de producción. | 2026-10-29 | Equipo / TI | Antes de producción | Pendiente |
| P-112 | **Retención del correo `Correo:RetencionSegundos` (15 s):** ajustar con el tiempo real de subida; si se excede, el primer correo sale sin el archivo. | 2026-10-29 | Equipo | Piloto con usuarios | Pendiente |
| P-113 | **Reglas de adjuntos:** ¿copiar documentos al «Reutilizar»?, ¿adjuntar también en decisión/cancelación?, ¿bastan 5 MB y 2 documentos? | 2026-10-29 | Sandra | Piloto con usuarios | Pendiente |
| P-114 | **Tipos y sedes (Entrega H):** confirmar con Sandra: (a) ¿Proveedor sigue «Próximamente» hasta definir sus campos? [superado por la Entrega 1 de Proveedor]; (b) ¿ocultar «Personal interno visitante»?; (c) ¿el Coordinador de Magdalena es el mismo de VES o hay otro?; (d) ¿la placa admite solo un vehículo? | 2026-10-29 | Sandra | Piloto |
| P-115 | **Licencias por sede:** el administrador debe asignar licencias de solicitante y Coordinador en Magdalena (y Vigilancia solo ve VES). Definir quién lo hace y si Vigilancia necesita ver Magdalena. | 2026-10-29 | Administrador | Antes de usar Magdalena |
| P-116 | **Contratista:** ¿los correos de contacto deben copiarse a los avisos?; ¿se exige SCTR/EPP al contratista según zona (hoy sí, por la zona elegida)?; ¿falta algún dato (p. ej. documento de la empresa)? | 2026-10-29 | Sandra | Piloto |
| P-117 | **Proveedor — principal denegado o retirado tras la llegada:** hoy la entrega queda EN_ESPERA. Definir el desenlace. | 2026-11-02 | Sandra | Piloto |
| P-118 | **Proveedor — cierre del día:** entregas en EN_ESPERA/INGRESO/EN_ATENCION/RECEPCIONADO sin salida no se tocan. Definir el cierre. | 2026-11-02 | Sandra | Piloto |
| P-119 | **Proveedor — personal de apoyo:** ¿puede ingresar tras la recepción?, ¿sale antes que el principal? | 2026-11-02 | Sandra | Piloto |
| P-120 | **Proveedor — principal desaprobado tras la llegada:** la entrega no se desactiva (solo en PROGRAMADO). | 2026-11-02 | Sandra | Piloto |
| P-121 | **Proveedor — sin «responsable de atención»:** confirmar que no se pide. | 2026-11-02 | Sandra | Entrega 2 |
| P-122 | **Proveedor — salida sin checklist (supuesto).** Confirmar. | 2026-11-02 | Sandra | Entrega 3 |
| P-123 | **Proveedor — llegada solo el día programado; editar y cancelar solo antes de la llegada (supuestos).** Confirmar. | 2026-11-02 | Sandra | Entrega 3 |
| P-124 | **«No se presentó» sin ejecutor en la web:** programarlo como servicio de fondo (Entrega 3). | 2026-11-02 | Equipo | Entrega 3 |
| P-125 | **Tiempo real:** preguntar a TI instancias, IIS/proxy y WebSocket Protocol. | 2026-11-02 | TI | Entrega 4 |
| P-126 | **Correos por hito a Almacén:** propuesta = solo tablero. Confirmar. | 2026-11-02 | Sandra | Entrega 3 |
| P-127 | **Licencias de proveedor:** solo para pruebas de la Entrega 2 puede asignarlas con `DATOS_DEMO_PROVEEDOR.sql` (opcional); en producción **esperar al asistente del proveedor (Entrega 2b)**. | 2026-11-02 | Administrador | Hasta Entrega 2b |
| P-128 | **Alcance del calendario:** quien tiene la licencia de lectura ve todas las entregas. | 2026-11-03 | Sandra / Coordinación | Entrega 2 |
| P-129 | **Responsables elegibles** = personal con usuario y `LIC_CAF_ALMACEN` en la sede. | 2026-11-03 | Almacén | Entrega 2 |
| P-130 | **Atender desde el día programado** (no queda bloqueado pasada la medianoche si ya ingresó). | 2026-11-03 | Almacén | Entrega 2 |
| P-131 | **Terminar con observación opcional** (vacía = conforme). | 2026-11-03 | Almacén | Entrega 2 |
| P-132 | **El calendario muestra la entrega con el principal aprobado**, aunque un apoyo siga pendiente. | 2026-11-03 | Coordinación | Entrega 2 |
| P-133 | **Cierre automático «no se presentó»:** sin ejecutor hasta la Entrega 3. | 2026-11-03 | Desarrollo | Entrega 3 |
| P-134 | **Desviaciones del proveedor:** permisos añadidos a las licencias de Vigilancia y Coordinador de proveedor (el Coordinador ve todas las desviaciones de la sede). | 2026-11-03 | Sandra | Entrega 2 |
| P-135 | **Reserva de exclusa no liberada sola al fin del día** hasta la Entrega 3; Almacén cancela a mano. | 2026-11-03 | Desarrollo | Entrega 3 |
| P-136 | **Persona principal vuelve a ESPERADA tras la verificación;** DENTRO solo al validar ingreso. Sin re-verificación aún. | 2026-11-03 | Desarrollo | Entrega 3 |
| P-137 | **Cambio de fecha con la entrega EN_ESPERA no bloqueado;** confirmar color rojo de «Ingreso denegado». | 2026-11-03 | Sandra | Entrega 2 |
| P-138 | **«Retiró sin ingresar» deja a la persona principal como NO_SE_PRESENTO.** | 2026-11-05 | Sandra | Bloque 2 |
| P-139 | **Exclusa hasta la salida (opción B):** una salida no registrada bloquea la exclusa; sin liberación manual. | 2026-11-05 | Sandra | Bloque 2 |
| P-140 | **Quitar a la única persona = solicitud RECHAZADA** (con advertencia y confirmación); no se cancela. | 2026-11-05 | Sandra | Bloque 3 |
| P-141 | **Corregir datos en emergencia cambia el registro global de la persona** (se ve en todas sus solicitudes). | 2026-11-05 | Sandra | Bloque 3 |
| P-142 | **Proveedor ya EN_ESPERA o más: no se corrigen ni quitan personas** (propuesta); usar «Retiró sin ingresar». | 2026-11-05 | Sandra | Bloque 3 |
| P-143 | **Checklist de salida del proveedor (provisional):** confirmar texto, apoyo y criticidad. | 2026-11-05 | Sandra | Bloque 3 |
| P-144 | **Sugerencias de correo muestran todos los usuarios activos** a cualquier solicitante. | 2026-11-05 | Sandra | Bloque 4 |
| P-145 | **Hora de corte del día de proveedores solo por SQL** (sin pantalla de administración). | 2026-11-06 | Sandra | Cierre forzado |
| P-146 | **Aviso de salida pendiente cada hora** a Vigilancia (copia Almacén): confirmar frecuencia y destinatarios. | 2026-11-06 | Sandra | Cierre forzado |
| P-147 | **Salida tardía avisa a los aprobadores (Coordinador)**; confirmar destinatario y copias. | 2026-11-06 | Sandra | Cierre forzado |
| P-148 | **Persona DENTRO tras un cierre forzado sigue DENTRO** sin tope de tiempo hasta registrar su salida. | 2026-11-06 | Sandra | Cierre forzado |
| P-149 | **«No se presentó» de proveedor ahora es automático** (servicio cada minuto); el de visitantes normales sigue sin ejecutor (P-133). | 2026-11-06 | Desarrollo | Cierre forzado |
| P-150 | **Refresco automático cada 10 s** (calendario y Vigilancia): confirmar intervalo y si se extiende a otras pantallas. | 2026-11-06 | Sandra | Refresco |
| P-151 | **EN_ESPERA: el Coordinador solo consulta** (sin corrección de emergencia). | 2026-11-06 | Sandra | Bloque 5 |
| P-152 | **Perder la aprobación en EN_ESPERA devuelve a PROGRAMADO** y exige verificar de nuevo al reaprobar. | 2026-11-06 | Sandra | Bloque 5 |
| P-153 | **El acceso a Vigilancia abre directo la ventana de la acción**; en el calendario el solicitante ve Ver solicitud / Duplicar / Cancelar (Cancelar deshabilitado si la entrega ya no está PROGRAMADA). Confirmar si «Duplicar» se queda o se quita para proveedores. | 2026-11-06 | Sandra | Bloque 5 |
| P-155 | **Adjuntos: 10 documentos y 20 MB en total por solicitud** (antes 2). Probar con PDF reales que el correo sale completo y que los buzones del grupo aceptan ese tamaño. | 2026-11-06 | Sandra | D-222 |
| P-154 | **Filtro por tipo solo de pantalla**, recordado por navegador; sin filtro en Desviaciones e Incidencias. | 2026-11-06 | Sandra | Filtro por tipo |
| P-156 | ~~Proveedor solo con licencia de proveedor no ve su solicitud~~ **Resuelto en D-224** (2026-11-09). | 2026-11-09 | Sandra | 2b-1 |
| P-157 | ~~**2b-2**~~ **Resuelto en D-225** (2026-11-09):: verificación y validación de ingreso por cada transportista (EN_ESPERA con todos verificados; INGRESO con el primero). Definir retiro/rechazo previo al ingreso. | 2026-11-06 | Sandra | 2b-1 |
| P-158 | **D-225 validar con Sandra:** (a) en verificación en grupo cada persona recibe su propia desviación (misma descripción/coordinador); (b) los datos del transportista no se editan tras enviar la solicitud (solo Coordinador, emergencia); (c) el rol transportista/ayudante es fijo; en emergencia el Coordinador elige el rol al agregar (D-226) y un transportista nuevo devuelve la entrega EN_ESPERA a PROGRAMADO (confirmar con Sandra); (d) la verificación en grupo no admite equipos/herramientas (esa persona se verifica sola); (e) valor inicial de `EXCLUSA_CAPACIDAD` = 1 y quién lo cambia. | 2026-11-09 | Sandra | 2b-2 |
| P-164 | **D-253 iconos, validar con Sandra:** (a) los listados densos muestran solo icono con tooltip (Mis solicitudes, Bandeja del Coordinador); detalle, Revisar y Vigilancia muestran icono y texto, y en celular solo icono salvo las acciones principales de Vigilancia; (b) aún con texto sin icono: tarjetas del panel de Proveedores, Usuarios, Personal, catálogos, Reporte e Incidencias y las ventanas de confirmación; (c) ficha de ayuda por pantalla con ficha técnica para todos (2C-3d). | 2026-11-19 | Sandra | Iconos |
| P-163 | **D-252 reenvío de correo, validar con Sandra:** (a) «mismos destinatarios» = todos los que ya recibieron algún aviso de esa solicitud (Para y Cc), más el solicitante y las copias; no incluye a los de reenvíos anteriores; (b) lo puede usar cualquiera que pueda ver la solicitud (solicitante, Coordinación, Almacén en consulta); (c) falta el panel «Correos» en la ventana de detalle de Vigilancia (hoy solo en Mis solicitudes, Almacén y Coordinación); (d) el motivo del error de envío se muestra tal cual a todos los involucrados: confirmar que no hay problema en que vean mensajes técnicos del servidor de correo. | 2026-11-19 | Sandra | Reenvío |
| P-162 | **Motor de tipos de ingreso y flujos nuevos (pendiente, reunión del usuario):** (a) campos propios por tipo guardados como texto en formato canónico con un tipo configurado (texto, número, fecha, lista) y validación en el servidor; (b) licencia de «aprobador» elegida por el solicitante (personal interno, despacho de tableros / salida de almacén para entrega al cliente); (c) flujos armados por pasos (aprobación, almacén con o sin exclusa, vigilancia, correo). Preguntas abiertas: quiénes aprueban cada flujo, qué datos pide almacén y qué se verifica en portería. Sin construir hasta definir requerimientos. | 2026-11-19 | Usuario | Tipos nuevos |
| P-161 | **D-251 vencimiento, validar con Sandra:** (a) la solicitud no decidida pasa a «Vencida» cuando el día de la visita (o el último día de la franja) ya pasó, según la hora de corte configurable (hoy 00:00); (b) una vencida no se aprueba: el solicitante usa «Reutilizar» con fecha nueva; (c) «APROBADA_PARCIAL» no vence; (d) el parámetro de horas de anticipación está apagado (0): confirmar si se activará y con cuántas horas; (e) pestaña «Fuera de tiempo» visible para quien puede aprobar el tipo o ve todas. | 2026-11-19 | Sandra | Vencimiento |
| P-160 | **D-233 validar con Sandra:** colores de las etiquetas de tipo (Visitante verde azulado, Contratista violeta, Proveedor naranja) y que «Personas que ingresan» (3 líneas + «+N más») sea lo que quiere ver en los listados; si desea etiquetas también en Reporte e Incidencias. | 2026-11-11 | Sandra | Etiquetas |
| P-159 | **D-227 contratista por franja, validar con Sandra:** (a) checklist del contratista es **provisional** (script 26); (b) «fuera de franja» se mide solo por día (fecha del servidor); las horas son aproximadas y no restringen; (c) una persona DENEGADA queda denegada para todos los días; (d) una franja con personas que salieron (ESPERADA) puede cancelarse/editarse al no haber «movimiento» en el estado: conviene bloquear si hubo registros; (e) días de una solicitud pendiente no se editan (cancelar y recrear). | 2026-11-09 | Sandra | Contratista |
| P-165 | **D-255, validar con Sandra:** (a) RESUELTO en D-259 (ver «Resueltos»): quien inició siempre puede cerrar; la licencia aparte permite cerrar cualquier atención de las empresas asignadas. **Por confirmar con Sandra:** una empresa que nadie inició aún (PENDIENTE) la puede cerrar cualquiera de sus almaceneros; ¿está bien o solo debe cerrarla quien tenga la licencia? (b) las acciones que el usuario no puede usar ya no se muestran en las tarjetas de Proveedores; solo queda la nota pequeña con el motivo cuando no hay ninguna acción; (c) «Registrar salida (tardía)» en ámbar; (d) el menú lateral con iconos y el asistente de nueva solicitud con iconos no se probaron en navegador real. | 2026-11-19 |
| P-166 | **D-256 ficha de ayuda, validar con Sandra:** (a) que el texto de los 5 manuales piloto (Mis solicitudes, Nueva solicitud, Bandeja, Vigilancia, Proveedores) describa bien el uso real; (b) que ver nombres de SPs y tablas sea aceptable para todos los usuarios; (c) redactar el manual del resto de pantallas (Detalle, Revisar, Desviaciones, Incidencias, Reporte, Usuarios, Personal, Catálogos); (d) iconos ⓘ de glosario por campo (pendiente). | 2026-11-19 |
| P-167 | **D-257, validar con Sandra:** (a) parámetro «Permitir incidencias a quien ya salió» en No por defecto; RESUELTO en D-259: aplica por igual a Vigilancia y a Coordinación, sin exención del Coordinador; (b) las incidencias ya registradas a personas que salieron se conservan; (c) en tablas las acciones muestran solo icono: confirmar que se entienden con el tooltip (Editar, Subtipos, Decidir, Revisar); (d) el barrido de iconos es automático por texto: no se revisó pantalla por pantalla en navegador real. | 2026-11-19 |
| P-168 | **D-258, validar con Sandra:** (a) ¿qué usuarios reciben la licencia de configuración (todos los coordinadores o uno concreto)?; (b) confirmar la lista de catálogos y parámetros bajo la licencia y que Tipos de ingreso, Almacén por empresa, Áreas, Cargos y los demás parámetros sigan siendo solo del Administrador; (c) el selector de sede de las zonas solo se vio con datos simulados (hoy hay una sola sede). | 2026-11-19 |
| P-165a | «Cerrar sin atención»: ¿solo quien inició o también otros almaceneros? | 2026-11-19 | Resuelto (D-259): quien inició siempre; con la licencia `LIC_CAF_PROVEEDOR_CERRAR_SIN_ATENCION`, cualquier atención de sus empresas asignadas. Control en el servidor. |
| P-167a | ¿El Coordinador queda exento del parámetro «Permitir incidencias a quien ya salió»? | 2026-11-19 | Resuelto (D-259): no; el parámetro aplica igual a Vigilancia y Coordinación. |
| P-169 | **D-260, validar con Sandra:** (a) ¿quién es el «Coordinador de Almacén» y a quién se asigna la licencia `LIC_CAF_COORD_ALMACEN`?; (b) confirmar que, si el almacenero de la otra entrega es el mismo que pide, no se le exige permiso; (c) confirmar que se pide conformidad a cada entrega con vehículos por ingresar (no solo a una); (d) el aviso Confirmar/Rechazar se ve al refrescar la pantalla (cada 10 s) y solo si no hay otra ventana abierta. | 2026-11-20 |
| P-170 | **D-261, validar con Sandra:** (a) el selector de plazas solo sale con más de 1 vehículo y más de 1 plaza libre; ¿cada conductor agregado es un vehículo con su propia placa? (se asume que sí); (b) con la atención en curso y todos los vehículos dentro, Vigilancia no puede registrar la salida (regla vigente); la liberación de la plaza por parte de Almacén se hizo en la Entrega 2b-2 (P-171); (c) por defecto 1 plaza: los vehículos entran de uno en uno. | 2026-11-22 |
| P-171 | **D-263, validar con Sandra:** (a) la liberación temprana solo aplica a entregas de más de 1 vehículo; ¿conviene también con 1? (hoy no); (b) puede liberar quien está a cargo de la entrega o el Coordinador de Almacén; (c) al terminar toda la atención se liberan todas las plazas aunque queden camiones dentro, y Vigilancia sigue registrando la salida real; si otra entrega ocupa la esclusa, el camión que sigue espera en portería; (d) la casilla del modal «Terminar atención» es opcional y solo aparece con vehículos por liberar; (e) las placas que se muestran son las declaradas por conductor en la solicitud. | 2026-11-22 |
| P-172 | **D-264, validar con Sandra:** (a) ¿a quiénes se asigna la licencia «Historial de Almacén» (Almacén y Vigilancia; ¿y el Coordinador?); (b) «Atendió» muestra a quien inició la atención de cada empresa; si otro la terminó, el bloque lo indica aparte; (c) la línea de tiempo muestra todos los eventos de la entrega, incluidos los de Vigilancia que viven en esa bitácora. | 2026-11-22 |
| P-173 | **D-265, validar con Sandra:** (a) ¿Vigilancia sube también documentos de personas que no trajeron equipos? (hoy sí, desmarcando el filtro); (b) ¿conviene volver obligatorio el documento (parámetro `DOCUMENTO_INGRESO_OBLIGATORIO`) y desde cuándo?; (c) tamaño máximo (10 MB por defecto, hasta 30); (d) ¿el Solicitante o el Coordinador deben ver estos documentos? (hoy no); (e) tiempo de conservación de los documentos. |
| P-174 | **D-266, validar con Sandra:** (a) quien reservó la entrega puede cerrar sin atención aun antes de iniciar; (b) el resto de almaceneros solo cierra la empresa que les falta, después de iniciada la atención; (c) una empresa detenida por otro solo la cierra quien la inició o quien tenga la licencia. |
| P-175 | **D-267, decidir con el usuario:** «ceder atención» tras iniciar (transferir empresas en atención a otro almacenero de esa empresa, con su cupo). Falta definir: qué empresas se ceden (todas las del almacenero o elegir), quién recibe, y cómo figura en «Atendió» y en la línea de tiempo. |
| P-176 | **D-268:** ¿exigir también en la base de datos el «Responsable designado del área usuaria» del contratista? Hoy solo lo exige el formulario. Revisar con Sandra el rótulo y qué hacer con solicitudes de contratista antiguas sin responsable. |
| P-177 | **D-270/D-272:** ¿quién consulta los documentos de ingreso? | 2026-11-23 | Resuelto (D-272): Vigilancia y quien tenga la licencia «Consultar documentos de ingreso» (por defecto los coordinadores); Almacén no. |
| P-178 | **D-271:** en producción, ¿se activa `Correo:EnvioAutomatico=true` desde el inicio y se pone además un tope diario de envíos? (el proveedor corta al pasar su límite). | 2026-11-24 | Abierto |
| P-179 | **D-276:** ¿es correcta mi interpretación del transporte por empresa (PT/TA solo servicio tipo Cabify; TE/TS cliente o contratado)? | 2026-11-27 | Abierto |
| P-180 | **D-276:** los conductores de despacho no exigen SCTR/EPP; la guía se revisa en la SALIDA. ¿Confirmar con Almacén/Vigilancia? | 2026-11-27 | Abierto |
| P-181 | **D-276:** plantillas de correo aún hablan de OC/proveedor para despachos; falta capa .NET/web. Al subir «Reabrir» (2C-3i) a la rama pueden aparecer conflictos en archivos comunes. | 2026-11-27 | Abierto |
| P-182 | **D-277:** el ingreso vehicular entre almaceneros (listas por sede), Coordinador de Almacén, Cerrar sin atención e Historial de Almacén siguen compartidos entre proveedores y despachos. Separarlos en la reorganización de licencias. | 2026-11-27 | Abierto |

| P-183 | **D-278:** primera propuesta de Despacho en pantalla: revisar textos, orden de campos, pestañas y tarjeta. Falta: pantalla de transporte por empresa (Parámetros), parámetros de modo del dashboard y «sin ingreso vehicular», plantillas de correo (P-181), manual. C# sin compilar y sin ver en navegador. | 2026-11-29 | Abierto |

| P-184 | **D-279:** revisar en navegador: vista Día por defecto, barra fija de filtros rápidos (¿tapa contenido en móvil?), tarjetas proveedor/despacho, formulario sin OF, empresa de transporte con autocompletado, bloqueo de «Sin ingreso vehicular». C# sin compilar. | 2026-11-29 | Abierto |
| P-185 | **D-279:** en proveedor el RUC de la empresa de transporte se guarda en una llamada aparte (no atómica); si falla, la solicitud queda creada sin RUC. Evaluar moverlo dentro del SP de creación. Asignar la licencia `LIC_CAF_COORD_DESPACHO` a los coordinadores. | 2026-11-29 | Abierto |

| P-186 | **D-280:** revisar en navegador la ventana de roles y la de usuario (marcado/bloqueo «por rol»). C# sin compilar. Los roles de ejemplo («Rol Solicitante», etc.) los crea el administrador; no se sembró ninguno. La lista de usuarios sigue mostrando licencias (incluye las que vienen de roles), no nombres de rol. | 2026-11-29 | Abierto |
| P-187 | **D-280:** al desactivar un rol, sus licencias se retiran de los usuarios la próxima vez que se sincronicen (editar el rol o el usuario); no hay sincronización inmediata al activar/desactivar solo. Revisar si se quiere inmediata. | 2026-11-29 | Abierto |

| P-188 | **D-281:** asignar `LIC_CAF_CUPOS` (sola o en un rol) a quien deba ajustar cupos y revisar la pantalla «Cupos de atención». Decidir si la capacidad de la esclusa (`EXCLUSA_CAPACIDAD`) también debe entrar en esta licencia; hoy no. C# sin compilar; nada visto en navegador. | 2026-11-29 | Abierto |

| P-186 | **D-282:** los alias se expanden al elegirlos (no se guardan como referencia). Si se quiere que un cambio del alias afecte solicitudes aún no enviadas o futuros reenvíos, habrá que guardar la referencia y expandir al enviar. Revisar en navegador la pantalla y la sugerencia 👥. C# sin compilar. | 2026-11-29 | Abierto |

| P-187 | **D-285:** `EnviadorResend` sin compilar ni probar contra Resend real. Verificar: que acepte las cabeceras `In-Reply-To`/`References` y, con `ResendMessageId=true`, el `Message-ID`; el hilo en Outlook/Gmail; el consumo de cuota (cada destinatario cuenta). Pendiente verificar un dominio propio. | 2026-11-30 | Abierto |
| P-192 | **D-288/D-288b/D-289:** ya probado en navegador (subida, aviso provisional, traslado, subcarpetas por solicitud). Falta probar el correo con adjuntos en Drive, los documentos de ingreso y correr ESCRITURA en base limpia. | 2026-12-04 | Abierto |
| P-193 | **D-288:** decidir el camino definitivo de Google (Workspace «interno» o app publicada con página de privacidad); con la app en modo Prueba el token caduca a los 7 días. Definir qué hacer con los archivos de Drive al limpiar datos demo. | 2026-12-04 | Abierto |
| P-188 | **D-285:** el plan gratis de Render duerme la web y con ella el envío de correos y el cierre de proveedor; para pruebas con correo estable usar un monitor que la mantenga despierta, o un servicio de pago. | 2026-11-30 | Abierto |
| P-189 | **D-286b:** hecho para personas externas (conductores, visitantes), nombre del transportista y contacto responsable. Falta decidir si también van en mayúsculas: usuarios del sistema, personal interno (`personal.js`/`usuarios.js`), y dirección/marca/licencia del transportista. | 2026-12-02 | Parcial |
| P-190 | **D-286:** una empresa nueva del grupo no tiene parámetro `DESPACHO_SIN_OF:<codigo>` y cuenta como «no permitido» hasta crearlo (INSERT manual o pantalla). Valorar que el alta de empresa lo cree. | 2026-12-02 | Abierto |
| P-191 | **D-286:** el JS y el C# nuevos no se compilaron ni se vieron en navegador real (solo jsdom). Comprobar a ojo: OF y OV lado a lado, casilla «sin OF» según las empresas marcadas, campo «Detalle del transporte», pegado de varios números desde Excel. | 2026-12-02 | Abierto |
