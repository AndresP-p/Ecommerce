# Interfaz, movimiento y especificaciones

Investigación inicial: 2026-11-12. Documento vivo: hay una interfaz implementada y propuestas aún pendientes. La dirección de marca, tipo de productos y recursos visuales definitivos se definirán a partir del catálogo y del contexto real.

## Herramientas evaluadas

- `impeccable`: skill local disponible. Incluye revisión de UX, adaptación, accesibilidad, movimiento y acabado. Aplicar su preparación y referencias al trabajar sobre pantallas concretas. Sus ejemplos web deben traducirse a Flutter, no copiarse como HTML/CSS.
- `frontend-design`: skill local disponible. Útil para justificar tipografía, composición, identidad y evitar soluciones visuales genéricas. Complementa el trabajo técnico, no sustituye las guías Android/Flutter.
- `imagegen`: skill disponible para ilustración, campañas o recursos propios cuando exista un brief concreto. No se generaron imágenes en esta investigación. Las imágenes comerciales de productos deben representar el catálogo real; no inventar características o fotografías de artículos que no correspondan.
- GitHub Spec Kit: herramienta para organizar especificación, plan y tareas. Puede apoyar tanto backend como móvil. No es un framework de interfaz, no genera garantías de seguridad y no reemplaza pruebas o revisión. Evaluar adopción sobre una primera funcionalidad, conservando la matriz existente; no instalar ni inicializar plantillas sobre archivos existentes sin revisar el cambio.

Fuentes: https://github.com/github/spec-kit y https://github.github.com/spec-kit/quickstart.html . Se consultaron las fichas locales de las dos skills de diseño; no se instalaron skills externas ni Spec Kit.

## Política visual

Construir un comercio serio y reconocible mediante una dirección visual propia, contenido concreto, jerarquía clara y componentes consistentes. El movimiento debe explicar una acción o relación espacial, mantener continuidad o indicar una operación real. No añadir efectos a todos los elementos por costumbre.

La elección de colores, duración, curvas, tipografía e imágenes se documentará en el sistema de diseño al conocer marca y catálogo. No fijar números como óptimos sin probarlos. Las imágenes estáticas pueden animarse mediante composición, desplazamiento o transformación en Flutter; un generador de imágenes no produce por sí solo una animación interactiva.

## Mapa inicial de movimiento

| Parte | Intención | Técnica a evaluar | Aceptación |
| --- | --- | --- | --- |
| Botones | Reconocer toque y estado ocupado | Feedback Material y transición de estado | Acción real; doble toque controlado; etiqueta accesible; nunca animar éxito antes de la respuesta |
| Producto → detalle | Mantener continuidad de imagen | Hero cuando exista correspondencia clara | Imagen y producto correctos al navegar y volver; revisar listas recicladas y etiquetas únicas |
| Categorías/filtros | Mostrar cambio de selección y resultado | Animación implícita de selección y transición de contenido | La selección cambia la consulta; respuesta antigua no reemplaza la actual |
| Carrito | Mostrar cantidad, importe y eliminación | AnimatedSwitcher y animación de tamaño/lista según necesidad | Estado correcto tras toques rápidos, error y reducción de movimiento |
| Formularios | Ayudar a localizar validación | Aparición discreta y expansión del mensaje | Mensaje ligado al campo y anunciado; conservar texto, foco y posición |
| Carga | Indicar una solicitud real | Indicador accesible; skeleton si aporta claridad | Termina por éxito/error/cancelación; sin porcentaje ficticio |
| Navegación y paneles | Orientar al abrir/cerrar | Transición de rutas y controles nativos | Atrás, gestos, teclado y borrador funcionan; no interferir con interacción |
| Galería/slider | Recorrer imágenes reales del artículo | PageView con indicador y controles adecuados | Cada página muestra contenido distinto y útil; sin carrusel automático obligatorio |
| Confirmación | Explicar el resultado del pedido | Transición breve de estado | Identificador verificable de Odoo y siguiente acción disponible |
| Ilustración de marca | Dar identidad sin distraer de comprar | Transformación/paralaje moderado; evaluar recurso animado solo si aporta valor | Recurso optimizado, sin desplazar controles ni competir con la tarea |

