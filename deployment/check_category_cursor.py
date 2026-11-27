"""Read-only category cursor acceptance against real Kestrel and Odoo ORM."""
import argparse
import json
from pathlib import Path
from api_test_server import ROOT, api_server, json_request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path,
                        default=ROOT/'artifacts/dotnet-categories/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll')
    args = parser.parse_args()
    credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
    status, native_ids = json_request('http://127.0.0.1:18069/json/2/product.category/search',
        {'domain': [], 'order': 'id asc'}, credentials['key'], 'ecommerce_odoo')
    assert status == 200 and isinstance(native_ids, list)
    with api_server(18085, 'category-cursor-api.log', credentials['key'], 'ecommerce_odoo',
                    entry=args.entry.resolve()) as base:
        actual = []
        cursor = None
        while True:
            query = '/api/categories?limit=2'+('' if cursor is None else '&afterId='+str(cursor))
            status, page = json_request(base+query)
            assert status == 200 and len(page) <= 2
            for row in page:
                assert row['id'] > (cursor or 0) and row['name'].strip()
                cursor = row['id']
                actual.append(cursor)
            if len(page) < 2:
                break
        assert actual == native_ids, (actual, native_ids)
        for query in ('limit=0','limit=101','afterId=0','afterId=-1','afterId=abc'):
            assert json_request(base+'/api/categories?'+query)[0] == 400
        assert json_request(base+'/api/categories?afterId=2147483647')[1] == []
    print('PASS: complete category traversal matches native ORM IDs; bounded pages, strict cursor and invalid inputs verified. No ERP records created.')


if __name__ == '__main__':
    main()
