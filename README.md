# E-commerce móvil con Flutter y Odoo Community

Estado al 22 de noviembre de 2026. Flutter incluye catálogo, categorías, fotos, detalle, carrito persistente, acceso, registro, edición de nombre e historial propio. La API .NET confirma cotizaciones y recupera pedidos en Odoo real. La edición de nombre se sincroniza con el contacto de Odoo incluso después de reiniciar la API. El selector por par, media docena y docena conserva las cantidades y precios por variante. La compra surtida se comprobó desde la API hasta Odoo, y desde el catálogo hasta el carrito en pruebas Flutter. Quedan por verificar la revisión actual en teléfono, el catálogo comercial y el despliegue en el dominio definitivo.

Proyecto independiente de NorthWind y de CTT. La elección confirmada por Andrés es Flutter con Dart para el móvil; el PDF exige ASP.NET Core para la API y Odoo Community con PostgreSQL para la gestión comercial.

## Computadora nueva (empezar aquí)

### 1. Instalar estos programas (una sola vez)

| Programa | Para qué | Comprobar con |
| --- | --- | --- |
| [Git](https://git-scm.com/) | Clonar el proyecto | `git --version` |
| [Docker Desktop](https://www.docker.com/products/docker-desktop/) | Odoo y PostgreSQL | `docker info` |
| [.NET SDK 10](https://dotnet.microsoft.com/download) | API ASP.NET Core | `dotnet --list-sdks` → 10.x |
| [Python 3](https://www.python.org/downloads/) (marcar «Add to PATH») | Scripts de instalación | `python --version` |
| [Flutter](https://docs.flutter.dev/get-started/install/windows/mobile) (canal stable) | App móvil | `flutter doctor` |
| [Android Studio](https://developer.android.com/studio) con Android SDK y Platform-Tools | Compilar para Android y `adb` | `adb version` |
| [VS Code](https://code.visualstudio.com/) con la extensión **Flutter** | Ejecutar con F5 | — |

Después de instalar Flutter y Android Studio, ejecutar `flutter doctor --android-licenses` y aceptar todo.

### 2. Preparar el proyecto (una sola vez)

Con Docker Desktop abierto, desde la carpeta del proyecto:

```powershell
git clone https://github.com/AndresP-p/Ecommerce.git
cd Ecommerce
powershell -ExecutionPolicy Bypass -File deployment/Setup-NewComputer.ps1
```

El script genera las contraseñas locales en `.local/` (no se suben a Git), crea la base de Odoo con
Ventas, Inventario y el módulo `mobile_checkout`, crea la cuenta técnica de integración y su clave,
compila la API y descarga los paquetes Flutter. Es seguro volver a ejecutarlo.

- Odoo: http://127.0.0.1:18069, usuario `admin`, contraseña en `.local/odoo-admin.txt`.
- La base empieza **vacía**: los productos, clientes y pedidos de otra computadora no se copian.
  Cargar productos desde Odoo (Ventas → Productos) o con `python deployment/manage_catalog.py --help`.

### 3. Uso diario

1. Abrir Docker Desktop.
2. Conectar el celular por USB con la depuración USB activada.
3. En VS Code, elegir el celular en la barra inferior y presionar **F5** («App en mi celular»).
   F5 levanta Odoo y la API, enlaza el celular (`adb reverse`) y compila la app.

Sin F5: `powershell -ExecutionPolicy Bypass -File deployment/Start-LocalStore.ps1` (dejar la ventana
abierta), luego `adb reverse tcp:18083 tcp:18083` y `cd mobile; flutter run`.

## Documentos de trabajo

- [Investigación y fuentes oficiales](docs/INVESTIGACION.md): hallazgos, decisiones provisionales y límites de lo comprobado.
- [Arquitectura y orden de implementación](docs/ARQUITECTURA-Y-PLAN.md): responsabilidades, estructura, riesgos y condiciones de avance.
- [Matriz de requisitos y aceptación](docs/MATRIZ-REQUISITOS.md): PDF, requisitos anteriores aplicables y ampliaciones.
- [Entorno local y evidencia](docs/ENTORNO-LOCAL.md): instalación, arranque, parada, permisos y límites de la prueba real.

## Fuente del alcance

Documento del docente: `Proyecto_Ecommerce_Movil_Odoo_Clean_Architecture (MOVILES)_unlocked.pdf`, siete páginas, facilitado por el usuario. Sus identificadores RF, RN, RNF, CA y PA se conservan para la trazabilidad.

Andrés autoriza ampliar el alcance y exige conservar los requisitos anteriores aplicables, investigar las decisiones y demostrar funcionamiento real. Una ampliación no se presenta como requisito textual del PDF. Las reglas comerciales de NorthWind deben revisarse: Odoo determina precios, impuestos, disponibilidad y estados en este proyecto.

## Comprobación inicial del entorno (histórica)

| Elemento | Evidencia local | Resultado |
| --- | --- | --- |
| .NET SDK | `dotnet --version` | 10.0.400 |
| Flutter | Metadatos de `C:/flutter_sdk/flutter/bin/cache/flutter.version.json` | SDK declara 3.47.8, canal stable |
| Dart | Archivo de versión del SDK y metadatos Flutter | 3.13.7 |
| Flutter CLI | `flutter --version` y `flutter doctor -v`, repetidos con acceso al SDK | Flutter funciona; doctor informa problemas en Android y Chrome |
| Android | `flutter doctor -v` | SDK 37 instalado; selecciona Java 8 del PATH y no puede determinar su versión; licencias desconocidas; no detectó dispositivo Android conectado |
| Chrome | `flutter doctor -v` | Ejecutable no encontrado; no bloquea por sí solo la meta Android |
| Docker | Motor Linux iniciado y Compose ejecutado | Entorno aislado en funcionamiento |
| Odoo local del nuevo proyecto | JSON-2: producto consultado y orden S00001 confirmada | Viabilidad básica aprobada; no equivale a PA-05 ni a control de stock |

El código de salida cero de `doctor` no prueba que Android esté preparado. Después de esta comprobación inicial, los ejecutores manuales fijaron JDK 25 y el AVD `Andres_Phone`; ya se ejecutaron recorridos Android de catálogo/carrito e historial. Eso no sustituye una compilación release firmada ni la revisión productiva del entorno. Los contenedores pertenecen exclusivamente a este proyecto.

## Recorrido actual y siguiente verificación

Catálogo, categorías y detalle ya pasan por la API propia; Flutter dispone de esas pantallas, carrito y acceso de cuentas. Identity persiste compradores, y la asociación servidor–contacto Odoo tiene restricciones únicas y recuperación de respuesta incierta. La prueba real de pedido usa esa asociación y reconcilia una respuesta perdida sin duplicar la orden.

La suite Flutter del 22 de noviembre aprobó 191 pruebas, entre ellas catálogo de 10.000 artículos, persistencia del carrito, reparto por variante y controles con texto ampliado. El registro está en `artifacts/flutter-assortment-regression.log`. Una revisión anterior del checkout Android demostró que la compra se recupera después de perder la respuesta y reiniciar el proceso, sin duplicar pedidos. El alcance de cada escenario y las verificaciones pendientes constan en la [matriz de aceptación](docs/MATRIZ-REQUISITOS.md).

En `mobile/lib/features/` están `catalog`, `cart`, `account` y `orders`, con sus responsabilidades internas. `app/` compone la navegación; `bootstrap/` configura dependencias; `shared/` contiene transporte y componentes comunes. Las cuatro capas exigidas por el PDF permanecen identificables. Ver [arquitectura](docs/ARQUITECTURA-Y-PLAN.md).

## Comandos manuales de Android

Con Odoo y la API local ya disponibles:

```powershell
python deployment/run_android_integration.py --flow shopping
python deployment/run_android_integration.py --flow history
```

La [prueba Android del surtido](docs/CATALOGO-CALZADO.md) inicia su propia API temporal y usa un modelo de Odoo que se archiva al terminar.

`shopping` consulta el catálogo real y comprueba navegación, cantidades y Deshacer. `history` usa la cuenta privada de aceptación guardada en `.local`; no compila claves del ERP en el móvil. El ejecutor compila, instala con ADB no streaming, verifica el APK instalado y ejecuta el driver. Los procesos de prueba tienen límites y cierre del árbol propio; los archivos de configuración temporales se eliminan al terminar. Son comandos manuales, sin observadores ni reconstrucción al abrir el proyecto.

La clave local Odoo caduca. Si la verificación confirma 401, renovarla explícitamente mediante `python deployment/renew_development_key.py` y reiniciar la API local. No amplía permisos, cambia contraseñas ni se ejecuta automáticamente. No es todavía el procedimiento productivo de gestión de secretos.

El carrito persistente ya está conectado a la aplicación; su aceptación Android con reinicio aprobó restauración, edición, quitar/deshacer y consumo tras una única compra nativa. Siguen pendientes revisión completa de seguridad, documentos/impresión, notificaciones y despliegue final con HTTPS/dominio. Los filtros de historial por fecha, número y estado cuentan con caja negra real; el recorrido Android aprobó buscar, limpiar y consultar detalle. Su rendimiento físico y los demás escenarios aún requieren aceptación. El diseño permanece provisional y cualquier logo o fotografía generada debe mostrarse antes de incorporarse.


Contrato HTTP: [guía](docs/API.md) y [OpenAPI generado](docs/openapi.json). Para regenerar y verificar, seguir los comandos manuales de la guía; no se genera al abrir el proyecto. El endpoint del documento queda desactivado por defecto en Production.


Claves del servidor y despliegue: [configuración y rotación](docs/CLAVES-Y-SESIONES.md) y [paquete Linux y HTTPS](docs/HTTPS-DOMINIO-PROPIO.md). La migración, el arranque de la API Linux y Caddy con TLS local se comprobaron en contenedores. Queda verificar DNS, certificado público y servicios en el servidor definitivo.

Imágenes del catálogo: [revisión de caché, responsabilidades y pruebas reales](docs/REVISION-IMAGENES.md).

Exploración, administración de fotos, validaciones y diagnóstico en celulares:
[decisiones, estado actual y pendientes](docs/CATALOGO-MEDIOS-DIAGNOSTICO.md).

Interfaz editorial premium elegida por el usuario: [revisión nativa y límites](docs/REVISION-EDITORIAL.md).
Las decisiones para hacer intuitivo el recorrido y su investigación están en
[señales visuales y prioridades](docs/INTUICION-VISUAL.md).

Carrito compacto: [composición, carga diferida, pruebas con 10 000 entradas y límites de la medición](docs/CARRITO-COMPACTO-Y-ESCALA.md).

Catálogo actual: [lista compacta, cuadrícula, colección, filtros y carga automática](docs/CATALOGO-CARGA-AUTOMATICA.md).
Diagnóstico: [matriz de compatibilidad, límites de captura y pruebas físicas](docs/DIAGNOSTICO-Y-COMPATIBILIDAD.md).
Registro del servidor: [correlación HTTP sin registrar búsquedas ni cabeceras](docs/REGISTRO-HTTP-SEGURO.md).
Despliegue: [prefijo configurable y evidencia de seguridad](docs/PREFIJO-DE-DESPLIEGUE.md).
