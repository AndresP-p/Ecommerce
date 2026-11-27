#!/usr/bin/env python3
"""
Herramienta de Administracion del Catalogo de Calzado para Odoo ERP y Mobile App.

Permite al administrador / comerciante:
1. Listar productos, categorias y stock en tiempo real.
2. Crear nuevas categorias de calzado (ej. "Zapatos Casuales", "Botas de Cuero", "Mocasines").
3. Agregar nuevos productos con precio, descripcion, stock inicial y fotografia optimizada.
4. Auto-optimizar fotografias mediante optimize_product_photo (auto-encuadre 1:1, sin distorsion,
   resalte de texturas de cuero, sin EXIF, tamano WebP/JPEG estandarizado).
5. Actualizar el inventario de pares disponibles (stock.quant).
6. Verificar el estado de sincronizacion entre Odoo ERP y la API ASP.NET Core (puerto 18083).
"""

import argparse
import base64
import json
import os
import sys
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import URLError

DEPLOYMENT_DIR = Path(__file__).resolve().parent
ROOT_DIR = DEPLOYMENT_DIR.parent
sys.path.insert(0, str(DEPLOYMENT_DIR))

from odoo_test_fixture import fixture_shell
from optimize_product_photo import optimize_product_photo


def get_categories():
    code = """
import json
categories = env['product.category'].search_read([], ['id', 'name', 'display_name', 'parent_id'], order='id asc')
print('CATEGORIES:' + json.dumps(categories))
env.cr.rollback()
"""
    output = fixture_shell(code)
    line = next(line for line in output.splitlines() if line.startswith('CATEGORIES:'))
    return json.loads(line.removeprefix('CATEGORIES:'))


def get_products():
    code = """
import json
products = env['product.product'].search_read(
    [('active', '=', True)],
    ['id', 'name', 'default_code', 'lst_price', 'categ_id', 'product_tmpl_id',
     'mobile_image_revision', 'mobile_is_new', 'free_qty', 'is_storable', 'description_sale'],
    order='id asc'
)
# Sanitize categ_id and product_tmpl_id tuples
for p in products:
    if p.get('categ_id') and isinstance(p['categ_id'], (list, tuple)):
        p['category_name'] = p['categ_id'][1]
        p['category_id'] = p['categ_id'][0]
    else:
        p['category_name'] = 'Sin categoria'
        p['category_id'] = None
    if p.get('product_tmpl_id') and isinstance(p['product_tmpl_id'], (list, tuple)):
        p['template_id'] = p['product_tmpl_id'][0]
print('PRODUCTS:' + json.dumps(products))
env.cr.rollback()
"""
    output = fixture_shell(code)
    line = next(line for line in output.splitlines() if line.startswith('PRODUCTS:'))
    return json.loads(line.removeprefix('PRODUCTS:'))


def add_category(name: str):
    if not name or not name.strip():
        raise ValueError("El nombre de la categoria no puede estar vacio.")
    name = name.strip()
    code = f"""
import json
existing = env['product.category'].search([('name', '=', {name!r})], limit=1)
if existing:
    cat_id = existing.id
    created = False
else:
    new_cat = env['product.category'].create({{'name': {name!r}}})
    cat_id = new_cat.id
    created = True
env.cr.commit()
print('RESULT:' + json.dumps({{'id': cat_id, 'name': {name!r}, 'created': created}}))
"""
    output = fixture_shell(code)
    line = next(line for line in output.splitlines() if line.startswith('RESULT:'))
    return json.loads(line.removeprefix('RESULT:'))


