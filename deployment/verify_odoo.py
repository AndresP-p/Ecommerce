"""Local viability check against real Odoo; creates a clearly labelled test order."""
import json
import subprocess
import uuid
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parent.parent
COMPOSE = ['docker', 'compose', '-f', str(ROOT / 'deployment/compose.yaml')]


def main():
    admin_password = (ROOT / '.local/odoo-admin.txt').read_text().strip()
    bootstrap = '''
import json, datetime
env.ref('base.user_admin').write({'password': ADMIN_PASSWORD})
users = env['res.users'].with_context(no_reset_password=True)
user = users.search([('login', '=', 'ecommerce.integration')], limit=1)
if not user:
    user = users.create({'name': 'Ecommerce integration', 'login': 'ecommerce.integration',
        'group_ids': [(6, 0, [env.ref('sales_team.group_sale_salesman').id, env.ref('stock.group_stock_user').id])]})
user.write({'group_ids': [(4, env.ref('base.group_partner_manager').id)]})
product = env['product.product'].search([('default_code', '=', 'ECOM-VIABILITY')], limit=1)
if not product:
    product = env['product.product'].create({'name': 'Producto de prueba de integracion',
        'default_code': 'ECOM-VIABILITY', 'type': 'service', 'list_price': 12.50})
key = env['res.users.apikeys'].with_user(user).sudo()._generate(
    'rpc', 'Local viability', datetime.datetime.now() + datetime.timedelta(days=1))
env.cr.commit()
print('RESULT:' + json.dumps({'key': key, 'product_id': product.id, 'user_id': user.id}))
'''.replace('ADMIN_PASSWORD', repr(admin_password))
    run = subprocess.run(COMPOSE + ['run', '--rm', '-T', 'odoo', 'odoo', 'shell',
        '--config=/run/secrets/odoo_config', '--no-http', '--log-level=error'],
        input=bootstrap, text=True, capture_output=True, timeout=180)
    if run.returncode:
        # Source supplied over stdin contains a secret; do not print raw diagnostics.
        raise RuntimeError('Odoo bootstrap failed; no integration success recorded.')
    result = next(line[7:] for line in run.stdout.splitlines() if line.startswith('RESULT:'))
    credentials = json.loads(result)
    (ROOT / '.local/odoo-integration.json').write_text(result, encoding='utf-8')
    subprocess.run(COMPOSE + ['up', '-d', 'odoo'], check=True, timeout=90)
    import time
    for attempt in range(30):
        try:
            with urlopen('http://127.0.0.1:18069/web/login', timeout=3) as response:
                if response.status == 200:
                    break
        except OSError:
            time.sleep(1)
    else:
        raise RuntimeError('Odoo did not become ready.')

    def call(model, method, body):
        request = Request(f'http://127.0.0.1:18069/json/2/{model}/{method}',
            data=json.dumps(body).encode(), headers={
                'Content-Type': 'application/json',
                'Authorization': 'bearer ' + credentials['key'],
                'X-Odoo-Database': 'ecommerce_odoo',
            })
        with urlopen(request, timeout=30) as response:
            return json.load(response)

    products = call('product.product', 'search_read', {
        'domain': [['id', '=', credentials['product_id']]], 'fields': ['name', 'list_price']})
    assert len(products) == 1
    partner = call('res.partner', 'create', {'vals_list': [{'name': 'Comprador prueba ' + uuid.uuid4().hex[:8]}]})
    partner_id = partner[0] if isinstance(partner, list) else partner
    order = call('sale.order', 'create', {'vals_list': [{'partner_id': partner_id,
        'order_line': [[0, 0, {'product_id': credentials['product_id'], 'product_uom_qty': 1}]]}]})
    order_id = order[0] if isinstance(order, list) else order
    call('sale.order', 'action_confirm', {'ids': [order_id]})
    rows = call('sale.order', 'read', {'ids': [order_id], 'fields': ['name', 'state', 'amount_total']})
    assert len(rows) == 1 and rows[0]['state'] == 'sale'
    report = {'scope': 'Odoo JSON-2 real; service product; NOT stock/concurrency or mobile/API validation',
              'product_id': credentials['product_id'], 'order': rows[0]}
    artifacts = ROOT / 'artifacts'
    artifacts.mkdir(exist_ok=True)
    (artifacts / 'odoo-viability.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    print(json.dumps(report, ensure_ascii=True))


if __name__ == '__main__':
    main()
