"""Run the published Linux API and the rendered Caddy routes with trusted local TLS."""
import argparse
import http.client
import json
import secrets
import socket
import ssl
import subprocess
import tempfile
import time
from pathlib import Path
from uuid import uuid4

from check_linux_release import IMAGE, ROOT
from data_protection_fixture import prepare_protection_state
from prepare_https import render_caddy


def docker(*args):
    return subprocess.check_output(['docker', *args], text=True, timeout=40).strip()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--release', type=Path, default=ROOT / 'artifacts/linux-contact')
    release = parser.parse_args().release.resolve()
    prefix, domain = '/tienda/v2', 'store.example.test'
    suffix = uuid4().hex
    backend, proxy = f'ecommerce-api-{suffix}', f'ecommerce-proxy-{suffix}'
    with tempfile.TemporaryDirectory(prefix='ecommerce-proxy-') as directory:
        fixture = Path(directory)
        prepare_protection_state(fixture)
        config = render_caddy(domain, 'cert@example.test', prefix)
        # The runtime test uses a private CA. Production keeps public ACME.
        (fixture / 'Caddyfile').write_text(config.replace(domain + ' {', domain + ' {\n    tls internal'), encoding='utf-8')
        try:
            settings = {
                'ASPNETCORE_ENVIRONMENT': 'Production', 'ASPNETCORE_URLS': 'http://127.0.0.1:5080',
                'AllowedHosts': domain, 'Hosting__TrustedProxy': '127.0.0.1', 'Hosting__PathBase': prefix,
                'Odoo__BaseUrl': 'https://unavailable.example.test/', 'Odoo__Database': 'proxy-fixture',
                'Odoo__ApiKey': 'proxy-fixture-only', 'Identity__ConnectionString': 'Data Source=/tmp/buyers.db',
                'DataProtection__KeyDirectory': '/tmp/private/keys',
                'DataProtection__CertificatePath': '/tmp/private/test-key-encryption.pfx',
                'DataProtection__CertificatePasswordFile': '/tmp/private/test-key-password',
            }
            environment = [argument for key, value in settings.items() for argument in ('-e', f'{key}={value}')]
            docker('run', '-d', '--name', backend, '-p', '127.0.0.1::443',
                   '--mount', f'type=bind,source={release},target=/release,readonly',
                   '--mount', f'type=bind,source={fixture},target=/fixture,readonly', *environment,
                   IMAGE, 'bash', '-ec', 'umask 077; mkdir /tmp/private; cp /fixture/test-key-* /tmp/private/; '
                   'chmod 600 /tmp/private/*; cp /release/efbundle /tmp/efbundle; chmod 700 /tmp/efbundle; '
                   'cd /tmp; ./efbundle; cd /release/api; exec dotnet ECommerce.WebApi.dll')
            port = int(docker('port', backend, '443/tcp').rsplit(':', 1)[1])
            docker('run', '-d', '--name', proxy, '--network', f'container:{backend}',
                   '--mount', f'type=bind,source={fixture / "Caddyfile"},target=/etc/caddy/Caddyfile,readonly',
                   'caddy:2.11.9-alpine')
            ca = None
            for _ in range(20):
                try:
                    ca = docker('exec', proxy, 'cat', '/data/caddy/pki/authorities/local/root.crt')
                    break
                except subprocess.CalledProcessError:
                    time.sleep(0.5)
            assert ca
            context = ssl.create_default_context(cadata=ca)

            def request(method, path, body=None, token=None):
                connection = http.client.HTTPSConnection(domain, port=port, context=context, timeout=10)
                connection._create_connection = lambda *_args: socket.create_connection(('127.0.0.1', port), timeout=10)
                headers = {'Content-Type': 'application/json', 'Host': domain}
                if token:
                    headers['Authorization'] = 'Bearer ' + token
                try:
                    connection.request(method, path, json.dumps(body) if body is not None else None, headers)
                    response = connection.getresponse()
                    return response.status, response.headers, response.read()
                finally:
                    connection.close()

            profile_url = prefix + '/api/auth/me'
            for _ in range(25):
                try:
                    if request('GET', profile_url)[0] == 401:
                        break
                except (ConnectionRefusedError, ConnectionResetError, ssl.SSLEOFError):
                    pass
                except ssl.SSLError as error:
                    if error.reason != 'TLSV1_ALERT_INTERNAL_ERROR':
                        raise
                time.sleep(0.5)
            else:
                print(docker('logs', '--tail', '8', proxy))
                print(docker('logs', '--tail', '8', backend))
                raise AssertionError('The API was not reachable through the prefixed proxy route')
            credentials = {'email': f'{suffix}@example.test', 'password': secrets.token_urlsafe(20) + 'Aa1!'}
            assert request('POST', prefix + '/api/auth/register', credentials)[0] == 200
            status, _, body = request('POST', prefix + '/api/auth/login', credentials)
            assert status == 200
            token = json.loads(body)['accessToken']
            status, headers, body = request('PATCH', profile_url, {'name': 'Comprador de prueba'}, token)
            assert status == 200 and json.loads(body)['name'] == 'Comprador de prueba'
            assert headers.get('Cache-Control') == 'no-store'
            assert headers.get('Strict-Transport-Security') == 'max-age=31536000'
            for private in ('/api/auth/me', prefix + '/health/live', prefix + '/health/ready', prefix + '/openapi/v1.json'):
                assert request('GET', private, token=token)[0] == 404
        finally:
            for container in (proxy, backend):
                subprocess.run(['docker', 'rm', '-f', container], capture_output=True, timeout=20)
    print('PASS: trusted local TLS, prefixed account update, no-store, HSTS and inaccessible internal routes.')


if __name__ == '__main__':
    main()
