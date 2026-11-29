-- =============================================================================
-- Archivo : SP_CAF_PROVEEDOR_DASHBOARD_ALL.sql
-- Proyecto: Control de Accesos (piloto PostgreSQL, destino SAP HANA)
-- Schema  : TRIANONSATELITAL_CAF_PRODD
-- Hito    : 2 - Solicitud y aprobacion | Fase 1 - Procedimientos (Entrega 2 de Proveedor de abastecimiento)
-- Entidad : CAF_Solicitud_Operacion / CAF_Exclusa (calendario de entregas de Almacen)
-- Version : V2.0 2026-11-03 (flujo corregido: disponibilidad de Almacen reserva la esclusa)
-- Estado  : CANDIDATO - probado en PostgreSQL 16 (ver PRUEBAS_FASE1_HITO2_ESCRITURA.sql, seccion P)
-- Requiere: scripts 01 a 19 y SP_CAF_PROVEEDOR_ALL.sql.
-- =============================================================================
-- 1 ERP_CAF_PROVEEDOR_RESPONSABLES   personal de Almacen que puede ser responsable programado
-- 2 ERP_CAF_PROVEEDOR_PROGRAMAR      asigna / cambia / quita el responsable programado (Almacen)
-- 3 ERP_CAF_PROVEEDOR_EXCLUSA_ESTADO para quien esta reservada u ocupada la esclusa ahora
-- 4 ERP_CAF_PROVEEDOR_CALENDARIO     entregas aprobadas de un rango de fechas, con lo que el usuario puede hacer
-- 5 ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CONFIRMAR  Almacen declara que puede recibir: RESERVA la esclusa (atomico, una por sede)
-- 6 ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CANCELAR   Almacen retira la disponibilidad (con motivo) y libera la esclusa
-- Lectura: exige PER_CAF_PROVEEDOR_DASHBOARD. Acciones: exigen PER_CAF_PROVEEDOR_ALMACEN.
-- =============================================================================

SET search_path TO "TRIANONSATELITAL_CAF_PRODD";

-- -----------------------------------------------------------------------------
-- 1. ERP_CAF_PROVEEDOR_RESPONSABLES
--    Personal activo cuyo usuario activo tiene la licencia LIC_CAF_ALMACEN en la sede.
--    Quien no tiene el permiso de Almacen recibe la lista vacia.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CAF_PROVEEDOR_RESPONSABLES"(
    "HV_UsuarioID"        BIGINT,
    "HV_ID_Catalogo_Sede" BIGINT
)
RETURNS TABLE ("ID_Personal" BIGINT, "Nombre" VARCHAR, "Cargo" VARCHAR)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
BEGIN
    -- V1.0 2026-11-03
    IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_ALMACEN', NULL, "HV_ID_Catalogo_Sede") <> 'Y' THEN
        RETURN;
    END IF;
    RETURN QUERY
    SELECT DISTINCT P."ID_Personal",
           CAST(P."Apellido_Paterno" || COALESCE(' ' || P."Apellido_Materno", '') || ', ' || P."Nombres" AS VARCHAR) AS "Nombre",
           CAST(C."Descripcion" AS VARCHAR) AS "Cargo"
      FROM "CAF_GOVERNANCE"."Usuario_Licencia" UL
      JOIN "CAF_GOVERNANCE"."Catalogo_Licencia" L ON L."ID_Catalogo_Licencia" = UL."ID_Catalogo_Licencia"
                                                  AND L."Codigo" IN ('LIC_CAF_ALMACEN','LIC_CAF_ALMACEN_DESPACHO') AND L."Eliminado" = 'N' AND L."Activo" = 'Y'
      JOIN "CAF_GOVERNANCE"."Usuario" U  ON U."ID_Usuario" = UL."ID_Usuario" AND U."Eliminado" = 'N' AND U."Activo" = 'Y'
      JOIN "CAF_GOVERNANCE"."Personal" P ON P."ID_Personal" = U."ID_Personal" AND P."Eliminado" = 'N' AND P."Activo" = 'Y'
      LEFT JOIN "CAF_GOVERNANCE"."Catalogo_Cargo" C ON C."ID_Catalogo_Cargo" = P."ID_Catalogo_Cargo"
     WHERE UL."Eliminado" = 'N' AND UL."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede"
     ORDER BY 2;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2. ERP_CAF_PROVEEDOR_PROGRAMAR
--    Responsable PROGRAMADO: informativo, opcional, no obliga ni impide que otro atienda. NULL lo quita.
--    Disponible desde la aprobacion hasta el dia programado, mientras no se inicie la atencion.
--    Cada cambio deja un evento (el programado anterior no se pierde).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_CAF_PROVEEDOR_PROGRAMAR"(
    IN    "HV_ID_Solicitud" BIGINT,
    IN    "HV_ID_Personal"  BIGINT,
    IN    "HV_UsuarioID"    BIGINT,
    INOUT "HV_Codigo_Resp"  INT DEFAULT NULL,
    INOUT "HV_Mensaje"      VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_n     INT := 0;
    lv_sede  BIGINT;
    lv_fecha TIMESTAMP;
    lv_act   CHAR(1);
    lv_eop   VARCHAR(20);
    lv_ant   BIGINT;
    lv_nom   VARCHAR(400);
BEGIN
    -- V1.0 2026-11-03
    "HV_Codigo_Resp" := 500;
    "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_PROGRAMAR';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN;
        END IF;
        UPDATE "CAF_Solicitud" SET "UpdateDate" = "UpdateDate" WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        SELECT COUNT(*), MAX(S."ID_Catalogo_Sede"), MAX(S."Fecha_Hora_Prevista") INTO lv_n, lv_sede, lv_fecha
          FROM "CAF_Solicitud" S
          JOIN "Catalogo_Tipo_Acceso" T ON T."ID_Catalogo_Tipo_Acceso" = S."ID_Catalogo_Tipo_Acceso" AND T."Codigo" IN ('PROVEEDOR','DESPACHO')
         WHERE S."ID_Solicitud" = "HV_ID_Solicitud" AND S."Eliminado" = 'N';
        IF lv_n = 0 THEN
            "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'La solicitud de proveedor no existe.'; RETURN;
        END IF;
        IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_ALMACEN', "HV_ID_Solicitud", lv_sede) <> 'Y' THEN
            "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'No tiene permiso para asignar responsables de atención.'; RETURN;
        END IF;
        SELECT COUNT(*), MAX("Activa"), MAX("Estado_Operativo"), MAX("ID_Personal_Programado") INTO lv_n, lv_act, lv_eop, lv_ant
          FROM "CAF_Solicitud_Operacion" WHERE "ID_Solicitud" = "HV_ID_Solicitud" AND "Eliminado" = 'N';
        IF lv_n = 0 OR lv_act <> 'Y' THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La entrega no está programada (solicitud sin aprobar o cancelada).'; RETURN;
        END IF;
        IF lv_eop NOT IN ('PROGRAMADO','EN_ESPERA','INGRESO') THEN
            "HV_Codigo_Resp" := 409;
            "HV_Mensaje" := CASE WHEN lv_eop = 'NO_SE_PRESENTO' THEN 'La entrega figura como «no se presentó».'
                                 WHEN lv_eop = 'CIERRE_FORZADO' THEN 'La entrega fue cerrada al terminar su día.'
                                 ELSE 'La atención ya se inició: el responsable programado no se cambia.' END; RETURN;
        END IF;
        IF CAST(lv_fecha AS DATE) < CURRENT_DATE THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La fecha de la entrega ya pasó.'; RETURN;
        END IF;
        IF "HV_ID_Personal" IS NOT NULL THEN
            SELECT COUNT(*) INTO lv_n FROM "ERP_CAF_PROVEEDOR_RESPONSABLES"("HV_UsuarioID", lv_sede) R WHERE R."ID_Personal" = "HV_ID_Personal";
            IF lv_n = 0 THEN
                "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'La persona elegida no es personal de Almacén autorizado en esta sede.'; RETURN;
            END IF;
        END IF;
        IF lv_ant IS NOT DISTINCT FROM "HV_ID_Personal" THEN
            "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'Sin cambios.'; RETURN;
        END IF;

        UPDATE "CAF_Solicitud_Operacion"
           SET "ID_Personal_Programado" = "HV_ID_Personal",
               "ID_Usuario_Programacion" = "HV_UsuarioID",
               "Fecha_Programacion" = CURRENT_TIMESTAMP,
               "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        SELECT MAX(P."Apellido_Paterno" || COALESCE(' ' || P."Apellido_Materno", '') || ', ' || P."Nombres") INTO lv_nom
          FROM "CAF_GOVERNANCE"."Personal" P WHERE P."ID_Personal" = "HV_ID_Personal";
        INSERT INTO "CAF_Solicitud_Operacion_Evento" ("ID_Solicitud","Estado_Anterior","Estado_Nuevo","ID_Usuario","Observacion","ID_Personal_Programado")
        VALUES ("HV_ID_Solicitud", lv_eop, lv_eop, "HV_UsuarioID",
                CASE WHEN "HV_ID_Personal" IS NULL THEN 'Se quitó el responsable programado'
                     WHEN lv_ant IS NULL THEN 'Responsable programado: ' || lv_nom
                     ELSE 'Cambio de responsable programado: ' || lv_nom END,
                "HV_ID_Personal");
        "HV_Codigo_Resp" := 100;
        "HV_Mensaje"     := CASE WHEN "HV_ID_Personal" IS NULL THEN 'Responsable programado retirado.' ELSE 'Responsable programado asignado.' END;
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500;
        "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_PROGRAMAR';
    END;
