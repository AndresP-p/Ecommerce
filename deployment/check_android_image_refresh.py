"""Actual Android UI refresh after a native Odoo image edit, no test endpoint."""
import json
import argparse
import subprocess
import tempfile
import threading
import time
from pathlib import Path

from api_test_server import ROOT
from catalog_image_fixture import catalog_image_fixture, change_image


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--device', default='emulator-5554')
    device = parser.parse_args().device
    report = ROOT / 'artifacts/android/integration-catalog-image.json'
    report.unlink(missing_ok=True)
    with catalog_image_fixture() as fixture, tempfile.TemporaryDirectory(prefix='image-fixture-', dir=ROOT/'.local') as directory:
        path = Path(directory) / 'fixture.json'
        path.write_text(json.dumps(fixture))
        adb = r'C:\Users\Code\AppData\Local\Android\Sdk\platform-tools\adb.exe'
        ready = threading.Event()
        monitor = subprocess.Popen([adb, '-s', device, 'logcat', '-v', 'raw', 'flutter:I', '*:S'],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, encoding='utf-8', errors='replace')
        def watch():
            for line in monitor.stdout:
                if 'CATALOG_IMAGE_READY:' + fixture['code'] in line:
                    ready.set()
        reader = threading.Thread(target=watch, daemon=True)
        reader.start()
        process = None
        try:
            process = subprocess.Popen(['python', 'deployment/run_android_integration.py', '--flow', 'catalog-image', '--device', device, '--image-fixture', str(path)], cwd=ROOT)
            changed = False
            deadline = time.monotonic() + 1800
            while process.poll() is None:
                if ready.wait(.25) and not changed:
                    change_image(fixture)
                    changed = True
                elif changed:
                    time.sleep(.25)
                if time.monotonic() >= deadline:
                    raise TimeoutError('Android image acceptance deadline exceeded')
            if process.returncode or not changed:
                raise RuntimeError('Android image refresh did not pass')
        finally:
            if process is not None and process.poll() is None:
                subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True, timeout=30)
                process.wait(timeout=15)
            monitor.terminate()
            try:
                monitor.wait(timeout=5)
            except subprocess.TimeoutExpired:
                monitor.kill()
                monitor.wait(timeout=5)
            reader.join(timeout=5)
            monitor.stdout.close()
        result = json.loads(report.read_text())
        for field in ('real_api_catalogue', 'initial_image_decoded_red', 'refreshed_image_decoded_blue', 'revision_changed', 'same_android_process', 'cart_thumbnail_decoded_native_image'):
            if result.get(field) is not True:
                raise RuntimeError('Missing native image refresh evidence: ' + field)
    print('PASS: same Android process displayed the changed Odoo image after catalog refresh; fixture cleaned.')


if __name__ == '__main__':
    main()
