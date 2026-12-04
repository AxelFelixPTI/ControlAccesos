-- =============================================================================
-- SP_CAF_ARCHIVO_DRIVE_ALL.sql   (2026-12-04, D-288)
-- Archivos en Google Drive: marcar un archivo como trasladado, listar los que siguen en la base y resumir.
--   ERP_CAF_FN_ARCHIVO_ADMIN(usuario)                  ¿administra catálogos (PER_CAF_ADMIN_CATALOGOS) en alguna sede?  (Y/N)
--   ERP_CAF_ARCHIVO_MARCAR_DRIVE(origen, id, drive, u) el archivo ya está en Drive: guarda el id y vacía Contenido
--   ERP_CAF_ARCHIVO_PENDIENTES(u, origen, desde, límite) archivos que siguen en la base (con contenido) para trasladarlos
--   ERP_CAF_ARCHIVO_RESUMEN(u)                         cuántos hay en la base y en Drive, por origen
-- Origen: 'ADJUNTO' (CAF_Solicitud_Adjunto) o 'DOC_INGRESO' (CAF_Documento_Ingreso). El traslado incluye también los retirados
-- (Eliminado = 'Y'): el contenido se conserva como evidencia y debe quedar en el mismo lugar que el resto.
-- Quién: el proceso de .NET con el usuario que subió el archivo (MARCAR_DRIVE) o un administrador (PENDIENTES y RESUMEN).
-- Requiere: 53_ALTER_ARCHIVOS_DRIVE.sql. Schema: TRIANONSATELITAL_CAF_PRODD.
-- HANA: sin cambios de lógica; BYTEA → BLOB. Las funciones que devuelven tabla pasan a procedimientos con parámetros de salida.
-- =============================================================================
SET search_path TO "TRIANONSATELITAL_CAF_PRODD", "CAF_GOVERNANCE";

CREATE OR REPLACE FUNCTION "ERP_CAF_FN_ARCHIVO_ADMIN"("HV_UsuarioID" BIGINT)
RETURNS CHAR(1)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_n INT := 0;
BEGIN
    -- V1.0 2026-12-04 (D-288): el usuario 0 es el proceso del sistema
    IF "HV_UsuarioID" IS NOT NULL AND "HV_UsuarioID" = 0 THEN RETURN 'Y'; END IF;
    IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN RETURN 'N'; END IF;
    SELECT COUNT(*) INTO lv_n
      FROM "CAF_GOVERNANCE"."Usuario_Licencia" UL
      JOIN "CAF_GOVERNANCE"."Usuario" U           ON U."ID_Usuario" = UL."ID_Usuario" AND U."Eliminado" = 'N' AND U."Activo" = 'Y'
      JOIN "CAF_GOVERNANCE"."Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia" AND L."Eliminado" = 'N' AND L."Activo" = 'Y'
      JOIN "CAF_GOVERNANCE"."Licencia_Permiso" LP ON LP."ID_Catalogo_Licencia" = L."ID_Catalogo_Licencia" AND LP."Eliminado" = 'N'
      JOIN "CAF_GOVERNANCE"."Catalogo_Permiso" P  ON P."ID_Catalogo_Permiso" = LP."ID_Catalogo_Permiso" AND P."Eliminado" = 'N' AND P."Activo" = 'Y'
     WHERE UL."ID_Usuario" = "HV_UsuarioID" AND UL."Eliminado" = 'N' AND P."Codigo" = 'PER_CAF_ADMIN_CATALOGOS';
    RETURN CASE WHEN lv_n > 0 THEN 'Y' ELSE 'N' END;
END;
$$;

-- -----------------------------------------------------------------------------
-- ERP_CAF_ARCHIVO_MARCAR_DRIVE   400 datos | 404 no existe | 100 listo (también si ya estaba en Drive con el mismo id)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_CAF_ARCHIVO_MARCAR_DRIVE"(
    IN    "HV_Origen"           VARCHAR(20),
    IN    "HV_ID"               BIGINT,
    IN    "HV_Drive_Archivo_Id" VARCHAR(100),
    IN    "HV_UsuarioID"        BIGINT,
    INOUT "HV_Codigo_Resp"      INT DEFAULT NULL,
    INOUT "HV_Mensaje"          VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_n INT := 0;
