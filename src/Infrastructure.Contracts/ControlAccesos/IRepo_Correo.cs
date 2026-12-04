// ============================================================
// Archivo  : IRepo_Correo.cs
// Ruta     : Infrastructure.Contracts/
// Módulo   : ControlAccesos
// Hito     : 4 — Incidencias, correos y reporte
// Fase     : 3 — Contracts
// Entidad  : Correo
// Versión  : V1.0 — 2026-10-18
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================

using Application.DTOs.ControlAccesos;
using Shared.Results;

namespace Infrastructure.Contracts.ControlAccesos;

public interface IRepo_Correo
{
    Task<Result<List<Dto_Correo_Pendiente>>> PendientesListarAsync(long usuarioId, int? maximo = null, int? retenerSegundos = null, bool soloReenvios = false, CancellationToken ct = default);
    Task<Result<List<Dto_Correo_Lista>>> ListarAsync(long usuarioId, Dto_Filtro_Correos f, CancellationToken ct = default);
    Task<ResultSp> EncolarAsync(string tipo, long? solicitudId, string destinatarios, string? copia, string asunto, string cuerpo, long usuarioId, CancellationToken ct = default);
    Task<ResultSp> MarcarEnviadoAsync(long correoId, long usuarioId, CancellationToken ct = default);
    Task<ResultSp<string>> MarcarErrorAsync(long correoId, string? error, int maxIntentos, long usuarioId, CancellationToken ct = default);
    Task<Result<Dto_Correo_Solicitud>> SolicitudDatosAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    Task<Result<List<Dto_Correo_Solicitud_Persona>>> SolicitudPersonasAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    Task<ResultSp> ReencolarAsync(long correoId, long sedeId, long usuarioId, CancellationToken ct = default);
    /// <summary>D-252: correos de una solicitud con su resultado (quien puede ver la solicitud).</summary>
    Task<Result<List<Dto_Solicitud_Correo>>> SolicitudCorreosListarAsync(long usuarioId, long solicitudId, CancellationToken ct = default);
    /// <summary>D-252: reenvío manual con el estado actual. Devuelve la lista final de destinatarios.</summary>
    Task<ResultSp<string>> SolicitudCorreoReenviarAsync(long usuarioId, long solicitudId, bool mismos, string? adicionales, bool conAdjuntos, string? token, CancellationToken ct = default);
    /// <summary>D-289: sube un archivo extra para un reenvío (atado al token hasta que se crea el correo).</summary>
    Task<ResultSp<long>> CorreoAdjuntoAgregarAsync(long usuarioId, long solicitudId, string token, string nombreArchivo, string tipoContenido, byte[] contenido, CancellationToken ct = default);
    /// <summary>D-289: archivos extra de un correo, con contenido (solo el sistema).</summary>
    Task<Result<List<Dto_Correo_Archivo_Extra>>> CorreoAdjuntosListarAsync(long correoId, CancellationToken ct = default);
}
