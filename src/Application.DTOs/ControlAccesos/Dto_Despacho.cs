namespace Application.DTOs.ControlAccesos;

/// <summary>D-276: datos propios del despacho que se guardan al editar (ERP_CAF_SOLICITUD_DESPACHO_DATOS_GUARDAR).</summary>
public sealed class Dto_Despacho_Datos
{
    public string? Numeros_OF { get; set; }
    public string? Numeros_OV { get; set; }
    public string? Numeros_Orden { get; set; }
    public string? Transporte { get; set; }
    public string? Empresa_Transportista { get; set; }
    /// <summary>«HH:mm» o vacío.</summary>
    public string? Hora_Hasta { get; set; }
    public string? Contacto_Correos { get; set; }
    // D-279
    public bool Sin_OF { get; set; }
    public string? Descripcion { get; set; }
    public string? Empresa_Transportista_RUC { get; set; }
}

/// <summary>D-282: alias de correo personal (lista de correos con un nombre).</summary>
public sealed class Dto_Correo_Alias
{
    public long Id { get; set; }
    public string Nombre { get; set; } = string.Empty;
    public string Correos { get; set; } = string.Empty;
    public int Cantidad { get; set; }
}

/// <summary>D-279: sugerencia de empresa de transporte (RUC y nombre) para autocompletar.</summary>
public sealed class Dto_Empresa_Transporte
{
    public string Ruc { get; set; } = string.Empty;
    public string Nombre { get; set; } = string.Empty;
}

/// <summary>D-276: transportes permitidos de una empresa del grupo para despachar (ERP_CAF_DESPACHO_CONFIG_LISTAR).</summary>
public sealed class Dto_Despacho_Config
{
    public long ID_Catalogo_Empresa_Grupo { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public string Descripcion { get; set; } = string.Empty;
    /// <summary>Lista separada por «;»: SERVICIO_APP, PROPIO_CLIENTE, CONTRATADO, OTRO.</summary>
    public string Transportes_Permitidos { get; set; } = string.Empty;
    public string Transporte_Predeterminado { get; set; } = string.Empty;
    /// <summary>Y si solo hay un transporte permitido (queda fijo).</summary>
    public string Es_Fijo { get; set; } = "N";
    /// <summary>D-286: Y si la empresa permite despachos sin OF (parámetro DESPACHO_SIN_OF:&lt;código&gt;).</summary>
    public string Permite_Sin_OF { get; set; } = "N";
}
