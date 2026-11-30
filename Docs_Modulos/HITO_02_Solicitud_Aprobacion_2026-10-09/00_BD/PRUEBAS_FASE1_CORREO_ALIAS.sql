-- =============================================================================
-- Archivo : PRUEBAS_FASE1_CORREO_ALIAS.sql (D-282) — alias de correo personales. Termina en ROLLBACK.
-- =============================================================================
BEGIN;
SET search_path TO "TRIANONSATELITAL_CAF_PRODD";
CREATE TEMP TABLE pruebas (n SERIAL, prueba TEXT, esperado TEXT, obtenido TEXT, detalle TEXT) ON COMMIT DROP;
DO $$
DECLARE c INT; m VARCHAR(250); v_n INT; v_t TEXT; a BIGINT; u1 BIGINT := 987001; u2 BIGINT := 987002;
BEGIN
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, '', 'a@x.com', c, m);                INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Sin nombre: 400', '400', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Ventas<>', 'a@x.com', c, m);        INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Nombre con símbolos: 400', '400', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Correos_Ventas', '', c, m);         INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Sin correos: 400', '400', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Correos_Ventas', 'a@x.com; malo', c, m); INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Correo inválido: 400', '400', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Correos_Ventas', 'A@x.com; b@x.com, a@x.com  c@x.com', c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Alta válida: 100', '100', c::TEXT);
    SELECT "ID_Correo_Alias", "Cantidad", "Correos" INTO a, v_n, v_t FROM "ERP_CAF_CORREO_ALIAS_LISTAR"(u1) LIMIT 1;
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Sin repetidos ni mayúsculas: 3 correos', '3', v_n::TEXT);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Se guarda en minúsculas', 'a@x.com;b@x.com;c@x.com', v_t);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'correos_ventas', 'z@x.com', c, m);   INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Nombre repetido sin distinguir mayúsculas: 409', '409', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u2, 0, 'Correos_Ventas', 'z@x.com', c, m);   INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Otro usuario puede usar el mismo nombre: 100', '100', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "ERP_CAF_CORREO_ALIAS_LISTAR"(u1);                 INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Cada usuario ve solo los suyos', '1', v_n::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u2, a, 'Robado', 'z@x.com', c, m);           INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Editar el alias de otro: 404', '404', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, a, 'Ventas Lima', 'a@x.com;d@x.com', c, m); INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Editar el propio: 100', '100', c::TEXT);
    SELECT "Cantidad" INTO v_n FROM "ERP_CAF_CORREO_ALIAS_LISTAR"(u1) WHERE "ID_Correo_Alias" = a;  INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Tras editar: 2 correos', '2', v_n::TEXT);
    SELECT ARRAY_TO_STRING(ARRAY(SELECT 'u' || g || '@x.com' FROM GENERATE_SERIES(1,101) g), ';') INTO v_t;
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Muchos', v_t, c, m);                 INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Más de 100 correos: 400', '400', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_ELIMINAR"(u2, a, c, m);                               INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Eliminar el de otro: 404', '404', c::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_ELIMINAR"(u1, a, c, m);                               INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Eliminar el propio: 100', '100', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "ERP_CAF_CORREO_ALIAS_LISTAR"(u1);                 INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Ya no aparece', '0', v_n::TEXT);
    CALL "ERP_CAF_CORREO_ALIAS_GUARDAR"(u1, 0, 'Ventas Lima', 'q@x.com', c, m);      INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('El nombre eliminado se puede reutilizar: 100', '100', c::TEXT);
END $$;
SELECT n AS "N°", prueba AS "Prueba", esperado AS "Esperado", obtenido AS "Obtenido",
       CASE WHEN esperado = obtenido THEN 'OK' ELSE 'FALLA' END AS "Resultado" FROM pruebas ORDER BY n;
SELECT 'RESULTADO: ' || SUM(CASE WHEN esperado = obtenido THEN 1 ELSE 0 END) || ' de ' || COUNT(*) ||
       CASE WHEN COUNT(*) = SUM(CASE WHEN esperado = obtenido THEN 1 ELSE 0 END) THEN ' OK' ELSE ' (HAY FALLAS)' END FROM pruebas;
ROLLBACK;
