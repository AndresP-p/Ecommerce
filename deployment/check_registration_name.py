"""Verify registration through Kestrel using a disposable Identity database."""
import argparse
import secrets
import sqlite3
import tempfile
from contextlib import closing
from pathlib import Path

from api_test_server import api_server, json_request


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', type=Path, required=True)
    args = parser.parse_args()
    password = secrets.token_urlsafe(20) + 'Aa1!'
    email = 'registration-acceptance@example.test'
    with tempfile.TemporaryDirectory(prefix='registration-acceptance-') as path:
        state = Path(path)
        with api_server(18158, 'registration-name-kestrel.log',
                        entry=args.entry.resolve(), state_directory=state) as base:
            auth = base + '/api/auth'
            credentials = {'email': email, 'password': password}
            for invalid in (' ', 'Ana\nTorres', 'x' * 121):
                assert json_request(auth + '/register', {**credentials, 'name': invalid})[0] == 400
            valid = {**credentials, 'name': '  Ana María Torres  '}
            assert json_request(auth + '/register', valid)[0] == 200
            assert json_request(auth + '/register', {**valid, 'name': 'Otro nombre'})[0] == 400
            status, session = json_request(auth + '/login', credentials)
            assert status == 200
            status, buyer = json_request(auth + '/me', token=session['accessToken'])
            assert status == 200
            assert buyer['email'] == email
            assert buyer['name'] == 'Ana María Torres'
            assert json_request(auth + '/me')[0] == 401
            update = auth + '/me'
            assert json_request(update, {'name': 'Otro nombre'}, method='PATCH')[0] == 401
            for invalid in (None, ' ', 'Ana\nTorres', 'x' * 121):
                assert json_request(update, {'name': invalid}, session['accessToken'], method='PATCH')[0] == 400
            expected = {**buyer, 'name': 'Ana Torres'}
            for _ in range(2):
                assert json_request(update, {'name': '  Ana Torres  '}, session['accessToken'],
                                    method='PATCH') == (200, expected)
            assert json_request(update, token=session['accessToken']) == (200, expected)
            with closing(sqlite3.connect(state / 'buyers.db')) as database:
                rows = database.execute(
                    "SELECT ClaimValue FROM AspNetUserClaims WHERE UserId = ? AND ClaimType LIKE '%/givenname'",
                    (buyer['id'],),
                ).fetchall()
                assert rows == [('Ana Torres',)]
                pending = database.execute(
                    "SELECT OwnerId FROM BuyerNameUpdates WHERE OwnerId = ?", (buyer['id'],),
                ).fetchall()
                assert pending == [(buyer['id'],)], 'Pending Odoo update must survive a failed delivery'
    print('PASS: invalid names rejected, duplicate rejected, normalized name stored for authenticated buyer.')


if __name__ == '__main__':
    main()
