# Señales visuales para comprar con claridad

Revisión: 16 de noviembre de 2026. Dirección aprobada: editorial premium.
Estas decisiones priorizan comprensión y accesibilidad; no sustituyen pruebas con usuarios.

## Criterios que se aplican al producto

| Necesidad | Señal visual y comportamiento | Comprobación |
| --- | --- | --- |
| Reconocer el artículo | Miniatura cuadrada, nombre legible y variante real cuando exista; no inventar fotos | Carrito usa metadatos actuales mediante el caso de uso existente; sin foto muestra un símbolo accesible |
| Saber dónde estoy | Navegación con texto y selección visible; conservar carrito y contexto al volver | Recorrido nativo y pruebas de navegación; falta auditoría física con TalkBack |
| Comprender los filtros | Selección visible, resumen al ocultar controles y retirada sencilla | Búsqueda y categoría combinadas con aceptación nativa; panel de opciones de altura limitada |
| Entender qué ocurrirá | Una acción principal con verbo concreto: revisar compra antes de confirmar | Prueba Android recorre revisión real de Odoo sin ejecutar confirmación |
| Comprender el precio | Cantidad, subtotal y moneda; distinguir estimación del total calculado por servidor | Carrito y cotización; no inventar impuestos, descuentos ni disponibilidad |
| Reconocer una operación pendiente | Estado de carga y prevención de dobles acciones; éxito solamente después de persistir | Prueba del aviso tardío al abandonar catálogo y carga de imágenes antes de recibir cabeceras |
| Recuperarse de un fallo | Mensaje próximo al problema y reintento; distinguir fallo de red de imagen inexistente | Prueba de fallo y recuperación de miniatura; ausencia de fotografía no se anuncia como error de red |
| Evitar errores de toque | Objetivos de al menos 48 × 48 dp, separación y descripciones específicas | Componentes compartidos; revisión manual de accesibilidad pendiente |
| Leer cómodamente | Jerarquía tipográfica estable, contraste, espacios entre grupos y texto ampliable | Tema compartido y pruebas con texto ampliado; no declarar certificación de accesibilidad |
| Percibir cambios | Movimiento breve ligado a acciones, compatible con movimiento reducido | Mantener utilidades compartidas; evitar carruseles automáticos y animación ornamental repetida |

## Prioridades de la siguiente revisión

1. Ampliar la revisión de búsqueda/filtros y carga automática a otros dispositivos; evidencia actual en CATALOGO-CARGA-AUTOMATICA.md.
2. Revisar estado ocupado de acciones, avisos que no tapen controles y errores junto al campo.
3. Auditar pantallas estrechas, texto ampliado, contraste y lector de pantalla en dispositivo.
4. Evaluar con tareas concretas: encontrar un artículo, modificar cantidad, recuperar un fallo y revisar el total.

No añadir estrellas, testimonios, sellos, urgencia ni cifras de stock sin datos reales. El color debe acompañar texto o iconografía, no ser la única señal.

## Fuentes

- [Baymard: filtros aplicados visibles](https://baymard.com/research-articles/how-to-design-applied-filters): la ausencia de un resumen dificulta confirmar y retirar filtros y entender el listado.
- [Baymard: auditoría del recorrido de compra](https://baymard.com/blog/ecommerce-ux-audit): revisar descubrimiento, detalle, carrito y compra como recorrido, con prioridades por impacto.
- [Android: accesibilidad](https://developer.android.com/guide/topics/ui/accessibility/apps): contraste de texto, objetivos táctiles de 48 dp y descripciones por propósito.
- [Flutter: desplazamiento](https://docs.flutter.dev/ui/layout/scrolling): herramientas de listas y composición; no prescribe un carrusel como solución universal.

Las medidas de accesibilidad proceden de Android; la composición editorial y la priorización son decisiones del proyecto apoyadas en estas fuentes, no resultados de un experimento propio.
