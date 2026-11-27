# Dominio y prefijo de despliegue

La API no fija un dominio. `Hosting__PathBase=/tienda` permite publicar sus rutas como `/tienda/api/products` o `/tienda/api/auth/login`. También admite prefijos anidados, por ejemplo `/comercio/v2`. Sin configuración, o con `/`, funciona en la raíz.

El prefijo se valida al arrancar: segmentos de letras ASCII, números, guiones o guiones bajos, hasta 200 caracteres, sin separadores duplicados, escapes, puntos relativos, query ni barra final. Una configuración inválida impide arrancar. El proxy debe conservar este prefijo al reenviar la petición; este modo no interpreta cabeceras enviadas libremente por el cliente.

UsePathBase se aplica antes del enrutamiento explícito de Minimal API. Con prefijo activo, las rutas API y OpenAPI sin prefijo responden 404. La comprobación pública `/health/live` permanece disponible sin prefijo para el supervisor local y también funciona bajo el prefijo.

Flutter se compila con la base final elegida, por ejemplo `API_BASE_URL=https://dominio.example/tienda/api`. Los adaptadores construyen rutas relativas y conservan el prefijo. La configuración de un dominio nuevo requiere su propio despliegue; no cambia por sí sola un APK ya instalado.

## Evidencia

- `PathBaseConfigurationTests`: raíz, prefijos simples/anidados y rechazo de configuraciones ambiguas.
- `deployment/check_path_base.py`: Kestrel e Identity reales con `/tienda` y `/comercio/v2`; registro, login, identidad, autorización, logout, rutas duplicadas rechazadas y servidor relativo de OpenAPI.
- La prueba adicional de privacidad detectó una regresión al consultar metadatos antes del enrutamiento. HttpSecurity ahora decide las cabeceras al comenzar la respuesta, después de resolver el endpoint. Las respuestas privadas conservan `no-store` y `nosniff` bajo prefijo.
- `deployment/check_http_security.py` volvió a aprobar protección de sesión, identidad, respuestas privadas 503/401 y límites 413/415.

Registros: `artifacts/path-base-integration-final.log`, `path-base-blackbox-final.log`, `path-base-http-security-final.log` y `path-base-acceptance.json`.

Faltan aceptación HTTPS/proxy en Linux, dominio elegido, certificados y configuración de proxies confiables. No se declara completo el despliegue por aprobar rutas en HTTP local. Fuente: [Microsoft: proxy, PathBase y orden del middleware](https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/proxy-load-balancer?view=aspnetcore-10.0).
