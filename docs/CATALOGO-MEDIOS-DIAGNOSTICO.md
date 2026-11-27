# Catálogo, imágenes, validaciones y diagnóstico

Revisión del 15 de noviembre de 2026. Este documento separa decisiones, funciones
existentes y trabajo pendiente; no declara implementada una propuesta.

## Explorar el catálogo

La tarea es encontrar, comparar y agregar productos. La estructura elegida mantiene
desplazamiento vertical, fotografía, nombre, precio/moneda y dos acciones sobre la
foto. Las columnas deben depender del espacio y del tamaño del texto; una pantalla
estrecha o texto ampliado necesita una columna. La posición, categoría y borrador
deben conservarse al abrir un detalle y volver.

Actualización del 16-11-2026: el usuario eligió lista compacta, alternativas de cuadrícula y colección, y carga automática al desplazarse. Ya hay búsqueda por nombre/código combinada con categoría. El menú de vista ocupa un único botón; las categorías se abren en un panel acotado. La antigua decisión de paginación explícita queda sustituida para el catálogo, no para el historial. Las pruebas y límites vigentes están en `CATALOGO-CARGA-AUTOMATICA.md`.

El deslizamiento horizontal tiene sentido para una galería con varias imágenes
reales del mismo artículo. No se añade un carrusel con una sola foto ni uno que
avance automáticamente. `PageView` ofrece páginas y control de posición; necesitaría
indicador accesible, controles alternativos y pruebas de gestos/volver. Hoy la API
expone una imagen principal por producto, por lo que la galería sigue pendiente.

Movimiento existente: continuidad de fotografía al detalle, respuesta de pulsación,
transiciones de estado y quitar/deshacer en carrito. `AppMotion` respeta la preferencia
del sistema. No animar cada ficha al entrar en pantalla ni mostrar éxito comercial
antes de recibirlo. El rendimiento debe medirse en modo profile y dispositivos
físicos; las capturas y pruebas debug del emulador no lo demuestran.

## Subir y administrar fotografías

La administración comercial corresponde a Odoo. Su formulario de producto incluye
el campo de imagen; no hace falta construir otro panel para el mismo trabajo ni dar
permisos administrativos a la app compradora. La edición desde la interfaz Odoo aún
requiere un recorrido documentado en nuestra versión instalada. La prueba existente
realiza la escritura por ORM nativo, no por SQL.

Flujo actual: administrador modifica Odoo → API propia obtiene la miniatura del
producto activo/vendible → Flutter carga la URI de nuestra API. La clave Odoo nunca
viaja al dispositivo. Se admite contenido PNG/JPEG/WebP identificado por firma y
limitado a 512 KiB en el adaptador; no hay proxy a URLs arbitrarias ni subida pública.
Odoo procesa sus campos Image. Estos controles no equivalen a una auditoría completa
del panel de subida.

Cambiar una imagen ya invalida la caché por revisión. Se comprobó con plantilla y
variante reales y con los píxeles decodificados en el mismo proceso Android, sin
reiniciar. Ver `REVISION-IMAGENES.md`.

Las imágenes adicionales de la tienda web de Odoo dependen de sus módulos. No se
debe afirmar que instalar el módulo básico de ventas proporciona toda la galería
web. Antes de ampliar nuestro contrato, comprobar los módulos instalados, permisos,
orden de imágenes, formatos, tamaños y reglas de variantes. Los originales y datos
comerciales pertenecen al ERP; la app no conserva otra copia editable del catálogo.

## Tres tipos de seguimiento diferentes

| Necesidad | Herramienta y alcance | Estado aquí |
| --- | --- | --- |
| Ver qué código cambió | Git, revisión de diff, versión/build y artefacto asociado | Hay fuentes y artefactos; falta cerrar el procedimiento de releases |
| Saber quién cambió un producto | Permisos Odoo, usuario/fecha de modificación y seguimiento de campos configurados | Odoo conserva metadatos; no se ha probado un historial de cada cambio de imagen |
| Investigar fallos de celulares | Logs locales, informes de errores y métricas por versión/dispositivo | ADB y pruebas Android disponibles; sin colector remoto integrado |

En desarrollo, ADB Logcat y Flutter DevTools permiten inspeccionar errores, memoria,
red y fotogramas. En una aplicación distribuida, un servicio como Crashlytics puede
agrupar errores y ayudar a relacionarlos con versiones y equipos. Requiere un proyecto
real, configuración Android y comprobar un informe recibido; agregar un paquete o
mostrar una pantalla vacía no cuenta como integración. Android vitals en Play Console
aporta métricas de aplicaciones publicadas bajo sus condiciones de recolección.

