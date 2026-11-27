# Arquitectura y plan de implementación

Revisión: 2026-11-15. Estado: implementación en curso; la organización y las decisiones siguientes describen el código actual. Fuentes y límites en `INVESTIGACION.md`; aceptación en `MATRIZ-REQUISITOS.md`.

## Límites y autoridad de los datos

```mermaid
flowchart LR
    M[Flutter: comprador] -->|HTTPS y JSON| A[API ASP.NET Core]
    A -->|JSON-2| O[Odoo Community]
    O --> P[(PostgreSQL de Odoo)]
    A --> T[(Persistencia técnica propia)]
    U[Administración autorizada] --> O
```

La persistencia técnica guarda identidad, asociación del comprador, aceptación de precios e idempotencia. Las sesiones usan tokens protegidos de Identity y validación del sello de seguridad; sus claves se conservan con Data Protection. No se duplica el catálogo o el ERP como fuente de verdad. La API no tiene credenciales SQL para las tablas de Odoo. PostgreSQL no es accesible por el móvil.

Odoo determina precios, impuestos, moneda, redondeo, disponibilidad, reservas y estados. Flutter calcula una vista orientativa. La API verifica identidad, contrato y coherencia de la operación, traduce datos y coordina Odoo. No fijar el 10 % de descuento ni el 15 % de IVA de NorthWind como reglas de este comercio.

## Organización por funcionalidad y responsabilidad

El PDF original, apartados 6 y 10, admite carpetas o módulos equivalentes si se demuestran las cuatro capas y sus dependencias. Se agrupan funcionalidades dentro de Flutter y se conservan los cuatro proyectos .NET. Cada carpeta se crea cuando existe código que le corresponde.

```text
ecommerce-movil-odoo/
  backend/
    src/
      ECommerce.Domain/
      ECommerce.Application/
      ECommerce.Infrastructure/
      ECommerce.WebApi/
    tests/
      ECommerce.UnitTests/
      ECommerce.IntegrationTests/
  mobile/
    lib/
      features/
        catalog/           entidades Product/Category, consultas y vistas
        cart/              carrito y reglas locales de cantidades/moneda
        account/           identificación, sesión y pantallas de acceso
        orders/            cotización, confirmación, recuperación e historial
          domain/          modelos y reglas puras
          application/     casos de uso y contratos
          infrastructure/  HTTP, mapeo y SQLite
          presentation/    pages y widgets
      app/                 navegación entre funcionalidades y estado de la tienda
      shared/
        http/              transporte acotado, rutas y lectura estricta de JSON
        presentation/      tema, movimiento y agrupadores visuales compartidos
      bootstrap/           composición de dependencias y entorno
    test/                  pruebas unitarias y de widgets
    integration_test/      recorridos con la aplicación y servicios reales
  deployment/              Compose, configuración de ejemplo y operación
  docs/                    requisitos, decisiones, API y resultados
```

Las capas de `orders` ilustran el patrón; los demás módulos contienen las capas que utilizan actualmente. No crear directorios vacíos ni envolver cada llamada en otra clase. Los cuatro proyectos de producción del backend corresponden a la separación requerida por el PDF. Los tests permanecen fuera de producción y reflejan las funcionalidades en `mobile/test/features/`, con pruebas de navegación en `test/app/`.

Dependencias: Application usa Domain; Infrastructure implementa contratos internos; WebApi y el punto de entrada móvil componen dependencias. Domain no importa SDK de interfaz, HTTP, EF u Odoo. Presentation invoca los casos de uso. Las excepciones a la separación requieren una razón documentada y una comprobación.

`StorefrontPage` coordina las secciones de la tienda y sus acciones compartidas. `CatalogView` conserva la carga, los filtros y la paginación del catálogo; recibe los casos de uso y el constructor de cada tarjeta sin administrar sesiones ni modificar el carrito. `CheckoutPage` coordina los eventos visuales y `CheckoutContent` solo representa los datos recibidos. `PurchaseConfirmation` protege el orden guardar/confirmar y la identidad de reintento mediante contratos; `HttpCheckout` y `SqlitePurchaseIntents` implementan esos contratos. `ApiTransport` comparte cancelación, límites y política de red con cuentas, sin interpretar decisiones del negocio. `PurchaseComposition`, en bootstrap, identifica al comprador mediante la API y abre de forma diferida la base SQLite privada; la interfaz recibe el caso de uso y no importa sqflite. La base se cierra al desechar la composición.

