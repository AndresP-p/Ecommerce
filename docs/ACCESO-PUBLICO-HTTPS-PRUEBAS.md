# Acceso público HTTPS de pruebas

Esta instalación de pruebas usa una URL HTTPS de Cloudflare hacia la API en loopback (18088). No necesita USB para las peticiones ni que el teléfono comparta Wi-Fi con el servidor. Odoo (18069) y PostgreSQL no son destinos del túnel. La base de cuentas sigue siendo la local de desarrollo: no es un entorno de producción.

`Run-DevelopmentApi.ps1 -PublicPreview` desactiva OpenAPI incluso en Development y limita a 16 peticiones simultáneas por instancia, sin cola. Se mantienen autorización y validación de propietario, límite de cuerpo y controles de identidad existentes. El limitador de identidad observa actualmente el proxy local: comparte presupuesto entre clientes del túnel. No se confía arbitrariamente en cabeceras X-Forwarded-For.

Evidencia: public-preview-boundaries.log y public-preview-http-security.log. Verificación externa real: catálogo 200, pedidos anónimos 401, esquema OpenAPI 404, ruta de archivo privado 404. Estas comprobaciones no equivalen a una auditoría completa ni garantizan ausencia de vulnerabilidades.

El cliente cloudflared 2026.11.1 se descargó del repositorio oficial y su SHA256 se contrastó con la publicación: 341deda3db5ec498a0482254d6c38c0b7cf01a30c37bb5dd95d2216d08955e35. El proceso mantiene el túnel activo y no se crea un watcher.

La URL actual se conserva en .local/public-preview-url.txt. Quick Tunnel cambia de nombre al reiniciarse y no garantiza disponibilidad. La computadora, Docker, Odoo, API y túnel deben continuar encendidos. Una publicación permanente exige servidor disponible, dominio/configuración estable, certificados, configuración segura de proxy, credenciales/almacenamiento de producción, firma Android y aceptación Linux pendientes. No se presenta esta prueba como producción final.

Fuentes oficiales: https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/ ; https://learn.microsoft.com/en-us/aspnet/core/performance/rate-limit?view=aspnetcore-10.0 ; https://docs.flutter.dev/deployment/flavors .

## Instalación Android con HTTPS público

Se compiló e instaló app-profile.apk normal (lib/main.dart), sin ALLOW_DEVELOPMENT_HTTP, con la URL HTTPS actual. Se eliminó adb reverse tcp:18083; reverse --list quedó vacío. Tras abrir la app, la API pública registró ListProducts 200. El teléfono estaba en estado Dozing; la captura salió negra y no prueba la apariencia visual. No se declara revisión visual aprobada ni prueba con datos móviles. La URL cambia el ámbito local de sesión, por lo que puede requerir volver a iniciar sesión. La instalación se realizó por USB; las peticiones ya no usan ese enlace.

Evidencias: public-https-phone-build.log, public-https-boundaries.json, public-preview-live-api.log. La entrada Mis pedidos fue comprobada mediante prueba de navegación desde Cuenta con sesión activa (orders-entry-navigation.log).

## Actualización verificada del servidor de pruebas

La API en loopback 18088 se sustituyó por artifacts/dotnet-refresh/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll con -PublicPreview. La migración aditiva se aplicó al inicio y la URL del túnel no cambió. Verificación HTTPS después de actualizar: products limit=1 200; categories limit=2 200; categories limit=101 400; orders anónimo 401; OpenAPI 404. Public-preview-refresh-api.log es el registro del servidor actual. El proceso es necesario para la prueba, no un watcher. Esto no convierte Quick Tunnel en producción permanente.
