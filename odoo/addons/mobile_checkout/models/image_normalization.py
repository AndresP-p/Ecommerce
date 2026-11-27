"""Bounded public raster derivative; originals stay under Odoo administration."""
from io import BytesIO

from PIL import Image, ImageOps, UnidentifiedImageError, WebPImagePlugin


def normalize_catalog_image(source):
    if not source or len(source) > 16 * 1024 * 1024:
        raise ValueError('Unsupported image size')
    try:
        with Image.open(BytesIO(source)) as original:
            if original.format not in ('JPEG', 'PNG', 'WEBP'):
                raise ValueError('Unsupported raster format')
            if original.width * original.height > 50_000_000:
                raise ValueError('Unsupported image resolution')
            image = ImageOps.exif_transpose(original)
            image.thumbnail((512, 512), Image.Resampling.LANCZOS)
            image = image.convert('RGBA' if 'A' in image.getbands() or 'transparency' in image.info else 'RGB')
            # Do not carry camera metadata (including location) into public media.
            image.info.clear()
            for quality in (85, 70, 50):
                output = BytesIO()
                image.save(output, format='WEBP', quality=quality, method=4)
                result = output.getvalue()
                if len(result) <= 512 * 1024:
                    return result
            raise ValueError('Derivative exceeds public media limit')
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError) as error:
        raise ValueError('Invalid raster image') from error