BEGIN
    -- V1.0 2026-12-04 (D-288)
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_ARCHIVO_MARCAR_DRIVE';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN; END IF;
        IF COALESCE("HV_Origen", '') NOT IN ('ADJUNTO', 'DOC_INGRESO') THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Origen no válido.'; RETURN; END IF;
        IF "HV_Drive_Archivo_Id" IS NULL OR LENGTH(TRIM("HV_Drive_Archivo_Id")) = 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Falta el identificador del archivo en Drive.'; RETURN; END IF;
        IF "HV_Origen" = 'ADJUNTO' THEN
            SELECT COUNT(*) INTO lv_n FROM "CAF_Solicitud_Adjunto" WHERE "ID_Solicitud_Adjunto" = "HV_ID";
            IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El archivo no existe.'; RETURN; END IF;
            UPDATE "CAF_Solicitud_Adjunto"
               SET "Almacen" = 'DRIVE', "Drive_Archivo_Id" = TRIM("HV_Drive_Archivo_Id"), "Drive_Fecha" = CURRENT_TIMESTAMP, "Contenido" = NULL,
                   "UsuarioID_Update" = CASE WHEN "HV_UsuarioID" > 0 THEN "HV_UsuarioID" ELSE "UsuarioID_Update" END, "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Solicitud_Adjunto" = "HV_ID" AND ("Almacen" = 'BD' OR "Drive_Archivo_Id" = TRIM("HV_Drive_Archivo_Id"));
        ELSE
            SELECT COUNT(*) INTO lv_n FROM "CAF_Documento_Ingreso" WHERE "ID_Documento_Ingreso" = "HV_ID";
            IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El archivo no existe.'; RETURN; END IF;
            UPDATE "CAF_Documento_Ingreso"
               SET "Almacen" = 'DRIVE', "Drive_Archivo_Id" = TRIM("HV_Drive_Archivo_Id"), "Drive_Fecha" = CURRENT_TIMESTAMP, "Contenido" = NULL,
                   "UsuarioID_Update" = CASE WHEN "HV_UsuarioID" > 0 THEN "HV_UsuarioID" ELSE "UsuarioID_Update" END, "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Documento_Ingreso" = "HV_ID" AND ("Almacen" = 'BD' OR "Drive_Archivo_Id" = TRIM("HV_Drive_Archivo_Id"));
        END IF;
        GET DIAGNOSTICS lv_n = ROW_COUNT;
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'El archivo ya está guardado en Drive con otro identificador.'; RETURN; END IF;
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Archivo trasladado a Drive.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_ARCHIVO_MARCAR_DRIVE';
    END;
END;
$$;

-- -----------------------------------------------------------------------------
-- ERP_CAF_ARCHIVO_PENDIENTES   solo administradores; con contenido, para subirlos a Drive; máximo HV_Limite (1 a 50)
-- Referencia: ADJUNTO → «S<id solicitud>»; DOC_INGRESO → «F<aaaammdd>» (día al que corresponde el documento)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CAF_ARCHIVO_PENDIENTES"("HV_UsuarioID" BIGINT, "HV_Origen" VARCHAR, "HV_Desde_ID" BIGINT, "HV_Limite" INT)
RETURNS TABLE ("ID" BIGINT, "Nombre_Archivo" VARCHAR, "Extension" VARCHAR, "Tipo_Contenido" VARCHAR, "Tamano_Bytes" BIGINT,
               "Hash_SHA256" VARCHAR, "Contenido" BYTEA, "Referencia" VARCHAR)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
DECLARE
    lv_lim INT := LEAST(GREATEST(COALESCE("HV_Limite", 10), 1), 50);
BEGIN
    -- V1.0 2026-12-04 (D-288)
    IF "ERP_CAF_FN_ARCHIVO_ADMIN"("HV_UsuarioID") <> 'Y' THEN RETURN; END IF;
    IF "HV_Origen" = 'ADJUNTO' THEN
        RETURN QUERY
        SELECT A."ID_Solicitud_Adjunto", CAST(A."Nombre_Archivo" AS VARCHAR), CAST(A."Extension" AS VARCHAR), CAST(A."Tipo_Contenido" AS VARCHAR), A."Tamano_Bytes",
               CAST(A."Hash_SHA256" AS VARCHAR), A."Contenido", CAST('S' || A."ID_Solicitud" AS VARCHAR)
          FROM "CAF_Solicitud_Adjunto" A WHERE A."Almacen" = 'BD' AND A."Contenido" IS NOT NULL AND A."ID_Solicitud_Adjunto" > COALESCE("HV_Desde_ID", 0)
         ORDER BY A."ID_Solicitud_Adjunto" LIMIT lv_lim;
    ELSIF "HV_Origen" = 'DOC_INGRESO' THEN
        RETURN QUERY
        SELECT D."ID_Documento_Ingreso", CAST(D."Nombre_Archivo" AS VARCHAR), CAST(D."Extension" AS VARCHAR), CAST(D."Tipo_Contenido" AS VARCHAR), D."Tamano_Bytes",
               CAST(D."Hash_SHA256" AS VARCHAR), D."Contenido", CAST('F' || TO_CHAR(D."Fecha_Registro", 'YYYYMMDD') AS VARCHAR)
          FROM "CAF_Documento_Ingreso" D WHERE D."Almacen" = 'BD' AND D."Contenido" IS NOT NULL AND D."ID_Documento_Ingreso" > COALESCE("HV_Desde_ID", 0)
         ORDER BY D."ID_Documento_Ingreso" LIMIT lv_lim;
    END IF;
END;
$$;

