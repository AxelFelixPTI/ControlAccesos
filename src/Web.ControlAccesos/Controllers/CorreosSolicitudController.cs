// ============================================================
// Entrega 2C-3b (D-252): correos de una solicitud y reenvío manual.
// Sin permiso fijo de pantalla: lo usan el solicitante (Detalle) y el Coordinador (Revisar). Quién puede ver o reenviar lo decide
// la base de datos con la misma regla de visibilidad de la solicitud (ERP_CAF_FN_SOLICITUD_VISIBLE): quien no puede ver la
// solicitud recibe lista vacía o 404, sin saber si existe. El reenvío no edita nada: encola un aviso con el estado actual.
// ============================================================

using Application.Contracts.ControlAccesos;
using Application.Services.ControlAccesos;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Shared.Results;
using Web.ControlAccesos.Seguridad;

namespace Web.ControlAccesos.Controllers;

[Authorize]
public sealed class CorreosSolicitudController : Controller
{
    private readonly ISrv_Correo _correos;
    private readonly ISrv_Solicitud _sol;

    public CorreosSolicitudController(ISrv_Correo correos, ISrv_Solicitud sol) { _correos = correos; _sol = sol; }

    /// <summary>Sugerencias para «Correos adicionales» (las mismas de «Correos en copia»): solo para quienes ya las usan al solicitar o decidir.</summary>
    [HttpGet, ExigirPermiso("PER_CAF_SOLICITUD_PROPIA", "PER_CAF_PROVEEDOR_SOLICITAR", "PER_CAF_DESPACHO_SOLICITAR", "PER_CAF_SOLICITUD_APROBAR", "PER_CAF_SOLICITUD_VER_TODAS")]
    public async Task<IActionResult> Sugerir(string? q, CancellationToken ct)
    {
        var r = await _sol.CorreosSugerirAsync(q, ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new { success = true, data = r.Data!.Select(c => new { correo = c.Correo, nombre = c.Nombre, origen = c.Origen }) });
    }

    [HttpGet]
    public async Task<IActionResult> Listar(long solicitudId, CancellationToken ct)
    {
        var r = await _correos.SolicitudCorreosAsync(User.UsuarioId(), solicitudId, ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new
        {
            success = true,
            data = r.Data!.Select(c => new
            {
                id = c.ID_Correo_Pendiente, tipo = c.Tipo, destinatarios = c.Destinatarios, copia = c.Copia, asunto = c.Asunto,
                estado = c.Estado, intentos = c.Intentos, error = c.Ultimo_Error, creado = c.CreateDate.ToString("yyyy-MM-dd HH:mm"),
                enviado = c.Fecha_Envio?.ToString("yyyy-MM-dd HH:mm"), esReenvio = c.Es_Reenvio, enviadoPor = c.Enviado_Por,
            }),
        });
    }

    /// <summary>D-289: sube un archivo extra para un reenvío (queda atado al token hasta que se confirma el reenvío). Una petición por archivo.</summary>
    [HttpPost, ValidateAntiForgeryToken, RequestSizeLimit(7 * 1024 * 1024)]
    public async Task<IActionResult> AdjuntarReenvio(long solicitudId, string? token, IFormFile? archivo, CancellationToken ct)
    {
        if (archivo is null || archivo.Length == 0) return Json(new { success = false, message = "Seleccione un archivo." });
        if (archivo.Length > ValidadorAdjuntos.MaxBytes)
            return Json(new { success = false, message = $"«{ValidadorAdjuntos.LimpiarNombre(archivo.FileName)}» supera el máximo de {ValidadorAdjuntos.MaxBytes / (1024 * 1024)} MB." });
        byte[] bytes;
        await using (var ms = new MemoryStream((int)archivo.Length)) { await archivo.CopyToAsync(ms, ct); bytes = ms.ToArray(); }
        var r = await _correos.CorreoAdjuntoAgregarAsync(User.UsuarioId(), solicitudId, token ?? string.Empty, archivo.FileName, bytes, ct);
        if (!r.Success) return Json(new { success = false, message = r.Message, errors = r.Errors.Select(e => new { field = e.Field, message = e.Message }) });
        return Json(new { success = true, message = r.Message });
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Reenviar([FromBody] ReenviarCorreoVM m, CancellationToken ct)
    {
        var r = await _correos.SolicitudReenviarAsync(User.UsuarioId(), m.SolicitudId, m.Mismos, m.Adicionales, m.ConAdjuntos, m.Token, ct);
        if (!r.Success) return Json(new { success = false, message = r.Message });
        return Json(new { success = true, message = r.Message, destinatarios = r.Data });
    }
}

public sealed class ReenviarCorreoVM
{
    public long SolicitudId { get; set; }
    /// <summary>true = a los mismos destinatarios; false = solo a los correos adicionales.</summary>
    public bool Mismos { get; set; } = true;
    public string? Adicionales { get; set; }
    /// <summary>true = el reenvío lleva los documentos de la solicitud como adjuntos (D-289).</summary>
    public bool ConAdjuntos { get; set; }
    /// <summary>Identificador de los archivos extra subidos antes con AdjuntarReenvio (vacío = ninguno).</summary>
    public string? Token { get; set; }
}
