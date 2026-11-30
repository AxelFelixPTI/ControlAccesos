-- =============================================================================
-- Archivo : SP_GOVERNANCE_ROL_ALL.sql   (2026-11-29, D-280)
-- Schema  : CAF_GOVERNANCE | Entidad: Catalogo_Rol / Rol_Licencia / Usuario_Rol (roles compuestos de licencias)
-- Rutinas : 1 SINCRONIZAR (interna) · 2 LISTAR · 3 LICENCIAS_LISTAR · 4 GUARDAR · 5 ELIMINAR
--           6 USUARIO_ROL_AGREGAR · 7 USUARIO_ROL_QUITAR · 8 USUARIO_ROL_LISTAR_POR_PADRE
-- Regla   : Usuario_Licencia es lo que validan todos los SP. Una licencia debe existir (Eliminado='N') si fue concedida suelta
--           (Directa='Y') o si algún rol vigente del usuario en esa sede la incluye. Nunca se deja el sistema sin administrador.
-- =============================================================================
SET search_path TO "CAF_GOVERNANCE";

-- 1. Reconcilia las licencias de un usuario en una sede con sus roles (sede NULL = todas sus sedes) -------------------------
CREATE OR REPLACE PROCEDURE "ERP_USUARIO_LICENCIAS_SINCRONIZAR"(
    IN    "HV_ID_Usuario"       BIGINT,
    IN    "HV_ID_Catalogo_Sede" BIGINT,
    IN    "HV_UsuarioID"        BIGINT,
    INOUT "HV_Codigo_Resp"      INT DEFAULT NULL,
    INOUT "HV_Mensaje"          VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
DECLARE
    lv_otros_adm INT := 0;
BEGIN
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_LICENCIAS_SINCRONIZAR';
    BEGIN
        -- a) Las licencias que dan los roles vigentes: se crean o reactivan.
        INSERT INTO "Usuario_Licencia" ("ID_Usuario","ID_Catalogo_Licencia","ID_Catalogo_Sede","Directa","UsuarioID_Create")
        SELECT DISTINCT UR."ID_Usuario", RL."ID_Catalogo_Licencia", UR."ID_Catalogo_Sede", 'N', "HV_UsuarioID"
          FROM "Usuario_Rol" UR
          JOIN "Catalogo_Rol" R ON R."ID_Catalogo_Rol" = UR."ID_Catalogo_Rol" AND R."Eliminado" = 'N' AND R."Activo" = 'Y'
          JOIN "Rol_Licencia" RL ON RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'
          JOIN "Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = RL."ID_Catalogo_Licencia" AND L."Eliminado" = 'N' AND L."Activo" = 'Y'
         WHERE UR."ID_Usuario" = "HV_ID_Usuario" AND UR."Eliminado" = 'N'
           AND ("HV_ID_Catalogo_Sede" IS NULL OR UR."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede")
           AND NOT EXISTS (SELECT 1 FROM "Usuario_Licencia" X WHERE X."ID_Usuario" = UR."ID_Usuario"
                              AND X."ID_Catalogo_Licencia" = RL."ID_Catalogo_Licencia" AND X."ID_Catalogo_Sede" = UR."ID_Catalogo_Sede");
        UPDATE "Usuario_Licencia" UL
           SET "Eliminado" = 'N', "Directa" = 'N', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE UL."ID_Usuario" = "HV_ID_Usuario" AND UL."Eliminado" = 'Y'
           AND ("HV_ID_Catalogo_Sede" IS NULL OR UL."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede")
           AND EXISTS (SELECT 1 FROM "Usuario_Rol" UR
                         JOIN "Catalogo_Rol" R ON R."ID_Catalogo_Rol" = UR."ID_Catalogo_Rol" AND R."Eliminado" = 'N' AND R."Activo" = 'Y'
                         JOIN "Rol_Licencia" RL ON RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'
                        WHERE UR."ID_Usuario" = UL."ID_Usuario" AND UR."Eliminado" = 'N' AND UR."ID_Catalogo_Sede" = UL."ID_Catalogo_Sede"
                          AND RL."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia");

        -- b) Las que ya no concede ningún rol y no son directas: se retiran (salvo que sea la última de administrador).
        SELECT COUNT(DISTINCT X."ID_Usuario") INTO lv_otros_adm FROM "Usuario_Licencia" X
          JOIN "Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = X."ID_Catalogo_Licencia" AND L."Codigo" = 'LIC_CAF_ADMIN'
          JOIN "Usuario" U ON U."ID_Usuario" = X."ID_Usuario" AND U."Eliminado" = 'N' AND U."Activo" = 'Y'
         WHERE X."Eliminado" = 'N' AND X."ID_Usuario" <> "HV_ID_Usuario";
        IF lv_otros_adm = 0 AND EXISTS (
              SELECT 1 FROM "Usuario_Licencia" UL
                JOIN "Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia" AND L."Codigo" = 'LIC_CAF_ADMIN'
               WHERE UL."ID_Usuario" = "HV_ID_Usuario" AND UL."Eliminado" = 'N' AND UL."Directa" = 'N'
                 AND ("HV_ID_Catalogo_Sede" IS NULL OR UL."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede")
                 AND NOT EXISTS (SELECT 1 FROM "Usuario_Rol" UR
                         JOIN "Catalogo_Rol" R ON R."ID_Catalogo_Rol" = UR."ID_Catalogo_Rol" AND R."Eliminado" = 'N' AND R."Activo" = 'Y'
                         JOIN "Rol_Licencia" RL ON RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'
                        WHERE UR."ID_Usuario" = UL."ID_Usuario" AND UR."Eliminado" = 'N' AND UR."ID_Catalogo_Sede" = UL."ID_Catalogo_Sede"
                          AND RL."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia")) THEN
            "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'Es la última licencia de administrador activa; no se puede retirar.'; RETURN;
        END IF;
        UPDATE "Usuario_Licencia" UL
           SET "Eliminado" = 'Y', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE UL."ID_Usuario" = "HV_ID_Usuario" AND UL."Eliminado" = 'N' AND UL."Directa" = 'N'
           AND ("HV_ID_Catalogo_Sede" IS NULL OR UL."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede")
           AND NOT EXISTS (SELECT 1 FROM "Usuario_Rol" UR
                         JOIN "Catalogo_Rol" R ON R."ID_Catalogo_Rol" = UR."ID_Catalogo_Rol" AND R."Eliminado" = 'N' AND R."Activo" = 'Y'
                         JOIN "Rol_Licencia" RL ON RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'
                        WHERE UR."ID_Usuario" = UL."ID_Usuario" AND UR."Eliminado" = 'N' AND UR."ID_Catalogo_Sede" = UL."ID_Catalogo_Sede"
                          AND RL."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia");
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Licencias sincronizadas.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_LICENCIAS_SINCRONIZAR';
    END;