-- -----------------------------------------------------------------------------
-- ERP_CAF_ARCHIVO_CARPETA_SOLICITUD   nombre de la carpeta de Drive de una solicitud (D-288b):
--   «SOL-00512 - EMPRESA - Tipo de ingreso - 2026-12-04»  (un solo día)   o   «... - 2026-12-04 a 2026-12-18»  (contratista: intervalo)
-- Codigo = «SOL-00512», que identifica la carpeta aunque cambien la empresa o las fechas. Sin filas si la solicitud no existe.
-- Solo devuelve texto de nombre (sin datos personales); la usa el servidor al guardar y al trasladar archivos.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CAF_ARCHIVO_CARPETA_SOLICITUD"("HV_ID_Solicitud" BIGINT)
RETURNS TABLE ("Codigo" VARCHAR, "Carpeta" VARCHAR)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
DECLARE
    lv_cod VARCHAR; lv_emp VARCHAR; lv_tipo VARCHAR; lv_d1 DATE; lv_d2 DATE; lv_f VARCHAR;
BEGIN
    -- V1.0 2026-12-04 (D-288b)
    SELECT COALESCE(S."Codigo", 'SOL-' || LPAD(CAST(S."ID_Solicitud" AS VARCHAR), 5, '0')), S."Empresa_Visitante", T."Descripcion", CAST(S."Fecha_Hora_Prevista" AS DATE)
      INTO lv_cod, lv_emp, lv_tipo, lv_d1
      FROM "CAF_Solicitud" S JOIN "Catalogo_Tipo_Acceso" T ON T."ID_Catalogo_Tipo_Acceso" = S."ID_Catalogo_Tipo_Acceso"
     WHERE S."ID_Solicitud" = "HV_ID_Solicitud";
    IF lv_cod IS NULL THEN RETURN; END IF;
    lv_d2 := lv_d1;
    SELECT MIN(D."Fecha"), MAX(D."Fecha") INTO lv_d1, lv_d2 FROM "CAF_Solicitud_Dia" D WHERE D."ID_Solicitud" = "HV_ID_Solicitud" AND D."Eliminado" = 'N';
    IF lv_d1 IS NULL THEN
        SELECT CAST(S."Fecha_Hora_Prevista" AS DATE) INTO lv_d1 FROM "CAF_Solicitud" S WHERE S."ID_Solicitud" = "HV_ID_Solicitud";
        lv_d2 := lv_d1;
    END IF;
    lv_f := CASE WHEN lv_d1 = lv_d2 THEN TO_CHAR(lv_d1, 'YYYY-MM-DD') ELSE TO_CHAR(lv_d1, 'YYYY-MM-DD') || ' a ' || TO_CHAR(lv_d2, 'YYYY-MM-DD') END;
    -- sin «/» ni «\» (separan carpetas) y empresa acortada
    RETURN QUERY SELECT CAST(lv_cod AS VARCHAR),
        CAST(lv_cod || ' - ' || LEFT(TRIM(REPLACE(REPLACE(COALESCE(lv_emp, ''), '/', '-'), '\', '-')), 60) || ' - '
             || TRIM(REPLACE(REPLACE(COALESCE(lv_tipo, ''), '/', '-'), '\', '-')) || ' - ' || lv_f AS VARCHAR);
END;
$$;

-- -----------------------------------------------------------------------------
-- ERP_CAF_ARCHIVO_RESUMEN   solo administradores: una fila por origen
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CAF_ARCHIVO_RESUMEN"("HV_UsuarioID" BIGINT)
RETURNS TABLE ("Origen" VARCHAR, "En_BD" INT, "En_Drive" INT, "Bytes_BD" BIGINT)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
BEGIN
    -- V1.0 2026-12-04 (D-288)
    IF "ERP_CAF_FN_ARCHIVO_ADMIN"("HV_UsuarioID") <> 'Y' THEN RETURN; END IF;
    RETURN QUERY
    SELECT CAST('ADJUNTO' AS VARCHAR),
           CAST(COUNT(*) FILTER (WHERE A."Almacen" = 'BD') AS INT), CAST(COUNT(*) FILTER (WHERE A."Almacen" = 'DRIVE') AS INT),
           CAST(COALESCE(SUM(A."Tamano_Bytes") FILTER (WHERE A."Almacen" = 'BD'), 0) AS BIGINT)
      FROM "CAF_Solicitud_Adjunto" A
    UNION ALL
    SELECT CAST('DOC_INGRESO' AS VARCHAR),
           CAST(COUNT(*) FILTER (WHERE D."Almacen" = 'BD') AS INT), CAST(COUNT(*) FILTER (WHERE D."Almacen" = 'DRIVE') AS INT),
           CAST(COALESCE(SUM(D."Tamano_Bytes") FILTER (WHERE D."Almacen" = 'BD'), 0) AS BIGINT)
      FROM "CAF_Documento_Ingreso" D;
END;
$$;
