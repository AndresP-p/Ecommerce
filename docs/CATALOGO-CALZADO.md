# Catálogo de calzado administrado en Odoo

Propuesta funcional del 18 de noviembre de 2026. La app consume el catálogo mediante la API propia; la administración de productos, atributos y compras pertenece a Odoo. No se declara implementado todo este documento.

## Datos separados y reutilizables

| Dato | Ejemplo | Criterio |
| --- | --- | --- |
| Modelo | Derby Alba | Una plantilla reúne las variantes del mismo modelo |
| Tipo de calzado | Botín, sandalia, deportivo, mocasín | Clasificación administrable, no texto repetido dentro del nombre |
| Público | Mujer, hombre, unisex, infantil | Filtro independiente del tipo; un producto puede corresponder a más de una selección según la taxonomía final |
| Talla y sistema | 39, EU | Valores de atributo que generan variantes cuando cambian stock/SKU; no inferir equivalencia entre sistemas |
| Color | Negro, cognac | Variante si se compra, fotografía y almacena por separado |
| Materiales | Exterior cuero; forro textil; suela caucho | Campos descriptivos separados por finalidad; no crear combinaciones de stock si solo describen el modelo |
| Marca y referencia de modelo | Marca del fabricante; referencia | Datos administrables; no usar el nombre comercial como clave primaria |
| Referencia/SKU y código de barras | Referencia de cada variante | Identificadores distintos del nombre; conservar relaciones nativas de Odoo |
| Presentación | Par, media docena, docena | Conversión explícita a pares y reparto por variante; no inventario duplicado por presentación |

La API permite consultar las variantes vendibles de un mismo modelo mediante `GET /api/products?templateId=<id>`. Usa el ID de plantilla que devuelve Odoo, conserva el cursor `afterId` y aplica las mismas reglas de visibilidad que el catálogo. Esto permite cargar tallas y colores de un modelo aunque estén en distintas páginas del catálogo general.

En el detalle de un producto con atributos y un ID de modelo, **Elegir presentación** abre el reparto por variantes. Par, media docena y docena equivalen a 1, 6 y 12 pares. Los precios se muestran por variante y el carrito solo acepta la selección cuando se asigna toda la cantidad. Cada variante queda en su propia línea de inventario y el checkout sigue validando precio y stock en Odoo.

`deployment/check_checkout_api.py` confirmó una docena repartida en 5 pares de talla 38 y 7 de talla 39. Odoo conservó los precios unitarios de ambas variantes, reservó las cantidades por separado y devolvió el mismo pedido al reintentar. La prueba canceló el pedido y archivó el modelo temporal. Falta ejecutar el recorrido completo desde el selector Android hasta ese resultado en Odoo.

Para verificar el tramo de Android hasta el carrito, ejecuta `python deployment/check_android_assortment.py --device <serial> --entry <dll>`. La prueba arranca una API temporal en el puerto 18164 y usa un prefijo único. Su APK de depuración tiene el identificador `ec.edu.ecommerce.ecommerce_mobile.assortment`. El ejecutor comprueba ese identificador antes de instalar para proteger la app habitual. En un teléfono físico conectado por USB, configura primero `adb -s <serial> reverse tcp:18164 tcp:18164`. La prueba utiliza el mismo modelo temporal de Odoo y lo archiva al terminar.
| Fotos y descripción | Principal y adicionales autorizadas | Datos reales, formatos validados y revisión de caché |

Evitar una jerarquía única que obligue a duplicar «deportivo» bajo hombre, mujer y unisex. Mantener separado el catálogo comercial de las categorías internas que condicionan costes y valoración. Odoo distingue categorías de comercio electrónico, categorías internas y atributos. La API actual solo usa `product.category`: no afirmar que ya permite filtros comerciales múltiples. La elección de extensión se comprobará con los módulos instalados de Community y los permisos reales; no instalar todo Website para sustituir una clasificación sin evaluar dependencias.

## Atributos reales conectados

El 19-11-2026 se incorporó `mobile_variant_attributes`, una proyección no almacenada y sin sudo de los valores nativos de cada variante de Odoo. Conserva ID de atributo, nombre, ID de valor y valor, ordenados por secuencia. La API y Flutter no interpretan la talla desde el nombre del producto ni confunden IDs con etiquetas. Los adaptadores rechazan valores inválidos y atributos duplicados. Flutter conserva una lista inmutable desde HTTP y muestra los mismos atributos en las tres vistas de ProductTile y en detalle.