## Criterios para elegir principios y patrones

| Principio | Aplicación concreta | Límite |
| --- | --- | --- |
| Responsabilidad única | Separar representación visual, coordinación de compra, transporte y persistencia | No crear una clase por cada línea de código |
| Inversión de dependencias | Casos de uso reciben `Checkout`, `PurchaseIntents` y contratos equivalentes | Los adaptadores se construyen en la composición, no en entidades |
| Encapsulación | Cart protege cantidades y moneda; la compra conserva su clave hasta un resultado verificable | El widget no decide impuestos, reservas ni estados finales |
| DRY | Una política HTTP compartida y un único manejador por acción de producto | Validar otra frontera de confianza sigue siendo necesario |
| Simplicidad y YAGNI | Cuatro capas, módulos por función y dependencias explícitas | No introducir Mediator, microservicios o repositorios genéricos sin una necesidad comprobada |
| DDD cuando aporta | Entidades por identidad, conceptos de compra coherentes y límites entre cuenta, catálogo y pedidos | Un DTO, un resultado de consulta o una tabla no se convierte automáticamente en entidad |

La organización de carpetas no demuestra por sí sola DDD ni Clean Architecture. Se revisan importaciones, autoridad de datos, validaciones, efectos y pruebas. La reorganización conserva casos de uso y pruebas existentes; el mapa de movimientos está en `artifacts/feature-layout-migration.json`. Sigue pendiente completar el checkout Android y revisar los contratos de datos de cada flujo antes de declarar terminada la arquitectura.

