"""Render an explicit Caddy HTTPS configuration. Does not publish or edit DNS."""
import argparse
import ipaddress
from pathlib import Path
import re


def render_caddy(domain, contact, path_base=''):
    domain=domain.lower()
    labels=domain.split('.')
    if len(domain)>253 or len(labels)<2 or any(
            not re.fullmatch(r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?',label) for label in labels):
        raise ValueError('Use a DNS hostname without scheme, port or wildcard.')
    try:
        ipaddress.ip_address(domain)
    except ValueError:
        pass
    else:
        raise ValueError('Use the chosen public DNS hostname, not an IP address.')
    if not re.fullmatch(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',contact):
        raise ValueError('Use a plain certificate contact email address.')
    if len(path_base)>200 or not re.fullmatch(r'(?:/[A-Za-z0-9_-]+)*',path_base):
        raise ValueError('Use an empty prefix or path segments without a trailing slash.')
    template=Path(__file__).with_name('linux').joinpath('Caddyfile.template').read_text()
    return template.replace('__STORE_DOMAIN__',domain).replace('__ACME_EMAIL__',contact).replace('__STORE_PATH_BASE__',path_base)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--domain',required=True)
    parser.add_argument('--contact',required=True)
    parser.add_argument('--path-base',default='')
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args()
    result=render_caddy(args.domain,args.contact,args.path_base)
    # Avoid overwriting an existing deployment file without review.
    with args.output.open('x',encoding='utf-8',newline='\n') as output:
        output.write(result)
    print('HTTPS configuration prepared; DNS, server and certificate issuance remain external steps.')


if __name__=='__main__':
    main()
