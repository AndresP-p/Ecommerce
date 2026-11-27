"""Labelled synthetic image fixture, exclusively for manual real-service acceptance."""
import argparse
import json
from contextlib import contextmanager
from pathlib import Path
from uuid import uuid4

from odoo_test_fixture import fixture_shell


def write_image_code(product_expression, color, variant=False):
    if color not in ('red', 'blue'):
        raise ValueError('Only synthetic acceptance colors are supported')
    return f"""
from io import BytesIO
from PIL import Image
from odoo.tools.binary import BinaryBytes
product = {product_expression}
image = BytesIO()
Image.new('RGB', (16, 16), {color!r}).save(image, format='PNG')
target = product if {variant!r} else product.product_tmpl_id
target.write({{'{'image_variant_1920' if variant else 'image_1920'}': BinaryBytes(image.getvalue())}})
"""


@contextmanager
def catalog_image_fixture():
    code = 'TEST-IMAGE-' + uuid4().hex
    name = '[TEST IMAGE] ' + code[-8:]
    output = fixture_shell(f"""
import json
category = env['product.category'].create({{'name': {name!r}}})
product = env['product.product'].create({{'name': {name!r}, 'default_code': {code!r},
    'type': 'service', 'list_price': 1, 'categ_id': category.id}})
""" + write_image_code('product', 'red') + """
env.cr.commit()
print('IMAGE_FIXTURE:' + json.dumps({'product': product.id, 'category': category.id,
    'category_name': category.display_name, 'code': product.default_code}))
""")
    fixture = json.loads(next(line[14:] for line in output.splitlines() if line.startswith('IMAGE_FIXTURE:')))
    try:
        yield fixture
    finally:
        product_id, category_id = fixture['product'], fixture['category']
        fixture_shell(f"""
product = env['product.product'].browse({product_id}).exists()
if product:
    if product.default_code != {code!r}:
        raise RuntimeError('Acceptance fixture ownership changed; refusing cleanup')
    product.unlink()
category = env['product.category'].browse({category_id}).exists()
if category and category.name == {name!r} and not env['product.product'].with_context(active_test=False).search_count([('categ_id', '=', category.id)]):
    category.unlink()
env.cr.commit()
""")


def change_image(fixture):
    product_id, code = fixture['product'], fixture['code']
    if type(product_id) is not int or product_id <= 0 or not isinstance(code, str) or not code.startswith('TEST-IMAGE-'):
        raise ValueError('Invalid labelled image acceptance fixture')
    fixture_shell(f"""
product = env['product.product'].browse({product_id}).exists()
if not product or product.default_code != {code!r}:
    raise RuntimeError('Acceptance fixture ownership mismatch')
""" + write_image_code('product', 'blue') + '\nenv.cr.commit()')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--change', required=True, type=Path)
    arguments = parser.parse_args()
    change_image(json.loads(arguments.change.read_text()))
    print('Labelled native image fixture updated.')
