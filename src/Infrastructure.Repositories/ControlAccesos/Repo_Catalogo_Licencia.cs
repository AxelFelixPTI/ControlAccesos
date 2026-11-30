// ============================================================
// Archivo  : Repo_Catalogo_Licencia.cs
// Ruta     : Infrastructure.Repositories/ControlAccesos/
// Módulo   : ControlAccesos
// Hito     : 0 — Base
// Fase     : 4 — Repository
// Entidad  : Catalogo_Licencia
// Versión  : V1.0 — 2026-10-13
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================
// SP base  : ERP_CATALOGO_LICENCIA_<ACCION>
// Conexión : ConexionesCaf.Gobierno  (schema CAF_GOVERNANCE)
// Las firmas de bind salen de las firmas reales de las rutinas (gen_capas_catalogos.py).
// ============================================================

using System.Data.Common;
using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;
using Infrastructure.Persistence;
using Shared.Results;

namespace Infrastructure.Repositories.ControlAccesos;

public sealed class Repo_Catalogo_Licencia : RepoHelpers, IRepo_Catalogo_Licencia
{
    private readonly EjecutorSp _exec;
    private const string Conn = ConexionesCaf.Gobierno;

    public Repo_Catalogo_Licencia(EjecutorSp exec) => _exec = exec;

    // ── LISTAR ────────────────────────────────────────────────────
    public async Task<Result<List<Dto_Catalogo_Universal>>> ListarAsync(
        bool incluirEliminados = false, CancellationToken ct = default)
    {
        try
        {
            var lista = await _exec.EjecutarLecturaAsync(
                clave: Conn,
                funcion: "ERP_CATALOGO_LICENCIA_LISTAR",
                bind: p =>
                {
                    AddChar1(p, "HV_Incluir_Eliminados", incluirEliminados ? "Y" : "N");
                },
                map: MapLista,
                ct: ct);
            return Result<List<Dto_Catalogo_Universal>>.Ok(lista);
        }
        catch (Exception ex)
        {
            return Result<List<Dto_Catalogo_Universal>>.Fail(ex.InnerException?.Message ?? ex.Message);
        }
    }

    // ── DROPDOWN (solo activos) ───────────────────────────────────
    public async Task<Result<List<Dto_Catalogo_Universal>>> ObtenerDropdownAsync(CancellationToken ct = default)
    {
        try
        {
            var lista = await _exec.EjecutarLecturaAsync(
                clave: Conn,
                funcion: "ERP_CATALOGO_LICENCIA_DROPDOWN",
                bind: p =>
                {
                    // sin parámetros
                },
                map: MapDropdown,
                ct: ct);
            return Result<List<Dto_Catalogo_Universal>>.Ok(lista);
        }
        catch (Exception ex)
        {
            return Result<List<Dto_Catalogo_Universal>>.Fail(ex.InnerException?.Message ?? ex.Message);
        }
    }

    // ── Roles compuestos (D-280) ──────────────────────────────────
    public async Task<Result<List<Dto_Rol>>> RolesListarAsync(CancellationToken ct = default)
    {
        try
        {
            var l = await _exec.EjecutarLecturaAsync(clave: Conn, funcion: "ERP_CATALOGO_ROL_LISTAR", bind: p => { }, map: rd => new Dto_Rol
            {
                ID_Catalogo_Rol = RdLong(rd, "ID_Catalogo_Rol"), Codigo = RdStr(rd, "Codigo"), Nombre = RdStr(rd, "Nombre"), Descripcion = RdStrN(rd, "Descripcion"),
                Activo = RdStr(rd, "Activo"), Licencias = RdStr(rd, "Licencias"), NLicencias = RdLong(rd, "NLicencias"), NUsuarios = RdLong(rd, "NUsuarios"),
            }, ct: ct);
            return Result<List<Dto_Rol>>.Ok(l);
        }
        catch (Exception ex) { return Result<List<Dto_Rol>>.Fail(ex.InnerException?.Message ?? ex.Message); }
    }