Evidencia: `variant-attributes-api-red.log`/`green.log`, `variant-attributes-mobile-red.log` y `editorial-c-attributes-green.log`; `variant-attributes-real-api.log` y `catalog-variant-price-acceptance.json` verifican igualdad exacta de atributos Odoo→API con dos variantes temporales y limpieza final. No acredita todavía un selector de variantes o reparto por tallas implementado.

## Composición C aprobada

El usuario eligió C con el icono sin fotografía de B, aplicado al componente compartido de las tres vistas. Se eliminó la superposición anterior de acciones; Ver y Agregar quedan bajo los datos con el mismo callback por acción y objetivos táctiles de al menos 48 dp. Ausencia usa el icono común centrado, sin silueta ni texto promocional. `editorial_product_actions_test.dart` comprueba nombre, precio, atributos, Nuevo, acciones únicas y estilo consistente para cada distribución; `product_tile_test.dart` verifica acceso mediante desplazamiento al ampliar texto.

`editorial-c-volume-green.log` acredita las dos pruebas de volumen (catálogo de 10.000 entradas en memoria y carrito máximo). El recorrido se dirige a la lista de productos y espera alcanzar la siguiente página según la altura real de las filas, con límites de peticiones y widgets intactos. Las capturas nativas de C siguen pendientes: el emulador iniciado el 19-11 aún no se había registrado en ADB en la última comprobación. Las capturas del 18-11 muestran el diseño anterior.

## Nombre comercial

## Ajustes visuales y navegación confirmados el 19-11-2026

Última indicación del usuario: las tres tarjetas agrupan imagen, nombre, descripción real disponible, atributos, precio y acciones en un único contorno discreto. Ver conserva texto e icono; agregar usa únicamente el icono con etiqueta accesible por producto. No hay acceso adicional pulsando la fotografía. `editorial-card-container-red.log`/`green.log` verifican el cambio; 54 pruebas de catálogo aprobadas. Las acciones se comprueban también a 152 dp con la fuente Manrope distribuida en la app; los objetivos de 48 dp usan tolerancia subpíxel al medir rectángulos.

Recarga: se retiró el botón entre categorías y se añadió RefreshIndicator en el contenido, incluyendo estados vacíos y de error mediante AlwaysScrollableScrollPhysics. El gesto actualiza productos y categorías sin perder la consulta aplicada; el recorrido nativo de actualización de imagen se adaptó al gesto. Falta volver a ejecutarlo en Android tras este cambio. No confundir las pruebas de widgets con esa aceptación.

La barra inferior ofrece Catálogo, Carrito y Pedidos. Pedidos abre el historial propio y solicita iniciar sesión cuando hace falta. El menú hamburguesa da acceso a Cuenta y a la pantalla de Ayuda con el diagnóstico. Siguen pendientes los datos editables del comprador en Cuenta y la aceptación en dispositivo de esta navegación. El PDF (páginas 2–3 y RF-03/RF-06) exige carrito e historial como funciones distintas, pero no impone barra inferior ni orden de destinos. Los mockups aprobados de detalle, carrito y pedidos aún requieren traslado y aceptación visual; no se declaran terminados por el ajuste de catálogo.

Registro pendiente de ampliar: hoy solo se guarda correo/contraseña en Identity y el contacto remoto se aprovisiona al preparar compra con nombre técnico. Debe incorporarse nombre del comprador, ficha editable y sincronización recuperable con Odoo, sin cuentas administrativas para compradores ni duplicados ante respuestas perdidas. Pedir teléfono/dirección solo cuando la operación de entrega los requiera. Activar website_sale no modifica automáticamente el registro de la API propia.

Proponer un nombre corto a partir de tipo + modelo cuando esos datos existan, con vista previa y edición manual. Ejemplo: «Botín Alba». Talla/color se muestran como detalles de la variante, no concatenados de forma irreversible en todos los campos. No sobrescribir automáticamente nombres existentes al cambiar una categoría. La generación, unicidad de SKU y validación administrativa requieren implementación y pruebas; no están habilitadas por este documento.

## Sincronización

Las categorías y productos se consultan desde Odoo mediante la API; crear datos en el panel no requiere modificar el código Flutter. El refresco debe conservar búsqueda y filtros válidos, identificar categorías retiradas y distinguir datos guardados de datos pendientes. Una lectura al abrir/actualizar no equivale a notificación instantánea: falta verificar y definir la actualización entre dispositivos. No mostrar categorías comerciales simuladas ni afirmar reserva al añadir al carrito.

