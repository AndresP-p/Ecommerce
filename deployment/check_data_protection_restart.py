"""Real-process session recovery using encrypted, persistent test key material."""
import argparse
import hashlib
import json
import secrets
import os
import subprocess
import tempfile
from pathlib import Path
from uuid import uuid4
from xml.etree import ElementTree
from api_test_server import ROOT, api_server, json_request
from data_protection_fixture import replace_test_certificate, prepare_protection_state


def key_fingerprint(state):
    files=sorted((Path(state)/'keys').glob('key-*.xml'))
    assert files, 'The configured persistent key directory was not used'
    assert not list((Path(state)/'keys').glob('.write-check-*')), 'A startup write probe was left behind'
    for file in files:
        root=ElementTree.parse(file).getroot()
        names={node.tag.split('}')[-1] for node in root.iter()}
        assert 'encryptedSecret' in names and 'masterKey' not in names
    return {file.name:hashlib.sha256(file.read_bytes()).hexdigest() for file in files}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path,
                        default=ROOT/'artifacts/dotnet-keys/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll')
    entry = parser.parse_args().entry.resolve()
    output=ROOT/'artifacts/data-protection-restart.json'
    output.unlink(missing_ok=True)
    processes=[]
    with tempfile.TemporaryDirectory(prefix='ecommerce-restart-keys-') as state:
        with api_server(18084,'keys-first-process.log',entry=entry,state_directory=state,process_started=processes.append) as base:
            user={'email':f'keys-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
            assert json_request(base+'/api/auth/register',user)[0]==200
            status,session=json_request(base+'/api/auth/login',user)
            assert status==200
            assert json_request(base+'/api/auth/me',token=session['accessToken'])[0]==200
            first=key_fingerprint(state)
        with api_server(18082,'keys-second-process.log',entry=entry,environment_name='Production',state_directory=state,process_started=processes.append) as base:
            assert json_request(base+'/api/auth/me',token=session['accessToken'])[0]==200
            status,renewed=json_request(base+'/api/auth/refresh',{'refreshToken':session['refreshToken']})
            assert status==200
            assert json_request(base+'/api/auth/me',token=renewed['accessToken'])[0]==200
            assert key_fingerprint(state)==first, 'The key ring was unexpectedly regenerated'
            assert json_request(base+'/api/auth/logout',{},renewed['accessToken'])[0]==200
            assert json_request(base+'/api/auth/me',token=session['accessToken'])[0] in (401,403)
            assert json_request(base+'/api/auth/refresh',{'refreshToken':renewed['refreshToken']})[0]==401
            status,rotation_session=json_request(base+'/api/auth/login',user)
            assert status==200
        previous=Path(state)/'previous-test-encryption.pfx'
        previous.write_bytes((Path(state)/'test-key-encryption.pfx').read_bytes())
        if os.name!='nt': os.chmod(previous,0o600)
        replace_test_certificate(state)
        rejected=False
        try:
            with api_server(18082,'keys-wrong-certificate.log',entry=entry,environment_name='Production',state_directory=state):
                pass
        except RuntimeError as error:
            if 'exited during startup' not in str(error): raise
            rejected=True
        assert rejected, 'A different certificate silently replaced the existing key ring'
        assert key_fingerprint(state)==first, 'A certificate mismatch created replacement master keys'
        old_certificate={
            'DataProtection__PreviousCertificates__0__CertificatePath':str(previous),
            'DataProtection__PreviousCertificates__0__CertificatePasswordFile':str(Path(state)/'test-key-password'),
        }
        maintenance=os.environ.copy()
        maintenance.update(prepare_protection_state(state))
        maintenance.update(old_certificate)
        maintenance.update({'ASPNETCORE_ENVIRONMENT':'Production','ASPNETCORE_URLS':'http://127.0.0.1:18082',
            'Odoo__BaseUrl':'https://odoo.example.invalid/','Odoo__Database':'unused','Odoo__ApiKey':'unused',
            'Identity__ConnectionString':'Data Source='+str(Path(state)/'buyers.db')})
        try:
            result=subprocess.run(['dotnet',str(entry),'--DataProtection:RotateKeyOnce=true'],env=maintenance,cwd=ROOT,
                capture_output=True,text=True,timeout=30)
        except subprocess.TimeoutExpired:
            raise RuntimeError('Manual key rotation did not terminate; the owned maintenance process was stopped') from None
        assert result.returncode==0, 'Manual key rotation failed'
        rotated=key_fingerprint(state)
        assert len(rotated)==len(first)+1 and all(rotated.get(name)==value for name,value in first.items())
        with api_server(18082,'keys-rotation-process.log',entry=entry,environment_name='Production',state_directory=state,
                        extra_environment=old_certificate) as base:
            assert json_request(base+'/api/auth/me',token=rotation_session['accessToken'])[0]==200
            assert json_request(base+'/api/auth/refresh',{'refreshToken':rotation_session['refreshToken']})[0]==200
            status,session_after_rotation=json_request(base+'/api/auth/login',user)
            assert status==200
            assert json_request(base+'/api/auth/me',token=session_after_rotation['accessToken'])[0]==200
            assert key_fingerprint(state)==rotated
    assert len(processes)==2 and processes[0]!=processes[1]
    report={'persistent_data_protection':'PASS','different_server_processes':True,'changed_listener_and_environment':True,
            'encrypted_key_files':True,'key_ring_not_regenerated':True,'old_access_and_refresh_survived_restart':True,
            'global_logout_still_revokes':True,'wrong_certificate_rejected_without_regeneration':True,'manual_rotation_exits_and_preserves_old_keys':True,'existing_session_survives_certificate_rotation':True,'production_tls_or_proxy_checked':False}
    output.write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':
    main()
