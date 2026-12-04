// ============================================================
// D-288: almacén en Google Drive por su API REST (https://www.googleapis.com/drive/v3), sin paquetes NuGet (como EnviadorResend).
// Autenticación: OAuth 2.0 con token de renovación (refresh token). Alcance «drive.file»: la aplicación solo ve lo que ella misma crea,
// por eso crea sola su carpeta raíz (Archivos:Drive:CarpetaRaiz) y dentro una carpeta por tipo de archivo (CarpetasArchivos) y, dentro, una subcarpeta por solicitud o por día (D-288b).
// Es un singleton: guarda el token de acceso (dura ~1 hora) y los ids de carpetas para no pedirlos en cada archivo.
// Después de subir verifica el tamaño y la huella SHA-256 que informa Drive; si no coinciden, borra lo subido y lanza excepción.
// Toda falla lanza excepción: el servicio de archivos la convierte en «guardado provisional en la base» (nunca se pierde un archivo).
// Los secretos nunca se escriben en logs ni en mensajes de error.
// ============================================================

using System.Net;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;
using Microsoft.Extensions.Options;

namespace Infrastructure.ExternalServices.ControlAccesos;

public sealed class AlmacenGoogleDrive : IAlmacenArchivos
{
    private const string UrlToken = "https://oauth2.googleapis.com/token";
    private const string UrlApi = "https://www.googleapis.com/drive/v3/files";
    private const string UrlSubida = "https://www.googleapis.com/upload/drive/v3/files";
    private const string TipoCarpeta = "application/vnd.google-apps.folder";

    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(60) };
    private readonly OpcionesDrive _op;
    private readonly SemaphoreSlim _candado = new(1, 1);          // carpetas
    private readonly SemaphoreSlim _candadoToken = new(1, 1);     // token (aparte: pedir carpetas necesita el token y no puede esperar el mismo candado)
    private readonly Dictionary<string, string> _carpetas = new();
    private string? _token;
    private DateTime _tokenVence = DateTime.MinValue;

    public AlmacenGoogleDrive(IOptions<OpcionesArchivos> op) => _op = op.Value.Drive;

    public bool DriveActivo => true;

    public async Task<ArchivoGuardado> GuardarAsync(CarpetaDestino carpeta, string nombre, string tipoContenido, byte[] contenido, CancellationToken ct = default)
    {
        string subido;
        try { subido = await SubirAsync(carpeta, nombre, tipoContenido, contenido, ct).ConfigureAwait(false); }
        catch (DriveNoEncontrado)
        {
            // La carpeta que teníamos en memoria ya no existe (alguien la borró en Drive): se vuelve a buscar o crear y se reintenta una vez
            await _candado.WaitAsync(ct).ConfigureAwait(false);
            try { _carpetas.Clear(); _nombres.Clear(); } finally { _candado.Release(); }
            subido = await SubirAsync(carpeta, nombre, tipoContenido, contenido, ct).ConfigureAwait(false);
        }

        using var doc = JsonDocument.Parse(subido);
        var r = doc.RootElement;
        var id = r.GetProperty("id").GetString() ?? throw new InvalidOperationException("Drive no devolvió el identificador del archivo.");
        long tam = r.TryGetProperty("size", out var s) && long.TryParse(s.GetString(), out var t) ? t : -1;
        var sha = r.TryGetProperty("sha256Checksum", out var h) ? h.GetString() : null;
        var local = Convert.ToHexString(SHA256.HashData(contenido));
        if (tam != contenido.Length || (sha is not null && !string.Equals(sha, local, StringComparison.OrdinalIgnoreCase)))
        {
            try { await BorrarAsync(id, ct).ConfigureAwait(false); } catch { /* mejor esfuerzo */ }
            throw new InvalidOperationException("Drive guardó el archivo pero el tamaño o la huella no coinciden; se descartó la copia.");
        }
        return new ArchivoGuardado(id, tam, sha);
    }

    public async Task<byte[]> LeerAsync(string archivoId, CancellationToken ct = default)
    {
        if (string.IsNullOrWhiteSpace(archivoId)) throw new ArgumentException("Falta el identificador del archivo en Drive.", nameof(archivoId));
        using var resp = await EnviarAsync(() => new HttpRequestMessage(HttpMethod.Get, $"{UrlApi}/{Uri.EscapeDataString(archivoId)}?alt=media"), ct).ConfigureAwait(false);
        await VerificarAsync(resp, "leer el archivo", ct).ConfigureAwait(false);
        return await resp.Content.ReadAsByteArrayAsync(ct).ConfigureAwait(false);
    }

    // ── subida ──────────────────────────────────────────────────
    private async Task<string> SubirAsync(CarpetaDestino carpeta, string nombre, string tipoContenido, byte[] contenido, CancellationToken ct)
    {
        var padre = await CarpetaAsync(carpeta, ct).ConfigureAwait(false);
        using var resp = await EnviarAsync(() =>
        {
            var meta = JsonSerializer.Serialize(new { name = nombre, parents = new[] { padre } });
            var multi = new MultipartContent("related", "caf_" + Guid.NewGuid().ToString("N"));
            multi.Add(new StringContent(meta, Encoding.UTF8, "application/json"));
            var parte = new ByteArrayContent(contenido);
            parte.Headers.ContentType = new MediaTypeHeaderValue(string.IsNullOrWhiteSpace(tipoContenido) ? "application/octet-stream" : tipoContenido);
            multi.Add(parte);
            return new HttpRequestMessage(HttpMethod.Post, $"{UrlSubida}?uploadType=multipart&fields=id,size,sha256Checksum") { Content = multi };
        }, ct).ConfigureAwait(false);
        await VerificarAsync(resp, "subir el archivo", ct).ConfigureAwait(false);
        return await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
    }

    private async Task BorrarAsync(string id, CancellationToken ct)
    {
        using var resp = await EnviarAsync(() => new HttpRequestMessage(HttpMethod.Delete, $"{UrlApi}/{Uri.EscapeDataString(id)}"), ct).ConfigureAwait(false);
        await VerificarAsync(resp, "borrar la copia", ct).ConfigureAwait(false);
    }

    // ── carpetas: <raíz>/<carpeta> ──────────────────────────────
    // La ruta son carpetas separadas por «/»; las intermedias se buscan por nombre. La última, si trae clave (D-288b: «SOL-00512»), se busca
    // por esa clave (propiedad de la carpeta) y se renombra si el nombre cambió; así «ya existe la carpeta» no depende de la fecha ni de la empresa.
    private async Task<string> CarpetaAsync(CarpetaDestino destino, CancellationToken ct)
    {
        var raizNombre = string.IsNullOrWhiteSpace(_op.CarpetaRaiz) ? "ControlAccesos" : _op.CarpetaRaiz.Trim();
        var partes = destino.Ruta.Split('/', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
        await _candado.WaitAsync(ct).ConfigureAwait(false);
        try
        {
            if (!_carpetas.TryGetValue(raizNombre, out var actual))
                _carpetas[raizNombre] = actual = await BuscarOCrearCarpetaAsync(raizNombre, "root", null, ct).ConfigureAwait(false);
            var camino = raizNombre;
            for (var i = 0; i < partes.Length; i++)
            {
                var ultima = i == partes.Length - 1;
                var clave = ultima ? destino.Clave : null;
                camino += "/" + (clave is null ? partes[i] : "#" + clave);
                if (_carpetas.TryGetValue(camino, out var id))
                {
                    if (clave is not null && _nombres.TryGetValue(camino, out var n) && n != partes[i])
                    { await RenombrarAsync(id, partes[i], ct).ConfigureAwait(false); _nombres[camino] = partes[i]; }
                    actual = id;
                    continue;
                }
                actual = await BuscarOCrearCarpetaAsync(partes[i], actual, clave, ct).ConfigureAwait(false);
                _carpetas[camino] = actual;
                if (clave is not null) _nombres[camino] = partes[i];
            }
            return actual;
        }
        finally { _candado.Release(); }
    }

    private readonly Dictionary<string, string> _nombres = new();   // nombre actual de las carpetas con clave

    private async Task RenombrarAsync(string id, string nombre, CancellationToken ct)
    {
        using var resp = await EnviarAsync(() => new HttpRequestMessage(HttpMethod.Patch, $"{UrlApi}/{Uri.EscapeDataString(id)}?fields=id")
        {
            Content = new StringContent(JsonSerializer.Serialize(new { name = nombre }), Encoding.UTF8, "application/json")
        }, ct).ConfigureAwait(false);
        await VerificarAsync(resp, "renombrar la carpeta", ct).ConfigureAwait(false);
    }

    private static string Lit(string t) => t.Replace("\\", "\\\\").Replace("'", "\\'");

    private async Task<string> BuscarOCrearCarpetaAsync(string nombre, string padre, string? clave, CancellationToken ct)
    {
        // Con clave se busca por la propiedad (y se renombra si hace falta); sin clave, por el nombre exacto
        var q = clave is null
            ? $"mimeType='{TipoCarpeta}' and name='{Lit(nombre)}' and '{padre}' in parents and trashed=false"
            : $"mimeType='{TipoCarpeta}' and appProperties has {{ key='caf_clave' and value='{Lit(clave)}' }} and '{padre}' in parents and trashed=false";
        using (var resp = await EnviarAsync(() => new HttpRequestMessage(HttpMethod.Get, $"{UrlApi}?q={Uri.EscapeDataString(q)}&fields=files(id,name)&pageSize=1&spaces=drive"), ct).ConfigureAwait(false))
        {
            await VerificarAsync(resp, "buscar la carpeta", ct).ConfigureAwait(false);
            using var doc = JsonDocument.Parse(await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false));
            if (doc.RootElement.TryGetProperty("files", out var fs) && fs.GetArrayLength() > 0)
            {
                var id = fs[0].GetProperty("id").GetString()!;
                var actual = fs[0].TryGetProperty("name", out var nm) ? nm.GetString() : null;
                if (clave is not null && actual != nombre) await RenombrarAsync(id, nombre, ct).ConfigureAwait(false);   // otra fecha o empresa
                return id;
            }
        }
        object meta = clave is null
            ? new { name = nombre, mimeType = TipoCarpeta, parents = new[] { padre } }
            : new { name = nombre, mimeType = TipoCarpeta, parents = new[] { padre }, appProperties = new Dictionary<string, string> { ["caf_clave"] = clave } };
        using var crear = await EnviarAsync(() => new HttpRequestMessage(HttpMethod.Post, $"{UrlApi}?fields=id")
        {
            Content = new StringContent(JsonSerializer.Serialize(meta), Encoding.UTF8, "application/json")
        }, ct).ConfigureAwait(false);
        await VerificarAsync(crear, "crear la carpeta", ct).ConfigureAwait(false);
        using var d2 = JsonDocument.Parse(await crear.Content.ReadAsStringAsync(ct).ConfigureAwait(false));
        return d2.RootElement.GetProperty("id").GetString()!;
    }

    // ── HTTP con token (si Google responde 401, se renueva el token y se reintenta una vez) ──
    private async Task<HttpResponseMessage> EnviarAsync(Func<HttpRequestMessage> crear, CancellationToken ct)
    {
        for (var intento = 0; ; intento++)
        {
            var token = await TokenAsync(intento > 0, ct).ConfigureAwait(false);
            using var req = crear();
            req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
            var resp = await Http.SendAsync(req, HttpCompletionOption.ResponseContentRead, ct).ConfigureAwait(false);
            if (resp.StatusCode == HttpStatusCode.Unauthorized && intento == 0) { resp.Dispose(); continue; }
            return resp;
        }
    }

    private async Task<string> TokenAsync(bool renovar, CancellationToken ct)
    {
        if (!renovar && _token is not null && DateTime.UtcNow < _tokenVence) return _token;
        if (string.IsNullOrWhiteSpace(_op.ClientId) || string.IsNullOrWhiteSpace(_op.ClientSecret) || string.IsNullOrWhiteSpace(_op.RefreshToken))
            throw new InvalidOperationException("Faltan Archivos:Drive:ClientId, ClientSecret o RefreshToken (variables de entorno Archivos__Drive__...).");
        await _candadoToken.WaitAsync(ct).ConfigureAwait(false);
        try
        {
            if (!renovar && _token is not null && DateTime.UtcNow < _tokenVence) return _token;
            using var req = new HttpRequestMessage(HttpMethod.Post, UrlToken)
            {
                Content = new FormUrlEncodedContent(new Dictionary<string, string>
                {
                    ["client_id"] = _op.ClientId.Trim(), ["client_secret"] = _op.ClientSecret.Trim(),
                    ["refresh_token"] = _op.RefreshToken.Trim(), ["grant_type"] = "refresh_token"
                })
            };
            using var resp = await Http.SendAsync(req, ct).ConfigureAwait(false);
            var texto = await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
            if (!resp.IsSuccessStatusCode)
                throw new InvalidOperationException($"Google no entregó el token de acceso ({(int)resp.StatusCode}): {Recorte(MensajeError(texto))}. Si la aplicación de Google está en modo Prueba, el token de renovación caduca a los 7 días.");
            using var doc = JsonDocument.Parse(texto);
            _token = doc.RootElement.GetProperty("access_token").GetString()!;
            var seg = doc.RootElement.TryGetProperty("expires_in", out var e) ? e.GetInt32() : 3000;
            _tokenVence = DateTime.UtcNow.AddSeconds(Math.Max(60, seg - 120));
            return _token;
        }
        finally { _candadoToken.Release(); }
    }

    private static async Task VerificarAsync(HttpResponseMessage resp, string accion, CancellationToken ct)
    {
        if (resp.IsSuccessStatusCode) return;
        var texto = await resp.Content.ReadAsStringAsync(ct).ConfigureAwait(false);
        if (resp.StatusCode == HttpStatusCode.NotFound) throw new DriveNoEncontrado($"Drive no encontró el recurso al {accion}: {Recorte(MensajeError(texto))}");
        throw new InvalidOperationException($"Drive rechazó {accion} ({(int)resp.StatusCode}): {Recorte(MensajeError(texto))}");
    }

    /// <summary>Solo el mensaje de Google (nunca el cuerpo completo ni las cabeceras).</summary>
    private static string MensajeError(string cuerpo)
    {
        try
        {
            using var d = JsonDocument.Parse(cuerpo);
            var r = d.RootElement;
            if (r.TryGetProperty("error", out var e))
                return e.ValueKind == JsonValueKind.String ? (r.TryGetProperty("error_description", out var ed) ? $"{e.GetString()}: {ed.GetString()}" : e.GetString() ?? "") :
                       e.TryGetProperty("message", out var m) ? m.GetString() ?? "" : "";
        }
        catch { /* respuesta que no es JSON */ }
        return "sin detalle";
    }

    private static string Recorte(string t) => t.Length <= 300 ? t : t[..300] + "…";

    private sealed class DriveNoEncontrado : InvalidOperationException { public DriveNoEncontrado(string m) : base(m) { } }
}
