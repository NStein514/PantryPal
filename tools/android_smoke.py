#!/usr/bin/env python3
"""Native UI smoke checks on a disposable Android emulator (clears app data)."""
import argparse
import datetime as dt
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import time
import xml.etree.ElementTree as ET

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--serial', required=True)
parser.add_argument('--apk', required=True)
parser.add_argument('--output', default='android-smoke-results')
args = parser.parse_args()
output = Path(args.output)
output.mkdir(parents=True, exist_ok=True)
package = 'app.pantrypal'
results = []


def adb(*command, timeout=60):
    return subprocess.run(['adb', '-s', args.serial, *command], check=True,
                          capture_output=True, timeout=timeout).stdout


def shell(*command):
    return adb('shell', *command).decode().strip()


def tree():
    # Accessibility trees can be replaced while a permission dialog opens.
    # Keep the last valid hierarchy for diagnostics and retry boundedly.
    for attempt in range(5):
        adb('shell', 'uiautomator', 'dump', '/sdcard/pantrypal-window.xml')
        raw = adb('exec-out', 'cat', '/sdcard/pantrypal-window.xml')
        try:
            nodes = ET.fromstring(raw)
        except ET.ParseError:
            (output / 'invalid-hierarchy.txt').write_bytes(raw)
            if attempt == 4:
                raise
            time.sleep(1)
            continue
        (output / 'window.xml').write_bytes(raw)
        return nodes


def label(node):
    return '\n'.join([node.get('text', ''), node.get('content-desc', ''), node.get('hint', '')]).strip().replace('’', "'")


def find(text, nodes):
    return next((n for n in nodes.iter('node') if text in label(n).splitlines()), None)


def wait(text, seconds=45):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        nodes = tree()
        node = find(text, nodes)
        if node is not None:
            return node
        time.sleep(1)
    raise AssertionError(f'UI label not found: {text}')


