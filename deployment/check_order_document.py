"""Read the labelled 120-line Flutter PDF fixture with an independent parser."""
import argparse
import json
from pathlib import Path

from pypdf import PdfReader


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('document', type=Path)
    args = parser.parse_args()
    reader = PdfReader(args.document, strict=True)
    assert len(reader.pages) > 1
    text = '\n'.join(page.extract_text() for page in reader.pages)
    # Readers reconstruct positioned spaces differently; preserve actual glyphs.
    normalized = ''.join(text.split())
    for index in range(120):
        label = f'Artículo número {index} con descripción y talla amplia'
        assert normalized.count(''.join(label.split())) == 1, f'Missing or duplicated fixture item {index}'
    for expected in ('S00042', 'Subtotal: 1200.00 USD', 'Impuestos: 180.00 USD',
                     'Total del pedido: 1380.00 USD', 'No es una factura fiscal.'):
        assert ''.join(expected.split()) in normalized, f'Missing fixture field: {expected}'
    for page in reader.pages:
        fonts = page['/Resources']['/Font'].get_object()
        assert fonts, 'No font resources'
        for font_reference in fonts.values():
            font = font_reference.get_object()
            descendants = font.get('/DescendantFonts')
            candidates = [entry.get_object() for entry in descendants] if descendants else [font]
            assert any('/FontFile2' in candidate['/FontDescriptor'].get_object()
                       for candidate in candidates), 'TrueType font is not embedded'
    print(json.dumps({'result': 'PASS', 'scope': 'synthetic document fixture',
                      'pages': len(reader.pages), 'items': 120,
                      'accented_text_preserved': True, 'fonts_embedded': True,
                      'server_totals_preserved': True}, ensure_ascii=False))


if __name__ == '__main__':
    main()
