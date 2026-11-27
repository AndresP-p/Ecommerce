# Contrato HTTP

La aplicación Flutter consume esta API ASP.NET Core. Las credenciales y llamadas Odoo permanecen en el servidor. El contrato generado está en [openapi.json](openapi.json); representa 15 operaciones del código, no un servicio simulado.

## Generación y comprobación manual

Desde la raíz de ecommerce-movil-odoo:

```powershell
dotnet build backend/src/ECommerce.WebApi --artifacts-path artifacts/dotnet-openapi
python deployment/check_openapi.py
dotnet test backend/tests/ECommerce.IntegrationTests --artifacts-path artifacts/dotnet-openapi
```

El verificador inicia y cierra una API temporal con SQLite aislada; no consulta Odoo. Exporta el documento solo tras verificar rutas, referencias, autenticación, cuerpos y respuestas de sesión reales. El test .NET vuelve a leerlo con Microsoft.OpenApi y aplica sus reglas oficiales de validación. La prueba ERP omitida en esa suite exige su ejecución independiente; no se cuenta como aprobada.

En Development se puede consultar `GET /openapi/v1.json`. En Production esa ruta está deshabilitada por defecto y se comprueba que responde 404. El documento usa servidor relativo y no fija un dominio o puerto. La configuración completa del prefijo/proxy/HTTPS sigue perteneciendo al despliegue y requiere su aceptación propia.

## Búsqueda del catálogo

El catálogo admite `GET /api/products?search=...&categoryId=...&offset=0&limit=20`.
`search` busca una subcadena de nombre o código interno por el ORM de Odoo,
sin distinguir mayúsculas. Los caracteres `%`, `_` y barra inversa son texto literal.
Se recortan espacios exteriores; una búsqueda vacía equivale a no filtrar por texto.
El máximo es 120 caracteres y los caracteres de control se rechazan con 400.
La categoría se combina con la búsqueda y se conservan los filtros de activo y vendible.
La aceptación real está en `deployment/check_catalog_search.py`, incluyendo cursor.
`afterId` solicita artículos con ID superior al último cargado, en orden ascendente;
debe ser positivo y no se combina con un offset distinto de cero. El móvil solicita
21 registros, conserva 20 y usa el adicional para saber si hay continuación.
Esto permite carga automática sin offsets crecientes ni un corte artificial a los
10 000 productos. Las consultas conservan búsqueda y categoría juntas.
Las reglas móviles y respuestas tardías tienen pruebas; la aceptación nativa se
registra de forma independiente en `artifacts/android/integration-catalog-browser.json`.

## Sesión

Enviar `Authorization: Bearer <accessToken>` en las operaciones protegidas. Son tokens opacos de ASP.NET Core Identity, no JWT ni claves Odoo. El móvil conserva únicamente el refresh token en almacenamiento protegido y mantiene el access token en memoria. El contrato no publica ejemplos con tokens reales.

| Operación | Entrada / resultado principal | Acceso |
| --- | --- | --- |
| POST `/api/auth/register` | email/password; 200 sin cuerpo | Público, limitado por frecuencia |
| POST `/api/auth/login` | email/password; accessToken, refreshToken, expiresIn, tokenType | Público, limitado por frecuencia |
| POST `/api/auth/refresh` | refreshToken; nueva respuesta de sesión | Público con token de renovación válido, limitado por frecuencia |
| POST `/api/auth/logout` | 200; revoca sesiones mediante SecurityStamp | Protegido |
| GET `/api/auth/me` | ID, nombre y correo del comprador autenticado | Protegido |
| PATCH `/api/auth/me` | Guarda `{"name":"Ana Torres"}` y devuelve el perfil actualizado | Protegido |

El cambio de nombre y su envío pendiente a Odoo se guardan en una sola transacción de SQLite. La respuesta confirma el guardado en la cuenta. El servicio de la API sincroniza el contacto en segundo plano y, si Odoo rechaza la llamada, vuelve a intentarlo después de un minuto. Una edición nueva reemplaza el envío pendiente del mismo comprador. El correo continúa como identificador de acceso. El despliegue actual usa una instancia de la API con almacenamiento persistente.

Un registro con nombre guarda en esa misma cola la creación pendiente del contacto. El comprador puede iniciar sesión mientras Odoo está indisponible. La comprobación `deployment/check_buyer_name_recovery.py --entry <dll>` usa una base local temporal y Odoo real. Fuerza un rechazo con credenciales inválidas, registra una cuenta y guarda dos cambios en otra. Tras reiniciar la API con credenciales válidas, comprueba que aparece un solo contacto de la cuenta nueva y que el contacto original conserva su ID y correo y recibe el último nombre.

Registro exige contraseña de al menos 12 caracteres y reglas de Identity. Email tiene máximo 254 caracteres; contraseña, 128. La API devuelve errores genéricos de registro para no revelar la existencia de una cuenta. Cerrar sesión invalida acceso y renovación; no basta con borrar un valor del teléfono. La renovación ahora consume una única vez el hash del refresh token; reutilizar uno firmado y vigente ya consumido revoca las sesiones de la cuenta. El comportamiento y el caso de respuesta perdida están descritos en RENOVACION-SESION-USO-UNICO.md.

## Catálogo e historia

