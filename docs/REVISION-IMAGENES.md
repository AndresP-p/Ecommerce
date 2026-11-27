# Actualización de imágenes del catálogo

Flutter mantiene `NetworkImage` en su caché aunque el servidor indique `no-store`.
Por eso cada producto expone `imageRevision`, y la aplicación construye su propia
URL `/products/{id}/image?v={revision}` conservando el dominio y prefijo configurados.
No acepta URLs de imágenes proporcionadas por Odoo ni vacía toda la caché al refrescar.

La revisión se calcula en Odoo con SHA-256 sobre las fechas internas de modificación
del producto y su plantilla, conservando microsegundos. No usa la hora de consulta,
no descarga imágenes para enumerar productos y no agrega una columna persistida.
Un cambio de otros datos puede invalidar también la imagen; es una invalidación
conservadora. No ofrece versiones históricas: la ruta devuelve la imagen actual.

La extensión nativa contiene este cálculo; el adaptador .NET lo traduce al contrato
público y rechaza revisiones malformadas. El adaptador Flutter incorpora la revisión
a la URL propia. El dominio móvil solo conoce la URI resultante.
La ausencia del campo se tolera para compatibilidad con versiones anteriores de la
API; la API actual siempre exige una revisión válida del proveedor.

## Evidencia manual del 15 de noviembre de 2026

- Regresión móvil primero roja, luego verde: `artifacts/catalog-image-red.log` y
  `artifacts/catalog-image-green.log`.
- 114 pruebas Flutter: `artifacts/catalog-flutter-full.log`.
- 49 pruebas unitarias .NET: `artifacts/catalog-backend-tests.log`.
- Análisis oficial Dart: 91 archivos, sin incidencias (`artifacts/catalog-analysis.log`).
- 14 escenarios nativos Odoo sin fallos: `artifacts/catalog-addon-full.log`.
- `deployment/check_catalog_image_revision.py` crea un producto etiquetado de prueba,
  modifica imágenes de plantilla y variante en transacciones separadas y consulta
  nuestra API con la identidad restringida de integración. Verifica contenido
  diferente, revisión diferente y estabilidad entre lecturas; elimina el producto
  en `finally`. Resultado: `artifacts/catalog-image-acceptance.json`.
- Las imágenes de color son exclusivamente datos sintéticos de prueba, no contenido
  comercial ni recursos incorporados a la interfaz.
- La edición desde interfaz administrativa y un dispositivo físico siguen sin
  verificarse; se distinguen del recorrido ORM/API/emulador.
- Regresión Android con API real aprobada: catálogo, navegación, cantidades y
  quitar/deshacer (`artifacts/android/integration-shopping.json` y
  `artifacts/catalog-android-shopping.log`). El test espera controles habilitados y
  resultados persistidos; `pumpAndSettle` por sí solo no espera escrituras SQLite.
  Este recorrido de carrito no cambia imágenes; el indicador Android del informe
  de API original se conserva como evidencia del alcance de aquella ejecución.
- Aceptación adicional real: `python deployment/check_android_image_refresh.py`.
  `artifacts/android/integration-catalog-image.json` acredita imagen roja antes y
  azul después del cambio en Odoo, revisión diferente y mismo PID Android. Los
  píxeles provienen de RawImage decodificado; las capturas son
  `catalog-before-change.png` y `catalog-after-change.png`. La señal de Logcat usa
  un identificador único de fixture, sin credenciales, para coordinar la escritura
  administrativa. Se eliminan producto/categoría y se cierra el monitor al terminar.

## Fuentes oficiales

- [Caché de NetworkImage](https://api.flutter.dev/flutter/painting/NetworkImage-class.html).
- [Producto y relación con imagen de plantilla en Odoo 20](https://github.com/odoo/odoo/blob/20.0/addons/product/models/product_product.py).
- [Campos binarios de Odoo 20](https://github.com/odoo/odoo/blob/20.0/odoo/orm/fields_binary.py).

Las escrituras binarias de aceptación usan `BinaryBytes`, el tipo nativo de Odoo 20.
No se escriben tablas de negocio por SQL ni se amplían permisos de integración.