La instrumentación debe distinguir errores de framework, errores asíncronos no
capturados, fallos de red esperados, bloqueos y errores del servidor. Una pérdida de
conexión no debe registrarse como una compra confirmada ni todos los rechazos de
validación como fallos fatales. Para una versión ofuscada hay que conservar símbolos
y asociarlos al build; sin ellos un stack trace puede ser poco útil.

Registrar solo contexto acotado: hora UTC, versión/build, plataforma/versión del
sistema, evento, pantalla/ruta lógica, severidad y correlación técnica. Nunca claves,
contraseñas, tokens, cabeceras Authorization ni cuerpos completos de formularios o
pedidos. La retención, acceso, tamaño/rotación de logs y recolección con información
al usuario forman parte de la implementación. La API tiene Problem Details y logs de
ASP.NET Core, pero falta cerrar correlación móvil-servidor, política de privacidad y
monitoreo remoto. No se afirma observabilidad productiva completa.

Probar por clases de dispositivo: pantalla pequeña/grande, Android soportados,
texto ampliado, TalkBack, teclado, poca memoria, red lenta/sin red, segundo plano y
reinicio durante una compra. Emuladores dan cobertura; fluidez, batería y algunos
gestos necesitan hardware. No basta con que funcione en un único celular.

## Caracteres y validaciones por campo

No hay una expresión regular universal. Validar el tipo, estructura, longitud y
reglas del campo en cliente y servidor; mantener consultas parametrizadas/ORM y
salida segura. Bloquear apóstrofes o símbolos no sustituye esas defensas.

| Campo | Política y estado comprobado |
| --- | --- |
| Cantidades e identificadores | Tipos/rangos y existencia vigentes en servidor; cantidad positiva y límite local del carrito. Pruebas de compra/stock existentes |
| Fechas y estado del historial | Rangos, zona horaria, precisión y lista de estados comprobados en API y móvil |
| Referencia de pedido | Longitud y controles rechazados; búsqueda literal escapada en Odoo. No mutilar referencias reales del ERP |
| Correo | La UI actual valida de forma básica y el servidor usa Identity. Falta armonizar mensajes y casos de sintaxis; no declararlo completo |
| Contraseña | Se conserva exactamente, sin recortar ni eliminar símbolos. El servidor aplica la política de Identity; falta revisar la paridad de mensajes de creación |
| Nombres y descripciones del ERP | Conservar Unicode y puntuación legítima; representarlos como texto, no HTML ejecutable |
| Dirección | Puede necesitar números, `/`, guiones y referencias. Aún falta completar y verificar el formulario de entrega propio |
| Imágenes | Permisos, contenido, dimensiones, tamaño y procesamiento; no basta comprobar la extensión del nombre |

La regla previa de `/` se aplica según el campo y su contrato; no debe borrar partes
de una contraseña, URI o referencia nativa válida. Los valores inválidos deben
explicarse junto al campo, sin corregir silenciosamente un identificador o modificar
la entrada mientras el teclado está componiendo texto.

## Fuentes primarias consultadas

- [Flutter: listas y grids](https://docs.flutter.dev/ui/layout/scrolling).
- [Flutter: PageView](https://api.flutter.dev/flutter/widgets/PageView-class.html).
- [Flutter: errores de framework y plataforma](https://docs.flutter.dev/testing/errors).
- [Flutter: medición de rendimiento](https://docs.flutter.dev/perf/ui-performance).
- [Odoo: medios de producto](https://www.odoo.com/documentation/19.0/applications/websites/ecommerce/ecommerce_design/product_page.html). Guía 19 contrastada con el código y el Odoo 20 instalado; no se asume que los módulos web estén instalados.
- [Odoo 20: campos Image](https://github.com/odoo/odoo/blob/20.0/odoo/orm/fields_binary.py).
- [Firebase: Crashlytics Flutter](https://firebase.google.com/docs/crashlytics/flutter/get-started).
- [Android: vitals](https://developer.android.com/google/play/vitals).
- [Android: Logcat](https://developer.android.com/tools/logcat).
- [OWASP: validación](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html).
- [OWASP: logs](https://cheatsheetseries.owasp.org/cheatsheets/Logging_Cheat_Sheet.html).
- [OWASP: subida de archivos](https://cheatsheetseries.owasp.org/cheatsheets/File_Upload_Cheat_Sheet.html).