END;
$$;

-- 2. Lista de roles con sus licencias y cuántos usuarios los tienen ---------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CATALOGO_ROL_LISTAR"()
RETURNS TABLE ("ID_Catalogo_Rol" BIGINT, "Codigo" VARCHAR, "Nombre" VARCHAR, "Descripcion" VARCHAR, "Activo" CHAR,
               "Licencias" VARCHAR, "NLicencias" BIGINT, "NUsuarios" BIGINT)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT R."ID_Catalogo_Rol", R."Codigo", R."Nombre", R."Descripcion", R."Activo",
           CAST(COALESCE((SELECT STRING_AGG(L."Descripcion", ', ' ORDER BY L."Orden")
                            FROM "Rol_Licencia" RL JOIN "Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = RL."ID_Catalogo_Licencia"
                           WHERE RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'), '') AS VARCHAR),
           (SELECT COUNT(*) FROM "Rol_Licencia" RL WHERE RL."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND RL."Eliminado" = 'N'),
           (SELECT COUNT(DISTINCT UR."ID_Usuario") FROM "Usuario_Rol" UR WHERE UR."ID_Catalogo_Rol" = R."ID_Catalogo_Rol" AND UR."Eliminado" = 'N')
      FROM "Catalogo_Rol" R
     WHERE R."Eliminado" = 'N'
     ORDER BY R."Nombre";
END;
$$;

-- 3. Todas las licencias, marcando las que incluye el rol (para la pantalla de edición) -------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CATALOGO_ROL_LICENCIAS_LISTAR"("HV_ID_Catalogo_Rol" BIGINT)
RETURNS TABLE ("ID_Catalogo_Licencia" BIGINT, "Codigo" VARCHAR, "Descripcion" VARCHAR, "Modulo" VARCHAR, "Incluida" CHAR)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT L."ID_Catalogo_Licencia", L."Codigo", L."Descripcion", L."Modulo",
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "Rol_Licencia" RL WHERE RL."ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol"
                                     AND RL."ID_Catalogo_Licencia" = L."ID_Catalogo_Licencia" AND RL."Eliminado" = 'N') THEN 'Y' ELSE 'N' END AS CHAR(1))
      FROM "Catalogo_Licencia" L
     WHERE L."Eliminado" = 'N' AND L."Activo" = 'Y'
     ORDER BY L."Orden", L."Descripcion";
END;
$$;

-- 4. Crear o modificar un rol y reemplazar su conjunto de licencias (IDs separados por coma) ---------------------------------
CREATE OR REPLACE PROCEDURE "ERP_CATALOGO_ROL_GUARDAR"(
    IN    "HV_ID_Catalogo_Rol"  BIGINT,      -- 0 = crear
    IN    "HV_Nombre"           VARCHAR(100),
    IN    "HV_Descripcion"      VARCHAR(300),
    IN    "HV_Activo"           CHAR(1),
    IN    "HV_IDs_Licencia"     VARCHAR(2000),
    IN    "HV_UsuarioID"        BIGINT,
    INOUT "HV_ID_Result"        BIGINT DEFAULT NULL,
    INOUT "HV_Codigo_Resp"      INT DEFAULT NULL,
    INOUT "HV_Mensaje"          VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
DECLARE
    lv_id BIGINT; lv_n INT; lv_cod VARCHAR(50); lv_c INT; lv_m VARCHAR(250); r RECORD;
BEGIN
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CATALOGO_ROL_GUARDAR'; "HV_ID_Result" := 0;
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN; END IF;
        IF NULLIF(TRIM(COALESCE("HV_Nombre", '')), '') IS NULL OR LENGTH(TRIM("HV_Nombre")) > 100 THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'El nombre del rol es obligatorio (hasta 100 caracteres).'; RETURN;
        END IF;
        IF COALESCE("HV_Activo", 'Y') NOT IN ('Y','N') THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Activo debe ser Y o N.'; RETURN; END IF;
        IF COALESCE("HV_IDs_Licencia", '') !~ '^[0-9]+(,[0-9]+)*$' THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Elija al menos una licencia para el rol.'; RETURN;
        END IF;
        SELECT COUNT(*) INTO lv_n FROM "Catalogo_Licencia" L
         WHERE L."ID_Catalogo_Licencia" IN (SELECT CAST(x AS BIGINT) FROM UNNEST(STRING_TO_ARRAY("HV_IDs_Licencia", ',')) AS x)
           AND L."Eliminado" = 'N' AND L."Activo" = 'Y';
        IF lv_n <> (SELECT COUNT(DISTINCT x) FROM UNNEST(STRING_TO_ARRAY("HV_IDs_Licencia", ',')) AS x) THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Alguna licencia elegida no existe o está inactiva.'; RETURN;
        END IF;
        SELECT COUNT(*) INTO lv_n FROM "Catalogo_Rol" WHERE UPPER("Nombre") = UPPER(TRIM("HV_Nombre")) AND "Eliminado" = 'N' AND "ID_Catalogo_Rol" <> COALESCE("HV_ID_Catalogo_Rol", 0);
        IF lv_n > 0 THEN "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'Ya existe un rol con ese nombre.'; RETURN; END IF;

        IF COALESCE("HV_ID_Catalogo_Rol", 0) = 0 THEN
            lv_cod := 'ROL_' || UPPER(REGEXP_REPLACE(TRIM("HV_Nombre"), '[^A-Za-z0-9]+', '_', 'g'));
            lv_cod := SUBSTRING(lv_cod, 1, 42) || '_' || SUBSTRING(MD5(RANDOM()::TEXT || CLOCK_TIMESTAMP()::TEXT), 1, 6);
            INSERT INTO "Catalogo_Rol" ("Codigo","Nombre","Descripcion","Activo","UsuarioID_Create")
            VALUES (lv_cod, TRIM("HV_Nombre"), NULLIF(TRIM(COALESCE("HV_Descripcion", '')), ''), COALESCE("HV_Activo", 'Y'), "HV_UsuarioID")
            RETURNING "ID_Catalogo_Rol" INTO lv_id;
        ELSE
            SELECT COUNT(*) INTO lv_n FROM "Catalogo_Rol" WHERE "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol" AND "Eliminado" = 'N';
            IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El rol no existe.'; RETURN; END IF;
            lv_id := "HV_ID_Catalogo_Rol";
            UPDATE "Catalogo_Rol" SET "Nombre" = TRIM("HV_Nombre"), "Descripcion" = NULLIF(TRIM(COALESCE("HV_Descripcion", '')), ''),
                   "Activo" = COALESCE("HV_Activo", 'Y'), "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Catalogo_Rol" = lv_id;
        END IF;

        -- Conjunto de licencias: se retiran las que sobran y se agregan o reactivan las elegidas.
        UPDATE "Rol_Licencia" SET "Eliminado" = 'Y', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Catalogo_Rol" = lv_id AND "Eliminado" = 'N'
           AND "ID_Catalogo_Licencia" NOT IN (SELECT CAST(x AS BIGINT) FROM UNNEST(STRING_TO_ARRAY("HV_IDs_Licencia", ',')) AS x);
        UPDATE "Rol_Licencia" SET "Eliminado" = 'N', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Catalogo_Rol" = lv_id AND "Eliminado" = 'Y'
           AND "ID_Catalogo_Licencia" IN (SELECT CAST(x AS BIGINT) FROM UNNEST(STRING_TO_ARRAY("HV_IDs_Licencia", ',')) AS x);
        INSERT INTO "Rol_Licencia" ("ID_Catalogo_Rol","ID_Catalogo_Licencia","UsuarioID_Create")
        SELECT lv_id, CAST(x AS BIGINT), "HV_UsuarioID" FROM (SELECT DISTINCT x FROM UNNEST(STRING_TO_ARRAY("HV_IDs_Licencia", ',')) AS x) q
         WHERE NOT EXISTS (SELECT 1 FROM "Rol_Licencia" RL WHERE RL."ID_Catalogo_Rol" = lv_id AND RL."ID_Catalogo_Licencia" = CAST(q.x AS BIGINT));

        -- Quien ya tiene el rol recibe el cambio: se reconcilia cada usuario afectado.
        FOR r IN SELECT DISTINCT "ID_Usuario" FROM "Usuario_Rol" WHERE "ID_Catalogo_Rol" = lv_id AND "Eliminado" = 'N' LOOP
            CALL "ERP_USUARIO_LICENCIAS_SINCRONIZAR"(r."ID_Usuario", NULL, "HV_UsuarioID", lv_c, lv_m);
            IF lv_c <> 100 THEN
                RAISE EXCEPTION '%', lv_m USING ERRCODE = 'P0001';
            END IF;
        END LOOP;

        "HV_ID_Result" := lv_id; "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Rol guardado correctamente.';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM LIKE '%última licencia de administrador%' THEN
            "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'Ese cambio dejaría al sistema sin administrador; el rol no se modificó.';
        ELSE
            "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CATALOGO_ROL_GUARDAR';
        END IF;
        "HV_ID_Result" := 0;
    END;
END;
$$;

-- 5. Eliminar un rol (solo si nadie lo tiene) --------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_CATALOGO_ROL_ELIMINAR"(
    IN    "HV_ID_Catalogo_Rol" BIGINT,
    IN    "HV_UsuarioID"       BIGINT,
    INOUT "HV_Codigo_Resp"     INT DEFAULT NULL,
    INOUT "HV_Mensaje"         VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
DECLARE lv_n INT;
BEGIN
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CATALOGO_ROL_ELIMINAR';
    BEGIN
        SELECT COUNT(*) INTO lv_n FROM "Catalogo_Rol" WHERE "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol" AND "Eliminado" = 'N';
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El rol no existe.'; RETURN; END IF;
        SELECT COUNT(*) INTO lv_n FROM "Usuario_Rol" WHERE "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol" AND "Eliminado" = 'N';
        IF lv_n > 0 THEN "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'El rol está asignado a ' || lv_n || ' asignación(es); retírelo primero.'; RETURN; END IF;
        UPDATE "Catalogo_Rol" SET "Eliminado" = 'Y', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP WHERE "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol";
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Rol eliminado.';
    EXCEPTION WHEN OTHERS THEN "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_CATALOGO_ROL_ELIMINAR';
    END;
END;
$$;

-- 6. Asignar un rol a un usuario en una sede ----------------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_USUARIO_ROL_AGREGAR"(
    IN    "HV_ID_Usuario"       BIGINT,
    IN    "HV_ID_Catalogo_Rol"  BIGINT,
    IN    "HV_ID_Catalogo_Sede" BIGINT,
    IN    "HV_UsuarioID"        BIGINT,
    INOUT "HV_ID_Result"        BIGINT DEFAULT NULL,
    INOUT "HV_Codigo_Resp"      INT DEFAULT NULL,
    INOUT "HV_Mensaje"          VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
DECLARE lv_n INT; lv_id BIGINT; lv_el CHAR(1); lv_c INT; lv_m VARCHAR(250);
BEGIN
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_ROL_AGREGAR'; "HV_ID_Result" := 0;
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN; END IF;
        SELECT COUNT(*) INTO lv_n FROM "Usuario" WHERE "ID_Usuario" = "HV_ID_Usuario" AND "Eliminado" = 'N';
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'El usuario no existe.'; RETURN; END IF;
        SELECT COUNT(*) INTO lv_n FROM "Catalogo_Rol" WHERE "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol" AND "Eliminado" = 'N' AND "Activo" = 'Y';
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'El rol no existe o está inactivo.'; RETURN; END IF;
        SELECT COUNT(*) INTO lv_n FROM "Catalogo_Sede" WHERE "ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede" AND "Eliminado" = 'N' AND "Activo" = 'Y';
        IF lv_n = 0 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'La sede no existe o está inactiva.'; RETURN; END IF;
        SELECT MAX("ID_Usuario_Rol"), MAX("Eliminado") INTO lv_id, lv_el FROM "Usuario_Rol"
         WHERE "ID_Usuario" = "HV_ID_Usuario" AND "ID_Catalogo_Rol" = "HV_ID_Catalogo_Rol" AND "ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede";
        IF lv_id IS NOT NULL AND lv_el = 'N' THEN "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'El usuario ya tiene ese rol en esa sede.'; RETURN;
        ELSIF lv_id IS NOT NULL THEN
            UPDATE "Usuario_Rol" SET "Eliminado" = 'N', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP WHERE "ID_Usuario_Rol" = lv_id;
        ELSE
            INSERT INTO "Usuario_Rol" ("ID_Usuario","ID_Catalogo_Rol","ID_Catalogo_Sede","UsuarioID_Create")
            VALUES ("HV_ID_Usuario","HV_ID_Catalogo_Rol","HV_ID_Catalogo_Sede","HV_UsuarioID") RETURNING "ID_Usuario_Rol" INTO lv_id;
        END IF;
        CALL "ERP_USUARIO_LICENCIAS_SINCRONIZAR"("HV_ID_Usuario", "HV_ID_Catalogo_Sede", "HV_UsuarioID", lv_c, lv_m);
        IF lv_c <> 100 THEN "HV_Codigo_Resp" := lv_c; "HV_Mensaje" := lv_m; RAISE EXCEPTION 'sync'; END IF;
        "HV_ID_Result" := lv_id; "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Rol asignado correctamente.';
    EXCEPTION WHEN OTHERS THEN
        IF "HV_Codigo_Resp" NOT IN (100,101,400,404,409) THEN "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_ROL_AGREGAR'; END IF;
        "HV_ID_Result" := 0;
    END;
END;
$$;

-- 7. Quitar un rol a un usuario (sus licencias se reconcilian; las sueltas se conservan) ---------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_USUARIO_ROL_QUITAR"(
    IN    "HV_ID_Usuario_Rol" BIGINT,
    IN    "HV_UsuarioID"      BIGINT,
    INOUT "HV_Codigo_Resp"    INT DEFAULT NULL,
    INOUT "HV_Mensaje"        VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
DECLARE lv_u BIGINT; lv_s BIGINT; lv_c INT; lv_m VARCHAR(250);
BEGIN
    "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_ROL_QUITAR';
    BEGIN
        SELECT "ID_Usuario", "ID_Catalogo_Sede" INTO lv_u, lv_s FROM "Usuario_Rol" WHERE "ID_Usuario_Rol" = "HV_ID_Usuario_Rol" AND "Eliminado" = 'N';
        IF lv_u IS NULL THEN "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'La asignación no existe o ya fue quitada.'; RETURN; END IF;
        UPDATE "Usuario_Rol" SET "Eliminado" = 'Y', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP WHERE "ID_Usuario_Rol" = "HV_ID_Usuario_Rol";
        CALL "ERP_USUARIO_LICENCIAS_SINCRONIZAR"(lv_u, lv_s, "HV_UsuarioID", lv_c, lv_m);
        IF lv_c <> 100 THEN
            UPDATE "Usuario_Rol" SET "Eliminado" = 'N' WHERE "ID_Usuario_Rol" = "HV_ID_Usuario_Rol";   -- no se pudo: se deshace
            "HV_Codigo_Resp" := lv_c; "HV_Mensaje" := lv_m; RETURN;
        END IF;
        "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Rol retirado correctamente.';
    EXCEPTION WHEN OTHERS THEN "HV_Codigo_Resp" := 500; "HV_Mensaje" := 'Error interno en ERP_USUARIO_ROL_QUITAR';
    END;
END;
$$;

-- 8. Roles de un usuario ---------------------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_USUARIO_ROL_LISTAR_POR_PADRE"("HV_ID_Usuario" BIGINT)
RETURNS TABLE ("ID_Usuario_Rol" BIGINT, "ID_Catalogo_Rol" BIGINT, "Rol" VARCHAR, "ID_Catalogo_Sede" BIGINT, "Sede" VARCHAR)
LANGUAGE plpgsql SET search_path TO "CAF_GOVERNANCE" AS $$
#variable_conflict use_column
BEGIN
    RETURN QUERY
    SELECT UR."ID_Usuario_Rol", UR."ID_Catalogo_Rol", R."Nombre", UR."ID_Catalogo_Sede", S."Descripcion"
      FROM "Usuario_Rol" UR
      JOIN "Catalogo_Rol" R ON R."ID_Catalogo_Rol" = UR."ID_Catalogo_Rol" AND R."Eliminado" = 'N'
      JOIN "Catalogo_Sede" S ON S."ID_Catalogo_Sede" = UR."ID_Catalogo_Sede"
     WHERE UR."ID_Usuario" = "HV_ID_Usuario" AND UR."Eliminado" = 'N'
     ORDER BY S."Orden", R."Nombre";
END;
$$;
