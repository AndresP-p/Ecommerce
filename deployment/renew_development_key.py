"""Manual renewal of the restricted local Odoo key; never runs on project open."""
import json
import subprocess
from api_test_server import ROOT


def main():
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument('--persistent', action='store_true')
    persistent = parser.parse_args().persistent
    target=ROOT/'.local/odoo-integration.json'
    credentials=json.loads(target.read_text())
    user_id=credentials['user_id']
    if type(user_id) is not int or user_id<=0:
        raise RuntimeError('Invalid local integration identity.')
    code="""
import json,datetime
user=env['res.users'].browse(USER_ID).exists()
if not user or user.login!='ecommerce.integration':
    raise RuntimeError('Integration identity mismatch')
expiry=None if PERSISTENT else datetime.datetime.now(datetime.UTC).replace(tzinfo=None)+datetime.timedelta(days=1)
key=env['res.users.apikeys'].with_user(user).sudo()._generate('rpc','Local development renewal',expiry)
env.cr.commit()
print('RENEWAL:'+json.dumps({'key':key,'expires_at':expiry.isoformat()+'Z' if expiry else None}))
""".replace('USER_ID',str(user_id)).replace('PERSISTENT', str(persistent))
    result=subprocess.run(['docker','compose','-f','deployment/compose.yaml','exec','-T','odoo',
        'odoo','shell','--config=/run/secrets/odoo_config','--no-http','--log-level=error',
        '--addons-path=/usr/lib/python3/dist-packages/odoo/addons,/mnt/extra-addons'],
        input=code,text=True,capture_output=True,cwd=ROOT,timeout=90)
    if result.returncode:
        raise RuntimeError('Key renewal failed; raw diagnostics deliberately withheld.')
    values=json.loads(next(line[8:] for line in result.stdout.splitlines() if line.startswith('RENEWAL:')))
    credentials.update(values)
    temporary=target.with_suffix('.new')
    temporary.write_text(json.dumps(credentials),encoding='utf-8')
    temporary.replace(target)
    print('Restricted local development key renewed. Expiration: ' + (values['expires_at'] or 'none') + '.')


if __name__=='__main__':
    main()
