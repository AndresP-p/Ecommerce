# Dominio propio y HTTPS

La marca aún no se ha elegido. Ningún dominio sugerido se incorpora a la app ni se ha reservado. Puede usarse un subdominio `api.tudominio.me` y conservar el dominio principal para la tienda. Cambiar de servidor no obliga a cambiar ese nombre: se actualiza su DNS y se mantiene el contrato y prefijo de la API.

## Configuración preparada

`deployment/prepare_https.py` genera un Caddyfile con el hostname, correo para certificados y prefijo explícitos. Rechaza esquema/puerto, IP, comodines, inyección de configuración y prefijos ambiguos. No modifica DNS ni emite certificados. No sobrescribe un archivo existente.

```bash
python3 deployment/prepare_https.py --domain api.tudominio.me --contact contacto@tudominio.me --path-base /tienda --output Caddyfile.prepared
caddy validate --config ./Caddyfile.prepared --adapter caddyfile
```

Sin prefijo, omitir `--path-base`. Los nombres anteriores son ejemplos para reemplazar antes de activar. La plantilla solo reenvía `<prefijo>/api/*` a `127.0.0.1:5080`; conserva el prefijo, no usa `handle_path`. No publica `/openapi`, `/health`, archivos, Odoo ni PostgreSQL. HTTP público se redirige automáticamente a HTTPS; el certificado y su renovación los gestiona Caddy, con datos persistentes en su directorio de servicio. No se solicita un comodín ni se aplica HSTS a todos los subdominios.

La app se compila con `API_BASE_URL=https://api.tudominio.me/tienda/api`, sin `ALLOW_DEVELOPMENT_HTTP`. No se desactiva la validación del certificado en Flutter ni en .NET.

## Servidor Linux

La API debe escuchar solo en `http://127.0.0.1:5080` detrás de Caddy. El archivo privado `/etc/ecommerce/api.env`, legible por la cuenta de servicio, necesita al menos:

```text
ASPNETCORE_ENVIRONMENT=Production
ASPNETCORE_URLS=http://127.0.0.1:5080
AllowedHosts=api.tudominio.me
Hosting__TrustedProxy=127.0.0.1
Hosting__PathBase=/tienda
Identity__ConnectionString=Data Source=/var/lib/ecommerce/buyers.db
Odoo__BaseUrl=https://HOST-ODOO-PRIVADO/
Odoo__Database=BASE-REAL
Odoo__ApiKey=SECRETO-REAL
DataProtection__KeyDirectory=/var/lib/ecommerce/keys
DataProtection__CertificatePath=/etc/ecommerce/key-encryption.pfx
DataProtection__CertificatePasswordFile=/etc/ecommerce/key-password
```

Estos valores son instrucciones de estructura, no una configuración lista para arrancar. Las credenciales, certificado de cifrado y contraseña deben provisionarse fuera del paquete. Odoo requiere su conexión HTTPS válida en Production; el compose de desarrollo con HTTP local no se transforma en producción al cambiar una variable. Las migraciones se aplican explícitamente antes de iniciar la API de producción; no habilitar `Identity__Initialize` para depender de la inicialización de Development.

La unidad `deployment/linux/ecommerce-api.service` usa una cuenta sin privilegios, código de solo lectura y escritura limitada a `/var/lib/ecommerce`. Requiere instalar .NET, crear usuario/directorios y provisionar el archivo de entorno antes de habilitarla. No se instaló ni arrancó esta unidad en ningún servidor externo.

## Paquete Linux generado

`python deployment/check_https_proxy.py` ejecuta Caddy y la publicación Linux en contenedores temporales. Valida un certificado local con su CA, registra una cuenta, inicia sesión y edita el perfil mediante HTTPS bajo `/tienda/v2`. Comprueba HSTS y que el proxy rechaza rutas internas y rutas sin prefijo. El resultado está en `artifacts/https-proxy-local.log`. La emisión pública por ACME y el DNS se verifican en el servidor definitivo.

Desde el servidor, consulta `/health/live` para saber si el proceso responde y `/health/ready` para comprobar que SQLite tiene las migraciones aplicadas y que Odoo responde a una lectura de catálogo. Usa el mismo prefijo configurado para las rutas de la API. La comprobación de disponibilidad devuelve HTTP 503 cuando falta alguna dependencia. Caddy mantiene ambas rutas fuera de la exposición pública.

La publicación `artifacts/linux-contact/api` se generó en Release para `linux-x64`, dependiente del runtime ASP.NET Core 10 instalado en el servidor. `artifacts/linux-contact/efbundle` contiene las migraciones de Identity, incluida `QueueBuyerNameUpdates`. No copiar directorios `.local`, credenciales ni bases de desarrollo junto al código.

