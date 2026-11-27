"""Explicit administrative setup/cleanup for labelled local acceptance fixtures."""
import subprocess
from api_test_server import ROOT


def fixture_shell(code):
    result = subprocess.run(['docker','compose','-f','deployment/compose.yaml','exec','-T','odoo',
        'odoo','shell','--config=/run/secrets/odoo_config','--no-http',
        '--addons-path=/usr/lib/python3/dist-packages/odoo/addons,/mnt/extra-addons'],
        input=code,text=True,capture_output=True,cwd=ROOT,timeout=90)
    if result.returncode:
        raise RuntimeError('Administrative test fixture failed; no integration permissions were expanded.')
    return result.stdout
