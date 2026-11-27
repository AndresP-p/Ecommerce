"""Native ORM upload acceptance with generated pixels, always rolled back."""
import json
from api_test_server import ROOT
from odoo_test_fixture import fixture_shell


def main():
    output = fixture_shell('''
import io, json
from PIL import Image, WebPImagePlugin
from odoo.tools.binary import BinaryBytes
from odoo.exceptions import ValidationError
Image.init()
product = env['product.template'].create({'name': 'Image upload acceptance (rolled back)', 'sale_ok': False})
results = []
stage = 'begin'
observed = None
try:
    for name, fmt, size, rotate in [
        ('landscape JPEG', 'JPEG', (1600, 900), False),
        ('portrait PNG', 'PNG', (900, 1600), False),
        ('transparent PNG', 'PNG', (1600, 900), False),
        ('square WebP', 'WEBP', (1200, 1200), False),
        ('camera EXIF rotation', 'JPEG', (1600, 900), True),
    ]:
        stage = name + ': encode'
        mode = 'RGBA' if name == 'transparent PNG' else 'RGB'
        image = Image.new(mode, size, (40, 80, 120, 80) if mode == 'RGBA' else (40, 80, 120))
        source = io.BytesIO()
        options = {}
        if rotate:
            exif = Image.Exif()
            exif[274] = 6
            options['exif'] = exif
        image.save(source, format=fmt, **options)
        stage = name + ': ORM write'
        product.write({'image_1920': BinaryBytes(source.getvalue())})
        stage = name + ': decode derivative'
        derivative = product.product_variant_id.mobile_image_512.content
        with Image.open(io.BytesIO(derivative)) as decoded:
            stage = name + ': verify derivative'
            decoded.load()
            expected = tuple(reversed(size)) if rotate else size
            observed = {'width': decoded.width, 'height': decoded.height, 'format': decoded.format, 'expected': expected}
            ratio = expected[0] / expected[1]
            assert max(decoded.size) <= 512 and abs(decoded.width / decoded.height - ratio) < .01
            assert decoded.format in ('JPEG', 'PNG', 'WEBP')
            assert decoded.getexif().get(274, 1) == 1
            assert len(derivative) <= 512 * 1024
            if mode == 'RGBA':
                assert decoded.convert('RGBA').getpixel((0, 0))[3] < 255
            results.append({'case': name, 'format': decoded.format, 'width': decoded.width,
                            'height': decoded.height, 'bytes': len(derivative)})
    stage = 'unsupported vector upload must give validation error'
    for record, field in [(product, 'image_1920'), (product.product_variant_id, 'image_variant_1920')]:
        before = record[field].content if record[field] else None
        rejected = False
        try:
            with env.cr.savepoint():
                record.write({field: BinaryBytes(b'<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>')})
        except ValidationError:
            rejected = True
        assert rejected
        assert (record[field].content if record[field] else None) == before
    print('UPLOAD_ACCEPTANCE:' + json.dumps({'cases': results, 'unsupported_upload_rejected': True, 'failed_upload_preserves_previous_image': True, 'scope': 'ORM upload and derivative only',
                                           'admin_browser_upload_verified': False}))
except Exception as error:
    print('UPLOAD_ACCEPTANCE:' + json.dumps({'cases': results, 'failure_stage': stage, 'observed': observed,
                                           'error_type': type(error).__name__}))
finally:
    env.cr.rollback()
''')
    line = next(value for value in output.splitlines() if value.startswith('UPLOAD_ACCEPTANCE:'))
    result = json.loads(line.removeprefix('UPLOAD_ACCEPTANCE:'))
    (ROOT / 'artifacts/odoo-image-upload-acceptance.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print(json.dumps(result, indent=2))
    assert 'failure_stage' not in result, 'Native image upload acceptance failed; inspect the labelled stage.'


if __name__ == '__main__':
    main()
