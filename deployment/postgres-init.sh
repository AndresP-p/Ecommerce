#!/bin/sh
set -eu

# Initialization only: runtime Odoo never receives the PostgreSQL superuser secret.
odoo_password=$(cat /run/secrets/odoo_database)
psql --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" \
    --set=ON_ERROR_STOP=1 --set=odoo_password="$odoo_password" <<'SQL'
CREATE ROLE ecommerce_odoo LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD :'odoo_password';
ALTER DATABASE ecommerce_odoo OWNER TO ecommerce_odoo;
SQL
unset odoo_password
