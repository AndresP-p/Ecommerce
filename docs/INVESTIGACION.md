# Investigación inicial

Fecha de consulta: 2026-11-12. Este registro separa observaciones documentales, decisiones de diseño y comprobaciones pendientes. Las URL de ramas y documentación pueden cambiar; al implementar se fijarán revisión, imagen y dependencias efectivamente probadas.

## Hallazgos sobre Odoo

### Versión y mecanismo de integración

El archivo oficial de versión de la rama 20.0 declara una versión final y existe un Dockerfile oficial para esa versión [S01, S02]. Esto respalda evaluar Odoo 20 como solicita el PDF, pero no comprueba que una imagen concreta esté descargada ni funcionando aquí.

Se propone evaluar JSON-2 primero. El controlador está presente en el repositorio Community 20.0, usa autenticación bearer y exige el ámbito `rpc`; el módulo RPC declara LGPL-3 y auto instalación [S03, S04]. La documentación también contiene una limitación por planes comerciales [S05]. No confundir la oferta alojada con la instalación propia ni concluir, por esa nota, que el grupo debe pagar. La compatibilidad, permisos y operaciones se comprobarán en la instancia Community real.

Decisión pendiente de ejecución: consulta de modelos disponibles y producto, creación de comprador, creación de pedido con líneas, confirmación, historial y rechazo por permisos. No inventar rutas REST de Odoo: `/api/products` y `/api/orders` serán contratos de nuestra API.

### Transacciones, fallos y duplicados

JSON-2 usa una transacción por llamada; varias llamadas no forman una transacción única [S05]. Crear un borrador y confirmarlo después puede dejar un resultado intermedio si falla la segunda operación.

Decisión de diseño: conservar una operación durable identificada por usuario y clave de idempotencia, asociarla al contenido de la solicitud y al identificador de Odoo. Ante timeout, reconciliar el resultado antes de repetir escrituras. Un registro local por sí solo no cierra el intervalo entre el commit de Odoo y la respuesta perdida.

Debe probarse concurrencia y reinicio del proceso. Si los métodos estándar no ofrecen la atomicidad necesaria, documentar el límite y resolver el adaptador mínimo o la alternativa con el docente según los apartados 13 y 17 del PDF. No declarar resuelto el problema con un semáforo dentro de una única API.

### Existencias

Odoo distingue reservas según el método configurado para la operación [S06]. Por ello, el borrador móvil no descontará físicamente existencias por su cuenta. La política de venta sin disponibilidad y el significado de confirmar, reservar y entregar se definirán y probarán en la instancia.

Decisión propuesta: mostrar disponibilidad consultada y su vigencia, actualizarla al volver a la pantalla y tras cambios comerciales, y revalidar al confirmar. La estrategia de refresco no garantiza por sí sola evitar sobreventa. La prueba de dos compradores simultáneos debe incluir los pedidos creados desde la interfaz de Odoo.

## Decisiones para Flutter

La guía oficial propone separar vistas, estado, repositorios y servicios. Para este trabajo se conserva además la separación obligatoria Domain/Application/Infrastructure/Presentation del PDF [S07]. Casos de uso y contratos estarán en Application; el estado visual y los widgets, en Presentation.

Propuesta inicial: ViewModels con herramientas del SDK y `provider` para composición, `go_router` para navegación y un adaptador HTTP sustituible. Es una opción suficiente para evaluar, no una obligación académica ni una decisión de paquetes ya validada. Las versiones se elegirán al comprobar el SDK; no mezclar varios gestores de estado por defecto.

La caché y el carrito persistente son mejoras propuestas [S08]. Los datos guardados deben identificarse como potencialmente desactualizados. Sin conexión se puede conservar el borrador, pero no presentar un pedido como confirmado. El cambio de cuenta debe impedir mostrar datos privados de otro comprador.

Flutter ofrece pruebas unitarias, de widgets y de integración [S09]. Se usarán para comportamientos distintos, complementadas con pedidos reales en Odoo. La memoria se revisará con DevTools, considerando retenciones y ciclo de vida de recursos [S10]. Las revisiones visuales incluirán tamaño de texto, lector de pantalla, teclado, orientación y ancho disponible [S11, S12].

## Decisiones para ASP.NET Core y seguridad

Usar un cliente HTTP de Odoo con cancelación y tiempos de espera; clasificar operaciones antes de reintentar. La biblioteca de resiliencia puede repetir escrituras por defecto [S13]. JSON-2 usa POST también para lecturas: distinguir el método comercial invocado, no únicamente el verbo HTTP. No habilitar reintentos o solicitudes paralelas de escritura sin una garantía probada de idempotencia.

