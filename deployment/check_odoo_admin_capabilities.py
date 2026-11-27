"""Read-only inventory of installed administrative modules; no business data."""
import json
from api_test_server import ROOT
from odoo_test_fixture import fixture_shell


def main():
    output = fixture_shell('''
import json
modules = env['ir.module.module'].search_read(
    [('name', 'in', ['sale_management', 'sale_stock', 'stock', 'purchase',
                     'purchase_stock', 'account', 'contacts', 'account_reports', 'website_sale'])],
    ['name', 'state'])
models = ['product.template', 'res.partner', 'purchase.order', 'purchase.report',
          'sale.report', 'stock.quant', 'account.move', 'product.ribbon', 'product.public.category']
capabilities = {
    'modules': {row['name']: row['state'] for row in modules},
    'models_available': {name: name in env.registry for name in models},
    'product_image_field': 'image_1920' in env['product.template']._fields,
    'sale_report_action': bool(env.ref('sale.action_order_report_all', raise_if_not_found=False)),
    'scope': 'installed capabilities only; no UI acceptance or fiscal readiness'
}
print('CAPABILITIES:' + json.dumps(capabilities))
env.cr.rollback()
''')
    line = next(value for value in output.splitlines() if value.startswith('CAPABILITIES:'))
    capabilities = json.loads(line.removeprefix('CAPABILITIES:'))
    target = ROOT / 'artifacts/odoo-admin-capabilities.json'
    target.write_text(json.dumps(capabilities, indent=2), encoding='utf-8')
    print(json.dumps(capabilities, indent=2))


if __name__ == '__main__':
    main()