END;
$$;

-- -----------------------------------------------------------------------------
-- 2-bis. Capacidad y reservas de la esclusa (D-247)
--   ERP_CAF_FN_EXCLUSA_CAPACIDAD : vehículos/entregas que admite la esclusa a la vez (parámetro EXCLUSA_CAPACIDAD; por defecto 1; SIN_LIMITE = sin tope)
--   ERP_CAF_FN_EXCLUSA_RESERVAS  : plazas reservadas u ocupadas ahora en la sede (una reserva sin operación vigente no cuenta)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ERP_CAF_FN_EXCLUSA_CAPACIDAD"()
RETURNS INT
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE lv_val VARCHAR(100);
BEGIN
    -- V1.0 2026-11-17 (D-247)
    lv_val := "ERP_CAF_PARAMETRO_VALOR"('EXCLUSA_CAPACIDAD');
    IF lv_val = 'SIN_LIMITE' THEN RETURN 2147483647; END IF;
    IF lv_val IS NOT NULL AND lv_val ~ '^[1-9][0-9]*$' THEN RETURN CAST(lv_val AS INT); END IF;
    RETURN 1;
END;
$$;

CREATE OR REPLACE FUNCTION "ERP_CAF_FN_EXCLUSA_RESERVAS"("HV_ID_Catalogo_Sede" BIGINT)
RETURNS INT
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE lv_n INT;
BEGIN
    -- V1.0 2026-11-17 (D-247)
    SELECT CAST(COUNT(*) AS INT) INTO lv_n
      FROM "CAF_Exclusa" X
      JOIN "CAF_Solicitud_Operacion" O ON O."ID_Solicitud" = X."ID_Solicitud_Actual"
           AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO','EN_ATENCION','RECEPCIONADO') AND O."Activa" = 'Y'
     WHERE X."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede" AND X."Eliminado" = 'N';
    RETURN lv_n;
END;
$$;

