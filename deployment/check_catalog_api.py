import json,os,subprocess,time
from pathlib import Path
from urllib.request import urlopen
from urllib.error import HTTPError,URLError
root=Path(__file__).resolve().parent.parent
secret=json.loads((root/'.local/odoo-integration.json').read_text())
env=os.environ.copy()
env.update({'Identity__ConnectionString':'Data Source='+str(root/'.local/buyers-migrated-development.db'), 'Identity__Initialize':'true'})
env.update({'ASPNETCORE_ENVIRONMENT':'Development','ASPNETCORE_URLS':'http://127.0.0.1:18080','Odoo__BaseUrl':'http://127.0.0.1:18069/','Odoo__Database':'ecommerce_odoo','Odoo__ApiKey':secret['key']})
log=(root/'artifacts/catalog-api.log').open('w')
process=subprocess.Popen(['dotnet',str(root/'backend/src/ECommerce.WebApi/bin/Debug/net10.0/ECommerce.WebApi.dll')],env=env,stdout=log,stderr=log)
try:
 deadline = time.monotonic() + 60
 while True:
  if process.poll() is not None:
   raise RuntimeError('API process exited before becoming ready; inspect local log.')
  try:
   with urlopen('http://127.0.0.1:18080/api/products?limit=5',timeout=5) as response:
    products=json.load(response)
   break
  except HTTPError as error:
   if error.code != 503:
    raise
  except URLError:
   pass
  if time.monotonic() >= deadline:
   raise RuntimeError('Catalog did not become ready within 60 seconds; integration not approved.')
  time.sleep(1)
 assert any(p['id']==secret['product_id'] for p in products)
 with urlopen('http://127.0.0.1:18080/api/categories',timeout=25) as response:
  categories=json.load(response)
 assert isinstance(categories,list) and categories
 with urlopen('http://127.0.0.1:18080/api/products?categoryId=2147483647',timeout=25) as response:
  assert json.load(response)==[]
 try:
  urlopen('http://127.0.0.1:18080/api/products?categoryId=-1',timeout=5)
  raise RuntimeError('Invalid category accepted')
 except HTTPError as error:assert error.code==400
 with urlopen('http://127.0.0.1:18080/api/products/'+str(secret['product_id']),timeout=25) as response:
  product=json.load(response)
 assert product['id']==secret['product_id'] and product['currency']
 try:
  urlopen('http://127.0.0.1:18080/api/products/2147483647',timeout=25)
  raise RuntimeError('Missing product returned success')
 except HTTPError as error:assert error.code==404
 try:urlopen('http://127.0.0.1:18080/api/products?limit=500',timeout=5);raise RuntimeError('Invalid pagination accepted')
 except HTTPError as error:assert error.code==400
 print(json.dumps({'catalog':'PASS real .NET to Odoo','products':products,'invalidPagination':'400'},ensure_ascii=True))
finally:
 try:
  process.terminate()
  try:process.wait(timeout=10)
  except subprocess.TimeoutExpired:
   process.kill()
   process.wait(timeout=5)
 finally:log.close()
