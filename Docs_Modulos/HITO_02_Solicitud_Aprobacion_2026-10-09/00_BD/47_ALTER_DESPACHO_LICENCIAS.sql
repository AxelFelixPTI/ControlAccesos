-- =============================================================================
-- Archivo : 47_ALTER_DESPACHO_LICENCIAS.sql   (2026-11-27, D-277)
-- Propósito: licencias separadas por flujo para DESPACHO (Vigilancia, Almacén y Calendario) y textos de las licencias de
--            proveedores y despachos con el formato «Nombre: qué permite» (el diálogo de usuarios parte el texto en el «:»).
-- Idempotente. Los permisos PER_CAF_DESPACHO_ALMACEN / _VIGILANCIA / _DASHBOARD los exige ERP_CAF_FN_PERMISO_ENTREGA solo
-- para las solicitudes de tipo DESPACHO; los de proveedores siguen igual para las de tipo PROVEEDOR.
-- =============================================================================
SET search_path TO "CAF_GOVERNANCE";

INSERT INTO "Catalogo_Permiso" ("Codigo","Descripcion","Modulo","Orden","UsuarioID_Create")
SELECT v.cod, v.descr, 'ACCESOS', v.ord, 0
  FROM (VALUES ('PER_CAF_DESPACHO_VIGILANCIA','Verificar y registrar el ingreso y la salida de los despachos',               21),
               ('PER_CAF_DESPACHO_ALMACEN',   'Confirmar disponibilidad, atender y entregar los productos de los despachos', 22),
               ('PER_CAF_DESPACHO_DASHBOARD', 'Consultar el calendario de entregas de los despachos',                        23)) AS v(cod, descr, ord)
 WHERE NOT EXISTS (SELECT 1 FROM "Catalogo_Permiso" P WHERE P."Codigo" = v.cod);

INSERT INTO "Catalogo_Licencia" ("Codigo","Descripcion","Modulo","Orden","UsuarioID_Create")
SELECT v.cod, v.descr, v.modulo, v.ord, 0
  FROM (VALUES ('LIC_CAF_VIGILANCIA_DESPACHO','Vigilancia de despachos: verifica datos, registra ingreso y salida y revisa la guía de remisión de los despachos', 'PORTERIA', 29),
               ('LIC_CAF_ALMACEN_DESPACHO',   'Almacén de despachos: confirma disponibilidad, atiende y entrega los productos de los despachos',                  'ACCESOS', 30),
               ('LIC_CAF_DESPACHO_DASHBOARD', 'Calendario de despachos: consulta el calendario de entregas de los despachos, solo lectura',                        'ACCESOS', 31)) AS v(cod, descr, modulo, ord)
 WHERE NOT EXISTS (SELECT 1 FROM "Catalogo_Licencia" L WHERE L."Codigo" = v.cod);

INSERT INTO "Licencia_Permiso" ("ID_Catalogo_Licencia","ID_Catalogo_Permiso","UsuarioID_Create")
SELECT l."ID_Catalogo_Licencia", p."ID_Catalogo_Permiso", 0
  FROM (VALUES
    ('LIC_CAF_VIGILANCIA_DESPACHO','PER_CAF_DESPACHO_VIGILANCIA'),
    ('LIC_CAF_VIGILANCIA_DESPACHO','PER_CAF_PORTERIA_REGISTRAR'),
    ('LIC_CAF_VIGILANCIA_DESPACHO','PER_CAF_PORTERIA_VER'),
    ('LIC_CAF_VIGILANCIA_DESPACHO','PER_CAF_PROVEEDOR_VER'),
    ('LIC_CAF_VIGILANCIA_DESPACHO','PER_CAF_DESPACHO_DASHBOARD'),
    ('LIC_CAF_ALMACEN_DESPACHO',   'PER_CAF_DESPACHO_ALMACEN'),
    ('LIC_CAF_ALMACEN_DESPACHO',   'PER_CAF_PROVEEDOR_VER'),
    ('LIC_CAF_ALMACEN_DESPACHO',   'PER_CAF_DESPACHO_DASHBOARD'),
    ('LIC_CAF_DESPACHO_DASHBOARD', 'PER_CAF_DESPACHO_DASHBOARD')
  ) AS v(lic, per)
  JOIN "Catalogo_Licencia" l ON l."Codigo" = v.lic
  JOIN "Catalogo_Permiso"  p ON p."Codigo" = v.per
 WHERE NOT EXISTS (SELECT 1 FROM "Licencia_Permiso" X WHERE X."ID_Catalogo_Licencia" = l."ID_Catalogo_Licencia" AND X."ID_Catalogo_Permiso" = p."ID_Catalogo_Permiso");

-- Textos «Nombre: qué permite» (solo describen lo que la licencia permite hacer)
UPDATE "Catalogo_Licencia" L SET "Descripcion" = v.descr, "UpdateDate" = CURRENT_TIMESTAMP, "UsuarioID_Update" = 0
  FROM (VALUES
    ('LIC_CAF_SOLICITANTE_PROVEEDOR',          'Solicitante de proveedores: crea y gestiona solicitudes de entrega de proveedores'),
    ('LIC_CAF_COORD_PROVEEDOR',                'Coordinador de proveedores: aprueba u observa solicitudes de entrega de proveedores y decide sus desviaciones'),
    ('LIC_CAF_VIGILANCIA_PROVEEDOR',           'Vigilancia de proveedores: verifica datos, registra ingreso y salida y revisa documentos de las entregas de proveedores'),
    ('LIC_CAF_ALMACEN',                        'Almacén de proveedores: confirma disponibilidad, atiende y recepciona las entregas de proveedores'),
    ('LIC_CAF_PROVEEDOR_DASHBOARD',            'Calendario de proveedores: consulta el calendario de entregas de proveedores, solo lectura'),
    ('LIC_CAF_PROVEEDOR_CERRAR_SIN_ATENCION',  'Cerrar sin atención: cierra sin atención cualquier empresa asignada de una entrega'),
    ('LIC_CAF_COORD_ALMACEN',                  'Coordinador de Almacén: decide las solicitudes de ingreso vehicular entre almaceneros'),
    ('LIC_CAF_HIST_ALMACEN',                   'Historial de Almacén: consulta quién atendió cada entrega y su línea de tiempo'),
    ('LIC_CAF_SOLICITANTE_DESPACHO',           'Solicitante de despachos: crea y gestiona solicitudes de despacho (salida de productos)'),
    ('LIC_CAF_COORD_DESPACHO',                 'Coordinador de despachos: aprueba u observa solicitudes de despacho y decide sus desviaciones')
  ) AS v(cod, descr)
 WHERE L."Codigo" = v.cod AND L."Descripcion" <> v.descr;

-- El Coordinador de despachos también decide desviaciones (igual que el de proveedores)
INSERT INTO "Licencia_Permiso" ("ID_Catalogo_Licencia","ID_Catalogo_Permiso","UsuarioID_Create")
SELECT l."ID_Catalogo_Licencia", p."ID_Catalogo_Permiso", 0
  FROM "Catalogo_Licencia" l, "Catalogo_Permiso" p
 WHERE l."Codigo" = 'LIC_CAF_COORD_DESPACHO' AND p."Codigo" = 'PER_CAF_DESVIACION_CONFORMIDAD'
   AND NOT EXISTS (SELECT 1 FROM "Licencia_Permiso" X WHERE X."ID_Catalogo_Licencia" = l."ID_Catalogo_Licencia" AND X."ID_Catalogo_Permiso" = p."ID_Catalogo_Permiso");
SET search_path TO "TRIANONSATELITAL_CAF_PRODD";
