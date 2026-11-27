"""Explicit real test data for the local Android acceptance run; no credentials printed."""
import json
import secrets
from uuid import uuid4
from api_test_server import ROOT, json_request


def main():
    target = ROOT/'.local/android-acceptance.json'
    if target.exists():
        print('Existing Android acceptance account preserved.')
        return
    api = 'http://127.0.0.1:18083/api'
    account = {'email':'android-'+uuid4().hex+'@example.com', 'password':'Android!'+secrets.token_hex(12)+'A9'}
    assert json_request(api+'/auth/register',account)[0] == 200
    status, session = json_request(api+'/auth/login',account)
    assert status == 200
    status, profile = json_request(api+'/auth/me',token=session['accessToken'])
    assert status == 200
    credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
    def rpc(model,method,body):
        status, payload = json_request(f'http://127.0.0.1:18069/json/2/{model}/{method}',body,credentials['key'],'ecommerce_odoo')
        assert status == 200, 'Odoo acceptance fixture failed.'
        return payload
    partner = rpc('res.partner','create',{'vals_list':[{'name':'Android acceptance buyer','ref':'mobile-buyer:'+profile['id']}]})[0]
    order = rpc('sale.order','mobile_checkout',{'partner_id':partner,'operation_key':str(uuid4()),
                'lines':[{'product_id':credentials['product_id'],'quantity':2}]})
    assert order['status'] == 'confirmed'
    reference = rpc('sale.order','read',{'ids':[order['id']],'fields':['name','amount_total','currency_id']})[0]
    with target.open('x',encoding='utf-8') as output:
        json.dump({'account':account,'order':reference},output)
    print('Real Android acceptance account and Odoo order prepared; credentials kept in .local only.')


if __name__ == '__main__':
    main()
