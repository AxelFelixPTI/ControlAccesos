-- =============================================================================
-- Archivo : PRUEBAS_FASE1_ROLES.sql  (D-280) — pruebas de los roles compuestos de licencias. Termina en ROLLBACK.
-- Requiere: 49_ALTER_ROLES_COMPUESTOS.sql y SP_GOVERNANCE_ROL_ALL / SP_GOVERNANCE_USUARIO_LICENCIA_ALL.
-- =============================================================================
BEGIN;
CREATE TEMP TABLE pruebas (n SERIAL, prueba TEXT, esperado TEXT, obtenido TEXT, detalle TEXT) ON COMMIT DROP;
DO $$
DECLARE
    c INT; m VARCHAR(250); id BIGINT; rol BIGINT; ur BIGINT; ul BIGINT; v_n INT; v_t TEXT;
    u BIGINT; ves BIGINT; l1 BIGINT; l2 BIGINT; l3 BIGINT; adm BIGINT; cod1 VARCHAR;
    G TEXT := '"CAF_GOVERNANCE".';
BEGIN
    SELECT "ID_Catalogo_Sede" INTO ves FROM "CAF_GOVERNANCE"."Catalogo_Sede" WHERE "Codigo" = 'VES';
    SELECT MIN("ID_Usuario") INTO u FROM "CAF_GOVERNANCE"."Usuario" WHERE "Eliminado" = 'N' AND "Activo" = 'Y';
    SELECT "ID_Catalogo_Licencia" INTO adm FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "Codigo" = 'LIC_CAF_ADMIN';
    -- tres licencias (no administrador) que ese usuario no tiene en VES
    SELECT ARRAY_AGG(x."ID_Catalogo_Licencia") INTO STRICT v_t FROM (SELECT 1) q, LATERAL (SELECT 1) z, (
        SELECT "ID_Catalogo_Licencia" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" L WHERE L."Eliminado" = 'N' AND L."Activo" = 'Y' AND L."ID_Catalogo_Licencia" <> adm
           AND NOT EXISTS (SELECT 1 FROM "CAF_GOVERNANCE"."Usuario_Licencia" UL WHERE UL."ID_Usuario" = u AND UL."ID_Catalogo_Licencia" = L."ID_Catalogo_Licencia" AND UL."ID_Catalogo_Sede" = ves AND UL."Eliminado" = 'N')
         ORDER BY L."ID_Catalogo_Licencia" LIMIT 3) x;
    SELECT (v_t::TEXT)::TEXT INTO v_t;
    SELECT x[1], x[2], x[3] INTO l1, l2, l3 FROM (SELECT STRING_TO_ARRAY(TRIM(BOTH '{}' FROM v_t), ',')::BIGINT[] AS x) q;

    -- 1. Validaciones al crear
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, '', NULL, 'Y', l1::TEXT, 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Rol sin nombre: 400', '400', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, 'Rol Prueba', NULL, 'Y', '', 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Rol sin licencias: 400', '400', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, 'Rol Prueba', NULL, 'Y', l1 || ',' || l2 || ',999999', 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Licencia inexistente: 400', '400', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, 'Rol Prueba', 'Conjunto de prueba', 'Y', l1 || ',' || l2, 0, rol, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Crear rol con 2 licencias: 100', '100', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, 'rol prueba', NULL, 'Y', l1::TEXT, 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Nombre repetido (sin distinguir mayúsculas): 409', '409', c::TEXT);
    SELECT "NLicencias" INTO v_n FROM "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_LISTAR"() WHERE "ID_Catalogo_Rol" = rol;
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('La lista muestra 2 licencias', '2', v_n::TEXT);
    SELECT COUNT(*) INTO v_n FROM "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_LICENCIAS_LISTAR"(rol) WHERE "Incluida" = 'Y';
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Edición: 2 marcadas', '2', v_n::TEXT);

    -- 2. Asignar el rol
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_AGREGAR"(u, rol, ves, 0, ur, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Asignar rol: 100', '100', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "CAF_GOVERNANCE"."Usuario_Licencia" WHERE "ID_Usuario" = u AND "ID_Catalogo_Sede" = ves AND "Eliminado" = 'N' AND "ID_Catalogo_Licencia" IN (l1, l2) AND "Directa" = 'N';
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('El usuario recibe las 2 licencias (no directas)', '2', v_n::TEXT);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l1), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('VERIFICAR (lo que usan los SP) responde Y', 'Y', v_t);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_AGREGAR"(u, rol, ves, 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Asignar dos veces: 101', '101', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "CAF_GOVERNANCE"."ERP_USUARIO_ROL_LISTAR_POR_PADRE"(u);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('El usuario lista 1 rol', '1', v_n::TEXT);

    -- 3. Cambiar el rol: agrega l3 y quita l2
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(rol, 'Rol Prueba', NULL, 'Y', l1 || ',' || l3, 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Modificar rol: 100', '100', c::TEXT);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l3), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Quien tiene el rol recibe la licencia nueva', 'Y', v_t);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l2), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Y pierde la que el rol ya no incluye', 'N', v_t);

    -- 4. Licencia suelta + rol
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_AGREGAR"(u, l1, ves, 0, ul, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Dar suelta una licencia que ya viene del rol: 100', '100', c::TEXT);
    SELECT "Directa" INTO v_t FROM "CAF_GOVERNANCE"."Usuario_Licencia" WHERE "ID_Usuario_Licencia" = ul;
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Queda marcada como directa', 'Y', v_t);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_QUITAR"(ur, 0, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Quitar el rol: 100', '100', c::TEXT);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l1), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('La suelta se conserva al quitar el rol', 'Y', v_t);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l3), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('La que solo venía del rol se retira', 'N', v_t);

    -- 5. Quitar suelta cuando también la da un rol: se conserva
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_AGREGAR"(u, rol, ves, 0, ur, c, m);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_QUITAR"(ul, 0, c, m);
    SELECT "Tiene" INTO v_t FROM "CAF_GOVERNANCE"."ERP_USUARIO_LICENCIA_VERIFICAR"(u, (SELECT "Codigo" FROM "CAF_GOVERNANCE"."Catalogo_Licencia" WHERE "ID_Catalogo_Licencia" = l1), ves);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Quitar la suelta mientras el rol la da: sigue vigente', 'Y', v_t);

    -- 6. Eliminar
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_ELIMINAR"(rol, 0, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Eliminar un rol asignado: 409', '409', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_QUITAR"(ur, 0, c, m);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_ELIMINAR"(rol, 0, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Eliminar un rol sin asignar: 100', '100', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_LISTAR"() WHERE "ID_Catalogo_Rol" = rol;
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Ya no aparece en la lista', '0', v_n::TEXT);

    -- 7. Último administrador
    UPDATE "CAF_GOVERNANCE"."Usuario_Licencia" SET "Eliminado" = 'Y' WHERE "ID_Catalogo_Licencia" = adm;
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(0, 'Rol Administradores', NULL, 'Y', adm::TEXT, 0, rol, c, m);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_AGREGAR"(u, rol, ves, 0, ur, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Rol de administrador asignado: 100', '100', c::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_USUARIO_ROL_QUITAR"(ur, 0, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('No se puede quitar el último administrador (por rol): 101', '101', c::TEXT);
    SELECT COUNT(*) INTO v_n FROM "CAF_GOVERNANCE"."ERP_USUARIO_ROL_LISTAR_POR_PADRE"(u) WHERE "ID_Usuario_Rol" = ur;
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('El rol sigue asignado tras el rechazo', '1', v_n::TEXT);
    CALL "CAF_GOVERNANCE"."ERP_CATALOGO_ROL_GUARDAR"(rol, 'Rol Administradores', NULL, 'Y', l1::TEXT, 0, id, c, m);
    INSERT INTO pruebas (prueba,esperado,obtenido) VALUES ('Tampoco se puede editar el rol dejando sin administrador: 101', '101', c::TEXT);
END $$;

SELECT n AS "N°", prueba AS "Prueba", esperado AS "Esperado", obtenido AS "Obtenido",
       CASE WHEN esperado = obtenido THEN 'OK' ELSE 'FALLA' END AS "Resultado", detalle AS "Mensaje" FROM pruebas ORDER BY n;
SELECT 'RESULTADO: ' || SUM(CASE WHEN esperado = obtenido THEN 1 ELSE 0 END) || ' de ' || COUNT(*) ||
       CASE WHEN COUNT(*) = SUM(CASE WHEN esperado = obtenido THEN 1 ELSE 0 END) THEN ' OK' ELSE ' (HAY FALLAS)' END FROM pruebas;
ROLLBACK;
