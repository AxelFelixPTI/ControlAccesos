// Entrega J (D-183): documentos adjuntos. Valida el archivo en el servidor y traduce la respuesta de las rutinas (D-40).

using Application.Contracts.ControlAccesos;
using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;
using Microsoft.Extensions.Logging;
using Shared.Results;

namespace Application.Services.ControlAccesos;

public sealed class Srv_Solicitud_Adjunto : ISrv_Solicitud_Adjunto
{
    private readonly IRepo_Solicitud_Adjunto _repo;
    private readonly ISrv_Archivo _archivos;
    private readonly ILogger<Srv_Solicitud_Adjunto> _logger;

    public Srv_Solicitud_Adjunto(IRepo_Solicitud_Adjunto repo, ISrv_Archivo archivos, ILogger<Srv_Solicitud_Adjunto> logger) { _repo = repo; _archivos = archivos; _logger = logger; }

    public async Task<Result<long>> AgregarAsync(long solicitudId, string nombreArchivo, byte[] contenido, long usuarioId, CancellationToken ct = default)
    {
        var error = ValidadorAdjuntos.Validar(nombreArchivo, contenido, out var nombre, out var ext);
        if (error is not null)
            return Result<long>.Validation("Datos inválidos.", new[] { new ResultError("Archivo", error) });
        try
        {
            var tipo = ValidadorAdjuntos.TipoContenido(ext);
            var sp = await _repo.AgregarAsync(solicitudId, nombre, tipo, contenido, usuarioId, ct).ConfigureAwait(false);
            if (!sp.Ok) return Result<long>.Fail(sp.Mensaje, MapeoSp.Codigo(sp.Codigo));
            // D-288: ya está a salvo en la base; si Drive está activo se intenta pasarlo allí y, si no se puede, se avisa (queda provisional)
            var mensaje = sp.Mensaje;
            if (_archivos.DriveActivo)
            {
                var carpeta = await _archivos.CarpetaAdjuntoAsync(solicitudId, ct).ConfigureAwait(false);
                var enDrive = await _archivos.PasarADriveAsync(OrigenArchivo.Adjunto, sp.Data!, carpeta,
                    Srv_Archivo.NombreEnDrive(sp.Data!, nombre), tipo, contenido, usuarioId, ct).ConfigureAwait(false);
                if (!enDrive) mensaje = $"{mensaje} {AvisoArchivo.Provisional}";
            }
            return Result<long>.Ok(sp.Data!, mensaje);
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "ADJUNTO_AGREGAR Solicitud ID={ID} ERROR", solicitudId);
            return Result<long>.Fail("No se pudo guardar el documento.");
        }
    }

    public async Task<Result> QuitarAsync(long adjuntoId, long usuarioId, CancellationToken ct = default)
    {
        try
        {
            var sp = await _repo.QuitarAsync(adjuntoId, usuarioId, ct).ConfigureAwait(false);
            return sp.Ok ? Result.Ok(sp.Mensaje) : Result.Fail(sp.Mensaje, MapeoSp.Codigo(sp.Codigo));
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "ADJUNTO_QUITAR ID={ID} ERROR", adjuntoId);
            return Result.Fail("No se pudo retirar el documento.");
        }
    }

    public Task<Result<List<Dto_Solicitud_Adjunto>>> ListarAsync(long usuarioId, long solicitudId, CancellationToken ct = default)
        => _repo.ListarAsync(usuarioId, solicitudId, ct);

    public async Task<Result<Dto_Solicitud_Adjunto_Contenido?>> ObtenerAsync(long usuarioId, long adjuntoId, CancellationToken ct = default)
    {
        var r = await _repo.ObtenerAsync(usuarioId, adjuntoId, ct).ConfigureAwait(false);
        if (!r.Success || r.Data is null) return r;
        try { r.Data.Contenido = await _archivos.LeerAsync(r.Data.Almacen, r.Data.Drive_Archivo_Id, r.Data.Contenido, ct).ConfigureAwait(false); }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "ADJUNTO_OBTENER ID={ID}: no se pudo leer de Drive", adjuntoId);
            return Result<Dto_Solicitud_Adjunto_Contenido?>.Fail("No se pudo leer el documento desde Google Drive. Intente de nuevo en unos minutos.");
        }
        return r;
    }

    public async Task<Result<List<Dto_Correo_Adjunto>>> CorreoAsync(long usuarioId, long solicitudId, CancellationToken ct = default)
    {
        var r = await _repo.CorreoAsync(usuarioId, solicitudId, ct).ConfigureAwait(false);
        if (!r.Success || r.Data is null) return r;
        try { foreach (var d in r.Data) d.Contenido = await _archivos.LeerAsync(d.Almacen, d.Drive_Archivo_Id, d.Contenido, ct).ConfigureAwait(false); }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            // el correo no sale sin sus documentos: el procesador reintenta (MaxIntentos)
            _logger.LogError(ex, "ADJUNTO_CORREO Solicitud ID={ID}: no se pudo leer de Drive", solicitudId);
            return Result<List<Dto_Correo_Adjunto>>.Fail("No se pudieron leer los documentos desde Google Drive.");
        }
        return r;
    }
}