Para reproducir desde la raíz del repositorio:

```powershell
dotnet publish backend/src/ECommerce.WebApi -c Release -r linux-x64 --self-contained false -p:ArtifactsPath="$PWD/artifacts/dotnet-linux-contact" -o artifacts/linux-contact/api
dotnet ef migrations bundle --project backend/src/ECommerce.Infrastructure --startup-project backend/src/ECommerce.Infrastructure --target-runtime linux-x64 --output artifacts/linux-contact/efbundle
```

En Linux, antes de arrancar el servicio, la cuenta `ecommerce` debe ejecutar el bundle con `Identity__ConnectionString` apuntando a su base persistente de destino. La factoría de migraciones lee esa variable; omitirla usaría `design-time-only.db`, una ubicación incorrecta para el despliegue. No se incluyen secretos en argumentos del proceso.

```bash
sudo -u ecommerce env 'Identity__ConnectionString=Data Source=/var/lib/ecommerce/buyers.db' /opt/ecommerce/current/efbundle
```

El bundle requiere permiso de ejecución y runtime .NET compatible. El manifiesto `artifacts/linux-release-manifest.json` enumera tamaños y SHA-256 del paquete API; comprueba formato ELF y ausencia de extensiones privadas y de la credencial ERP local conocida. No equivale a una auditoría de todos los secretos. Los registros de compilación son `linux-api-publish.log` y `linux-migration-bundle.log`.

`python deployment/check_linux_release.py` ejecuta el paquete en el runtime oficial ASP.NET Core Linux identificado por digest, sin red ni puertos publicados. Usa una base y certificado desechables, aplica las migraciones dos veces, arranca en Production y exige HTTP 200 en `/health/live`, material cifrado y claves fuera de la publicación. Reinicia la API y compara SHA-256 de las claves: no se reemplazan. Después añade lectura para otros usuarios, por separado, al certificado, contraseña y directorio de claves; cada caso debe rechazar el arranque y conservar las claves. Cierra el proceso y elimina el contenedor al terminar, también al vencer el tiempo de prueba. Resultado aprobado: `artifacts/linux-production-bootstrap.log`. No comprueba Odoo real, TLS público, systemd ni reinicio de máquina.

EF advierte que las migraciones históricas `EnforceOperationIntegrity` y `PersistAcceptedOrder` contienen operaciones SQLite fuera de transacción. La repetición aprobada corresponde a una primera aplicación completada; no demuestra recuperación de una interrupción durante la reconstrucción de tablas. No interrumpir las migraciones ni ejecutarlas con la API activa. Sigue pendiente probar esa recuperación antes de dar por aceptada una actualización de producción con datos existentes.

## Confianza del proxy

`Hosting__TrustedProxy` admite una sola IP explícita. Sin ella, no se activan cabeceras reenviadas. Se aceptan `X-Forwarded-For` y `X-Forwarded-Proto` únicamente desde esa IP, con un salto y simetría de cabeceras. `X-Forwarded-Host` y `X-Forwarded-Prefix` no eligen dominio o rutas. Los prefijos dependen de configuración propia. Para Caddy nativo junto a la API, la IP es `127.0.0.1`; una topología con contenedores debe configurar y verificar su IP real, no confiar en toda la red privada.

Primera configuración DNS: apuntar A/AAAA al servidor real; no añadir AAAA sin IPv6 operativo. Mantener 80/443 accesibles para HTTPS/ACME y la API interna sin puerto público. Si después se antepone otro proxy/CDN, se debe revisar la cadena de confianza; no reutilizar sin cambios el supuesto de un salto.

## Evidencia y pendientes

- Tres pruebas del generador: rutas raíz/anidadas e inyección de hostname/contacto/prefijo.
- `caddy-root-validation.log` y `caddy-prefix-validation.log`: Caddy oficial 2.11.9 valida ambas configuraciones en contenedores temporales sin red y sin puertos publicados. La imagen se identificó por digest en `caddy-image-pull.log`.
- `TrustedProxyTests`: omisión de configuración, rechazo de comodines/redes/nombres y tratamiento de cabeceras de un proxy conocido frente a un remitente no confiable.
- `https-integration.log`: 53 aprobadas y dos omitidas que requieren sus aceptaciones propias.

Falta dominio definitivo, DNS real, servidor elegido, provisión de secretos, migraciones de producción y aceptación de certificado público/renovación/reinicio Linux. Validar un Caddyfile no prueba que un dominio responda por HTTPS. El túnel actual sigue siendo de pruebas y temporal.

Fuentes: https://caddyserver.com/docs/automatic-https ; https://caddyserver.com/docs/caddyfile/directives/reverse_proxy ; https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/proxy-load-balancer?view=aspnetcore-10.0 .
