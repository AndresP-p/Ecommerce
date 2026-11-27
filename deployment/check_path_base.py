"""Manual real Kestrel acceptance for configurable deployment prefixes."""
import argparse
import json
import secrets
from pathlib import Path
from uuid import uuid4
from urllib.request import Request, urlopen

from api_test_server import ROOT, api_server, json_request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path)
    arguments = parser.parse_args()
    output = ROOT / 'artifacts/path-base-acceptance.json'
    output.unlink(missing_ok=True)
    verified = []
    for index, prefix in enumerate(('/tienda', '/comercio/v2')):
        with api_server(18151 + index, f'path-base-{index}.log', entry=arguments.entry,
                        extra_environment={'Hosting__PathBase': prefix}) as base:
            assert json_request(base + prefix + '/health/live')[0] == 200, 'Configured prefix does not route'
            status, document = json_request(base + prefix + '/openapi/v1.json')
            assert status == 200
            assert document['servers'] == [{'url': prefix}], 'OpenAPI lost the deployment prefix'
            credentials = {'email': f'prefix-{uuid4()}@example.test', 'password': secrets.token_urlsafe(20) + 'Aa1!'}
            assert json_request(base + prefix + '/api/auth/register', credentials)[0] == 200
            status, session = json_request(base + prefix + '/api/auth/login', credentials)
            assert status == 200
            token = session['accessToken']
            profile_url = base + prefix + '/api/auth/me'
            status, profile = json_request(profile_url, token=token)
            assert status == 200
            update = {'name': 'Ana Torres'}
            assert json_request(profile_url, update, method='PATCH')[0] == 401
            assert json_request(base + '/api/auth/me', update, token, method='PATCH')[0] == 404
            assert json_request(profile_url, update, token, method='PATCH') == (200, {**profile, **update})
            assert json_request(profile_url, token=token) == (200, {**profile, **update})
            with urlopen(Request(base + prefix + '/api/auth/me', headers={'Authorization':'Bearer '+token}), timeout=10) as response:
                assert response.headers.get('Cache-Control') == 'no-store', 'Prefixed private response lost cache protection'
                assert response.headers.get('X-Content-Type-Options') == 'nosniff'
            assert json_request(base + prefix + '/api/orders')[0] == 401
            assert json_request(base + '/api/auth/me', token=token)[0] == 404, 'Unprefixed duplicate route remains reachable'
            assert json_request(base + prefix + '-other/api/auth/me', token=token)[0] == 404
            assert json_request(base + '/openapi/v1.json')[0] == 404
            assert json_request(base + prefix + '/api/auth/logout', {}, token)[0] == 200
            assert json_request(base + prefix + '/api/auth/me', token=token)[0] in (401, 403)
            verified.append(prefix)
    output.write_text(json.dumps({'real_kestrel': True, 'verified_prefixes': verified,
        'identity_and_authorization': True, 'profile_update_preserves_prefix': True, 'relative_openapi_server': True,
        'unprefixed_routes_rejected': True, 'https_reverse_proxy_verified': False}, indent=2))
    print('PASS: two deployment prefixes preserve real identity, authorization, and OpenAPI routes.')


if __name__ == '__main__':
    main()
