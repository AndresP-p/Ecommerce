"""Shared black-box fixture: real API process, temporary technical database."""
import json
import os
import subprocess
import tempfile
import time
from contextlib import contextmanager
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
from data_protection_fixture import prepare_protection_state

ROOT = Path(__file__).resolve().parent.parent


def json_request(url, body=None, token=None, database=None, *, method=None):
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer '+token
    if database:
        headers['X-Odoo-Database'] = database
    request = Request(url, data=json.dumps(body).encode() if body is not None else None,
                      headers=headers, method=method)
    try:
        with urlopen(request, timeout=25) as response:
            content = response.read()
            return response.status, json.loads(content) if content else None
    except HTTPError as error:
        return error.code, None


@contextmanager
def api_server(port, log_name, odoo_key='unused', odoo_database='unused', entry=None, environment_name='Development', state_directory=None, process_started=None, extra_environment=None):
    with tempfile.TemporaryDirectory(prefix='ecommerce-api-') as temporary:
        state = Path(state_directory).resolve() if state_directory is not None else Path(temporary)
        environment = os.environ.copy()
        environment.update(prepare_protection_state(state))
        environment.update({
            'ASPNETCORE_ENVIRONMENT': environment_name, 'ASPNETCORE_URLS': f'http://127.0.0.1:{port}',
            'Odoo__BaseUrl': 'http://127.0.0.1:18069/' if environment_name=='Development' else 'https://odoo.example.invalid/', 'Odoo__Database': odoo_database,
            'Odoo__ApiKey': odoo_key, 'Identity__ConnectionString': 'Data Source='+str(state/'buyers.db'),
            'Identity__Initialize': 'true',
        })
        if extra_environment: environment.update(extra_environment)
        (ROOT/'artifacts').mkdir(exist_ok=True)
        with (ROOT/'artifacts'/log_name).open('w') as log:
            process = subprocess.Popen(['dotnet', str(entry or ROOT/'backend/src/ECommerce.WebApi/bin/Debug/net10.0/ECommerce.WebApi.dll')],
                                       env=environment, stdout=log, stderr=log)
            try:
                address = f'http://127.0.0.1:{port}'
                deadline = time.monotonic()+60
                while time.monotonic() < deadline:
                    if process.poll() is not None:
                        raise RuntimeError('API exited during startup; inspect local diagnostic log.')
                    try:
                        if json_request(address+'/health/live')[0] == 200:
                            break
                    except URLError:
                        pass
                    time.sleep(.25)
                else:
                    raise RuntimeError('API readiness deadline exceeded.')
                if process_started is not None: process_started(process.pid)
                yield address
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
