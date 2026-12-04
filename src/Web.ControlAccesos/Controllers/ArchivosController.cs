// ============================================================
// D-288: «Archivos y Google Drive» (dentro de Administración · Catálogos). Solo la administración (misma licencia que Catálogos).
//   Resumen   : cuántos archivos hay en la base y en Drive, y si Drive está activo en esta instalación.
//   Trasladar : pasa a Drive hasta N archivos que siguen en la base (guardados antes de activar Drive o cuando Drive falló).
// Los SP vuelven a comprobar que el usuario sea administrador (ERP_CAF_FN_ARCHIVO_ADMIN).
// ============================================================

using Application.Contracts.ControlAccesos;
using Application.DTOs.ControlAccesos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Web.ControlAccesos.Seguridad;

namespace Web.ControlAccesos.Controllers;

[Authorize, ExigirPermiso(CatalogosController.Permiso)]
public sealed class ArchivosController : Controller
{
    private const int MaximoPorClic = 20;
    private readonly ISrv_Archivo _archivos;

    public ArchivosController(ISrv_Archivo archivos) => _archivos = archivos;

    [HttpGet]
    public async Task<IActionResult> Resumen(CancellationToken ct)
    {
        var r = await _archivos.ResumenAsync(User.UsuarioId(), ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new
        {
            success = true, driveActivo = _archivos.DriveActivo,
            data = r.Data!.Select(x => new { origen = x.Origen, enBd = x.En_BD, enDrive = x.En_Drive, bytesBd = x.Bytes_BD }),
        });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Trasladar(CancellationToken ct)
    {
        var r = await _archivos.TrasladarAsync(User.UsuarioId(), MaximoPorClic, ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new { success = true, message = r.Message, trasladados = r.Data!.Trasladados, fallidos = r.Data.Fallidos, errores = r.Data.Errores.Take(5) });
    }
}
