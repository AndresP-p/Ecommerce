"""Verify profile synchronization survives an Odoo rejection and API restart."""
import argparse
import json
import secrets
import sqlite3
import tempfile
from contextlib import ExitStack, closing
from pathlib import Path
from time import monotonic, sleep
from uuid import uuid4

from api_test_server import ROOT, api_server, json_request
from check_quote_api import remove_test_contact


def wait_until(check, seconds, message):
    deadline = monotonic() + seconds
    while monotonic() < deadline:
        if check():
            return
        sleep(0.5)
    raise AssertionError(message)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--entry', required=True, type=lambda value: Path(value).resolve())
    args = parser.parse_args()
    key = json.loads((ROOT / '.local/odoo-integration.json').read_text())['key']
    database = 'ecommerce_odoo'
    credentials = {
        'email': f'profile-recovery-{uuid4()}@example.test',
        'password': secrets.token_urlsafe(20) + 'Aa1!',
    }

    with tempfile.TemporaryDirectory(prefix='buyer-name-recovery-') as directory, ExitStack() as cleanup:
        state = Path(directory)

        def queued(owner_id):
            with closing(sqlite3.connect(state / 'buyers.db')) as db:
                return db.execute(
                    'SELECT RetryAfterUtcTicks FROM BuyerNameUpdates WHERE OwnerId = ?',
                    (owner_id,),
                ).fetchone()

        def contacts(contact_reference):
            status, result = json_request(
                'http://127.0.0.1:18069/json/2/res.partner/search_read',
                {'domain': [['ref', '=', contact_reference]], 'fields': ['id', 'name', 'email'], 'limit': 2},
                key, database,
            )
            assert status == 200
            return result

        with api_server(18159, 'profile-before-outage.log', key, database, args.entry,
                        state_directory=state) as base:
            assert json_request(base + '/api/auth/register', {**credentials, 'name': 'Nombre inicial'})[0] == 200
            status, session = json_request(base + '/api/auth/login', credentials)
            assert status == 200
            token = session['accessToken']
            status, profile = json_request(base + '/api/auth/me', token=token)
            assert status == 200
            owner = profile['id']
            reference = 'mobile-buyer:' + owner
            cleanup.callback(remove_test_contact, reference, credentials['email'])
            original = contacts(reference)
            assert len(original) == 1 and original[0]['name'] == 'Nombre inicial'

        with api_server(18159, 'profile-odoo-rejected.log', 'recovery-invalid-key', database, args.entry,
                        state_directory=state) as base:
            update_url = base + '/api/auth/me'
            status, session = json_request(base + '/api/auth/login', credentials)
            assert status == 200
            token = session['accessToken']
            for name in ('Nombre intermedio', 'Nombre final'):
                assert json_request(update_url, {'name': name}, token, method='PATCH') == (
                    200, {**profile, 'name': name})
            new_account = {**credentials, 'email': f'profile-new-{uuid4()}@example.test'}
            assert json_request(base + '/api/auth/register', {**new_account, 'name': 'Nueva compradora'})[0] == 200
            status, new_session = json_request(base + '/api/auth/login', new_account)
            assert status == 200
            status, new_profile = json_request(update_url, token=new_session['accessToken'])
            assert status == 200 and new_profile['name'] == 'Nueva compradora'
            new_owner = new_profile['id']
            new_reference = 'mobile-buyer:' + new_owner
            cleanup.callback(remove_test_contact, new_reference, new_account['email'])
            assert queued(new_owner) is not None, 'Registration must queue provisioning even when Odoo rejects it.'
            wait_until(lambda: (queued(owner) or (0,))[0] > 0, 20, 'The worker did not schedule a retry.')
            assert contacts(reference) == original
            assert contacts(new_reference) == []

        assert queued(owner) is not None
        with api_server(18159, 'profile-after-outage.log', key, database, args.entry,
                        state_directory=state):
            wait_until(lambda: queued(owner) is None and queued(new_owner) is None, 75,
                       'The recovered worker did not acknowledge both deliveries.')
            assert contacts(reference) == [{**original[0], 'name': 'Nombre final'}]
            created = contacts(new_reference)
            assert len(created) == 1
            assert created[0]['name'] == 'Nueva compradora' and created[0]['email'] == new_account['email']

    print('PASS: registration and two edits survived Odoo rejection and API restart; both contacts match.')


if __name__ == '__main__':
    main()
