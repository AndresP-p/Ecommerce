# Carrito compacto y listas grandes

16 de noviembre de 2026.

`CartLineTile` compone imagen, texto y acciones. `CartPage` conserva persistencia, límites, quitar y Deshacer. La franja de imagen ocupa el extremo izquierdo completo (72 u 88 dp según ancho); los controles se alinean a la derecha. La altura mínima de 112 dp crece con nombres largos o texto ampliado, sin recortar información. Stack permite que el contenido determine la altura sin IntrinsicHeight por fila. Los objetivos táctiles siguen siendo de 48 dp.

## Evidencia y límites

- Pruebas de geometría: imagen hasta los bordes, acciones a la derecha y altura compacta. Pantalla de 320 dp con texto al 200 % y nombre largo sin excepción de layout.
- Prueba aislada de catálogo con **10 000 entradas**: páginas de 20, desplazamiento y construcción de filas visibles y cercanas. El repositorio es un doble en memoria; no mide el rendimiento de Odoo.
- Carrito de **100 artículos distintos**, el máximo actual: menos de 15 miniaturas montadas durante el recorrido, lecturas iniciales acotadas y revisión accesible. No se amplió el límite comercial.
- Suite Flutter completa: **122 pruebas aprobadas**, `artifacts/cart-compact-full-tests.log`.
- La carga nativa y esta composición compacta aprobaron contra Odoo con una imagen temporal identificada y comprobación de píxeles decodificados. Evidencia: `artifacts/cart-compact-native.log`, `artifacts/android/integration-catalog-image.json` y captura `artifacts/android/cart-native-image.png`. El bloque azul de la captura es exclusivamente la imagen sintética de prueba, no un color del tema ni una fotografía comercial. El registro temporal se quitó del carrito y de Odoo al finalizar.
- Análisis oficial final: 99 archivos Dart sin incidencias, `artifacts/cart-compact-analysis-final.log`.

La revisión automática rechazó una prueba adicional que iba a persistir 1000 productos temporales en Odoo. No se ejecutó ni se conservó ese ejecutor. No se atribuye a las pruebas en memoria el rendimiento del ERP.

Las pruebas de widgets detectan construcción masiva y desbordamientos; **no prueban FPS ni memoria en teléfonos físicos**. Falta perfilado en dispositivos representativos con compilación profile y medidas de cuadros y memoria. El tiempo de debug en emulador no demuestra fluidez productiva.

## Fuentes

- [Flutter: listas creadas bajo demanda](https://api.flutter.dev/flutter/widgets/ListView/ListView.builder.html).
- [Flutter: buenas prácticas de rendimiento](https://docs.flutter.dev/perf/best-practices): reducir trabajo repetido durante build, construir bajo demanda y evitar pasadas intrínsecas innecesarias.
- [Flutter: medir rendimiento](https://docs.flutter.dev/perf/ui-performance).
