# Matriz de requisitos y aceptación

Fecha de revisión: 2026-11-20. Estado general: **en desarrollo y verificación incremental**. La evidencia del último ciclo cubre la API con Odoo real, el paquete Linux en contenedor y una apertura de catálogo y carrito en un emulador. La publicación pública y la aceptación completa de la revisión actual en teléfono siguen por verificar.

Origen: **PDF** = requisito del documento docente; **H** = requisito anterior aplicable solicitado por Andrés; **M** = mejora propuesta para su visión ampliada. Una ampliación no aumenta por sí sola la calificación ni elimina requisitos del PDF.

## Evidencia de la revisión actual

| Alcance | Comprobado | Pendiente |
| --- | --- | --- |
| RF-01, RF-02, RF-07 · Catálogo Odoo → API → Android | Búsqueda y recorrido de categorías en Odoo real. Cambio de imagen de plantilla/variante, precios y distintivo Nuevo en `artifacts/catalog-image-acceptance.json` y `artifacts/catalog-variant-price-acceptance.json`. Catálogo cargado en emulador en `artifacts/android/ecommerce-smoke.png`. | Confirmar en el teléfono el refresco de una foto en catálogo y carrito. Cargar productos comerciales autorizados para la demostración. |
| RF-03, RF-05, RN-01–03, RN-05–06 · Carrito y confirmación | Agregado nativo en `artifacts/android/ecommerce-cart.png`. Importe definitivo, cambios de precio, reintento idempotente y una sola orden real en `artifacts/checkout-api-acceptance.json`. Última unidad y confirmaciones simultáneas en `artifacts/stock-concurrency.json`. | Repetir compra completa en Android con la revisión actual. La evidencia de reinicio de Android del 14-11-2026 corresponde a una revisión anterior. |
| RF-04, RF-06, RN-04, RNF-01 · Cuenta e historial | Registro, login y revocación en la API actual. Sesión sobrevive al reinicio y rotación en `artifacts/data-protection-restart.json`. Pedido propio visible y ajeno denegado en `artifacts/checkout-api-acceptance.json`. Registro y edición recuperados tras un rechazo de Odoo con `deployment/check_buyer_name_recovery.py`. | Ejecutar registro, edición y pedidos en teléfono con la revisión actual. |
| RNF-02–06, H-12–13 · Arquitectura, robustez y operación | Capas y flujos en `ARQUITECTURA-Y-PLAN.md`. 185 pruebas Flutter en `artifacts/latest-flutter-regression.log`. Contrato de 16 operaciones, dos prefijos y migración/arranque Linux en `artifacts/openapi-acceptance.json`, `artifacts/path-base-acceptance.json` y `artifacts/linux-contact-bootstrap.log`. | Repetir la instalación en el servidor definitivo, verificar HTTPS y aislamiento externo, y completar la revisión de accesibilidad y recursos en teléfono. |

## Funcionalidad del PDF

Avance 18-11-2026, H-06: resumen informativo PDF desde el detalle propio, vista previa y acciones explícitas de guardar/imprimir o compartir implementadas. Regresión Flutter 160/160; lector independiente verifica 120 artículos en 12 páginas, fuentes y totales. La aceptación nativa con Odoo sigue pendiente, igual que la factura fiscal real; ver `DOCUMENTOS-DEL-PEDIDO.md`. No se declara cumplido H-06 completo.

Las rutas son propuestas de nuestra API y podrán ajustarse manteniendo trazabilidad. No son endpoints oficiales de Odoo.

| ID / aceptación | Caso de uso | API propuesta | Comprobación prevista |
| --- | --- | --- | --- |
| RF-01 / CA-01 | Listar productos y consultar detalle | GET `/api/products`, GET `/api/products/{id}` | PA-02/PA-05; cambio real en Odoo visible al actualizar; imagen, detalle y datos faltantes sin cierre |
| RF-02 / CA-02 | Consultar categorías y filtrar | GET `/api/categories`, GET `/api/products?categoryId=...` | Filtro exacto; categoría sin productos muestra estado vacío |
| RF-03 / CA-03 | Agregar, modificar y quitar artículos | Local; servidor revalida al crear pedido | PA-01; cantidades positivas, subtotal orientativo coherente y eliminación |
| RF-04 / CA-04 | Registrar comprador e iniciar sesión | POST `/api/auth/register`, POST `/api/auth/login` | Credenciales inválidas rechazadas; llamadas protegidas reales; sin secretos Odoo en móvil |
| RF-05 / CA-05 | Confirmar pedido | POST `/api/checkout/quote`, POST `/api/checkout/confirm` | PA-03/PA-05/PA-06; identificador real; una sola creación; rechazo sin pedidos parciales |
| RF-06 / CA-06 | Consultar pedidos y detalle propios | GET `/api/orders`, GET `/api/orders/{id}` | PA-04 y prueba real con dos compradores; estados correctos; acceso ajeno denegado |
| RF-07 / CA-07 | Administrar productos y existencias | Interfaz Odoo; consultas posteriores en nuestra API | Modificar producto/precio/stock en Odoo y observarlo desde móvil |

