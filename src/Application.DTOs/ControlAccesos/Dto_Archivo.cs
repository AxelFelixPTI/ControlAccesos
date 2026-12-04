// ============================================================
// D-288: archivos en Google Drive.
// Dto_Archivo_Pendiente   archivo que sigue en la base · ERP_CAF_ARCHIVO_PENDIENTES (con contenido)
// Dto_Archivo_Resumen     una fila por origen · ERP_CAF_ARCHIVO_RESUMEN
// Dto_Archivo_Traslado    resultado de un traslado a Drive (lo arma el servicio)
// AvisoArchivo            textos que el servidor devuelve cuando Drive no respondió
// Propiedades = nombres EXACTOS de las columnas.
// ============================================================

namespace Application.DTOs.ControlAccesos;

public static class AvisoArchivo
{
    /// <summary>Marca fija del aviso: las pantallas muestran el mensaje en amarillo cuando lo contiene.</summary>
    public const string Marca = "guardado provisionalmente";
    public const string Provisional = "Aviso: Google Drive no respondió y el archivo quedó " + Marca + " en la base de datos; se trasladará a Drive más adelante.";
    public static bool EsProvisional(string? mensaje) => mensaje?.Contains(Marca, StringComparison.Ordinal) == true;
}

/// <summary>
/// Dónde va un archivo: Ruta = carpetas separadas por «/» dentro de la raíz (p. ej. «Adjuntos/SOL-00512 - EMPRESA - Proveedor - 2026-12-04»).
/// Clave (opcional) identifica la última carpeta aunque cambie su nombre (p. ej. «SOL-00512»): si ya existe una carpeta con esa clave se
/// reutiliza y, si su nombre cambió (otra fecha, otra empresa), se renombra; si no existe, se crea.
/// </summary>
public sealed record CarpetaDestino(string Ruta, string? Clave = null);

public static class OrigenArchivo
{
    public const string Adjunto = "ADJUNTO";
    public const string DocIngreso = "DOC_INGRESO";
}

public sealed class Dto_Archivo_Pendiente
{
    public long ID { get; set; }
    public string Nombre_Archivo { get; set; } = string.Empty;
    public string Extension { get; set; } = string.Empty;
    public string Tipo_Contenido { get; set; } = string.Empty;
    public long Tamano_Bytes { get; set; }
    public string Hash_SHA256 { get; set; } = string.Empty;
    public byte[] Contenido { get; set; } = Array.Empty<byte>();
    public string Referencia { get; set; } = string.Empty;
}

/// <summary>ERP_CAF_ARCHIVO_CARPETA_SOLICITUD: Codigo = «SOL-00512»; Carpeta = «SOL-00512 - EMPRESA - Tipo - fecha o intervalo».</summary>
public sealed class Dto_Archivo_Carpeta
{
    public string Codigo { get; set; } = string.Empty;
    public string Carpeta { get; set; } = string.Empty;
}

public sealed class Dto_Archivo_Resumen
{
    public string Origen { get; set; } = string.Empty;
    public int En_BD { get; set; }
    public int En_Drive { get; set; }
    public long Bytes_BD { get; set; }
}

public sealed class Dto_Archivo_Traslado
{
    public int Trasladados { get; set; }
    public int Fallidos { get; set; }
    public List<string> Errores { get; set; } = new();
}
