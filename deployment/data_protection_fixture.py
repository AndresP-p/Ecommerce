"""Private, disposable certificates for manual API acceptance; never a production issuer."""
import os
import secrets
import subprocess
from pathlib import Path


def prepare_protection_state(directory):
    directory=Path(directory).resolve()
    directory.mkdir(parents=True,exist_ok=True)
    certificate=directory/'test-key-encryption.pfx'
    password=directory/'test-key-password'
    if certificate.exists()!=password.exists():
        raise RuntimeError('Incomplete private certificate fixture; refusing to replace material')
    if not certificate.exists():
        password.write_text(secrets.token_urlsafe(32),encoding='utf-8')
        replace_test_certificate(directory)
    if os.name!='nt':
        os.chmod(certificate,0o600)
        os.chmod(password,0o600)
    return {
        'DataProtection__KeyDirectory':str(directory/'keys'),
        'DataProtection__CertificatePath':str(certificate),
        'DataProtection__CertificatePasswordFile':str(password),
    }


def replace_test_certificate(directory):
    """Explicit negative-test action; the caller must own the disposable directory."""
    directory=Path(directory).resolve()
    certificate=directory/'test-key-encryption.pfx'
    password=directory/'test-key-password'
    if os.name=='nt':
        script=Path(__file__).with_name('Create-TestKeyCertificate.ps1')
        result=subprocess.run(['pwsh','-NoProfile','-NonInteractive','-File',str(script),
            '-OutputPath',str(certificate),'-PasswordFile',str(password)],
            capture_output=True,text=True,timeout=30,creationflags=subprocess.CREATE_NO_WINDOW)
        if result.returncode:
            raise RuntimeError('Temporary test certificate creation failed; no secret output was displayed')
    else:
        os.chmod(password,0o600)
        private=directory/'test-private.pem'
        public=directory/'test-certificate.pem'
        try:
            subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-sha256','-days','1',
                '-subj','/CN=ECommerce test key encryption','-keyout',str(private),'-out',str(public),
                '-passout','file:'+str(password)],check=True,capture_output=True,timeout=30)
            subprocess.run(['openssl','pkcs12','-export','-inkey',str(private),'-in',str(public),
                '-out',str(certificate),'-passin','file:'+str(password),'-passout','file:'+str(password)],
                check=True,capture_output=True,timeout=30)
        finally:
            private.unlink(missing_ok=True)
            public.unlink(missing_ok=True)
    if os.name!='nt': os.chmod(certificate,0o600)