def add_product(
    name: str,
    price: float,
    category_id: int,
    code: str = None,
    description: str = "",
    stock: int = 20,
    is_new: bool = True,
    image_path: str = None
):
    if not name or not name.strip():
        raise ValueError("El nombre del producto es obligatorio.")
    if price <= 0:
        raise ValueError("El precio debe ser un numero positivo.")

    # Si se pasa una imagen, optimizarla previamente con la herramienta especializada
    image_b64 = None
    if image_path and os.path.isfile(image_path):
        print(f"[*] Optimizando fotografia del producto con auto-encuadre 1:1...")
        temp_optimized = DEPLOYMENT_DIR / "temp_optimized_upload.jpg"
        meta = optimize_product_photo(
            input_path=image_path,
            output_path=str(temp_optimized),
            target_size=1024,
            padding_ratio=0.08,
            enhance_sharpness=1.25,
            enhance_contrast=1.05,
            quality=85
        )
        print(f"    - Dimensiones originales: {meta.get('original_size', 'N/A')}")
        print(f"    - Dimensiones optimizadas: {meta.get('target_size', 'N/A')}")
        print(f"    - Peso optimizado: {meta.get('output_bytes', 0)} bytes ({meta.get('savings_percent', 0)}% ahorro)")
        with open(temp_optimized, "rb") as f:
            image_b64 = base64.b64encode(f.read()).decode("ascii")
        try:
            temp_optimized.unlink(missing_ok=True)
        except OSError:
            pass

    import uuid
    product_code = code or f"ART-{uuid.uuid4().hex[:6].upper()}"

    script = f"""
import json
import base64
from odoo.tools.binary import BinaryBytes

categ = env['product.category'].browse({category_id})
if not categ.exists():
    raise ValueError('La categoria con ID {category_id} no existe.')

vals = {{
    'name': {name!r},
    'default_code': {product_code!r},
    'type': 'consu',
    'is_storable': True,
    'sale_ok': True,
    'active': True,
    'list_price': {price},
    'categ_id': {category_id},
    'description_sale': {description!r},
    'mobile_is_new': {is_new!r},
}}

product = env['product.product'].create(vals)
tmpl = product.product_tmpl_id

img_data = {repr(image_b64)}
if img_data:
    raw_bytes = base64.b64decode(img_data)
    tmpl.write({{'image_1920': BinaryBytes(raw_bytes)}})

if {stock} > 0:
    warehouse = env['stock.warehouse'].search([('company_id', '=', env.company.id)], limit=1)
    if warehouse:
        env['stock.quant']._update_available_quantity(product, warehouse.lot_stock_id, {stock})

env.cr.commit()

result = {{
    'product_id': product.id,
    'template_id': tmpl.id,
    'name': product.name,
    'code': product.default_code,
    'price': product.lst_price,
    'category': categ.name,
    'stock': {stock},
    'image_revision': product.mobile_image_revision
}}
print('PRODUCT_CREATED:' + json.dumps(result))
"""
    output = fixture_shell(script)
    line = next(line for line in output.splitlines() if line.startswith('PRODUCT_CREATED:'))
    return json.loads(line.removeprefix('PRODUCT_CREATED:'))


def update_stock(product_id: int, quantity: int):
    script = f"""
import json
product = env['product.product'].browse({product_id})
if not product.exists():
    raise ValueError('Producto con ID {product_id} no encontrado.')

warehouse = env['stock.warehouse'].search([('company_id', '=', env.company.id)], limit=1)
if not warehouse:
    raise ValueError('Almacen no configurado en la compania actual.')

current_qty = product.free_qty
delta = {quantity} - current_qty
env['stock.quant']._update_available_quantity(product, warehouse.lot_stock_id, delta)
env.cr.commit()

print('STOCK_UPDATED:' + json.dumps({{
    'product_id': product.id,
    'name': product.name,
    'previous_stock': current_qty,
    'new_stock': {quantity}
}}))
"""
    output = fixture_shell(script)
    line = next(line for line in output.splitlines() if line.startswith('STOCK_UPDATED:'))
    return json.loads(line.removeprefix('STOCK_UPDATED:'))


def upload_photo(product_id: int, image_path: str):
    if not os.path.isfile(image_path):
        raise FileNotFoundError(f"Archivo no encontrado: {image_path}")

    print(f"[*] Optimizando y encuadrando fotografia...")
    temp_optimized = DEPLOYMENT_DIR / "temp_optimized_upload.jpg"
    meta = optimize_product_photo(
        input_path=image_path,
        output_path=str(temp_optimized),
        target_size=1024,
        padding_ratio=0.08,
        enhance_sharpness=1.25,
        enhance_contrast=1.05,
        quality=85
    )
    with open(temp_optimized, "rb") as f:
        image_b64 = base64.b64encode(f.read()).decode("ascii")
    try:
        temp_optimized.unlink(missing_ok=True)
    except OSError:
        pass

    script = f"""
import json, base64
from odoo.tools.binary import BinaryBytes

product = env['product.product'].browse({product_id})
if not product.exists():
    raise ValueError('Producto con ID {product_id} no existe.')

raw_bytes = base64.b64decode({repr(image_b64)})
product.product_tmpl_id.write({{'image_1920': BinaryBytes(raw_bytes)}})
env.cr.commit()

print('PHOTO_UPLOADED:' + json.dumps({{
    'product_id': product.id,
    'name': product.name,
    'image_revision': product.mobile_image_revision
}}))
"""
    output = fixture_shell(script)
    line = next(line for line in output.splitlines() if line.startswith('PHOTO_UPLOADED:'))
    return json.loads(line.removeprefix('PHOTO_UPLOADED:'))


def check_sync():
    print("=== ESTADO DE SINCRONIZACION CATALOGO ODOO <-> API ASP.NET CORE ===")
    # 1. Consultar Odoo
    try:
        odoo_cats = get_categories()
        odoo_prods = get_products()
        print(f"[OK] Odoo ERP (Docker 18069): {len(odoo_cats)} categorias, {len(odoo_prods)} productos.")
    except Exception as e:
        print(f"[ERROR] No se pudo consultar Odoo: {e}")
        return False

    # 2. Consultar API ASP.NET Core
    api_url = "http://127.0.0.1:18083/api"
    try:
        req_cats = Request(f"{api_url}/categories", headers={"Accept": "application/json"})
        with urlopen(req_cats, timeout=5) as res:
            api_cats = json.loads(res.read().decode())

        req_prods = Request(f"{api_url}/products", headers={"Accept": "application/json"})
        with urlopen(req_prods, timeout=5) as res:
            api_prods = json.loads(res.read().decode())

        print(f"[OK] ASP.NET Core API (Puerto 18083): {len(api_cats)} categorias expuestas, {len(api_prods)} productos.")
        print(f"[OK] Sincronizacion activa: La app movil recibe instantaneamente los datos.")
        return True
    except URLError as e:
        print(f"[AVISO] API ASP.NET Core no disponible o iniciando en {api_url}: {e}")
        return False


