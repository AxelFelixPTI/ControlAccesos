// ============================================================
// Archivo  : Dto_Solicitud_Entradas.cs
// Ruta     : Application.DTOs/
// Módulo   : ControlAccesos
// Hito     : 2 — Solicitud y aprobación
// Fase     : 2 — DTOs
// Entidad  : Solicitud — formularios y filtros
// Versión  : V1.0 — 2026-10-17
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================
// Lo que la pantalla ENVÍA. Los identificadores múltiples van como lista y el repositorio los convierte al texto
// separado por comas que esperan las rutinas. Las reglas de negocio viven en la rutina (D-40).

using System.ComponentModel.DataAnnotations;

namespace Application.DTOs.ControlAccesos;

/// <summary>Datos para crear y enviar una solicitud (ERP_CAF_SOLICITUD_CREAR).</summary>
public sealed class Dto_Solicitud_Crear
{
    [Range(1, long.MaxValue, ErrorMessage = "Seleccione la sede.")]
    public long ID_Catalogo_Sede { get; set; }

    [Range(1, long.MaxValue, ErrorMessage = "Seleccione el tipo de acceso.")]
    public long ID_Catalogo_Tipo_Acceso { get; set; }

    /// <summary>Responsable de atención. Nulo solo para proveedores (la rutina lo exige en los demás tipos).</summary>
    public long? ID_Personal_Responsable { get; set; }

    public DateTime Fecha_Hora_Prevista { get; set; }

    [StringLength(250, ErrorMessage = "La empresa no puede superar 250 caracteres.")]
    public string? Empresa_Visitante { get; set; }

    public long? ID_Catalogo_Motivo_Visita { get; set; }
    public string? Motivo_Detalle { get; set; }
    public string? Observaciones { get; set; }

    /// <summary>Zonas a visitar.</summary>
    public List<long> IDs_Zona { get; set; } = new();

    /// <summary>Personas externas de la visita (al menos una).</summary>
    public List<long> IDs_Persona_Externa { get; set; } = new();

    /// <summary>Correos en copia, separados por «;» o «,» (la rutina los valida).</summary>
    public string? Copias { get; set; }

    /// <summary>Solicitud de la que se reutilizan los datos («Reutilizar»), si hay.</summary>
    public long? ID_Solicitud_Origen { get; set; }

    // ── Entrega H: estacionamiento y datos propios del tipo de ingreso (las reglas viven en la rutina, D-187) ──
    /// <summary>¿Requiere cochera? Solo se admite en sedes que la ofrecen (Magdalena); exige placa.</summary>
    public bool Requiere_Cochera { get; set; }
    public string? Placa_Vehiculo { get; set; }
    /// <summary>Contratista: detalle del área donde se ejecuta el trabajo (el área en sí son las zonas elegidas).</summary>
    public string? Area_Detalle { get; set; }
    public string? Contacto_Nombre { get; set; }
    public string? Contacto_Telefonos { get; set; }
    public string? Contacto_Correos { get; set; }

    // ── Proveedor de abastecimiento (Entrega 1): datos propios del tipo; las reglas viven en la rutina (D-194) ──
    /// <summary>Empresa del grupo que recibe la entrega (Catalogo_Empresa_Grupo).</summary>
    public long? ID_Catalogo_Empresa_Destino { get; set; }
    public string? Proveedor_RUC { get; set; }
    public string? Proveedor_Direccion { get; set; }
    public string? Vehiculo_Marca { get; set; }
    public string? Licencia_Conducir { get; set; }
    /// <summary>Transportista principal (debe estar entre las personas); sin él no procede nadie.</summary>
    public long? ID_Persona_Principal { get; set; }

    /// <summary>D-223: transportistas de la entrega, cada uno con sus datos opcionales; el primero es el principal.
    /// Si trae al menos uno, la solicitud se crea con ERP_CAF_SOLICITUD_CREAR_PROVEEDOR (todo o nada).</summary>
    public List<Dto_Transportista_Entrada> Transportistas { get; set; } = new();