No se ha elegido Rive, Lottie u otra dependencia de animación. Antes de añadirla, comparar necesidad frente al SDK, licencia, mantenimiento, rendimiento y accesibilidad usando sus fuentes oficiales.

## Investigación y comprobaciones por interacción

Revisar primero animaciones implícitas para cambios sencillos; recurrir a controladores explícitos cuando hagan falta coordinación o control temporal. Comprobar liberación de controladores, suscripciones y comportamiento al salir de una pantalla. Respetar la preferencia del sistema de reducir movimiento; no basta con declarar una opción que las animaciones propias ignoran.

Probar en dispositivo Android: toques repetidos, navegación rápida, error de red, teclado, texto ampliado, lector de pantalla, rendimiento en modo profile y memoria después de recorridos repetidos. Los tests deben observar el estado final y la acción comercial, no depender únicamente de esperas fijas o capturas bonitas.

Fuentes oficiales iniciales, a revisar de nuevo según la interacción concreta:

- Sistema de animación: https://docs.flutter.dev/ui/animations/overview
- Animaciones implícitas: https://docs.flutter.dev/ui/animations/implicit-animations
- Recetas: https://docs.flutter.dev/cookbook/animation
- Rutas: https://docs.flutter.dev/cookbook/animation/page-route-animation
- Movimiento reducido: https://api.flutter.dev/flutter/widgets/MediaQueryData/disableAnimations.html
- Ciclo de comportamiento: https://api.flutter.dev/flutter/animation/AnimationBehavior.html
- Memoria: https://docs.flutter.dev/tools/devtools/memory

Estas referencias no constituyen un catálogo exhaustivo de todas las animaciones existentes ni evidencia de una implementación ya probada.


## Revisión ampliada: variedad por función

La petición de variedad se evalúa por la tarea, no por acumular efectos en cada control. Investigación oficial contrastada durante el rediseño:

| Familia | Dónde aporta valor | Decisión actual |
| --- | --- | --- |
| Elemento compartido (Hero) | Foto de catálogo a detalle y regreso | Implementado con ID de producto; movimiento reducido deshabilita el vuelo. La foto inicial permite que exista el destino en el primer frame |
| Énfasis de imagen y respuesta táctil | Puntero, teclado y pulsación sobre una foto interactiva | Implementado en ProductPreview/ProductMedia; la ampliación se limita a la imagen cargada y queda recortada dentro de su superficie |
| Transición de cifra | Contador del carrito tras una modificación real | Implementada en ShoppingFrame con cambio de cifra breve; la semántica anuncia la cantidad actual |
| Eliminación gestual con contracción | Quitar un artículo del borrador | Implementado con Dismissible y acción Deshacer; prueba funcional repetida y aprobada tras recuperar espacio |
| Expansión y contracción de información | Descripción extensa sin desplazar nombre y precio iniciales | Implementado con ExpansionTile nativo; prueba de abrir/cerrar aprobada |
| Transformación de contenedor | Tarjeta de pedido a su detalle | Evaluado; no superponerlo al Hero de fotos ni instalar una dependencia solo por variedad |
| Eje compartido | Pasos relacionados de revisión de compra | Evaluado para checkout; no simular pasos ni confirmaciones antes de implementar el flujo real |
| Fade through | Cambio entre destinos principales | Evaluado; debe preservar carrito, sesión y posición de catálogo. No recrear todas las pantallas solo para animarlas |
| Entrada/salida de overlay | Avisos, menús, diálogo de confirmación necesario | Usar comportamiento nativo, sin un segundo efecto encima |
| Shimmer o skeleton | Espera cuando la geometría de contenido ya sea conocida | Evaluado; no sustituye el error o ausencia ni debe permanecer después de terminar la solicitud |
| Paralaje vinculado al scroll | Fotografía editorial o campaña con profundidad útil | Evaluado y aplazado: faltan recursos comerciales aprobados; no mover fichas de compra por decoración |
| Secuencia escalonada | Menú o presentación breve de contenido relacionado | Evaluado; descartar aparición animada de cada producto al hacer scroll porque retrasa la exploración repetida |
| Rive/Lottie | Ilustración con estados propios de una marca | No incorporado: requiere brief, licencia, aprobación del recurso y prueba de coste en Android |

