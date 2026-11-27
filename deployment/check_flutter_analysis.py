"""Manual official Dart analysis-server check with a project-owned cache."""
import json
import queue
import subprocess
import threading
import time
from pathlib import Path
from api_test_server import ROOT


def main():
    mobile=ROOT/'mobile'
    cache=ROOT/'artifacts/flutter-analysis-cache'
    cache.mkdir(parents=True,exist_ok=True)
    process=subprocess.Popen([r'C:\flutter_sdk\flutter\bin\cache\dart-sdk\bin\dart.exe',
        'language-server','--protocol=analyzer','--cache='+str(cache),
        '--packages='+str(mobile/'.dart_tool/package_config.json')],
        cwd=mobile,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,
        text=True,encoding='utf-8',creationflags=subprocess.CREATE_NO_WINDOW)
    messages=queue.Queue()
    def read():
        for line in process.stdout:
            try: messages.put(json.loads(line))
            except json.JSONDecodeError: pass
        messages.put({'closed':True})
    reader=threading.Thread(target=read,daemon=True)
    reader.start()
    errors={}
    responses=set()
    started=False
    finished=False
    def send(identifier,method,params=None):
        value={'id':identifier,'method':method}
        if params is not None: value['params']=params
        process.stdin.write(json.dumps(value)+'\n')
        process.stdin.flush()
    try:
        send('subscriptions','server.setSubscriptions',{'subscriptions':['STATUS']})
        send('roots','analysis.setAnalysisRoots',{'included':[str(mobile)],
            'excluded':[str(mobile/'build'),str(mobile/'.dart_tool')]})
        deadline=time.monotonic()+180
        while time.monotonic()<deadline:
            try: message=messages.get(timeout=1)
            except queue.Empty:
                if process.poll() is not None: break
                continue
            if message.get('closed'): break
            if 'error' in message:
                raise RuntimeError('Official analysis server rejected a request')
            if 'id' in message: responses.add(message['id'])
            if message.get('event')=='analysis.errors':
                payload=message['params']
                errors[payload['file']]=payload['errors']
            if message.get('event')=='server.error':
                raise RuntimeError('Official analysis server reported an internal error')
            if message.get('event')=='server.status' and 'analysis' in message.get('params',{}):
                analyzing=message['params']['analysis']['isAnalyzing']
                started=started or analyzing
                if started and not analyzing and 'roots' in responses:
                    finished=True
                    break
        if not finished:
            raise RuntimeError('Analysis did not reach a verified terminal state')
        expected=sorted(file.resolve() for directory in ('lib','test','integration_test','test_driver')
                        for file in (mobile/directory).rglob('*.dart'))
        pending={'file-'+str(index):str(file) for index,file in enumerate(expected)}
        for identifier,file in pending.items():
            send(identifier,'analysis.getErrors',{'file':file})
        verified={}
        while pending and time.monotonic()<deadline:
            try: message=messages.get(timeout=1)
            except queue.Empty: continue
            if message.get('closed') or 'error' in message or message.get('event')=='server.error':
                raise RuntimeError('Per-file official analysis did not complete')
            identifier=message.get('id')
            if identifier in pending:
                diagnostics=message.get('result',{}).get('errors')
                if not isinstance(diagnostics,list):
                    raise RuntimeError('Unexpected official per-file analysis response')
                verified[pending.pop(identifier)]=diagnostics
        if pending: raise RuntimeError('Some required Dart files were not analyzed')
        errors=verified
        issues=[]
        for file,diagnostics in errors.items():
            location=Path(file)
            if not location.is_relative_to(mobile): continue
            for item in diagnostics:
                issues.append({'file':str(location.relative_to(mobile)),
                    'code':item['code'],'severity':item['severity'],
                    'line':item['location']['startLine'],'column':item['location']['startColumn']})
        report={'official_analysis_server':True,'isolated_project_cache':True,
            'completed':True,'issues':issues,'analyzed_files':len(errors),'required_files':len(expected)}
        (ROOT/'artifacts/flutter-analysis-isolated.json').write_text(json.dumps(report,indent=2))
        print(json.dumps(report))
        if issues: raise SystemExit(1)
    finally:
        if process.poll() is None:
            try:
                send('shutdown','server.shutdown')
                process.wait(timeout=10)
            except (BrokenPipeError,subprocess.TimeoutExpired):
                process.kill()
                process.wait(timeout=5)
        process.stdin.close()
        process.stdout.close()
        process.stderr.close()
        reader.join(timeout=2)


if __name__=='__main__':
    main()
