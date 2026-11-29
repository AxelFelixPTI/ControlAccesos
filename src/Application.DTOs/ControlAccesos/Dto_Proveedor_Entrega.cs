// ============================================================
// Archivo  : Dto_Proveedor_Entrega.cs
// Módulo   : ControlAccesos
// Hito     : 2 — Solicitud y aprobación (Entrega 2 de Proveedor de abastecimiento)
// Versión  : V2.0 — 2026-11-03 (flujo corregido: verificación, disponibilidad de Almacén, ingreso físico)
// Sistema  : ControlAccesos (piloto PostgreSQL, destino SAP HANA)
// ============================================================
// Respuesta de ERP_CAF_PROVEEDOR_CALENDARIO: una entrega aprobada del calendario de Almacén.
// Puede_* ya vienen calculados para el usuario que consulta (permiso + estado + esclusa).

namespace Application.DTOs.ControlAccesos;

public sealed class Dto_Proveedor_Entrega
{
    public long ID_Solicitud { get; set; }
    public string Codigo { get; set; } = string.Empty;
    public DateTime Fecha_Hora_Prevista { get; set; }
    public string Empresa_Proveedor { get; set; } = string.Empty;
    public string? Proveedor_RUC { get; set; }
    public string? Empresa_Destino { get; set; }
    public string? Empresa_Destino_Codigo { get; set; }       // TRIANON_SOSTENIBLE, TRIANON_ENERGO, POWER_TECHNOLOGY, TRIANON_ASCENSORES
    public string Transportista { get; set; } = string.Empty;
    public string? Telefono { get; set; }
    public string? Placa { get; set; }
    public string? Vehiculo_Marca { get; set; }
    public string? Observaciones { get; set; }
    public int Cantidad_Apoyo { get; set; }
    // D-225: avance por persona (solo aprobadas). Los ayudantes de descarga no bloquean la entrega.
    public int Transportistas_Total { get; set; }
    public int Transportistas_Verificados { get; set; }
    public int Transportistas_Dentro { get; set; }
    public int Transportistas_Salieron { get; set; }
    public int Ayudantes_Total { get; set; }
    // D-237
    public string? Numeros_OC { get; set; }
    // D-276: flujo de la entrega (PROVEEDOR | DESPACHO) y datos propios del despacho
    public string Tipo_Codigo { get; set; } = "PROVEEDOR";
    public string? Numeros_OF { get; set; }
    public string? Numeros_OV { get; set; }
    public string? Numeros_Orden { get; set; }
    public string? Despacho_Transporte { get; set; }
    public string? Despacho_Sin_OF { get; set; }          // D-279
    public string? Despacho_Descripcion { get; set; }
    public string? Empresa_Transportista { get; set; }     // vacía = el mismo proveedor transporta
    public string? Hora_Hasta { get; set; }                // «HH:mm»: fin de la franja estimada (informativa)
    // D-238: «COD:ESTADO;COD:ESTADO» por empresa; solo viene si la entrega tiene varias empresas
    public string? Atencion_Resumen { get; set; }
    // D-239: CON / SIN ingreso vehicular (lo decide Almacén al confirmar la disponibilidad); null = aún no confirmada
    public string? Modo_Ingreso { get; set; }
    public bool Puede_Detener { get; set; }                    // D-242: detener (solo quien inició la atención de alguna empresa)
    public bool Puede_Reanudar { get; set; }                   // D-242: hay una empresa detenida por el usuario
    public bool Puede_Cerrar_Sin { get; set; }                 // D-242: «cerrar sin atención» sobre alguna empresa suya
    public string? Motivo_Iniciar { get; set; }                // D-243: por qué «Iniciar atención» está bloqueado (hay empresa pendiente pero no se puede)
    public string? Motivo_Reanudar { get; set; }               // D-243: por qué «Reanudar atención» está bloqueado
    public bool Puede_Ceder { get; set; }                      // D-244: quien confirmó puede ceder la reserva (antes de iniciar la atención)
    public bool Puede_Tomar { get; set; }                      // D-244: la reserva fue cedida y el usuario puede tomarla
    public string? Motivo_Tomar { get; set; }                  // D-244: por qué «Tomar» está bloqueado (p. ej. ya tiene su cupo ocupado)
    public string? Reserva_Nombre { get; set; }                // D-244: quién tiene la reserva (confirmó la disponibilidad)
    public string? Solicitante_Nombre { get; set; }            // quién hizo la solicitud
    public string? Atendido_Por { get; set; }                  // D-264: «nombre:EMP1,EMP2|nombre:EMP3», todos los almaceneros que atendieron
    public bool Pausada { get; set; }                          // D-244: en atención pero todas las empresas iniciadas están detenidas
    public string? Conductor_Documento { get; set; }        // D-241: «DNI 12345678» del conductor principal
    public string Estado_Operativo { get; set; } = string.Empty;
    public bool Con_Desviacion { get; set; }
    public bool Disponibilidad_Confirmada { get; set; }       // «Almacén listo»: la esclusa está reservada para esta entrega
    public DateTime? Fecha_Disponibilidad { get; set; }
    public DateTime? Fecha_Llegada { get; set; }                // = hora de la verificación de datos
    public DateTime? Fecha_Ingreso { get; set; }
    public DateTime? Fecha_Inicio_Atencion { get; set; }
    public DateTime? Fecha_Recepcion { get; set; }
    public DateTime? Fecha_Salida { get; set; }
    public string? Resultado_Recepcion { get; set; }
    public long? ID_Personal_Programado { get; set; }
    public string? Programado_Nombre { get; set; }
    public string? Efectivo_Nombre { get; set; }
    public bool Puede_Programar { get; set; }
    public bool Puede_Confirmar { get; set; }                  // Confirmar disponibilidad (etapa 1 del botón de Almacén)
    public bool Puede_Atender { get; set; }                    // Iniciar atención (etapa 2)
    public bool Puede_Terminar { get; set; }                   // Terminar atención (etapa 3)
    public string? Motivo_Bloqueo { get; set; }
    /// <summary>La solicitud es del usuario que consulta (acceso directo a «Mis solicitudes»).</summary>
    public bool Es_Solicitante { get; set; }
    /// <summary>Su dueño puede cancelarla ahora (sin ingresos y la entrega aún PROGRAMADA).</summary>
    public bool Puede_Cancelar_Sol { get; set; }
    public string? Motivo_No_Cancelar_Sol { get; set; }
}
