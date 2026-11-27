# Revisión del recorrido Android tras el cambio de catálogo

- La prueba de compra ya localiza el producto por el buscador real y por su ID; no depende de páginas eliminadas ni de recorrer offsets del ERP para preparar el teléfono.
- La entrada de texto automatizada registra el teclado de pruebas. No acredita el teclado físico/IME real.
- La fuente aislada de rendimiento respeta afterId y comprueba avance de 20 en 20 después de desplazamientos hacia abajo. No mide rendimiento del ERP.
- Verificación: analizador Dart de checkout_test.dart y physical_test.dart: No issues found; formato: 2 archivos, 0 cambios; sintaxis Python de ambos ejecutores: correcta.
- Pendiente: volver a ejecutar compra y rendimiento en Android. No se atribuye aprobación nativa a este análisis estático.
- Conectividad observada: API local /api/products?limit=1 respondió 200; adb devices no mostró teléfonos. La instalación de desarrollo usa localhost mediante adb reverse y necesita restablecer ese enlace al reconectar.

## Consistencia visual y navegación

Las tres vistas reutilizan MediaAction: glifos de 18 dp, superficie transparente y objetivo táctil de 48 dp. Se eliminó la barra en cuadrícula/colección. Detalle usa el mismo iconPlaceholder que catálogo; carrito mantiene su símbolo compartido y añade una acción de ojo que reutiliza _openProduct. Cuenta > Mis pedidos está conectado a _showOrders con sesión activa y lector de pedidos disponible.

Verificación: regresión Flutter 152 aprobadas; nueva prueba de acción del carrito incluida en ejecución específica de 3 aprobadas; analizador de lib y pruebas afectadas sin incidencias. Pendiente captura/instalación Android de esta revisión. No se afirma que la app previamente instalada ya incluya estos cambios.

Configuración: API_BASE_URL por compilación, HTTP de desarrollo condicionado a !dart.vm.product y ALLOW_DEVELOPMENT_HTTP. Esta revisión no cambia esas restricciones ni publica configuración local en producción.