## Reglas y requisitos técnicos del PDF

| ID | Obligación | Evidencia prevista |
| --- | --- | --- |
| RN-01 | Cantidad mayor que cero | PA-01/PA-03, incluidos cero, negativo y contrato numérico inválido |
| RN-02 | Importe definitivo validado con información vigente | Manipular precio y total móvil no altera la autoridad comercial |
| RN-03 | Sin pedidos vacíos ni productos inválidos/no disponibles según Odoo | PA-03 y rechazo real en integración |
| RN-04 | Acceso según identidad autenticada | PA-04 y dos cuentas; cambiar ID no cambia permisos |
| RN-05 | Sin confirmación falsa ni duplicados ante fallo | Timeout, reintento, concurrencia y reconciliación de resultado incierto |
| RN-06 | Odoo controla impuestos, precios, existencias y estados | Comparar móvil/API con pedido real, moneda y configuración Odoo |
| RNF-01 | Seguridad y autenticación documentada | Revisión de secretos y permisos; pruebas de endpoints protegidos |
| RNF-02 | Cuatro capas en ambos desarrollos | Diagrama, referencias/importaciones y explicación de catálogo/pedido |
| RNF-03 | Robustez ante red, validación y no autorizado | Pruebas de estado visual y fallo de integración sin cierre inesperado |
| RNF-04 | Instalación reproducible y datos de prueba sin credenciales reales | Repetir instalación en entorno limpio mediante guía |
| RNF-05 | Trazabilidad y contrato HTTP | Matriz con resultados y contrato OpenAPI verificado |
| RNF-06 | HTTPS externo y aislamiento | Móvil solo habla con API; PostgreSQL no público; secretos solo servidor |

Otros entregables: fuente completa; Odoo reproducible; configuración de ejemplo y despliegue; documentación API/arquitectura/ejecución; diagrama móvil y dos flujos; demostración y defensa técnica de cada integrante. No se requieren pagos reales ni módulos Python propios por defecto.

## Pruebas mínimas del PDF

| ID | Alcance | Ejecución exigida | Estado actual |
| --- | --- | --- | --- |
| PA-01 | Carrito móvil: agregar/modificar/quitar y rechazar cantidades no positivas | Automatizada sin Odoo | Reglas aisladas y recorrido Android shopping aprobados; incluye cantidades, quitar y deshacer. Carrito SQLite conectado: pruebas locales y aceptación Android de cantidad/quitar/deshacer, restauración entre procesos y consumo atómico aprobadas el 14-11-2026; un pedido nativo S00105 pese a respuesta perdida |
| PA-02 | Application móvil: catálogo y fallo del repositorio | Automatizada con doble, sin red | Aprobada 2026-11-12: productos y fallo del repositorio; ver ENTORNO-LOCAL.md |
| PA-03 | Application .NET: pedido inválido no invoca creación | Automatizada con doble | Aprobada aislada; confirmación real además rechaza aceptación alterada/cambio de precio sin creación parcial (checkout-api-acceptance.json) |
| PA-04 | Autorización .NET: pedido de otro cliente | Automatizada con identidad simulada; complementar con autenticación real | Aprobada aislada y en caja negra real con compradores distintos; consulta/reintento ajenos devuelven 404 (checkout-api-acceptance.json) |
| PA-05 | API .NET ↔ Odoo: catálogo y pedido con ID verificable | Integración real; automatizar cuando el entorno lo permita | Aprobada automatizada: catálogo .NET y pedido real S00002, recuperación tras respuesta perdida; alcance y fixture en ENTORNO-LOCAL.md |
| PA-06 | Móvil ↔ API ↔ Odoo y fallo de red/respuesta | Aceptación reproducible con pasos/capturas; ampliar automatización | Aprobado el escenario Android de compra real con respuesta de confirmación perdida y recuperación sin duplicado, 2026-11-14 (checkout-native-verification.json). Reinicio por force-stop con proceso previo vivo, renovación automática de sesión cifrada y misma operación también aprobado (checkout-process-restart.json). Pendientes los demás fallos/variantes; no implica completar todos los RF |

