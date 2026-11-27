"""Manual real Odoo -> own API image refresh acceptance; labelled synthetic fixtures."""
import json
import argparse
from pathlib import Path
from urllib.request import urlopen

from api_test_server import ROOT, api_server
from odoo_test_fixture import fixture_shell
from catalog_image_fixture import write_image_code


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path)
    args = parser.parse_args()
    credentials = json.loads((ROOT / '.local/odoo-integration.json').read_text())
    output = fixture_shell("""
import json
product = env['product.product'].create({'name': 'ACCEPTANCE image revision only', 'type': 'service', 'list_price': 1})
env.cr.commit()
print('PRODUCT:' + str(product.id))
""")
    product_id = int(next(line[8:] for line in output.splitlines() if line.startswith('PRODUCT:')))
    try:
        with api_server(18149, 'catalog-image-api.log', credentials['key'], 'ecommerce_odoo', entry=args.entry) as base:
            def read_product():
                with urlopen(base + f'/api/products/{product_id}', timeout=20) as response:
                    return json.load(response)

            def change_image(color, variant=False):
                fixture_shell(write_image_code(f"env['product.product'].browse({product_id})", color, variant) + '\nenv.cr.commit()')

            def image_bytes(revision):
                with urlopen(base + f'/api/products/{product_id}/image?v={revision}', timeout=20) as response:
                    content = response.read()
                    assert response.headers.get_content_type() == 'image/webp'
                    assert len(content) <= 512 * 1024
                    return content

            initial = read_product()['imageRevision']
            change_image('red')
            first = read_product()['imageRevision']
            assert first != initial and len(first) == 64
            content = image_bytes(first)
            assert read_product()['imageRevision'] == first
            change_image('blue', variant=True)
            second = read_product()['imageRevision']
            assert second != first
            assert image_bytes(second) != content
            report = {'real_odoo': True, 'own_api': True, 'stable_reads': True,
                      'template_image_change': True, 'variant_image_change': True,
                      'image_content_changed': True, 'android_refresh_verified': False}
            (ROOT / 'artifacts/catalog-image-acceptance.json').write_text(json.dumps(report, indent=2))
            print('PASS: real Odoo image changes invalidate own API image revisions; unchanged reads remain stable.')
    finally:
        fixture_shell(f"env['product.product'].browse({product_id}).unlink()\nenv.cr.commit()")


if __name__ == '__main__':
    main()
