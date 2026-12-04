// D-288: archivos en Google Drive (guardado, lectura y traslado desde la base).

using Application.DTOs.ControlAccesos;
using Shared.Results;

namespace Application.Contracts.ControlAccesos;

public interface ISrv_Archivo
{
    /// <summary>true si el sistema está configurado para guardar en Google Drive.</summary>
    bool DriveActivo { get; }

    /// <summary>
    /// Después de guardar un archivo en la base, intenta pasarlo a Drive y lo marca. Nunca lanza excepción: devuelve true si quedó en
    /// Drive y false si no (Drive apagado o con error; el archivo sigue a salvo en la base).
    /// </summary>
    Task<bool> PasarADriveAsync(string origen, long id, string carpeta, string nombreEnDrive, string tipoContenido, byte[] contenido, long usuarioId, CancellationToken ct = default);

    /// <summary>Contenido de un archivo: el de la base si lo trae; si está en Drive, lo lee de Drive. Lanza excepción si Drive no responde.</summary>
    Task<byte[]> LeerAsync(string almacen, string? driveArchivoId, byte[] contenidoBd, CancellationToken ct = default);

    Task<Result<List<Dto_Archivo_Resumen>>> ResumenAsync(long usuarioId, CancellationToken ct = default);

    /// <summary>Traslada a Drive hasta <paramref name="maximo"/> archivos que siguen en la base (solo administradores).</summary>
    Task<Result<Dto_Archivo_Traslado>> TrasladarAsync(long usuarioId, int maximo, CancellationToken ct = default);
}
