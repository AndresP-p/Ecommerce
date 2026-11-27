"""Real Odoo/.NET media black-box checks. A labelled fixture is archived afterwards."""
import base64
import json
import struct
import zlib
from urllib.error import HTTPError
from urllib.request import urlopen
from api_test_server import ROOT, api_server
from odoo_test_fixture import fixture_shell


def fixture_png():
    def chunk(kind, data):
        return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',2,2,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\x00'+b'\x50\x60\x70'*2)*2))+chunk(b'IEND',b'')


def main():
    secret=json.loads((ROOT/'.local/odoo-integration.json').read_text())
    encoded=base64.b64encode(fixture_png()).decode()
    setup=fixture_shell("import json\nproducts=env['product.product'].create("+repr([
        {'name':'[TEST MEDIA] Public image','type':'service','image_1920':encoded},
        {'name':'[TEST MEDIA] Missing image','type':'service'},
        {'name':'[TEST MEDIA] Not sellable','type':'service','image_1920':encoded,'sale_ok':False},
        {'name':'[TEST MEDIA] Archived','type':'service','image_1920':encoded,'active':False},
    ])+")\nenv.cr.commit()\nprint('MEDIA:'+json.dumps(products.ids))\n")
    products=json.loads(next(line[6:] for line in setup.splitlines() if line.startswith('MEDIA:')))
    product=products[0]
    checks=[]
    try:
        with api_server(18086,'media-api.log',secret['key'],'ecommerce_odoo') as address:
            url=address+f'/api/products/{product}/image'
            with urlopen(url,timeout=25) as response:
                assert response.status==200
                assert response.headers['Content-Type']=='image/png'
                assert response.headers['X-Content-Type-Options']=='nosniff'
                assert response.read().startswith(b'\x89PNG\r\n\x1a\n')
                checks.append('real_binary_image')
            for product_id in products[1:]:
                try:
                    urlopen(address+f'/api/products/{product_id}/image',timeout=25)
                    raise AssertionError('Missing or hidden product image was exposed')
                except HTTPError as error:
                    assert error.code==404
            try:
                urlopen(address+'/api/products/0/image',timeout=25)
                raise AssertionError('Invalid ID accepted')
            except HTTPError as error:
                assert error.code==400
            checks.extend(['sale_ok_protected','active_protected'])
            checks.extend(['missing_image_404','invalid_id_400'])
        report={'real_odoo_dotnet_media':'PASS','checks':checks,'fixture_archived':True}
    finally:
        fixture_shell("env['product.product'].browse("+repr(products)+").write({'active':False})\nenv.cr.commit()\n")
    (ROOT/'artifacts/media-acceptance.json').write_text(json.dumps(report,indent=2))
    print(json.dumps(report))


if __name__=='__main__':
    main()
