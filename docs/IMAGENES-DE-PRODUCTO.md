# Cargar y presentar fotografías

La fotografía se administra en la ficha del producto de Odoo. No hay un segundo formulario de carga en Flutter: el comprador solo consulta el catálogo. El administrador carga la imagen, guarda el producto y usa la actualización del catálogo para consultar el cambio. No debe preparar una miniatura ni modificar código por cada fotografía.

## Formatos comprobados

JPEG, PNG y WebP están comprobados con el ORM real del Odoo 20 instalado. Se probaron imágenes horizontales y verticales, transparencia PNG y orientación de cámara EXIF. Las imágenes sintéticas de esta aceptación se revierten al terminar; no son fotografías comerciales incorporadas al catálogo.

El procesador propio genera una derivada WebP de hasta 512 píxeles en su lado mayor, mantiene la proporción, conserva transparencia y no amplía fotografías pequeñas. Retira metadatos de cámara de la salida pública. La app recibe esa derivada por la API, no una URL privada ni las credenciales de Odoo. El original administrado por Odoo no se sustituye por esta derivada.

La conversión es necesaria porque el procesador nativo de Odoo 20 evita redimensionar WebP en ciertos caminos; no basta con asumir que `image_512` siempre mide 512 píxeles. Se comprobó contra su código instalado y una carga real. `mobile_image_512` comparte el procesador probado y declara dependencias tanto de la variante como de la plantilla para evitar conservar una derivada antigua al sustituir una fotografía.

La normalización tiene límites de entrada de 16 MiB y 50 millones de píxeles, y salida de 512 KiB. Si no puede procesarse, no se envía el original sin límite. Estos límites protegen el procesamiento de la derivada; no sustituyen los límites de subida HTTP ni una revisión completa del formulario administrativo.

No se declara soporte para HEIC, SVG, GIF animado u otros formatos por el hecho de que el navegador pueda seleccionarlos. Las restricciones ORM de plantilla y variante validan la imagen al guardar y devuelven un mensaje claro ante formatos incompatibles. `odoo-image-upload-validation-red.log` detectó la aceptación anterior de un SVG que la app no podía mostrar; `odoo-image-upload-validation-green.log` comprueba su rechazo y que la foto anterior se conserva en ambos casos. La prueba ORM no equivale a probar el selector de archivos de Odoo en navegador; la herramienta de control Windows falló al iniciar y esa aceptación visual sigue pendiente.

## Estilo compartido

`ProductMedia` se reutiliza en catálogo, detalle y miniaturas del carrito. La fotografía usa ajuste completo (`contain`) para mostrar el producto sin deformarlo ni recortarlo para llenar el marco. El fondo y las divisiones provienen del tema editorial de la app; los espacios libres por diferencia de proporción se integran con ese fondo. Se mantienen iconos comunes de ausencia de imagen, carga y reintento, además de las acciones de ver y agregar existentes.

La revisión del medio cambia cuando se modifica la imagen de plantilla o variante; el identificador incluye la versión del procesador para no reutilizar una imagen anterior al cambio de formato. La descarga es independiente de las páginas de productos y el listado no incorpora imágenes base64 a sus respuestas.

## Evidencia

- `image-normalization-red.log` y `image-normalization-green.log`: TDD del procesador en el contenedor Odoo, con proporciones, orientación, transparencia, imágenes pequeñas y rechazo de datos inválidos.
- `odoo-image-normalized-orm-red.log` y `odoo-image-normalized-orm-green.log`: campo real, cinco casos y sustitución horizontal/vertical; el segundo detectó y corrigió la invalidación de caché entre plantilla y variante.
- `image-normalization-api-red.log` y `image-normalization-api-green.log`: integración del nuevo campo en la API; 68 pruebas unitarias .NET aprobadas.
- `image-normalization-integration.log`: 53 pruebas de integración aprobadas y dos omitidas declaradas, con aceptaciones separadas.
- `product-media-fit-red.log` y `product-media-fit-green.log`: miniaturas sin recorte; carga y ausencia siguen diferenciadas.
- `image-normalization-real-api.log`: Odoo→API real aprobado, formato WebP y límite de salida comprobados, cambio de imagen de plantilla y variante con revisión estable entre lecturas. El producto de aceptación se elimina al terminar.
- `image-normalization-mobile-regression.log`: regresión móvil completa, 162 pruebas aprobadas.

El módulo `mobile_checkout` se actualizó en el Odoo local y la API de desarrollo en 18083 usa la compilación aislada `artifacts/dotnet-image-normalization`. El paquete Linux anterior todavía necesita regenerarse con estos cambios antes de desplegarlo; no confundir ese paquete con la versión actualmente verificada del código.

`image-normalization-native-refresh.log` y `android/integration-catalog-image.json` acreditan el recorrido Odoo→API→Android en emulador: imagen inicial roja y nueva azul decodificadas, revisión modificada, mismo proceso Android y miniatura del carrito decodificada. El producto temporal se eliminó al finalizar. No constituye una medición de rendimiento en dispositivo físico.

Pendiente: carga mediante el navegador administrativo. No se declara completada toda la administración de imágenes por estas pruebas.

Fuentes: [campos Image de Odoo](https://www.odoo.com/documentation/19.0/developer/reference/orm.html), [código Odoo 20](https://github.com/odoo/odoo/blob/20.0/odoo/tools/image.py), [BoxFit de Flutter](https://api.flutter.dev/flutter/painting/BoxFit.html).
