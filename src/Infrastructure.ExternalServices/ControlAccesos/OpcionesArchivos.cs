// ============================================================
// D-288: configuración de dónde se guardan los archivos. Sección «Archivos» (appsettings o variables de entorno con «__»):
//   Archivos__Modo                    BaseDatos (por defecto) | GoogleDrive
//   Archivos__Drive__ClientId         ID de cliente OAuth de Google Cloud
//   Archivos__Drive__ClientSecret     secreto del cliente OAuth
//   Archivos__Drive__RefreshToken     token de renovación de la cuenta dueña del Drive
//   Archivos__Drive__CarpetaRaiz      nombre de la carpeta raíz en Drive (por defecto «ControlAccesos»)
// Los tres secretos NUNCA van en archivos del repositorio: solo variables de entorno, user-secrets o el panel del servidor.
// ============================================================

namespace Infrastructure.ExternalServices.ControlAccesos;

public sealed class OpcionesArchivos
{
    public const string Seccion = "Archivos";

    public string Modo { get; set; } = "BaseDatos";
    public OpcionesDrive Drive { get; set; } = new();

    public bool UsaDrive => string.Equals(Modo, "GoogleDrive", StringComparison.OrdinalIgnoreCase);
}

public sealed class OpcionesDrive
{
    public string ClientId { get; set; } = string.Empty;
    public string ClientSecret { get; set; } = string.Empty;
    public string RefreshToken { get; set; } = string.Empty;
    public string CarpetaRaiz { get; set; } = "ControlAccesos";
}