Política compartida: AppMotion contiene duraciones y preferencia del sistema. Las animaciones propias no tienen bucles, temporizadores periódicos ni controladores globales. La animación no confirma una operación comercial. Las cantidades y resultados deben cambiar primero por una acción válida; el movimiento explica ese resultado.

Fuentes primarias revisadas:
- https://docs.flutter.dev/ui/widgets/animation
- https://docs.flutter.dev/cookbook/effects
- https://docs.flutter.dev/ui/animations/hero-animations
- https://pub.dev/packages/animations (editor flutter.dev; se evaluó, no se instaló)
- https://api.flutter.dev/flutter/widgets/Dismissible-class.html
- https://api.flutter.dev/flutter/material/ExpansionTile-class.html
- https://api.flutter.dev/flutter/widgets/MediaQuery/disableAnimationsOf.html

Evidencia disponible antes de la interrupción: 36 pruebas Flutter y análisis sin incidencias para navegación adaptativa, interacción de foto y contador. La eliminación con Deshacer se añadió después y su ejecución quedó interrumpida por disco lleno; no adjudicarle ese resultado anterior. Falta nuevo recorrido Android y prueba de rendimiento en profile; el emulador debug no demuestra fluidez en un teléfono físico.


Actualización tras recuperar el entorno: análisis sin incidencias y 17 pruebas de presentación aprobadas, además de la prueba específica de movimiento reducido. Incluye recuperación de cantidad tras deslizar y desplegable de descripción. La barra inferior ofrece Catálogo/Carrito/Cuenta; en ancho >=840 se convierte en rail lateral. Su estado se conserva con IndexedStack y los controles tienen prueba de etiquetas y tamaño táctil. El recorrido Android actualizado está en ejecución; no considerar sus capturas antiguas evidencia del nuevo esquema.


Revisión de ciclo de vida: una prueba con catálogo pendiente detectó que el indicador oculto seguía generando frames. Se corrigió con TickerMode y ExcludeFocus por sección conservada; el caso, navegación y rail lateral pasaron juntos (3 pruebas). Fuentes: https://api.flutter.dev/flutter/widgets/TickerMode-class.html y https://api.flutter.dev/flutter/widgets/Offstage-class.html . La última compilación Android produjo APK, pero el proceso alcanzó su límite de 600 s durante la instalación; no es un recorrido aprobado. El límite manual se ajustó a 1200 s por la compilación fría observada de 450 s, manteniendo cierre del árbol propio al vencer.


Aceptación Android actualizada: `python deployment/run_android_integration.py --flow shopping` terminó correctamente en el emulador Android 36. Consulta real de catálogo, carrito persistente entre secciones, aumento de cantidad, eliminación gestual y Deshacer aprobados. Evidencia: `artifacts/android/integration-shopping.json`, `shopping-cart.png`, `shopping-undo.png` y log de la ejecución. El resumen queda visible y ya no lo tapa el aviso de agregado. La captura de catálogo del recorrido se ajustó después para tomarse antes del scroll hacia el botón; esa nueva posición de captura aún no se ha ejecutado. El APK se verifica contra el binario instalado antes del driver; no se modifica el SDK. El ejecutor instala primero sin streaming porque la primera instalación con streaming se bloqueó. No confundir esta prueba funcional debug con aceptación de fluidez: el log conserva frames omitidos del emulador. Checkout completo y pruebas en profile siguen pendientes.


2026-11-13, ajuste final de esta iteración: acciones de agregar/ver dentro de la foto, sin los botones amplios inferiores. Un único manejador _addToCart y otro _openProduct; la foto dejó de navegar. MediaAction comparte respuesta de pulsación de iconos sin reducir su objetivo de 48 dp y respeta movimiento reducido. Los estados vacíos/error dejan espacio para esos controles y el reintento usa el proveedor redimensionado correcto. TDD detectó la apertura duplicada y luego la corrigió. Resultado actual: análisis limpio y 42 pruebas Flutter aprobadas; recorrido Android shopping repetido y aprobado con la distribución nueva y capturas actuales. Esto no aprueba el checkout aún pendiente ni rendimiento físico: el log debug conserva frames omitidos del emulador.