## Aceptación física del 19-11-2026

Se compiló e instaló la app principal `lib/main.dart` ARM64 profile en el teléfono conectado, sin harness ni catálogo simulado. La primera apertura detectó un defecto real: Odoo representa campos JSON vacíos como `false`, y el adaptador solo aceptaba arrays. La prueba `variant-attributes-empty-red.log` lo reproduce; `variant-attributes-empty-green.log` acredita 70 unitarias aprobadas. El adaptador normaliza únicamente false a lista vacía, manteniendo rechazo de estructuras inválidas. La aceptación `variant-attributes-empty-real.log` se amplió con un producto simple además de las dos variantes y terminó correctamente, con eliminación de registros temporales.

La API de desarrollo en 18083 se reinició con `artifacts/dotnet-attributes-empty`; se verificó HTTP 200 y atributos normalizados. La captura `android/editorial-c-phone-main.png` muestra el catálogo real cargado y la composición C con el icono B. La instalación conserva los datos locales. Esta compilación usa reverse USB al servidor de desarrollo: no constituye publicación HTTPS ni acceso público. El catálogo visible todavía contiene registros técnicos sin fotografías comerciales, no el catálogo definitivo de calzado. Las tres vistas están probadas a nivel de widgets; no se afirma todavía su recorrido completo en el teléfono.

## Categorías nuevas y distintivo Nuevo

El refresco del catálogo vuelve a consultar también las categorías. La prueba `category_refresh_test.dart` detectó que antes solo se actualizaban productos y comprueba que una categoría nueva del proveedor aparece en el selector tras actualizar. Esta prueba usa un proveedor controlado de Flutter; no sustituye una aceptación administrativa Odoo→Android ni acredita notificaciones instantáneas.

Distintivo Nuevo implementado en el módulo: fecha explícita `mobile_published_at` y duración `mobile_new_days` de 0–365 días, con 0 para desactivar. Sin fecha no aparece. No se asignaron fechas a productos existentes. Campo no almacenado `mobile_is_new`, calculado con el reloj del servidor en cada lectura de nueva petición; no depende de `write_date`. Cambiar una fotografía, precio o categoría no convierte un modelo antiguo en novedad. No programa ni oculta el producto: solo controla el distintivo. Formulario heredado de plantilla con estos campos aplicado en Odoo local; aceptación de navegador pendiente.

La API expone `isNew` y Flutter lo representa en la esquina inicial superior de las tres vistas con los colores del tema, sin absorber toques. Evidencia: `publication-policy-green.log` prueba límites de ventana y validación; `publication-api-green.log` prueba el adaptador; `publication-mobile-green.log` prueba las tres vistas; `publication-real-api.log` verifica con Odoo real que la publicación activa aparece y que la caducada no se renueva por editar descripción. Los registros temporales se eliminan. No equivale a una publicación del APK en producción ni a una verificación visual nativa del distintivo.

La cabecera compacta coloca búsqueda, filtro y cambio de vista en una fila; una franja horizontal diferida presenta las categorías reales debajo con Todos y selección subrayada. La hoja de categorías y las pestañas comparten la misma consulta aplicada. Se mantiene recarga explícita. `compact-catalog-green.log`: 49 pruebas de catálogo aprobadas. Las capturas nativas de esta composición deben revisarse antes de considerarla visualmente aceptada.

Aceptación nativa posterior: `compact-catalog-native.log` aprobó el recorrido en `emulator-5574`; `android/integration-catalog-browser.json` acredita las tres vistas, búsqueda de nombre y sin resultados, conservación de búsqueda al elegir categoría y panel acotado. Se inspeccionó `android/catalog-layout-compact.png` del nuevo recorrido. La captura contiene productos técnicos de desarrollo y categorías internas reales, no el catálogo final de una zapatería. No prueba datos comerciales definitivos, teclado Android real ni el distintivo Nuevo con un producto publicado. Sigue pendiente separar taxonomía comercial de categorías internas.

Promoción y etiquetas adicionales solicitadas, pendientes: Odoo eCommerce tiene ribbons/badges administrables, manuales o basados en novedad/rebaja. Verificar disponibilidad de sus modelos en la instalación antes de elegir reutilización o extensión mínima; no añadir dependencias Website sin evaluación. La etiqueta no aplica por sí misma un descuento. Precios tachados, porcentajes y vigencias deben provenir de reglas reales de tarifas/precios y mostrar su aplicabilidad sin afirmar promociones inexistentes. Referencias: https://www.odoo.com/documentation/19.0/applications/websites/ecommerce/ecommerce_design/additional_features.html y https://www.odoo.com/documentation/19.0/applications/websites/ecommerce/configuration/prices.html .

