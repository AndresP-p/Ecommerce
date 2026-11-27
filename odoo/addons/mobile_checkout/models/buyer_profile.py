from unicodedata import category
from uuid import UUID

from odoo import api, models
from odoo.exceptions import AccessError, UserError


class ResPartner(models.Model):
    _inherit = 'res.partner'

    @api.model
    def mobile_update_buyer_name(self, partner_id, owner_id, name):
        if not self.env.user.has_group('sales_team.group_sale_salesman'):
            raise AccessError('Mobile profile updates require a sales integration account.')
        if type(partner_id) is not int or partner_id <= 0:
            raise UserError('Invalid buyer.')
        try:
            if not isinstance(owner_id, str) or str(UUID(owner_id)) != owner_id:
                raise ValueError()
        except ValueError:
            raise UserError('Invalid buyer.') from None
        if (not isinstance(name, str) or not name.strip() or len(name) > 120
                or any(category(character) == 'Cc' for character in name)):
            raise UserError('Invalid buyer name.')

        partner = self.search([
            ('id', '=', partner_id),
            ('ref', '=', f'mobile-buyer:{owner_id}'),
        ], limit=1)
        if not partner:
            raise UserError('Buyer association is not ready.')
        normalized = name.strip()
        if partner.name != normalized:
            return partner.write({'name': normalized})
        partner.check_access('write')
        return True
