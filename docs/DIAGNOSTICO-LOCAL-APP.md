# Diagnóstico local de la app

La composición de la app envuelve el cliente HTTP compartido con DiagnosticHttpClient. Registra únicamente códigos transport/server y fecha UTC. No inspecciona URL, cabeceras, cuerpos, mensajes de excepción ni datos de compra. Los rechazos 401 no se clasifican como fallos del servidor. La excepción de transporte se propaga sin sustituirla.

Cuenta > Ayuda > Copiar diagnóstico exporta JSON versión 1 al portapapeles a petición del usuario. La app distingue éxito y fallo de copia; no afirma que se haya enviado a soporte. Capacidad máxima 64 eventos, antigüedad máxima exportada siete días, sin timestamps futuros. El registro es en memoria y se pierde al cerrar el proceso.

La captura global Flutter/PlatformDispatcher registra códigos sin contenido y delega en los manejadores previos; al desmontar se restauran sin sobrescribir manejadores instalados posteriormente. Tres pruebas verifican delegación, resultados y restauración.

Límites pendientes: persistencia local tras reinicio, errores de lectura de cuerpos y timeouts impuestos por los repositorios, diagnóstico nativo de cierres/ANR, metadatos de versión aprobados y una verificación visual Android del nuevo apartado. No existe envío remoto automático.

Validación: cuatro pruebas del registro, tres de cliente HTTP y dos de resultado de copia aprobadas. Regresión completa anterior a las dos pruebas de copia: 147 aprobadas; copia ejecutada aparte: 2 aprobadas. Análisis de archivos afectados sin incidencias.

Referencia oficial: https://docs.flutter.dev/testing/errors y https://api.flutter.dev/flutter/dart-ui/PlatformDispatcher/onError.html . Los handlers deben preservar la visibilidad de fallos y no convertir una prueba fallida en aprobada.
