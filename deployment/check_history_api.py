"""Live black-box history acceptance through Identity, .NET and real Odoo."""
import json
from uuid import uuid4
from api_test_server import ROOT, api_server, json_request


def main():
    credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
    def rpc(model, method, body):
        status, payload = json_request(f'http://127.0.0.1:18069/json/2/{model}/{method}', body,
                                      credentials['key'], 'ecommerce_odoo')
        assert status == 200, 'Odoo fixture request failed.'
        return payload
    with api_server(18082,'history-api.log',credentials['key'],'ecommerce_odoo') as address:
        assert json_request(address+'/api/orders')[0] == 401, 'History must require authentication.'
        accounts = []
        for _ in range(2):
            user = {'email': 'history-'+uuid4().hex+'@example.com', 'password': 'RealHistory!Pass42'}
            assert json_request(address+'/api/auth/register',user)[0] == 200
            status, session = json_request(address+'/api/auth/login',user)
            assert status == 200
            token = session['accessToken']
            _, profile = json_request(address+'/api/auth/me',token=token)
            status, empty = json_request(address+'/api/orders',token=token)
            assert status == 200 and empty == {'items': [], 'totalCount': 0}
            partners = rpc('res.partner','search_read',{'domain':[['ref','=','mobile-buyer:'+profile['id']]],'fields':['id'],'limit':2})
            assert partners == [], 'Reading history must not provision an ERP contact.'
            partner_ids = rpc('res.partner','create',{'vals_list':[{'name':'History acceptance buyer','ref':'mobile-buyer:'+profile['id']}]})
            order = rpc('sale.order','mobile_checkout',{'partner_id':partner_ids[0], 'operation_key':str(uuid4()),
                        'lines':[{'product_id':credentials['product_id'],'quantity':1}]})
            assert order['status'] == 'confirmed'
            accounts.append((token,order['id']))
        for token, order_id in accounts:
            status, page = json_request(address+'/api/orders?offset=0&limit=5',token=token)
            assert status == 200 and page['totalCount'] == 1
            assert [row['id'] for row in page['items']] == [order_id]
            status, detail = json_request(address+f'/api/orders/{order_id}',token=token)
            assert status == 200 and detail['header']['id'] == order_id and detail['lines']
            assert detail['header']['currency'] and detail['header']['issuedAt']
            foreign = next(other_id for _,other_id in accounts if other_id != order_id)
            assert json_request(address+f'/api/orders/{foreign}',token=token)[0] == 404
            assert json_request(address+'/api/orders?offset=-1',token=token)[0] == 400
            assert json_request(address+'/api/orders/0',token=token)[0] == 400
            assert json_request(address+'/api/orders?offset=5&limit=5',token=token)[1]['items'] == []
        print('PASS live black-box history: two identities, own totals/lines, foreign 404, pagination and anonymous 401.')


if __name__ == '__main__':
    main()
