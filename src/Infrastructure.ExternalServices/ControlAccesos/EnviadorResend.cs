// ============================================================
// D-285: envío real por la API HTTP de Resend (https://api.resend.com/emails, puerto 443).
// Existe porque Render (plan gratuito) bloquea los puertos SMTP 25/465/587: por HTTPS sí sale.
// Usa lo mismo que EnviadorSmtp: remitente visible y Reply-To de CabecerasCorreo, adjuntos reales, texto + HTML.
// Hilo: In-Reply-To y References viajan como cabeceras. El Message-ID propio solo se envía si Correo:ResendMessageId = true
// (por defecto no: Resend asigna el suyo; sin eso, algunos clientes no agrupan los avisos en un hilo).
// Lanza excepción si Resend no acepta el correo: el procesador la convierte en reintento (MaxIntentos).
// ============================================================

using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;

namespace Infrastructure.ExternalServices.ControlAccesos;

public sealed class EnviadorResend : IEnviadorCorreo
{
    private const string Url = "https://api.resend.com/emails";
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(40) };
    private readonly OpcionesCorreo _op;

    public EnviadorResend(IOptions<OpcionesCorreo> op) => _op = op.Value;

    public async Task EnviarAsync(MensajeCorreo m, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(_op.ResendApiKey) || string.IsNullOrWhiteSpace(_op.Remitente))
            throw new InvalidOperationException("Correo:ResendApiKey y Correo:Remitente son obligatorios en modo Resend.");
        if (m.Para.Count == 0) throw new InvalidOperationException("El correo no tiene destinatarios.");

        var cab = CabecerasCorreo.Armar(m, _op.NombreRemitente);
        var nombre = cab.NombreRemitente.Replace("\"", "'").Replace("<", "(").Replace(">", ")");
        var cabeceras = new Dictionary<string, string> { ["Thread-Topic"] = cab.ThreadTopic, ["Auto-Submitted"] = "auto-generated" };
        if (cab.InReplyTo is not null)
        {
            cabeceras["In-Reply-To"] = "<" + cab.InReplyTo + ">";
            cabeceras["References"] = string.Join(" ", cab.References.Select(r => "<" + r + ">"));
        }
        if (_op.ResendMessageId) cabeceras["Message-ID"] = "<" + m.MessageId.Trim('<', '>') + ">";

        var cuerpo = new Dictionary<string, object?>
        {
            ["from"] = $"{nombre} <{_op.Remitente.Trim()}>",
            ["to"] = m.Para,
            ["subject"] = m.Asunto,
            ["html"] = m.Html,
            ["text"] = m.Texto,
            ["headers"] = cabeceras
        };
        if (m.Cc.Count > 0) cuerpo["cc"] = m.Cc;
        if (!string.IsNullOrWhiteSpace(cab.ResponderA)) cuerpo["reply_to"] = new[] { cab.ResponderA!.Trim() };
        if (m.Adjuntos is { Count: > 0 })
            cuerpo["attachments"] = m.Adjuntos.Select(a => new { filename = a.Nombre, content = Convert.ToBase64String(a.Contenido) }).ToArray();

        using var req = new HttpRequestMessage(HttpMethod.Post, Url)
        {
            Content = new StringContent(JsonSerializer.Serialize(cuerpo), Encoding.UTF8, "application/json")
        };
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _op.ResendApiKey.Trim());
        // Un mismo correo reintentado no se duplica: la clave de idempotencia es su Message-ID
        req.Headers.TryAddWithoutValidation("Idempotency-Key", m.MessageId.Trim('<', '>'));

        using var resp = await Http.SendAsync(req, ct).ConfigureAwait(false);
        if (!resp.IsSuccessStatusCode)
        {
            var texto = await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
            throw new InvalidOperationException($"Resend rechazó el correo ({(int)resp.StatusCode}): {Recorte(texto)}");
        }
    }

    private static string Recorte(string t) => t.Length <= 400 ? t : t[..400] + "…";
}
