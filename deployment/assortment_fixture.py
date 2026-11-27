"""Create a labelled Odoo model with the acceptance prices and stock."""
import json

from odoo_test_fixture import fixture_shell


def create_assortment():
    created = fixture_shell("""
import json
from uuid import uuid4
attribute = env['product.attribute'].create({'name': 'Talla', 'create_variant': 'always'})
values = env['product.attribute.value'].create([
    {'name': size, 'attribute_id': attribute.id} for size in ('38', '39')
])
model = env['product.template'].create({
    'name': '[TEST CHECKOUT API] Docena surtida', 'type': 'consu', 'is_storable': True,
    'list_price': 12.5, 'attribute_line_ids': [(0, 0, {
        'attribute_id': attribute.id, 'value_ids': [(6, 0, values.ids)],
    })],
})
model.attribute_line_ids.product_template_value_ids.filtered(lambda value: value.name == '39').price_extra = 2.5
warehouse = env['stock.warehouse'].search([('company_id', '=', env.company.id)], limit=1)
assert warehouse.out_type_id.reservation_method == 'at_confirm'
variants = model.product_variant_ids.sorted('lst_price')
assert len(variants) == 2
search_code = 'ASSORTMENT-' + uuid4().hex
variants[0].default_code = search_code
for variant, stock in zip(variants, (6, 8)):
    env['stock.quant']._update_available_quantity(variant, warehouse.lot_stock_id, stock)
env.cr.commit()
print('FIXTURE:' + json.dumps({'template': model.id, 'variants': variants.ids, 'search_code': search_code}))
""")
    return json.loads(next(line[8:] for line in created.splitlines() if line.startswith('FIXTURE:')))
