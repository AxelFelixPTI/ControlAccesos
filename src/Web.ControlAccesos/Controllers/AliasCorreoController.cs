// ============================================================
// D-282: alias de correo personales (sección «Personalización»). Cada usuario ve y edita solo los suyos: la base de datos
// filtra por el usuario de la sesión (ERP_CAF_CORREO_ALIAS_*), así que no hay forma de leer ni tocar los de otro.
// Los usa quien escribe «Correos en copia» al solicitar o decidir; por eso el permiso es el mismo de esas pantallas.
// ============================================================

using Application.Contracts.ControlAccesos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Web.ControlAccesos.Seguridad;

namespace Web.ControlAccesos.Controllers;

public sealed class AliasGuardarVM
{
    public long Id { get; set; }
    public string? Nombre { get; set; }
    public string? Correos { get; set; }
}

[Authorize, ExigirPermiso("PER_CAF_SOLICITUD_PROPIA", "PER_CAF_PROVEEDOR_SOLICITAR", "PER_CAF_DESPACHO_SOLICITAR", "PER_CAF_SOLICITUD_APROBAR", "PER_CAF_SOLICITUD_VER_TODAS")]
public sealed class AliasCorreoController : Controller
{
    private readonly ISrv_Solicitud _sol;
    public AliasCorreoController(ISrv_Solicitud sol) => _sol = sol;

    [HttpGet]
    public IActionResult Index() => View();

    [HttpGet]
    public async Task<IActionResult> Listar(CancellationToken ct)
    {
        var r = await _sol.CorreoAliasListarAsync(User.UsuarioId(), ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new { success = true, data = r.Data!.Select(a => new { id = a.Id, nombre = a.Nombre, correos = a.Correos, cantidad = a.Cantidad }) });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Guardar([FromBody] AliasGuardarVM m, CancellationToken ct)
    {
        var r = await _sol.CorreoAliasGuardarAsync(User.UsuarioId(), m.Id, m.Nombre, m.Correos, ct);
        return Json(new { success = r.Success, message = r.Message });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Eliminar([FromBody] AliasGuardarVM m, CancellationToken ct)
    {
        var r = await _sol.CorreoAliasEliminarAsync(User.UsuarioId(), m.Id, ct);
        return Json(new { success = r.Success, message = r.Message });
    }
}