Fuentes de estas decisiones: [Flutter: recomendaciones de arquitectura](https://docs.flutter.dev/app-architecture/recommendations), [Microsoft: principios arquitectónicos](https://learn.microsoft.com/en-us/dotnet/architecture/modern-web-apps-azure/architectural-principles), [Microsoft: modelos de dominio y complejidad](https://learn.microsoft.com/en-us/dotnet/architecture/microservices/microservice-ddd-cqrs-patterns/microservice-domain-model).

## Recorrido del catálogo

1. La pantalla envía filtros al caso de uso y conserva su estado durante la navegación.
2. El contrato de catálogo obtiene datos de nuestra API mediante su adaptador HTTP.
3. La API consulta solo los campos y productos habilitados para este canal en Odoo.
4. El adaptador convierte la respuesta al contrato propio; no envía directamente campos internos o errores de Odoo.
5. El móvil muestra datos, ausencia de resultados, error o caché con su vigencia. Una respuesta antigua no sobrescribe una búsqueda más reciente.

Las imágenes se solicitan por identificador de producto vendible mediante la API propia,
con límites de contenido y formatos. No se aceptan URLs arbitrarias. Odoo calcula una
revisión estable que el adaptador móvil incorpora a su URL para invalidar la caché
cuando cambia la imagen. Detalles y alcance probado en `REVISION-IMAGENES.md`.

## Recorrido del pedido

1. El comprador identificado prepara su carrito. Cambios locales no son una reserva de inventario.
2. Se solicita una vista previa vigente. El servidor resuelve el comprador, productos y reglas comerciales; el cuerpo del móvil no decide precios ni propietario.
3. La confirmación lleva una clave de operación que conserva el móvil durante un reintento del mismo intento comercial. El servidor vincula clave, usuario y contenido.
4. Se registra el progreso durable y se coordina con Odoo. Otra solicitud concurrente de la misma operación no ejecuta libremente otra creación.
5. Se conserva el identificador obtenido. Un fallo de transporte posterior obliga a consultar/reconciliar, no a suponer que Odoo no hizo nada.
6. La aplicación distingue resultado pendiente/desconocido, rechazo y confirmación. Solo limpia el carrito cuando hay confirmación verificable.

La vista previa no bloquea el precio para siempre: si cambia la información comercial antes de confirmar, el comportamiento deberá estar definido, mostrado y probado. Nunca cobrar o confirmar silenciosamente una condición distinta de la aceptada.

No prometer atomicidad entre la base técnica y Odoo: no comparten transacción. La solución debe demostrar recuperación tras fallo en cada frontera. Si se necesita ampliar Odoo para garantizar una operación, se aplicará la condición de viabilidad del PDF antes de declarar completo el requisito.

## Stock y simultaneidad

Debe distinguirse stock físico, disponibilidad para vender y cantidad reservada. Consultar y mostrar un número más a menudo mejora información, pero no sustituye la política de inventario.

La prueba decisiva usa pocas unidades y compradores simultáneos, incluyendo una operación creada desde Odoo. Se comprueban pedidos, reservas y respuesta al comprador que no puede completar la compra. Las garantías no pueden depender exclusivamente de una instancia .NET ni de que nadie opere directamente en Odoo.

No introducir reservas temporales con expiración en el móvil como primera solución. Si se amplía a esa capacidad, deberá usar los mecanismos de Odoo, definir caducidad, abandono y liberación y tener pruebas de recuperación.

## Seguridad y robustez desde el primer flujo

- Separar comprador, administrador Odoo y cuenta técnica. Minimizar permisos y limitar campos/operaciones expuestos por la API.
- Identificar al propietario desde la sesión, no desde un `customerId` confiado al móvil. Repetir esta regla en detalle, historial, documentos, imágenes privadas y notificaciones.
- Elegir gestión de identidad mantenida; comprobar revocación, expiración, recuperación y vinculación con Odoo. No guardar contraseñas en el dispositivo ni construir criptografía propia.
- Validación en servidor y mensajes útiles en móvil. Longitudes, caracteres, números, moneda y zona horaria se justifican por contrato, datos reales y reglas aplicables.
- Cancelar búsquedas obsoletas, liberar suscripciones/controladores, acotar caché y no iniciar polling por cada reconstrucción visual.
- Timeouts y reintentos según operación; impedir que doble toque, timeout o reinicio creen pedidos duplicados.
- Errores uniformes con identificador de correlación. No devolver trazas internas o secretos, ni guardarlos en registros.
- Revisar las dependencias de cada cambio. Las herramientas de análisis informan hallazgos: se revisan contexto y evidencia antes de declararlos vulnerabilidad o falso positivo.

## Fases y criterios para avanzar

| Fase | Trabajo | Evidencia necesaria |
| --- | --- | --- |
| 0. Viabilidad | Entorno, Community, módulos, usuario técnico y prueba JSON-2 | Versión y configuración reproducibles; producto real; comprador; pedido identificable; permisos; explicación de límites transaccionales |
| 1. Primer recorrido completo | API de catálogo, capas Flutter, autenticación y pedido mínimo | Móvil → API → Odoo real; tests PA-01 a PA-04 y prueba de integración, sin sustitución silenciosa por fake |
| 2. Alcance obligatorio completo | Categorías, detalle, carrito, pedidos propios y administración Odoo | RF-01 a RF-07, CA-01 a CA-07 y RN/RNF comprobados; matriz actualizada |
| 3. Requisitos anteriores y mejoras | Borrador persistente, recuperación, avisos, búsqueda y documentos pertinentes | Cada mejora tiene aceptación, fuente investigada y resultado; no degradar el recorrido obligatorio |
| 4. Entrega y publicación | Android real, rendimiento, accesibilidad, seguridad y despliegue | Artefacto instalable verificado, procedimiento reproducible, revisión de memoria y evidencia de pruebas y limitaciones |

Investigar no significa escoger todo al inicio. Antes de abordar cada bloque se revisará su documentación y se registrarán las decisiones que cambien contratos o garantías. No fijar plazos, porcentajes de progreso ni cobertura arbitrarios.

## Pruebas y comunicación de resultados

Para cada ejecución registrar fecha, revisión de código, comando, versiones, entorno, requisito, resultado y evidencia sin datos sensibles. Categorías: aprobado, fallido, omitido explícitamente y no ejecutado. La evidencia inicial está en `ENTORNO-LOCAL.md`; PA-01 a PA-06 siguen pendientes.

Los dobles de PA-01 a PA-04 permiten comprobar lógica sin red de forma repetible. Los tests de contrato e integración real comprueban las respuestas de Odoo; los recorridos de aceptación comprueban el móvil instalado. Ninguna de esas capas reemplaza a las otras.

Incluir resultados negativos: otro comprador, sesión inválida, cantidad cero, producto retirado, modificación de precios, desconexión antes/después del envío, caída de Odoo, reinicio de API y repetición concurrente de la misma clave.

No basta con una captura de éxito ni con que una prueba aparezca verde: hay que verificar que sus aserciones observan el efecto real y que fallan cuando se incumple el contrato.


## Sesión móvil y almacenamiento protegido

`AccountSessions` vive en Application y recibe funciones de autenticación/renovación/revocación y el contrato `RefreshTokens`. No importa Flutter, HTTP ni almacenamiento de plataforma. Serializa los cambios de sesión para que una renovación atrasada no sobreviva a un cierre posterior. `HttpAccounts` implementa el contrato HTTP; `SecureRefreshTokens`, en Infrastructure, utiliza flutter_secure_storage 11.2.0. Main compone ambos y la pantalla recibe funciones de casos de uso.

Solo el token de renovación se persiste bajo una clave aislada por origen y prefijo de API. Contraseña y access token no se escriben en este almacén. Cada arranque solicita renovación real; una respuesta de rechazo borra el token, un fallo temporal conserva el dato cifrado y ofrece reintento. Antes de abrir pedidos, preparar otra compra o revocar sesiones se renueva la sesión existente. El cierre global exige éxito del servidor; un 401 no prueba revocación global. El adaptador no cae a preferencias sin cifrar y desactiva el borrado automático ante error de cifrado. La aplicación tiene backup deshabilitado y exclusiones explícitas cloud/D2D para sus datos privados.

La elección conserva las cuatro capas del PDF y evita introducir un framework de estado solo para almacenar dos tokens. No equivale a certificación de seguridad ni a un proveedor OAuth propio; la revisión del comportamiento de los tokens del servidor y el resto de requisitos sigue pendiente.


## Persistencia local del carrito: esquema y frontera de confirmación

La versión 2 de la base local conserva las tablas previas de compras pendientes y añade `cart_headers`, `cart_products` y `cart_lines`. La cabecera identifica origen/prefijo de tienda y propietario (`guest` o `buyer:<id autenticado>`), más revisión para rechazar escrituras antiguas. Los datos públicos de producto dependen de tienda/producto, no se repiten por comprador. Las líneas enlazan cabecera y producto con claves foráneas compuestas, cantidad entera positiva, posición estable y unicidad. El precio persistido es una caché orientativa de catálogo, no un importe financiero definitivo.

```mermaid
erDiagram
  cart_headers ||--o{ cart_lines : contiene
  cart_products ||--o{ cart_lines : describe
  purchase_intents ||--|{ purchase_intent_lines : conserva
```

`CartDrafts` es un contrato Application; `SqliteCartDrafts` lo implementa en Infrastructure. `shared/persistence/shopping_database.dart` mantiene apertura y migraciones de la misma base física. No es un repositorio de negocio global. Compartir ese archivo permite que reconocer una compra confirmada consuma sus cantidades y elimine su intención en una transacción. La revisión del carrito cambia al consumir: una pantalla antigua no puede reintroducir artículos comprados mediante una escritura atrasada. Reconocer un rechazo conserva el carrito. Una operación de reconocimiento repetida no vuelve a descontar. Los detalles públicos sin referencias se purgan sin afectar otros compradores.

La migración agrega tablas sin borrar intenciones existentes. Los permisos remotos no se deducen del propietario local: la API sigue autorizando con identidad real. No se guardan contraseñas, tokens, direcciones personales ni URLs de imagen en estas tablas.

La composición de producción carga el carrito de invitado antes de habilitar las acciones. `CartSession` serializa las mutaciones y publica cada cambio después de la escritura confirmada. Al identificar al comprador, adopta su selección y fusiona la del invitado en una transacción; cantidad, moneda y capacidad se validan antes de cambiar ambos carritos. Si no se pueden combinar, `CartMergeDialog` presenta la elección explícita. Cancelar no elimina ninguna selección. Cerrar o perder la sesión vuelve al carrito de invitado y oculta la selección privada. Al terminar checkout, la pantalla recarga la revisión consumida por la confirmación, sin escribir una instantánea anterior.

Las pruebas locales cubren persistencia, escrituras atrasadas, reversión ante fallo, fusión y aislamiento entre compradores. La aceptación Android del flujo integrado aprobó restauración entre dos procesos, cantidad/quitar/deshacer durables, recuperación sin segundo pedido y vaciado posterior al reconocimiento; véase ENTORNO-LOCAL.md. No equivale a verificación productiva completa.

Fuentes: https://www.sqlite.org/atomiccommit.html y https://docs.commercetools.com/learning-implement-carts-and-shopping-lists/implement-carts/manage-cart-sessions-and-merges (referencia de estrategias, no incorporación de otra plataforma).


## Consulta del historial por comprador

`OrderHistoryFilter` pertenece a Application en ambos extremos. La pantalla conserva filtros aplicados y reinicia la paginación al cambiarlos; el panel edita una selección temporal, de modo que cerrar sin aplicar no lanza otra consulta. El intervalo de días del dispositivo se transforma en instantes UTC: inicio incluido y medianoche siguiente al último día excluida. El contrato remoto admite segundos enteros, igual que el formato Odoo empleado; rechaza fracciones en vez de truncar silenciosamente un límite. La siguiente medianoche se construye por fecha local, sin suponer que todos los días duran 24 horas. El calendario limita la selección a hoy; el servidor rechaza comienzos futuros y límites superiores a más de 24 horas del instante actual, margen necesario para terminar el día local.

La API identifica al comprador desde la sesión. El cliente no envía propietario ni contacto Odoo. `OdooPurchaseHistory` resuelve el contacto asociado y transmite los filtros al método del addon; este añade condiciones al dominio obligatorio del propietario. La misma lista de condiciones se usa para `search` y `search_count`, con orden determinista `date_order desc, id desc`. La referencia tiene límite y se escapan los metacaracteres LIKE: `%` y `_` se buscan literalmente. No se consulta toda la historia para filtrarla o paginarla en el teléfono.

El manejador general conserva el código de `BadHttpRequestException`: una fecha o cuerpo mal formado no se disfraza de fallo interno. Las demás excepciones inesperadas siguen devolviendo 500 sin exponer el diagnóstico en la interfaz.

Referencias: [Odoo ORM](https://www.odoo.com/documentation/19.0/developer/reference/orm.html), [ASP.NET Core 10 y errores de binding](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/error-handling-api?view=aspnetcore-10.0), [calendario de intervalo Flutter](https://api.flutter.dev/flutter/material/showDateRangePicker.html) y [panel modal Flutter](https://api.flutter.dev/flutter/material/showModalBottomSheet.html). El entorno ejecuta Odoo 20; los dominios y fechas se verificaron adicionalmente mediante el addon real de esa imagen, sin asumir que la referencia de la versión previa prueba su comportamiento.


WebApi/Documentation contiene generación del contrato, metadatos de respuestas y seguridad por operación; no incorpora reglas de stock/precio. WebApi/Security concentra cabeceras de respuestas sensibles y límite HTTP de entrada, antes de la lectura del modelo. Domain y Application conservan la validación comercial independiente de HTTP. La documentación del protocolo no sustituye los casos de uso ni la autorización efectiva; los verificadores contrastan ambos.
