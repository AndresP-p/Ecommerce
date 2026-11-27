# Revisión editorial en Android

16 de noviembre de 2026. La dirección editorial premium fue elegida por el usuario.

El tema compartido usa papel cálido, tinta oscura, reglas discretas y títulos Cormorant Garamond; texto operativo en Manrope. Las fuentes y su licencia se incluyen en el APK, sin descarga al abrir. Se mantienen los dos controles sobre la fotografía del catálogo: detalle y agregar.

## Evidencia nativa

`artifacts/android/integration-editorial.json` registra un recorrido aprobado con acceso real a la cuenta, detalle de producto, carrito persistido y cotización de Odoo. No se ejecutó confirmación en este recorrido. No equivale a prueba en teléfono físico.

Capturas de este recorrido: `editorial-catalog.png`, `editorial-account.png`, `editorial-login.png`, `editorial-register.png`, `editorial-account-signed-in.png`, `editorial-product.png`, `editorial-cart.png` y `editorial-checkout.png`, dentro de `artifacts/android`.

Se inspeccionaron carrito y revisión: el artículo conserva nombre y controles; el resumen diferencia total estimado de impuestos y total de servidor, con acción principal al pie. El producto de esta prueba no tiene fotografía: se muestra el estado de ausencia, no una imagen inventada. La actualización de fotografías reales tiene evidencia independiente en `REVISION-IMAGENES.md`.

## Fallos encontrados y corregidos

- Una respuesta tardía al agregar desde catálogo podía mostrar un aviso sobre el botón de revisión tras cambiar al carrito. El aviso de éxito solo se presenta si el usuario sigue en catálogo; se añadió regresión con persistencia demorada.
- Antes de recibir cabeceras de imagen, la fotografía podía aparecer vacía. El indicador ahora depende del primer fotograma decodificado; prueba controlada de red y ausencia 404.
- El reintento de metadatos de la miniatura devolvía accidentalmente un Future desde el callback de setState. La prueba de recuperación lo detectó y se corrigió el callback síncrono.

## Límites de esta revisión

No certifica toda la accesibilidad, rendimiento físico, búsqueda del catálogo ni todos los tamaños. Los criterios y prioridades están en `INTUICION-VISUAL.md`. No se declara terminado el proyecto completo por aprobar este recorrido visual.
