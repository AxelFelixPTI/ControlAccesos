-- =============================================================================
-- SP_CAF_CORREO_ALIAS_ALL.sql   V1.0 2026-11-29 (D-282)
-- Alias de correo personales.
--   1 ERP_CAF_CORREO_ALIAS_LISTAR(usuario)                      los alias del usuario (no los de otros)
--   2 ERP_CAF_CORREO_ALIAS_GUARDAR(usuario, id, nombre, correos) alta (id = 0) o edición de un alias propio
--   3 ERP_CAF_CORREO_ALIAS_ELIMINAR(usuario, id)                baja lógica de un alias propio
-- Códigos: 100, 101, 400, 404, 409, 500. HANA: sin ILIKE; el nombre se compara con UPPER().
-- =============================================================================
SET search_path TO "TRIANONSATELITAL_CAF_PRODD";

DROP FUNCTION IF EXISTS "ERP_CAF_CORREO_ALIAS_LISTAR"(BIGINT);
CREATE OR REPLACE FUNCTION "ERP_CAF_CORREO_ALIAS_LISTAR"("HV_UsuarioID" BIGINT)
RETURNS TABLE ("ID_Correo_Alias" BIGINT, "Nombre" VARCHAR, "Correos" VARCHAR, "Cantidad" INT)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
BEGIN
    -- V1.0 2026-11-29
    RETURN QUERY
    SELECT A."ID_Correo_Alias", CAST(A."Nombre" AS VARCHAR), CAST(A."Correos" AS VARCHAR),
           CAST(CARDINALITY(STRING_TO_ARRAY(A."Correos", ';')) AS INT)
      FROM "CAF_Correo_Alias" A
     WHERE A."ID_Usuario" = "HV_UsuarioID" AND A."Eliminado" = 'N'
     ORDER BY UPPER(A."Nombre");
END;
$$;

CREATE OR REPLACE PROCEDURE "ERP_CAF_CORREO_ALIAS_GUARDAR"(
    IN    "HV_UsuarioID"    BIGINT,
    IN    "HV_ID_Alias"     BIGINT,
    IN    "HV_Nombre"       VARCHAR(100),
    IN    "HV_Correos"      VARCHAR(8000),
    INOUT "HV_Codigo_Resp"  INT DEFAULT NULL,
    INOUT "HV_Mensaje"      VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_nom    VARCHAR(100) := TRIM(COALESCE("HV_Nombre", ''));
    lv_arr    TEXT[]; lv_ok TEXT[] := ARRAY[]::TEXT[]; lv_c TEXT; lv_n INT;
BEGIN
    -- V1.0 2026-11-29
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_CORREO_ALIAS_GUARDAR';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN; END IF;
        IF LENGTH(lv_nom) < 2 OR LENGTH(lv_nom) > 40 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'El nombre del alias debe tener de 2 a 40 caracteres.'; RETURN; END IF;
        IF lv_nom !~ '^[A-Za-z0-9ÁÉÍÓÚÑáéíóúñ_.\- ]+$' THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'El nombre del alias solo admite letras, números, espacio, guion, guion bajo y punto.'; RETURN; END IF;
        -- correos: separados por ; , o espacio; en minúsculas, sin repetidos
        lv_arr := REGEXP_SPLIT_TO_ARRAY(LOWER(TRIM(COALESCE("HV_Correos", ''))), '[;,[:space:]]+');
        FOREACH lv_c IN ARRAY lv_arr LOOP
            IF lv_c = '' THEN CONTINUE; END IF;
            IF lv_c !~ '^[^\s@;,]+@[^\s@;,]+\.[^\s@;,]+$' OR LENGTH(lv_c) > 150 THEN
                "HV_Codigo_Resp" := 400; "HV_Mensaje" := '«' || LEFT(lv_c, 60) || '» no parece un correo válido.'; RETURN;
            END IF;
            IF NOT (lv_c = ANY (lv_ok)) THEN lv_ok := lv_ok || lv_c; END IF;
        END LOOP;
        IF CARDINALITY(lv_ok) = 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Agregue al menos un correo al alias.'; RETURN; END IF;
        IF CARDINALITY(lv_ok) > 100 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Un alias admite hasta 100 correos.'; RETURN; END IF;
        -- nombre único por usuario (sin distinguir mayúsculas)
        SELECT COUNT(*) INTO lv_n FROM "CAF_Correo_Alias" A
         WHERE A."ID_Usuario" = "HV_UsuarioID" AND A."Eliminado" = 'N' AND UPPER(A."Nombre") = UPPER(lv_nom) AND A."ID_Correo_Alias" <> COALESCE("HV_ID_Alias", 0);
        IF lv_n > 0 THEN "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'Ya tiene un alias con ese nombre.'; RETURN; END IF;
        IF COALESCE("HV_ID_Alias", 0) = 0 THEN
            INSERT INTO "CAF_Correo_Alias" ("ID_Usuario","Nombre","Correos","UsuarioID_Create") VALUES ("HV_UsuarioID", lv_nom, ARRAY_TO_STRING(lv_ok, ';'), "HV_UsuarioID");
        ELSE
            UPDATE "CAF_Correo_Alias" SET "Nombre" = lv_nom, "Correos" = ARRAY_TO_STRING(lv_ok, ';'), "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Correo_Alias" = "HV_ID_Alias" AND "ID_Usuario" = "HV_UsuarioID" AND "Eliminado" = 'N';
            IF NOT FOUND THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El alias no existe.'; RETURN; END IF;
        END IF;
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Alias guardado.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_CORREO_ALIAS_GUARDAR';
    END;
END;
$$;

CREATE OR REPLACE PROCEDURE "ERP_CAF_CORREO_ALIAS_ELIMINAR"(
    IN    "HV_UsuarioID"    BIGINT,
    IN    "HV_ID_Alias"     BIGINT,
    INOUT "HV_Codigo_Resp"  INT DEFAULT NULL,
    INOUT "HV_Mensaje"      VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
BEGIN
    -- V1.0 2026-11-29
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_CORREO_ALIAS_ELIMINAR';
    BEGIN
        UPDATE "CAF_Correo_Alias" SET "Eliminado" = 'Y', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Correo_Alias" = "HV_ID_Alias" AND "ID_Usuario" = "HV_UsuarioID" AND "Eliminado" = 'N';
        IF NOT FOUND THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El alias no existe.'; RETURN; END IF;
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Alias eliminado.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_CORREO_ALIAS_ELIMINAR';
    END;
END;
$$;
