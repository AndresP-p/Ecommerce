"""Manual real Odoo/API acceptance; creates and removes only labelled fixtures."""
import argparse
import json
from pathlib import Path
from uuid import uuid4
from urllib.request import urlopen

from api_test_server import ROOT, api_server, json_request
from odoo_test_fixture import fixture_shell


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path, required=True)
    args = parser.parse_args()
    label = 'ACCEPTANCE-VARIANT-' + uuid4().hex
    try:
        output = fixture_shell(f'''
import json
attribute = env['product.attribute'].create({{'name': '{label}', 'create_variant': 'always'}})
values = env['product.attribute.value'].create([{{'name': name, 'attribute_id': attribute.id}} for name in ['Base', 'Extra']])
template = env['product.template'].create({{'name': '{label}', 'type': 'service', 'sale_ok': True, 'list_price': 58,
    'attribute_line_ids': [(0, 0, {{'attribute_id': attribute.id, 'value_ids': [(6, 0, values.ids)]}})]}})
extra = template.attribute_line_ids.product_template_value_ids.filtered(lambda value: value.name == 'Extra')
extra.write({{'price_extra': 7.5}})
variants = template.product_variant_ids.sorted('lst_price')
assert len(variants) == 2
assert variants[0].lst_price == 58 and variants[1].lst_price == 65.5
plain = env['product.product'].create({{'name': '{label}-plain', 'type': 'service', 'sale_ok': True, 'list_price': 58}})
print('VARIANTS:' + json.dumps([{{'id': variant.id, 'price': variant.lst_price, 'template': variant.product_tmpl_id.id, 'attributes': variant.mobile_variant_attributes or []}} for variant in variants | plain]))
env.cr.commit()
''')
        variants = json.loads(next(line[9:] for line in output.splitlines() if line.startswith('VARIANTS:')))
        credentials = json.loads((ROOT / '.local/odoo-integration.json').read_text())
        with api_server(18151, 'catalog-variant-price-api.log', credentials['key'], 'ecommerce_odoo', entry=args.entry) as base:
            template_id = variants[0]['template']
            with urlopen(base + f'/api/products?templateId={template_id}', timeout=25) as response:
                filtered = json.load(response)
            assert {product['id'] for product in filtered} == {
                variant['id'] for variant in variants if variant['template'] == template_id
            }, 'The model query returned unrelated variants or omitted siblings'
            first, second = sorted(product['id'] for product in filtered)
            status, remaining = json_request(base + f'/api/products?templateId={template_id}&afterId={first}&limit=1')
            assert status == 200 and [product['id'] for product in remaining] == [second]
            assert json_request(base + '/api/products?templateId=0')[0] == 400
            for variant in variants:
                with urlopen(base + f"/api/products/{variant['id']}", timeout=25) as response:
                    product = json.load(response)
                assert product['id'] == variant['id']
                assert product['templateId'] == variant['template'], 'Variant lost its parent model identity'
                assert product['attributes'] == variant['attributes']
                if variant['attributes']:
                    assert len(product['attributes']) == 1
                    assert product['attributes'][0]['value'] in ('Base', 'Extra')
                else:
                    assert product['attributes'] == []
                assert product['indicativePrice'] == variant['price'], 'API excluded the variant attribute surcharge'
                assert product['isNew'] is False, 'Unpublished fixtures must not claim to be new'
            fixture_shell(f"from odoo import fields\nt = env['product.template'].browse({template_id})\nt.write({{'mobile_published_at': fields.Datetime.now(), 'mobile_new_days': 30}})\nenv.cr.commit()")
            with urlopen(base + f"/api/products/{variants[0]['id']}", timeout=25) as response:
                assert json.load(response)['isNew'] is True
            fixture_shell(f"from datetime import timedelta\nfrom odoo import fields\nt = env['product.template'].browse({template_id})\nt.write({{'mobile_published_at': fields.Datetime.now() - timedelta(days=31)}})\nt.write({{'description_sale': 'Updated description must not renew publication'}})\nenv.cr.commit()")
            with urlopen(base + f"/api/products/{variants[0]['id']}", timeout=25) as response:
                assert json.load(response)['isNew'] is False
        (ROOT / 'artifacts/catalog-variant-price-acceptance.json').write_text(json.dumps({
            'real_odoo': True, 'own_api': True, 'base_price': 58,
            'attribute_extra': 7.5, 'variant_price': 65.5,
            'variants_share_real_template_id': True,
            'native_variant_attributes_preserved': True,
            'plain_product_empty_attributes_supported': True,
            'publication_badge_real_api': True,
            'expired_publication_not_renewed_by_edit': True,
            'final_checkout_price_verified': False,
        }, indent=2))
        print('PASS: own API exposes real Odoo variant prices including the attribute surcharge.')
    finally:
        fixture_shell(f"env['product.template'].search([('name', 'in', ['{label}', '{label}-plain'])]).unlink()\nenv['product.attribute'].search([('name', '=', '{label}')]).unlink()\nenv.cr.commit()")


if __name__ == '__main__':
    main()
