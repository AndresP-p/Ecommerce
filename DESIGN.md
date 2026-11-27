# Diseño de comercio móvil

## Dirección actual
El 16-11-2026 el usuario eligió expresamente la propuesta 01, **editorial premium**, y pidió consistencia en cada pantalla. La referencia aprobada se conserva en `docs/design/editorial-premium-reference.png` (cuadrante superior izquierdo). Se traslada su tipografía, ritmo y jerarquía; las fotografías de lámpara/jarrón del boceto no se convierten en productos del ERP ni recursos de la app. Se conservan las funciones, textos comerciales veraces y controles Android.

## Identidad y componentes
Cormorant Garamond aporta títulos editoriales y nombres/precios de producto; Manrope conserva claridad en texto funcional, campos, controles y cantidades. Ambas fuentes se distribuyen dentro de la app desde Google Fonts con sus licencias OFL, sin descargas al navegar. Papel #FAF9F6, tinta #202223, texto secundario #625F59, divisiones #D9D6CE y selección #E6E3DC. Los roles de ColorScheme se definen en un único tema para evitar acentos púrpura derivados o colores distintos por pantalla. Los errores mantienen significado destructivo propio. Sin neón ni fotografías ficticias incorporadas.

Catálogo: el usuario eligió lista compacta como vista inicial, con alternativas Cuadrícula y Colección. Un único anclaje de menú de 48 dp muestra el icono actual; al abrirlo aparecen iconos, nombres y selección, sin un selector grande permanente. La lista usa imagen de 128 dp a la izquierda y texto funcional legible; con texto ampliado se apila. La cuadrícula adapta columnas al ancho y reduce a una cuando hace falta. Colección usa una entrada amplia. Búsqueda y categoría son una sola consulta aplicada; cambiar de vista conserva datos y filtros. La recarga está junto al control de vista. Categorías se despliega en un panel inferior acotado, con búsqueda local cuando hay muchas opciones.

La carga de productos es automática al acercarse al final, con cursor nativo por ID, construcción diferida y protección contra consultas simultáneas o respuestas obsoletas. No se muestran botones de paginación ni Ver más. Un error al anexar conserva los artículos anteriores y ofrece reintento explícito. El área fotográfica delimita el producto sin una tarjeta adicional. Las imágenes proceden de Odoo por la API propia; ausencia y error conservan estados distintos y reintento. Las fotografías y cantidades de las propuestas visuales eran ejemplos de diseño y no se incorporaron al catálogo.

Detalle de pedido: referencia y fecha sobre la superficie principal; estado real de pedido y facturación separados; contorno solo para artículos, importes y entrega. Evitar un marco por dato. SectionPanel reutiliza encabezado y límite de grupo. No inventar etapas de envío ni declarar facturado un pedido sin factura.

## Verificación
Pruebas de reflujo a 320 px y texto 200%, acciones de catálogo/carrito y autorización de historial. Las capturas Android deben actualizarse después de cada cambio de composición significativo. Las pruebas verdes verifican comportamiento, no aceptación estética. La dirección editorial está aprobada; el acabado renderizado, las demás superficies y los recursos comerciales siguen sujetos a verificación.

## Referencias oficiales
- Estructura de compra: https://www.ikea.com.hk/en/campaign/ikea-app
- Tipografía y licencia: https://github.com/google/fonts/tree/main/ofl/manrope
- Accesibilidad: https://docs.flutter.dev/ui/accessibility

No se han incorporado logos ni fotografías generadas. Mostrar cualquier propuesta generada al usuario antes de incorporarla sigue siendo obligatorio.


Ajuste aprobado el 19-11-2026: composición C del tablero `docs/design/proposals/catalog-missing-photo-options-20261118.png`, con el símbolo de ausencia de B. Ver y Agregar se sitúan fuera de la fotografía, bajo los datos, con icono y texto. Las tres vistas reutilizan ProductTile y MediaAction: un acceso por acción, fondo transparente, objetivos de al menos 48 dp y respuesta de pulsación solo en el glifo de 18 dp. Wrap permite reorganizar los controles al ampliar texto. La imagen ausente queda centrada, sin silueta ficticia ni texto Foto pendiente y sin reservar hueco para controles superpuestos. Nuevo se sitúa sobre los datos, como en la propuesta C. El modelo/atributos no cambian al alternar vistas. En lista la imagen ocupa 38 % del ancho disponible; con texto ampliado se apila. Catálogo, detalle y carrito conservan image_outlined como símbolo compartido. Las fotografías no son accesos adicionales a detalle.

## Información y lenguaje para compradores

Mostrar primero lo que permite decidir o actuar. Ayuda contextual al aparecer una duda o un error; evitar párrafos que expliquen la implementación.

| Superficie | Datos principales | Ayuda cuando hace falta |
| --- | --- | --- |
| Catálogo | Fotografía disponible, nombre, precio/moneda y categoría | Ausencia de resultados y reintento de carga |
| Producto | Nombre, precio y descripción real disponible | Aviso breve de revisión del total; sin inventar atributos o existencias |
| Carrito | Producto, cantidad, subtotal y total estimado | Impuestos/total se revisan antes de confirmar; Deshacer al quitar |
| Revisión | Artículos/cantidades e importes reales de la cotización: subtotal, impuestos y total/moneda | Cambio de precio o disponibilidad obliga a revisar; descuentos/cargos solo con datos reales |
| Resultado | Referencia y estado verificable del pedido | Pendiente requiere comprobar; no se presenta como éxito |
| Cuenta e historial | Acceso a pedidos propios, fecha, referencia, importe y estado | Expiración de sesión indica volver a iniciar sesión |

En la interfaz se habla de compra y pedido; no de Odoo, JSON, claves, operaciones técnicas ni etapas del proyecto. Los estados desconocidos no muestran códigos internos. El cierre global de sesión explica que afecta a todos los dispositivos. Las reglas de contraseña aparecen junto a ese campo al crear cuenta, y cada error de entrada se vincula al campo correspondiente.

Las carencias de datos se resuelven en el contrato, no con texto inventado: siguen pendientes completar todos los datos útiles de confirmación, entrega y documentos dentro del alcance acordado. La fecha, el importe y el estado se leen del servidor; una interfaz breve no justifica ocultar costes reales o inventar envío gratuito.

Criterios contrastados con [Apple: escritura de interfaces](https://developer.apple.com/design/human-interface-guidelines/writing), [NN/g: errores comprensibles y recuperables](https://www.nngroup.com/articles/error-message-guidelines/) y [Baymard: resumen y total visibles antes de confirmar](https://baymard.com/blog/payment-ux).


Historial: una acción de filtros en la barra abre un panel con número, estado y fechas. Se conserva el tema y los controles nativos; aplicar y limpiar tienen resultados distintos, cerrar conserva la consulta anterior. El contenido se desplaza con teclado/texto ampliado y la paginación permanece fuera de la lista de resultados. Un resultado vacío filtrado explica que no hay coincidencias, sin afirmar que el comprador nunca hizo pedidos.