## Requisitos anteriores aplicables

Estos requisitos pasan a formar parte del alcance de trabajo del usuario. Su detalle se adapta al móvil y a Odoo; no se trasladan reglas comerciales de NorthWind sin análisis.

| ID / origen | Requisito conservado | Aceptación para este proyecto |
| --- | --- | --- |
| H-01 | Validación completa de formularios y filtros | Obligatorios visibles, longitudes y formatos por campo; validar al escribir/pegar y en servidor; errores vinculados al campo |
| H-02 | Tratamiento de `/` según el campo | Conservar restricción de entradas humanas donde aplique y permitir direcciones; no filtrar contraseñas ni mutilar nombres/códigos reales recibidos de Odoo; definir contrato antes de implementar |
| H-03 | Borradores protegidos frente a cierre accidental | Conservar información durante navegación, teclado y errores; confirmación antes de descartar cambios importantes |
| H-04 | Selección de producto y duplicados de línea | Cerrar selector tras agregar, mostrar producto y combinar/rechazar duplicados según regla explícita; cantidades editables en carrito |
| H-05 | Disponibilidad actualizada y compras simultáneas | Refrescar información y revalidar en Odoo; prueba de dos compradores; no descontar stock físico por editar borrador |
| H-06 | Confirmación, impresión y documentos | Vista previa antes del pedido; documento real asociado al pedido o factura existente, con opciones de ver/guardar/imprimir compatibles con plataforma; no llamar factura a un pedido no facturado |
| H-07 | Búsqueda, filtros y paginación accesibles | Filtros consistentes, recuperación de estado y controles accesibles sin recorrer listas extensas; adaptar patrón a móvil |
| H-08 | Fechas coherentes | Rango válido; impedir fechas futuras cuando se consulta exclusivamente historial emitido; fechas de entrega pueden ser futuras; zona horaria explícita |
| H-09 | Diseño y avisos consistentes | Acciones alineadas, eliminación con tratamiento destructivo, una sola acción de cierre equivalente; confirmaciones compactas y contexto preservado |
| H-10 | Notificaciones útiles y privadas | Solo eventos y destinatarios autorizados; evitar avisos duplicados; estados de envío verificables si se añade correo/push |
| H-11 | Seguridad de cuenta y recursos propios | Autenticación, permisos por objeto, límites de acceso, secretos protegidos, expiración/logout y pruebas negativas |
| H-12 | Despliegue y operación comprensibles | Android instalable, servidor Linux reproducible, health/readiness, comandos de arranque/parada y fuente separada de artefactos |
| H-13 | Dominio y rutas adaptables por entorno | API base y URL pública configurables; sin dominios incrustados en lógica o pantallas; proxy/HTTPS/prefijos y enlaces comprobados con dos configuraciones distintas |

La configuración existente de contraseñas de NorthWind no se cambia. Para la nueva aplicación se documentará una política propia con base en S21. La exclusión anterior de respaldos automáticos no se convierte en permiso para borrar datos; este plan no crea tareas de respaldo ni altera NorthWind.

## Mejoras para ampliar la demostración

Son candidatas dentro de la ampliación autorizada. Se implementan después del recorrido obligatorio real y cada una necesita aceptación y documentación específica.

