// D-288: archivos en Google Drive. SP: ERP_CAF_ARCHIVO_<MARCAR_DRIVE|PENDIENTES|RESUMEN>

using Application.DTOs.ControlAccesos;
using Shared.Results;

namespace Infrastructure.Contracts.ControlAccesos;

public interface IRepo_Archivo
{
    /// <summary>El archivo ya está en Drive: guarda el id y vacía el contenido de la base.</summary>
    Task<ResultSp> MarcarDriveAsync(string origen, long id, string driveArchivoId, long usuarioId, CancellationToken ct = default);
    /// <summary>Archivos que siguen en la base, con contenido (solo administradores). desdeId: solo los de id mayor.</summary>
    Task<Result<List<Dto_Archivo_Pendiente>>> PendientesAsync(long usuarioId, string origen, long desdeId, int limite, CancellationToken ct = default);
    Task<Result<List<Dto_Archivo_Resumen>>> ResumenAsync(long usuarioId, CancellationToken ct = default);
}
