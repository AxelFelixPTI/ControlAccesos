# Entrega D-285 · Correo por Resend y guía de despliegue (Render + Neon + Resend)

Lea primero `GUIA_DESPLIEGUE_RENDER_NEON_RESEND.md` (paso a paso). No hay SQL nuevo: no hace falta tocar la base por este cambio.

## Qué cambia
- Nuevo modo de correo `Resend` (clase `EnviadorResend`, API HTTP en el puerto 443): sirve en Render gratis, donde el SMTP está bloqueado. Los modos `Smtp` y `Simulado` siguen igual.
- `render.yaml`: `Correo__Modo = Resend` y variables nuevas (`Correo__ResendApiKey`, `Correo__Remitente`, `Correo__RedirigirA`). **Ojo:** cambia `branch:` si despliega otra rama.
- Archivos: `EnviadorResend.cs` (nuevo), `OpcionesCorreo.cs`, `ServiciosControlAccesos.cs`, `render.yaml`, la guía.

## Probado
- Nada de C# se pudo compilar aquí. La lógica copia la de `EnviadorSmtp` y los campos de la API de Resend salen de su documentación pública.
## NO probado
- Compilación; envío real por Resend; Docker; Neon; Render; verificación de dominio.