Se proponen errores públicos uniformes con Problem Details y códigos estables, sin reenviar el traceback de Odoo [S14]. Aplicar límites de solicitudes con valores medidos, y probar qué ocurre detrás del proxy y con rutas equivalentes [S15].

La identidad del comprador será independiente de la cuenta técnica de Odoo. Se evaluará ASP.NET Core Identity para gestión de credenciales y un mecanismo de sesiones revocables; no confundir sus tokens propios con un servidor OAuth/OIDC [S16]. La elección final debe demostrar logout, expiración, recuperación y vinculación segura con el comprador Odoo. No asociar automáticamente una cuenta a un contacto existente solo por coincidir su correo.

La autorización se hace por objeto y por identidad autenticada. No aceptar del móvil la autoridad para elegir otro comprador, compañía, precio o estado. La clave técnica no viaja al dispositivo; el almacenamiento local de tokens debe utilizar las protecciones de plataforma. Los registros no incluirán claves, contraseñas, tokens ni cuerpos con datos personales innecesarios [S17, S18].

El despliegue debe restringir administración de Odoo y acceso a PostgreSQL, configurar proxy y base seleccionada, y separar credenciales por componente [S19]. Los puertos y nombres de este proyecto serán independientes de los servicios existentes.

## Registro de fuentes primarias

| ID | Fuente consultada | Uso |
| --- | --- | --- |
| S01 | https://raw.githubusercontent.com/odoo/odoo/20.0/odoo/release.py | Versión declarada por el código, Python y PostgreSQL mínimos |
| S02 | https://raw.githubusercontent.com/odoo/docker/master/20.0/Dockerfile | Imagen mantenida por Odoo; comprobar digest antes de fijarla |
| S03 | https://raw.githubusercontent.com/odoo/odoo/20.0/addons/rpc/controllers/json2.py | Rutas, bearer y ámbito RPC en Community |
| S04 | https://raw.githubusercontent.com/odoo/odoo/20.0/addons/rpc/__manifest__.py | Dependencia base, licencia y auto instalación |
| S05 | https://raw.githubusercontent.com/odoo/documentation/20.0/content/developer/reference/external_api.rst | Contrato JSON-2, permisos, transacciones y limitación documental por planes |
| S06 | https://www.odoo.com/documentation/20.0/applications/inventory_and_mrp/inventory/shipping_receiving/reservation_methods.html | Métodos de reserva; no equivaler borrador a salida física |
| S07 | https://docs.flutter.dev/app-architecture/recommendations | Separación, estado, composición, navegación y modelos |
| S08 | https://docs.flutter.dev/app-architecture/design-patterns/offline-first | Lectura de caché, escritura y sincronización |
| S09 | https://docs.flutter.dev/testing/overview | Alcance de pruebas unitarias, widgets e integración |
| S10 | https://docs.flutter.dev/tools/devtools/memory | Diagnóstico de memoria y retención de objetos |
| S11 | https://docs.flutter.dev/ui/accessibility | Accesibilidad y lista de revisión |
| S12 | https://docs.flutter.dev/ui/adaptive-responsive/best-practices | Adaptación por espacio y conservación de estado |
| S13 | https://learn.microsoft.com/en-us/dotnet/core/resilience/http-resilience | Timeouts, circuit breaker y peligros de reintentar escrituras |
| S14 | https://learn.microsoft.com/en-us/aspnet/core/fundamentals/error-handling-api?view=aspnetcore-10.0 | Errores de API y protección de detalles internos |
| S15 | https://learn.microsoft.com/en-us/aspnet/core/performance/rate-limit?view=aspnetcore-10.0 | Límites y necesidad de comprobarlos con carga |
| S16 | https://learn.microsoft.com/en-us/aspnet/core/security/authentication/identity-api-authorization?view=aspnetcore-10.0 | Gestión de identidad y límites de los tokens integrados |
| S17 | https://cheatsheetseries.owasp.org/cheatsheets/REST_Security_Cheat_Sheet.html | HTTPS, autorización, validación y protección de respuestas |
| S18 | https://cheatsheetseries.owasp.org/cheatsheets/Mobile_Application_Security_Cheat_Sheet.html | Almacenamiento móvil y autenticación en servidor |
| S19 | https://raw.githubusercontent.com/odoo/documentation/20.0/content/administration/on_premise/deploy.rst | Restricción de base, administración, PostgreSQL y despliegue |
| S20 | https://learn.microsoft.com/en-us/aspnet/core/test/integration-tests?view=aspnetcore-10.0 | Host de prueba y pruebas de integración del backend |
| S21 | https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html | Política de credenciales, respuestas genéricas y recuperación |
| S22 | https://docs.flutter.dev/platform-integration/android/setup | Preparación Android, licencias y comprobación del entorno |

