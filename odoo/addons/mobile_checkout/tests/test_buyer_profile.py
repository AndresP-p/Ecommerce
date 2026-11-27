from uuid import uuid4

from odoo.exceptions import AccessError, UserError
from odoo.tests import TransactionCase, tagged


@tagged('post_install', '-at_install')
class TestBuyerProfile(TransactionCase):
    def test_updates_only_matching_contact(self):
        partners = self.env['res.partner']
        owner = str(uuid4())
        contact = partners.create({
            'ref': f'mobile-buyer:{owner}',
            'name': 'Original',
            'email': 'buyer@example.test',
        })
        unrelated = partners.create({'name': 'Unrelated'})

        with self.assertRaises(UserError):
            partners.mobile_update_buyer_name(unrelated.id, owner, 'Other')
        with self.assertRaises(UserError):
            partners.mobile_update_buyer_name(contact.id, owner, 'Ana\nTorres')
        with self.assertRaises(AccessError):
            partners.with_user(self.env.ref('base.public_user')).mobile_update_buyer_name(
                contact.id, owner, 'Other')

        for _ in range(2):
            self.assertTrue(partners.mobile_update_buyer_name(contact.id, owner, 'Ana Torres'))
        self.assertEqual(contact.name, 'Ana Torres')
        self.assertEqual(contact.email, 'buyer@example.test')
        self.assertEqual(unrelated.name, 'Unrelated')
