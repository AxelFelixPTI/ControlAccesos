// D-280: roles compuestos (conjuntos de licencias que arma el administrador).
namespace Application.DTOs.ControlAccesos;

public sealed class Dto_Rol
{
    public long ID_Catalogo_Rol { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
    public string? Descripcion { get; set; }
    public string Activo { get; set; } = "Y";
    public string Licencias { get; set; } = string.Empty;
    public long NLicencias { get; set; }
    public long NUsuarios { get; set; }
}

public sealed class Dto_Rol_Licencia
{
    public long ID_Catalogo_Licencia { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Descripcion { get; set; } = string.Empty;
    public string Modulo { get; set; } = string.Empty;
    public bool Incluida { get; set; }
}

public sealed class Dto_Rol_Guardar
{
    public long ID_Catalogo_Rol { get; set; }          // 0 = crear
    public string Nombre { get; set; } = string.Empty;
    public string? Descripcion { get; set; }
    public bool Activo { get; set; } = true;
    public List<long> Licencias { get; set; } = new();
}

public sealed class Dto_Usuario_Rol
{
    public long ID_Usuario_Rol { get; set; }
    public long ID_Catalogo_Rol { get; set; }
    public string Rol { get; set; } = string.Empty;
    public long ID_Catalogo_Sede { get; set; }
    public string Sede { get; set; } = string.Empty;
}
