from datetime import datetime, timedelta
from odoo import api, fields, models
from odoo.exceptions import AccessError, UserError


class SaleOrder(models.Model):
    _inherit = 'sale.order'

    @api.private
    def _mobile_owner_domain(self, partner_id):
        if not self.env.user.has_group('sales_team.group_sale_salesman'):
            raise AccessError('Mobile history requires a sales integration account.')
        if type(partner_id) is not int or partner_id <= 0:
            raise UserError('Invalid buyer.')
        partner = self.env['res.partner'].search([('id', '=', partner_id)], limit=1)
        if not partner or not partner.ref or not partner.ref.startswith('mobile-buyer:'):
            raise UserError('Buyer association is not ready.')
        owner = partner.ref.removeprefix('mobile-buyer:')
        # owner is server-generated; escape LIKE metacharacters defensively.
        prefix = f'mobile:{owner}:'.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_')
        return [('partner_id', '=', partner_id), ('client_order_ref', '=like', prefix + '%')]

    @api.model
    def mobile_order_history(self, partner_id, offset=0, limit=20, issued_from=None, issued_before=None, reference=None, state=None):
        domain = self._mobile_owner_domain(partner_id)
        if type(offset) is not int or not 0 <= offset <= 10000 or type(limit) is not int or not 1 <= limit <= 50:
            raise UserError('Invalid history pagination.')
        start = self._mobile_history_date(issued_from)
        before = self._mobile_history_date(issued_before)
        now = fields.Datetime.now()
        if (start and start > now) or (before and before > now + timedelta(days=1)) or (start and before and start >= before):
            raise UserError('Invalid history interval.')
        if start:
            domain.append(('date_order', '>=', start))
        if before:
            domain.append(('date_order', '<', before))
        if reference is not None:
            if not isinstance(reference, str) or len(reference) > 64 or any(ord(char) < 32 or 127 <= ord(char) <= 159 for char in reference):
                raise UserError('Invalid history reference.')
            reference = reference.strip()
            if reference:
                literal = reference.replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_')
                domain.append(('name', '=ilike', '%' + literal + '%'))
        if state is not None:
            if state not in ('draft', 'sent', 'sale', 'cancel'):
                raise UserError('Invalid history state.')
            domain.append(('state', '=', state))
        orders = self.search(domain, offset=offset, limit=limit, order='date_order desc, id desc')
        return {'items': [order._mobile_summary() for order in orders], 'total_count': self.search_count(domain)}

    @api.private
    def _mobile_history_date(self, value):
        if value is None:
            return None
        if not isinstance(value, str):
            raise UserError('Invalid history date.')
        try:
            result = datetime.strptime(value, '%Y-%m-%d %H:%M:%S')
            if fields.Datetime.to_string(result) != value:
                raise ValueError()
            return result
        except ValueError as error:
            raise UserError('Invalid history date.') from error

    @api.model
    def mobile_order_detail(self, partner_id, order_id):
        domain = self._mobile_owner_domain(partner_id)
        if type(order_id) is not int or order_id <= 0:
            raise UserError('Invalid order.')
        order = self.search(domain + [('id', '=', order_id)], limit=1)
        if not order:
            return None
        result = order._mobile_summary()
        result.update({
            'untaxed': order.amount_untaxed, 'tax': order.amount_tax,
            'lines': [{
                'product_id': line.product_id.id, 'name': line.name or line.product_id.display_name,
                'quantity': line.product_uom_qty, 'unit_price': line.price_unit,
                'discount_percent': line.discount, 'subtotal': line.price_subtotal,
                'tax': line.currency_id.round(line.price_tax), 'total': line.price_total,
            } for line in order.order_line if not line.display_type and line.product_id],
            'transfers': [{'reference': picking.name, 'state': picking.state} for picking in order.picking_ids],
        })
        return result

    @api.private
    def _mobile_summary(self):
        self.ensure_one()
        first_line = self.order_line.filtered(lambda line: not line.display_type and line.product_id)[:1]
        return {
            'id': self.id, 'reference': self.name, 'state': self.state,
            'issued_at': fields.Datetime.to_string(self.date_order).replace(' ', 'T') + 'Z',
            'currency': self.currency_id.name, 'total': self.amount_total,
            'invoice_state': self.invoice_status,
            'delivery_state': self._mobile_delivery_state(),
            'preview_product_id': first_line.product_id.id or None,
        }

    @api.private
    def _mobile_delivery_state(self):
        self.ensure_one()
        if self.state != 'sale':
            return None
        if self.delivery_status != 'full':
            return self.delivery_status or None
        # A closed shipment may include a cancelled backorder.
        stock_lines = self.order_line.filtered(
            lambda line: line.qty_delivered_method == 'stock_move' and line.product_uom_qty > 0
        )
        if stock_lines and all(
            line.product_uom_id.compare(line.qty_delivered, line.product_uom_qty) >= 0
            for line in stock_lines
        ):
            return 'full'
        if any(line.product_uom_id.compare(line.qty_delivered, 0) > 0 for line in stock_lines):
            return 'partial'
        return None
