from uuid import uuid4
from datetime import datetime
from odoo import fields

from odoo.exceptions import AccessError, UserError
from odoo.tests import TransactionCase, tagged


@tagged('post_install', '-at_install')
class TestCheckout(TransactionCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.partner = cls.env['res.partner'].create({'name': 'Checkout test buyer', 'ref': 'mobile-buyer:test'})
        cls.product = cls.env['product.product'].create({
            'name': 'Checkout tracked product', 'type': 'consu',
            'is_storable': True, 'list_price': 10,
        })
        cls.warehouse = cls.env['stock.warehouse'].search([
            ('company_id', '=', cls.env.company.id)], limit=1)
        cls.warehouse.out_type_id.reservation_method = 'at_confirm'
        cls.env['stock.quant']._update_available_quantity(
            cls.product, cls.warehouse.lot_stock_id, 2)

    def checkout(self, quantity, key=None):
        return self.env['sale.order'].mobile_checkout(
            self.partner.id, key or str(uuid4()),
            [{'product_id': self.product.id, 'quantity': quantity}])

    def test_service_confirms_without_inventory_transfer(self):
        service = self.env['product.product'].create({'name': 'Test service', 'type': 'service', 'list_price': 10})
        result = self.env['sale.order'].mobile_checkout(self.partner.id, str(uuid4()), [{'product_id': service.id, 'quantity': 1}])
        order = self.env['sale.order'].browse(result['id'])
        self.assertEqual(order.state, 'sale')
        self.assertFalse(order.picking_ids)

    def test_confirm_reserves_without_decreasing_physical_stock(self):
        result = self.checkout(2)
        order = self.env['sale.order'].browse(result['id'])
        self.assertEqual(order.state, 'sale')
        self.assertTrue(order.picking_ids)
        self.assertTrue(all(move.state == 'assigned' for move in order.picking_ids.move_ids))
        self.assertEqual(self.product.qty_available, 2)
        self.assertEqual(self.product.free_qty, 0)

    def test_order_history_reports_delivery_after_stock_validation(self):
        order = self.env['sale.order'].browse(self.checkout(2)['id'])
        orders = self.env['sale.order']
        page = orders.mobile_order_history(self.partner.id)
        self.assertEqual(page['items'][0]['delivery_state'], 'pending')

        picking = order.picking_ids
        picking.action_assign()
        picking.move_ids.picked = True
        picking.with_context(skip_backorder=True)._action_done()

        detail = orders.mobile_order_detail(self.partner.id, order.id)
        self.assertEqual(detail['delivery_state'], 'full')
        self.assertEqual(orders.mobile_order_history(self.partner.id)['items'][0]['delivery_state'], 'full')

    def test_shortage_rolls_back_the_entire_order(self):
        key = str(uuid4())
        self.assertEqual(self.checkout(3, key), {'status': 'rejected'})
        self.assertFalse(self.env['sale.order'].search([('mobile_operation_key', '=', key)]))
        self.assertEqual(self.product.free_qty, 2)

    def test_retry_returns_same_order_and_changed_cart_is_rejected(self):
        key = str(uuid4())
        first = self.checkout(1, key)
        self.assertEqual(self.checkout(1, key)['id'], first['id'])
        self.assertEqual(self.checkout(2, key), {'status': 'conflict'})
        self.assertEqual(self.product.free_qty, 1)

    def test_invalid_quantity_is_a_definitive_rejection_without_order(self):
        key = str(uuid4())
        self.assertEqual(self.checkout(0, key), {'status': 'rejected'})
        self.assertFalse(self.env['sale.order'].search([('mobile_operation_key', '=', key)]))

    def test_public_user_cannot_checkout(self):
        with self.assertRaises(AccessError):
            self.env['sale.order'].with_user(self.env.ref('base.public_user')).mobile_checkout(
                self.partner.id, str(uuid4()), [{'product_id': self.product.id, 'quantity': 1}])

    def test_history_and_detail_are_scoped_to_the_associated_buyer(self):
        own = self.checkout(1)
        other = self.env['res.partner'].create({'name': 'Other buyer', 'ref': 'mobile-buyer:other'})
        foreign = self.env['sale.order'].mobile_checkout(other.id, str(uuid4()), [{'product_id': self.product.id, 'quantity': 1}])
        history = self.env['sale.order'].mobile_order_history(self.partner.id, 0, 20)
        self.assertEqual(history['total_count'], 1)
        self.assertEqual([row['id'] for row in history['items']], [own['id']])
        self.env['sale.order'].browse(own['id']).order_line.name = ''
        detail = self.env['sale.order'].mobile_order_detail(self.partner.id, own['id'])
        self.assertEqual(detail['state'], 'sale')
        self.assertEqual(detail['lines'][0]['product_id'], self.product.id)
        self.assertEqual(detail['lines'][0]['quantity'], 1)
        self.assertEqual(detail['lines'][0]['name'], self.product.display_name)
        self.assertEqual(detail['total'], self.env['sale.order'].browse(own['id']).amount_total)
        self.assertIsNone(self.env['sale.order'].mobile_order_detail(self.partner.id, foreign['id']))
        self.assertEqual(self.env['sale.order'].mobile_order_history(self.partner.id, 20, 20)['items'], [])

    def test_history_filters_share_count_domain_and_exclusive_date_boundary(self):
        service = self.env['product.product'].create({'name': 'History filter service', 'type': 'service', 'list_price': 10})
        orders = self.env['sale.order']
        def make(partner, reference, date):
            result = orders.mobile_checkout(partner.id, str(uuid4()), [{'product_id': service.id, 'quantity': 1}])
            order = orders.browse(result['id'])
            order.write({'date_order': date, 'name': reference})
            return order
        first = make(self.partner, 'FILTER%_A', datetime(2026,1,1,0,0,0))
        make(self.partner, 'FILTERother', datetime(2026,1,2,0,0,0))
        other = self.env['res.partner'].create({'name': 'Other history buyer', 'ref': 'mobile-buyer:history-other'})
        make(other, 'FILTER%_A', datetime(2026,1,1,12,0,0))
        page = orders.mobile_order_history(self.partner.id, issued_from='2026-01-01 00:00:00', issued_before='2026-01-02 00:00:00')
        self.assertEqual(page['total_count'], 1)
        self.assertEqual([row['id'] for row in page['items']], [first.id])
        page = orders.mobile_order_history(self.partner.id, reference='%_', state='sale')
        self.assertEqual(page['total_count'], 1)
        self.assertEqual(page['items'][0]['id'], first.id)
        page = orders.mobile_order_history(self.partner.id, offset=1, limit=1, reference='%_')
        self.assertEqual(page['total_count'], 1)
        self.assertEqual(page['items'], [])
        for values in ({'state':'unknown'}, {'reference':'a'*65}, {'issued_from':'wrong'},
                       {'issued_from':'2026-01-02 00:00:00','issued_before':'2026-01-01 00:00:00'}):
            with self.assertRaises(UserError):
                orders.mobile_order_history(self.partner.id, **values)

    def test_operation_key_is_scoped_to_the_buyer(self):
        key = str(uuid4())
        first = self.checkout(1,key)
        other = self.env['res.partner'].create({'name':'Independent buyer','ref':'mobile-buyer:independent'})
        second = self.env['sale.order'].mobile_checkout(other.id,key,[{'product_id':self.product.id,'quantity':1}])
        self.assertEqual(first['status'],'confirmed')
        self.assertEqual(second['status'],'confirmed')
        self.assertNotEqual(first['id'],second['id'])

    def test_quote_has_no_order_or_stock_side_effect_and_matches_confirmation(self):
        orders = self.env['sale.order']
        before = orders.search_count([])
        lines = [{'product_id': self.product.id, 'quantity': 2}]
        quote = orders.mobile_quote(self.partner.id, lines)
        self.assertEqual(orders.search_count([]), before)
        self.assertEqual(self.product.free_qty, 2)
        self.assertEqual(len(quote['signature']), 64)
        result = orders.mobile_checkout(self.partner.id, str(uuid4()), lines, accepted_signature=quote['signature'])
        self.assertEqual(result['status'], 'confirmed')
        order = orders.browse(result['id'])
        self.assertEqual(quote['currency'], order.currency_id.name)
        self.assertEqual(quote['total'], order.amount_total)
        self.assertEqual(quote['untaxed'], order.amount_untaxed)
        self.assertEqual(quote['tax'], order.amount_tax)

    def test_changed_price_requires_new_acceptance_and_creates_no_order(self):
        orders = self.env['sale.order']
        lines = [{'product_id': self.product.id, 'quantity': 1}]
        quote = orders.mobile_quote(self.partner.id, lines)
        self.product.list_price = 25
        key = str(uuid4())
        result = orders.mobile_checkout(self.partner.id, key, lines, accepted_signature=quote['signature'])
        self.assertEqual(result, {'status': 'price_changed'})
        self.assertFalse(orders.search([('mobile_operation_key', '=', key)]))
        self.assertEqual(self.product.free_qty, 2)

    def test_confirmed_retry_preserves_accepted_price_after_catalogue_changes(self):
        orders = self.env['sale.order']
        lines = [{'product_id': self.product.id, 'quantity': 1}]
        quote = orders.mobile_quote(self.partner.id, lines)
        key = str(uuid4())
        first = orders.mobile_checkout(self.partner.id, key, lines, accepted_signature=quote['signature'])
        self.product.list_price = 25
        repeated = orders.mobile_checkout(self.partner.id, key, lines, accepted_signature=quote['signature'])
        self.assertEqual(first['status'], 'confirmed')
        self.assertEqual(first['id'], repeated['id'])
        self.assertEqual(orders.browse(first['id']).amount_total, quote['total'])

    def test_public_user_cannot_quote(self):
        with self.assertRaises(AccessError):
            self.env['sale.order'].with_user(self.env.ref('base.public_user')).mobile_quote(
                self.partner.id, [{'product_id': self.product.id, 'quantity': 1}])