## Qué falta comprobar

- Flutter CLI confirmado: 3.47.8 y Dart 3.13.7. `flutter doctor -v` completó, pero Android no está preparado: selecciona Java 8 del PATH y no obtiene su versión; licencias desconocidas; no detectó dispositivo Android. Investigar y configurar el JDK compatible antes de compilar. Chrome no fue encontrado; es independiente de la meta Android.
- Motor Docker y Community 20 comprobados: imágenes Odoo `20.0-20261102` y PostgreSQL `17.11-bookworm`; orden real S00001 confirmada mediante JSON-2. Recursos bajo carga y permisos definitivos siguen pendientes.
- Comportamiento de crear/confirmar, disponibilidad, impuestos, estados y duplicados bajo fallos.
- Proveedor de identidad, almacenamiento técnico de sesiones/idempotencia y paquete de almacenamiento seguro móvil.
- Contratos y versión fijada de dependencias, licencias, avisos de seguridad y actualización reproducible.
- Fecha, integrantes y entorno definitivo que el PDF deja a definición docente.

Las decisiones anteriores son una base investigada, no resultados de pruebas de una aplicación que todavía no existe.

## Viabilidad ejecutada: 12 de noviembre de 2026

- [Inicio ordenado en Compose](https://docs.docker.com/compose/how-tos/startup-order/) y [secretos de Compose](https://docs.docker.com/compose/how-tos/use-secrets/): esperar PostgreSQL saludable, montar secretos desde archivos locales ignorados. Un contenedor iniciado no demuestra disponibilidad HTTP. Comprobación: inicialización completa, consulta y confirmación JSON-2 reales.
- [ACL de Odoo 20](https://github.com/odoo/odoo/blob/20.0/odoo/addons/base/security/ir.access.csv) y [restricción de datos](https://www.odoo.com/documentation/20.0/developer/tutorials/restrict_data_access.html): Ventas/usuario no basta para crear contactos. La prueba recibió 403; se añadió `base.group_partner_manager`, sin convertir la cuenta técnica en administrador. La repetición confirmó S00001. Los grupos estándar aún deben revisarse para producción, incluyendo permisos que excedan el mínimo necesario.
- [Variables de entorno de compilación Dart](https://dart.dev/libraries/core/environment-declarations): separar dominio/prefijo del código de pantallas. Se implementó construcción de URI y cuatro pruebas con dos configuraciones; falta conectarla a bootstrap y al adaptador HTTP. No implica cambio automático de un APK ya distribuido.
- [Compatibilidad Java/Gradle](https://docs.gradle.org/current/userguide/compatibility.html): el scaffold usa Gradle 9.3.1; Java 25 requiere Gradle 9.1 o posterior. Existe JDK 25 en Android Studio. La compilación Android aún no se ha ejecutado, por lo que esta compatibilidad documental no se declara build aprobado.

La prueba sin bearer recibió 401. El rol de base de Odoo no tiene superusuario, creación de bases ni creación de roles. Evidencia y comandos en `ENTORNO-LOCAL.md`. Los cambios aún no tienen un commit propio; los resultados corresponden al árbol de trabajo local de esta fecha.

## Catálogo .NET: decisión del 12 de noviembre de 2026

Se contrastaron [IHttpClientFactory en ASP.NET Core 10](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/http-requests?view=aspnetcore-10.0), [errores de API y Problem Details](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/error-handling-api?view=aspnetcore-10.0) y [JSON-2 de Odoo 20](https://www.odoo.com/documentation/20.0/developer/reference/external_api.html). Se eligió cliente administrado, cancelación, espera acotada, sin redirecciones ni reintentos automáticos y contrato público propio. La disponibilidad Community se comprueba en nuestra instalación local; las restricciones comerciales del alojamiento Odoo Online no sustituyen esa evidencia. Consulta .NET real y rechazo de paginación inválida aprobados; evidencia en ENTORNO-LOCAL.md.

## Adaptador móvil: 12 de noviembre de 2026

Fuentes: [red en Flutter](https://docs.flutter.dev/cookbook/networking/fetch-data), [cliente HTTP y propiedad de recursos](https://pub.dev/documentation/http/latest/) y [MockClient](https://pub.dev/documentation/http/latest/testing/MockClient-class.html). Se adoptó Client inyectado para comprobar contratos sin red, mapeo explícito de JSON y errores tipados de Application. Domain/Application no importan Flutter ni http. Lista vacía es válida; error de red, estado HTTP distinto de 200 o datos malformados no se convierten en catálogo vacío. La pantalla y el cierre del cliente desde composición quedan pendientes.

Diagnóstico de transporte JSON-2: consulta Python con categoría/ID inexistente devuelve []; .NET sin buffer falló filtro. Al materializar cuerpo antes del envío pasó; se sustituyó diagnóstico temporal por LoadIntoBufferAsync para disponer de Content-Length. Repetición real sin logs de cuerpo aprobada. Evidencia apunta a transferencia/cuerpo en el servidor WSGI local, no a semántica de dominio. No se considera causa universal de todos los servidores Odoo. Referencia del controlador: https://raw.githubusercontent.com/odoo/odoo/20.0/addons/rpc/controllers/json2.py. Pendiente prueba de regresión del transporte y diagnóstico a nivel de cabeceras.

Pedidos: revisadas OWASP Authorization Cheat Sheet (https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html) y JSON-2 Odoo20. Identidad desde contexto autenticado, contrato de búsqueda acotado por dueño y comprobación defensiva del objeto devuelto. CreateOrder valida cantidad/IDs/duplicados/clave de operación antes de invocar infraestructura; copia líneas aceptadas. No registrar IOrders ni exponer endpoint hasta implementar identidad real, idempotencia durable y reconciliación. No confundir operaciónId exigida con garantía de idempotencia implementada.

Identidad: documentación Microsoft ASP.NET Core10 Identity y fuente oficial IdentityApiEndpointRouteBuilderExtensions.cs v10.0.0 consultadas. Identity/EF SQLite 10.0.15 resueltos y fijados; persistencia técnica propia, sin tocar tablas Odoo. Registro/login/me reales con UserManager/SignInManager, sin recuperación ficticia. Prueba de caja negra aprobó alta, duplicado, contraseña inválida, login y acceso protegido. Renovación sigue TDD: prueba escrita primero y fallo observado antes de implementación. Validación de ticket protegido, expiración y security stamp siguiendo mecanismos Identity. Pendientes: revocación inmediata, sesiones, límites de tráfico, claves DataProtection persistidas en despliegue, migraciones de producción, confirmación/correo real y cliente Flutter. Tokens integrados no equivalen a proveedor OAuth/JWT completo. Fuente: https://learn.microsoft.com/en-us/aspnet/core/security/authentication/identity-api-authorization?view=aspnetcore-10.0 y https://github.com/dotnet/aspnetcore/blob/v10.0.0/src/Identity/Core/src/IdentityApiEndpointRouteBuilderExtensions.cs

Prácticas de ingeniería aplicadas: pruebas por límites arquitectónicos, TDD y caja negra con proceso real/SQLite aislada, sin claves en salida; cierre del proceso hijo en finally. Límite de autenticación por IP remota con middleware estándar ASP.NET, 30 solicitudes/minuto, sin cola; Identity conserva bloqueo por cuenta. Prueba roja observada antes del código (40 intentos no limitados). No se aceptan X-Forwarded-For sin proxy autorizado. Fuente Microsoft rate-limit y OWASP Authentication Cheat Sheet. Límite es local a una instancia y comparte cuota por IP: requiere revisión de carga y despliegue; no equivale a defensa distribuida completa. https://learn.microsoft.com/en-us/aspnet/core/performance/rate-limit?view=aspnetcore-10.0 https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html

Asociación Identity/Odoo: se evita usar email como identidad de contacto; la correspondencia la crea el servidor y se persiste con restricciones únicas. Para actualizaciones condicionales se verifica el número de filas afectadas, de acuerdo con [ExecuteUpdate y concurrencia](https://learn.microsoft.com/en-us/ef/core/saving/execute-insert-update-delete). No se mantiene una transacción SQLite abierta durante el RPC. El límite entre transacciones independientes de Odoo exige reconciliación, no reintentos ciegos. La documentación Odoo20 no estuvo disponible en una nueva consulta por timeout; se conserva la investigación previa y la verificación real local, sin atribuir a esa consulta contenido no leído.

Checkout atómico Odoo: método dedicado según JSON-2, sin reemplazar backend .NET. Código instalado sale_order.action_confirm y stock.move._action_assign inspeccionados; assigned por sí solo no garantizó ausencia de sobre-reserva en la prueba concurrente. Se comprobó https://github.com/odoo/odoo/blob/20.0/odoo/orm/models.py y el código instalado de try_lock_for_update: bloquea filas disponibles y devuelve solo las bloqueadas; se exige conjunto completo o se aborta. No se envía SQL manual ni se sobrescribe la lógica nativa de reserva. Evidencia y alcance exacto en ENTORNO-LOCAL.md.
