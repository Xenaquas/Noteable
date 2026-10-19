#!/usr/bin/env python3
"""ADB UI driver for the Phase 1 Android smoke matrix (isolated synthetic AVD)."""
import json
import os
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

SERIAL = os.environ.get('SMOKE_SERIAL', 'emulator-5560')
HERE = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(HERE, 'screenshots')


def adb(*args, text=True):
    proc = subprocess.run(['adb', '-s', SERIAL, *map(str, args)],
                          capture_output=True, text=text, timeout=180)
    return proc.stdout if text else (proc.stdout or b'')


def dump_xml():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    return adb('exec-out', 'cat', '/sdcard/ui.xml')


def nodes():
    xml = dump_xml()
    start = xml.find('<?xml')
    if start < 0:
        start = xml.find('<hierarchy')
    root = ET.fromstring(xml[start:])
    out = []
    for node in root.iter('node'):
        out.append({
            'text': node.get('text', ''),
            'desc': node.get('content-desc', ''),
            'cls': node.get('class', ''),
            'bounds': node.get('bounds', ''),
            'clickable': node.get('clickable', 'false'),
        })
    return out


def find(text, exact=False):
    for node in nodes():
        for value in (node['text'], node['desc']):
            if (value == text) if exact else (text in value):
                return node
    return None


def center(node):
    match = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node['bounds'])
    x = (int(match.group(1)) + int(match.group(3))) // 2
    y = (int(match.group(2)) + int(match.group(4))) // 2
    return x, y


def tap_xy(x, y, wait=0.9):
    adb('shell', 'input', 'tap', x, y)
    time.sleep(wait)


def tap_text(text, exact=False, wait=1.2):
    target = find(text, exact)
    if not target:
        print('NOT_FOUND: ' + text)
        return False
    x, y = center(target)
    tap_xy(x, y, wait)
    print('TAPPED: ' + text + ' ' + str(x) + ',' + str(y))
    return True


def wait_text(text, timeout=25):
    end = time.time() + timeout
    while time.time() < end:
        if find(text, False):
            return True
        time.sleep(0.7)
    return False


def shot(name):
    os.makedirs(SHOTS, exist_ok=True)
    adb('shell', 'screencap', '-p', '/sdcard/' + name + '.png')
    adb('pull', '/sdcard/' + name + '.png', os.path.join(SHOTS, name + '.png'))
    print('SHOT: ' + name)


def input_text(value):
    adb('shell', 'input', 'text', value.replace(' ', '%s'))
    time.sleep(0.5)


def key(code):
    adb('shell', 'input', 'keyevent', code)
    time.sleep(1.0)


def focus():
    out = adb('shell', 'dumpsys', 'window')
    match = re.search(r'mCurrentFocus=([^\n]+)', out)
    return match.group(1) if match else out[:200]


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else 'help'
    args = sys.argv[2:]
    if command == 'dump':
        for node in nodes():
            if node['text'] or node['desc']:
                print(json.dumps(node, ensure_ascii=False))
    elif command == 'tap':
        print(tap_text(args[0], exact=True))
    elif command == 'tapsub':
        print(tap_text(args[0], exact=False))
    elif command == 'wait':
        print(wait_text(args[0], int(args[1]) if len(args) > 1 else 25))
    elif command == 'shot':
        shot(args[0])
    elif command == 'input':
        input_text(args[0])
    elif command == 'key':
        key(args[0])
    elif command == 'focus':
        print(focus())
    elif command == 'xy':
        tap_xy(int(args[0]), int(args[1]))
    else:
        print('unknown command: ' + command)
        sys.exit(2)


if __name__ == '__main__':
    main()
