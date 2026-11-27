"""Manual HTTP security checks with real Kestrel/Identity and isolated technical data."""
import json
import secrets
import argparse
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from uuid import uuid4
from api_test_server import ROOT, api_server


def request(url,body=None,token=None,content_type='application/json'):
    headers={'Content-Type':content_type}
    if token: headers['Authorization']='Bearer '+token
    encoded=json.dumps(body).encode() if body is not None else None
    message=Request(url,data=encoded,headers=headers)
    try:
        response=urlopen(message,timeout=25)
    except HTTPError as error:
        response=error
    with response:
        payload=response.read()
        value=json.loads(payload) if payload else None
        return response.code,response.headers,value


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--entry',type=Path)
    args=parser.parse_args()
    output=ROOT/'artifacts/http-security-acceptance.json'
    output.unlink(missing_ok=True)
    entry=args.entry or ROOT/'artifacts/dotnet-openapi/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll'
    checks={}
    with api_server(18085,'http-security-api.log',entry=entry) as base:
        credentials={'email':f'http-security-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
        assert request(base+'/api/auth/register',credentials)[0]==200
        status,headers,session=request(base+'/api/auth/login',credentials)
        assert status==200
        checks['session_no_store']='no-store' in headers.get('Cache-Control','')
        checks['session_no_sniff']=headers.get('X-Content-Type-Options')=='nosniff'
        status,headers,_=request(base+'/api/auth/me',token=session['accessToken'])
        assert status==200
        checks['identity_no_store']='no-store' in headers.get('Cache-Control','')
        status,headers,_=request(base+'/api/orders',token=session['accessToken'])
        # This fixture deliberately has no ERP credentials; a remote lookup must fail explicitly.
        assert status==503
        checks['private_orders_outage_no_store']='no-store' in headers.get('Cache-Control','')
        status,headers,_=request(base+'/api/orders')
        assert status==401
        checks['denied_orders_no_store']='no-store' in headers.get('Cache-Control','')
        status,headers,_=request(base+'/api/auth/refresh',{'refreshToken':'invalid'})
        assert status==401
        checks['invalid_session_no_store']='no-store' in headers.get('Cache-Control','')
        status,_,_=request(base+'/api/auth/login',dict(credentials,password='a'*70000))
        checks['oversized_json_rejected_413']=status==413
        status,_,_=request(base+'/api/auth/login',credentials,content_type='text/plain')
        checks['unsupported_content_type_rejected_415']=status==415
        status,_,_=request(base+'/api/auth/refresh',{'refreshToken':'a'*16384})
        checks['legitimate_token_size_not_blocked']=status==401
    failed=[name for name,passed in checks.items() if not passed]
    assert not failed, 'HTTP security checks failed: '+', '.join(failed)
    report={'http_security':'PASS','checks':checks,'real_kestrel_identity':True,'production_proxy_tls_checked':False}
    output.write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':
    main()
