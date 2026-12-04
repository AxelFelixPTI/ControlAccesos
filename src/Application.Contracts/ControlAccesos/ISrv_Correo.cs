// ============================================================
// Archivo  : ISrv_Correo.cs
// Ruta     : Application.Contracts/
// Módulo   : ControlAccesos
// Hito     : 4 — Incidencias, correos y reporte
// Fase     : 3 — Contracts
// Entidad  : Correo
// Versión  : V1.0 — 2026-10-18
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================

using Application.DTOs.ControlAccesos;
using Shared.Results;

namespace Application.Contracts.ControlAccesos;

public interface ISrv_Correo
{
    Task<Result<List<Dto_Correo_Pendiente>>> PendientesListarAsync(long usuarioId, int? maximo = null, int? retenerSegundos = null, bool soloReenvios = false, CancellationToken ct = default);
    Task<Result<List<Dto_Correo_Lista>>> ListarAsync(long usuarioId, Dto_Filtro_Correos f, CancellationToken ct = default);
    Task<Result> MarcarEnviadoAsync(long correoId, long usuarioId, CancellationToken ct = default);
    Task<Result<string>> MarcarErrorAsync(long correoId, string? error, int maxIntentos, long usuarioId, CancellationToken ct = default);
    Task<Result<Dto_Correo_Solicitud>> SolicitudDatosAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    Task<Result<List<Dto_Correo_Solicitud_Persona>>> SolicitudPersonasAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    Task<Result> ReencolarAsync(long correoId, long sedeId, long usuarioId, CancellationToken ct = default);
    /// <summary>D-252: correos de la solicitud con su resultado de envío.</summary>
    Task<Result<List<Dto_Solicitud_Correo>>> SolicitudCorreosAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    /// <summary>D-252: reenvío manual con el estado actual. Data = destinatarios finales.</summary>
    Task<Result<string>> SolicitudReenviarAsync(long usuarioId, long solicitudId, bool mismos, string? adicionales, bool conAdjuntos, string? token, CancellationToken ct = default);
    /// <summary>D-289: sube un archivo extra para un reenvío (pasa por la misma validación de documentos). Devuelve el id.</summary>
    Task<Result<long>> CorreoAdjuntoAgregarAsync(long usuarioId, long solicitudId, string token, string nombreArchivo, byte[] contenido, CancellationToken ct = default);
    /// <summary>D-289: archivos extra de un correo ya creado, con contenido.</summary>
    Task<Result<List<Dto_Correo_Archivo_Extra>>> CorreoAdjuntosListarAsync(long correoId, CancellationToken ct = default);
}
