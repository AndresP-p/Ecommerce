"""Read-only local check: JSON-2 must reject a request without a bearer key."""
from urllib.error import HTTPError
from urllib.request import Request, urlopen

request = Request(
    'http://127.0.0.1:18069/json/2/product.product/search_read',
    data=b'{}',
    headers={'Content-Type': 'application/json', 'X-Odoo-Database': 'ecommerce_odoo'},
)
try:
    with urlopen(request, timeout=10):
        raise SystemExit('FAIL: anonymous JSON-2 request was accepted.')
except HTTPError as error:
    if error.code != 401:
        raise SystemExit(f'FAIL: expected 401, received {error.code}.') from None
    print('PASS: anonymous JSON-2 request rejected with 401.')