| ID / origen | Mejora | Evidencia útil y condición |
| --- | --- | --- |
| M-01 | Carrito persistente y caché identificada | Reiniciar móvil conserva borrador; sin red no se inventa confirmación ni disponibilidad |
| M-02 | Seguimiento del pedido | Estados derivados de Odoo; actualizar sin confundir confirmado, reservado, enviado y facturado |
| M-03 | Recuperación de cuenta y gestión de sesiones | Correo/token de recuperación real, de un uso y con expiración; sesión revocada no recupera permisos |
| M-04 | Resumen de compra vigente | Cambio de precio/impuesto/stock requiere comportamiento explícito y aceptación del comprador cuando corresponda |
| M-05 | Accesibilidad y adaptación | Teléfono/tableta, texto ampliado, lector de pantalla, teclado y orientación sin pérdida de contenido |
| M-06 | Diagnóstico y rendimiento | Correlación de operación sin datos sensibles; medición de latencias y memoria bajo recorridos repetidos |
| M-07 | Calidad automatizada | Formato/análisis, tests relevantes, revisión de dependencias y build reproducible por revisión de código |

No se añade por defecto pagos, IA, microservicios, un ERP paralelo o reservas temporales propias. Cualquier ampliación posterior debe mejorar una necesidad concreta y respetar el alcance docente.

## Cierre de cada requisito

Al ejecutar, añadir resultado, fecha, revisión, comando y evidencia. Un requisito no pasa a completado solo porque tenga una clase, pantalla o test con su nombre. Una función con servicios simulados no satisface la aceptación de integración real.

## Avance verificable del 12-11-2026 (no cierre de RF completo)

- RF-05/RN-05/H-05: addon Odoo atómico; 7 escenarios ERP y aceptación HTTP de dos compradores/una unidad y misma clave concurrente aprobados en configuración local. Dos pruebas .NET de recuperación real antes/después del envío aprobadas. Falta checkout Android, aceptación de precio y ampliar configuraciones de stock soportadas.
- RF-06/RN-04: API propia autenticada de historial/detalle aprobada por caja negra con dos cuentas reales, importes/líneas desde Odoo y ajeno 404. Falta separar provisión de comprador de lectura y conectar pantallas Flutter/Android.
- RNF-02/RNF-03: 23 unitarias .NET y 8 integración local aprobadas; los procesos de caja negra usan utilidad compartida con cierre en finally. Estos conteos no sustituyen pruebas de extremo a extremo Android ni auditoría final.


## Historial filtrado verificado, 14-11-2026

RF-06/H: consulta por referencia literal, estado e intervalo de días UTC con paginación/conteo derivados del mismo dominio Odoo. Caja negra real con dos compradores aprobada (`history-filter-acceptance.json`), incluido 404 ajeno y 400 en filtros mal formados/futuros/fraccionarios. Interfaz Android: acceso, filtro por referencia, vacío, limpieza y detalle con total real aprobados (`artifacts/android/integration-history.json`); capturas revisadas. Widget tests adicionales verifican calendario limitado a hoy, cancelar sin cambiar consulta, offset reiniciado, texto ampliado/teclado y respuesta tardía de otra sesión. No cierra documentos/impresión ni todos los escenarios del historial.


## Contrato HTTP verificado, 14-11-2026

RNF-05: documento generado en docs/openapi.json, guía docs/API.md y verificador manual deployment/check_openapi.py. Las 15 operaciones, referencias, cuerpos, sesiones reales, protección de rutas y desactivación por defecto en Production cuentan con evidencia. Lectura y validación oficial de Microsoft.OpenApi aprobadas; regresiones reales de identidad/compra también aprobadas. La revisión productiva de prefijos/HTTPS y el resto de requisitos siguen pendientes.

## Sesiones e imágenes, 15-11-2026

RNF de seguridad: perfil de Data Protection con claves cifradas fuera de la publicación,
certificados privados, continuidad entre procesos, cierre global y rotación manual
verificados en Windows. Guía: `CLAVES-Y-SESIONES.md`. No demuestra todavía permisos
Linux, despliegue HTTPS ni política de reutilización de refresh tokens.

RF-07: cambios reales de imágenes de plantilla/variante en Odoo llegan a nuestra API
con contenido y revisión diferentes. Flutter usa esa revisión como clave de caché
sin cambiar el dominio/prefijo ni aceptar URLs externas. Lecturas repetidas conservan
la revisión. Ver `REVISION-IMAGENES.md` y `catalog-image-acceptance.json`.
El cambio visual en el mismo proceso Android está aprobado en
`artifacts/android/integration-catalog-image.json`: se verifican píxeles decodificados
rojos antes y azules después del cambio ORM en Odoo y del refresco explícito.
Pendientes: edición desde interfaz administrativa y dispositivo físico; las pruebas
de proveedor/emulador no se presentan como aceptación de esos pasos.
