"""Run the native assortment flow with a temporary model in local Odoo."""
import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.error import URLError
from uuid import uuid4

from api_test_server import ROOT, api_server, json_request
from assortment_fixture import create_assortment
from odoo_test_fixture import fixture_shell


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--device', required=True)
    parser.add_argument('--entry', required=True, type=Path)
    args = parser.parse_args()
    try:
        subprocess.run(['adb', '-s', args.device, 'shell', 'true'],
                       check=True, capture_output=True, timeout=10)
    except (subprocess.SubprocessError, FileNotFoundError):
        parser.error(f'Android device {args.device} is unavailable in ADB.')
    if not args.device.startswith('emulator-'):
        routes = subprocess.check_output(
            ['adb', '-s', args.device, 'reverse', '--list'], text=True, timeout=10,
        )
        if not any(line.split()[-2:] == ['tcp:18164', 'tcp:18164'] for line in routes.splitlines()):
            parser.error(f'Configure adb -s {args.device} reverse tcp:18164 tcp:18164 first.')
    credentials = json.loads((ROOT / '.local/odoo-integration.json').read_text(encoding='utf-8'))
    prefix = '/assortment-' + uuid4().hex
    with api_server(18164, 'android-assortment-api.log', credentials['key'], 'ecommerce_odoo',
                    args.entry.resolve(), extra_environment={'Hosting__PathBase': prefix}) as base:
        try:
            status, state = json_request(base + prefix + '/health/ready')
        except (URLError, TimeoutError):
            parser.error('Cannot reach the isolated assortment API.')
        if status != 200 or state != {'status': 'ready'}:
            parser.error('The isolated assortment API could not reach Odoo.')
        fixture = create_assortment()
        try:
            with tempfile.TemporaryDirectory(prefix='android-assortment-') as directory:
                path = Path(directory) / 'fixture.json'
                path.write_text(json.dumps({**fixture, 'path_base': prefix}), encoding='utf-8')
                subprocess.run([
                    sys.executable, 'deployment/run_android_integration.py',
                    '--flow', 'assortment', '--device', args.device, '--assortment-fixture', str(path),
                ], cwd=ROOT, check=True)
        finally:
            fixture_shell(f"env['product.template'].browse({fixture['template']}).action_archive()\nenv.cr.commit()")


if __name__ == '__main__':
    main()
