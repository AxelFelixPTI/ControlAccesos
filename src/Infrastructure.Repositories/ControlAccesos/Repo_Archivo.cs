// ============================================================
// D-288. SP: ERP_CAF_ARCHIVO_<MARCAR_DRIVE|PENDIENTES|RESUMEN>
// Conexión : ConexionesCaf.Modulo
// ============================================================

using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;
using Infrastructure.Persistence;
using Microsoft.Extensions.Logging;
using Shared.Results;

namespace Infrastructure.Repositories.ControlAccesos;

public sealed class Repo_Archivo : RepoHelpers, IRepo_Archivo
{
    private readonly EjecutorSp _exec;
    private readonly ILogger<Repo_Archivo> _log;
    private const string Conn = ConexionesCaf.Modulo;

    public Repo_Archivo(EjecutorSp exec, ILogger<Repo_Archivo> log) { _exec = exec; _log = log; }

    public Task<ResultSp> MarcarDriveAsync(string origen, long id, string driveArchivoId, long usuarioId, CancellationToken ct = default)
        => _exec.EjecutarEscrituraAsync(
            clave: Conn, procedimiento: "ERP_CAF_ARCHIVO_MARCAR_DRIVE",
            bind: p =>
            {
                AddStrReq(p, "HV_Origen", origen);
                AddLongReq(p, "HV_ID", id);
                AddStrReq(p, "HV_Drive_Archivo_Id", driveArchivoId);
                AddLongReq(p, "HV_UsuarioID", usuarioId);
            },
            ct: ct);

    public async Task<Result<List<Dto_Archivo_Pendiente>>> PendientesAsync(long usuarioId, string origen, long desdeId, int limite, CancellationToken ct = default)
    {
        try
        {
            var lista = await _exec.EjecutarLecturaAsync(Conn, "ERP_CAF_ARCHIVO_PENDIENTES",
                p => { AddLongReq(p, "HV_UsuarioID", usuarioId); AddStrReq(p, "HV_Origen", origen); AddLongReq(p, "HV_Desde_ID", desdeId); AddInt(p, "HV_Limite", limite); },
                rd => new Dto_Archivo_Pendiente
                {
                    ID = RdLong(rd, "ID"), Nombre_Archivo = RdStr(rd, "Nombre_Archivo"), Extension = RdStr(rd, "Extension"),
                    Tipo_Contenido = RdStr(rd, "Tipo_Contenido"), Tamano_Bytes = RdLong(rd, "Tamano_Bytes"), Hash_SHA256 = RdStr(rd, "Hash_SHA256"),
                    Contenido = RdBytes(rd, "Contenido"), Referencia = RdStr(rd, "Referencia"),
                }, ct);
            return Result<List<Dto_Archivo_Pendiente>>.Ok(lista);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _log.LogError(ex, "ARCHIVO_PENDIENTES ERROR");
            return Result<List<Dto_Archivo_Pendiente>>.Fail("No se pudieron leer los archivos pendientes.");
        }
    }

    public async Task<Result<Dto_Archivo_Carpeta?>> CarpetaSolicitudAsync(long solicitudId, CancellationToken ct = default)
    {
        try
        {
            var lista = await _exec.EjecutarLecturaAsync(Conn, "ERP_CAF_ARCHIVO_CARPETA_SOLICITUD",
                p => AddLongReq(p, "HV_ID_Solicitud", solicitudId),
                rd => new Dto_Archivo_Carpeta { Codigo = RdStr(rd, "Codigo"), Carpeta = RdStr(rd, "Carpeta") }, ct);
            return Result<Dto_Archivo_Carpeta?>.Ok(lista.FirstOrDefault());
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _log.LogError(ex, "ARCHIVO_CARPETA_SOLICITUD ID={ID} ERROR", solicitudId);
            return Result<Dto_Archivo_Carpeta?>.Fail("No se pudo leer el nombre de la carpeta.");
        }
    }

    public async Task<Result<List<Dto_Archivo_Resumen>>> ResumenAsync(long usuarioId, CancellationToken ct = default)
    {
        try
        {
            var lista = await _exec.EjecutarLecturaAsync(Conn, "ERP_CAF_ARCHIVO_RESUMEN",
                p => AddLongReq(p, "HV_UsuarioID", usuarioId),
                rd => new Dto_Archivo_Resumen
                {
                    Origen = RdStr(rd, "Origen"), En_BD = RdInt(rd, "En_BD"), En_Drive = RdInt(rd, "En_Drive"), Bytes_BD = RdLong(rd, "Bytes_BD"),
                }, ct);
            return Result<List<Dto_Archivo_Resumen>>.Ok(lista);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            _log.LogError(ex, "ARCHIVO_RESUMEN ERROR");
            return Result<List<Dto_Archivo_Resumen>>.Fail("No se pudo leer el resumen de archivos.");
        }
    }
}
