// D-288: modo por defecto (Archivos:Modo = BaseDatos). El contenido vive en la base; no hay nada que subir ni leer fuera de ella.

using Application.DTOs.ControlAccesos;
using Infrastructure.Contracts.ControlAccesos;

namespace Infrastructure.ExternalServices.ControlAccesos;

public sealed class AlmacenBaseDatos : IAlmacenArchivos
{
    public bool DriveActivo => false;

    public Task<ArchivoGuardado> GuardarAsync(CarpetaDestino carpeta, string nombre, string tipoContenido, byte[] contenido, CancellationToken ct = default)
        => throw new NotSupportedException("Archivos:Modo = BaseDatos: los archivos se guardan en la base de datos.");

    public Task<byte[]> LeerAsync(string archivoId, CancellationToken ct = default)
        => throw new NotSupportedException("Archivos:Modo = BaseDatos: no hay archivos fuera de la base de datos.");
}
