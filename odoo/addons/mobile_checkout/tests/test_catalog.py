from datetime import datetime, timedelta
from unittest.mock import patch

from odoo.tests import TransactionCase, tagged


@tagged('post_install', '-at_install')
class TestCatalogRevision(TransactionCase):
    def test_revision_preserves_microseconds_and_template_changes(self):
        product = self.env['product.product'].create({'name': 'Image revision test'})
        first_date = datetime(2030, 1, 1, 12, 0, 0, 123456)
        with patch.object(type(self.env.cr), 'now', return_value=first_date):
            product.product_tmpl_id.write({'name': 'Revision baseline'})
        first = product.mobile_image_revision
        self.assertEqual(len(first), 64)
        self.assertEqual(product.mobile_image_revision, first)
        with patch.object(type(self.env.cr), 'now', return_value=first_date + timedelta(microseconds=1)):
            product.product_tmpl_id.write({'name': 'Template changed'})
        second = product.mobile_image_revision
        self.assertNotEqual(second, first)
        with patch.object(type(self.env.cr), 'now', return_value=first_date + timedelta(microseconds=2)):
            product.write({'default_code': 'VARIANT-CHANGED'})
        self.assertNotEqual(product.mobile_image_revision, second)
