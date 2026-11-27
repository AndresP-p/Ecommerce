# Entorno local de integración

Este entorno es exclusivo del nuevo e-commerce. No utiliza SQL Server ni los servicios de NorthWind o CTT. Ejecutar los comandos desde la raíz `ecommerce-movil-odoo`, con Docker Desktop usando contenedores Linux y Python disponible.

## Primera instalación

Generar secretos locales ignorados por Git; el script conserva los archivos existentes:

```powershell
python deployment/prepare_local.py
docker compose -f deployment/compose.yaml up -d --wait db
docker compose -f deployment/compose.yaml run --rm odoo odoo --config=/run/secrets/odoo_config --init=sale_management,stock --without-demo=True --stop-after-init --log-level=warn
```

La inicialización de módulos debe terminar correctamente antes de continuar. Se usan imágenes Odoo `20.0-20261102` y PostgreSQL `17.11-bookworm`. PostgreSQL solo es accesible dentro de la red del proyecto; Odoo se publica en loopback, puerto 18069. Esta configuración HTTP es local, no un despliegue público.

La siguiente prueba prepara una cuenta técnica, establece la contraseña del administrador local desde `.local/odoo-admin.txt`, crea un producto de servicio de prueba y confirma una orden real por JSON-2:

```powershell
python deployment/verify_odoo.py
python deployment/check_anonymous_access.py
```

Cada ejecución de `verify_odoo.py` crea un comprador y una orden de prueba adicionales; no ejecutarla automáticamente al arrancar. La clave técnica generada dura un día y se guarda en `.local/odoo-integration.json`. Es un mecanismo de viabilidad local, no la provisión de credenciales de producción. Los secretos nunca se incluyen en Flutter, Git ni capturas.

La cuenta técnica usa Ventas/usuario, Inventario/usuario y Creación de contactos. Los grupos estándar conceden más que las operaciones expuestas por nuestra futura API; el diseño definitivo de permisos y su revisión siguen pendientes. La API debe validar propietario y limitar operaciones, aunque Odoo acepte la cuenta técnica.

## Uso cotidiano

Encender, sin crear nuevos datos de prueba:

```powershell
docker compose -f deployment/compose.yaml up -d --wait db
docker compose -f deployment/compose.yaml up -d odoo
docker compose -f deployment/compose.yaml ps
```

