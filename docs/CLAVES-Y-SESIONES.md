# Claves persistentes del servidor

Data Protection protege los tokens opacos de Identity y las aceptaciones temporales de cotización. El perfil administrado usa las APIs oficiales de ASP.NET Core, un nombre de aplicación estable y certificados RSA; no implementa cifrado propio ni expone gestión de claves por HTTP.

## Configuración del perfil

En Production la aplicación rechaza claves implícitas. Deben configurarse estas rutas absolutas, fuera de la carpeta de la publicación:

```text
DataProtection__KeyDirectory=/var/lib/ecommerce/keys
DataProtection__CertificatePath=/etc/ecommerce/key-encryption.pfx
DataProtection__CertificatePasswordFile=/etc/ecommerce/key-encryption.password
```

Son ejemplos de ubicación, no una publicación Linux ya instalada. El certificado debe contener una clave privada RSA de al menos 2048 bits, estar vigente y tener contraseña de al menos 16 caracteres leída desde un archivo privado. El PFX se limita a 128 KiB y el archivo de contraseña a 4096 bytes. No se pasa su contraseña en argumentos, código fuente, appsettings publicados ni al móvil.

En Linux se exige propietario de servicio, carpeta 0700, certificado/contraseña sin permisos de grupo u otros usuarios y directorio de claves escribible. Se comprueba la escritura con un archivo vacío que se elimina al cerrarse. Los permisos ACL de Windows y el despliegue/proxy Linux siguen requiriendo su comprobación específica; la prueba Unix no se cuenta como aprobada al ejecutarse en Windows.

El certificado cifra las claves en reposo. Es distinto del certificado HTTPS del dominio; no debe confundirse su renovación con la de TLS. Un certificado de cifrado local puede ser autofirmado y no necesita instalarse en el almacén de confianza del teléfono. La aplicación lo carga con EphemeralKeySet, sin instalar su clave privada en el almacén del sistema.

El nombre estable `ecommerce-movil-odoo.v1` no depende del dominio, puerto o carpeta de release. Cada entorno real debe usar sus propios directorios y material. Compartir el mismo estado entre entornos se hizo deliberadamente solo en una fixture desechable para probar continuidad.

## Arranque y conservación

Antes de iniciar HTTP se intenta abrir cada clave existente no revocada. Un certificado incorrecto, clave ilegible o carpeta no escribible impide el arranque; no se aceptan claves de sustitución como recuperación silenciosa. En una carpeta nueva válida, el proveedor oficial inicializa su primera clave cifrada. Reiniciar con claves vigentes no las regenera; se verificó comparando sus archivos entre procesos.

La rotación normal mantiene la política de Data Protection (90 días por defecto). No se borran claves anteriores para forzar la creación de otra. Los tokens existentes necesitan sus claves y certificados de descifrado; el cierre global de sesión se maneja por SecurityStamp, no eliminando la carpeta compartida de claves.

Development sin rutas explícitas conserva el proveedor del sistema utilizado por el entorno local. Los verificadores de aceptación configuran certificados y carpetas privadas temporales propios, que eliminan al terminar. Esto no sustituye la configuración obligatoria de Production.

## Rotación manual

Para cambiar el certificado de cifrado, conservar el anterior y su contraseña privados. Configurar el nuevo como principal y el anterior como certificado de lectura:

```text
DataProtection__PreviousCertificates__0__CertificatePath=/etc/ecommerce/previous-key-encryption.pfx
DataProtection__PreviousCertificates__0__CertificatePasswordFile=/etc/ecommerce/previous-key-encryption.password
```

Se permiten hasta cinco certificados anteriores distintos por configuración; pueden estar caducados para descifrar datos antiguos, aunque el certificado principal debe estar vigente. Se mantienen mientras haya claves no revocadas que dependan de ellos. El servidor falla al faltar uno necesario, en vez de invalidar sesiones silenciosamente.

Con el servicio detenido y usando su misma identidad, entorno y rutas, ejecutar una vez el modo de mantenimiento:

```bash
dotnet /opt/ecommerce/current/ECommerce.WebApi.dll --DataProtection:RotateKeyOnce=true
```

La ubicación del DLL es un ejemplo de layout productivo. El comando comprueba primero las claves existentes, crea una adicional mediante IKeyManager, conserva las anteriores y termina sin abrir HTTP. No dejar RotateKeyOnce habilitado en el entorno del servicio: es un comando de una ejecución, no la forma de arrancar la aplicación. Después se inicia el servicio normal con el nuevo certificado y los anteriores necesarios. No actúa sobre el almacén global de desarrollo cuando falta una carpeta explícita.

No se ofrecen certificados de prueba como material productivo. El helper de certificados en deployment es exclusivamente para aceptación temporal, no una autoridad de certificados ni un instalador TLS.

## Evidencia y límites

`dotnet test backend/tests/ECommerce.IntegrationTests --artifacts-path artifacts/dotnet-keys` comprueba configuración, cifrado de XML, cotizaciones entre proveedores reconstruidos y certificados anteriores. Una prueba de permisos Unix se omite explícitamente en Windows.

`python deployment/check_data_protection_restart.py` inicia procesos reales sobre SQLite y claves temporales compartidas. Comprueba acceso/renovación tras reinicio, archivos cifrados e idénticos, revocación al cerrar sesión, certificado equivocado rechazado sin regeneración y rotación manual que termina y conserva sesiones. No habla con Odoo ni prueba TLS/proxy; esas integraciones tienen aceptación separada.

Siguen pendientes la revisión de reutilización de refresh tokens y la aceptación completa del despliegue Linux/HTTPS. Esta evidencia no certifica seguridad total ni migra automáticamente secretos del móvil a dominios distintos.

Referencias: [configuración Data Protection](https://learn.microsoft.com/en-us/aspnet/core/security/data-protection/configuration/overview?view=aspnetcore-10.0), [almacenamiento de claves](https://learn.microsoft.com/en-us/aspnet/core/security/data-protection/implementation/key-storage-providers?view=aspnetcore-10.0) y [certificados X.509](https://learn.microsoft.com/en-us/dotnet/api/system.security.cryptography.x509certificates.certificaterequest).
