# Propuestas presentadas el 18-11-2026

Las imágenes de esta carpeta son mockups generados para evaluación visual, no capturas de la app ni recursos comerciales aprobados para el catálogo. No se añaden a los assets Flutter.

- `background-options-20261118.png`: A conserva la foto original; B presenta producto aislado sobre el fondo papel; C añade un tratamiento fotográfico editorial discreto. La recomendación propuesta es B para la imagen principal y C para imágenes adicionales.
- `screen-consistency-20261118.png`: detalle, carrito e historial con una misma identidad. Tallas, galería, descripciones, referencias y precios ilustran una dirección; cada control necesita contrato y datos reales antes de implementarse. Hay texto ilustrativo que debe corregirse con atributos reales (por ejemplo, el color de la zapatilla no es Cognac). Los mockups no demuestran que esas funciones ya existan.

## Opciones técnicas investigadas

## Alternativas de catálogo sin foto

`catalog-missing-photo-options-20261118.png`: propuesta generada con imagegen integrado, no incorporada a recursos Flutter. Prompt de composición: tres teléfonos comparables de zapatería editorial, papel cálido y tinta, Cormorant/Manrope, cabecera compacta con categorías debajo; los mismos tres productos ilustrativos, uno sin fotografía, y exactamente una acción de ver y agregar. A usa ficha delimitada y acciones bajo el precio; B usa separadores y columna lateral de iconos; C usa miniatura horizontal y acciones con texto. El usuario pidió ver opciones antes de modificar la tarjeta actual. No hay elección posterior confirmada todavía.

Elección posterior del 19-11-2026: el usuario aprobó C con el icono sin fotografía de B, y solicitó la misma composición y datos en las tres vistas. Sustituye el criterio anterior de acciones superpuestas. No se incorpora la silueta de C.

Los nombres, materiales, fotos y precios de este tablero son ilustrativos. En implementación, conservar etiquetas accesibles, zonas táctiles de 48 dp, ausencia/error de descarga distintos y comprobar reflujo; las dimensiones dibujadas por el generador no prueban esas condiciones.

## Compra por docenas: propuesta del 18 de noviembre

`dozen-editorial-20261118.png` conserva el estilo de estudio editorial aprobado. Generado con la herramienta integrada imagegen. Prompt: tres pantallas de calzado con papel cálido, tinta carbón, tipografía serif editorial y cuerpo sans; detalle con presentación par/media docena/docena, distribución por talla y carrito con equivalencias. Importes y productos ilustrativos, sin descuentos implícitos.

El selector integrado y la hoja inferior representan alternativas de presentación del mismo control: no deben implementarse como dos accesos redundantes. Para calzado la unidad comercial propuesta es el par: media docena son 6 pares y una docena son 12 pares. Cada talla/color conserva su variante y disponibilidad; no se puede convertir una docena surtida en stock de una sola variante. Falta implementar y verificar este flujo.

Cantidades y suma asignada deben reaccionar inmediatamente; precios definitivos y disponibilidad son autoritativos del servidor. No mostrar “reservado” por añadir al carrito. Ante conflicto conservar el borrador y explicar las variantes afectadas. Sin conexión no afirmar disponibilidad actualizada. La sincronización entre dispositivos, las reservas y las reglas de precios por volumen necesitan implementación y pruebas específicas; este mockup no las acredita.

Referencias oficiales consultadas: https://www.odoo.com/documentation/19.0/applications/inventory_and_mrp/inventory/product_management/configure/uom.html y https://www.odoo.com/documentation/19.0/applications/inventory_and_mrp/inventory/shipping_receiving/reservation_methods/at_confirmation.html . Estas referencias orientan el modelo; antes de implementarlo se debe comprobar el ORM de la versión 20 instalada.

1. Foto original y marco uniforme: no quita el fondo de la fotografía. Es la alternativa de menor coste de procesamiento y mantiene la imagen íntegra.
2. Recorte local opcional: `rembg` admite CPU y modelos ONNX. Requiere medir memoria, tiempo y calidad de bordes con fotografías autorizadas. No está instalado ni integrado; no se promete una limpieza perfecta. El procesamiento debería hacerse al cargar, con vista previa y posibilidad de conservar el original, no en cada consulta del catálogo.
3. Servicio externo: Cloudinary ofrece derivadas con eliminación de fondo, procesamiento pendiente y caché. Requiere revisar plan/consumo y autorizar el envío de las fotos. No se cargaron fotos del usuario a ese servicio.

No se recomienda empezar con la API actual de remove.bg: su documentación consultada anuncia que el servicio de eliminación de fondo se traslada a Leonardo.Ai el 1 de diciembre de 2026. No se asume que la integración o condiciones actuales vayan a conservarse.

La fotografía principal debe mostrar el producto completo y mantener su color, forma y detalles. Cambiar o limpiar el fondo no autoriza inventar materiales, reparar el producto visualmente ni alterar lo que se vende. Google Merchant Center recomienda una imagen principal nítida con fondo blanco o neutro claro; esa referencia ayuda al criterio visual y no implica una integración de Google Shopping.

Fuentes: https://support.google.com/merchants/answer/18353357 ; https://github.com/danielgatis/rembg ; https://cloudinary.com/documentation/background_removal ; https://www.remove.bg/api .
