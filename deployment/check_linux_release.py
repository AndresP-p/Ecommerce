"""Manual Linux bootstrap acceptance; no network, real ERP or production secrets."""
import argparse
import subprocess
import tempfile
from pathlib import Path
from uuid import uuid4

from data_protection_fixture import prepare_protection_state

ROOT = Path(__file__).resolve().parents[1]
IMAGE = 'mcr.microsoft.com/dotnet/aspnet@sha256:bfd912c83295ce66d4b706ebb8541b9f14259b0e76fbb88b2751f58ce2399d2e'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--release', type=Path, default=ROOT / 'artifacts/linux-contact')
    release = parser.parse_args().release.resolve()
    assert (release / 'api/ECommerce.WebApi.dll').is_file()
    assert (release / 'efbundle').read_bytes()[:4] == b'\x7fELF'
    with tempfile.TemporaryDirectory(prefix='ecommerce-linux-probe-') as temporary:
        private = Path(temporary)
        prepare_protection_state(private)
        script = r'''
set -eu
umask 077
mkdir /tmp/private
cp /fixture/test-key-* /tmp/private/
chmod 600 /tmp/private/*
cp /release/efbundle /tmp/efbundle
chmod 700 /tmp/efbundle
cd /tmp
./efbundle EnforceSingleUseRefresh
./efbundle >/tmp/migrate-first.log 2>&1 || { cat /tmp/migrate-first.log; exit 1; }
cat /tmp/migrate-first.log
grep -q 'Applying migration.*QueueBuyerNameUpdates' /tmp/migrate-first.log
./efbundle >/tmp/migrate-second.log 2>&1 || { cat /tmp/migrate-second.log; exit 1; }
cat /tmp/migrate-second.log
if grep -q 'Applying migration' /tmp/migrate-second.log; then exit 1; fi
cd /release/api
start_api() {
dotnet ECommerce.WebApi.dll >/tmp/api.log 2>&1 &
api_pid=$!
for attempt in {1..30}; do
  if (echo >/dev/tcp/127.0.0.1/5080) 2>/dev/null; then break; fi
  if ! kill -0 "$api_pid" 2>/dev/null; then cat /tmp/api.log; exit 1; fi
  sleep 1
done
exec 3<>/dev/tcp/127.0.0.1/5080
printf 'GET /health/live HTTP/1.1\r\nHost: api.example.test\r\nConnection: close\r\n\r\n' >&3
cat <&3 >/tmp/response
grep -q '200 OK' /tmp/response
grep -q '"status":"alive"' /tmp/response
exec 3<&-
exec 3>&-
exec 3<>/dev/tcp/127.0.0.1/5080
printf 'GET /health/ready HTTP/1.1\r\nHost: api.example.test\r\nConnection: close\r\n\r\n' >&3
cat <&3 >/tmp/readiness-response
grep -q '503 Service Unavailable' /tmp/readiness-response
grep -q '"status":"not_ready"' /tmp/readiness-response
exec 3<&-
exec 3>&-
}
stop_api() {
kill "$api_pid" 2>/dev/null || true
wait "$api_pid" 2>/dev/null || true
}
api_pid=''
trap 'if test -n "$api_pid"; then stop_api; fi' EXIT
start_api
test -n "$(find /tmp/private/keys -name 'key-*.xml' -print -quit)"
grep -q encryptedSecret /tmp/private/keys/*.xml
if grep -q '<masterKey' /tmp/private/keys/*.xml; then exit 1; fi
sha256sum /tmp/private/keys/*.xml >/tmp/keys-before
stop_api
start_api
stop_api
sha256sum /tmp/private/keys/*.xml >/tmp/keys-after
cmp /tmp/keys-before /tmp/keys-after
for shared in /tmp/private/test-key-encryption.pfx /tmp/private/test-key-password /tmp/private/keys; do
  chmod o+r "$shared"
  if dotnet ECommerce.WebApi.dll >/tmp/rejected.log 2>&1; then
    echo 'FAIL: shared key material was accepted'; exit 1
  fi
  grep -q 'must not grant group or other-user permissions' /tmp/rejected.log
  chmod o-r "$shared"
done
sha256sum /tmp/private/keys/*.xml >/tmp/keys-rejected
cmp /tmp/keys-before /tmp/keys-rejected
echo 'PASS: Production Linux bootstrap, completed migrations repeat without changes, encrypted keys outside release, internal health 200.'
echo 'PASS: the isolated container reports readiness 503 while its process remains alive.'
echo 'PASS: restart retains identical encrypted key files; shared certificate, password and key directory each reject startup without replacing keys.'
'''
        container = 'ecommerce-linux-probe-' + uuid4().hex
        command = ['docker', 'run', '--rm', '--name', container, '--network', 'none',
                   '--mount', f'type=bind,source={release},target=/release,readonly',
                   '--mount', f'type=bind,source={private},target=/fixture,readonly']
        settings = {
            'ASPNETCORE_ENVIRONMENT': 'Production',
            'ASPNETCORE_URLS': 'http://127.0.0.1:5080',
            'AllowedHosts': 'api.example.test',
            'Hosting__TrustedProxy': '127.0.0.1',
            'Odoo__BaseUrl': 'https://unavailable.example.test/',
            'Odoo__Database': 'synthetic-bootstrap-only',
            'Odoo__ApiKey': 'synthetic-not-a-real-key',
            'Identity__ConnectionString': 'Data Source=/tmp/buyers.db',
            'DataProtection__KeyDirectory': '/tmp/private/keys',
            'DataProtection__CertificatePath': '/tmp/private/test-key-encryption.pfx',
            'DataProtection__CertificatePasswordFile': '/tmp/private/test-key-password',
        }
        for name, value in settings.items():
            command.extend(['--env', f'{name}={value}'])
        command.extend([IMAGE, 'bash', '-c', script])
        try:
            subprocess.run(command, check=True, timeout=90)
        finally:
            # Also remove the test container if the CLI times out or is interrupted.
            subprocess.run(['docker', 'rm', '--force', container],
                           capture_output=True, timeout=20)


if __name__ == '__main__':
    main()
