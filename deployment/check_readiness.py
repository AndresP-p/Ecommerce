"""Verify readiness against real SQLite and Odoo without creating records."""
import argparse
import json
from pathlib import Path

from api_test_server import ROOT, api_server, json_request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', required=True, type=Path)
    entry = parser.parse_args().entry.resolve()
    key = json.loads((ROOT / '.local/odoo-integration.json').read_text())['key']
    scenarios = (('healthy', key, True, 200), ('odoo-rejected', 'invalid-readiness-key', True, 503),
                 ('sqlite-unmigrated', key, False, 503))
    for scenario, credentials, initialize, expected in scenarios:
        with api_server(18163, f'readiness-{scenario}.log', credentials, 'ecommerce_odoo', entry,
                        extra_environment={'Hosting__PathBase': '/tienda',
                                           'Identity__Initialize': str(initialize).lower()}) as base:
            assert json_request(base + '/tienda/health/live') == (200, {'status': 'alive'})
            assert json_request(base + '/tienda/health/ready')[0] == expected
            assert json_request(base + '/health/ready')[0] == 404
    print('PASS: prefixed readiness checks Odoo and SQLite migrations independently of liveness.')


if __name__ == '__main__':
    main()
