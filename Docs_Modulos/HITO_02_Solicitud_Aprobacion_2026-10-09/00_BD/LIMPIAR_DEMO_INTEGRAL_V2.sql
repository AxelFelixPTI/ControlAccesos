-- ============================================================================================================
-- Archivo : LIMPIAR_DEMO_INTEGRAL_V2.sql      (OPCIONAL, solo pruebas; NO lo corre restaurar_bd.ps1)
-- Version : V2.0 2026-11-29 (D-283: tambien borra los despachos del demo y las empresas de transporte 2099900000N (20999000001 a 20999000009) del catalogo; sirve para el demo V1.0 y el V2)
--           V1.1 2026-11-22 (libera todas las plazas de la esclusa; las solicitudes de ingreso vehicular, D-260, se borran con la solicitud)
-- Proposito: borrar SOLO los datos de DATOS_DEMO_INTEGRAL_V2.sql (y de DATOS_DEMO_INTEGRAL.sql) para poder volver a cargarlo.
-- Borra  : todas las solicitudes que incluyen personas con DNI 7600NNNN (con lo que cuelga: personas, dias, operacion,
--          atenciones por empresa, empresas receptoras, documentos adjuntos, eventos, checklist, accesos, desviaciones,
--          transportistas, correos pendientes), las incidencias marcadas «[DEMO-INT]» y las personas externas 7600NNNN.
--          Libera la exclusa si la tenia una entrega demo.
-- NO toca: ninguna solicitud ni persona real, ni los demos de escenarios / proveedor / multiempresa, ni ningun usuario
--          ni las licencias dadas. Para vaciar TODO use LIMPIAR_DATOS_PRUEBA.sql (HITO_00_01).
-- ============================================================================================================
BEGIN;
SET LOCAL search_path TO "TRIANONSATELITAL_CAF_PRODD";

CREATE OR REPLACE FUNCTION pg_temp.borrar(p_oid regclass, p_cond TEXT, p_prof INT DEFAULT 0) RETURNS VOID LANGUAGE plpgsql AS $f$
DECLARE r RECORD;
BEGIN
    IF p_prof > 8 THEN RAISE EXCEPTION 'Profundidad excesiva en %', p_oid; END IF;
    FOR r IN SELECT c.conrelid::regclass AS hija, a.attname AS col_hija, ra.attname AS col_padre
             FROM pg_constraint c
             JOIN pg_attribute a  ON a.attrelid = c.conrelid  AND a.attnum  = c.conkey[1]
             JOIN pg_attribute ra ON ra.attrelid = c.confrelid AND ra.attnum = c.confkey[1]
             WHERE c.contype = 'f' AND c.confrelid = p_oid AND array_length(c.conkey, 1) = 1 AND c.conrelid <> p_oid
    LOOP
        PERFORM pg_temp.borrar(r.hija, format('%I IN (SELECT %I FROM %s WHERE %s)', r.col_hija, r.col_padre, p_oid, p_cond), p_prof + 1);
    END LOOP;
    EXECUTE format('DELETE FROM %s WHERE %s', p_oid, p_cond);
END $f$;

-- Se guardan primero los ids: al borrar las personas de cada solicitud la condicion ya no las encontraria.
CREATE TEMP TABLE tmp_int_sol ON COMMIT DROP AS
    SELECT DISTINCT SP."ID_Solicitud" AS id
      FROM "CAF_Solicitud_Persona" SP
      JOIN "CAF_Persona_Externa" PE ON PE."ID_Persona_Externa" = SP."ID_Persona_Externa"
     WHERE PE."Numero_Documento" ~ '^7600[0-9]{4}$';

DO $$
DECLARE v_n INT;
BEGIN
    SELECT COUNT(*) INTO v_n FROM tmp_int_sol;
    RAISE NOTICE 'Solicitudes del demo integral encontradas: %', v_n;
    -- V1.1 2026-11-22 (D-261): una entrega puede tener varias plazas (una fila por plaza); se liberan todas y se limpia quién y cuándo las ocupó.
    UPDATE "CAF_Exclusa" SET "ID_Solicitud_Actual" = NULL, "Fecha_Ocupada" = NULL, "ID_Usuario_Ocupa" = NULL WHERE "ID_Solicitud_Actual" IN (SELECT id FROM tmp_int_sol);
    PERFORM pg_temp.borrar('"CAF_Incidencia"'::regclass, '"Descripcion" LIKE ''[DEMO-INT]%''');
    PERFORM pg_temp.borrar('"CAF_Solicitud"'::regclass, '"ID_Solicitud" IN (SELECT id FROM tmp_int_sol)');
    DELETE FROM "CAF_Empresa_Transporte" WHERE "Ruc" ~ '^2099900000[0-9]$';   -- D-283: empresas de transporte del demo
    PERFORM pg_temp.borrar('"CAF_Persona_Externa"'::regclass, '"Numero_Documento" ~ ''^7600[0-9]{4}$''');
END $$;
COMMIT;
