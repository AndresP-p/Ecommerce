"""Real Identity acceptance for one-use refresh and replay revocation."""
import argparse
import secrets
from concurrent.futures import ThreadPoolExecutor
import tempfile
import sqlite3
from contextlib import closing
from pathlib import Path
from uuid import uuid4
from api_test_server import ROOT, api_server, json_request


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--entry',type=Path)
    arguments=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='refresh-reuse-') as state:
      with api_server(18085,'refresh-reuse-api.log',entry=arguments.entry,state_directory=state) as base:
        credentials={'email':f'refresh-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
        assert json_request(base+'/api/auth/register',credentials)[0]==200
        status, first=json_request(base+'/api/auth/login',credentials)
        assert status==200
        status, second=json_request(base+'/api/auth/refresh',{'refreshToken':first['refreshToken']})
        assert status==200 and second['refreshToken']!=first['refreshToken']
        assert json_request(base+'/api/auth/me',token=second['accessToken'])[0]==200
        assert json_request(base+'/api/auth/refresh',{'refreshToken':first['refreshToken']})[0]==401
        assert json_request(base+'/api/auth/refresh',{'refreshToken':second['refreshToken']})[0]==401
        assert json_request(base+'/api/auth/me',token=second['accessToken'])[0]==403
        status, third=json_request(base+'/api/auth/login',credentials)
        assert status==200
        # Invalid unsigned data must not revoke a legitimate account session.
        assert json_request(base+'/api/auth/refresh',{'refreshToken':'invalid'})[0]==401
        assert json_request(base+'/api/auth/me',token=third['accessToken'])[0]==200
        with ThreadPoolExecutor(max_workers=2) as pool:
            futures=[pool.submit(json_request,base+'/api/auth/refresh',{'refreshToken':third['refreshToken']}) for _ in range(2)]
            replies=[future.result() for future in futures]
        assert sorted(row[0] for row in replies)==[200,401], [row[0] for row in replies]
        winner=next(row[1] for row in replies if row[0]==200)
        assert json_request(base+'/api/auth/me',token=winner['accessToken'])[0]==403
        status, before_restart=json_request(base+'/api/auth/login',credentials)
        assert status==200
        status, latest=json_request(base+'/api/auth/refresh',{'refreshToken':before_restart['refreshToken']})
        assert status==200
      with api_server(18085,'refresh-reuse-restarted-api.log',entry=arguments.entry,state_directory=state) as base:
        assert json_request(base+'/api/auth/me',token=latest['accessToken'])[0]==200
        assert json_request(base+'/api/auth/refresh',{'refreshToken':before_restart['refreshToken']})[0]==401
        assert json_request(base+'/api/auth/me',token=latest['accessToken'])[0]==403
      with closing(sqlite3.connect(Path(state)/'buyers.db')) as database:
        rows=database.execute('SELECT TokenHash,OwnerId,ExpiresUtcTicks FROM RefreshTokenRedemptions').fetchall()
        assert rows and all(len(row[0])==64 and set(row[0])<=set('0123456789ABCDEF') and row[1] and row[2]>0 for row in rows)
      stored=(Path(state)/'buyers.db').read_bytes()
      assert first['refreshToken'].encode() not in stored
      assert latest['refreshToken'].encode() not in stored
      print('PASS: one-use refresh, concurrent redemption, invalid unsigned input, durable restart and replay revocation. Isolated technical account only.')


if __name__=='__main__':
    main()
