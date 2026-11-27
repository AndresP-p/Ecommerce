"""Explicit live acceptance: two HTTP buyers compete for one tracked unit.

Creates labelled Odoo fixtures. Does not decrement physical stock or send email.
"""
import concurrent.futures
import json
import urllib.error
import urllib.request
from pathlib import Path
from uuid import uuid4
from odoo_test_fixture import fixture_shell

ROOT = Path(__file__).resolve().parent.parent


def main():
    credentials = json.loads((ROOT / '.local/odoo-integration.json').read_text())
    fixture = '''
import json
from uuid import uuid4
tag = str(uuid4())
warehouse = env['stock.warehouse'].search([('company_id','=',env.company.id)],limit=1)
assert warehouse.out_type_id.reservation_method == 'at_confirm'
product = env['product.product'].create({'name':'Concurrency test '+tag,'type':'consu','is_storable':True,'list_price':10})
env['stock.quant']._update_available_quantity(product,warehouse.lot_stock_id,1)
repeat_product = env['product.product'].create({'name':'Concurrent retry test '+tag,'type':'consu','is_storable':True,'list_price':10})
env['stock.quant']._update_available_quantity(repeat_product,warehouse.lot_stock_id,1)
buyers = env['res.partner'].create([{'name':'Concurrency buyer '+str(i),'ref':'mobile-buyer:'+str(uuid4())} for i in range(2)])
env.cr.commit()
print('FIXTURE:'+json.dumps({'product':product.id,'repeat_product':repeat_product.id,'buyers':buyers.ids}))
'''
    setup = fixture_shell(fixture)
    data = json.loads(next(line[8:] for line in setup.splitlines() if line.startswith('FIXTURE:')))
    try:
        verify_concurrency(credentials, data)
    finally:
        product_ids = [int(data['product']), int(data['repeat_product'])]
        fixture_shell(
            f"env['product.product'].browse({product_ids!r}).product_tmpl_id.action_archive()\n"
            "env.cr.commit()"
        )


def verify_concurrency(credentials, data):
    def rpc(model, method, body):
        request = urllib.request.Request(
            f'http://127.0.0.1:18069/json/2/{model}/{method}',
            data=json.dumps(body).encode(),
            headers={'Authorization': 'bearer '+credentials['key'],
                     'X-Odoo-Database': 'ecommerce_odoo', 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request, timeout=45) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            # Provider errors are deliberately not printed (may contain internal details).
            return error.code, None

    operations = [str(uuid4()), str(uuid4())]
    bodies = [{'partner_id': buyer, 'operation_key': key,
               'lines': [{'product_id': data['product'], 'quantity': 1}]}
              for buyer, key in zip(data['buyers'], operations)]
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(lambda body: rpc('sale.order', 'mobile_checkout', body), bodies))
    successful = [i for i, (status, body) in enumerate(results)
                  if status == 200 and body.get('status') == 'confirmed']
    assert len(successful) == 1, 'Exactly one buyer must reserve the last unit.'
    winner = successful[0]
    status, repeated = rpc('sale.order', 'mobile_checkout', bodies[winner])
    assert status == 200 and repeated['id'] == results[winner][1]['id'], 'Retry duplicated an order.'
    status, unavailable = rpc('sale.order', 'mobile_checkout', bodies[1-winner])
    assert status == 200 and unavailable == {'status': 'rejected'}, 'Shortage must be an explicit rejection.'
    status, products = rpc('product.product', 'search_read', {
        'domain': [['id', '=', data['product']]], 'fields': ['qty_available', 'free_qty'], 'limit': 1})
    assert status == 200 and products[0]['qty_available'] == 1 and products[0]['free_qty'] == 0
    status, orders = rpc('sale.order', 'search_read', {
        'domain': [['mobile_operation_key', 'in', operations]], 'fields': ['id', 'state'], 'limit': 3})
    assert status == 200 and len(orders) == 1 and orders[0]['state'] == 'sale', 'Partial order remained.'
    same_key = str(uuid4())
    same_body = {'partner_id': data['buyers'][0], 'operation_key': same_key,
                 'lines': [{'product_id': data['repeat_product'], 'quantity': 1}]}
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        same_results = list(pool.map(lambda _: rpc('sale.order', 'mobile_checkout', same_body), range(2)))
    status, resolved = rpc('sale.order', 'mobile_checkout', same_body)
    assert status == 200 and resolved['status'] == 'confirmed'
    for http_status, outcome in same_results:
        if http_status == 200 and outcome.get('status') == 'confirmed':
            assert outcome['id'] == resolved['id']
    status, same_orders = rpc('sale.order', 'search_read', {
        'domain': [['mobile_operation_key', '=', same_key]], 'fields': ['id', 'state'], 'limit': 3})
    assert status == 200 and len(same_orders) == 1 and same_orders[0]['id'] == resolved['id']
    status, same_stock = rpc('product.product', 'search_read', {
        'domain': [['id', '=', data['repeat_product']]], 'fields': ['qty_available', 'free_qty'], 'limit': 1})
    assert status == 200 and same_stock[0]['qty_available'] == 1 and same_stock[0]['free_qty'] == 0
    report = {'confirmed_orders': len(orders), 'physical_stock': 1, 'free_stock': 0,
              'same_key_concurrent_orders': len(same_orders),
              'outcomes': [item[1].get('status') if item[1] else 'transport_error' for item in results],
              'same_order_on_retry': True, 'http_statuses': [item[0] for item in results]}
    (ROOT / 'artifacts').mkdir(exist_ok=True)
    (ROOT / 'artifacts/stock-concurrency.json').write_text(json.dumps(report, indent=2))
    print('Concurrency acceptance passed: one reservation, no partial order, stable retry.')


if __name__ == '__main__':
    main()
