// D-288: archivos en Google Drive. Guardado después de la base (nunca se pierde un archivo), lectura desde donde esté y traslado
// de lo que quedó en la base. La regla de qué puede ver cada usuario sigue en los SP de adjuntos y documentos de ingreso (D-40).

using System.Security.Cryptography;
using Application.Contracts.ControlAccesos;
using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;
using Microsoft.Extensions.Logging;
using Shared.Results;

namespace Application.Services.ControlAccesos;

public sealed class Srv_Archivo : ISrv_Archivo
{
    private readonly IRepo_Archivo _repo;
    private readonly IAlmacenArchivos _almacen;
    private readonly ILogger<Srv_Archivo> _logger;

    public Srv_Archivo(IRepo_Archivo repo, IAlmacenArchivos almacen, ILogger<Srv_Archivo> logger) { _repo = repo; _almacen = almacen; _logger = logger; }

    public bool DriveActivo => _almacen.DriveActivo;

    /// <summary>Nombre del archivo en Drive: «345_Nombre.pdf» (id y nombre); la carpeta ya dice a qué solicitud o día pertenece.</summary>
    public static string NombreEnDrive(long id, string nombre) => $"{id}_{nombre}";

    public CarpetaDestino CarpetaDocumentoIngreso(DateTime fecha)
        => new($"{CarpetasArchivos.DocumentosIngreso}/{fecha:yyyy-MM-dd}");

    public async Task<CarpetaDestino> CarpetaAdjuntoAsync(long solicitudId, CancellationToken ct = default)
    {
        try
        {
            var r = await _repo.CarpetaSolicitudAsync(solicitudId, ct).ConfigureAwait(false);
            if (r.Success && r.Data is not null && r.Data.Codigo.Length > 0)
                return new CarpetaDestino($"{CarpetasArchivos.Adjuntos}/{r.Data.Carpeta}", r.Data.Codigo);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogWarning(ex, "ARCHIVO carpeta de la solicitud {ID}: se usa el nombre corto.", solicitudId);
        }
        var cod = "SOL-" + solicitudId.ToString("D5");   // respaldo: el archivo igual va a la carpeta de su solicitud
        return new CarpetaDestino($"{CarpetasArchivos.Adjuntos}/{cod}", cod);
    }

    public async Task<bool> PasarADriveAsync(string origen, long id, CarpetaDestino carpeta, string nombreEnDrive, string tipoContenido, byte[] contenido, long usuarioId, CancellationToken ct = default)
    {
        if (!_almacen.DriveActivo) return false;
        try
        {
            var g = await _almacen.GuardarAsync(carpeta, nombreEnDrive, tipoContenido, contenido, ct).ConfigureAwait(false);
            var sp = await _repo.MarcarDriveAsync(origen, id, g.Id, usuarioId, ct).ConfigureAwait(false);
            if (!sp.Ok)
            {
                _logger.LogWarning("ARCHIVO {Origen} ID={ID}: subió a Drive pero no se pudo marcar ({Cod}: {Msg}); queda en la base.", origen, id, sp.Codigo, sp.Mensaje);
                return false;
            }
            return true;
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogWarning(ex, "ARCHIVO {Origen} ID={ID}: Google Drive no respondió; queda guardado provisionalmente en la base.", origen, id);
            return false;
        }
    }

    public async Task<byte[]> LeerAsync(string almacen, string? driveArchivoId, byte[] contenidoBd, CancellationToken ct = default)
    {
        if (!string.Equals(almacen, "DRIVE", StringComparison.OrdinalIgnoreCase)) return contenidoBd;
        if (string.IsNullOrWhiteSpace(driveArchivoId)) throw new InvalidOperationException("El archivo está marcado en Drive pero no tiene identificador.");
        return await _almacen.LeerAsync(driveArchivoId, ct).ConfigureAwait(false);
    }

