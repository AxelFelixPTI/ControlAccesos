-- =============================================================================
-- SP_CAF_SOLICITUD_EMPRESA_TRANSPORTE_ALL.sql   V1.0 2026-11-29 (D-279)
-- Empresas de transporte (RUC <-> nombre): validación, registro en el catálogo y búsqueda para sugerir.
--   1 ERP_CAF_FN_EMPRESA_TRANSPORTE_VALIDAR   nombre y RUC van juntos (ambos o ninguno) y el RUC tiene 11 dígitos ('' = correcto)
--   2 ERP_CAF_EMPRESA_TRANSPORTE_REGISTRAR    alta o actualización del nombre en el catálogo por RUC (uso interno de los SP)
--   3 ERP_CAF_SOLICITUD_TRANSPORTE_RUC_GUARDAR guarda el RUC de la empresa transportista de una solicitud (proveedor) y la registra
--   4 ERP_CAF_EMPRESA_TRANSPORTE_BUSCAR       sugerencias por nombre (desde 2 letras) o por RUC (desde 3 dígitos)
-- Códigos: 100, 101, 400, 404, 409, 500. HANA: UPPER(...) LIKE en lugar de ILIKE.
-- =============================================================================
SET search_path TO "TRIANONSATELITAL_CAF_PRODD";

CREATE OR REPLACE FUNCTION "ERP_CAF_FN_EMPRESA_TRANSPORTE_VALIDAR"("HV_Nombre" VARCHAR, "HV_Ruc" VARCHAR)
RETURNS VARCHAR(250)
LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
    lv_n VARCHAR(200) := NULLIF(TRIM(COALESCE("HV_Nombre", '')), '');
    lv_r VARCHAR(50)  := NULLIF(TRIM(COALESCE("HV_Ruc", '')), '');
BEGIN
    -- V1.0 2026-11-29
    IF lv_n IS NULL AND lv_r IS NULL THEN RETURN ''; END IF;
    IF lv_n IS NULL THEN RETURN 'Indique el nombre de la empresa de transporte del RUC escrito.'; END IF;
    IF LENGTH(lv_n) > 200 THEN RETURN 'La empresa de transporte no puede superar 200 caracteres.'; END IF;
    IF lv_r IS NULL THEN RETURN 'Indique el RUC de la empresa de transporte (11 dígitos).'; END IF;
    IF lv_r !~ '^[0-9]{11}$' THEN RETURN 'El RUC de la empresa de transporte debe tener 11 dígitos.'; END IF;
    RETURN '';
END;
$$;

CREATE OR REPLACE PROCEDURE "ERP_CAF_EMPRESA_TRANSPORTE_REGISTRAR"(
    IN "HV_Ruc" VARCHAR(11), IN "HV_Nombre" VARCHAR(200), IN "HV_UsuarioID" BIGINT
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
BEGIN
    -- V1.0 2026-11-29: sin RUC o sin nombre no hace nada; con RUC existente actualiza el nombre al último escrito
    IF NULLIF(TRIM(COALESCE("HV_Ruc", '')), '') IS NULL OR NULLIF(TRIM(COALESCE("HV_Nombre", '')), '') IS NULL THEN RETURN; END IF;
    UPDATE "CAF_Empresa_Transporte" SET "Nombre" = TRIM("HV_Nombre"), "Eliminado" = 'N', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
     WHERE "Ruc" = TRIM("HV_Ruc");
    IF NOT FOUND THEN
        INSERT INTO "CAF_Empresa_Transporte" ("Ruc","Nombre","UsuarioID_Create") VALUES (TRIM("HV_Ruc"), TRIM("HV_Nombre"), "HV_UsuarioID");
    END IF;
END;
$$;

-- Proveedor: el nombre de la empresa transportista ya lo guardó la creación o la edición; aquí van su RUC y el catálogo.
CREATE OR REPLACE PROCEDURE "ERP_CAF_SOLICITUD_TRANSPORTE_RUC_GUARDAR"(
    IN    "HV_ID_Solicitud" BIGINT,
    IN    "HV_Ruc"          VARCHAR(11),
    IN    "HV_UsuarioID"    BIGINT,
    INOUT "HV_Codigo_Resp"  INT DEFAULT NULL,
    INOUT "HV_Mensaje"      VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_nom   VARCHAR(200);
    lv_owner BIGINT;
    lv_n     INT;
    lv_err   VARCHAR(250);
BEGIN
    -- V1.0 2026-11-29
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_SOLICITUD_TRANSPORTE_RUC_GUARDAR';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN; END IF;
        SELECT COUNT(*), MAX(S."Empresa_Transportista"), MAX(S."ID_Usuario_Solicitante") INTO lv_n, lv_nom, lv_owner
          FROM "CAF_Solicitud" S WHERE S."ID_Solicitud" = "HV_ID_Solicitud" AND S."Eliminado" = 'N';
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'La solicitud no existe.'; RETURN; END IF;
        IF lv_owner <> "HV_UsuarioID" THEN "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'La solicitud no es suya.'; RETURN; END IF;
        lv_err := "ERP_CAF_FN_EMPRESA_TRANSPORTE_VALIDAR"(lv_nom, "HV_Ruc");
        IF lv_err <> '' THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := lv_err; RETURN; END IF;
        UPDATE "CAF_Solicitud" SET "Empresa_Transportista_RUC" = NULLIF(TRIM(COALESCE("HV_Ruc", '')), '') WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        CALL "ERP_CAF_EMPRESA_TRANSPORTE_REGISTRAR"("HV_Ruc", lv_nom, "HV_UsuarioID");
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'RUC de la empresa de transporte guardado.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CAF_SOLICITUD_TRANSPORTE_RUC_GUARDAR';
    END;
END;
$$;

DROP FUNCTION IF EXISTS "ERP_CAF_EMPRESA_TRANSPORTE_BUSCAR"(VARCHAR);
CREATE OR REPLACE FUNCTION "ERP_CAF_EMPRESA_TRANSPORTE_BUSCAR"("HV_Texto" VARCHAR)
RETURNS TABLE ("Ruc" VARCHAR, "Nombre" VARCHAR)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
DECLARE
    lv_q VARCHAR(100) := UPPER(TRIM(COALESCE("HV_Texto", '')));
BEGIN
    -- V1.0 2026-11-29: por RUC si son solo dígitos (desde 3), por nombre desde 2 letras; hasta 8
    IF lv_q ~ '^[0-9]+$' THEN
        IF LENGTH(lv_q) < 3 THEN RETURN; END IF;
        RETURN QUERY SELECT CAST(E."Ruc" AS VARCHAR), CAST(E."Nombre" AS VARCHAR) FROM "CAF_Empresa_Transporte" E
                      WHERE E."Eliminado" = 'N' AND E."Ruc" LIKE lv_q || '%' ORDER BY E."Nombre" LIMIT 8;
    ELSE
        IF LENGTH(lv_q) < 2 THEN RETURN; END IF;
        RETURN QUERY SELECT CAST(E."Ruc" AS VARCHAR), CAST(E."Nombre" AS VARCHAR) FROM "CAF_Empresa_Transporte" E
                      WHERE E."Eliminado" = 'N' AND UPPER(E."Nombre") LIKE '%' || lv_q || '%' ORDER BY E."Nombre" LIMIT 8;
    END IF;
END;
$$;
