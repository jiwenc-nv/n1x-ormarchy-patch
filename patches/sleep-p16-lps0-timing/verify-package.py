#!/usr/bin/env python3
"""Compare every payload file against the previous verified custom kernel."""
import hashlib
import json
from pathlib import Path
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parent
OLD = ROOT / 'release/linux-omarchy-p16-sleep-7.3-26.1-aarch64.pkg.tar.xz'
INFO = json.loads((ROOT / 'release/build-info.json').read_text())
NEW = ROOT / 'release' / INFO['package']
LOCK = json.loads((ROOT / 'source.lock.json').read_text())

def manifest(path):
    result = {}
    with tarfile.open(path, 'r|*') as archive:
        for member in archive:
            name = member.name.removeprefix('./')
            assert member.uid == 0 and member.gid == 0, f'Non-root package ownership: {name}'
            if not name.startswith('usr/'):
                continue
            assert name not in result, f'duplicate path {name}'
            digest = None
            if member.isfile():
                digest = hashlib.file_digest(archive.extractfile(member), 'sha256').hexdigest()
            result[name] = (member.type.decode(), member.mode, member.linkname, digest)
    return result

old, new = manifest(OLD), manifest(NEW)
assert old.keys() == new.keys(), 'Package payload paths changed'
changed = sorted(name for name in old if old[name] != new[name])
expected = {'usr/lib/modules/7.3.0-26-omarchy-p16-sleep1/kernel/drivers/video/' + name + '.ko.zst'
            for name in ('nvidia', 'nvidia-drm', 'nvidia-modeset', 'nvidia-peermem', 'nvidia-uvm')}
assert set(changed) == expected, changed
metadata = subprocess.check_output(['bsdtar', '-xOf', NEW, '.PKGINFO'], text=True)
assert 'pkgver = ' + LOCK['test_package_version'] + '\n' in metadata
assert 'depend = nvidia-utils=' + LOCK['nvidia_version'] + '\n' in metadata
report = dict(payload_entries=len(new), unchanged_entries=len(new)-len(changed),
              changed_files=changed, wifi_and_sleep_payload_preserved=True)
(ROOT / 'release/package-validation.json').write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps(report, indent=2))
