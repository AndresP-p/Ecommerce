# Datos para análisis del negocio

Etapa posterior solicitada el 18 de noviembre de 2026. Este documento define criterios de diseño, no acredita un panel analítico implementado ni autoriza añadir seguimiento de navegación o formularios personales extensos.

## Partir de decisiones concretas

| Decisión | Datos operativos necesarios | Precaución |
| --- | --- | --- |
| Qué modelos y tallas reponer | Variante estable, modelo, talla, color, pares vendidos y devueltos, periodo | Un producto agotado puede vender poco por falta de stock, no por falta de demanda |
| Si funcionan docenas y medias docenas | Presentación elegida, número de paquetes, equivalencia en pares, reparto por variante | No confundir paquetes con pares ni reconstruir la presentación dividiendo por 12: una compra de 12 pares sueltos no prueba que se eligió docena |
| Qué deja margen | Ingreso neto, descuento, devoluciones y coste histórico conforme al método contable | El precio actual del catálogo no reemplaza el importe ni el coste de una venta anterior; coste restringido a administración |
| Cuándo y dónde se vende | Fecha de operación, zona horaria para agrupar, canal y región de entrega cuando exista | No publicar domicilios ni teléfonos en tablas analíticas generales |
| Qué se entrega realmente | Pedido, confirmación, entrega, cancelación, devolución y sus fechas | No contar un carrito, intento o pedido pendiente como venta entregada o cobrada |

Odoo conserva las operaciones comerciales. La app y la API no deben mantener una segunda contabilidad incongruente. Los informes utilizarán identificadores estables y cantidades/importes de operaciones, con trazabilidad a su origen. Los cambios de nombre, categoría o atributos requieren decidir explícitamente si el informe muestra la clasificación actual o una fotografía histórica.

## Datos de personas

Pedir únicamente lo necesario en el momento apropiado: datos de cuenta para acceso y datos de destinatario/contacto/dirección cuando el tipo de entrega los necesite. Antes de añadir un campo se especificará propósito, obligatoriedad, acceso, conservación y corrección. No pedir edad, género, ubicación precisa, documento personal o preferencias para un análisis genérico. Comunicaciones comerciales y analítica opcional requieren una evaluación separada; no deducir autorización de la compra.

Preferir agregados por producto y periodo. Un identificador seudónimo de cliente sigue requiriendo protección; no es anonimización automática. Excluir datos personales, tokens y direcciones de logs técnicos y exportaciones genéricas. Definir retención y permisos antes de poner en marcha nuevos recolectores.

La documentación europea de minimización se usa como referencia de ingeniería y privacidad, sin afirmar aquí qué legislación aplica al negocio. Revisar los requisitos locales antes de publicar formularios y políticas definitivas.

## Estado y próximos pasos

- Las reglas locales de selección por presentación tienen pruebas; aún falta persistir presentación y reparto en el flujo real de compra.
- El catálogo se corrigió para leer `lst_price` de la variante de Odoo 20, que contempla recargos y precios específicos; sigue siendo orientativo. El precio final proviene de la revisión de compra.
- Evidencia: `catalog-variant-price-red.log` detectó que se mostraban 58 en vez de 65,50; `catalog-variant-price-green.log` acredita 69 pruebas unitarias. `deployment/check_catalog_variant_price.py` creó dos variantes reales con base 58 y recargo 7,50; `catalog-variant-price-real.log` y `catalog-variant-price-acceptance.json` verifican ambos precios a través de la API y eliminan los registros temporales. No prueban precios por volumen ni el proceso de pago. La API de desarrollo ya iniciada sigue con su compilación anterior hasta un reinicio controlado; no confundir la compilación aislada probada con una publicación nueva.
- Pendiente: diccionario de campos del flujo final, historial de presentación elegida, devoluciones/entregas, calidad de datos, permisos de informes y paneles verificados. No añadir eventos de marketing hasta definir su necesidad.

Fuentes oficiales consultadas:

- [Informes y agrupaciones de Odoo](https://www.odoo.com/documentation/19.0/applications/essentials/reporting.html).
- [Modelo de variantes de Odoo 20](https://github.com/odoo/odoo/blob/20.0/addons/product/models/product_product.py).
- [Minimización y privacidad por defecto, Comisión Europea](https://commission.europa.eu/law/law-topic/data-protection/information-business-and-organisations/principles-gdpr_en).
