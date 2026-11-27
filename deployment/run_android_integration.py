"""Explicit Android integration run; temporary defines never expose ERP secrets."""
import argparse
import hashlib
import json
import os
import re
import time
import subprocess
import tempfile
from pathlib import Path
from api_test_server import ROOT


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--flow',choices=('history','shopping','checkout','catalog-image','editorial','physical','catalog-browser','assortment'),default='history')
    parser.add_argument('--device', default='emulator-5554')
    parser.add_argument('--profile', action='store_true')
    parser.add_argument('--image-fixture',type=Path)
    parser.add_argument('--assortment-fixture',type=Path)
    parser.add_argument('--restart-recovery',action='store_true')
    arguments=parser.parse_args()
    if arguments.restart_recovery and arguments.flow!='checkout':
        parser.error('Restart recovery requires checkout flow')
    if arguments.flow=='assortment' and arguments.profile:
        parser.error('Assortment requires an isolated debug APK')
    device=arguments.device
    if arguments.flow=='physical' and (not arguments.profile or device.startswith('emulator-')):
        parser.error('Physical acceptance requires --profile and a physical --device')
    mode='profile' if arguments.profile else 'debug'
    platform='android-x64' if device.startswith('emulator-') else 'android-arm64'
    acceptance=ROOT/'artifacts/android'/('integration-'+arguments.flow+'.json')
    acceptance.unlink(missing_ok=True)
    values={'API_BASE_URL':'http://10.0.2.2:18083/api','ALLOW_DEVELOPMENT_HTTP':'true'}
    if not device.startswith('emulator-'):
        values['API_BASE_URL']='http://127.0.0.1:18083/api'
    if arguments.flow in ('history','editorial'):
        fixture=json.loads((ROOT/'.local/android-acceptance.json').read_text())
        values.update({'TEST_EMAIL':fixture['account']['email'],'TEST_PASSWORD':fixture['account']['password'],
            'TEST_ORDER_REFERENCE':fixture['order']['name'],
            'TEST_ORDER_AMOUNT':f"{fixture['order']['amount_total']:.2f} {fixture['order']['currency_id'][1]}"})
    if arguments.flow=='checkout':
        fixture=json.loads((ROOT/'.local/android-checkout.json').read_text())
        values.update({'API_BASE_URL':'http://10.0.2.2:18089/api',
            'TEST_EMAIL':fixture['account']['email'],'TEST_PASSWORD':fixture['account']['password'],
            'TEST_RESTART_RECOVERY':str(arguments.restart_recovery).lower(), 'TEST_BUYER_ID':fixture['buyer'],
            'TEST_PRODUCT_ID':str(fixture['product']), 'TEST_ORDER_AMOUNT':fixture['amount']})
    environment=os.environ.copy()
    environment.pop('ECOMMERCE_ANDROID_ASSORTMENT', None)
    environment['ANDROID_ACCEPTANCE_FLOW']=arguments.flow
    if arguments.flow=='assortment':
        environment['ECOMMERCE_ANDROID_ASSORTMENT']='1'
        if arguments.assortment_fixture is None:
            parser.error('Assortment flow requires a labelled Odoo fixture')
        fixture = json.loads(arguments.assortment_fixture.read_text())
        first, second = fixture['variants']
        host = '10.0.2.2' if device.startswith('emulator-') else '127.0.0.1'
        values.update({'API_BASE_URL':f"http://{host}:18164{fixture['path_base']}/api",
                       'TEST_ASSORTMENT_FIRST_ID':str(first),
                       'TEST_ASSORTMENT_SECOND_ID':str(second),
                       'TEST_ASSORTMENT_SEARCH_CODE':fixture['search_code']})
    if arguments.flow=='catalog-image':
        if arguments.image_fixture is None:
            parser.error('Image flow requires a labelled fixture')
        fixture=json.loads(arguments.image_fixture.read_text())
        values.update({'TEST_IMAGE_PRODUCT_ID':str(fixture['product']),
                       'TEST_IMAGE_CATEGORY_NAME':fixture['category_name'],
                       'TEST_IMAGE_CODE':fixture['code']})
    environment['JAVA_HOME']=r'C:\Program Files\Android\Android Studio\jbr'
    environment['PATH']=environment['JAVA_HOME']+r'\bin;'+environment['PATH']
    with tempfile.TemporaryDirectory(prefix='android-test-',dir=ROOT/'.local') as temporary:
        defines=Path(temporary)/'defines.json'
        defines.write_text(json.dumps(values))
        flutter=r'C:\flutter_sdk\flutter\bin\flutter.bat'
        adb=r'C:\Users\Code\AppData\Local\Android\Sdk\platform-tools\adb.exe'
        target='integration_test/'+arguments.flow.replace('-', '_')+'_test.dart'
        def run_owned(command, deadline):
            process=subprocess.Popen(command,cwd=ROOT/'mobile',env=environment,
                                     creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
            try:
                status=process.wait(timeout=deadline)
            except subprocess.TimeoutExpired:
                raise RuntimeError('Android stage deadline exceeded; owned process tree will be closed.') from None
            finally:
                if process.poll() is None:
                    subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],capture_output=True,timeout=20)
                    process.wait(timeout=10)
            if status:
                raise RuntimeError('Android stage failed; inspect its preceding diagnostic output.')
        run_owned([flutter,'build','apk','--'+mode,'--no-pub','--target-platform='+platform,
                   '--target='+target,'--dart-define-from-file='+str(defines)],1200)
        apk=ROOT/('mobile/build/app/outputs/flutter-apk/app-'+mode+'.apk')
        with apk.open('rb') as source:
            expected=hashlib.file_digest(source,'sha1').hexdigest()
        package='ec.edu.ecommerce.ecommerce_mobile'
        if arguments.flow=='assortment':
            package += '.assortment'
            build_tools = Path(adb).parent.parent / 'build-tools'
            aapt = next(iter(sorted(build_tools.glob('*/aapt.exe'), reverse=True)), None)
            if aapt is None:
                raise RuntimeError('Android build tools are required to verify the isolated package.')
            metadata = subprocess.check_output([aapt, 'dump', 'badging', apk], timeout=20)
            if not metadata.startswith(f"package: name='{package}' ".encode()):
                raise RuntimeError('Refusing to install a non-isolated assortment APK.')
        run_owned([adb,'-s',device,'install','--no-streaming','-t','-r',str(apk)],120)
        installed=subprocess.run([adb,'-s',device,'shell','pm','path',package],
                                 capture_output=True,text=True,check=True,timeout=20).stdout.strip()
        if not installed.startswith('package:/data/app/') or '\n' in installed:
            raise RuntimeError('Unexpected installed APK location; no installation cache was recorded.')
        remote=installed.removeprefix('package:')
        checksum=subprocess.run([adb,'-s',device,'shell','sha1sum',remote],
                                capture_output=True,text=True,check=True,timeout=30).stdout.split()[0]
        if checksum!=expected:
            raise RuntimeError('Installed APK differs from the tested build.')
        report=ROOT/'artifacts/android'/('installed-'+arguments.flow+'.json')
        report.write_text(json.dumps({'flow':arguments.flow,'apk_sha1':expected,'remote_matches':True},indent=2))
        drive=[flutter,'drive','--'+mode,'--no-pub','--driver=test_driver/integration_driver.dart',
               '--target='+target,'--use-application-binary='+str(apk),
               '-d',device,'--dart-define-from-file='+str(defines)]
        run_owned(drive+(['--keep-app-running'] if arguments.restart_recovery or arguments.flow=='physical' else []),360)
        if arguments.flow=='physical':
            memory=subprocess.run([adb,'-s',device,'shell','dumpsys','meminfo',package],capture_output=True,text=True,check=True,timeout=30).stdout
            (ROOT/'artifacts/android/physical-memory.txt').write_text(memory)
            run_owned([adb,'-s',device,'shell','am','force-stop',package],30)
        if arguments.flow=='history':
            current=json.loads(acceptance.read_text())
            for requirement in ('real_api_login','owned_odoo_history','real_detail_amount',
                                'real_history_reference_filter','empty_filtered_result','clear_filters_restores_history'):
                if current.get(requirement) is not True:
                    raise RuntimeError('Native history acceptance missing: '+requirement)
        if arguments.restart_recovery:
            output=ROOT/'artifacts/android/integration-checkout.json'
            first=json.loads(output.read_text())
            if first.get('restart_phase')!='pending_saved' or not first.get('operation_id'):
                raise RuntimeError('No durable pending purchase was proved before process stop')
            (ROOT/'artifacts/android/integration-checkout-before-restart.json').write_text(json.dumps(first,indent=2))
            before=subprocess.run([adb,'-s',device,'shell','pidof',package],
                                  capture_output=True,text=True,timeout=20).stdout.strip()
            if str(first['android_pid']) not in before.split():
                raise RuntimeError('Pending Android process was not alive before the forced stop')
            run_owned([adb,'-s',device,'shell','am','force-stop',package],30)
            after=subprocess.run([adb,'-s',device,'shell','pidof',package],
                                 capture_output=True,text=True,timeout=20).stdout.strip()
            if after:
                raise RuntimeError('Android application process remained alive after force-stop')
            run_owned([adb,'-s',device,'shell','am','start','-n',package+'/.MainActivity',
                       '--ez','start-paused','true','--ez','enable-checked-mode','true',
                       '--ez','verify-entry-points','true'],30)
            deadline=time.monotonic()+40
            service=None
            while time.monotonic()<deadline:
                current=subprocess.run([adb,'-s',device,'shell','pidof',package],
                                       capture_output=True,text=True,timeout=10).stdout.strip()
                if current:
                    logs=subprocess.run([adb,'-s',device,'logcat','-d','--pid='+current],
                                        capture_output=True,text=True,timeout=10).stdout
                    service=re.search(r'Dart VM service is listening on (http://127\.0\.0\.1:(\d+)/[^\s]+)',logs)
                    if service:
                        break
                time.sleep(.25)
            if service is None:
                raise RuntimeError('Fresh Android process did not advertise its own VM service')
            run_owned([adb,'-s',device,'forward','tcp:18090','tcp:'+service.group(2)],20)
            try:
                address=service.group(1).replace(':'+service.group(2)+'/',':18090/')
                run_owned([flutter,'drive','--no-pub','--driver=test_driver/integration_driver.dart',
                           '--target='+target,'--use-existing-app='+address,'--no-keep-app-running',
                           '--no-dds','-d',device,'--dart-define-from-file='+str(defines)],360)
            finally:
                subprocess.run([adb,'-s',device,'forward','--remove','tcp:18090'],
                               capture_output=True,timeout=20)
            second=json.loads(output.read_text())
            if (second.get('restart_phase')!='recovered' or
                second.get('operation_id')!=first['operation_id'] or
                second.get('android_pid')==first.get('android_pid')):
                raise RuntimeError('A fresh Android process did not recover the exact saved operation')
            for requirement in ('persisted_cart_restored','durable_quantity_swipe_and_undo','secure_session_restored','refresh_not_plaintext_in_preferences',
                                'logout_cleared_secure_token','global_logout_revoked_renewal'):
                if second.get(requirement) is not True:
                    raise RuntimeError('Native session acceptance missing: '+requirement)
            (ROOT/'artifacts/android/checkout-process-restart.json').write_text(json.dumps({
                'different_android_process':True, 'no_process_after_force_stop':True,
                'process_was_running_before_stop':bool(before),
                'previous_pid':first['android_pid'],'new_pid':second['android_pid'],
                'same_operation_id':True,'secure_session_restored':second.get('secure_session_restored') is True},indent=2))


if __name__=='__main__':
    main()