    public Task<Result<List<Dto_Archivo_Resumen>>> ResumenAsync(long usuarioId, CancellationToken ct = default)
        => _repo.ResumenAsync(usuarioId, ct);

    /// <summary>Referencia que devuelve ERP_CAF_ARCHIVO_PENDIENTES: «S&lt;id solicitud&gt;» (adjunto) o «F&lt;aaaammdd&gt;» (documento de ingreso).</summary>
    private async Task<CarpetaDestino> CarpetaDePendienteAsync(string origen, string referencia, CancellationToken ct)
    {
        if (origen == OrigenArchivo.Adjunto && referencia.Length > 1 && long.TryParse(referencia.AsSpan(1), out var sol))
            return await CarpetaAdjuntoAsync(sol, ct).ConfigureAwait(false);
        if (origen == OrigenArchivo.DocIngreso && referencia.Length == 9
            && DateTime.TryParseExact(referencia[1..], "yyyyMMdd", null, System.Globalization.DateTimeStyles.None, out var f))
            return CarpetaDocumentoIngreso(f);
        return new CarpetaDestino(origen == OrigenArchivo.Adjunto ? CarpetasArchivos.Adjuntos : CarpetasArchivos.DocumentosIngreso);
    }

    public async Task<Result<Dto_Archivo_Traslado>> TrasladarAsync(long usuarioId, int maximo, CancellationToken ct = default)
    {
        if (!_almacen.DriveActivo)
            return Result<Dto_Archivo_Traslado>.Fail("Google Drive no está activado en esta instalación (Archivos:Modo).");
        var res = new Dto_Archivo_Traslado();
        var tope = Math.Clamp(maximo, 1, 100);
        var hechos = 0;
        try
        {
            var carpetas = new Dictionary<string, CarpetaDestino>();   // una consulta por solicitud o día, no por archivo
            foreach (var origen in new[] { OrigenArchivo.Adjunto, OrigenArchivo.DocIngreso })
            {
                long desde = 0;
                while (hechos < tope)
                {
                    var lote = await _repo.PendientesAsync(usuarioId, origen, desde, Math.Min(5, tope - hechos), ct).ConfigureAwait(false);
                    if (!lote.Success) return Result<Dto_Archivo_Traslado>.Fail(lote.Message);
                    if (lote.Data is null || lote.Data.Count == 0) break;
                    foreach (var a in lote.Data)
                    {
                        desde = Math.Max(desde, a.ID);
                        hechos++;
                        var nombre = NombreEnDrive(a.ID, a.Nombre_Archivo);
                        if (a.Contenido.Length == 0 || a.Contenido.Length != a.Tamano_Bytes
                            || !string.Equals(Convert.ToHexString(SHA256.HashData(a.Contenido)), a.Hash_SHA256, StringComparison.OrdinalIgnoreCase))
                        {
                            res.Fallidos++; res.Errores.Add($"{a.Nombre_Archivo}: el contenido de la base no coincide con su huella; no se traslada.");
                            continue;
                        }
                        if (!carpetas.TryGetValue(origen + a.Referencia, out var carpeta))
                            carpetas[origen + a.Referencia] = carpeta = await CarpetaDePendienteAsync(origen, a.Referencia, ct).ConfigureAwait(false);
                        if (await PasarADriveAsync(origen, a.ID, carpeta, nombre, a.Tipo_Contenido, a.Contenido, usuarioId, ct).ConfigureAwait(false)) res.Trasladados++;
                        else { res.Fallidos++; res.Errores.Add($"{a.Nombre_Archivo}: Drive no respondió o rechazó el archivo."); }
                    }
                }
            }
            return Result<Dto_Archivo_Traslado>.Ok(res, res.Fallidos == 0 ? "Traslado terminado." : "Traslado terminado con archivos que no se pudieron pasar.");
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _logger.LogError(ex, "ARCHIVO_TRASLADAR ERROR");
            return Result<Dto_Archivo_Traslado>.Fail("No se pudo completar el traslado a Drive.");
        }
    }
}
