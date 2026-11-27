"""Real authenticated .NET/Odoo quotation; creates no sale order or reservation."""
import argparse
import json
import secrets
from contextlib import ExitStack
from datetime import datetime, timezone
from time import monotonic, sleep
from uuid import uuid4
from api_test_server import ROOT, api_server, json_request
from odoo_test_fixture import fixture_shell


def remove_test_contact(reference, email):
    fixture_shell(
        "env['res.partner'].search([('ref', '=', " + repr(reference)
        + "), ('email', '=', " + repr(email) + ")]).unlink()\nenv.cr.commit()"
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=lambda path: (ROOT / path).resolve(),
                        default=ROOT/'artifacts/dotnet-acceptance/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll')
    arguments = parser.parse_args()
    credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
    entry = arguments.entry
    assert entry.is_file(), 'Build isolated API artifacts before running this check.'
    def rpc(method, body, model='sale.order'):
        status, data = json_request(f'http://127.0.0.1:18069/json/2/{model}/{method}',
            body, credentials['key'], 'ecommerce_odoo')
        assert status == 200, 'Odoo quotation verification unavailable'
        return data
    with ExitStack() as cleanup:
        address = cleanup.enter_context(api_server(18087, 'quote-api.log',
            credentials['key'], 'ecommerce_odoo', entry))
        account = {'email':f'quote-{uuid4()}@example.test','password':secrets.token_urlsafe(20)+'Aa1!'}
        buyer_name = 'Ana María Torres (aceptación)'
        assert json_request(address+'/api/auth/register',{**account, 'name':buyer_name})[0] == 200
        status, session = json_request(address+'/api/auth/login',account)
        assert status == 200
        token = session['accessToken']
        status, profile = json_request(address+'/api/auth/me',token=token)
        assert status == 200
        own = {'domain':[['client_order_ref','=like','mobile:'+profile['id']+':%']]}
        reference = 'mobile-buyer:' + profile['id']
        cleanup.callback(remove_test_contact, reference, account['email'])
        contact_filter = {
            'domain': [['ref', '=', reference]],
            'fields': ['id', 'name', 'email'], 'limit': 2,
        }
        registered_partners = rpc('search_read', contact_filter, 'res.partner')
        assert len(registered_partners) == 1, 'Registration did not provision exactly one Odoo contact'
        assert registered_partners[0]['name'] == buyer_name
        assert registered_partners[0]['email'] == account['email']
        before = rpc('search_count',own)
        assert json_request(address+'/api/checkout/quote',{'lines':[{'productId':1,'quantity':1}]})[0] in (401,403)
        for lines in ([],[{'productId':1,'quantity':0}],[{'productId':1,'quantity':1},{'productId':1,'quantity':2}]):
            assert json_request(address+'/api/checkout/quote',{'lines':lines},token)[0] == 400
        status, products = json_request(address+'/api/products?offset=0&limit=1')
        assert status == 200 and products
        product = products[0]
        status, quote = json_request(address+'/api/checkout/quote',{
            'lines':[{'productId':product['id'],'quantity':1}]},token)
        assert status == 200, 'Authenticated native Odoo quote did not succeed'
        assert quote['currency'] and quote['acceptanceToken'] and 'signature' not in quote
        assert round(quote['untaxed']+quote['tax']-quote['total'],quote['precision']) == 0
        assert datetime.fromisoformat(quote['expiresAt']) > datetime.now(timezone.utc)
        assert rpc('search_count',own) == before
        assert rpc('search_read', contact_filter, 'res.partner') == registered_partners
        updated_name = 'Ana Torres (aceptación)'
        update = {'name': updated_name}
        assert json_request(address+'/api/auth/me', update, token, method='PATCH') == (
            200, {**profile, **update})
        expected_contact = [{**registered_partners[0], **update}]
        deadline = monotonic() + 30
        while rpc('search_read', contact_filter, 'res.partner') != expected_contact:
            assert monotonic() < deadline, 'The profile update did not reach the existing Odoo contact'
            sleep(0.5)
    report = {'real_odoo_dotnet_quote':'PASS','anonymous_denied':True,
        'invalid_cart_denied':True,'native_amounts':True,'protected_acceptance':True,
        'no_sale_order_created':True,'buyer_contact_matches_registration':True,
        'contact_existed_before_quote':True,'profile_update_reached_same_contact':True,
        'purchase_confirmation_complete':False}
    (ROOT/'artifacts/quote-api-acceptance.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__ == '__main__':
    main()
