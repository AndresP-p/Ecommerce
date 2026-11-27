"""Real public checkout acceptance using a labelled two-variant stock fixture."""
import argparse
import json
import secrets
from pathlib import Path
from urllib.parse import urlencode
from uuid import uuid4
from api_test_server import ROOT, api_server, json_request
from odoo_test_fixture import fixture_shell
from assortment_fixture import create_assortment


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path,
                        default=ROOT/'backend/src/ECommerce.WebApi/bin/Debug/net10.0/ECommerce.WebApi.dll')
    args = parser.parse_args()
    credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
    fixture = create_assortment()
    product, alternate = fixture['variants']
    owners = []
    checks = []
    try:
        with api_server(18088,'checkout-api.log',credentials['key'],'ecommerce_odoo',args.entry.resolve()) as address:
            def account():
                user = {'email':f'checkout-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
                assert json_request(address+'/api/auth/register',user)[0] == 200
                status, session = json_request(address+'/api/auth/login',user)
                assert status == 200
                token = session['accessToken']
                status, profile = json_request(address+'/api/auth/me',token=token)
                assert status == 200
                owners.append(profile['id'])
                return token
            token = account()
            lines = [{'productId': product, 'quantity': 5}, {'productId': alternate, 'quantity': 7}]
            status, quote = json_request(address+'/api/checkout/quote',{'lines':lines},token)
            assert status == 200
            operation = str(uuid4())
            request = {'operationId':operation,'lines':lines,'acceptanceToken':quote['acceptanceToken']}
            assert json_request(address+'/api/checkout/confirm',request)[0] in (401,403)
            assert json_request(address+'/api/checkout/confirm',dict(request,acceptanceToken='tampered'),token)[0] == 409
            status, order = json_request(address+'/api/checkout/confirm',request,token)
            assert status == 200 and order['state'] == 'sale', 'Real Odoo confirmation failed'
            status, repeated = json_request(address+'/api/checkout/confirm',request,token)
            assert status == 200 and repeated['id'] == order['id']
            checks.extend(['authenticated_confirmation','invalid_acceptance_denied','same_key_same_order'])
            status, resumed = json_request(address+'/api/checkout/operations/'+operation+'/retry',{},token)
            assert status == 200 and resumed['id'] == order['id']
            assert json_request(address+'/api/checkout/operations/'+str(uuid4())+'/retry',{},token)[0] == 404
            checks.append('persisted_acceptance_retry_without_quote_token')
            status, outcome = json_request(address+'/api/checkout/operations/'+operation,token=token)
            assert status == 200 and outcome['state'] == 'Confirmed' and outcome['order']['id'] == order['id']
            foreign = account()
            assert json_request(address+'/api/checkout/operations/'+operation,token=foreign)[0] == 404
            assert json_request(address+'/api/checkout/operations/'+operation+'/retry',{},foreign)[0] == 404
            assert json_request(address+'/api/checkout/confirm',request,foreign)[0] == 409
            checks.extend(['token_free_outcome_recovery','foreign_account_denied'])
            changed_lines = [{'productId':product,'quantity':2}]
            status, other_quote = json_request(address+'/api/checkout/quote',{'lines':changed_lines},token)
            assert status == 200
            assert json_request(address+'/api/checkout/confirm',dict(request,lines=changed_lines,
                acceptanceToken=other_quote['acceptanceToken']),token)[0] == 409
            fixture_shell(f"env['product.product'].browse({product}).list_price=25\nenv.cr.commit()\n")
            price_operation = str(uuid4())
            assert json_request(address+'/api/checkout/confirm',dict(request,operationId=price_operation),token)[0] == 409
            status, rejected = json_request(address+'/api/checkout/operations/'+price_operation,token=token)
            assert status == 200 and rejected['state'] == 'Rejected' and rejected['order'] is None
            status, history = json_request(address+'/api/orders?offset=0&limit=20',token=token)
            assert status == 200 and history['totalCount'] == 1
            assert [row['id'] for row in history['items']] == [order['id']]
            detail_url = address+f"/api/orders/{order['id']}"
            status, detail = json_request(detail_url,token=token)
            assert status == 200 and detail['header']['id'] == order['id']
            assert {row['productId']: (row['quantity'], row['unitPrice']) for row in detail['lines']} == {
                product: (5, 12.5), alternate: (7, 15),
            }
            filtered = address+'/api/orders?'+urlencode({'reference': order['reference']})
            assert json_request(filtered,token=token) == (200, history)
            assert json_request(filtered,token=foreign) == (200, {'items': [], 'totalCount': 0})
            assert json_request(detail_url,token=foreign)[0] == 404
            assert json_request(detail_url)[0] == 401
            checks.extend(['own_order_history_and_detail', 'filtered_foreign_history_empty', 'foreign_order_detail_denied'])
            # Verify authoritative native order count without relying on history response shape.
            status, rows = json_request('http://127.0.0.1:18069/json/2/sale.order/search_read',{
                'domain':[['client_order_ref','=like','mobile:'+owners[0]+':%']],
                'fields':['id','amount_total'],'limit':10},credentials['key'],'ecommerce_odoo')
            assert status == 200 and len(rows) == 1 and rows[0]['id'] == order['id']
            assert round(rows[0]['amount_total']-quote['total'],quote['precision']) == 0
            status, stock = json_request('http://127.0.0.1:18069/json/2/product.product/search_read', {
                'domain': [['id', 'in', [product, alternate]]],
                'fields': ['qty_available', 'free_qty'],
            }, credentials['key'], 'ecommerce_odoo')
            assert status == 200 and {row['id']: (row['qty_available'], row['free_qty']) for row in stock} == {
                product: (6, 1), alternate: (8, 1),
            }
            checks.extend(['twelve_units_across_two_variants', 'variant_price_preserved', 'stock_reserved_per_variant'])
            checks.extend(['changed_cart_conflicts','changed_price_rolls_back','one_native_order','accepted_native_total'])
    finally:
        order_cleanup = (
            f"env['sale.order'].search([('client_order_ref','=like',{('mobile:'+owners[0]+':%')!r})]).action_cancel()\n"
            if owners else ''
        )
        fixture_shell(order_cleanup +
            f"env['product.template'].browse({fixture['template']}).action_archive()\nenv.cr.commit()\n")
    report = {'real_public_checkout':'PASS','checks':checks,'fixture_orders_cancelled':True,
        'fixture_product_archived':True,'android_checkout_complete':False}
    (ROOT/'artifacts/checkout-api-acceptance.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__ == '__main__':
    main()
