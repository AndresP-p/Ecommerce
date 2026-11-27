"""Manual black-box search acceptance against .NET and native Odoo ORM."""
import argparse
import json
from pathlib import Path
from urllib.parse import urlencode
from uuid import uuid4

from api_test_server import ROOT, api_server, json_request
from odoo_test_fixture import fixture_shell


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path,
                        default=ROOT/'artifacts/dotnet-openapi/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll')
    args = parser.parse_args()
    marker = 'TEST-SEARCH-' + uuid4().hex
    fixture = None
    try:
        output = fixture_shell(f"""
import json
category = env['product.category'].create({{'name': {marker!r}}})
products = env['product.product'].create([
    {{'name': 'Café 50%_A', 'default_code': {marker!r} + '-ONE', 'type':'service', 'categ_id':category.id}},
    {{'name': 'Café 50XXA', 'default_code': {marker!r} + '-TWO', 'type':'service', 'categ_id':category.id}},
    {{'name': 'Café 50%_A oculto', 'default_code': {marker!r} + '-HIDDEN', 'type':'service', 'categ_id':category.id, 'sale_ok':False}},
])
env.cr.commit()
print('SEARCH_FIXTURE:' + json.dumps({{'category':category.id,'ids':products.ids}}))
""")
        fixture = json.loads(next(x[15:] for x in output.splitlines() if x.startswith('SEARCH_FIXTURE:')))
        secret = json.loads((ROOT / '.local/odoo-integration.json').read_text())
        with api_server(18085, 'catalog-search-api.log', secret['key'], 'ecommerce_odoo',
                        entry=args.entry.resolve()) as base:
            def search(text, category=fixture['category']):
                return json_request(base+'/api/products?'+urlencode({'search':text,'categoryId':category}))
            status, rows = search('  café 50%_a  ')
            assert status == 200 and [x['id'] for x in rows] == [fixture['ids'][0]], (status, rows)
            status, rows = search(marker.lower()+'-two')
            assert status == 200 and [x['id'] for x in rows] == [fixture['ids'][1]]
            status, rows = search(marker, 2147483647)
            assert status == 200 and rows == []
            for query in ('x'*121, 'Café\n', '\x00'):
                assert search(query)[0] == 400
            status, rows = search('   ')
            assert status == 200 and {x['id'] for x in rows} == set(fixture['ids'][:2])
            assert search('not-found-'+marker)[1] == []
            for cursor,expected in ((fixture['ids'][0],[fixture['ids'][1]]),(fixture['ids'][1],[])):
                status,rows=json_request(base+'/api/products?'+urlencode({'search':marker,'categoryId':fixture['category'],'afterId':cursor,'limit':21}))
                assert status==200 and [x['id'] for x in rows]==expected
            for query in ({'afterId':0},{'afterId':-1},{'afterId':fixture['ids'][0],'offset':20}):
                assert json_request(base+'/api/products?'+urlencode(query))[0]==400
        print('PASS: native name/code search, Unicode/case, literal wildcards, category, sale visibility, empty query and invalid input.')
    finally:
        if fixture:
            fixture_shell(f"""
products = env['product.product'].with_context(active_test=False).browse({fixture['ids']!r}).exists()
if any(not (p.default_code or '').startswith({marker!r}) for p in products):
    raise RuntimeError('Fixture ownership changed; cleanup refused')
products.unlink()
category = env['product.category'].browse({fixture['category']}).exists()
if category and category.name == {marker!r}:
    category.unlink()
env.cr.commit()
""")


if __name__ == '__main__':
    main()
