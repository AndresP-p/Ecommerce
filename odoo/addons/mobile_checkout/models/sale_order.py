import hashlib
import json
from uuid import UUID

from odoo import api, fields, models
from odoo.exceptions import AccessError, UserError


class CheckoutBusy(UserError):
    pass


class CheckoutConflict(UserError):
    pass


class CheckoutPriceChanged(UserError):
    pass


class SaleOrder(models.Model):
    _inherit = 'sale.order'

    mobile_operation_key = fields.Char(copy=False, index=True)
    mobile_cart_hash = fields.Char(copy=False)
    _mobile_operation_unique = models.Constraint(
        'UNIQUE(partner_id, mobile_operation_key)', 'The mobile operation already exists for this buyer.')

    @api.model
    def mobile_checkout(self, partner_id, operation_key, lines, accepted_signature=None):
        if not self.env.user.has_group('sales_team.group_sale_salesman'):
            raise AccessError('Mobile checkout requires a sales integration account.')
        try:
            with self.env.cr.savepoint():
                return self._mobile_checkout(partner_id, operation_key, lines, accepted_signature)
        except CheckoutBusy:
            return {'status': 'busy'}
        except CheckoutConflict:
            return {'status': 'conflict'}
        except CheckoutPriceChanged:
            return {'status': 'price_changed'}
        except UserError:
            return {'status': 'rejected'}

    @api.private
    def _mobile_normalize(self, partner_id, lines):
        if type(partner_id) is not int or not isinstance(lines, list) or not 1 <= len(lines) <= 100:
            raise UserError('Invalid checkout.')
        normalized = []
        for line in lines:
            if not isinstance(line, dict) or set(line) != {'product_id', 'quantity'}:
                raise UserError('Invalid checkout line.')
            product_id, quantity = line['product_id'], line['quantity']
            if type(product_id) is not int or product_id <= 0 or type(quantity) is not int or not 1 <= quantity <= 999:
                raise UserError('Invalid checkout quantity.')
            normalized.append((product_id, quantity))
        normalized.sort()
        if len({item[0] for item in normalized}) != len(normalized):
            raise UserError('Duplicate checkout product.')
        return normalized

    @api.private
    def _mobile_products(self, partner_id, normalized):
        partner = self.env['res.partner'].search([('id', '=', partner_id)], limit=1)
        if not partner or not partner.ref or not partner.ref.startswith('mobile-buyer:'):
            raise UserError('Buyer association is not ready.')
        ids = [item[0] for item in normalized]
        products = self.env['product.product'].search([
            ('id', 'in', ids), ('sale_ok', '=', True), ('active', '=', True)])
        if set(products.ids) != set(ids):
            raise UserError('A product is no longer available.')
        return partner, products

    @api.private
    def _mobile_values(self, partner_id, normalized):
        return {'partner_id': partner_id, 'order_line': [fields.Command.create({
            'product_id': product_id, 'product_uom_qty': quantity,
        }) for product_id, quantity in normalized]}

    @api.private
    def _mobile_price(self):
        self.ensure_one()
        result = {
            'partner_id': self.partner_id.id, 'company_id': self.company_id.id,
            'currency': self.currency_id.name, 'precision': self.currency_id.decimal_places,
            'untaxed': self.amount_untaxed, 'tax': self.amount_tax, 'total': self.amount_total,
            'lines': sorted([{
                'product_id': line.product_id.id, 'quantity': line.product_uom_qty,
                'unit_price': line.price_unit, 'discount': line.discount,
                'untaxed': line.price_subtotal, 'total': line.price_total,
                'tax_ids': sorted(line.tax_ids.ids),
            } for line in self.order_line if not line.display_type], key=lambda line: line['product_id']),
        }
        result['signature'] = hashlib.sha256(json.dumps(
            result, sort_keys=True, separators=(',', ':'), allow_nan=False).encode()).hexdigest()
        return result

    @api.model
    def mobile_quote(self, partner_id, lines):
        if not self.env.user.has_group('sales_team.group_sale_salesman'):
            raise AccessError('Mobile checkout requires a sales integration account.')
        normalized = self._mobile_normalize(partner_id, lines)
        self._mobile_products(partner_id, normalized)
        # A pseudo-record computes native prices and taxes without persisting a
        # draft, reserving stock, or consuming an order sequence.
        return self.new(self._mobile_values(partner_id, normalized))._mobile_price()

    @api.private
    def _mobile_checkout(self, partner_id, operation_key, lines, accepted_signature):
        try:
            parsed = UUID(operation_key)
            if str(parsed) != operation_key or parsed.int == 0:
                raise ValueError()
        except (ValueError, TypeError, AttributeError):
            raise UserError('Invalid checkout operation.') from None
        normalized = self._mobile_normalize(partner_id, lines)
        identity = [partner_id, normalized]
        if accepted_signature is not None:
            if not isinstance(accepted_signature, str) or len(accepted_signature) != 64 or any(
                    char not in '0123456789abcdef' for char in accepted_signature):
                raise UserError('Invalid accepted price.')
            identity.append(accepted_signature)
        fingerprint = hashlib.sha256(json.dumps(identity).encode()).hexdigest()
        existing = self.search([('partner_id', '=', partner_id), ('mobile_operation_key', '=', operation_key)], limit=1)
        if existing:
            if existing.partner_id.id != partner_id or existing.mobile_cart_hash != fingerprint:
                raise CheckoutConflict('Checkout operation conflicts with its original request.')
            return {'status': 'confirmed', 'id': existing.id, 'state': existing.state}
        partner, products = self._mobile_products(partner_id, normalized)
        # Fail fast instead of letting two checkout transactions reserve from the
        # same snapshot. Use Odoo's ORM locking; never update stock tables here.
        if set(products.try_lock_for_update(allow_referencing=True).ids) != set(products.ids):
            raise CheckoutBusy('Stock is being updated. Retry this checkout operation.')
        quants = self.env['stock.quant'].search([
            ('product_id', 'in', products.filtered('is_storable').ids),
            ('location_id.usage', '=', 'internal'),
            ('company_id', '=', self.env.company.id),
        ])
        if set(quants.try_lock_for_update(allow_referencing=True).ids) != set(quants.ids):
            raise CheckoutBusy('Stock is being updated. Retry this checkout operation.')
        order = self.create({**self._mobile_values(partner_id, normalized),
            'client_order_ref': f'mobile:{partner.ref.removeprefix("mobile-buyer:")}:{operation_key}',
            'mobile_operation_key': operation_key,
            'mobile_cart_hash': fingerprint,
        })
        if accepted_signature is not None and order._mobile_price()['signature'] != accepted_signature:
            raise CheckoutPriceChanged('Accept the updated price before confirming.')
        order.action_confirm()
        if accepted_signature is not None and order._mobile_price()['signature'] != accepted_signature:
            raise CheckoutPriceChanged('Accept the updated price before confirming.')
        pickings = order.picking_ids.filtered(lambda picking: picking.state not in ('done', 'cancel'))
        if pickings:
            pickings.action_assign()
        for line in order.order_line.filtered(lambda line: line.product_id.is_storable):
            moves = line.move_ids.filtered(lambda move: move.state != 'cancel')
            if not moves or any(move.state != 'assigned' for move in moves):
                raise UserError('Insufficient stock to reserve this order.')
        return {'status': 'confirmed', 'id': order.id, 'state': order.state}
