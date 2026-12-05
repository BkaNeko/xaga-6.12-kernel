#!/usr/bin/env python3
"""Fetch the pinned AOSP bindgen without changing the system installation."""
import base64
import hashlib
from pathlib import Path
import urllib.request

ws = Path(__file__).resolve().parents[3]
revision = 'a458ad6d605a441cb65afb123df014696d5c17d4'
sha256 = '80cd7d3962a33094cba36b507e420b069a972fa6b32030520357a7327e30f349'
target = ws / 'out/host-tools/bin/bindgen'
if not target.exists() or hashlib.sha256(target.read_bytes()).hexdigest() != sha256:
    url = ('https://android.googlesource.com/platform/prebuilts/clang-tools/+/'
           + revision + '/linux-x86/bin/bindgen?format=TEXT')
    data = base64.b64decode(urllib.request.urlopen(url, timeout=120).read())
    if hashlib.sha256(data).hexdigest() != sha256:
        raise SystemExit('bindgen checksum mismatch')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
target.chmod(0o755)
print(target)

# Symbol/type graph tools used for the official KMI check.
stg_revision = '010d8a83d84ced4beef7779453766350db8c08cd'
target = ws / 'out/host-tools/stg/stg'
if not target.exists() or hashlib.sha256(target.read_bytes()).hexdigest() != 'b8cf4364c4e7da8b57362afd817e697611cb7d9bdf8d9fdb6e3f2e8a2ece3adb':
    url = ('https://android.googlesource.com/kernel/prebuilts/build-tools/+/'
           + stg_revision + '/linux-x86/bin/stg?format=TEXT')
    data = base64.b64decode(urllib.request.urlopen(url, timeout=120).read())
    if hashlib.sha256(data).hexdigest() != 'b8cf4364c4e7da8b57362afd817e697611cb7d9bdf8d9fdb6e3f2e8a2ece3adb':
        raise SystemExit('STG tool checksum mismatch: stg')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
target.chmod(0o755)
target = ws / 'out/host-tools/stg/stgdiff'
if not target.exists() or hashlib.sha256(target.read_bytes()).hexdigest() != '1c74def7edaa8222d4aed2c26ea42f818970bdac8d3e4a323448918d742ee8cb':
    url = ('https://android.googlesource.com/kernel/prebuilts/build-tools/+/'
           + stg_revision + '/linux-x86/bin/stgdiff?format=TEXT')
    data = base64.b64decode(urllib.request.urlopen(url, timeout=120).read())
    if hashlib.sha256(data).hexdigest() != '1c74def7edaa8222d4aed2c26ea42f818970bdac8d3e4a323448918d742ee8cb':
        raise SystemExit('STG tool checksum mismatch: stgdiff')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
target.chmod(0o755)
target = ws / 'out/host-tools/stg/lib64/libc++.so'
if not target.exists() or hashlib.sha256(target.read_bytes()).hexdigest() != '7b91de1cba2ad902aad871b77e58af40ec339aac6d514452f71475e895e1fba6':
    url = ('https://android.googlesource.com/kernel/prebuilts/build-tools/+/'
           + stg_revision + '/linux-x86/lib64/libc++.so?format=TEXT')
    data = base64.b64decode(urllib.request.urlopen(url, timeout=120).read())
    if hashlib.sha256(data).hexdigest() != '7b91de1cba2ad902aad871b77e58af40ec339aac6d514452f71475e895e1fba6':
        raise SystemExit('STG tool checksum mismatch: lib64/libc++.so')
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(data)
target.chmod(0o755)
