from hashlib import sha256

from odoo import api, fields, models
from odoo.tools.binary import BinaryBytes
from odoo.exceptions import AccessError, ValidationError

from .image_normalization import normalize_catalog_image
from .publication_policy import is_new_publication


def _validate_uploaded_image(value):
    if not value:
        return
    try:
        normalize_catalog_image(value.content)
    except ValueError as error:
        raise ValidationError(
            'No se pudo preparar la fotografía. Usa un archivo JPG, PNG o WebP válido, '
            'de hasta 16 MiB y 50 megapíxeles. Conserva el original e intenta otra fotografía.'
        ) from error


class MobileProductCategory(models.Model):
    _inherit = 'product.category'

    mobile_product_template_ids = fields.One2many('product.template', 'categ_id')


class ProductCatalog(models.Model):
    _inherit = 'product.product'

    mobile_catalog_primary = fields.Boolean(
        compute='_compute_mobile_catalog_primary', store=True, compute_sudo=True)
    _mobile_catalog_primary_id_idx = models.Index(
        '(id) WHERE active AND mobile_catalog_primary')

    @api.depends('active', 'product_tmpl_id.product_variant_ids',
                 'product_tmpl_id.product_variant_ids.active')
    def _compute_mobile_catalog_primary(self):
        first_by_template = {
            template.id: min(template.product_variant_ids.ids, default=0)
            for template in self.product_tmpl_id.with_context(active_test=True)
        }
        for product in self:
            product.mobile_catalog_primary = (
                product.active and product.id == first_by_template.get(product.product_tmpl_id.id))

    mobile_gallery_image_ids = fields.Json(compute='_compute_mobile_gallery_image_ids', compute_sudo=False)

    def _compute_mobile_gallery_image_ids(self):
        for product in self:
            product.mobile_gallery_image_ids = (
                product.product_tmpl_id.sudo().mobile_gallery_ids[:12].ids
                if product.active and product.sale_ok
                and self.env.user.has_group('sales_team.group_sale_salesman') else []
            )

    @api.model
    def mobile_gallery_image(self, product_id, photo_id):
        if not self.env.user.has_group('sales_team.group_sale_salesman'):
            raise AccessError('Mobile gallery requires a sales integration account.')
        if any(type(value) is not int or value <= 0 for value in (product_id, photo_id)):
            return []
        product = self.search([('id', '=', product_id), ('active', '=', True), ('sale_ok', '=', True)], limit=1)
        if not product or photo_id not in product.mobile_gallery_image_ids:
            return []
        return self.env['mobile.product.gallery.image'].sudo().search_read(
            [('id', '=', photo_id), ('product_tmpl_id', '=', product.product_tmpl_id.id)],
            ['id', 'mobile_image_512'], limit=1)

    mobile_variant_attributes = fields.Json(compute='_compute_mobile_variant_attributes', compute_sudo=False)

    @api.depends('product_template_attribute_value_ids',
                 'product_template_attribute_value_ids.attribute_id.name',
                 'product_template_attribute_value_ids.product_attribute_value_id.name')
    def _compute_mobile_variant_attributes(self):
        for product in self:
            product.mobile_variant_attributes = [
                {'attributeId': value.attribute_id.id, 'attribute': value.attribute_id.name,
                 'valueId': value.product_attribute_value_id.id, 'value': value.product_attribute_value_id.name}
                for value in product.product_template_attribute_value_ids.sorted(
                    lambda value: (value.attribute_id.sequence, value.attribute_id.id))]

    mobile_image_revision = fields.Char(
        compute='_compute_mobile_image_revision', compute_sudo=False)
    mobile_image_512 = fields.Binary(
        compute='_compute_mobile_image_512', compute_sudo=False)

    @api.constrains('image_variant_1920')
    def _check_mobile_variant_upload(self):
        for product in self:
            _validate_uploaded_image(product.image_variant_1920)

    @api.depends('image_1920', 'image_variant_1920', 'product_tmpl_id.image_1920')
    def _compute_mobile_image_512(self):
        for product in self:
            original = product.image_1920
            product.mobile_image_512 = (
                BinaryBytes(normalize_catalog_image(original.content)) if original else False)

    @api.depends('write_date', 'product_tmpl_id.write_date')
    def _compute_mobile_image_revision(self):
        # Preserve microseconds: the JSON datetime formatter uses whole seconds.
        # Reading timestamps avoids fetching every image with a catalog page.
        for product in self:
            dates = (product.write_date, product.product_tmpl_id.write_date)
            material = 'mobile-media-v2|' + '|'.join(date.isoformat(timespec='microseconds') if date else ''
                                for date in dates)
            product.mobile_image_revision = sha256(material.encode('ascii')).hexdigest()


class ProductTemplateMedia(models.Model):
    _inherit = 'product.template'

    mobile_published_at = fields.Datetime(
        string='Primera publicación comercial', copy=False,
        help='Fecha explícita para el distintivo Nuevo. No programa ni oculta el producto.')
    mobile_gallery_ids = fields.One2many('mobile.product.gallery.image', 'product_tmpl_id', string='Fotos adicionales')
    mobile_new_days = fields.Integer(string='Días como novedad', default=30)
    mobile_is_new = fields.Boolean(compute='_compute_mobile_is_new', compute_sudo=False)

    @api.constrains('mobile_new_days')
    def _check_mobile_new_days(self):
        for template in self:
            if not 0 <= template.mobile_new_days <= 365:
                raise ValidationError('La duración de novedad debe estar entre 0 y 365 días. Usa 0 para desactivar.')

    @api.depends('mobile_published_at', 'mobile_new_days', 'sale_ok', 'active')
    def _compute_mobile_is_new(self):
        now = fields.Datetime.now()
        for template in self:
            template.mobile_is_new = bool(template.sale_ok and template.active and is_new_publication(
                template.mobile_published_at, template.mobile_new_days, now))

    @api.constrains('image_1920')
    def _check_mobile_template_upload(self):
        for template in self:
            _validate_uploaded_image(template.image_1920)

class ProductGalleryImage(models.Model):
    _name = 'mobile.product.gallery.image'
    _description = 'Fotografía adicional del producto'
    _order = 'sequence, id'

    name = fields.Char(string='Descripción', required=True)
    sequence = fields.Integer(default=10)
    product_tmpl_id = fields.Many2one('product.template', required=True, ondelete='cascade', index=True)
    image_1920 = fields.Image(string='Fotografía', max_width=1920, max_height=1920, required=True)
    mobile_image_512 = fields.Binary(compute='_compute_mobile_image', compute_sudo=False)

    @api.constrains('image_1920')
    def _check_image(self):
        for photo in self:
            _validate_uploaded_image(photo.image_1920)

    @api.depends('image_1920')
    def _compute_mobile_image(self):
        for photo in self:
            original = photo.image_1920
            photo.mobile_image_512 = BinaryBytes(normalize_catalog_image(original.content)) if original else False
