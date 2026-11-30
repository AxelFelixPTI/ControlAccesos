// ============================================================
// Archivo  : IRepo_Catalogo_Licencia.cs
// Ruta     : Infrastructure.Contracts/ControlAccesos/
// Módulo   : ControlAccesos
// Hito     : 0 — Base
// Fase     : 3 — Contracts
// Entidad  : Catalogo_Licencia
// Versión  : V1.0 — 2026-10-13
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================

using Application.DTOs.ControlAccesos;
using Shared.Results;

namespace Infrastructure.Contracts.ControlAccesos;

public interface IRepo_Catalogo_Licencia
{
    Task<Result<List<Dto_Catalogo_Universal>>> ListarAsync(bool incluirEliminados = false, CancellationToken ct = default);
    Task<Result<List<Dto_Catalogo_Universal>>> ObtenerDropdownAsync(CancellationToken ct = default);

    // Roles compuestos (D-280)
    Task<Result<List<Dto_Rol>>> RolesListarAsync(CancellationToken ct = default);
    Task<Result<List<Dto_Rol_Licencia>>> RolLicenciasListarAsync(long idRol, CancellationToken ct = default);
    Task<ResultSp<long>> RolGuardarAsync(Dto_Rol_Guardar dto, long usuarioId, CancellationToken ct = default);
    Task<ResultSp> RolEliminarAsync(long idRol, long usuarioId, CancellationToken ct = default);
}
