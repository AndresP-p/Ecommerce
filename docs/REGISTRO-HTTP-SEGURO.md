# Diagnóstico HTTP con datos limitados

La API añade `X-Correlation-ID` con un identificador nuevo generado en el servidor. El valor enviado por el cliente no se reutiliza. El evento `ECommerce.RequestDiagnostics`, ID 1000, contiene operación declarada en el endpoint, estado final del servidor, duración y correlación. Las respuestas no encontradas usan un nombre fijo, no la ruta escrita por el cliente.

El registro automático de direcciones completas de `Microsoft.AspNetCore.Hosting.Diagnostics` queda deshabilitado. La salida de consola es JSON con fecha UTC y sin scopes. El nuevo evento no lee ni registra query strings, cuerpos, cabeceras, tokens, correos o mensajes arbitrarios de excepciones. Rechazos esperados como 400/401/404 son información; estados 5xx son error, sin convertir una autorización rechazada normalmente en un fallo interno.

## Evidencia

`deployment/check_request_diagnostics.py` inicia una API Kestrel temporal con Identity real y datos sintéticos. Comprueba 503/401/404, exactamente un evento completado por respuesta, códigos únicos de correlación que coinciden con las cabeceras, duración no negativa y ausencia del marcador privado enviado por ruta, búsqueda y cabecera. La prueba falló con el registro anterior y aprobó con el nuevo.

Registros: `artifacts/request-diagnostics-red.log`, `request-diagnostics-green.log`, `request-diagnostics-integration.log`, `request-diagnostics-security.log` y `request-diagnostics-path-base.log`. Aprobaron 41 pruebas de integración; dos omitidas se mantienen declaradas. También aprobaron protección de caché, 413/415 y prefijos de despliegue.

## Alcance real

`StoreExceptionHandler` trata las excepciones inesperadas con una respuesta genérica y correlación. Su evento 1001 registra únicamente código fijo, estado y correlación; no entrega el objeto excepción al logger ni devuelve su mensaje o stack. `SafeExceptionHandlerTests` provoca una excepción con un marcador privado en Kestrel real y verifica su ausencia en todos los registros capturados y en la respuesta. `https-integration.log` registra 53 pruebas aprobadas y dos omitidas. Este cambio está compilado en el paquete Linux; no se declara instalado en el túnel de pruebas anterior.

Esto es diagnóstico de solicitudes HTTP, no un recolector remoto de fallos móviles. No demuestra cobertura de peticiones abortadas antes de entrar al middleware, ANR, errores nativos ni excepciones sin manejar en Flutter. Falta revisar los mensajes de los demás componentes y proveedores de registro. La retención y rotación del destino de consola corresponde al despliegue; no se declara resuelta por escribir JSON.

Los registros antiguos de desarrollo no se convierten retroactivamente en registros redactados. Los artefactos y credenciales locales están excluidos de la publicación del repositorio.

Fuentes: [Microsoft: ILogger y proveedores estructurados](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/logging/?view=aspnetcore-10.0), [OWASP: eventos y datos que deben excluirse](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html).
