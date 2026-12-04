-- =============================================================================
-- Script  : 53_ALTER_ARCHIVOS_DRIVE.sql   (2026-12-04, D-288)
-- Propósito: los archivos (adjuntos de solicitud y documentos de ingreso) pueden guardarse en Google Drive en vez de en la base.
--            La base conserva siempre el registro (nombre, tamaño, hash SHA-256, quién y cuándo) y, además:
--              Almacen           'BD'    el contenido está en la columna Contenido (valor de siempre y respaldo provisional)
--                                'DRIVE' el contenido está en Google Drive y Contenido queda vacío (NULL)
--              Drive_Archivo_Id  identificador del archivo en Drive (solo si Almacen = 'DRIVE')
--              Drive_Fecha       cuándo se trasladó a Drive
--            Un archivo sube SIEMPRE primero a la base (ERP_CAF_*_AGREGAR no cambia) y luego .NET intenta pasarlo a Drive: si Drive
--            falla, el archivo ya está a salvo en la base y se traslada después (botón del administrador, ERP_CAF_ARCHIVO_PENDIENTES).
--            Los registros existentes quedan en 'BD'. No toca ningún dato. Idempotente.
-- Nota HANA: Contenido BYTEA → BLOB con NULL permitido; el CHECK se mantiene tal cual; sin índices parciales.
-- =============================================================================
SET search_path TO "TRIANONSATELITAL_CAF_PRODD", "CAF_GOVERNANCE";

DO $$
BEGIN
    IF to_regclass('"TRIANONSATELITAL_CAF_PRODD"."CAF_Solicitud_Adjunto"') IS NULL
       OR to_regclass('"TRIANONSATELITAL_CAF_PRODD"."CAF_Documento_Ingreso"') IS NULL THEN
        RAISE EXCEPTION 'Faltan los scripts 15 y 43: no existen CAF_Solicitud_Adjunto o CAF_Documento_Ingreso.';
    END IF;
END $$;

-- ── Adjuntos de la solicitud ────────────────────────────────────────────────
ALTER TABLE "CAF_Solicitud_Adjunto" ALTER COLUMN "Contenido" DROP NOT NULL;
ALTER TABLE "CAF_Solicitud_Adjunto" ADD COLUMN IF NOT EXISTS "Almacen"          VARCHAR(10) DEFAULT 'BD' NOT NULL;
ALTER TABLE "CAF_Solicitud_Adjunto" ADD COLUMN IF NOT EXISTS "Drive_Archivo_Id" VARCHAR(100);
ALTER TABLE "CAF_Solicitud_Adjunto" ADD COLUMN IF NOT EXISTS "Drive_Fecha"      TIMESTAMP;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'CK_CAF_Solicitud_Adjunto_Almacen') THEN
        ALTER TABLE "CAF_Solicitud_Adjunto" ADD CONSTRAINT "CK_CAF_Solicitud_Adjunto_Almacen" CHECK (
            ("Almacen" = 'BD' AND "Contenido" IS NOT NULL) OR ("Almacen" = 'DRIVE' AND "Drive_Archivo_Id" IS NOT NULL));
    END IF;
END $$;
CREATE INDEX IF NOT EXISTS "IX_CAF_Solicitud_Adjunto_Almacen" ON "CAF_Solicitud_Adjunto" ("Almacen", "ID_Solicitud_Adjunto");

-- ── Documentos de ingreso ───────────────────────────────────────────────────
ALTER TABLE "CAF_Documento_Ingreso" ALTER COLUMN "Contenido" DROP NOT NULL;
ALTER TABLE "CAF_Documento_Ingreso" ADD COLUMN IF NOT EXISTS "Almacen"          VARCHAR(10) DEFAULT 'BD' NOT NULL;
ALTER TABLE "CAF_Documento_Ingreso" ADD COLUMN IF NOT EXISTS "Drive_Archivo_Id" VARCHAR(100);
ALTER TABLE "CAF_Documento_Ingreso" ADD COLUMN IF NOT EXISTS "Drive_Fecha"      TIMESTAMP;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'CK_CAF_Documento_Ingreso_Almacen') THEN
        ALTER TABLE "CAF_Documento_Ingreso" ADD CONSTRAINT "CK_CAF_Documento_Ingreso_Almacen" CHECK (
            ("Almacen" = 'BD' AND "Contenido" IS NOT NULL) OR ("Almacen" = 'DRIVE' AND "Drive_Archivo_Id" IS NOT NULL));
    END IF;
END $$;
CREATE INDEX IF NOT EXISTS "IX_CAF_Documento_Ingreso_Almacen" ON "CAF_Documento_Ingreso" ("Almacen", "ID_Documento_Ingreso");
