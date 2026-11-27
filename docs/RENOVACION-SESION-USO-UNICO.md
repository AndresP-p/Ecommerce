# Renovación de sesión de uso único

El endpoint conserva los tokens opacos de Identity y sus validaciones de firma, expiración y SecurityStamp. Después de validarlos calcula SHA-256 del refresh token y reclama su hash mediante INSERT ON CONFLICT DO NOTHING en SQLite. La clave única decide el ganador entre peticiones concurrentes y procesos; no se usa una colección en memoria como árbitro.

La tabla RefreshTokenRedemptions solo contiene TokenHash (64 caracteres hexadecimales), OwnerId (FK al usuario) y ExpiresUtcTicks; tiene restricciones de integridad e índice de expiración. Los registros expirados se eliminan al renovar. La migración EnforceSingleUseRefresh es aditiva; conserva cuentas y pedidos. No almacena tokens originales ni contraseñas.

Si un token firmado, vigente y con sello válido ya fue consumido, se actualiza SecurityStamp y se rechaza con 401. Esto revoca las sesiones de la cuenta: acceso previamente firmado responde 403 según la política existente, y la renovación queda rechazada con 401. Flutter trata 401/403 como sesión inválida. Una cadena no firmada no activa revocación.

Decisión explícita: la revocación afecta a la cuenta completa, no solo a una familia por dispositivo. Si la respuesta de una renovación se pierde, el cliente puede conservar el token ya consumido; reintentarlo exige autenticarse de nuevo. No se implementa una ventana de gracia que vuelva a aceptar el token ni se promete recuperación transparente de esa respuesta. El cliente serializa login/restore/logout para reducir carreras legítimas dentro de una instancia.

Evidencia: refresh-reuse-red.log reproduce el token reutilizable de la versión anterior. refresh-reuse-green.log prueba HTTP real, simultaneidad, reinicio con mismas claves/base, protección ante entrada inválida y ausencia de los tokens originales en SQLite. RefreshTokenRedemptionTests verifica persistencia, un solo ganador y limpieza de expirados. Regresión: 43 integración aprobadas, 2 omitidas con sus requisitos propios; 20 pruebas móviles de cuenta aprobadas. Contrato y protecciones HTTP se verifican por separado.

No se afirma implementar un servidor OAuth completo: se conserva Identity opaco. Referencias: https://www.rfc-editor.org/rfc/rfc9700.html (rotación/detección de replay) y https://learn.microsoft.com/en-us/aspnet/core/security/authentication/identity-api-authorization?view=aspnetcore-10.0 (vigencia y revocación de tokens Identity).
