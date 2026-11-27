"""Create development-only secrets once, without printing or replacing them."""

from pathlib import Path
import secrets


def prepare() -> None:
    root = Path(__file__).resolve().parent.parent
    private = root / '.local'
    private.mkdir(exist_ok=True)
    for filename in ('postgres-admin.txt', 'odoo-database.txt', 'odoo-admin.txt'):
        path = private / filename
        if not path.exists():
            with path.open('x', encoding='utf-8', newline='\n') as output:
                output.write(secrets.token_urlsafe(36))

    config = private / 'odoo.conf'
    if not config.exists():
        master = secrets.token_urlsafe(36)
        password = (private / 'odoo-database.txt').read_text(encoding='utf-8')
        with config.open('x', encoding='utf-8', newline='\n') as output:
            output.write(
                '[options]\n'
                f'admin_passwd = {master}\n'
                'db_host = db\n'
                'db_user = ecommerce_odoo\n'
                f'db_password = {password}\n'
                'db_name = ecommerce_odoo\n'
                'dbfilter = ^ecommerce_odoo$\n'
                'list_db = False\n'
                'data_dir = /var/lib/odoo\n'
                'http_interface = 0.0.0.0\n'
            )
    print('Configuracion local preparada; secretos conservados sin mostrarlos.')


if __name__ == '__main__':
    prepare()
