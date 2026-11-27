"""Run explicitly in the Odoo image; no ORM writes or test products."""
import importlib.util
import io
from pathlib import Path
import unittest

from PIL import Image, WebPImagePlugin

spec = importlib.util.spec_from_file_location('catalog_image_normalization',
    Path(__file__).resolve().parents[1] / 'models' / 'image_normalization.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ImageNormalizationTests(unittest.TestCase):
    def source(self, fmt, size, alpha=False, rotate=False):
        image = Image.new('RGBA' if alpha else 'RGB', size,
                          (30, 80, 120, 80) if alpha else (30, 80, 120))
        output = io.BytesIO()
        options = {}
        if rotate:
            exif = Image.Exif()
            exif[274] = 6
            options['exif'] = exif
        image.save(output, format=fmt, **options)
        return output.getvalue()

    def test_formats_preserve_proportions_and_have_bounded_derivative(self):
        for fmt in ('JPEG', 'PNG', 'WEBP'):
            for size in ((1600, 900), (900, 1600), (100, 100)):
                with self.subTest(fmt=fmt, size=size):
                    result = module.normalize_catalog_image(self.source(fmt, size))
                    with Image.open(io.BytesIO(result)) as image:
                        self.assertLessEqual(max(image.size), min(512, max(size)))
                        self.assertAlmostEqual(image.width / image.height, size[0] / size[1], delta=.01)
                        self.assertEqual(image.format, 'WEBP')
                    self.assertLessEqual(len(result), 512 * 1024)

    def test_transparency_and_camera_orientation_are_preserved(self):
        for fmt in ('PNG', 'WEBP'):
            with Image.open(io.BytesIO(module.normalize_catalog_image(self.source(fmt, (900, 1600), alpha=True)))) as image:
                self.assertLess(image.convert('RGBA').getpixel((0, 0))[3], 255)
        with Image.open(io.BytesIO(module.normalize_catalog_image(self.source('JPEG', (1600, 900), rotate=True)))) as image:
            self.assertGreater(image.height, image.width)
            self.assertNotIn(274, image.getexif())

    def test_corrupt_vector_and_oversized_input_are_rejected(self):
        for source in (b'not an image', b'<svg></svg>', b'x' * (16 * 1024 * 1024 + 1)):
            with self.assertRaises(ValueError):
                module.normalize_catalog_image(source)


if __name__ == '__main__':
    unittest.main()