-- -----------------------------------------------------------------------------
-- 3. ERP_CAF_PROVEEDOR_EXCLUSA_ESTADO
--    Estado: LIBRE | RESERVADA (disponibilidad confirmada, aun no ingresa) | DENTRO (ingreso validado, aun
--    sin atencion) | EN_ATENCION. Una reserva sin operacion vigente (huerfana) se muestra como LIBRE.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS "ERP_CAF_PROVEEDOR_EXCLUSA_ESTADO"(BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION "ERP_CAF_PROVEEDOR_EXCLUSA_ESTADO"(
    "HV_UsuarioID"        BIGINT,
    "HV_ID_Catalogo_Sede" BIGINT
)
RETURNS TABLE ("Ocupada" CHAR, "Estado" VARCHAR, "ID_Solicitud" BIGINT, "Codigo" VARCHAR, "Empresa" VARCHAR,
               "Desde" TIMESTAMP, "Atiende" VARCHAR, "Capacidad" INT, "Usadas" INT)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
BEGIN
    -- V2.2 2026-11-06: + Puede_Cancelar_Sol / Motivo_No_Cancelar_Sol (botones propios de la solicitud en la tarjeta)
    -- V2.1 2026-11-06: + Es_Solicitante (la solicitud es del usuario que consulta; habilita el acceso directo a «Mis solicitudes»)
    IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_DASHBOARD', NULL, "HV_ID_Catalogo_Sede") <> 'Y' THEN
        RETURN;
    END IF;
    RETURN QUERY
    SELECT CAST('Y' AS CHAR),
           CAST(CASE O."Estado_Operativo" WHEN 'EN_ESPERA' THEN 'RESERVADA' WHEN 'INGRESO' THEN 'DENTRO'
                                          WHEN 'EN_ATENCION' THEN 'EN_ATENCION' WHEN 'RECEPCIONADO' THEN 'POR_SALIR' ELSE 'LIBRE' END AS VARCHAR),
           O."ID_Solicitud", S."Codigo", S."Empresa_Visitante", X."Fecha_Ocupada",
           CAST(COALESCE(P."Apellido_Paterno" || COALESCE(' ' || P."Apellido_Materno", '') || ', ' || P."Nombres",
                         U."Apellido_Paterno" || COALESCE(' ' || U."Apellido_Materno", '') || ', ' || U."Nombres") AS VARCHAR),
           "ERP_CAF_FN_EXCLUSA_CAPACIDAD"(), "ERP_CAF_FN_EXCLUSA_RESERVAS"("HV_ID_Catalogo_Sede")
      FROM "CAF_Exclusa" X
      JOIN "CAF_Solicitud_Operacion" O ON O."ID_Solicitud" = X."ID_Solicitud_Actual"
                                      AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO','EN_ATENCION','RECEPCIONADO') AND O."Activa" = 'Y'
      JOIN "CAF_Solicitud" S ON S."ID_Solicitud" = O."ID_Solicitud"
      LEFT JOIN "CAF_GOVERNANCE"."Usuario" U ON U."ID_Usuario" = O."ID_Usuario_Atencion"
      LEFT JOIN "CAF_GOVERNANCE"."Personal" P ON P."ID_Personal" = U."ID_Personal"
     WHERE X."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede" AND X."Eliminado" = 'N'
     ORDER BY X."Fecha_Ocupada", X."ID_Exclusa";
    IF NOT FOUND THEN
        RETURN QUERY SELECT CAST('N' AS CHAR), CAST('LIBRE' AS VARCHAR), CAST(NULL AS BIGINT), CAST(NULL AS VARCHAR), CAST(NULL AS VARCHAR),
                            CAST(NULL AS TIMESTAMP), CAST(NULL AS VARCHAR), "ERP_CAF_FN_EXCLUSA_CAPACIDAD"(), 0;
    END IF;
END;
$$;

-- -----------------------------------------------------------------------------
-- 4. ERP_CAF_PROVEEDOR_CALENDARIO
--    Solo entregas con operacion ACTIVA (transportista principal aprobado y solicitud no cancelada).
--    Puede_*: lo que ESTE usuario puede hacer ahora (permiso de Almacen + estado + esclusa); la pantalla solo
--    muestra el boton, el procedimiento de la accion vuelve a validar todo.
--      Puede_Confirmar     : EN_ESPERA, es el dia programado y la esclusa no esta reservada para otra entrega
--      Puede_Cancelar_Disp : EN_ESPERA con la esclusa reservada para ESTA entrega (aun no ingreso)
--      Puede_Atender       : INGRESO con la esclusa reservada para esta entrega
--      Puede_Terminar      : EN_ATENCION
--    Motivo_Bloqueo: por que una entrega EN_ESPERA no puede recibir la confirmacion todavia.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS "ERP_CAF_PROVEEDOR_CALENDARIO"(BIGINT, BIGINT, DATE, DATE);
DROP FUNCTION IF EXISTS "ERP_CAF_PROVEEDOR_CALENDARIO"(BIGINT, BIGINT, DATE, DATE);
CREATE OR REPLACE FUNCTION "ERP_CAF_PROVEEDOR_CALENDARIO"(
    "HV_UsuarioID"        BIGINT,
    "HV_ID_Catalogo_Sede" BIGINT,
    "HV_Fecha_Desde"      DATE,
    "HV_Fecha_Hasta"      DATE
)
RETURNS TABLE ("ID_Solicitud" BIGINT, "Codigo" VARCHAR, "Fecha_Hora_Prevista" TIMESTAMP,
               "Empresa_Proveedor" VARCHAR, "Proveedor_RUC" VARCHAR, "Empresa_Destino" VARCHAR,
               "Empresa_Destino_Codigo" VARCHAR,
               "Transportista" VARCHAR, "Telefono" VARCHAR, "Placa" VARCHAR, "Vehiculo_Marca" VARCHAR,
               "Observaciones" VARCHAR, "Cantidad_Apoyo" INT, "Estado_Operativo" VARCHAR,
               "Con_Desviacion" CHAR, "Disponibilidad_Confirmada" CHAR, "Fecha_Disponibilidad" TIMESTAMP,
               "Fecha_Llegada" TIMESTAMP, "Fecha_Ingreso" TIMESTAMP, "Fecha_Inicio_Atencion" TIMESTAMP,
               "Fecha_Recepcion" TIMESTAMP, "Fecha_Salida" TIMESTAMP, "Resultado_Recepcion" VARCHAR,
               "ID_Personal_Programado" BIGINT, "Programado_Nombre" VARCHAR, "Efectivo_Nombre" VARCHAR,
               "Puede_Programar" CHAR, "Puede_Confirmar" CHAR, "Puede_Cancelar_Disp" CHAR,
               "Puede_Atender" CHAR, "Puede_Terminar" CHAR, "Motivo_Bloqueo" VARCHAR,
               "Es_Solicitante" CHAR, "Puede_Cancelar_Sol" CHAR, "Motivo_No_Cancelar_Sol" VARCHAR,
               "Transportistas_Total" INT, "Transportistas_Verificados" INT, "Transportistas_Dentro" INT, "Transportistas_Salieron" INT,
               "Ayudantes_Total" INT,
               "Numeros_OC" VARCHAR, "Empresa_Transportista" VARCHAR, "Hora_Hasta" VARCHAR,
               "Atencion_Resumen" VARCHAR, "Modo_Ingreso" VARCHAR, "Conductor_Documento" VARCHAR,
               "Puede_Detener" CHAR, "Puede_Reanudar" CHAR, "Puede_Cerrar_Sin" CHAR,
               "Motivo_Iniciar" VARCHAR, "Motivo_Reanudar" VARCHAR,
               "Puede_Ceder" CHAR, "Puede_Tomar" CHAR, "Motivo_Tomar" VARCHAR, "Reserva_Nombre" VARCHAR, "Pausada" CHAR,
               "Solicitante_Nombre" VARCHAR, "Atendido_Por" VARCHAR,
               "Tipo_Codigo" VARCHAR, "Numeros_OF" VARCHAR, "Numeros_OV" VARCHAR, "Numeros_Orden" VARCHAR, "Despacho_Transporte" VARCHAR,
               "Despacho_Sin_OF" CHAR(1), "Despacho_Descripcion" VARCHAR)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
DECLARE
    lv_modo   VARCHAR(20);
    lv_alm    CHAR(1);
    lv_almd   CHAR(1);
    lv_dp     CHAR(1);
    lv_dd     CHAR(1);
    lv_titular BIGINT;
    lv_tcod   VARCHAR(20);
    lv_resv   INT;
    lv_capx   INT;
BEGIN
    -- V4.0 2026-11-27 (D-276): también los DESPACHOS (+ Tipo_Codigo, OF, OV, orden y transporte); el parámetro DASHBOARD_ENTREGAS_MODO decide qué tipos se ven
    -- V3.0 2026-11-16 (D-244): + Puede_Ceder / Puede_Tomar / Motivo_Tomar / Reserva_Nombre (quién confirmó) y Pausada (todas las empresas iniciadas están detenidas); Confirmar se bloquea con el cupo del almacenero ocupado
    -- V2.9 2026-11-16 (D-243): TODOS los botones de atención salen de ERP_CAF_ATENCION_LISTAR (la misma regla que valida la acción: nunca habilitado y luego error);
    --   Iniciar solo si hay una empresa PENDIENTE; + Motivo_Iniciar / Motivo_Reanudar para mostrar el botón bloqueado con su razón
    -- V2.8 2026-11-16 (D-242): Puede_Terminar y + Puede_Detener / Puede_Reanudar / Puede_Cerrar_Sin (solo sobre las empresas que el usuario atiende; detener, reanudar y terminar solo quien inició)
    -- V2.7 2026-11-16 (D-241): + Conductor_Documento («DNI 12345678») del conductor principal, en lugar de mostrar el teléfono del contacto
    -- V2.6 2026-11-15 (D-239): + Modo_Ingreso (CON/SIN ingreso vehicular); Puede_Atender abre la atención por empresa (para todas las entregas) y
    --   Puede_Cancelar_Disp ya no se usa (siempre N); Puede_Confirmar = EN_ESPERA, día programado y aún sin confirmar
    -- V2.5 2026-11-14 (D-238): + Atencion_Resumen («COD:ESTADO;...» solo si la entrega tiene varias empresas); con varias empresas
    --   Puede_Atender = el usuario tiene alguna empresa suya pendiente o en atencion, y Puede_Terminar = N (se recepciona por empresa)
    -- V2.4 2026-11-13 (D-237): + OC, empresa transportista y franja «Hasta»
    -- V2.3 2026-11-09 (D-225): + contadores de transportistas y ayudantes
    -- V2.0 2026-11-03
    IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_DASHBOARD', NULL, "HV_ID_Catalogo_Sede") <> 'Y' THEN
        RETURN;
    END IF;
    lv_modo := "ERP_CAF_FN_DASHBOARD_ENTREGAS_MODO"("HV_ID_Catalogo_Sede");
    lv_alm := "ERP_CAF_FN_USUARIO_TIENE_PERMISO"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_ALMACEN', "HV_ID_Catalogo_Sede");
    lv_almd := "ERP_CAF_FN_USUARIO_TIENE_PERMISO"("HV_UsuarioID", 'PER_CAF_DESPACHO_ALMACEN', "HV_ID_Catalogo_Sede");   -- D-277: Almacén por flujo
    lv_dp := "ERP_CAF_FN_USUARIO_TIENE_PERMISO"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_DASHBOARD', "HV_ID_Catalogo_Sede");
    lv_dd := "ERP_CAF_FN_USUARIO_TIENE_PERMISO"("HV_UsuarioID", 'PER_CAF_DESPACHO_DASHBOARD', "HV_ID_Catalogo_Sede");
    -- Entrega a la que esta reservada u ocupada la esclusa ahora (una reserva huerfana no cuenta)
    SELECT MAX(O."ID_Solicitud"), MAX(S."Codigo") INTO lv_titular, lv_tcod
      FROM "CAF_Exclusa" X
      JOIN "CAF_Solicitud_Operacion" O ON O."ID_Solicitud" = X."ID_Solicitud_Actual"
           AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO','EN_ATENCION','RECEPCIONADO') AND O."Activa" = 'Y'
      JOIN "CAF_Solicitud" S ON S."ID_Solicitud" = O."ID_Solicitud"
     WHERE X."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede" AND X."Eliminado" = 'N';
    lv_resv := "ERP_CAF_FN_EXCLUSA_RESERVAS"("HV_ID_Catalogo_Sede");                 -- D-247: la esclusa admite varias entregas hasta su capacidad
    lv_capx := "ERP_CAF_FN_EXCLUSA_CAPACIDAD"();
    IF lv_resv < lv_capx THEN lv_titular := NULL; END IF;

    RETURN QUERY
    SELECT S."ID_Solicitud", S."Codigo", S."Fecha_Hora_Prevista",
           S."Empresa_Visitante", S."Proveedor_RUC", "ERP_CAF_FN_EMPRESAS_SOLICITUD"(S."ID_Solicitud", 'N'), "ERP_CAF_FN_EMPRESAS_SOLICITUD"(S."ID_Solicitud", 'C'),
           CAST(PE."Apellido_Paterno" || COALESCE(' ' || PE."Apellido_Materno", '') || ', ' || PE."Nombres" AS VARCHAR),
           S."Contacto_Telefonos", S."Placa_Vehiculo", S."Vehiculo_Marca",
           S."Observaciones",
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" A
                  WHERE A."ID_Solicitud" = S."ID_Solicitud" AND A."Eliminado" = 'N' AND A."Es_Principal" = 'N') AS INT),
           O."Estado_Operativo",
           O."Con_Desviacion",
           CAST("ERP_CAF_FN_DISPONIBLE"(S."ID_Solicitud") AS CHAR),
           CASE WHEN "ERP_CAF_FN_DISPONIBLE"(S."ID_Solicitud") = 'Y' THEN O."Fecha_Disponibilidad" ELSE NULL END,
           O."Fecha_Llegada", O."Fecha_Ingreso", O."Fecha_Inicio_Atencion",
           O."Fecha_Recepcion", O."Fecha_Salida", O."Resultado_Recepcion",
           O."ID_Personal_Programado",
           CAST(PG."Apellido_Paterno" || COALESCE(' ' || PG."Apellido_Materno", '') || ', ' || PG."Nombres" AS VARCHAR),
           CAST(COALESCE(PF."Apellido_Paterno" || COALESCE(' ' || PF."Apellido_Materno", '') || ', ' || PF."Nombres",
                         UF."Apellido_Paterno" || COALESCE(' ' || UF."Apellido_Materno", '') || ', ' || UF."Nombres") AS VARCHAR),
           CAST(CASE WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND O."Estado_Operativo" IN ('PROGRAMADO','EN_ESPERA','INGRESO')
                          AND CAST(S."Fecha_Hora_Prevista" AS DATE) >= CURRENT_DATE THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND O."Estado_Operativo" = 'EN_ESPERA' AND "ERP_CAF_FN_DISPONIBLE"(S."ID_Solicitud") <> 'Y'
                          AND CAST(S."Fecha_Hora_Prevista" AS DATE) = CURRENT_DATE
                          AND "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", S."ID_Solicitud") IS NULL THEN 'Y' ELSE 'N' END AS CHAR),
           CAST('N' AS CHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Atender" = 'Y') THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Recepcionar" = 'Y') THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN O."Estado_Operativo" <> 'EN_ESPERA' OR "ERP_CAF_FN_DISPONIBLE"(S."ID_Solicitud") = 'Y' THEN NULL
                     WHEN CAST(S."Fecha_Hora_Prevista" AS DATE) <> CURRENT_DATE THEN 'Solo se confirma el día programado'
                     WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", S."ID_Solicitud") IS NOT NULL THEN "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", S."ID_Solicitud")
                     WHEN lv_titular IS NOT NULL THEN CASE WHEN lv_capx = 1 THEN 'La esclusa está reservada para ' || COALESCE(lv_tcod, 'otra entrega') ELSE 'La esclusa está completa (' || lv_resv || ' de ' || lv_capx || ' reservadas)' END || ': por ahora solo podrá confirmar sin ingreso vehicular'
                     ELSE NULL END AS VARCHAR),
           CAST(CASE WHEN S."ID_Usuario_Solicitante" = "HV_UsuarioID" THEN 'Y' ELSE 'N' END AS CHAR),
           -- Cancelar la solicitud (solo su dueño): la regla es la de ERP_CAF_SOLICITUD_CANCELAR (sin ingresos y, en proveedor, solo PROGRAMADA)
           CAST(CASE WHEN S."ID_Usuario_Solicitante" = "HV_UsuarioID" AND O."Estado_Operativo" = 'PROGRAMADO'
                          AND (SELECT IX."Cancelar" FROM "ERP_CAF_SOLICITUD_INDICADORES"(S."ID_Solicitud") IX) = 'Y' THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN S."ID_Usuario_Solicitante" <> "HV_UsuarioID" THEN NULL
                     WHEN O."Estado_Operativo" <> 'PROGRAMADO' THEN 'La entrega ya está en curso o terminó: no se puede cancelar.'
                     ELSE (SELECT IX."Motivo_Cancelar" FROM "ERP_CAF_SOLICITUD_INDICADORES"(S."ID_Solicitud") IX) END AS VARCHAR),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" X WHERE X."ID_Solicitud" = S."ID_Solicitud" AND X."Eliminado" = 'N' AND X."Aprobacion" = 'APROBADA'
                  AND "ERP_CAF_FN_ES_TRANSPORTISTA"(X."ID_Solicitud_Persona") = 'Y') AS INT),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" X WHERE X."ID_Solicitud" = S."ID_Solicitud" AND X."Eliminado" = 'N' AND X."Aprobacion" = 'APROBADA'
                  AND "ERP_CAF_FN_ES_TRANSPORTISTA"(X."ID_Solicitud_Persona") = 'Y' AND X."Fecha_Verificacion" IS NOT NULL) AS INT),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" X WHERE X."ID_Solicitud" = S."ID_Solicitud" AND X."Eliminado" = 'N' AND X."Aprobacion" = 'APROBADA'
                  AND "ERP_CAF_FN_ES_TRANSPORTISTA"(X."ID_Solicitud_Persona") = 'Y' AND X."Estado" = 'DENTRO') AS INT),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" X WHERE X."ID_Solicitud" = S."ID_Solicitud" AND X."Eliminado" = 'N' AND X."Aprobacion" = 'APROBADA'
                  AND "ERP_CAF_FN_ES_TRANSPORTISTA"(X."ID_Solicitud_Persona") = 'Y' AND X."Estado" = 'SALIO') AS INT),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Persona" X WHERE X."ID_Solicitud" = S."ID_Solicitud" AND X."Eliminado" = 'N' AND X."Aprobacion" = 'APROBADA'
                  AND "ERP_CAF_FN_ES_TRANSPORTISTA"(X."ID_Solicitud_Persona") = 'N') AS INT),
           S."Numeros_OC", S."Empresa_Transportista", CAST(TO_CHAR(S."Hora_Hasta_Prevista", 'HH24:MI') AS VARCHAR),
           CAST((SELECT CASE WHEN COUNT(*) >= 1 THEN STRING_AGG(EC."Codigo" || ':' || "ERP_CAF_FN_ATENCION_ESTADO"(S."ID_Solicitud", E2."ID_Catalogo_Empresa_Grupo"), ';' ORDER BY EC."Orden", E2."ID_Solicitud_Empresa") ELSE NULL END
                   FROM "CAF_Solicitud_Empresa" E2 JOIN "CAF_GOVERNANCE"."Catalogo_Empresa_Grupo" EC ON EC."ID_Catalogo_Empresa_Grupo" = E2."ID_Catalogo_Empresa_Grupo"
                  WHERE E2."ID_Solicitud" = S."ID_Solicitud" AND E2."Eliminado" = 'N') AS VARCHAR),
           CAST(CASE O."Con_Vehiculo" WHEN 'Y' THEN 'CON' WHEN 'N' THEN 'SIN' ELSE NULL END AS VARCHAR),
           CAST(COALESCE(TDC."Codigo" || ' ', '') || PE."Numero_Documento" AS VARCHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Detener" = 'Y') THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Reanudar" = 'Y') THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Cerrar_Sin" = 'Y') THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Atender" = 'Y') THEN NULL ELSE (SELECT MIN(L."Motivo_No") FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Estado" = 'PENDIENTE' AND L."Autorizado" = 'Y') END AS VARCHAR),
           CAST(CASE WHEN EXISTS (SELECT 1 FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Puede_Reanudar" = 'Y') THEN NULL ELSE (SELECT MIN(L."Motivo_No") FROM "ERP_CAF_ATENCION_LISTAR"(S."ID_Solicitud", "HV_UsuarioID") L WHERE L."Estado" = 'DETENIDA' AND L."Autorizado" = 'Y') END AS VARCHAR),
           CAST(CASE WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND O."Fecha_Disponibilidad" IS NOT NULL AND O."ID_Usuario_Disponibilidad" = "HV_UsuarioID" AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO')
                          AND NOT EXISTS (SELECT 1 FROM "CAF_Solicitud_Atencion" A9 WHERE A9."ID_Solicitud" = S."ID_Solicitud" AND A9."Eliminado" = 'N' AND A9."Estado" <> 'PENDIENTE')
                     THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND O."Fecha_Disponibilidad" IS NOT NULL AND O."ID_Usuario_Disponibilidad" IS NULL AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO')
                          AND EXISTS (SELECT 1 FROM "CAF_Solicitud_Empresa" E9 WHERE E9."ID_Solicitud" = S."ID_Solicitud" AND E9."Eliminado" = 'N' AND "ERP_CAF_FN_ATENCION_AUTORIZADO"("HV_UsuarioID", E9."ID_Catalogo_Empresa_Grupo", "HV_ID_Catalogo_Sede", S."ID_Solicitud") = 'Y') AND "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", S."ID_Solicitud") IS NULL THEN 'Y' ELSE 'N' END AS CHAR),
           CAST(CASE WHEN (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_almd ELSE lv_alm END) = 'Y' AND O."Fecha_Disponibilidad" IS NOT NULL AND O."ID_Usuario_Disponibilidad" IS NULL AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO') AND EXISTS (SELECT 1 FROM "CAF_Solicitud_Empresa" E9 WHERE E9."ID_Solicitud" = S."ID_Solicitud" AND E9."Eliminado" = 'N' AND "ERP_CAF_FN_ATENCION_AUTORIZADO"("HV_UsuarioID", E9."ID_Catalogo_Empresa_Grupo", "HV_ID_Catalogo_Sede", S."ID_Solicitud") = 'Y')
                     THEN "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", S."ID_Solicitud") ELSE NULL END AS VARCHAR),
           CAST((SELECT UD."Apellido_Paterno" || COALESCE(' ' || UD."Apellido_Materno", '') || ', ' || UD."Nombres" FROM "CAF_GOVERNANCE"."Usuario" UD
                  WHERE UD."ID_Usuario" = O."ID_Usuario_Disponibilidad") AS VARCHAR),
           CAST(CASE WHEN O."Estado_Operativo" = 'EN_ATENCION'
                          AND EXISTS (SELECT 1 FROM "CAF_Solicitud_Atencion" AD WHERE AD."ID_Solicitud" = S."ID_Solicitud" AND AD."Eliminado" = 'N' AND AD."Estado" = 'DETENIDA')
                          AND NOT EXISTS (SELECT 1 FROM "CAF_Solicitud_Atencion" AE WHERE AE."ID_Solicitud" = S."ID_Solicitud" AND AE."Eliminado" = 'N' AND AE."Estado" = 'EN_ATENCION')
                     THEN 'Y' ELSE 'N' END AS CHAR),
           -- V2.2 2026-11-18: quién hizo la solicitud (se muestra en la tarjeta)
           CAST((SELECT US."Apellido_Paterno" || COALESCE(' ' || US."Apellido_Materno", '') || ', ' || US."Nombres" FROM "CAF_GOVERNANCE"."Usuario" US
                  WHERE US."ID_Usuario" = S."ID_Usuario_Solicitante") AS VARCHAR),
           -- V3.1 2026-11-22 (D-264): todos los almaceneros que atendieron (nombre:empresas|nombre:empresas), no solo el último
           "ERP_CAF_FN_ATENDIDO_POR"(S."ID_Solicitud"),
           CAST(T."Codigo" AS VARCHAR), S."Numeros_OF", S."Numeros_OV", S."Numeros_Orden", CAST(S."Despacho_Transporte" AS VARCHAR),
           S."Despacho_Sin_OF", S."Despacho_Descripcion"   -- D-279
      FROM "CAF_Solicitud_Operacion" O
      JOIN "CAF_Solicitud" S ON S."ID_Solicitud" = O."ID_Solicitud" AND S."Eliminado" = 'N' AND S."Estado" <> 'CANCELADA'
      JOIN "Catalogo_Tipo_Acceso" T ON T."ID_Catalogo_Tipo_Acceso" = S."ID_Catalogo_Tipo_Acceso" AND T."Codigo" IN ('PROVEEDOR','DESPACHO')
      JOIN "CAF_Solicitud_Persona" PR ON PR."ID_Solicitud" = S."ID_Solicitud" AND PR."Eliminado" = 'N' AND PR."Es_Principal" = 'Y'
      JOIN "CAF_Persona_Externa" PE ON PE."ID_Persona_Externa" = PR."ID_Persona_Externa"
      LEFT JOIN "CAF_GOVERNANCE"."Catalogo_Tipo_Documento" TDC ON TDC."ID_Catalogo_Tipo_Documento" = PE."ID_Catalogo_Tipo_Documento"
      LEFT JOIN "CAF_GOVERNANCE"."Catalogo_Empresa_Grupo" EG ON EG."ID_Catalogo_Empresa_Grupo" = S."ID_Catalogo_Empresa_Grupo_Destino"
      LEFT JOIN "CAF_GOVERNANCE"."Personal" PG ON PG."ID_Personal" = O."ID_Personal_Programado"
      LEFT JOIN "CAF_GOVERNANCE"."Usuario" UF ON UF."ID_Usuario" = O."ID_Usuario_Atencion"
      LEFT JOIN "CAF_GOVERNANCE"."Personal" PF ON PF."ID_Personal" = UF."ID_Personal"
     WHERE O."Eliminado" = 'N' AND O."Activa" = 'Y'
       AND S."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede"
       AND (CASE WHEN T."Codigo" = 'DESPACHO' THEN lv_dd ELSE lv_dp END) = 'Y'   -- D-277: solo los flujos de los que tiene calendario
       AND (lv_modo = 'AMBOS' OR (lv_modo = 'PROVEEDORES' AND T."Codigo" = 'PROVEEDOR') OR (lv_modo = 'DESPACHOS' AND T."Codigo" = 'DESPACHO'))
       AND ("HV_Fecha_Desde" IS NULL OR CAST(S."Fecha_Hora_Prevista" AS DATE) >= "HV_Fecha_Desde")
       AND ("HV_Fecha_Hasta" IS NULL OR CAST(S."Fecha_Hora_Prevista" AS DATE) <= "HV_Fecha_Hasta")
     ORDER BY S."Fecha_Hora_Prevista", S."ID_Solicitud";
END;
$$;

-- -----------------------------------------------------------------------------
-- 5. ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CONFIRMAR   (Almacen; reserva la esclusa)
--    Solo con datos verificados (EN_ESPERA) y el dia programado. La reserva es un UPDATE condicionado sobre
--    CAF_Exclusa (una fila por sede): si dos usuarios confirman a la vez para entregas distintas, solo uno
--    obtiene la fila; el otro recibe 409. Antes se libera una reserva huerfana (la entrega ya no esta vigente).
--    No cambia el estado: habilita a Vigilancia para validar el ingreso fisico.
-- -----------------------------------------------------------------------------
-- D-261: la lógica pasa a ERP_CAF_PROVEEDOR_DISPONIBILIDAD_PLAZAS (con HV_Plazas antes de las salidas, porque el ejecutor .NET pasa los parámetros por posición).
-- ERP_CAF_PROVEEDOR_DISPONIBILIDAD_MODO queda como atajo con 1 plaza (misma firma de siempre; pruebas y llamadas anteriores no cambian).
CREATE OR REPLACE PROCEDURE "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_PLAZAS"(
    IN    "HV_ID_Solicitud"  BIGINT,
    IN    "HV_UsuarioID"     BIGINT,
    IN    "HV_Con_Vehiculo"  CHAR(1),
    IN    "HV_Plazas"        INT DEFAULT 1,
    INOUT "HV_Codigo_Resp"   INT DEFAULT NULL,
    INOUT "HV_Mensaje"       VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_n     INT := 0;
    lv_tcod  VARCHAR(20);
    lv_sede  BIGINT;
    lv_fecha TIMESTAMP;
    lv_act   CHAR(1);
    lv_eop   VARCHAR(20);
    lv_otro  VARCHAR(20);
    lv_f     TIMESTAMP;
    lv_modo  CHAR(1);
    lv_cupo  VARCHAR;
    lv_falt  VARCHAR;
    lv_plz   INT;
    lv_veh   INT;
    lv_libres INT;
    lv_i     INT;
BEGIN
    -- V2.3 2026-11-22 (D-261, ahora DISPONIBILIDAD_PLAZAS): el almacenero reserva 1 o varias plazas (HV_Plazas, por defecto 1; máximo = vehículos de la entrega y plazas libres)
    -- V2.2 2026-11-20 (D-260): con cupo en la esclusa pero otra entrega con vehículos por ingresar, CON exige la conformidad de su almacenero (solicitud de ingreso vehicular); SIN retira lo pendiente
    -- V2.1 2026-11-16 (D-244): confirmar ocupa el cupo del almacenero
    -- V2.0 2026-11-15 (D-239): el almacenero elige CON o SIN ingreso vehicular al confirmar (no se deshace). Sin ingreso no reserva la esclusa.
    "HV_Codigo_Resp" := 500;
    "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_DISPONIBILIDAD_MODO';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN;
        END IF;
        IF "HV_Con_Vehiculo" IS NULL OR "HV_Con_Vehiculo" NOT IN ('Y','N') THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Elija si la atención será con ingreso vehicular o sin ingreso vehicular.'; RETURN;
        END IF;
        UPDATE "CAF_Solicitud" SET "UpdateDate" = "UpdateDate" WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        SELECT COUNT(*), MAX(S."ID_Catalogo_Sede"), MAX(S."Fecha_Hora_Prevista"), MAX(T."Codigo") INTO lv_n, lv_sede, lv_fecha, lv_tcod
          FROM "CAF_Solicitud" S
          JOIN "Catalogo_Tipo_Acceso" T ON T."ID_Catalogo_Tipo_Acceso" = S."ID_Catalogo_Tipo_Acceso" AND T."Codigo" IN ('PROVEEDOR','DESPACHO')
         WHERE S."ID_Solicitud" = "HV_ID_Solicitud" AND S."Eliminado" = 'N';
        IF lv_n = 0 THEN
            "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'La solicitud de proveedor no existe.'; RETURN;
        END IF;
        IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_ALMACEN', "HV_ID_Solicitud", lv_sede) <> 'Y' THEN
            "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'No tiene permiso para confirmar la disponibilidad de Almacén.'; RETURN;
        END IF;
        -- V2.3 2026-11-27 (D-276): «Sin ingreso vehicular» se puede activar o desactivar por tipo (despacho: apagado por defecto)
        IF "HV_Con_Vehiculo" = 'N' AND COALESCE("ERP_CAF_PARAMETRO_VALOR"(CASE WHEN lv_tcod = 'DESPACHO' THEN 'DESPACHO_PERMITE_SIN_INGRESO_VEHICULAR'
                                                                               ELSE 'PROVEEDOR_PERMITE_SIN_INGRESO_VEHICULAR' END),
                                                      CASE WHEN lv_tcod = 'DESPACHO' THEN 'N' ELSE 'Y' END) <> 'Y' THEN
            "HV_Codigo_Resp" := 409;
            "HV_Mensaje" := CASE WHEN lv_tcod = 'DESPACHO' THEN 'Un despacho exige ingreso vehicular: no se puede confirmar sin ingreso vehicular.'
                                 ELSE 'En este momento no se permite confirmar la atención sin ingreso vehicular.' END;
            RETURN;
        END IF;
        SELECT COUNT(*), MAX("Activa"), MAX("Estado_Operativo") INTO lv_n, lv_act, lv_eop
          FROM "CAF_Solicitud_Operacion" WHERE "ID_Solicitud" = "HV_ID_Solicitud" AND "Eliminado" = 'N';
        IF lv_n = 0 OR lv_act <> 'Y' THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La entrega no está programada (solicitud sin aprobar o cancelada).'; RETURN;
        END IF;
        IF lv_eop <> 'EN_ESPERA' THEN
            "HV_Codigo_Resp" := 409;
            "HV_Mensaje" := CASE lv_eop WHEN 'PROGRAMADO' THEN 'Vigilancia aún no verificó los datos del proveedor.'
                                        WHEN 'INGRESO_DENEGADO' THEN 'El ingreso de este proveedor fue denegado.'
                                        WHEN 'RETIRO_SIN_INGRESO' THEN 'El proveedor se retiró sin ingresar.'
                                        WHEN 'NO_SE_PRESENTO' THEN 'La entrega figura como «no se presentó».'
                                        WHEN 'CIERRE_FORZADO' THEN 'La entrega fue cerrada al terminar su día.'
                                        ELSE 'El proveedor ya ingresó.' END; RETURN;
        END IF;
        IF CAST(lv_fecha AS DATE) <> CURRENT_DATE THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La disponibilidad solo puede confirmarse el día programado de la entrega.'; RETURN;
        END IF;
        -- Ya se eligió el modo: no se puede cambiar
        SELECT O."Fecha_Disponibilidad", O."Con_Vehiculo" INTO lv_f, lv_modo FROM "CAF_Solicitud_Operacion" O WHERE O."ID_Solicitud" = "HV_ID_Solicitud" AND O."Eliminado" = 'N';
        IF lv_f IS NOT NULL THEN
            IF COALESCE(lv_modo, 'Y') = "HV_Con_Vehiculo" THEN
                "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'La disponibilidad ya estaba confirmada.'; RETURN;
            END IF;
            "HV_Codigo_Resp" := 409;
            "HV_Mensaje" := 'La disponibilidad ya se confirmó ' || CASE WHEN COALESCE(lv_modo, 'Y') = 'Y' THEN 'con' ELSE 'sin' END || ' ingreso vehicular y no se puede cambiar.'; RETURN;
        END IF;
        -- D-244: confirmar reserva el cupo del almacenero; con otras solicitudes en curso no puede tomar esta
        lv_cupo := "ERP_CAF_FN_CUPO_ALMACENERO_MOTIVO"("HV_UsuarioID", "HV_ID_Solicitud");
        IF lv_cupo IS NOT NULL THEN
            -- D-267: no atiende a ninguna empresa de la entrega → 101 (permiso), no 409
            "HV_Codigo_Resp" := CASE WHEN lv_cupo LIKE 'Usted no atiende a ninguna%' THEN 101 ELSE 409 END; "HV_Mensaje" := LEFT(lv_cupo, 250); RETURN;
        END IF;
        IF "HV_Con_Vehiculo" = 'Y' THEN
            SELECT COUNT(*) INTO lv_n FROM "CAF_Exclusa" WHERE "ID_Catalogo_Sede" = lv_sede AND "Eliminado" = 'N';
            IF lv_n = 0 THEN
                "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La esclusa de la sede no está configurada.'; RETURN;
            END IF;
            -- Ya estaba confirmada para esta entrega
            SELECT COUNT(*) INTO lv_n FROM "CAF_Exclusa" WHERE "ID_Catalogo_Sede" = lv_sede AND "ID_Solicitud_Actual" = "HV_ID_Solicitud";
            IF lv_n > 0 THEN
                "HV_Codigo_Resp" := 100; "HV_Mensaje" := 'La disponibilidad ya estaba confirmada.'; RETURN;
            END IF;
            -- Reserva huérfana: la entrega que figura ya no está vigente
            UPDATE "CAF_Exclusa"
               SET "ID_Solicitud_Actual" = NULL, "Fecha_Ocupada" = NULL, "ID_Usuario_Ocupa" = NULL,
                   "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Catalogo_Sede" = lv_sede AND "ID_Solicitud_Actual" IS NOT NULL
               AND NOT EXISTS (SELECT 1 FROM "CAF_Solicitud_Operacion" O
                                WHERE O."ID_Solicitud" = "CAF_Exclusa"."ID_Solicitud_Actual" AND O."Activa" = 'Y'
                                  AND O."Estado_Operativo" IN ('EN_ESPERA','INGRESO','EN_ATENCION','RECEPCIONADO'));
            -- D-247: la esclusa tiene tantas plazas como su capacidad. Se bloquean las plazas de la sede para que dos confirmaciones
            -- simultáneas no sobrepasen el tope; el que llega con la esclusa completa recibe el aviso.
            PERFORM 1 FROM "CAF_Exclusa" WHERE "ID_Catalogo_Sede" = lv_sede AND "Eliminado" = 'N' FOR UPDATE;
            IF "ERP_CAF_FN_EXCLUSA_RESERVAS"(lv_sede) >= "ERP_CAF_FN_EXCLUSA_CAPACIDAD"() THEN
                SELECT STRING_AGG(S."Codigo", ', ' ORDER BY X."Fecha_Ocupada") INTO lv_otro FROM "CAF_Exclusa" X JOIN "CAF_Solicitud" S ON S."ID_Solicitud" = X."ID_Solicitud_Actual"
                 WHERE X."ID_Catalogo_Sede" = lv_sede AND X."Eliminado" = 'N';
                "HV_Codigo_Resp" := 409;
                IF "ERP_CAF_FN_EXCLUSA_CAPACIDAD"() = 1 THEN
                    "HV_Mensaje" := 'La exclusa ya está reservada para otra entrega' || COALESCE(' (' || lv_otro || ')', '')
                                    || '. Debe cancelarse su disponibilidad o terminar su atención.';
                ELSE
                    "HV_Mensaje" := 'La exclusa está completa (' || "ERP_CAF_FN_EXCLUSA_CAPACIDAD"() || ' reservas' || COALESCE(': ' || lv_otro, '')
                                    || '). Espere a que una entrega termine o salga.';
                END IF;
                "HV_Mensaje" := LEFT("HV_Mensaje", 250); RETURN;
            END IF;
            -- D-261: plazas que reserva esta entrega (1 por defecto; más solo si tiene varios vehículos y hay plazas libres)
            lv_plz := COALESCE("HV_Plazas", 1);
            lv_veh := "ERP_CAF_FN_VEHICULOS_CONTAR"("HV_ID_Solicitud", 'ESPERADA') + "ERP_CAF_FN_VEHICULOS_CONTAR"("HV_ID_Solicitud", 'DENTRO') + "ERP_CAF_FN_VEHICULOS_CONTAR"("HV_ID_Solicitud", 'SALIO');
            IF lv_plz < 1 THEN "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Las plazas a reservar deben ser al menos 1.'; RETURN; END IF;
            IF lv_plz > GREATEST(1, lv_veh) THEN
                "HV_Codigo_Resp" := 400; "HV_Mensaje" := LEFT('No puede reservar más plazas (' || lv_plz || ') que vehículos tiene la entrega (' || lv_veh || ').', 250); RETURN;
            END IF;
            lv_libres := "ERP_CAF_FN_EXCLUSA_CAPACIDAD"() - "ERP_CAF_FN_EXCLUSA_RESERVAS"(lv_sede);
            IF lv_plz > lv_libres THEN
                "HV_Codigo_Resp" := 409; "HV_Mensaje" := LEFT('Solo hay ' || lv_libres || ' plaza(s) libre(s) en la esclusa; no se pueden reservar ' || lv_plz || '.', 250); RETURN;
            END IF;
            -- D-260: otra entrega con vehículos aún por ingresar: hace falta su conformidad (no se pide con SIN_LIMITE ni si el responsable es el mismo usuario)
            lv_falt := "ERP_CAF_FN_INGRESO_VEH_FALTANTES"("HV_UsuarioID", "HV_ID_Solicitud");
            IF lv_falt IS NOT NULL THEN
                "HV_Codigo_Resp" := 409;
                "HV_Mensaje" := LEFT('Hay entregas con vehículos por ingresar: ' || lv_falt || '. Solicite el ingreso vehicular y espere su conformidad.', 250); RETURN;
            END IF;
            -- Se toman las plazas libres (una fila por plaza); si faltan filas (capacidad aumentada), se crean
            FOR lv_i IN 1..lv_plz LOOP
                UPDATE "CAF_Exclusa"
                   SET "ID_Solicitud_Actual" = "HV_ID_Solicitud", "Fecha_Ocupada" = CURRENT_TIMESTAMP, "ID_Usuario_Ocupa" = "HV_UsuarioID",
                       "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
                 WHERE "ID_Exclusa" = (SELECT MIN(F."ID_Exclusa") FROM "CAF_Exclusa" F WHERE F."ID_Catalogo_Sede" = lv_sede AND F."Eliminado" = 'N' AND F."ID_Solicitud_Actual" IS NULL);
                IF NOT FOUND THEN
                    INSERT INTO "CAF_Exclusa" ("ID_Catalogo_Sede", "ID_Solicitud_Actual", "Fecha_Ocupada", "ID_Usuario_Ocupa", "UsuarioID_Create")
                    VALUES (lv_sede, "HV_ID_Solicitud", CURRENT_TIMESTAMP, "HV_UsuarioID", "HV_UsuarioID");
                END IF;
            END LOOP;
        END IF;
        IF "HV_Con_Vehiculo" = 'N' THEN
            -- D-260: quien opta por «Sin ingreso vehicular» deja sin efecto su solicitud pendiente
            UPDATE "CAF_Solicitud_Ingreso_Vehicular" SET "Estado" = 'RETIRADA', "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
             WHERE "ID_Solicitud" = "HV_ID_Solicitud" AND "Estado" = 'PENDIENTE' AND "Eliminado" = 'N';
        END IF;
        UPDATE "CAF_Solicitud_Operacion"
           SET "Fecha_Disponibilidad" = CURRENT_TIMESTAMP, "ID_Usuario_Disponibilidad" = "HV_UsuarioID", "Con_Vehiculo" = "HV_Con_Vehiculo",
               "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        INSERT INTO "CAF_Solicitud_Operacion_Evento" ("ID_Solicitud","Estado_Anterior","Estado_Nuevo","ID_Usuario","Resultado","Observacion")
        VALUES ("HV_ID_Solicitud", lv_eop, lv_eop, "HV_UsuarioID", 'DISP_CONFIRMADA',
                CASE WHEN "HV_Con_Vehiculo" = 'Y' THEN 'Almacén confirmó su disponibilidad CON ingreso vehicular y reservó la esclusa (' || COALESCE("HV_Plazas", 1) || ' plaza(s))'
                     ELSE 'Almacén confirmó su disponibilidad SIN ingreso vehicular (no usa la esclusa)' END);
        "HV_Codigo_Resp" := 100;
        "HV_Mensaje"     := CASE WHEN "HV_Con_Vehiculo" = 'Y' THEN 'Disponibilidad confirmada con ingreso vehicular. La esclusa quedó reservada para esta entrega.'
                                 ELSE 'Disponibilidad confirmada sin ingreso vehicular.' END;
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500;
        "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_DISPONIBILIDAD_PLAZAS';
    END;
END;
$$;

CREATE OR REPLACE PROCEDURE "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_MODO"(
    IN    "HV_ID_Solicitud"  BIGINT,
    IN    "HV_UsuarioID"     BIGINT,
    IN    "HV_Con_Vehiculo"  CHAR(1),
    INOUT "HV_Codigo_Resp"   INT DEFAULT NULL,
    INOUT "HV_Mensaje"       VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
BEGIN
    -- V3.0 2026-11-22 (D-261): atajo con 1 plaza (la lógica está en ERP_CAF_PROVEEDOR_DISPONIBILIDAD_PLAZAS)
    CALL "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_PLAZAS"("HV_ID_Solicitud", "HV_UsuarioID", "HV_Con_Vehiculo", 1, "HV_Codigo_Resp", "HV_Mensaje");
END;
$$;

-- Atajo de siempre: confirmar CON ingreso vehicular (la pantalla usa ERP_CAF_PROVEEDOR_DISPONIBILIDAD_MODO).
CREATE OR REPLACE PROCEDURE "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CONFIRMAR"(
    IN    "HV_ID_Solicitud"  BIGINT,
    IN    "HV_UsuarioID"     BIGINT,
    INOUT "HV_Codigo_Resp"   INT DEFAULT NULL,
    INOUT "HV_Mensaje"       VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
BEGIN
    -- V2.0 2026-11-15 (D-239)
    CALL "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_MODO"("HV_ID_Solicitud", "HV_UsuarioID", 'Y', "HV_Codigo_Resp", "HV_Mensaje");
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CANCELAR   (Almacen; libera la reserva)
--    Solo mientras el proveedor no haya ingresado (EN_ESPERA con la esclusa reservada para esta entrega).
--    El motivo es obligatorio. No genera ingreso ni atencion; deja quien, cuando y por que.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CANCELAR"(
    IN    "HV_ID_Solicitud"  BIGINT,
    IN    "HV_Motivo"        VARCHAR(500),
    IN    "HV_UsuarioID"     BIGINT,
    INOUT "HV_Codigo_Resp"   INT DEFAULT NULL,
    INOUT "HV_Mensaje"       VARCHAR(250) DEFAULT NULL
)
LANGUAGE plpgsql SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
DECLARE
    lv_n     INT := 0;
    lv_sede  BIGINT;
    lv_act   CHAR(1);
    lv_eop   VARCHAR(20);
    lv_mot   VARCHAR(500);
BEGIN
    "HV_Codigo_Resp" := 500;
    "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CANCELAR';
    BEGIN
        IF "HV_UsuarioID" IS NULL OR "HV_UsuarioID" < 0 THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Usuario no válido.'; RETURN;
        END IF;
        lv_mot := NULLIF(TRIM(COALESCE("HV_Motivo", '')), '');
        IF lv_mot IS NULL OR LENGTH(lv_mot) < 3 THEN
            "HV_Codigo_Resp" := 400; "HV_Mensaje" := 'Indique el motivo de la cancelación.'; RETURN;
        END IF;
        UPDATE "CAF_Solicitud" SET "UpdateDate" = "UpdateDate" WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        SELECT COUNT(*), MAX(S."ID_Catalogo_Sede") INTO lv_n, lv_sede
          FROM "CAF_Solicitud" S
          JOIN "Catalogo_Tipo_Acceso" T ON T."ID_Catalogo_Tipo_Acceso" = S."ID_Catalogo_Tipo_Acceso" AND T."Codigo" IN ('PROVEEDOR','DESPACHO')
         WHERE S."ID_Solicitud" = "HV_ID_Solicitud" AND S."Eliminado" = 'N';
        IF lv_n = 0 THEN
            "HV_Codigo_Resp" := 404; "HV_Mensaje" := 'La solicitud de proveedor no existe.'; RETURN;
        END IF;
        IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_ALMACEN', "HV_ID_Solicitud", lv_sede) <> 'Y' THEN
            "HV_Codigo_Resp" := 101; "HV_Mensaje" := 'No tiene permiso para cancelar la disponibilidad de Almacén.'; RETURN;
        END IF;
        SELECT COUNT(*), MAX("Activa"), MAX("Estado_Operativo") INTO lv_n, lv_act, lv_eop
          FROM "CAF_Solicitud_Operacion" WHERE "ID_Solicitud" = "HV_ID_Solicitud" AND "Eliminado" = 'N';
        IF lv_n = 0 OR lv_act <> 'Y' THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'La entrega no está programada (solicitud sin aprobar o cancelada).'; RETURN;
        END IF;
        IF lv_eop IN ('INGRESO','EN_ATENCION','RECEPCIONADO') THEN
            "HV_Codigo_Resp" := 409;
            "HV_Mensaje" := 'El proveedor ya ingresó: no se puede cancelar la disponibilidad.'; RETURN;
        END IF;
        SELECT COUNT(*) INTO lv_n FROM "CAF_Exclusa"
         WHERE "ID_Catalogo_Sede" = lv_sede AND "ID_Solicitud_Actual" = "HV_ID_Solicitud";
        IF lv_n = 0 OR lv_eop <> 'EN_ESPERA' THEN
            "HV_Codigo_Resp" := 409; "HV_Mensaje" := 'Esta entrega no tiene la disponibilidad confirmada.'; RETURN;
        END IF;
        UPDATE "CAF_Exclusa"
           SET "ID_Solicitud_Actual" = NULL, "Fecha_Ocupada" = NULL, "ID_Usuario_Ocupa" = NULL,
               "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Catalogo_Sede" = lv_sede AND "ID_Solicitud_Actual" = "HV_ID_Solicitud";
        UPDATE "CAF_Solicitud_Operacion"
           SET "Fecha_Disponibilidad" = NULL, "ID_Usuario_Disponibilidad" = NULL,
               "Fecha_Cancelacion_Disp" = CURRENT_TIMESTAMP, "ID_Usuario_Cancelacion_Disp" = "HV_UsuarioID",
               "Motivo_Cancelacion_Disp" = lv_mot,
               "UsuarioID_Update" = "HV_UsuarioID", "UpdateDate" = CURRENT_TIMESTAMP
         WHERE "ID_Solicitud" = "HV_ID_Solicitud";
        INSERT INTO "CAF_Solicitud_Operacion_Evento" ("ID_Solicitud","Estado_Anterior","Estado_Nuevo","ID_Usuario","Resultado","Observacion")
        VALUES ("HV_ID_Solicitud", lv_eop, lv_eop, "HV_UsuarioID", 'DISP_CANCELADA', lv_mot);
        "HV_Codigo_Resp" := 100;
        "HV_Mensaje"     := 'Disponibilidad cancelada. La esclusa quedó libre.';
    EXCEPTION WHEN OTHERS THEN
        "HV_Codigo_Resp" := 500;
        "HV_Mensaje"     := 'Error interno en ERP_CAF_PROVEEDOR_DISPONIBILIDAD_CANCELAR';
    END;
END;
$$;

-- -----------------------------------------------------------------------------
-- 4b. ERP_CAF_PROVEEDOR_CUPOS   (D-244)   Quién ocupa los cupos ahora, para que todo Almacén lo vea.
--     Tipo ALMACENERO: una fila por almacenero y solicitud que ocupa su cupo (RESERVA = confirmó y aún no empezó; ATENCION = tiene empresas en atención),
--                       con el estado de cada empresa de la solicitud en Detalle («COD:ESTADO;...»); Usados/Limite = solicitudes del almacenero / su límite.
--     Tipo EMPRESA    : una fila por empresa activa con Usados (entregas en atención) y Limite (cupo configurado, 2147483647 = sin límite); Solicitud = las que ocupan.
-- -----------------------------------------------------------------------------
DROP FUNCTION IF EXISTS "ERP_CAF_PROVEEDOR_CUPOS"(BIGINT, BIGINT);
CREATE OR REPLACE FUNCTION "ERP_CAF_PROVEEDOR_CUPOS"("HV_UsuarioID" BIGINT, "HV_ID_Catalogo_Sede" BIGINT)
RETURNS TABLE ("Tipo" VARCHAR, "Nombre" VARCHAR, "Codigo" VARCHAR, "Solicitud" VARCHAR, "Ocupa" VARCHAR, "Detalle" VARCHAR, "Usados" INT, "Limite" INT)
LANGUAGE plpgsql STABLE SET search_path TO "TRIANONSATELITAL_CAF_PRODD" AS $$
#variable_conflict use_column
BEGIN
    -- V1.0 2026-11-16
    IF "ERP_CAF_FN_PERMISO_ENTREGA"("HV_UsuarioID", 'PER_CAF_PROVEEDOR_DASHBOARD', NULL, "HV_ID_Catalogo_Sede") <> 'Y' THEN RETURN; END IF;
    RETURN QUERY
    SELECT CAST('ALMACENERO' AS VARCHAR),
           CAST(UA."Apellido_Paterno" || COALESCE(' ' || UA."Apellido_Materno", '') || ', ' || UA."Nombres" AS VARCHAR),
           CAST(U."ID_Usuario" AS VARCHAR), CAST(S."Codigo" AS VARCHAR), CAST("ERP_CAF_FN_CUPO_OCUPA"(U."ID_Usuario", S."ID_Solicitud") AS VARCHAR),
           CAST((SELECT STRING_AGG(EC."Codigo" || ':' || "ERP_CAF_FN_ATENCION_ESTADO"(S."ID_Solicitud", E2."ID_Catalogo_Empresa_Grupo"), ';' ORDER BY EC."Orden", E2."ID_Solicitud_Empresa")
                   FROM "CAF_Solicitud_Empresa" E2 JOIN "CAF_GOVERNANCE"."Catalogo_Empresa_Grupo" EC ON EC."ID_Catalogo_Empresa_Grupo" = E2."ID_Catalogo_Empresa_Grupo"
                  WHERE E2."ID_Solicitud" = S."ID_Solicitud" AND E2."Eliminado" = 'N') AS VARCHAR),
           CAST((SELECT COUNT(*) FROM "CAF_Solicitud_Operacion" O3 WHERE O3."Eliminado" = 'N' AND O3."Activa" = 'Y' AND "ERP_CAF_FN_CUPO_OCUPA"(U."ID_Usuario", O3."ID_Solicitud") IS NOT NULL) AS INT),
           "ERP_CAF_FN_CUPO_ALMACENERO_LIMITE"()
      FROM "CAF_Solicitud_Operacion" O
      JOIN "CAF_Solicitud" S ON S."ID_Solicitud" = O."ID_Solicitud" AND S."Eliminado" = 'N' AND S."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede"
      CROSS JOIN LATERAL (SELECT DISTINCT X."ID_Usuario" FROM (
              SELECT O."ID_Usuario_Disponibilidad" AS "ID_Usuario"
              UNION ALL SELECT "ERP_CAF_FN_ATENCION_INICIO"(A."ID_Solicitud", A."ID_Catalogo_Empresa_Grupo")
                          FROM "CAF_Solicitud_Atencion" A WHERE A."ID_Solicitud" = S."ID_Solicitud" AND A."Eliminado" = 'N' AND A."Estado" = 'EN_ATENCION') X
              WHERE X."ID_Usuario" IS NOT NULL) U
      JOIN "CAF_GOVERNANCE"."Usuario" UA ON UA."ID_Usuario" = U."ID_Usuario"
     WHERE O."Eliminado" = 'N' AND O."Activa" = 'Y' AND "ERP_CAF_FN_CUPO_OCUPA"(U."ID_Usuario", S."ID_Solicitud") IS NOT NULL
    UNION ALL
    SELECT CAST('EMPRESA' AS VARCHAR), CAST(EG."Descripcion" AS VARCHAR), CAST(EG."Codigo" AS VARCHAR),
           CAST((SELECT STRING_AGG(S2."Codigo", ', ' ORDER BY S2."Codigo")
                   FROM "CAF_Solicitud_Empresa" E3
                   JOIN "CAF_Solicitud_Operacion" O2 ON O2."ID_Solicitud" = E3."ID_Solicitud" AND O2."Estado_Operativo" = 'EN_ATENCION' AND O2."Activa" = 'Y' AND O2."Eliminado" = 'N'
                   JOIN "CAF_Solicitud" S2 ON S2."ID_Solicitud" = E3."ID_Solicitud" AND S2."ID_Catalogo_Sede" = "HV_ID_Catalogo_Sede"
                  WHERE E3."ID_Catalogo_Empresa_Grupo" = EG."ID_Catalogo_Empresa_Grupo" AND E3."Eliminado" = 'N'
                    AND "ERP_CAF_FN_ATENCION_ESTADO"(E3."ID_Solicitud", E3."ID_Catalogo_Empresa_Grupo") = 'EN_ATENCION') AS VARCHAR),
           CAST(NULL AS VARCHAR), CAST(NULL AS VARCHAR),
           "ERP_CAF_FN_ATENCION_ACTIVAS"(EG."ID_Catalogo_Empresa_Grupo"), "ERP_CAF_FN_CUPO_EMPRESA"(EG."ID_Catalogo_Empresa_Grupo")
      FROM "CAF_GOVERNANCE"."Catalogo_Empresa_Grupo" EG WHERE EG."Eliminado" = 'N' AND EG."Activo" = 'Y'
     ORDER BY 1, 2, 4;
END;
$$;