Auditoría actualizada: `odoo-admin-capabilities.json` confirma `website_sale` sin instalar y ausencia de los modelos `product.ribbon` y `product.public.category`. No hay una función nativa disponible en esta base que la API esté omitiendo. La extensión de etiquetas necesita decidir y verificar su modelo administrativo; no se muestran controles promocionales sin efecto.

## Proveedores, gastos y rentabilidad

Usar los proveedores y tarifas de compra de Odoo: un producto puede tener varios proveedores, precios por cantidad, referencias y plazos. Pedidos de compra, recepciones y facturas del proveedor son etapas distintas. No confundir el importe de una compra con gasto contable inmediato ni el margen de venta con utilidad neta. Para utilidad hacen falta devoluciones, costes, transporte y demás gastos del periodo, con configuración contable apropiada.

La auditoría local previa encontró Compras y `purchase_stock` sin instalar. Por tanto no se presenta su circuito como listo. Pendiente: habilitar y probar esos módulos, permisos administrativos, tarifas, recepción, coste/valoración, devolución y reportes; adaptar la configuración contable al negocio antes de usar cifras como resultados financieros.

Fuentes oficiales:

- [Variantes y atributos](https://www.odoo.com/documentation/19.0/applications/sales/sales/products_prices/products/variants.html).
- [Catálogo y categorías de comercio electrónico](https://www.odoo.com/documentation/19.0/applications/websites/ecommerce/products/catalog.html).
- [Tarifas de proveedores](https://www.odoo.com/documentation/19.0/applications/inventory_and_mrp/purchase/products/pricelist.html).
- [Margen de ventas](https://www.odoo.com/documentation/19.0/applications/sales/sales/sales_quotations/margin.html).
- [Valoración de inventario](https://www.odoo.com/documentation/19.0/applications/finance/accounting/get_started/inventory_valuation.html).

Las referencias funcionales 19 orientan el diseño; el entorno ejecuta Odoo 20 y se verifica su ORM antes de cada implementación.

## Traslado de pantallas aprobadas, avance del 19-11-2026

La ficha usa el encabezado Detalle del producto, agrupa atributos reales mediante SectionPanel y añade una acción inferior conectada al callback `_addToCart` existente de StorefrontPage. No hay otro carrito ni otra lógica de persistencia. El botón espera al producto consultado y se bloquea mientras la operación está pendiente; no anuncia éxito por su cuenta. `editorial-detail-cart-red.log`/`green.log` prueban esta incorporación, y el segundo acredita 73 pruebas de catálogo/carrito/pedidos aprobadas.

Aceptación posterior: `editorial-approved-screens-regression.log` acredita 183 pruebas Flutter aprobadas; `editorial-media-cleanup-green.log`, 55 pruebas de catálogo tras retirar las ramas antiguas reserveControls/iconPlaceholder. Todos los medios usan el icono común de ausencia. `editorial-approved-screens-phone-build.log` acredita la compilación ARM64 profile de la app principal; `android/installed-editorial-contained-profile.json` verifica su hash en el teléfono. Se inspeccionó `android/editorial-contained-phone-catalog.png`: en cuadrícula, Ver y agregar solo con icono comparten fila, con datos dentro del contorno. La captura incluye el selector abierto por el usuario; no acredita el recorrido físico de las tres vistas ni el nuevo registro/perfil/navegación, todavía pendientes.

La tarjeta del carrito conserva miniatura real, ojo único, cambios de cantidad y borrado; incorpora título editorial y atributos cuando el objeto de producto los contiene. La conservación de esos metadatos al restaurar borradores sigue pendiente de ampliar; no se da por resuelta por mostrarlos en memoria. El historial mantiene estados y totales reales y añade la indicación Ver detalle sobre su acceso existente.

No se declara completado el conjunto de mockups: faltan selector de variantes, galería, presentaciones por docenas conectadas, miniaturas reales del historial, perfil editable/registro con datos y aceptación visual Android de estas últimas pantallas. No se añaden selectores de tallas, fotos ni etapas de entrega ilustrativas como si fueran datos comerciales.
