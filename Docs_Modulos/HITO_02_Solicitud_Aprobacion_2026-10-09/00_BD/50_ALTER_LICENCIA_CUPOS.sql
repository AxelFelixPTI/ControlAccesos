-- =============================================================================
-- Script  : 50_ALTER_LICENCIA_CUPOS.sql   (2026-11-29, D-281)
-- Propósito: licencia «Cupos de atención» para que Almacén (o quien se designe) ajuste los cupos sin ser administrador:
--            atenciones simultáneas por empresa (general y por empresa) y solicitudes simultáneas por almacenero.
--            Permiso PER_CAF_CUPOS_GESTIONAR + licencia LIC_CAF_CUPOS. No se asigna a nadie: se da desde Usuarios y roles
--            (sola o dentro de un rol). El administrador ya edita todos los parámetros con su licencia.
-- Idempotente.
-- =============================================================================
SET search_path TO "CAF_GOVERNANCE";

INSERT INTO "Catalogo_Permiso" ("Codigo","Descripcion","Modulo","Orden","UsuarioID_Create")
SELECT 'PER_CAF_CUPOS_GESTIONAR','Ajustar los cupos de atención (por empresa y por almacenero)','ACCESOS',
       COALESCE((SELECT MAX("Orden") FROM "Catalogo_Permiso"), 0) + 1, 0
 WHERE NOT EXISTS (SELECT 1 FROM "Catalogo_Permiso" WHERE "Codigo" = 'PER_CAF_CUPOS_GESTIONAR');

INSERT INTO "Catalogo_Licencia" ("Codigo","Descripcion","Modulo","Orden","UsuarioID_Create")
SELECT 'LIC_CAF_CUPOS','Cupos de atención: define cuántas entregas simultáneas atiende cada empresa y cada almacenero (Almacén)','ACCESOS',
       COALESCE((SELECT MAX("Orden") FROM "Catalogo_Licencia"), 0) + 1, 0
 WHERE NOT EXISTS (SELECT 1 FROM "Catalogo_Licencia" WHERE "Codigo" = 'LIC_CAF_CUPOS');

INSERT INTO "Licencia_Permiso" ("ID_Catalogo_Licencia","ID_Catalogo_Permiso","UsuarioID_Create")
SELECT l."ID_Catalogo_Licencia", p."ID_Catalogo_Permiso", 0
  FROM "Catalogo_Licencia" l, "Catalogo_Permiso" p
 WHERE l."Codigo" = 'LIC_CAF_CUPOS' AND p."Codigo" = 'PER_CAF_CUPOS_GESTIONAR'
   AND NOT EXISTS (SELECT 1 FROM "Licencia_Permiso" lp
                    WHERE lp."ID_Catalogo_Licencia" = l."ID_Catalogo_Licencia" AND lp."ID_Catalogo_Permiso" = p."ID_Catalogo_Permiso");