    public async Task<Result<List<Dto_Rol_Licencia>>> RolLicenciasListarAsync(long idRol, CancellationToken ct = default)
    {
        try
        {
            var l = await _exec.EjecutarLecturaAsync(clave: Conn, funcion: "ERP_CATALOGO_ROL_LICENCIAS_LISTAR", bind: p => AddLongReq(p, "HV_ID_Catalogo_Rol", idRol), map: rd => new Dto_Rol_Licencia
            {
                ID_Catalogo_Licencia = RdLong(rd, "ID_Catalogo_Licencia"), Codigo = RdStr(rd, "Codigo"), Descripcion = RdStr(rd, "Descripcion"),
                Modulo = RdStr(rd, "Modulo"), Incluida = RdStr(rd, "Incluida") == "Y",
            }, ct: ct);
            return Result<List<Dto_Rol_Licencia>>.Ok(l);
        }
        catch (Exception ex) { return Result<List<Dto_Rol_Licencia>>.Fail(ex.InnerException?.Message ?? ex.Message); }
    }

    public async Task<ResultSp<long>> RolGuardarAsync(Dto_Rol_Guardar dto, long usuarioId, CancellationToken ct = default)
    {
        return await _exec.EjecutarEscrituraConIdAsync(
            clave: Conn,
            procedimiento: "ERP_CATALOGO_ROL_GUARDAR",
            columnaId: "HV_ID_Result",
            bind: p =>
            {
                AddLongReq(p, "HV_ID_Catalogo_Rol", dto.ID_Catalogo_Rol);
                AddStrReq(p, "HV_Nombre", dto.Nombre);
                AddStr(p, "HV_Descripcion", dto.Descripcion);
                AddChar1(p, "HV_Activo", dto.Activo ? "Y" : "N");
                AddStrReq(p, "HV_IDs_Licencia", string.Join(",", dto.Licencias.Distinct()));
                AddLongReq(p, "HV_UsuarioID", usuarioId);
            },
            ct: ct);
    }

    public async Task<ResultSp> RolEliminarAsync(long idRol, long usuarioId, CancellationToken ct = default)
    {
        return await _exec.EjecutarEscrituraAsync(
            clave: Conn,
            procedimiento: "ERP_CATALOGO_ROL_ELIMINAR",
            bind: p =>
            {
                AddLongReq(p, "HV_ID_Catalogo_Rol", idRol);
                AddLongReq(p, "HV_UsuarioID", usuarioId);
            },
            ct: ct);
    }

    // ══════════════════════════════════════════════════════════════
    // MAPPERS (columnas = las que devuelve cada rutina)
    // ══════════════════════════════════════════════════════════════

    private static Dto_Catalogo_Universal MapLista(DbDataReader rd) => new()
    {
        ID_Catalogo      = RdLong(rd, "ID_Catalogo"),
        Codigo           = RdStr(rd, "Codigo"),
        Descripcion      = RdStr(rd, "Descripcion"),
        Tipo_Entidad     = RdStrN(rd, "Tipo_Entidad"),
        Orden            = RdLong(rd, "Orden"),
        Activo           = RdStrN(rd, "Activo"),
        Eliminado        = RdStrN(rd, "Eliminado"),
        UsuarioID_Create = RdLongN(rd, "UsuarioID_Create"),
        Nombre_Usuario   = RdStrN(rd, "Nombre_Usuario"),
        UsuarioID_Update = RdLongN(rd, "UsuarioID_Update"),
        CreateDate       = RdDtN(rd, "CreateDate"),
        UpdateDate       = RdDtN(rd, "UpdateDate"),
    };

    private static Dto_Catalogo_Universal MapDropdown(DbDataReader rd) => new()
    {
        ID_Catalogo = RdLong(rd, "ID_Catalogo"),
        Codigo      = RdStr(rd, "Codigo"),
        Descripcion = RdStr(rd, "Descripcion"),
    };
}
