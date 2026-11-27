# Diagnóstico y compatibilidad entre teléfonos

Revisión: 16 de noviembre de 2026. Un teléfono físico aporta evidencia de ese equipo; no demuestra compatibilidad universal ni justifica condiciones de diseño por marca.

## Matriz de riesgos

| Familia de problemas | Qué comprobar | Evidencia necesaria |
| --- | --- | --- |
| Ancho, densidad, texto y teclado | Tamaños disponibles, orientación, texto ampliado, teclado que reduce el área, bordes y navegación del sistema | Pruebas de layout más capturas en varios tamaños y dispositivos |
| Trabajo pesado y memoria | Construcción diferida, imágenes decodificadas acotadas, cuadros de build/raster, memoria antes/después de recorridos repetidos | Modo profile en equipos representativos; no usar tiempos debug como rendimiento final |
| Red variable | Desconexión, latencia, DNS, TLS, respuesta inválida y cambio entre redes | Errores distinguibles, reintentos seguros y conservación de carrito/operación pendiente |
| Proceso y ciclo de vida | Segundo plano, destrucción de proceso, reinicio y sesión caducada | Persistencia y recuperación sin duplicar compra ni informar un éxito falso |
| Almacenamiento y claves | Disco lleno, fallo SQLite, almacén seguro indisponible y migraciones | Pruebas de fallos y diagnóstico con código, nunca tokens o contenido de registros |
| Android y fabricante | Versiones soportadas, restricciones de ejecución, permisos y herramientas de depuración | Verificación funcional y registros del proceso propio; no inferir un fallo de la app porque falle el depurador |
| ANR y errores nativos | Bloqueo del hilo principal y fallos fuera del motor Dart | Diagnóstico Android y, si se distribuye por Play, Android vitals; los handlers Dart no cubren todo |

## Registro útil y limitado

Separar fallos esperados de red, autenticación o validación de errores inesperados. Un contador genérico de excepciones no permite distinguir una caída real de una petición rechazada correctamente.

Para un informe técnico: fecha UTC, versión/build de app, plataforma/versión Android, operación identificada por nombre fijo, categoría del fallo, identificador de correlación del servidor y firma de pila controlada. Usar lista explícita de campos permitidos, límites de tamaño, deduplicación y retención acotada.

Excluir contraseñas, tokens, cabeceras Authorization, cuerpos HTTP, búsquedas escritas, correos, direcciones, contenido del carrito y mensajes arbitrarios de excepciones. Una URL completa puede contener datos privados: registrar nombre de operación, no query strings. La información diagnóstica no debe depender de que el usuario fotografíe una pantalla roja.

## Cobertura Flutter y límites

- `FlutterError.onError` recibe fallos de callbacks, build, layout y pintura. Conservar la presentación del error durante desarrollo; registrar no debe convertir la prueba en un falso aprobado.
- `PlatformDispatcher.instance.onError` recibe determinados fallos asíncronos fuera de callbacks Flutter. No sustituye los errores de procesos aislados, fallos nativos, ANR ni cierres por memoria.
- Los errores capturados y convertidos a estados de interfaz necesitan un evento técnico explícito; de otro modo pueden permanecer silenciosos para el equipo aunque el usuario vea un mensaje correcto.
- Un recolector remoto como Crashlytics necesita configuración real, política de recogida y prueba de recepción. El proyecto no tiene todavía un recolector remoto integrado: no declarar esa capacidad por tener un documento o un callback.
- Un informe local exportable permite pedir ayuda con un código y contexto limitado. No debe presentarse como enviado automáticamente si no existe un transporte y recepción verificados.

## Prueba física de esta sesión

El teléfono conectado fue detectado por ADB como Android 14 ARM64. La instalación de la prueba de perfil terminó; el controlador no logró conectarse y su registro no produjo un informe de rendimiento. La actividad respondió a `am start -W`, pero eso no prueba que el catálogo se hubiera dibujado. Se canceló la ejecución propia y se preparó la aplicación normal para separar arranque funcional y conexión del depurador. No se atribuye la espera a una marca, al rendimiento de la app ni a un fallo concreto sin evidencia adicional.

## Fuentes oficiales

- [Flutter: gestión de errores](https://docs.flutter.dev/testing/errors).
- [Flutter: medición mediante integración](https://docs.flutter.dev/cookbook/testing/integration/profiling).
- [Flutter: watchPerformance y FrameTiming](https://api.flutter.dev/flutter/package-integration_test_integration_test/IntegrationTestWidgetsFlutterBinding/watchPerformance.html).
- [Android: calidad de aplicaciones](https://developer.android.com/quality).
- [Android: ANR](https://developer.android.com/topic/performance/issues/anr).
- [Firebase: informes Flutter, errores capturados y metadatos](https://firebase.google.com/docs/crashlytics/flutter/customize-crash-reports).
- [OWASP: logging y exclusión de datos sensibles](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html).

La matriz es un criterio de aceptación del proyecto; no es una afirmación de que todas sus filas ya estén verificadas.