    /// <summary>D-227: contratista por franja: días autorizados «AAAA-MM-DD» (la web expande rangos y días sueltos).
    /// Si trae al menos uno, la solicitud se crea con ERP_CAF_SOLICITUD_CREAR_CONTRATISTA (todo o nada).</summary>
    public List<string> Dias { get; set; } = new();
    /// <summary>Horario opcional «HH:MM», igual para todos los días; van juntas o ninguna.</summary>
    public string? Hora_Desde { get; set; }
    /// <summary>Contratista: fin del horario. Proveedor (D-237): fin de la franja estimada de llegada (solo informativa).</summary>
    public string? Hora_Hasta { get; set; }

    /// <summary>D-237 (proveedor): números de OC de la entrega, separados por «;» (al menos una; la rutina valida y normaliza).</summary>
    public string? Numeros_OC { get; set; }
    /// <summary>D-237 (proveedor): empresa transportista; vacía = el mismo proveedor hace el transporte.</summary>
    public string? Empresa_Transportista { get; set; }

    // ── Despacho (D-276): salida de productos. Si Es_Despacho, se crea con ERP_CAF_SOLICITUD_CREAR_DESPACHO (todo o nada) ──
    public bool Es_Despacho { get; set; }
    /// <summary>N.º de OF (obligatorio), separados por «;». Empresa_Visitante lleva el cliente o destino.</summary>
    public string? Numeros_OF { get; set; }
    public string? Numeros_OV { get; set; }
    public string? Numeros_Orden { get; set; }
    /// <summary>SERVICIO_APP | PROPIO_CLIENTE | CONTRATADO | OTRO (el detalle va en Empresa_Transportista); vacío = el que corresponda a la empresa.</summary>
    public string? Despacho_Transporte { get; set; }
    /// <summary>Empresas del grupo que despachan (la primera es la principal).</summary>
    public List<long> IDs_Empresas { get; set; } = new();
    // D-279: despacho sin OF (se pide una descripción) y RUC de la empresa de transporte (con el nombre en Empresa_Transportista)
    public bool Despacho_Sin_OF { get; set; }
    public string? Despacho_Descripcion { get; set; }
    public string? Empresa_Transportista_RUC { get; set; }
}

/// <summary>Datos opcionales de un transportista (la persona ya está entre las personas de la solicitud).</summary>
public sealed class Dto_Transportista_Entrada
{
    public long ID_Persona_Externa { get; set; }
    public string? Ruc { get; set; }
    public string? Nombre { get; set; }
    public string? Direccion { get; set; }
    public string? Placa { get; set; }
    public string? Marca { get; set; }
    public string? Licencia { get; set; }
}

/// <summary>D-237: datos propios del formulario de entrega de proveedor que se guardan al editar (ERP_CAF_SOLICITUD_PROVEEDOR_DATOS_GUARDAR).</summary>
public sealed class Dto_Proveedor_Datos
{
    public string? Numeros_OC { get; set; }
    public string? Empresa_Transportista { get; set; }
    /// <summary>«HH:mm» o vacío.</summary>
    public string? Hora_Hasta { get; set; }
    public string? Contacto_Correos { get; set; }
}

/// <summary>Resultado de crear: identificador y código visible (SOL-00001).</summary>
public sealed class Dto_Solicitud_Creada
{
    public long ID_Solicitud { get; set; }
    public string Codigo { get; set; } = string.Empty;
}

/// <summary>Datos que se pueden cambiar de una solicitud (ERP_CAF_SOLICITUD_EDITAR_DATOS).</summary>
public sealed class Dto_Solicitud_Editar
{
    public DateTime Fecha_Hora_Prevista { get; set; }
    public string? Empresa_Visitante { get; set; }

    /// <summary>Responsable de atención. Nulo solo para proveedores (la rutina lo exige en los demás tipos).</summary>
    public long? ID_Personal_Responsable { get; set; }

    public long? ID_Catalogo_Motivo_Visita { get; set; }
    public string? Motivo_Detalle { get; set; }
    public string? Observaciones { get; set; }
    public List<long> IDs_Zona { get; set; } = new();
    public string? Copias { get; set; }

    // ── Entrega H: estacionamiento y datos propios del tipo de ingreso (las reglas viven en la rutina, D-187) ──
    /// <summary>¿Requiere cochera? Solo se admite en sedes que la ofrecen (Magdalena); exige placa.</summary>
    public bool Requiere_Cochera { get; set; }
    public string? Placa_Vehiculo { get; set; }
    /// <summary>Contratista: detalle del área donde se ejecuta el trabajo (el área en sí son las zonas elegidas).</summary>
    public string? Area_Detalle { get; set; }
    public string? Contacto_Nombre { get; set; }
    public string? Contacto_Telefonos { get; set; }
    public string? Contacto_Correos { get; set; }

