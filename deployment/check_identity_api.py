"""Black-box auth check against a real API process and isolated SQLite database."""
import argparse
import uuid
from pathlib import Path
from api_test_server import api_server, json_request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path)
    args = parser.parse_args()
    entry = args.entry.resolve() if args.entry else None
    with api_server(18081, 'identity-api.log', entry=entry) as address:
        def call(route, body=None, token=None):
            return json_request(address+'/api/auth/'+route, body, token)
        assert call('me')[0]==401
        credentials={'email':'buyer-'+uuid.uuid4().hex+'@example.com','password':'RealTest!Password42'}
        assert call('register',dict(credentials,password='short'))[0]==400
        assert call('register',credentials)[0]==200
        assert call('register',credentials)[0]==400
        assert call('login',dict(credentials,password='wrong'))[0]==401
        status,payload=call('login',credentials)
        assert status==200 and payload['accessToken']
        status,profile=call('me',token=payload['accessToken'])
        assert status==200 and profile['id']
        assert call('me',token='invalid')[0]==401
        status,renewed=call('refresh', {'refreshToken':payload['refreshToken']})
        assert status==200 and renewed['accessToken'], 'Refresh must return a usable access token'
        assert call('me',token=renewed['accessToken'])[0]==200
        assert call('refresh', {'refreshToken':'invalid'})[0]==401
        assert call('logout', {}, token=renewed['accessToken'])[0]==200, 'Logout must revoke the session'
        assert call('refresh', {'refreshToken':renewed['refreshToken']})[0]==401
        assert call('me',token=renewed['accessToken'])[0] in (401,403)
        assert any(call('login', {'email':'', 'password':''})[0] == 429 for _ in range(40)), 'Authentication flood must be limited'
        print('PASS black-box: persistent Identity registration, duplicate, password validation, login and protected identity.')


if __name__ == '__main__':
    main()
