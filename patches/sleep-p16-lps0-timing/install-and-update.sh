#!/usr/bin/env bash
# Install the rebuilt kernel and matching NVIDIA userspace in one full upgrade.
set -euo pipefail
if [[ $# -gt 1 || ( $# -eq 1 && $1 != --check ) ]]; then
  echo 'Usage: install-and-update.sh [--check]' >&2
  exit 2
fi
task_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
task_stage=$(mktemp -d /tmp/p16-kernel-update.XXXXXXXX)
trap 'rm -rf -- "$task_stage"' EXIT
chmod 755 "$task_stage"

python - "$task_root" "$task_stage" <<'PY'
import hashlib
import json
from pathlib import Path
import re
import shutil
import sys
root, stage = map(Path, sys.argv[1:])
info = json.loads((root / 'release/build-info.json').read_text())
package = root / 'release' / info['package']
with package.open('rb') as stream:
    if hashlib.file_digest(stream, 'sha256').hexdigest() != info['package_sha256']:
        raise RuntimeError('Package checksum mismatch')
shutil.copy2(package, stage / package.name)
(stage / package.name).chmod(0o644)
config = Path('/etc/pacman.conf').read_text()
first_repo = next(m for m in re.finditer(r'^\[([^]]+)\]', config, re.M)
                  if m.group(1) != 'options')
local_repo = (f'[p16-rebuild]\nSigLevel = Optional DatabaseOptional\n'
              f'Server = file://{stage}\n\n')
(stage / 'pacman.conf').write_text(config[:first_repo.start()] + local_repo + config[first_repo.start():])
PY

repo-add "$task_stage/p16-rebuild.db.tar.gz" "$task_stage"/*.pkg.tar.*

if [[ ${1:-} == --check ]]; then
  # Resolve against private database copies without changing system packages.
  mkdir -p "$task_stage/db/sync"
  ln -s /var/lib/pacman/local "$task_stage/db/local"
  cp /var/lib/pacman/sync/*.db "$task_stage/db/sync/"
  cp "$task_stage/p16-rebuild.db.tar.gz" "$task_stage/db/sync/p16-rebuild.db"
  pacman --config "$task_stage/pacman.conf" --dbpath "$task_stage/db" \
    -Sup --print-format '%n %v' linux-omarchy-p16-sleep
  exit
fi
omarchy snapshot create
# Use Omarchy's protected system scope so a systemd upgrade cannot kill pacman.
omarchy update pacman --config "$task_stage/pacman.conf" -Syu \
  linux-omarchy-p16-sleep --overwrite '/usr/share/omarchy/*'
# Finish the normal Omarchy update workflow, including pending migrations.
omarchy update
