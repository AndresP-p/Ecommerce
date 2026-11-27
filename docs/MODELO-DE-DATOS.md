# Modelo de datos: decisiones y auditoría

Documento de trabajo: no certifica que todo el ERP alcance una forma normal determinada.

## Límites de propiedad
ASP.NET Core conserva identidad y coordinación técnica en SQLite. Odoo conserva catálogo, contactos, pedidos, impuestos e inventario en PostgreSQL. Flutter consume contratos de la API; no escribe ninguna base directamente. No duplicar tablas comerciales en la base de identidad para evitar dos fuentes de verdad.

## Identificadores y campos técnicos
| Entidad/campo | Dominio y responsabilidad | Integridad actual |
| --- | --- | --- |
| IdentityUser.Id | Identificador opaco del comprador autenticado | Clave primaria del framework; nunca correo como FK |
| BuyerLink.OwnerId | Comprador dueño de la asociación ERP | PK y FK a IdentityUser, borrado restringido |
| BuyerLink.PartnerId | Entero del contacto Odoo; nulo mientras se resuelve | Índice único; validación positiva en aplicación; falta CHECK positivo en SQLite |
| OrderOperation.OwnerId + OperationId | Comprador + UUID de intención de compra | PK compuesta, FK de comprador, UUID no vacío validado |
| Fingerprint | SHA256 canónico de versión/carrito/aceptación; comprador delimitado por la PK | 64 hexadecimales mayúsculos, CHECK de tipo y longitud |
| AcceptedSignature | Firma de los importes Odoo aceptados inicialmente | Nula para operaciones anteriores; CHECK de 64 hexadecimales minúsculos |
| OrderOperationLines.OwnerId + OperationId + ProductId | Producto dentro de una intención aceptada | PK compuesta, FK a operación con borrado restringido; sin duplicados de producto |
| OrderOperationLines.Quantity | Cantidad aceptada de ese producto en esa operación | CHECK entero de 1 a 999; no se guarda una colección JSON en un campo |
| State | Pending, Unknown, Confirmed o Rejected | CHECK de estados y relación con OrderId |
| OrderId | Identificador interno del pedido ERP | Único; entero positivo obligatorio solo en Confirmed |
| CreatedAt | Instante técnico UTC del servidor | DateTimeOffset; pendiente revisar restricciones de representación persistida |
| sale.order.partner_id + mobile_operation_key | Ámbito de idempotencia por comprador ERP | Unicidad compuesta en el addon; no usar UUID global como identidad del comprador |
| Referencia de pedido | Número visible asignado por Odoo | Separado de ID interno y de clave de reintento |

El ID no autoriza acceso: cada consulta debe comprobar comprador autenticado y asociación ERP. No existe FK entre SQLite y PostgreSQL; la asociación se verifica por API. No crear contactos durante una consulta de historial.

## Atomicidad y dependencias
Un campo es atómico respecto a las operaciones del negocio. Una fecha o un correo no necesitan separarse en caracteres. Una dirección sí requiere componentes si ciudad, país, código postal y calle se validan o utilizan por separado. No inferir apellidos dividiendo nombres humanos por espacios.

Las líneas del pedido son filas relacionadas, no una lista de IDs o cantidades separada por comas. La cantidad pertenece a la línea, el precio comercial vigente al catálogo y el precio aceptado a la transacción histórica. Cambiar el catálogo no debe reescribir el precio de una venta anterior. Moneda, precisión y redondeo forman parte del contrato de importes; no asumir dos decimales para todas las monedas.

## Revisión de formas normales
1NF: evitar grupos repetidos y colecciones codificadas en un campo comercial. 2NF: en relaciones de clave compuesta, cada atributo debe depender de la clave completa. 3NF/BCNF: separar hechos de comprador, producto y transacción; analizar determinantes y claves candidatas, no solo el dibujo de tablas. 4NF: separar relaciones multivaluadas independientes cuando existan. 5NF: descomponer únicamente cuando una dependencia de reunión real lo justifique y la reconstrucción no introduzca datos espurios. No agregar tablas por perseguir una numeración.

Los campos NormalizedEmail/NormalizedUserName son proyecciones canónicas del sistema de autenticación, no una declaración de normalización relacional. Los importes almacenados y campos traducidos del ERP son decisiones del proveedor; no reestructurar Odoo core ni afirmar que cumple 5NF sin analizar sus dependencias.

## Evidencia y pendientes
Las pruebas de integración de SQLite ejercitan FK de comprador, UUID, huella, estados y duplicación de pedido confirmado. Se observó rechazo antes de corregir restricciones. La comprobación previa de datos existentes no encontró operaciones huérfanas, IDs ERP duplicados ni huellas inválidas. No se borraron datos para aplicar restricciones.

Pendiente: fortalecer BuyerLinks en la base, revisar unicidad canónica concurrente de correo, precisión monetaria de extremo a extremo, direcciones y snapshots de aceptación de precios. La auditoría seguirá por campo y comportamiento, incluyendo concurrencia y migraciones sobre datos existentes.

Avance de aceptación durable: `PersistAcceptedOrder` guarda la firma y las líneas relacionadas en el mismo `SaveChangesAsync`, antes del RPC Odoo. La cantidad depende de la clave completa operación/producto, y los atributos de operación no se repiten por línea. El reintento autenticado carga estas filas; no recibe cantidades o precios de reemplazo. Pruebas aprobadas: reapertura de SQLite conserva la aceptación, comprador ajeno no la lee, cantidad cero falla en la base y migrar una operación confirmada anterior conserva su resultado sin inventar aceptación. Siguen pendientes los demás puntos enumerados arriba.

## Fuentes oficiales
- Microsoft, fundamentos de diseño: https://support.microsoft.com/en-us/access/database-design-basics
- Microsoft, transacciones de SaveChanges: https://learn.microsoft.com/en-us/ef/core/saving/transactions
- SQLite, tipado dinámico: https://www.sqlite.org/datatype3.html
- PostgreSQL 17, restricciones: https://www.postgresql.org/docs/17/ddl-constraints.html
- Odoo 20, ORM: https://www.odoo.com/documentation/20.0/developer/reference/backend/orm.html
