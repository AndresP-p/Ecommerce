"""Manual Kestrel acceptance: useful correlation without user-input logging."""
import argparse
import json
import re
import time
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from uuid import uuid4
from api_test_server import ROOT, api_server


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--entry',type=Path)
    args=parser.parse_args()
    marker='PRIVATE-TEST-'+uuid4().hex
    log=ROOT/'artifacts/request-diagnostics-api.log'
    observations=[]
    with api_server(18155,log.name,entry=args.entry) as base:
        for path,status in (('/api/products?search='+marker,503),('/api/orders',401),('/'+marker,404)):
            request=Request(base+path,headers={'Authorization':'Bearer TOKEN-'+marker,'X-Correlation-ID':marker})
            try:
                response=urlopen(request,timeout=25)
            except HTTPError as error:
                response=error
            with response:
                response.read()
                assert response.code==status
                observations.append((status,response.headers.get('X-Correlation-ID')))
        ids=[identifier for _,identifier in observations if identifier]
        deadline=time.monotonic()+5
        while len(ids)==3 and time.monotonic()<deadline and not all(identifier in log.read_text(errors='replace') for identifier in ids):
            time.sleep(.05)
    text=log.read_text(errors='replace')
    assert marker not in text, 'Request log leaked search/path/header input'
    ids=[identifier for _,identifier in observations]
    assert all(identifier and re.fullmatch('[0-9a-f]{32}',identifier) for identifier in ids), 'Missing server-generated correlation'
    assert len(set(ids))==3
    records=[]
    for line in text.splitlines():
        try: records.append(json.loads(line))
        except json.JSONDecodeError: pass
    for expected,identifier in observations:
        matches=[row for row in records if row.get('EventId')==1000 and row.get('State',{}).get('CorrelationId')==identifier]
        assert len(matches)==1, 'Completed request must produce exactly one diagnostic event'
        state=matches[0]['State']
        assert state['StatusCode']==expected and state['DurationMilliseconds']>=0
        assert state['Operation'] in ('ListProducts','ListOwnOrders','Unmatched')
        assert matches[0]['LogLevel']==('Error' if expected>=500 else 'Information')
    print('PASS: real 503/401/404 diagnostics correlate to response, exclude private input, and do not classify normal authorization rejection as a server error.')


if __name__=='__main__':
    main()