def main():
    parser = argparse.ArgumentParser(description="Administrador del Catalogo de Calzado (Odoo ERP & App Movil)")
    subparsers = parser.add_subparsers(dest="command", help="Comando a ejecutar")

    # list-products
    subparsers.add_parser("list-products", help="Listar productos registrados en Odoo")

    # list-categories
    subparsers.add_parser("list-categories", help="Listar categorias disponibles")

    # add-category
    p_add_cat = subparsers.add_parser("add-category", help="Crear nueva categoria")
    p_add_cat.add_argument("--name", required=True, help="Nombre de la nueva categoria")

    # add-product
    p_add_prod = subparsers.add_parser("add-product", help="Agregar nuevo producto")
    p_add_prod.add_argument("--name", required=True, help="Nombre del calzado")
    p_add_prod.add_argument("--price", type=float, required=True, help="Precio en USD")
    p_add_prod.add_argument("--category-id", type=int, required=True, help="ID de la categoria")
    p_add_prod.add_argument("--code", default=None, help="Codigo de referencia (opcional)")
    p_add_prod.add_argument("--description", default="", help="Descripcion del producto")
    p_add_prod.add_argument("--stock", type=int, default=24, help="Pares disponibles iniciales")
    p_add_prod.add_argument("--not-new", action="store_true", help="No marcar como novedad")
    p_add_prod.add_argument("--image", default=None, help="Ruta de la fotografia a optimizar y subir")

    # update-stock
    p_stock = subparsers.add_parser("update-stock", help="Actualizar stock de pares de un producto")
    p_stock.add_argument("--product-id", type=int, required=True, help="ID del producto en Odoo")
    p_stock.add_argument("--quantity", type=int, required=True, help="Nueva cantidad de pares disponibles")

    # upload-photo
    p_photo = subparsers.add_parser("upload-photo", help="Optimizar y subir fotografia a un producto existente")
    p_photo.add_argument("--product-id", type=int, required=True, help="ID del producto en Odoo")
    p_photo.add_argument("--image", required=True, help="Ruta de la imagen de entrada")

    # sync-check
    subparsers.add_parser("sync-check", help="Verificar comunicacion entre Odoo y la API REST")

    args = parser.parse_args()

    if not args.command:
        parser.print_help()
        sys.exit(0)

    if args.command == "list-products":
        products = get_products()
        print(f"\n{'ID':<5} {'CODIGO':<14} {'PRECIO':<10} {'STOCK':<8} {'CATEGORIA':<20} {'NOMBRE'}")
        print("-" * 80)
        for p in products:
            code = p.get('default_code') or '-'
            price = f"${p.get('lst_price', 0):.2f}"
            stock = str(int(p.get('free_qty') or 0))
            cat = p.get('category_name') or '-'
            name = p.get('name') or ''
            print(f"{p['id']:<5} {code:<14} {price:<10} {stock:<8} {cat:<20} {name}")
        print(f"\nTotal: {len(products)} productos.")

    elif args.command == "list-categories":
        cats = get_categories()
        print(f"\n{'ID':<5} {'NOMBRE'}")
        print("-" * 35)
        for c in cats:
            print(f"{c['id']:<5} {c['name']}")
        print(f"\nTotal: {len(cats)} categorias.")

    elif args.command == "add-category":
        res = add_category(args.name)
        status = "creada exitosamente" if res.get('created') else "ya existia"
        print(f"[OK] Categoria '{res['name']}' (ID: {res['id']}) {status}.")

    elif args.command == "add-product":
        res = add_product(
            name=args.name,
            price=args.price,
            category_id=args.category_id,
            code=args.code,
            description=args.description,
            stock=args.stock,
            is_new=not args.not_new,
            image_path=args.image
        )
        print("\n[OK] Producto creado exitosamente en Odoo ERP:")
        print(json.dumps(res, indent=2))

    elif args.command == "update-stock":
        res = update_stock(args.product_id, args.quantity)
        print(f"[OK] Stock actualizado para '{res['name']}': {res['previous_stock']} -> {res['new_stock']} pares.")

    elif args.command == "upload-photo":
        res = upload_photo(args.product_id, args.image)
        print(f"[OK] Fotografia actualizada para '{res['name']}'. Nueva revision: {res['image_revision']}")

    elif args.command == "sync-check":
        check_sync()


if __name__ == "__main__":
    main()