def tap(text):
    node = wait(text)
    x1, y1, x2, y2 = map(int, re.findall(r'\d+', node.get('bounds')))
    shell('input', 'tap', str((x1+x2)//2), str((y1+y2)//2))
    time.sleep(0.5)


def reveal(text):
    for _ in range(10):
        if find(text, tree()) is not None:
            return
        shell('input', 'swipe', '360', '1000', '360', '350', '350')
    raise AssertionError(f'Could not scroll to {text}')


def back():
    shell('input', 'keyevent', '4')
    time.sleep(0.5)


def launch():
    shell('am', 'start', '-n', package + '/.MainActivity')


def capture(name):
    (output / (name + '.png')).write_bytes(adb('exec-out', 'screencap', '-p'))


def passed(name):
    results.append(name)
    print('PASS: ' + name, flush=True)


def pantry():
    path = output / 'pantry.db'
    path.write_bytes(adb('exec-out', 'run-as', package, 'cat', 'databases/pantrypal.db'))
    with sqlite3.connect(path) as db:
        return dict(db.execute('SELECT name, quantity FROM items'))


def settings():
    tap('Pantry')
    tap('Settings')
    reveal('App language')
    wait('App language')


def import_file(filename, choice, expected):
    reveal('Import backup')
    tap('Import backup')
    # Android's document picker starts on Recent. Its drawer exposes Downloads.
    nodes = tree()
    if find(filename, nodes) is None:
        tap('Show roots')
        tap('Downloads')
    tap(filename)
    wait('Restore backup?')
    tap(choice)
    end = time.monotonic() + 30
    while time.monotonic() < end:
        if pantry() == expected:
            return
        time.sleep(0.5)
    raise AssertionError(f'Restore did not persist expected stock: {pantry()} != {expected}')


assert args.serial.startswith('emulator-'), 'Only disposable emulators are supported'
assert shell('getprop', 'ro.kernel.qemu') == '1', 'Refusing to clear a physical device'

try:
    adb('install', '-r', '--no-streaming', args.apk, timeout=180)
    shell('pm', 'clear', package)
    shell('wm', 'size', '720x1280')
    shell('wm', 'density', '360')
    shell('settings', 'put', 'system', 'font_scale', '1.0')
    adb('logcat', '-c')
    launch()
    tap("Don't allow")
    tap('Skip')
    wait('Pantry')
    capture('first-launch')
    passed('First launch and notification permission denial')

    tap('Scan')
    tap('Type it in')
    nodes = tree()
    assert any(n.get('class') == 'android.widget.EditText' and n.get('focused') == 'true'
               for n in nodes.iter('node')), 'Manual entry did not focus an editable field'
    shell('input', 'text', 'Milk')
    back()  # keyboard
    reveal('Save to pantry')
    tap('Save to pantry')
    wait('Milk ×1')
    assert pantry() == {'Milk': 1.0}
    passed('Manual pantry entry with real SQLite storage')

    for tab in ['Recipes', 'Shopping', 'Pantry']:
        tap(tab)
        capture(tab.lower())
    shell('am', 'force-stop', package)
    launch()
    wait('Milk ×1')
    assert find('Skip', tree()) is None, 'Onboarding appeared again'
    assert pantry() == {'Milk': 1.0}
    passed('Tab navigation and persistence after process restart')

    settings()
    reveal('Export backup')
    tap('Export backup')
    time.sleep(2)
    activity = shell('dumpsys', 'activity', 'activities')
    assert 'ChooserActivity' in activity or 'ResolverActivity' in activity, 'Native share sheet did not open'
    capture('backup-share-sheet')
    back()
    files = shell('run-as', package, 'ls', 'cache').splitlines()
    filename = next(f for f in files if f.startswith('pantrypal-backup-') and f.endswith('.json'))
    exported = json.loads(adb('exec-out', 'run-as', package, 'cat', 'cache/' + filename))
    assert exported['format'] == 'pantrypal-backup'
    assert exported['items'][0]['name'] == 'Milk'
    passed('Native backup export and share sheet')

    fixture = dict(exported)
    fixture['items'] = [dict(exported['items'][0], name='Spinach', quantity=200, unit='g',
                             category='Vegetables', expiry=(dt.date.today()+dt.timedelta(days=4)).isoformat())]
    fixture['shopping'] = [{'name': 'Rice', 'checked': False}]
    fixture_path = output / 'restore.json'
    fixture_path.write_text(json.dumps(fixture))
    adb('push', str(fixture_path), '/sdcard/Download/restore.json')
    import_file('restore.json', 'Merge', {'Milk': 1.0, 'Spinach': 200.0})
    assert pantry() == {'Milk': 1.0, 'Spinach': 200.0}
    import_file('restore.json', 'Replace', {'Spinach': 200.0})
    assert pantry() == {'Spinach': 200.0}
    back()
    tap('Shopping')
    wait('Rice')
    passed('Native file picker with Merge and Replace restores')

    shell('pm', 'grant', package, 'android.permission.POST_NOTIFICATIONS')
    shell('am', 'force-stop', package)
    launch()
    wait('Spinach 200 g')
    permissions = shell('dumpsys', 'package', package)
    assert 'android.permission.POST_NOTIFICATIONS: granted=true' in permissions
    alarms = shell('dumpsys', 'alarm')
    assert package + '/com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver' in alarms, 'No expiry reminder alarm registered'
    assert pantry() == {'Spinach': 200.0}
    passed('Notification permission grant, reminder scheduling and restored-data persistence')

    shell('settings', 'put', 'system', 'font_scale', '2.0')
    shell('am', 'force-stop', package)
    launch()
    reveal('Spinach 200 g')
    wait('Spinach 200 g')
    for tab in ['Recipes', 'Shopping', 'Pantry']:
        tap(tab)
        capture('large-text-' + tab.lower())
    settings()
    reveal('Import backup')
    capture('large-text-settings')
    logs = adb('logcat', '-d').decode(errors='replace')
    (output / 'logcat.txt').write_text(logs)
    assert 'A RenderFlex overflowed' not in logs, 'Flutter layout overflow in device log'
    assert 'FATAL EXCEPTION' not in logs, 'Native crash in device log'
    passed('Large text at 320dp across tabs and Settings')
except Exception as error:
    try:
        capture('failure')
        tree()
        (output / 'logcat.txt').write_bytes(adb('logcat', '-d'))
        print((output / 'window.xml').read_text()[:12000], flush=True)
    except Exception:
        pass
    nodes = list(ET.parse(output / 'window.xml').getroot().iter('node')) if (output / 'window.xml').exists() else []
    labels = [label(n) for n in nodes if label(n)]
    editable = [n.attrib for n in nodes if n.get('class') == 'android.widget.EditText']
    message = (str(error) + ' | Passed checks: ' + json.dumps(results) +
               ' | Visible labels: ' + json.dumps(labels)[:2500] +
               ' | Editable fields: ' + json.dumps(editable)[:1200])
    message = message.replace('%', '%25').replace('\n', '%0A').replace('\r', '%0D')
    print('::error::Android smoke check failed: ' + message, flush=True)
    raise
finally:
    (output / 'results.json').write_text(json.dumps(results, indent=2))
    if os.environ.get('GITHUB_STEP_SUMMARY'):
        with open(os.environ['GITHUB_STEP_SUMMARY'], 'a') as summary:
            summary.write('\n'.join('- Passed: ' + result for result in results) + '\n')
