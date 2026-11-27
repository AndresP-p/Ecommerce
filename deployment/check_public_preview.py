"""Public-preview boundary checks against a real isolated Kestrel process."""
from api_test_server import ROOT, api_server, json_request
import argparse
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path)
    arguments = parser.parse_args()
    entry = arguments.entry or ROOT/'artifacts/dotnet-public-preview/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll'
    with api_server(18087, 'public-preview-api.log', entry=entry,
                    extra_environment={'Hosting__PublicPreview':'true'}) as base:
        assert json_request(base+'/health/live')[0] == 200
        assert json_request(base+'/openapi/v1.json')[0] == 404
        assert json_request(base+'/api/orders')[0] == 401
        assert json_request(base+'/json/2/res.users/search_read')[0] == 404
        assert json_request(base+'/.local/odoo-integration.json')[0] == 404
        print('PASS: public preview hides API schema, denies anonymous orders, and exposes no ERP or local credential routes.')


if __name__ == '__main__':
    main()
