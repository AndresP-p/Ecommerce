"""Explicit real-Odoo test. Creates a labelled customer and a confirmed test order."""
import json,os,subprocess
from pathlib import Path
from odoo_test_fixture import fixture_shell
root=Path(__file__).resolve().parent.parent
credentials=json.loads((root/'.local/odoo-integration.json').read_text())
env=os.environ.copy()
created=fixture_shell("product=env['product.product'].create({'name':'[TEST RECOVERY] Accepted service','type':'service','list_price':12.5})\nenv.cr.commit()\nprint('FIXTURE:'+str(product.id))\n")
product=int(next(line[8:] for line in created.splitlines() if line.startswith('FIXTURE:')))
env.update({'ECOMMERCE_LIVE_ODOO':'1','ECOMMERCE_ODOO_URL':'http://127.0.0.1:18069/', 'ECOMMERCE_ODOO_DATABASE':'ecommerce_odoo','ECOMMERCE_ODOO_KEY':credentials['key'],'ECOMMERCE_ODOO_PRODUCT':str(product),'ECOMMERCE_REPORT_DIR':str(root/'artifacts')})
try:
    result=subprocess.run(['dotnet','test',str(root/'backend/tests/ECommerce.IntegrationTests'),'--artifacts-path',str(root/'artifacts/dotnet-acceptance'),'--filter','LiveOdooOrderTests','--disable-build-servers','--nologo'],cwd=root,env=env,timeout=180)
finally:
    fixture_shell(f"env['sale.order'].search([('order_line.product_id','=',{product})]).action_cancel()\nenv['product.product'].browse({product}).active=False\nenv.cr.commit()\n")
raise SystemExit(result.returncode)
