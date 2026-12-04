// ============================================================
// D-288: dónde se guardan los archivos (adjuntos de solicitud y documentos de ingreso).
//   BaseDatos   (por defecto) el contenido vive en la base de datos; DriveActivo = false y no se usa Drive.
//   GoogleDrive el contenido pasa a Google Drive; la base conserva el registro y el identificador del archivo en Drive.
// Un archivo SIEMPRE se guarda primero en la base; si DriveActivo, después se intenta pasarlo a Drive. Si Drive falla, queda en la base
// (guardado provisional) y el administrador lo traslada luego. GuardarAsync y LeerAsync lanzan excepción si Drive no responde.
// ============================================================

using Application.DTOs.ControlAccesos;

namespace Infrastructure.Contracts.ControlAccesos;

/// <summary>Resultado de subir un archivo: id en el almacén, tamaño que registró el almacén y SHA-256 (hex) si el almacén lo informa.</summary>
public sealed record ArchivoGuardado(string Id, long Tamano, string? Sha256);

/// <summary>Nombres de las carpetas del almacén (dentro de la carpeta raíz «ControlAccesos»).</summary>
public static class CarpetasArchivos
{
    public const string Adjuntos = "Adjuntos";
    public const string DocumentosIngreso = "DocumentosIngreso";
}

public interface IAlmacenArchivos
{
    /// <summary>true si los archivos nuevos deben pasar a Google Drive (Archivos:Modo = GoogleDrive).</summary>
    bool DriveActivo { get; }

    /// <summary>Sube el archivo a la carpeta indicada y verifica tamaño y huella. Lanza excepción si no se pudo.</summary>
    Task<ArchivoGuardado> GuardarAsync(CarpetaDestino carpeta, string nombre, string tipoContenido, byte[] contenido, CancellationToken ct = default);

    /// <summary>Lee un archivo por su id en el almacén. Lanza excepción si no se pudo.</summary>
    Task<byte[]> LeerAsync(string archivoId, CancellationToken ct = default);
}