Abrir [Odoo local](http://127.0.0.1:18069/web/login). El estado `running` del contenedor no garantiza que la aplicación haya terminado de cargar. Para diagnosticar:

```powershell
docker compose -f deployment/compose.yaml logs --tail 60 odoo
```

Apagar conservando los datos:

```powershell
docker compose -f deployment/compose.yaml stop
```

No utilizar `down -v`: elimina los volúmenes y sus datos. No se han creado respaldos automáticos.

## Dominio y rutas móviles

`mobile/lib/shared/http/api_endpoint.dart` centraliza origen, prefijo y construcción de URI. Sus pruebas usan dos dominios y prefijos diferentes, y rechazan credenciales incrustadas, rutas que escapan del prefijo y HTTP sin permiso explícito de desarrollo.

Todavía no está conectado al arranque de la aplicación ni a una API .NET. La configuración de compilación mediante `--dart-define` se añadirá en esa composición; cambiarla puede exigir reconstruir una app ya instalada. No equivale a migración automática de dominio. La configuración del proxy y HTTPS público sigue pendiente.

## Evidencia del 12 de noviembre de 2026

- Inicialización de Odoo y módulos: aprobada.
- Primera creación de contacto: rechazada con 403; se identificó el permiso específico faltante y se corrigió la provisión de la cuenta técnica.
- Repetición JSON-2: producto 1 leído; orden 1, `S00001`, estado `sale`, total 14.38 calculado por Odoo. Informe local sin secretos: `artifacts/odoo-viability.json`.
- Rol PostgreSQL `ecommerce_odoo`: `rolsuper=false`, `rolcreatedb=false`, `rolcreaterole=false`.
- `python deployment/check_anonymous_access.py`: petición sin clave rechazada con 401. El primer intento quedó bloqueado por los permisos de red del entorno de ejecución; la repetición con acceso local autorizado aprobó.
- `flutter test`: cuatro pruebas de URI aprobadas. `flutter analyze`: sin problemas.
- No se ha probado todavía el recorrido .NET → Odoo (PA-05), el móvil completo (PA-06), inventario, concurrencia ni recuperación de pedidos inciertos. La interfaz Flutter sigue siendo el scaffold inicial.

Odoo emitió avisos de directorio opcional `/mnt/extra-addons` ausente y `markdown2` no instalado; no impidieron esta prueba, pero no se considera comprobada la representación de Markdown. El primer comando utilizó `--without-demo=all`, aceptado con advertencia como verdadero; la guía usa el booleano explícito.

## Catálogo .NET: primer recorrido del servidor

El 12 de noviembre se crearon los cuatro proyectos de producción bajo `backend/src`: Domain contiene el producto público, Application el contrato y caso de uso, Infrastructure el adaptador JSON-2 y WebApi la composición HTTP. Domain/Application no dependen de ASP.NET ni de Odoo.

`GET /api/products?offset=0&limit=20` consulta productos activos habilitados para venta, con orden estable por ID. Offset admite 0–10000 y limit 1–50. Devuelve precio orientativo; todavía faltan moneda, categorías, detalle, imagen y configuración explícita de productos publicados para el canal móvil. No considerar completo RF-01.

La API requiere configuración `Odoo__BaseUrl`, `Odoo__Database`, `Odoo__ApiKey`. HTTPS es obligatorio salvo loopback HTTP en Development. No se siguen redirecciones con la clave y cada consulta dispone de 15 segundos. Las cancelaciones de cliente se propagan. Los errores conocidos del proveedor se traducen a 503 sin incluir su cuerpo. No se expone ningún endpoint de escritura.

Para repetir la comprobación local, con Odoo encendido y la clave local vigente:

```powershell
dotnet build backend/src/ECommerce.WebApi --disable-build-servers
python deployment/check_catalog_api.py
```

El comprobador inicia la API solo durante la prueba, lee la clave del archivo local sin imprimirla, comprueba el producto real y el rechazo 400 de paginación inválida, y termina su propio proceso. Resultado: aprobado; producto 1 recibido desde .NET con precio orientativo 12.50. Build: cero errores y advertencias. El primer intento de compilación restringida no completó; se repitió correctamente con acceso al SDK. El primer intento HTTP se inició antes de existir el binario y no se considera aprobado.

Pendientes: pruebas aisladas de adaptador y caso de uso, fallo real de proveedor, OpenAPI, límites de tráfico, selección del catálogo público, autenticación y publicación. Esta prueba cubre la consulta .NET → Odoo; PA-05 también exige creación de pedido desde .NET y sigue pendiente.

## Capas de catálogo Flutter: 12 de noviembre de 2026

Se implementaron Product en Domain, CatalogRepository y ListProducts en Application, y HttpCatalogRepository en Infrastructure. Se añadió http 1.6.0 y su lockfile. El cliente es inyectado; su propietario deberá cerrarlo al terminar el ciclo de vida. Timeout de espera: 20 segundos; no hay reintento automático. El timeout de Future no garantiza cancelar el transporte: esa cancelación sigue pendiente antes de búsquedas interactivas.

`bootstrap/api_configuration.dart` obtiene API_BASE_URL mediante dart-define; HTTPS por defecto, HTTP solo con opt-in explícito fuera de release. Construye rutas conservando prefijo. Esta función aún no se invoca desde main ni existe la pantalla de catálogo: la UI sigue siendo el scaffold.

Resultado `flutter test`: ocho pruebas aprobadas en total. PA-02 automatizada con doble: productos y fallo del repositorio aprobados; se comprobó además que paginación inválida no invoca repositorio. Adaptador con MockClient: prefijo, parámetros, UTF-8, lista vacía válida, error 503 y payload inválido. Son pruebas aisladas, no PA-06 ni un recorrido Android real. PA-01 sigue pendiente.

## Pantalla y carrito: 12 de noviembre de 2026

La composición Flutter ahora consume API_BASE_URL y crea/cierra el cliente HTTP. La pantalla consulta catálogo, distingue carga/error/vacío, permite reintento y paginación. No presenta botones de compra aún. No hay imágenes ni marca generada incorporadas. Se añadió permiso INTERNET a Android. La paleta provisional se documenta en DESIGN.md; neón/fosforescencia prohibidos por el usuario y los futuros logos/imágenes requieren revisión antes de incorporarse.

Carrito de dominio: combina líneas por ID, permite actualizar/quitar, subtotal y total orientativos; lista externa inmutable. Límite provisional de entrada 1–999 unidades para acotar interacción, independiente del stock: no afirma disponibilidad ni reserva. Debe reconciliarse con el contrato de pedidos y las reglas Odoo. No está conectado aún a la pantalla, no persiste y no confirma pedidos.

`flutter test`: 12 pruebas aprobadas, incluyendo PA-01 y PA-02 aisladas y dos pruebas de widgets para carga/error/reintento/producto/vacío. La prueba de widgets no equivale a revisión visual en teléfono ni integración PA-06. La transición entre estados dura 160 ms y se elimina con disableAnimations; falta medirla en dispositivo. Referencias: FutureBuilder y red Flutter citados en investigación, más https://api.flutter.dev/flutter/widgets/MediaQuery/disableAnimationsOf.html para reducción de movimiento.

Análisis Flutter posterior: un aviso de llaves en validación del carrito corregido; repetición de flutter analyze sin problemas. La compilación Android se inició con JDK 25 y Gradle 9.3.1, todavía sin resultado final registrado. No declarar APK listo ni instalación móvil validada.

Bloqueo posterior: build Android falló por espacio insuficiente en C:, caché Gradle. Se conectó carrito a catálogo y se amplió prueba de widget para agregar/modificar/quitar; esa revisión NO está validada: flutter test falló copiando output.dill por disco lleno. Los 12 tests aprobados corresponden a la revisión anterior. No se borraron datos personales ni cachés compartidas. Es necesario liberar espacio antes de repetir análisis/tests/build. Los nuevos cambios de pantalla no se consideran terminados.

Recuperación de espacio autorizada por Andrés: retirados builds y caché .gradle-cache locales de otras prácticas Android, conservando fuentes y entregas. C: quedó con 4.09 GB libres en la medición posterior. Repetición flutter test --concurrency=1: 12 aprobadas, incluido recorrido de carrito desde catálogo. flutter analyze: sin problemas. APK sigue pendiente: índice global journal-1/file-access.bin quedó corrupto tras agotarse el disco; se detuvo daemon 9.3.1 y se renombró únicamente ese índice para regenerarlo, sin eliminar dependencias compartidas.

## Ejecución manual y procesos

Por petición del usuario, no se añaden watchers, tareas de arranque, builds automáticos al abrir el repositorio ni limpieza automática. Compilar solo cuando sea necesario verificar cambios de código/configuración/dependencias o se solicite expresamente; conservar salidas incrementales, sin ejecutar clean rutinariamente. Una invocación explícita puede regenerar archivos si faltan o cambia el SDK; no se promete que el sistema nunca escriba caché.

Compilación manual:

```powershell
./deployment/Build-Android.ps1 -ApiBaseUrl https://tu-dominio.example/api -JavaDirectory 'C:\Program Files\Android\Android Studio\jbr'
```

El dominio del ejemplo debe sustituirse por el servidor real. El APK de depuración compilado durante la verificación usa shop.example, dominio ilustrativo: no conecta con un comercio publicado ni es el artefacto de entrega.

Gradle queda con org.gradle.daemon=false: puede crear un worker de un uso que termina al finalizar. Kotlin compila dentro de ese proceso (in-process), evitando un daemon independiente persistente. Esta nueva configuración aún requiere verificar una compilación futura; no se recompiló solo por documentarla. Fuentes: https://docs.gradle.org/current/userguide/gradle_daemon.html y https://kotlinlang.org/docs/compiler-execution-strategy.html.

Se cerraron los procesos identificados de la compilación (Gradle 23644 y Kotlin 2960). No se cerraron los servicios Dart del editor ni procesos ajenos. Los dos contenedores exclusivos del proyecto se detuvieron conservando volúmenes; arranque/parada manual según los comandos anteriores. Docker Desktop no se cerró porque puede alojar otros proyectos. El comprobador de API ahora fuerza el cierre de su propio hijo si no termina tras el plazo, y cierra el archivo de log en finally.

Resultado de la compilación anterior: APK debug creado correctamente, 204 segundos; instalación, funcionamiento en teléfono y publicación siguen pendientes.

Catálogo con moneda: contrato .NET incluye currency desde currency_id de Odoo. Consulta real aprobada: producto 1, 12.50 USD. Compilación .NET sin errores/advertencias, con --disable-build-servers. Contenedores detenidos en finally. Flutter exige moneda no vacía en respuestas nuevas y la muestra junto al precio. El carrito todavía necesita validar/representar moneda en todos sus importes antes de considerarlo completo.

Carrito: importes de línea/total muestran moneda; regla rechaza monedas distintas sin mutación. Suite inicial: 12 aprobadas y un fallo de expectativa del widget, corregido especificando USD; repetición de ambos widgets aprobada. Endpoint GET /api/products/{id}: implementado con caso de uso propio y consulta compartida. Prueba inicial de inexistente falló; añadido control explícito del ID recibido. Repetición real de catálogo, detalle existente, inexistente 404 y paginación 400 aprobada. Causa precisa de respuesta inicial pendiente de análisis; no se declara cerrado el diagnóstico. Build .NET sin errores/advertencias. UI de detalle y categorías siguen pendientes.

Detalle Flutter: ProductReader/FindProduct, adaptador con parseo compartido y control de ID, pantalla ProductPage y navegación Ver detalle. 404 se distingue de fallo de proveedor; no se incluyen imágenes ficticias ni descripción inventada. Falta descripción real, imágenes y categorías. Se añadió prueba aislada de detalle válido/404/ID distinto; recorrido en dispositivo aún pendiente. Se conserva Future en initState según documentación oficial FutureBuilder ya investigada.

Categorías: listado /api/categories y categoryId opcional implementados en backend con transporte compartido. Fuente Odoo20 product_template.py: categ_id referencia product.category. Build correcto. Integración real FALLIDA: filtro de categoría inexistente no devolvió lista vacía. No conectar selector ni declarar RF-02 aprobado hasta diagnosticar petición/respuesta. Contenedores detenidos en finally. Listado limitado provisionalmente a 100, paginación definitiva pendiente.

Filtro categorías corregido preparando JSON antes de SendAsync (LoadIntoBufferAsync). Repetición contra Odoo: categorías, categoría inexistente vacía, categoría inválida 400, detalle existente/inexistente y paginación aprobados. Build sin errores. Registro temporal de cuerpos retirado; API hija y contenedores cerrados. Selector Flutter y categoría válida con fixture específico siguen pendientes.

Categorías Flutter: entidad/caso de uso/adaptador, selector desde API, categoría exacta enviada como categoryId y reinicio de página. Pruebas existentes: 14 aprobadas; nueva prueba de mapeo y transmisión de categoría aprobada junto con las otras tres del adaptador. Avisos de llaves corregidos. Límite provisional de 100 categorías continúa; no declarar escenario de más de 100 aprobado. Falta prueba de widget seleccionando categoría y recorrido real en Android. No se han añadido procesos persistentes.

Selector desde widget: prueba aprobada de selección, envío al caso de uso y página 0. Suite completa 16 aprobadas, análisis sin problemas. Descripción comercial description_sale añadida a contrato .NET y pantalla Flutter; vacío no inventa contenido. Build .NET aprobado. Primera integración tras reiniciar contenedores recibió 503; registros de Odoo seguían cargando módulos, diagnóstico de readiness pendiente. No marcar integración de descripción aprobada por pruebas aisladas.
Repetición con Odoo cargado: integración aprobada; descripción vacía real preservada, filtros y detalle comprobados. API temporal y contenedores detenidos. Falta sustituir espera fija por readiness funcional con plazo antes de considerar reproducible el arranque.

Readiness del comprobador: reemplazada espera fija por consulta real de catálogo con plazo de 60 segundos, reintenta solo 503/conexión, detecta salida prematura de API y mantiene cierre en finally. Verificación real desde contenedores detenidos aprobada, sin sleep fijo; entorno cerrado. Añadido proyecto xUnit de regresión del transporte/filtro; no equivale a PA-03/PA-04, que siguen pendientes de implementar casos de pedido y autorización.

Pedidos Application: cuatro pruebas .NET aprobadas en total (incluye regresión Odoo, PA-03, PA-04 y rechazo anónimo). No existen aún adaptador real IOrders, persistencia de idempotencia, identidad autenticada ni endpoint de pedido registrado. Los límites 100 líneas/999 unidades son provisionales y deben concordar con contrato móvil/Odoo. Reglas aisladas no equivalen a RF-04/05/06 completados. Procesos de test terminados.

Autenticación Flutter TDD: contrato Session redacta toString; adaptador de login HTTP con prefijo configurable, credenciales solo en cuerpo, espera acotada, distinción rechazo/429/indisponibilidad y validación de tokens recibidos. Dos pruebas rojas observadas con stub UnimplementedError antes de implementar, luego verdes; stub sustituido. Pruebas aisladas con MockClient, no afirmar login móvil real ni pantalla implementada. Sesión solo objeto en memoria por ahora; persistencia segura y UI pendientes. Instrucción de continuidad y TDD registrada en AGENTS.md.

Login móvil: prueba de widget escrita antes de implementación, fallo observado con pantalla provisional; implementados validación de entrada, contraseña oculta, control de envío pendiente y mensaje de credenciales rechazadas. Prueba verde. Conectada ruta de acceso desde catálogo al adaptador HTTP. Sesión en memoria, eliminación local explícita (no revocación remota); persistencia segura, registro móvil e integración Android siguen pendientes. No se afirma RF-04 completo. Nueva instrucción del usuario: servicios de desarrollo necesarios pueden mantenerse activos hasta finalizar proyecto.

Migraciones de identidad (TDD): prueba roja observada antes de existir migraciones. InitialIdentity generada con EF10.0.15; prueba real SQLite aplica migración, inserta cuenta, abre otro contexto y aplica otra vez sin perder usuario. Cinco pruebas aprobaron antes de separar; SQLite ahora en ECommerce.IntegrationTests, cuatro unitarias permanecen en ECommerce.UnitTests. Registro/login/refresh/logout de caja negra siguen aprobados con MigrateAsync. EnsureCreated retirado de inicialización. Archivo anterior buyers-development.db conservado; comprobador usa buyers-migrated-development.db para no aplicar migraciones encima de una base sin historial. Migración de una base heredada con cuentas aún requiere procedimiento explícito, sin borrado silencioso. Herramienta local dotnet-ef fijada en dotnet-tools.json. Fallo EF reparado al restaurar 187 archivos ausentes de paquetes originales, hashes verificados, y regenerar metadatos NuGet de Infrastructure; los avisos NU1701 desaparecieron. No recreado AGENTS.md.

Registro durable de compras, TDD: pruebas rojas observadas antes de BeginAsync y transiciones. Tabla técnica OrderOperations migrada, PK compuesta OwnerId/OperationId, huella de contenido, Pending/Unknown/Confirmed e ID externo. Begin inserta atómicamente y resuelve únicamente conflictos únicos SQLite; no usa lock en memoria. Prueba real concurrente: una adquisición entre dos conexiones, reintento durable no adquiere, cambio de huella rechaza, propietario distinto aislado. Unknown sobrevive reapertura; Confirmed conserva ID y no retrocede a Unknown ni admite otro ID. Resultado: 3 pruebas IntegrationTests y 4 UnitTests aprobadas, sin advertencias. Esto NO prueba todavía idempotencia de compra de extremo a extremo: faltan huella canónica de solicitud, reconciliación y adaptador Odoo, asociación de comprador y endpoint/UI de pedido. No exponer operación de compra hasta probar esos límites. Referencias: https://learn.microsoft.com/en-us/ef/core/saving/concurrency y https://www.odoo.com/documentation/20.0/developer/reference/external_api.html (cada llamada JSON-2 es una transacción independiente).

Coordinación de pedidos (TDD): dos pruebas rojas observadas antes de implementar CoordinatedOrders. Se genera huella SHA-256 de versión y líneas ordenadas, se adquiere operación durable y se marca Unknown antes de invocar ERP. Reintento incierto solo reconcilia; sin resultado verificable produce OrderPendingException y nunca repite creación. Caso con respuesta perdida tras efecto remoto: un único create, posterior resolución y confirmación del ID existente. Resultado: 6 UnitTests y 3 IntegrationTests aprobadas, sin advertencias. Los dobles de IRemoteOrders solo viven en tests. No existe aún el adaptador real ni endpoint de compras registrado: faltan asociación segura comprador/contacto, creación/confirmación/reconciliación en Odoo, verificación de precios/stock/concurrencia y prueba de extremo a extremo. No considerar RN-05 completo solo por esta coordinación aislada. Ampliar la huella al agregar dirección/condiciones comerciales al contrato.

Adaptador real de pedidos: transporte OdooRpc compartido conserva Content-Length, prefijos, bearer y base, sin reintentos ni trazas del proveedor. TDD: cuatro pruebas rojas antes de implementación, luego 10 unitarias aprobadas; adaptador OdooRemoteOrders probado después con contacto servidor, precio no aceptado del móvil y referencia ajena denegada (12 unitarias). Consulta de productos vigentes antes de crear; create con todas las líneas en una llamada; confirmación con action_confirm y lectura posterior. Resolve busca referencia exacta/partner; encuentra borrador y puede confirmar sin crear otro. IOdooBuyerDirectory productivo aún pendiente: no se expone endpoint de compras. No afirmar protección de stock concurrente ni atomicidad entre create y confirm.
PA-05 automatizada: deployment/check_live_orders.py ejecutó prueba explícita con Odoo real, contacto de prueba real sin correo y producto de servicio real. Se pierde respuesta después de confirmar, se abre otro contexto SQLite, se reintenta y se confirma un único sale.order por referencia. Resultado: 1 aprobada, evidencia en artifacts/odoo-order-reconciliation.json. Fixture de asociación de contacto solo en tests, no simula Odoo. Prueba live se omite explícitamente sin ECOMMERCE_LIVE_ODOO=1, nunca contar omisión como aprobación. Servicios necesarios permanecen activos según instrucción actual del usuario. La clave técnica local dura un día; renovar provisión si expira antes de futuras pruebas.

## Asociación productiva de comprador y rechazo durable (12-11-2026)

SqliteOdooBuyerDirectory vincula IdentityUser con res.partner mediante una clave propia `mobile-buyer:{ownerId}`. No busca por correo ni asigna contactos ERP existentes por un dato que el usuario pueda escribir. La tabla BuyerLinks tiene dueño único, contacto único y FK restrictiva a Identity. La reserva se confirma en SQLite antes de llamar a Odoo; un reintento consulta la referencia y no crea otro contacto cuando el resultado anterior es incierto. No se envía correo al contacto durante esta provisión.

TDD: la prueba concurrente falló inicialmente con NotImplementedException; después pasó con SQLite real y transporte aislado. También pasó recuperación tras pérdida de respuesta. Suite de integración local: 6 aprobadas y 1 live omitida explícitamente. Ejecución separada `python deployment/check_live_orders.py`: 1 aprobada contra Odoo real, ahora usando la asociación productiva en lugar del fixture SeededBuyer. Crea un contacto y pedido de prueba reales; no ejecutarlo como arranque normal.

Rechazo de pedido: prueba roja observada porque el reintento devolvía Pending en lugar de Rejected. Añadida persistencia de rechazo definitivo previo a crear en Odoo; no permite degradar Confirmed ni convertir Rejected en Confirmed. 13 unitarias aprobadas; persistencia/reinicio comprobados en integración. Un fallo de transporte continúa siendo incierto, nunca se etiqueta como rechazo definitivo.

Límites: la reserva de contacto sin contacto remoto visible puede necesitar reconciliación operativa si el proceso muere antes del envío; no se reintenta crear a ciegas. Este avance no resuelve la atomicidad entre create/action_confirm de Odoo ni la reserva concurrente de stock. Checkout todavía no se expone públicamente. La UI Android completa, imágenes, historial y despliegue final siguen pendientes.

Ampliación de regresión: respuestas de creación `{}` y `[]` produjeron inicialmente excepciones de estructura JSON. Se añadieron comprobaciones explícitas de tipo, cardinalidad e ID; ahora se conserva el resultado incierto y se recupera el contacto por referencia en la siguiente solicitud. Resultado final de la suite local: 8 aprobadas y 1 live omitida; live aprobada por separado antes de este cambio de parseo. No se repitió la creación real sin necesidad.

## Checkout atómico dentro de Odoo (12-11-2026)

Se añadió `odoo/addons/mobile_checkout`, extensión Python de Odoo; la API propia continúa en ASP.NET Core/C#. No es un segundo backend ni accede .NET a las tablas de Odoo. La documentación JSON-2 recomienda un método dedicado cuando varias operaciones deben compartir transacción: https://www.odoo.com/documentation/20.0/developer/reference/external_api.html.

El método valida líneas e identidad técnica, calcula huella del carrito, usa restricción única de operación y ejecuta ORM create + action_confirm + reserva dentro de savepoint. Si no puede reservar todo lo almacenable, revierte el pedido. Odoo mantiene precios/impuestos y stock físico; se reserva, no se registra una entrega ficticia. Consumibles no rastreados y servicios no equivalen a stock físico.

TDD: tres pruebas Odoo fallaron primero con NotImplementedError; después aprobaron confirmación/reserva, falta de stock sin pedido parcial y reintento estable/cambio de carrito rechazado. Prueba .NET del adaptador falló con las llamadas antiguas; se cambió CreateAsync al método único y las 13 unitarias aprobaron.

Prueba HTTP concurrente detectó sobre-reserva real pese a movimientos assigned: dos transacciones reservaron la misma unidad (quants separados, free_qty negativo). Se añadió bloqueo de productos y quants mediante try_lock_for_update del ORM Odoo20. Repetición aprobada: una confirmación, una compra rechazada/ocupada, un único pedido persistido, stock físico 1 y libre 0, reintento mismo ID. Evidencia: artifacts/stock-concurrency.json. Este resultado cubre dos llamadas móviles en este almacén/configuración; no demuestra todas las rutas, lotes, multiempresa ni cambios simultáneos por módulos externos.

El servicio necesita tanto el volumen de addons como --addons-path; la primera prueba HTTP detectó que faltaba esa ruta y se corrigió compose. Servicios vuelven a quedar activos. La prueba crea fixtures identificados; el intento que detectó la carrera conserva sus registros para diagnóstico. No se borraron pedidos para ocultar el fallo.

Pendientes de esta extensión: clasificar rechazo frente a ocupación transitoria en el contrato .NET, recuperación de operación sin pedido tras rollback, prueba de permisos negativos, concurrencia de misma clave por HTTP, aceptación de precios vigentes y ampliación de rutas de inventario soportadas. Checkout público todavía no se habilita.

Prueba manual reproducible (con servicio Odoo detenido durante actualización del módulo y restaurado después):

```powershell
docker compose -f deployment/compose.yaml stop odoo
docker compose -f deployment/compose.yaml run --rm --no-deps odoo odoo --config=/run/secrets/odoo_config --addons-path=/usr/lib/python3/dist-packages/odoo/addons,/mnt/extra-addons -u mobile_checkout --test-enable --test-tags /mobile_checkout --stop-after-init --no-http --without-demo=True --log-level=test
docker compose -f deployment/compose.yaml up -d --no-deps odoo
python deployment/check_stock_concurrency.py
```

Para una base nueva usar -i mobile_checkout la primera vez. Las pruebas de transacción se revierten; el comprobador HTTP crea fixtures persistentes explícitos.

Regresión de servicios: primera integración .NET del nuevo método falló porque action_assign sobre pickings vacío produce UserError. Nueva prueba Odoo reprodujo el error; reserva ahora se invoca solo con transferencias presentes. Suite Odoo final: 4 escenarios aprobados (0 fallos/errores). Se restauró el servicio y se repitió la integración .NET; ver resultado más reciente antes de declarar aprobación. Python queda restringido a extensión nativa de Odoo y scripts de verificación; backend público y capas de aplicación continúan C#/.NET.
Integración .NET final de esta revisión: `python deployment/check_live_orders.py` aprobada, 1 prueba contra Odoo real tras corregir servicios. Sigue usando asociación Identity/contacto productiva y pérdida de respuesta después de crear para verificar reconciliación al mismo pedido. Los bloqueos agregados también estaban presentes en la suite Odoo de 4 escenarios aprobada.

## Resultados explícitos y recuperación completa de reintento (12-11-2026)

Contrato del addon: confirmed, rejected, busy y conflict. Solo resultados de negocio tipados se devuelven sin mensajes ERP; permisos se comprueban antes del wrapper y errores inesperados siguen siendo fallos de proveedor. Savepoint revierte todos los cambios antes de devolver un rechazo. Se verificó con pruebas primero fallidas y luego 6 escenarios Odoo aprobados, incluido público denegado. Referencia de seguridad: https://www.odoo.com/documentation/20.0/es_419/developer/reference/backend/security.html.

.NET interpreta los resultados en excepciones propias, sin comparar texto de UserError. Busy conserva operación pendiente y clave; Rejected persiste resultado definitivo. Resolve ya no confirma borradores heredados por una ruta que omita la reserva atómica. El contrato IRemoteOrders exige ahora idempotencia atómica del proveedor: si no hay resultado remoto, CoordinatedOrders puede volver a invocar el mismo método con la misma clave y huella. Este cambio reemplaza la restricción anterior de no volver a enviar bajo ninguna circunstancia, que ya no corresponde al proveedor implementado. No se aplica a otros endpoints Odoo genéricos.

TDD de recuperación: el escenario de fallo antes del envío falló porque nunca volvía a enviarse; se corrigió usando el método único con restricción de unicidad ERP. Resultado: 17 unitarias .NET aprobadas. Pruebas reales tras reiniciar contexto SQLite: 2 aprobadas, fallo antes de enviar y pérdida de respuesta después de confirmar, cada una con exactamente un pedido ERP. Evidencias separadas artifacts/odoo-order-reconciliation-True.json y -False.json.

Aceptación concurrente ampliada aprobada por HTTP: dos compradores por una unidad -> confirmed/busy, reintento del perdedor después de confirmar -> rejected; un solo pedido y stock físico 1/libre 0. Dos solicitudes simultáneas con la misma clave y posterior reintento -> mismo pedido único, sin doble reserva. Resultado artifacts/stock-concurrency.json. No interpreta HTTP 200 como compra confirmada: exige status confirmed explícito.

La previsión de precios aceptados, historial completo, cliente checkout, despliegue y recorrido Android continúan pendientes; estos avances no equivalen a la entrega completa. Servicios siguen activos, sin watchers adicionales.

## Historial: primera verificación de aislamiento (12-11-2026)

Se añadieron métodos de lectura Odoo para historial paginado y detalle en una sola transacción cada uno, filtrados por contacto asociado y prefijo de referencia de la cuenta. Incluyen fecha UTC, moneda, importe, estado comercial/facturación, líneas reales con precios/descuento/impuestos y transferencias reales. No se llama factura al pedido. Campos contrastados con fuente oficial https://raw.githubusercontent.com/odoo/odoo/20.0/addons/sale/models/sale_order_line.py.

TDD: prueba Odoo falló por método inexistente y luego aprobó; suite Odoo: 7 escenarios aprobados. Dos compradores con pedidos propios, detalle ajeno nulo, cantidades/importes desde Odoo y paginación vacía comprobados. Servicio restaurado. El núcleo .NET incorpora read models y casos de uso de historial con identidad actual, validación de paginación y defensa ante adaptador que devuelva dueño ajeno; la prueba inicial falló con NotImplementedException antes de implementarlos.

Pendiente inmediato: adaptador de historial en Infrastructure .NET, endpoints autenticados de lectura, caja negra con dos cuentas reales y pantallas Flutter. Estos métodos Odoo y pruebas de Application no prueban todavía el historial completo por Android.

## Historial .NET y caja negra (12-11-2026)

Infrastructure implementa IPurchaseHistory usando los métodos Odoo del módulo. Read models Domain preservan moneda, fecha UTC, estados, importes, descuentos, líneas y transferencias. Los casos de uso Application toman ICurrentBuyer, validan límites y niegan datos ajenos incluso si falla un adaptador. OdooOrderBoundary reutiliza traducción de errores ERP/JSON; cancelaciones solicitadas se propagan. La excepción de preparación de comprador se movió a Application, evitando que el handler HTTP dependa de una excepción de Infrastructure.

WebApi expone GET /api/orders y GET /api/orders/{id}, ambos RequireAuthorization y validación de security stamp existente. HttpCurrentBuyer obtiene NameIdentifier de la identidad autenticada; el cliente no suministra ownerId. Dato ausente/ajeno -> 404, entrada inválida -> 400, indisponibilidad -> 503, anónimo -> 401. Referencia: https://learn.microsoft.com/en-us/aspnet/core/fundamentals/minimal-apis/security?view=aspnetcore-10.0.

TDD: pruebas del adaptador y Application fallaron con stubs, y la caja negra falló al no existir endpoint protegido; después se implementaron. El detalle real devolvió 503 por descripción de línea vacía; se inspeccionó solo el fixture, se corrigió usando line.name o el nombre real del producto (sin inventar texto), y se redondeó price_tax con currency.round de Odoo. La regresión del módulo pasó de nuevo: 7 escenarios, 0 fallos/errores. Suite .NET: 23 unitarias aprobadas; 8 integración local aprobadas y live omitida explícitamente.

`python deployment/check_history_api.py`: aprobada con proceso .NET real, SQLite temporal, dos cuentas Identity y pedidos Odoo reales. Cada cuenta ve un pedido, su detalle/importes/líneas, ajeno 404, paginación vacía y límites 400; anónimo 401. `api_test_server.py` comparte arranque/readiness, llamadas JSON y cierre garantizado del hijo. check_identity_api.py reutiliza esa utilidad y volvió a aprobar alta, login, renovación, revocación y límite de tráfico. No hay procesos API de test pendientes ni watchers. Odoo y PostgreSQL permanecen activos.

Pendiente inmediato de diseño REST: la consulta actual usa GetPartnerAsync y puede provisionar contacto en primera lectura. Separar búsqueda de asociación sin creación de la preparación explícita de checkout antes de considerar estable el contrato público. Historial Flutter, cotización/aceptación de precio, checkout móvil, sesiones y resto de entrega continúan pendientes. No se habilitó POST /api/orders todavía.


## Fotografías de catálogo (verificación en curso)
Endpoint público de lectura `/api/products/{id}/image`, siempre limitado a productos activos y vendibles. Odoo 20 devuelve binarios JSON-2 como `content/size`; el adaptador comprueba tamaño declarado, máximo 512 KiB y cabecera PNG/JPEG/WebP. SVG y datos malformados no se sirven. Respuesta 404 para ausencia, 503 para fallo y `nosniff` para binarios. No se expone ni redirige a una URL autenticada del ERP.

Prueba manual: `python deployment/check_media_api.py`. Crea fixtures etiquetados mediante el administrador ORM local, prueba las lecturas con la cuenta restringida de integración y archiva los fixtures al terminar. No conceder permiso de escritura de productos a la integración solo para facilitar una prueba. Flutter compone la ruta desde el dominio/prefijo configurados y muestra un estado distinto para ausencia y error. Verificado contra Odoo real tras corregir content/size: binario PNG, producto no vendible e inactivo ocultos, ausencia 404 e ID inválido 400. Evidencia local: artifacts/media-acceptance.json. Se archivaron los cuatro fixtures al terminar; la cuenta de integración conservó permisos restringidos.


## Recorrido de interfaz Android, 2026-11-13
Comando manual `python deployment/run_android_integration.py --flow shopping`, aprobado con catálogo de Odoo real y sin credenciales de comprador en este flujo. Verifica barra de navegación, cantidad, gesto para quitar, Deshacer y conservación del carrito. `--flow history` mantiene el recorrido de cuenta/historial separado. Cada flujo guarda su resultado en `artifacts/android/integration-{flujo}.json`; los resultados de captura no sustituyen la inspección visual. El escenario no confirma compras ni aprueba PA-06 completo.

El proceso ahora separa compilación (hasta 1200 s), instalación ADB no streaming (120 s) y driver (360 s). Verifica el hash del APK instalado antes de usar el binario en el driver; no escribe cachés internas ni altera el SDK. La ejecución inicial alcanzó 600 s durante instalación, y otra falló por seleccionar ambiguamente el Dismissible del producto y del aviso; el localizador se corrigió por clave de fila y se repitió con éxito.

Renovación local explícita de clave caducada: `python deployment/renew_development_key.py`; después reiniciar API. Conserva usuario y permisos, no toca contraseña administrativa ni crea pedidos. Es desarrollo local, no política productiva de secretos.

## Cotización real y aceptación protegida, 2026-11-13

`POST /api/checkout/quote` requiere comprador autenticado y líneas válidas. Odoo calcula precios e impuestos con un pseudo-registro: no guarda borradores ni reserva existencias. La API devuelve moneda, precisión, importes y un token Data Protection de diez minutos ligado al comprador, carrito ordenado y firma de precios; no devuelve la firma sin protección. La respuesta no se almacena en caché.

TDD observado: cuatro pruebas ERP fallaron por ausencia de `mobile_quote`; después pasaron los doce escenarios del módulo. Las pruebas Application/adaptador y aceptación criptográfica también fallaron antes de crear sus implementaciones. Resultado actual: 36 unitarias .NET; 17 integración aprobadas y una prueba live omitida explícitamente. Las pruebas criptográficas comprueban alteración, otra cuenta, carrito cambiado, vencimiento y propósito diferente.

Compilación aislada para no bloquear la API de desarrollo en ejecución:

```powershell
dotnet test backend/tests/ECommerce.IntegrationTests --artifacts-path artifacts/dotnet-acceptance --verbosity quiet
python deployment/check_quote_api.py
```

La caja negra pasó contra API y Odoo reales: anónimo denegado, tres carritos inválidos rechazados, cotización nativa con aceptación protegida y ningún pedido creado. Evidencia: `artifacts/quote-api-acceptance.json`. El proceso API temporal se cierra en `finally`; la API de desarrollo existente no se reinicia ni cambia automáticamente. Este avance todavía no habilita confirmación HTTP ni checkout Flutter. Falta persistir la aceptación en la coordinación idempotente para recuperar resultados después de que venza el token, y configurar claves Data Protection persistentes para despliegue.

### Avance posterior: confirmación HTTP real

Ya existen `POST /api/checkout/confirm` y `GET /api/checkout/operations/{guid}`, ambos autenticados y sin caché. Confirmar exige token de aceptación válido ligado a comprador/carrito; la firma se incorpora al fingerprint persistido y llega a Odoo. Una operación con otro carrito o aceptación entra en conflicto. La consulta de resultado no requiere token de cotización, no crea pedidos y solo lee operaciones del comprador autenticado; reconcilia el resultado real y guarda una confirmación recuperada.

`python deployment/check_checkout_api.py` aprobó con Odoo real: confirmación, misma clave/mismo pedido, token alterado, comprador ajeno, carrito cambiado, cambio de precio con rollback y total nativo igual al aceptado. `artifacts/checkout-api-acceptance.json` registra la evidencia. Se canceló el único pedido de prueba y se archivó su producto de servicio etiquetado. No se transfirió inventario. La utilidad administrativa de fixtures se comparte con las pruebas de imágenes; no se amplían permisos de la integración.

Suite unitaria actual: 40 aprobadas. Sigue pendiente el caso de operación incierta **sin pedido encontrado y token ya vencido**: la consulta puede recuperarla si Odoo terminó, pero todavía falta conservar la aceptación inicial de forma durable para reintentar con seguridad cuando el envío original no llegó. No debe abrirse otra operación para eludir ese estado incierto. Checkout Flutter, prueba Android de compra, claves persistentes y resto de requisitos permanecen pendientes.

### Recuperación durable implementada posteriormente

La migración `PersistAcceptedOrder` añade firma aceptada y tabla relacionada de líneas, sin borrar operaciones anteriores. `POST /api/checkout/operations/{guid}/retry` requiere autenticación y una operación propia ya existente con aceptación guardada. No recibe un carrito ni otro precio; reutiliza `CreateOrder` y el mismo coordinador. Por eso puede recuperar una operación previamente aceptada aunque el token inicial ya no esté disponible. Una clave ausente o ajena devuelve 404; registros antiguos sin aceptación verificable no se convierten en nuevas compras.

Evidencia: 42 unitarias aprobadas; suite de integración local: 18 aprobadas y live omitida explícitamente antes de añadir la comprobación de actualización. Las dos comprobaciones de persistencia/actualización pasaron después. `python deployment/check_live_orders.py` ejecutó explícitamente las dos pruebas Odoo reales: fallo antes del envío y pérdida de respuesta después de crear; tras reconstruir el contexto desde SQLite, ambas recuperaron exactamente un pedido usando la aceptación guardada y sin token de cotización. Los fixtures fueron cancelados/archivados al finalizar. `check_checkout_api.py` también aprobó el reintento HTTP sin token y el rechazo de operaciones ausentes/ajenas. Este avance resuelve el pendiente de recuperación descrito en el párrafo anterior; no completa todavía el checkout Flutter ni la configuración productiva de claves.

### Cliente Flutter de checkout, aún sin pantalla de compra

`HttpCheckout` implementa cotización, confirmación, consulta y reintento sobre la API propia y conserva su prefijo de despliegue. El servidor sigue siendo quien calcula y firma los importes. Confirmación perdida o malformada se representa como operación pendiente, nunca como éxito ni como permiso para crear otra clave. Reintentar envía únicamente la operación existente, sin otro carrito o token. Autorización, límite de tráfico, revisión de aceptación y rechazo definitivo tienen resultados distintos.

TDD: los contratos inicialmente fallaron por ausencia del cliente. Una prueba posterior detectó que `.timeout` abandonaba la respuesta sin cancelar la petición; se sustituyó por `AbortableRequest` y pasó la comprobación de cancelación. El cliente no sigue redirecciones, aborta a los veinte segundos y limita a 256 KiB los datos recibidos. El lector estricto de JSON se comparte con el historial. Estas son pruebas unitarias de transporte con dobles controlados; no sustituyen una compra Android real. Falta conectar la pantalla y persistir la intención en el móvil antes de enviar, además de sesiones/carrito persistentes y los demás requisitos.

Fuentes: [HTTP autenticado y envío en Flutter](https://docs.flutter.dev/cookbook/networking/send-data), [Client y pruebas del paquete oficial http](https://pub.dev/documentation/http/latest/), [cancelación con AbortableRequest](https://pub.dev/documentation/http/latest/http/AbortableRequest-class.html).

Verificación posterior de este cliente: `flutter test --no-pub` aprobó las 54 pruebas; `flutter analyze --no-pub` terminó sin incidencias. Incluye timeout/cancelación, conservación de la operación, rechazo definitivo, códigos 401/429/409, operación ajena en respuesta e intento de ruta inválida sin enviar tráfico. No se ejecutó todavía una compra Android con este cliente nuevo.

### Intención local durable y arranque tras apagar Windows, 2026-11-14

Se añadió `sqflite` 2.4.6 para guardar una intención activa por comprador y servidor, con líneas en una tabla relacionada. No se guardan contraseñas ni tokens en estas tablas. La reserva se confirma en SQLite antes del primer envío HTTP; otra reserva concurrente conserva la primera clave. Limpiar exige también el identificador exacto de operación para que una respuesta antigua no borre otra intención. SQLite se configura con claves foráneas y sincronización FULL. Las pruebas de escritorio usan SQLite real mediante `sqflite_common_ffi`, no una base simulada.

`PurchaseConfirmation` conserva esa intención ante resultados inciertos, bloquea envíos simultáneos, impide reemplazar un carrito pendiente diferente y exige resultado terminal para reconocer su cierre. Una cotización vencida no reserva ni envía. Los identificadores productivos se generan con `Random.secure()` y formato UUIDv4 de RFC 9562; la validación del identificador se comparte con el cliente HTTP. Las nueve pruebas específicas y el analizador pasaron. Falta conectar esta persistencia al arranque Android y a la pantalla de checkout; todavía no afirmar recuperación tras cierre de la app completa.

Después de que el usuario apagase el equipo se comprobó el estado real, sin reutilizar los antiguos identificadores de proceso. Se arrancaron Docker Desktop y un único AVD `Andres_Phone`, luego solo los contenedores `db`/`odoo` de este proyecto. Se compiló la API actual (cero advertencias/errores) y se inició con `Run-DevelopmentApi.ps1`, aplicando sus migraciones locales. Verificado: PostgreSQL saludable, Odoo HTTP 200, API HTTP 200, catálogo real HTTP 200 y un producto recibido, Android `sys.boot_completed=1`. La clave local todavía estaba vigente y no se rotó innecesariamente. NorthWind, CTT y SQL Server de otros proyectos no se iniciaron.

Fuentes de persistencia: [sqflite](https://pub.dev/packages/sqflite), [limitaciones de shared_preferences para datos críticos](https://pub.dev/packages/shared_preferences), [UUIDv4 RFC 9562](https://www.rfc-editor.org/rfc/rfc9562.html#section-5.4), [Random.secure](https://api.dart.dev/dart-math/Random/Random.secure.html).


### Capas por funcionalidad y compra conectada, 2026-11-14

Se releyó el PDF original de siete páginas desde su ubicación actual en Proyecto Odoo/Enunciados. Sus apartados 6 y 10 admiten organización equivalente con las cuatro capas demostrables. Flutter se reorganizó por catalog/cart/account/orders, con capas internas y tests correspondientes. Los cuatro proyectos .NET permanecen separados. `CatalogView` posee carga/filtros/paginación y `StorefrontPage` navegación/acciones compartidas; sus ocho pruebas de navegación pasaron. El recorrido Android shopping con catálogo Odoo real también pasó después de la migración de carpetas, antes de conectar el checkout actual.

`PurchaseComposition` conecta el cliente HTTP real y SQLite local privada, identificando al comprador por /auth/me. El carrito abre acceso si hace falta, luego revisión y recuperación de la intención existente. Tras reconocer una confirmación, consume solo las cantidades compradas y preserva otros artículos. Cantidades inválidas no producen mutación parcial. Hay una única acción de revisión; con carrito vacío permite comprobar una compra pendiente y explica cuando no existe ninguna.

TDD: las nuevas pruebas de consumo fallaron por ausencia del método antes de implementarlo. La recuperación vacía falló por falta del mensaje antes de corregir la vista. Las cinco pruebas específicas del carrito pasaron; la suite general aprobó 71 casos antes de añadir las dos pruebas nuevas de conexión/estado vacío. Posteriormente las cinco pruebas de checkout (incluido acceso desde Storefront, confirmación y consumo) pasaron, y el analizador quedó sin incidencias. Las pruebas de conexión entre pantallas usan dobles de red y almacenamiento: NO prueban compra Android real ni recuperación completa tras matar el proceso. Esa aceptación sigue pendiente, junto a persistencia segura de sesión y carrito.

Fuente de separación y composición: https://docs.flutter.dev/app-architecture/recommendations .


### Ejecutor Android de confirmación perdida

Ejecución manual: `python deployment/check_android_checkout.py`. Requiere API local en 18083, Odoo en 18069, Docker y el emulador `emulator-5554`. Crea producto de servicio y comprador de aceptación propios; obtiene la cotización real; arranca un proxy HTTP de prueba limitado a loopback 18089. El proxy reenvía la petición real a .NET y corta únicamente la primera respuesta 200 de confirmación, después de que Odoo haya creado el pedido. No reemplaza respuestas de catálogo, identidad ni ERP por datos simulados. La app debe mostrar pendiente y recuperar mediante la clave conservada. Tras el recorrido, el ejecutor consulta Odoo para exigir exactamente una orden y el importe aceptado, antes de cancelar sus órdenes y archivar su producto en finally. El proxy y los datos temporales se cierran/eliminan incluso si falla la aceptación.

Las credenciales temporales son de un comprador exclusivo de prueba; nunca se incluyen credenciales Odoo en Flutter. El flujo se compila solo como integración Android de depuración y no es un APK de distribución. Evidencias esperadas: `artifacts/android/integration-checkout.json`, `checkout-native-verification.json` y capturas checkout-review/pending/confirmed. La mera existencia del ejecutor o de capturas no significa aceptación: comprobar salida terminal y resultados actuales.

Fuentes: https://docs.flutter.dev/testing/integration-tests y https://docs.flutter.dev/cookbook/persistence/sqlite .


### Resultado Android real de compra y confirmación perdida, 2026-11-14

`check_android_checkout.py` terminó con código cero en dos ejecuciones. En la segunda se verificó la orden nativa S00100, una sola creación y total de 14.38 USD idéntico a la cotización Odoo. El proxy contó exactamente una confirmación enviada y una respuesta 200 perdida. Android mostró Pedido pendiente; Comprobar pedido recuperó el pedido confirmado sin reenviar otra confirmación inicial. Volver al carrito dejó el carrito vacío después del reconocimiento. El APK instalado coincidió por SHA1 con el compilado.

Se inspeccionaron las capturas. La primera ejecución capturaba durante AnimatedSwitcher: esas imágenes no se aceptaron como evidencia visual estable. Se corrigió la prueba para esperar a que acabaran las animaciones y se repitió; las capturas actuales checkout-pending y checkout-confirmed muestran sus respectivos estados y una sola acción principal. El nombre TEST corresponde al producto real exclusivo de aceptación, no a contenido comercial preparado.

Verificación independiente posterior: S00100 está cancelada, su producto archivado, el proxy 18089 cerrado y las credenciales temporales eliminadas. Prueba: checkout-fixture-cleanup.json. Los servicios API/Odoo/PostgreSQL y el emulador necesarios siguen disponibles.

Límites: fue un emulador Android, APK debug y producto de servicio. No valida todavía cierre/reinicio del proceso, teléfono físico, rendimiento profile/release ni todas las variantes de stock/precio/seguridad. Las advertencias de frames omitidos de debug no se consideran aceptación de rendimiento. Persistencia segura de sesión/carrito, documentos, notificaciones y despliegue siguen pendientes.


### Prueba de reinicio: corrección del ejecutor

Se amplió `check_android_checkout.py --restart-recovery` a dos fases. El primer intento falló de forma válida: volver a ejecutar `flutter drive --use-application-binary` reinstaló el paquete con otro UID Android, borrando la intención guardada. No se aceptó como fallo de persistencia ni como prueba aprobada. Se consultaron `flutter drive --help -v` y el código oficial instalado de flutter_tools/commands/drive.dart y android/android_device.dart. La segunda fase ahora usa `adb shell am start` sobre el paquete instalado y `flutter drive --use-existing-app` sobre su VM Service. No se modificó el SDK. Se conserva vivo el primer proceso, se exige su PID antes de force-stop y se comprueba ausencia del proceso antes de abrir otro. El reenvío ADB temporal se elimina en finally. El resultado de esta versión debe verificarse antes de declarar aprobado el reinicio.

Fuentes: https://developer.android.com/tools/adb y https://docs.flutter.dev/testing/testing-plugins .

Preparación de la siguiente revisión de sesión: tokens de renovación requieren almacenamiento cifrado específico de plataforma, separado de SQLite del carrito/compras y de las contraseñas. Se revisaron https://pub.dev/packages/flutter_secure_storage (11.2.0, Android mínimo 23, configuración actual RSA OAEP/AES-GCM; no copiar recetas antiguas de EncryptedSharedPreferences) y https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0001/ . Todavía NO se instaló ni se afirma persistencia segura de sesión.


### Resultado de reinicio Android sin reinstalar, 2026-11-14

La versión corregida de `check_android_checkout.py --restart-recovery` terminó con código cero. Primera fase: compra pendiente guardada, proceso 3789 comprobado vivo. Se ejecutó force-stop y pidof verificó ausencia del proceso. Segunda fase: se abrió el mismo paquete instalado, proceso 3921, y el controlador se adjuntó al VM Service sin reinstalar. SQLite conservó exactamente la operación `3d470a33-f3e6-40f3-9411-11236a8d5777`. Con carrito vacío y sesión en memoria perdida, Comprobar compra pendiente pidió nueva autenticación, recuperó S00103 y limpió la intención solo tras reconocer el resultado. No solicitó otra confirmación de compra.

El verificador nativo exigió una sola orden sale y total igual a la cotización: una petición inicial de confirmación y una respuesta 200 deliberadamente perdida. Los informes actuales checkout-process-restart.json, integration-checkout-before-restart.json, integration-checkout.json y checkout-native-verification.json documentan ese escenario. cleanup confirma producto archivado, órdenes propias canceladas, proxy cerrado y credenciales temporales eliminadas. La captura checkout-restarted-confirmed se inspeccionó: estado y referencia correctos; al faltar el carrito original usa Producto #45 como respaldo. Mejorar ese dato con la lectura autorizada del detalle nativo sigue pendiente, sin inventar nombres ni importes.

Esto prueba recuperación real de intención de compra en un emulador entre procesos; no significa que la sesión ni el carrito estén persistidos. Tampoco certifica teléfono físico, rendimiento, todas las reglas de stock ni despliegue público.


### Renovación y persistencia de sesión: implementación y pruebas aisladas

TDD: fallaron primero los nuevos casos por ausencia de AccountSessions, HttpAccounts.refresh, SecureRefreshTokens y restauración visual. Se implementaron y se comprobó además un fallo existente: logout interpretaba 401 como revocación global confirmada. La prueba específica observó éxito incorrecto antes de corregirlo; ahora exige respuesta 200 del servidor. Las 86 pruebas Flutter generales pasaron y el analizador terminó sin incidencias. El adaptador usa un doble de plataforma en su prueba unitaria de aislamiento; eso no constituye prueba de cifrado nativo.

La sesión se comprueba mediante renovación al arrancar y antes de operaciones protegidas. Solo se persiste refresh token; fallo de red/límite de tráfico conserva su dato cifrado. Rechazo definitivo lo elimina. El caso de uso serializa login/renovación/logout para evitar restauración tardía. El adaptador de flutter_secure_storage 11.2.0 usa sus cifrados actuales de plataforma con resetOnError false: no borra silenciosamente todo el almacén ante error de claves. No hay fallback a preferencias sin cifrar ni contraseña persistida.

Se añadieron android:allowBackup=false, fullBackupContent=false y reglas de exclusión cloud/device-transfer para directorios de datos de usuario/dispositivo y externo. Su compilación y comportamiento nativo se verifican en la aceptación Android en curso; no afirmar todavía PASS de esta versión por las pruebas de escritorio.

Fuentes primarias revisadas: https://pub.dev/packages/flutter_secure_storage , fuente instalada lib/options/android_options.dart de 11.2.0, https://mas.owasp.org/MASWE/MASVS-STORAGE/MASWE-0001/ y https://developer.android.com/identity/data/autobackup . Android advierte que allowBackup=false por sí solo no cubre D2D en algunos dispositivos, de ahí las reglas explícitas.


### Resultado nativo de sesión protegida, 2026-11-14

`check_android_checkout.py --restart-recovery` terminó con código cero con la nueva sesión persistente. Procesos Android 4313 → 4421: el primer proceso se comprobó vivo, se detuvo y desapareció, luego se abrió el mismo APK sin reinstalar. Al arrancar el segundo proceso la API renovó automáticamente la sesión: no se introdujo otra vez la contraseña. La compra conservó la operación y recuperó la única orden nativa S00104 con su total aceptado. El proxy observó cuatro solicitudes reales de renovación y una sola confirmación inicial, cuya respuesta se había cortado deliberadamente.

La prueba nativa leyó el token mediante el plugin tras el reinicio, comprobó renovación y verificó que su valor no apareciera como texto plano en los archivos de preferencias privadas. Al cerrar sesión se eliminó el token local y renovar con el valor anterior produjo rechazo real de la API. integration-checkout.json registra secure_session_restored, refresh_not_plaintext_in_preferences, logout_cleared_secure_token y global_logout_revoked_renewal. Esto es prueba funcional nativa con cifrado de la biblioteca configurada; no certificación criptográfica ni evaluación de hardware físico.

Se inspeccionó el manifiesto dentro del APK con aapt2: allowBackup=false, fullBackupContent=false y dataExtractionRules vinculadas, además del XML compilado de exclusiones. Evidencias session-manifest-verification.txt y session-extraction-rules-verification.txt. La fixture quedó cancelada/archivada y el proxy cerrado, según checkout-fixture-cleanup.json. El proceso Gradle de esta compilación estaba configurado para salir al concluir.

Límites restantes: carrito persistente, algunas transiciones de sesión vencida durante pantallas ya abiertas, revisión de tokens del servidor, seguridad/despliegue de producción y los demás requisitos. Las 86 pruebas y el analizador corresponden a la implementación probada; se endureció después el ejecutor para exigir todas las banderas nativas y evitar imprimir un token en un mensaje de aserción fallida.


### Base durable del carrito y confirmación atómica, 2026-11-14

TDD: las pruebas nuevas fallaron primero por ausencia del contrato/adaptador y de consumeCart en el reconocimiento. Después pasaron las pruebas contra SQLite real FFI: cierre/reapertura, aislamiento tienda/comprador/invitado, revisión antigua rechazada, fallo inyectado tras borrar líneas con rollback completo, consumo de solo unidades compradas, reconocimiento repetido sin doble consumo, rechazo que conserva el carrito y fallo al consumir que conserva tanto carrito como intención. Una migración desde versión 1 preservó la compra pendiente y agregó las tablas nuevas. Se separaron metadatos de producto y líneas para evitar dependencia parcial del comprador; posiciones, cantidades, tipos, revisiones, claves únicas y foráneas se verifican en la base.

La suite completa aprobó 94 pruebas y análisis limpio antes de añadir dos casos de dominio: reconstrucción de carrito inválida sin sustituir el anterior y capacidad de cien productos distintos (la misma frontera del checkout). Ambos fallaron primero por ausencia de la funcionalidad, luego pasaron junto con 27 pruebas específicas de carrito/navegación/confirmación. Se corrigieron posteriormente dos avisos de llaves del analizador, sin cambio de comportamiento. La confirmación solicita consumo durable solo para resultado confirmado, nunca rechazado.

Límite explícito: el almacenamiento del carrito y la transacción están implementados/probados, pero la interfaz aún usa el carrito en memoria. Falta conectar su ciclo de vida, fusión de invitado/cuenta, recarga de revisión posterior a compra y aceptación Android de restauración del carrito. No declarar RF-03 persistente completo todavía. Las cotizaciones, impuestos y stock continúan bajo autoridad de la API/Odoo.


### Carrito conectado y aceptación Android con reinicio, 2026-11-14 15:55 -0500

`CartComposition` y `CartSession` conectan SQLite con el arranque, las mutaciones y los cambios de identidad. Las pruebas nuevas fallaron antes de implementar la coordinación y detectaron después una fuga visual: rechazar la identidad de compra dejaba visible el carrito privado. La corrección vuelve al invitado y conserva la selección privada en almacenamiento. La suite general pasó 106 pruebas (`artifacts/flutter-persistent-cart-suite.log`). Después de extraer `CartMergeDialog`, se repitieron las pruebas de interfaz persistente. La revisión oficial por archivo de Dart verificó 88 de 88 fuentes sin incidencias (`artifacts/flutter-analysis-isolated.json`). Se usó caché propia porque el comando global del analizador había fallado internamente; ese fallo no se cuenta como revisión aprobada.

`python deployment/check_android_checkout.py --restart-recovery` terminó con código 0. La primera tentativa de esta ampliación encontró un toque de prueba antes de terminar la entrada de «Deshacer»; se corrigió la espera de visibilidad e interacción, conservando los avisos de hit-test como errores. La repetición aprobó cantidad, eliminación por gesto y deshacer durables, acceso real, compra con una respuesta de confirmación perdida, cierre forzoso del proceso 8043 y apertura del 8416 sin reinstalar. El carrito y la misma operación se restauraron; la compra se recuperó sin otra confirmación, con un único pedido nativo S00105 y total coincidente. Tras reconocerlo, el carrito quedó vacío. Renovación cifrada, ausencia del token en preferencias de texto y revocación al cerrar sesión también pasaron. Evidencias: `artifacts/android/integration-checkout.json`, `checkout-process-restart.json`, `checkout-native-verification.json` y `persistent-cart-run.log`.

Es aceptación en emulador debug, no prueba de rendimiento ni dispositivo físico. No cierra filtros/documentos/notificaciones, revisión completa de seguridad ni publicación productiva. Los resultados de secciones anteriores son históricos; su pendiente de conexión del carrito queda resuelto por esta ejecución.


### Filtros de historial y coherencia de acciones, 2026-11-14

TDD: los casos de filtros fallaron inicialmente por ausencia de contrato .NET/Flutter y de parámetros del método Odoo. Se implementó consulta por intervalo UTC, referencia literal y estado, con validación antes de leer y sin aceptar propietario desde el móvil. La prueba Odoo de fronteras verifica inicio incluido/fin excluido, dominio compartido entre lista/conteo, metacaracteres literales y comprador ajeno oculto. La versión final del addon aprobó 13 escenarios (`artifacts/history-odoo-green.log`). La suite .NET aprobó 47 pruebas, y la API compiló sin advertencias/errores. Integración .NET en salida aislada: 19 aprobadas, 1 omitida explícitamente (prueba ERP que requiere habilitación separada); no se cuenta la omitida como aprobación.

La caja negra `python deployment/check_history_filters.py` aprobó con API y Odoo reales (`artifacts/history-filter-acceptance.json`). Una ejecución previa detectó que una fecha mal escrita devolvía 500: el manejador general ahora conserva `BadHttpRequestException.StatusCode`, conforme a la documentación .NET 10. La repetición verificó 400 para fechas mal formadas, futuras, intervalos invertidos y filtros inválidos. Otra prueba roja detectó truncamiento silencioso de fracciones de segundo; se rechazaron explícitamente los límites fraccionarios en ambos extremos. La selección de días del móvil utiliza segundos enteros y respeta la medianoche local antes de convertir a UTC.

El panel Flutter conserva la consulta aplicada si se cierra sin aplicar; aplicar/limpiar restablecen offset. Calendario con lastDate=hoy, teclado y texto ampliado, conteo, paginación fija y respuesta tardía de otra sesión cuentan con pruebas. La suite completa aprobó 113 pruebas (`artifacts/history-flutter-full.log`); después se verificó el ajuste de precisión con 6 pruebas específicas aprobadas (`history-mobile-precision-green.log`). El análisis oficial final verificó 91 de 91 archivos sin incidencias (`history-analysis.log`). El detector mecánico de diseño devolvió lista vacía; no sustituye la revisión visual Android.

La aceptación Android descubrió un defecto real de coherencia: «Mis pedidos» aparecía habilitado durante la adopción del carrito, pero su acción ignoraba el clic. Una prueba aislada lo reprodujo antes de corregir busy para incluir carga/escritura del carrito. El ejecutor ahora espera la acción habilitada y exige las banderas de aceptación; elimina reportes anteriores al iniciar para impedir falsos positivos por artefactos antiguos. La repetición final `python deployment/run_android_integration.py --flow history` terminó con código 0. El acceso habilitado abre la historia real; se verificaron búsqueda por referencia, resultado vacío, limpieza de filtros y detalle con importe nativo. El ejecutor exigió todas las banderas de `artifacts/android/integration-history.json`; el APK instalado coincidió con el compilado (`installed-history.json`, SHA1 ed52b575ee56387b4fa36181070d932a4a36185e). Se inspeccionó `history-filters.png`: panel legible, campos y acciones completos, sin recortes. Es emulador debug, no certificación de rendimiento ni dispositivo físico. Las dos ejecuciones Android previas fallidas se resolvieron mediante la prueba unitaria roja y corrección del estado busy, sin suprimir las aserciones.


### OpenAPI generado y comprobado, 2026-11-14

La prueba de contrato falló primero con 404 antes de implementar OpenAPI (`artifacts/openapi-red.log`). Se agregó el generador oficial Microsoft.AspNetCore.OpenApi 10.0.13 y sus transformadores dentro de WebApi/Documentation. Las 15 operaciones obtienen nombres, tipos y respuestas desde el código. La seguridad se deriva de IAuthorizeData/IAllowAnonymous; los tokens se describen como opacos Identity y no JWT. El documento utiliza un servidor relativo y no incluye claves ERP, puertos internos o rutas SQLite. Solo se expone en Development; una instancia Production temporal devolvió 404.

`python deployment/check_openapi.py` aprobó generación real, referencias locales, cuerpos, respuestas de sesión, protección anónima de cada endpoint privado y ausencia de secretos (`artifacts/openapi-acceptance.json`). Detectó además que los errores de registro no coincidían con el formato Problem Details de errores de binding (`openapi-error-contract-red.log`); se unificó la respuesta 400 sin cambiar las decisiones de validación. La repetición exportó docs/openapi.json. Microsoft.OpenApi.Parse y sus reglas oficiales aprobaron ese archivo. Suite integración: 20 aprobadas, 1 prueba ERP omitida explícitamente (`openapi-dotnet-tests.log`). La API nueva compiló sin advertencias ni errores (`openapi-live-build.log`).

La regresión de Identity pasó con proceso real/SQLite temporal: registro, duplicado, contraseña, acceso, renovación, revocación y límite de frecuencia (`openapi-identity-regression.log`). La regresión de compra se ejecutó contra la compilación actual y Odoo real: aceptación alterada rechazada, mismo id sin duplicado, recuperación, operación ajena, cambio de carrito/precio y un solo pedido con total nativo (`openapi-checkout-regression.log`). Se cancelaron sus pedidos y archivó su producto de prueba. La API local quedó encendida después de actualizarse.

`dotnet list backend/src/ECommerce.WebApi package --vulnerable --include-transitive --format json` terminó con código 0 y no reportó paquetes vulnerables según el registro NuGet consultado (`backend-vulnerability-audit.json`). Este resultado no prueba ausencia de fallos propios, vulnerabilidades no publicadas ni seguridad del runtime/despliegue. Continúa la revisión de seguridad, rotación de sesiones y configuración productiva.


### Respuestas sensibles y límites HTTP, 2026-11-14

La prueba real `deployment/check_http_security.py` detectó primero seis carencias: faltaban no-store en sesión/identidad/pedidos denegados/renovación rechazada, nosniff en la respuesta de sesión y el límite de cuerpo pretendido (`artifacts/http-security-red.log`). Se añadió una política única en WebApi/Security, basada en metadatos de autorización o SensitiveResponse para cuentas. Se aplica al iniciar la respuesta para conservarla también en los errores; se retiraron las asignaciones repetidas del checkout. Fotografías conservan su política específica de caché.

La repetición aprobó respuestas de cuenta, identidad, petición de pedidos denegada y error explícito de ERP en una consulta autenticada; esta fixture no tiene credenciales ERP y exige 503, no un falso historial vacío. No-store y nosniff están presentes. Kestrel rechaza JSON de más de 64 KiB con 413, contenido incompatible con 415 y permite el cuerpo del refresh token de tamaño admitido. Evidencia: `artifacts/http-security-acceptance.json` y `http-security-green.log`. El contrato se regeneró con 413/415 para los cuerpos correspondientes y volvió a pasar su verificador y las 20 pruebas de integración (1 ERP omitida). La API local se recompiló y volvió a iniciarse.

Fuentes: [OWASP REST Security](https://cheatsheetseries.owasp.org/cheatsheets/REST_Security_Cheat_Sheet.html) y [límites Kestrel](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/servers/kestrel/options?view=aspnetcore-10.0). Es seguridad HTTP del servidor local, no validación del proxy/TLS ni cierre de toda la auditoría. Siguen pendientes persistencia/protección productiva de claves, revisión de reutilización de renovación y despliegue final.


### Claves persistentes y rotación, 14–15-11-2026

TDD: la configuración explícita faltaba y fallaron primero las pruebas de contrato (data-protection-red.log). Después se verificaron XML cifrados, cotizaciones entre proveedores reconstruidos, contraseña incorrecta sin exposición y rechazo de almacenamiento dentro de la publicación. La prueba de reinicio encontró un fallo real: con otro certificado el proveedor podía generar una clave sustitutiva. Se añadió comprobación de todas las claves existentes no revocadas antes del primer Protect; la repetición confirmó arranque rechazado sin nuevos archivos. La conservación del certificado anterior falló primero y luego pasó al usar UnprotectKeysWithAnyCertificate. El modo manual de rotación también falló primero por no terminar; ahora genera una clave adicional y sale sin abrir HTTP.

Evidencias: data-protection-restart.json y data-protection-restart.log. Dos procesos reales con el mismo estado privado conservaron acceso/refresh, claves cifradas e idénticas y revocación global. La rotación manual conservó sesiones y claves anteriores. Los certificados de aceptación se generan fuera del almacén del sistema, solo dentro de directorios temporales propios; se cierran procesos y se elimina el estado al terminar. La suite de integración aprobó 27 pruebas y omitió 2 explícitamente: aceptación ERP separada y permisos Unix al ejecutarse en Windows (data-protection-full-tests.log). No se cuentan como aprobadas. La compilación no presentó avisos ni errores.

OpenAPI y seguridad HTTP volvieron a aprobar con estas fixtures privadas (data-protection-openapi.log y data-protection-http.log). La actualización local terminó de compilar el 14; el arranque y la prueba siguiente no se ejecutaron por un fallo de revisión automática de permisos debido al límite de uso. Al reanudar el 15 se confirmó que no había API viva, se inició la compilación actual y aprobó Identity (data-protection-identity.log). No se eludió la revisión de permisos.

Configuración y mantenimiento están documentados en CLAVES-Y-SESIONES.md y deployment/data-protection.env.example. Siguen pendientes la aceptación real Linux/proxy/TLS, la revisión de reutilización de refresh tokens y los demás requisitos. Estas pruebas no certifican seguridad total.
