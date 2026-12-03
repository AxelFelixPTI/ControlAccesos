-- =============================================================================
-- 52_ALTER_DESPACHO_REGLAS.sql   V1.0 2026-12-02 (D-286)
-- Reglas del formulario de despacho:
--   1. Transporte «OTRO» (con un texto libre, que se guarda en "Empresa_Transportista"): se permite a TODAS las empresas.
--      Se amplían los dos CHECK que listaban los tres transportes y se agrega OTRO a la configuración existente.
--   2. «Despacho sin OF» controlado por parámetro, una fila por empresa: DESPACHO_SIN_OF:<CODIGO_EMPRESA> = Y | N
--      (patrón de CUPO_EMPRESA:<codigo>). Y para POWER_TECHNOLOGY y TRIANON_ASCENSORES; N para las demás.
-- Idempotente: se puede ejecutar de nuevo sin efecto. HANA: DROP/ADD CONSTRAINT se consulta antes en SYS.CONSTRAINTS;
-- el INSERT ... WHERE NOT EXISTS y el UPDATE con LIKE son estándar.
-- =============================================================================
SET search_path TO "TRIANONSATELITAL_CAF_PRODD";

-- 1. CHECK con OTRO
ALTER TABLE "CAF_Solicitud" DROP CONSTRAINT IF EXISTS "CK_CAF_Solicitud_Despacho_Transporte";
ALTER TABLE "CAF_Solicitud" ADD CONSTRAINT "CK_CAF_Solicitud_Despacho_Transporte"
    CHECK ("Despacho_Transporte" IS NULL OR "Despacho_Transporte" IN ('SERVICIO_APP','PROPIO_CLIENTE','CONTRATADO','OTRO'));
ALTER TABLE "CAF_Despacho_Config_Empresa" DROP CONSTRAINT IF EXISTS "CK_CAF_Despacho_Config_Pred";
ALTER TABLE "CAF_Despacho_Config_Empresa" ADD CONSTRAINT "CK_CAF_Despacho_Config_Pred"
    CHECK ("Transporte_Predeterminado" IN ('SERVICIO_APP','PROPIO_CLIENTE','CONTRATADO','OTRO'));

-- 2. OTRO se permite a todas las empresas que ya tienen configuración (las que no tienen fila lo permiten por defecto)
UPDATE "CAF_Despacho_Config_Empresa"
   SET "Transportes_Permitidos" = "Transportes_Permitidos" || ';OTRO', "UpdateDate" = CURRENT_TIMESTAMP, "UsuarioID_Update" = 0
 WHERE "Eliminado" = 'N' AND ';' || "Transportes_Permitidos" || ';' NOT LIKE '%;OTRO;%';

-- 3. Parámetro «sin OF» por empresa
INSERT INTO "CAF_Parametro" ("Clave","Valor","Descripcion","UsuarioID_Create")
SELECT 'DESPACHO_SIN_OF:' || E."Codigo",
       CASE WHEN E."Codigo" IN ('POWER_TECHNOLOGY','TRIANON_ASCENSORES') THEN 'Y' ELSE 'N' END,
       E."Descripcion",
       0
  FROM "CAF_GOVERNANCE"."Catalogo_Empresa_Grupo" E
 WHERE E."Eliminado" = 'N'
   AND NOT EXISTS (SELECT 1 FROM "CAF_Parametro" P WHERE P."Clave" = 'DESPACHO_SIN_OF:' || E."Codigo");
