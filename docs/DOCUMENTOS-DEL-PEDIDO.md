# Resumen del pedido y salida Android

Desde el detalle de un pedido propio, «Ver documento» abre una vista previa PDF. Usa exclusivamente el `OrderDetails` obtenido por el lector autenticado del historial. No construye un pedido alternativo ni recalcula totales comerciales: muestra subtotal, impuestos, importes por línea y total recibidos de Odoo a través de la API. Identifica fecha UTC y referencia.

Es un **resumen informativo**, no una factura fiscal. No inventa razón social, identificación tributaria, número autorizado ni estado de pago. La factura legal existente en Odoo necesita su integración específica y no se considera implementada por este resumen.

El generador está en `mobile/lib/features/orders/presentation/documents`: convertir datos a un documento visual pertenece a presentación. No se añaden dependencias PDF a Domain ni Application. `pdf` genera páginas y embebe las fuentes Manrope y Cormorant ya distribuidas, sin descargarlas. `printing` rasteriza la vista previa y comunica con el servicio Android. El documento se genera una vez por detalle/reintento y se reutiliza al imprimir o compartir; no se regenera por cada reconstrucción de la pantalla.

La pantalla no abre impresión ni comparte automáticamente. «Guardar o imprimir» solicita el diálogo nativo, donde las opciones dependen del servicio Android instalado; «Compartir» abre el selector nativo con `pedido-ID.pdf`. No se solicita acceso general al almacenamiento ni se escribe un archivo en una carpeta pública desde Dart. Al compartir, el destinatario y el destino son elegidos por el usuario. No se anuncia que el archivo se imprimió o guardó solo por haber abierto el diálogo.

Una operación en curso bloquea ambas acciones para evitar duplicación. Error o resultado fallido de compartir muestra un aviso genérico que permite reintentar; no incluye datos privados ni errores internos. Un fallo de vista previa ofrece reintentar. No hay una subida automática del documento a otro servicio.

## Evidencia y límites

- TDD: `artifacts/order-document-red.log` registra el fallo anterior a implementar el generador. `order-document-green.log` prueba un PDF válido con 120 artículos, varias páginas y menos de 2 MiB.
- `order-document-actions.log`: abrir la pantalla no imprime ni comparte; un resultado nativo de compartir fallido muestra el aviso. El canal es un doble explícito de prueba; esto no prueba el selector Android real.
- `order-document-regression.log`: 158 pruebas Flutter aprobadas antes de incorporar la nueva prueba del canal; no representa una aceptación nativa completa.
- `order-document-final-regression.log`: regresión completa posterior, 160 pruebas aprobadas el 18-11-2026. Incluye canal de compartir y texto largo. No sustituye la aceptación del visor o diálogo nativos.

`order-document-content-test.log` prueba además un nombre ERP de 1200 repeticiones que ocupa varias páginas. El caso detectó el fallo del bloque indivisible y se corrigió usando texto con paginación explícita, sin truncarlo. `order-document-independent-reader.log` registra lectura con pypdf independiente: 12 páginas, los 120 artículos exactamente una vez, tildes, totales recibidos y fuentes TrueType embebidas. El lector normaliza espacios reconstruidos por posicionamiento PDF, sin normalizar letras ni cifras.

La compilación ARM64 aprobó (`order-document-android-build.log`) y se instaló en el teléfono el 17-11-2026. Ese APK precede la corrección del caso de nombres extremos; no se declara instalado el código posterior. El arranque fue correcto, pero el teléfono estaba en pantalla bloqueada y no se completó revisión visual.

El 18-11-2026 aprobó el recorrido nativo desde cuenta, historial y pedido propios de Odoo. `order-document-native-nonblank.log` y `artifacts/android/integration-history.json` exigen renderizado y más de 100 píxeles de texto oscuro, además de esperar la decodificación antes de capturar. Se revisó `artifacts/android/order-document-real.png`: referencia S00058, línea real y total 28.75 USD visibles. La captura previa en blanco fue prematura y no es evidencia de aprobación visual. El cambio posterior del fondo y borde del visor para usar los tokens del tema está pendiente de nueva captura.

Pendiente: cancelar/guardar desde el diálogo nativo y compartir con una aplicación elegida. No se considera cumplido todo H-06 por la vista previa ni se confunde este resumen con una factura fiscal.

Fuentes: [pdf](https://pub.dev/packages/pdf), [printing](https://pub.dev/packages/printing), [PdfPreview](https://pub.dev/documentation/printing/latest/printing/PdfPreview-class.html).
