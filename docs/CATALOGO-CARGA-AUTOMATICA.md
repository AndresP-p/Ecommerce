# Catálogo: tres vistas, búsqueda y carga automática

16 de noviembre de 2026. Elección del usuario: lista compacta inicial, alternativa de cuadrícula y colección, carga al desplazarse sin paginación ni botón Ver más. El menú ocupa un anclaje de 48 dp. Los filtros se despliegan en un panel inferior acotado y no ocupan permanentemente la pantalla.

## Responsabilidades

- `CatalogFilter`: validación y normalización compartidas de texto/categoría.
- `ListProducts`: frontera de consulta y reglas de paginación/cursor.
- `CatalogFeed`: cursor, consultas activas, resultados, fin de lista, error y generaciones de filtros. No importa Flutter ni HTTP.
- `HttpCatalogRepository`: contrato, codificación de URI y conversión de fallos de transporte.
- `CatalogView`: desplazamiento, composición y acciones del usuario.
- `CatalogLayoutMenu`, `CatalogCategoryPicker` y `CatalogSearchControls`: controles reutilizables sin acceso propio al ERP.
- `ProductTile` y `MediaAction`: una acción de detalle y una de agregar; en compacta flotan por separado sin marco compartido. `ProductMedia` comparte el símbolo de imagen ausente con el carrito.

## Invariantes

La carga solicita 21 filas nativas ordenadas por ID, conserva 20 y usa la adicional para detectar continuación. La siguiente consulta usa `afterId` del último producto conservado; no aumenta offset ni termina artificialmente al alcanzar 10 000 entradas. Búsqueda y categoría viajan juntas en cada solicitud.

Una carga adicional en curso no se duplica. Reiniciar filtros cambia la generación y descarta respuestas antiguas. Un error al anexar conserva los artículos cargados y permite reintentar el mismo cursor. Se verifica orden estricto de IDs para evitar anexar duplicados o entrar en bucle por una respuesta inválida. Cambiar de vista conserva consulta y resultados, sin volver a descargarlos.

El texto puede editarse localmente; enviar búsqueda o seleccionar categoría aplica el texto visible. Cancelar el panel conserva la consulta anterior. La recarga conserva los filtros aplicados. La lista construye filas bajo demanda y solo carga imágenes de widgets construidos; no representa miles de fotografías simultáneamente.

## Evidencia

- **140 pruebas Flutter aprobadas**, `artifacts/catalog-floating-full-tests.log`.
- **112 archivos Dart sin incidencias**, `artifacts/catalog-floating-analysis.log`.
- **57 pruebas unitarias .NET aprobadas**, `artifacts/catalog-cursor-unit.log`.
- **41 pruebas de integración .NET aprobadas y 2 omitidas**, `artifacts/catalog-browser-dotnet-integration.log`. Las omitidas no se cuentan como aprobadas.
- Odoo y API reales: `artifacts/catalog-cursor-blackbox.log`, con nombre/código, Unicode, comodines literales, categoría, cursor y entradas inválidas; registros temporales identificados y eliminados al finalizar.
- Android real en emulador: `artifacts/catalog-floating-native.log` y `artifacts/android/integration-catalog-browser.json`. Capturas `catalog-layout-compact.png`, `catalog-layout-grid.png`, `catalog-layout-collection.png` y `catalog-category-panel.png`.
- Volumen: catálogo aislado de 10 000 entradas y carrito de 100 artículos. Es evidencia de construcción diferida y layout, no de rendimiento del ERP con 10 000 registros ni de FPS físicos.

## Teclado y límites de la aceptación

El primer recorrido nativo descubrió que la segunda inyección de texto quedaba vacía. Se comprobó el valor del controlador, no solo la aparición de un producto que ya estaba visible. La documentación de Flutter advierte que `TestTextInput.enterText` puede desincronizar un IME real. Este flujo registra un teclado de prueba y lo libera al finalizar; su informe declara `real_ime_input: false`. No se modificó el buscador de producción para ocultar ese fallo de la herramienta. La prueba de teclado Android real se registra por separado.

El flujo no confirma compras. Las fotografías ausentes no se sustituyen por imágenes comerciales inventadas. Faltan perfilado físico fiable, auditoría de TalkBack y ampliar la matriz de dispositivos. La instalación normal en teléfono se distingue del ejecutable de integración.

## Instalación física

Se instaló la aplicación normal en Android 14 ARM64, sin credenciales de integración compiladas. La API local se alcanza por un reenvío USB del puerto 18083. No es todavía una URL pública ni una configuración productiva. El arranque en frío de actividad informado por Android fue de 1683 ms; esa cifra no mide FPS ni la latencia completa del catálogo.

Captura revisada: `artifacts/android/physical-catalog-updated.png`, con tres controles de cabecera, lista compacta, símbolo de imagen ausente y acciones flotantes. `physical-search-focus.png` muestra el teclado real abierto. La secuencia de escritura por ADB no produjo una consulta verificable: permanece pendiente; no se declara que el teclado real haya aprobado el flujo completo. No se introdujeron condiciones por fabricante en los layouts.

Fuentes: [Flutter: MenuAnchor frente a PopupMenuButton](https://api.flutter.dev/flutter/material/PopupMenuButton-class.html), [paneles inferiores](https://api.flutter.dev/flutter/material/showModalBottomSheet.html), [construcción diferida](https://api.flutter.dev/flutter/widgets/ListView/ListView.builder.html), [advertencia sobre IME e inyección de texto](https://api.flutter.dev/flutter/flutter_test/TestTextInput/enterText.html).