    // ── Proveedor de abastecimiento (Entrega 1): datos propios del tipo; las reglas viven en la rutina (D-194) ──
    /// <summary>Empresa del grupo que recibe la entrega (Catalogo_Empresa_Grupo).</summary>
    public long? ID_Catalogo_Empresa_Destino { get; set; }
    public string? Proveedor_RUC { get; set; }
    public string? Proveedor_Direccion { get; set; }
    public string? Vehiculo_Marca { get; set; }
    public string? Licencia_Conducir { get; set; }
}

/// <summary>Decisión de quien aprueba (ERP_CAF_SOLICITUD_DECIDIR).</summary>
public sealed class Dto_Solicitud_Decidir
{
    [Range(1, long.MaxValue, ErrorMessage = "Falta la solicitud.")]
    public long ID_Solicitud { get; set; }

    [Range(1, long.MaxValue, ErrorMessage = "Falta el paso de aprobación.")]
    public long ID_Tipo_Acceso_Paso_Aprobacion { get; set; }

    /// <summary>APROBADA, OBSERVADA o RECHAZADA.</summary>
    public string Decision { get; set; } = string.Empty;

    /// <summary>Obligatorio si la decisión no es APROBADA (la rutina lo exige).</summary>
    public string? Mensaje { get; set; }

    /// <summary>Personas sobre las que se decide (pasos por persona). Vacío en pasos por solicitud.</summary>
    public List<long> IDs_Solicitud_Persona { get; set; } = new();
}

/// <summary>Filtros de «Mis solicitudes». Todo opcional.</summary>
public sealed class Dto_Filtro_Mis_Solicitudes
{
    public long? ID_Catalogo_Sede { get; set; }
    /// <summary>Busca sin distinguir tildes ni mayúsculas: código, empresa, persona o documento.</summary>
    public string? Texto { get; set; }
    public string? Estado { get; set; }
    public DateTime? Fecha_Desde { get; set; }
    public DateTime? Fecha_Hasta { get; set; }
}

/// <summary>Filtros de la bandeja de quien aprueba.</summary>
public sealed class Dto_Filtro_Bandeja
{
    public long? ID_Catalogo_Sede { get; set; }
    /// <summary>POR_DECIDIR o TODAS.</summary>
    public string Pestana { get; set; } = "TODAS";
    public string? Empresa { get; set; }
    public string? Solicitante { get; set; }
    public string? Persona { get; set; }
    public DateTime? Fecha { get; set; }
    public string? Estado { get; set; }
}

/// <summary>Filtros del listado de Vigilancia.</summary>
public sealed class Dto_Filtro_Vigilancia
{
    public long? ID_Catalogo_Sede { get; set; }
    /// <summary>Nulo = hoy.</summary>
    public DateTime? Fecha { get; set; }
    public string? Texto { get; set; }
    /// <summary>POR_INGRESAR, DENTRO, SALIERON o DENEGADOS_NO_VINIERON. Nulo = todos.</summary>
    public string? Grupo { get; set; }
}

/// <summary>Alta o cambio de un paso de aprobación de un tipo de acceso (administración).</summary>
public sealed class Dto_Tipo_Acceso_Paso_Entrada
{
    [Range(1, long.MaxValue, ErrorMessage = "Falta el tipo de acceso.")]
    public long ID_Catalogo_Tipo_Acceso { get; set; }
    public long Orden { get; set; } = 1;
    public string Codigo { get; set; } = string.Empty;
    public string Descripcion { get; set; } = string.Empty;
    /// <summary>PERSONA o SOLICITUD.</summary>
    public string Alcance { get; set; } = "PERSONA";
    /// <summary>Hoy solo ROL.</summary>
    public string Tipo_Aprobador { get; set; } = "ROL";
    [Range(1, long.MaxValue, ErrorMessage = "Seleccione el rol que aprueba.")]
    public long ID_Catalogo_Licencia { get; set; }
    public string Condicion { get; set; } = "SIEMPRE";
    public bool Obligatorio { get; set; } = true;
    public bool Activo { get; set; } = true;
}
