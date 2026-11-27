"""Real Android purchase with a deliberately lost HTTP response; ERP is not mocked."""
import argparse
import json
import secrets
import socket
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4
from api_test_server import ROOT, json_request
from odoo_test_fixture import fixture_shell


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--restart-recovery', action='store_true')
    arguments=parser.parse_args()
    product = None
    owner = None
    server = None
    thread = None
    fixture_path = ROOT/'.local/android-checkout.json'
    for name in ('integration-checkout.json','checkout-native-verification.json','checkout-fixture-cleanup.json','integration-checkout-before-restart.json','checkout-process-restart.json'):
        (ROOT/'artifacts/android'/name).unlink(missing_ok=True)
    counters = {'dropped_confirmations': 0, 'forwarded_confirmations': 0}
    auth_events = {'renewals':0}
    lock = threading.Lock()

    class Proxy(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def forward(self):
            if not self.path.startswith('/api/'):
                self.send_error(404)
                return
            size = int(self.headers.get('Content-Length', '0'))
            if size > 262144:
                self.send_error(413)
                return
            body = self.rfile.read(size) if size else None
            headers = {key: value for key, value in self.headers.items()
                       if key.lower() in ('content-type', 'authorization')}
            request = Request('http://127.0.0.1:18083'+self.path,
                              data=body, headers=headers, method=self.command)
            try:
                response = urlopen(request, timeout=35)
            except HTTPError as error:
                response = error
            with response:
                status, content = response.status, response.read()
                response_headers = dict(response.headers)
            if self.path == '/api/auth/refresh':
                with lock:
                    auth_events['renewals'] += 1
            if self.path == '/api/checkout/confirm':
                with lock:
                    counters['forwarded_confirmations'] += 1
                    if status == 200 and counters['dropped_confirmations'] == 0:
                        counters['dropped_confirmations'] += 1
                        self.close_connection = True
                        self.connection.shutdown(socket.SHUT_RDWR)
                        return
            self.send_response(status)
            for key in ('Content-Type', 'Location', 'Retry-After'):
                if key in response_headers:
                    self.send_header(key, response_headers[key])
            self.send_header('Content-Length', str(len(content)))
            self.send_header('Connection', 'close')
            self.end_headers()
            self.wfile.write(content)
            self.close_connection = True

        do_GET = forward
        do_POST = forward

    try:
        output = fixture_shell("product=env['product.product'].create({'name':'[TEST ANDROID CHECKOUT] Service','type':'service','list_price':12.5})\nenv.cr.commit()\nprint('FIXTURE:'+str(product.id))\n")
        product = int(next(line[8:] for line in output.splitlines() if line.startswith('FIXTURE:')))
        account = {'email': f'android-checkout-{uuid4()}@example.test',
                   'password': secrets.token_urlsafe(20)+'Aa1!'}
        api = 'http://127.0.0.1:18083/api'
        assert json_request(api+'/auth/register', account)[0] == 200
        status, session = json_request(api+'/auth/login', account)
        assert status == 200
        token = session['accessToken']
        status, profile = json_request(api+'/auth/me', token=token)
        assert status == 200
        owner = profile['id']
        status, quote = json_request(api+'/checkout/quote', {'lines':[{'productId':product,'quantity':1}]}, token)
        assert status == 200
        fixture_path.write_text(json.dumps({'account':account, 'product':product, 'buyer':owner,
            'amount':f"{quote['total']:.{quote['precision']}f} {quote['currency']}"}))
        server = ThreadingHTTPServer(('127.0.0.1',18089), Proxy)
        server.daemon_threads = True
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        subprocess.run([sys.executable, str(ROOT/'deployment/run_android_integration.py'), '--flow','checkout']+(['--restart-recovery'] if arguments.restart_recovery else []),
                       cwd=ROOT, check=True, timeout=1800)
        credentials = json.loads((ROOT/'.local/odoo-integration.json').read_text())
        status, orders = json_request('http://127.0.0.1:18069/json/2/sale.order/search_read', {
            'domain':[['client_order_ref','=like','mobile:'+owner+':%']],
            'fields':['id','name','amount_total','state'],'limit':10}, credentials['key'],'ecommerce_odoo')
        assert status == 200 and len(orders) == 1 and orders[0]['state'] == 'sale'
        assert round(orders[0]['amount_total']-quote['total'],quote['precision']) == 0
        assert counters == {'dropped_confirmations':1,'forwarded_confirmations':1}
        report = {'android_real_checkout':'PASS','one_native_order':True,
                  'native_total_matches':True,'response_fault':counters,
                  'recovered_after_process_restart':arguments.restart_recovery,
                  'native_session_renewal_requests':auth_events['renewals'],
                  'order_reference':orders[0]['name'],'physical_device':False}
        (ROOT/'artifacts/android/checkout-native-verification.json').write_text(json.dumps(report,indent=2))
        print(json.dumps(report))
    finally:
        if server is not None:
            server.shutdown()
            server.server_close()
        if thread is not None:
            thread.join(timeout=5)
        fixture_path.unlink(missing_ok=True)
        if product is not None:
            code = ''
            if owner:
                code += "orders=env['sale.order'].search([('client_order_ref','=like',"+repr('mobile:'+owner+':%')+")])\norders.action_cancel()\n"
            code += f"env['product.product'].browse({product}).active=False\nenv.cr.commit()\n"
            code += f"print('CLEANUP:'+str(env['product.product'].with_context(active_test=False).browse({product}).active))\n"
            if owner:
                code += "print('CLEANUP-ORDERS:'+str(len(orders.filtered(lambda order: order.state!='cancel'))))\n"
            cleanup = fixture_shell(code)
            archived = any(line == 'CLEANUP:False' for line in cleanup.splitlines())
            cancelled = not owner or any(line == 'CLEANUP-ORDERS:0' for line in cleanup.splitlines())
            assert archived and cancelled, 'Acceptance fixture cleanup could not be verified'
            (ROOT/'artifacts/android/checkout-fixture-cleanup.json').write_text(json.dumps({
                'product_archived':archived, 'owned_orders_cancelled':cancelled,
                'proxy_closed':True,'temporary_credentials_removed':not fixture_path.exists()},indent=2))


if __name__ == '__main__':
    main()