| Operación | Resultado | Acceso |
| --- | --- | --- |
| GET `/api/products` | Lista con id, nombre, precio orientativo, moneda y descripción | Público |
| GET `/api/products/{id}` | Producto; 404 si no está disponible | Público |
| GET `/api/products/{id}/image` | PNG, JPEG o WebP; 404 si no hay imagen | Público |
| GET `/api/categories` | Categorías con id y nombre | Público |
| GET `/api/orders` | items y totalCount; solo pedidos del comprador | Protegido |
| GET `/api/orders/{id}` | Cabecera, artículos, importes y movimientos de entrega | Protegido; ajeno/ausente devuelve 404 |

Paginación: offset 0–10000 y limit 1–50. Catálogo acepta categoryId positivo. Historial acepta reference (hasta 64 caracteres, metacaracteres tratados literalmente), state (draft/sent/sale/cancel), issuedFrom incluido e issuedBefore excluido. Las fechas son ISO 8601 con zona, precisión de segundos enteros; el móvil convierte los días locales a UTC. Inicio futuro e intervalo invertido se rechazan; el límite superior admite terminar el día local hasta 24 horas desde el instante actual. No se acepta un propietario enviado por el cliente. Orden estable: fecha descendente e id descendente. Los mismos filtros determinan lista y conteo.

## Compra y recuperación

| Operación | Resultado principal |
| --- | --- |
| POST `/api/checkout/quote` | Cotización nativa: moneda, precisión, base, impuesto, total, acceptanceToken y expiresAt |
| POST `/api/checkout/confirm` | 200 con pedido confirmado o 202 con la misma operationId pendiente |
| GET `/api/checkout/operations/{id}` | Pending, Confirmed o Rejected; pedido cuando está confirmado |
| POST `/api/checkout/operations/{id}/retry` | Reconciliación/reintento de la operación guardada, sin otra clave |

Las cuatro operaciones requieren sesión. Quote recibe lines; Confirm recibe operationId (UUID no vacío), lines y acceptanceToken de la cotización aceptada. Cada línea tiene productId positivo y quantity entera 1–999; se admiten 1–100 productos sin ids repetidos. El token de cotización dura diez minutos y se vincula a comprador y líneas. No es un permiso para reutilizar otra identidad o aceptar un precio distinto.

Un 202 o un fallo de red no demuestra rechazo ni confirmación: conservar la operación y consultar/reconciliar su mismo id. No crear otra clave para resolver una compra incierta. Odoo sigue decidiendo importes, impuestos, disponibilidad y estado. Reservar al confirmar no equivale a descontar existencia física por entrega.

## Errores y límites de la evidencia

Los cuerpos JSON se limitan a 64 KiB antes de la lectura del modelo; 413 indica exceso de tamaño y 415 un tipo de contenido incompatible. Las respuestas de cuentas y operaciones protegidas llevan Cache-Control: no-store; todas añaden X-Content-Type-Options: nosniff. El proxy de producción debe mantener límites compatibles y requiere verificación independiente.

400 indica entrada inválida; 401/403, sesión ausente/rechazada; 404, recurso ausente o ajeno; 409, aceptación o identidad de operación incompatible; 422, pedido rechazado por reglas/stock; 429, límite de solicitudes; 503, servicio no disponible. Los errores de aplicación usan Problem Details. El 429 de cuentas conserva un mensaje JSON y Retry-After; ambos formatos se declaran en el contrato. Un fallo inesperado devuelve 500 sin convertirlo en confirmación.

OpenAPI describe el protocolo; no prueba por sí mismo autenticación segura, reservas concurrentes ni publicación productiva. Esas evidencias se registran separadamente en ENTORNO-LOCAL.md y la matriz de requisitos.

Referencias: [generación oficial .NET](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/aspnetcore-openapi?view=aspnetcore-10.0), [transformadores](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/customize-openapi?view=aspnetcore-10.0) y [errores de binding](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/error-handling-api?view=aspnetcore-10.0).

## Categorías completas

GET /api/categories acepta afterId positivo opcional y limit de 1 a 100 (predeterminado 100). El ORM consulta id > afterId con orden id asc. Parámetros inválidos responden 400; categorías temporalmente no disponibles, 503. El adaptador valida IDs positivos estrictamente ascendentes, nombre no vacío y tamaño de página. Flutter pide bloques de 100 hasta recibir uno menor; no muestra una colección parcial si falla un bloque o se repite el cursor. El filtro mantiene una lista de metadatos y renderiza opciones de forma perezosa; no descarga fotos por categoría.

Se elimina así el corte silencioso de 100 categorías. No se promete carga de metadatos constante: todos los nombres recuperados permanecen en memoria mientras la vista los conserva. La implementación de carga remota de opciones bajo búsqueda sería una evolución si las mediciones lo justifican.

Evidencia: category-cursor-native.log compara recorrido con search del ORM real, en lectura y sin crear registros; categories-client-green.log verifica 101 categorías y detección de página repetida. category-cursor-unit-green.log: 68 unitarias; categories-mobile-regression.log: 157 pruebas Flutter; categories-integration.log: 41 aprobadas y 2 omitidas (ERP de pedidos y permisos Linux requieren aceptaciones propias). Análisis móvil sin incidencias. Contrato regenerado mediante check_openapi.py --entry y categorías con limit/afterId/400 comprobadas.

La API del túnel público ya incluye el cursor ampliado de categorías y la renovación de uso único. Falta instalar el cliente móvil que recorre todas las páginas de categorías.
