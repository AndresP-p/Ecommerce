"""Manual real API/Odoo acceptance for owned, filtered and paginated history."""
import json
import secrets
from datetime import datetime, timedelta, timezone
from urllib.parse import urlencode
from uuid import uuid4
from api_test_server import ROOT, api_server, json_request
from odoo_test_fixture import fixture_shell


def main():
    (ROOT/'artifacts/history-filter-acceptance.json').unlink(missing_ok=True)
    key=json.loads((ROOT/'.local/odoo-integration.json').read_text())['key']
    created=fixture_shell("product=env['product.product'].create({'name':'[TEST HISTORY FILTER] Service','type':'service','list_price':12.5})\nenv.cr.commit()\nprint('FIXTURE:'+str(product.id))\n")
    product=int(next(line[8:] for line in created.splitlines() if line.startswith('FIXTURE:')))
    owners=[]
    today=datetime.now(timezone.utc).replace(hour=0,minute=0,second=0,microsecond=0)
    yesterday=today-timedelta(days=1)
    try:
        with api_server(18087,'history-filter-api.log',key,'ecommerce_odoo') as base:
            def account():
                user={'email':f'history-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
                assert json_request(base+'/api/auth/register',user)[0]==200
                status,session=json_request(base+'/api/auth/login',user)
                assert status==200
                token=session['accessToken']
                status,profile=json_request(base+'/api/auth/me',token=token)
                assert status==200
                owners.append(profile['id'])
                return token
            def order(token):
                lines=[{'productId':product,'quantity':1}]
                status,quote=json_request(base+'/api/checkout/quote',{'lines':lines},token)
                assert status==200
                status,value=json_request(base+'/api/checkout/confirm',{'lines':lines,'operationId':str(uuid4()),'acceptanceToken':quote['acceptanceToken']},token)
                assert status==200
                return value['id']
            alice=account()
            first=order(alice)
            second=order(alice)
            bob=account()
            foreign=order(bob)
            fixture_shell(f"env['sale.order'].browse({first}).write({{'name':'[TEST HISTORY] 100%_literal','date_order':{yesterday.strftime('%Y-%m-%d %H:%M:%S')!r}}})\nenv['sale.order'].browse({second}).write({{'name':'[TEST HISTORY] 100other','date_order':{today.strftime('%Y-%m-%d %H:%M:%S')!r}}})\nenv['sale.order'].browse({foreign}).write({{'name':'[TEST HISTORY] 100%_literal','date_order':{yesterday.strftime('%Y-%m-%d %H:%M:%S')!r}}})\nenv.cr.commit()\n")
            def history(**query):
                return json_request(base+'/api/orders?'+urlencode(query),token=alice)
            status,page=history(issuedFrom=yesterday.isoformat(),issuedBefore=today.isoformat())
            assert status==200 and page['totalCount']==1 and [row['id'] for row in page['items']]==[first]
            status,page=history(reference='%_',state='sale',limit=1)
            assert status==200 and page['totalCount']==1 and page['items'][0]['id']==first
            status,page=history(reference='%_',state='sale',limit=1,offset=1)
            assert status==200 and page['totalCount']==1 and page['items']==[]
            status,page=history(state='cancel')
            assert status==200 and page['totalCount']==0 and page['items']==[]
            assert json_request(base+f'/api/orders/{foreign}',token=alice)[0]==404
            assert json_request(base+'/api/orders')[0]==401
            for query in ({'issuedFrom':(today+timedelta(days=2)).isoformat()},
                          {'issuedFrom':today.isoformat(),'issuedBefore':yesterday.isoformat()},
                          {'issuedFrom':'wrong'},{'issuedFrom':yesterday.replace(microsecond=1).isoformat()},{'state':'unknown'},{'reference':'a'*65}):
                status,_=history(**query)
                assert status==400, f'Invalid filter returned {status}: {query}'
    finally:
        fixture_shell(f"env['sale.order'].search([('order_line.product_id','=',{product})]).action_cancel()\nenv['product.product'].browse({product}).active=False\nenv.cr.commit()\n")
    report={'real_api_odoo_history':'PASS','utc_inclusive_from_exclusive_before':True,
            'literal_reference':True,'filtered_count_and_page':True,'foreign_hidden':True,
            'invalid_and_future_denied':True,'fixture_orders_cancelled':True,'fixture_product_archived':True}
    (ROOT/'artifacts/history-filter-acceptance.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':
    main()
