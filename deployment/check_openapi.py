"""Manual contract acceptance generated from the actual running .NET endpoints."""
import json
import argparse
from pathlib import Path
import secrets
from uuid import uuid4
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from api_test_server import ROOT, api_server, json_request

PUBLIC={
    ('/api/products','get'),('/api/products/{id}','get'),('/api/products/{id}/image','get'),('/api/categories','get'),
    ('/api/auth/register','post'),('/api/auth/login','post'),('/api/auth/refresh','post'),
}
PRIVATE={
    ('/api/auth/me','patch'),
    ('/api/auth/me','get'),('/api/auth/logout','post'),('/api/orders','get'),('/api/orders/{id}','get'),
    ('/api/checkout/quote','post'),('/api/checkout/confirm','post'),
    ('/api/checkout/operations/{id}','get'),('/api/checkout/operations/{id}/retry','post'),
}


def resolve(document,schema):
    while '$ref' in schema:
        reference=schema['$ref']
        assert reference.startswith('#/'), 'External schema dependency'
        schema=document
        for key in reference[2:].split('/'):
            schema=schema[key.replace('~1','/').replace('~0','~')]
    return schema


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--entry',type=Path)
    arguments=parser.parse_args()
    output=ROOT/'artifacts/openapi-acceptance.json'
    output.unlink(missing_ok=True)
    marker='openapi-fixture-secret-never-export'
    entry=arguments.entry or ROOT/'artifacts/dotnet-openapi/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll'
    with api_server(18086,'openapi-api.log',marker,'unused',entry) as base:
        status,document=json_request(base+'/openapi/v1.json')
        assert status==200, f'OpenAPI missing: HTTP {status}'
        assert document['openapi'].startswith('3.')
        (ROOT/'artifacts/openapi-generated-debug.json').write_text(json.dumps(document,indent=2))
        paths=document['paths']
        assert 'templateId' in {row['name'] for row in paths['/api/products']['get']['parameters']}
        assert {'afterId','limit'} <= {row['name'] for row in paths['/api/categories']['get']['parameters']}
        assert '400' in paths['/api/categories']['get']['responses']
        expected=PUBLIC|PRIVATE
        assert set((path,method) for path,row in paths.items() for method in row if method in ('get','post','put','delete','patch'))==expected, f'Unexpected routes: {sorted(paths)}'
        identifiers=[]
        for path,method in expected:
            operation=paths[path][method]
            identifiers.append(operation['operationId'])
            assert '200' in operation['responses']
            if (path,method) in PRIVATE:
                assert operation['security']==[{'Bearer':[]}], f'Missing protection: {path}'
                assert '401' in operation['responses']
            else:
                assert not operation.get('security'), f'Public endpoint incorrectly protected: {path}'
        assert len(set(identifiers))==len(identifiers)
        update_profile=paths['/api/auth/me']['patch']
        request_schema=resolve(document, update_profile['requestBody']['content']['application/json']['schema'])
        assert set(request_schema['properties'])=={'name'}
        assert {'400','409'} <= set(update_profile['responses'])
        for method in ('get','patch'):
            response=paths['/api/auth/me'][method]['responses']['200']
            profile_schema=resolve(document, response['content']['application/json']['schema'])
            assert set(profile_schema['properties'])=={'id','name','email'}
        scheme=document['components']['securitySchemes']['Bearer']
        assert scheme['type']=='http' and scheme['scheme']=='bearer'
        assert 'jwt' not in scheme.get('bearerFormat','').lower()
        assert document.get('servers')==[{'url':'/'}]
        for path,required in [('/api/auth/login',{'email','password'}),('/api/checkout/confirm',{'operationId','lines','acceptanceToken'}),('/api/checkout/quote',{'lines'})]:
            schema=resolve(document,paths[path]['post']['requestBody']['content']['application/json']['schema'])
            assert required <= set(schema['properties'])
        for path,required in [('/api/auth/login',{'accessToken','refreshToken','expiresIn','tokenType'}),('/api/checkout/quote',{'total','tax','untaxed','currency','precision','acceptanceToken','expiresAt'}),('/api/orders',{'items','totalCount'})]:
            schema=resolve(document,paths[path]['post' if path!='/api/orders' else 'get']['responses']['200']['content']['application/json']['schema'])
            assert required <= set(schema['properties']), f'Incomplete response: {path}'
        confirm=paths['/api/checkout/confirm']['post']['responses']
        assert {'202','400','409','422','503'} <= set(confirm)
        assert {'issuedFrom','issuedBefore','reference','state','offset','limit'} <= {row['name'] for row in paths['/api/orders']['get']['parameters']}
        for path,method in PRIVATE:
            url=base+path.replace('{id}','11111111-1111-4111-8111-111111111111' if '/operations/' in path else '1')
            assert json_request(url,{} if method in ('post','patch') else None,method=method.upper())[0]==401, f'Authorization differs from contract: {method} {path}'
        invalid=Request(base+'/api/auth/register',data=json.dumps({'email':'invalid','password':'short'}).encode(),headers={'Content-Type':'application/json'})
        try:
            urlopen(invalid,timeout=10).close()
            raise AssertionError('Invalid account unexpectedly accepted')
        except HTTPError as error:
            assert error.code==400
            problem=json.loads(error.read())
            assert problem.get('status')==400 and 'title' in problem, 'Registration errors differ from Problem Details contract'
        credentials={'email':f'contract-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
        assert json_request(base+'/api/auth/register',credentials)[0]==200
        status,session=json_request(base+'/api/auth/login',credentials)
        assert status==200 and isinstance(session.get('accessToken'),str) and isinstance(session.get('refreshToken'),str)
        assert isinstance(session.get('expiresIn'),int) and session.get('tokenType')=='Bearer'
        status,profile=json_request(base+'/api/auth/me',token=session['accessToken'])
        assert status==200 and isinstance(profile.get('id'),str)
        assert json_request(base+'/api/auth/logout',{},session['accessToken'])[0]==200
        def check_references(value):
            if isinstance(value,dict):
                if '$ref' in value: resolve(document,value)
                for child in value.values(): check_references(child)
            elif isinstance(value,list):
                for child in value: check_references(child)
        check_references(document)
        serialized=json.dumps(document)
        assert marker not in serialized and '127.0.0.1' not in serialized and 'buyers.db' not in serialized
        (ROOT/'docs/openapi.json').write_text(json.dumps(document,ensure_ascii=False,indent=2),encoding='utf-8')
    with api_server(18086,'openapi-production.log',marker,'unused',entry,environment_name='Production') as base:
        assert json_request(base+'/openapi/v1.json')[0]==404, 'OpenAPI must be disabled by default in Production'
    report={'generated_openapi':'PASS','documented_operations':len(expected),'authentication_matches_endpoints':True,
            'request_and_response_shapes':True,'domain_independent_server':True,'technical_secrets_absent':True,'all_local_references_resolve':True,'real_session_response_checked':True,'anonymous_protected_requests_denied':True,'production_document_disabled':True,'registration_errors_match_contract':True}
    output.write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':
    main()
