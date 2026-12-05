# Reproduction records

The active source and reproduction locks describe package revision `7.3-26.2`
with NVIDIA 620.73.04. Historical locks and the pristine NVIDIA 615.78.08 source
manifest/DKMS metadata are retained in `nvidia-615.78.08/`. Original build and
runtime evidence is not rewritten.

`nvidia-source-checksums.json` records the 4,060 pristine source files in
Omarchy's `nvidia-open-dkms-620.73.04-2-aarch64.pkg.tar.zst`. Its package SHA-256
and URL are pinned in `../source.lock.json`, matching the repository metadata
used for the rebuild. The package already contains the ARM display patches
and the GB20B suspend regression fix; applying the old seven patches again
would be incorrect. `nvidia-dkms.conf` is the new package's metadata, retained
for exact tree comparison. The builder compiles these sources directly and
does not run DKMS or copy the installed system sources.

`baseline-audit.json` was computed from the original installed kernel's
module paths and `build/Module.symvers`, and the original patched MT7925
module's `.text`. Each was also compared with the completed test build.
Canonical hashes use UTF-8 JSON with sorted keys, separators `(',', ':')`,
and no trailing newline. Module paths are a sorted unique list relative to
`kernel/`, ending in `.ko` with compression extensions removed. Exported
symbols map symbol names to the CRC strings in `Module.symvers`. These
records allow the same comparisons after the original packages are removed.

`build-environment.json` records native build prerequisites and relevant
boot-tool versions. Exact host compiler packages are checked by `doctor`;
the locally extracted tool packages remain pinned in `source.lock.json`.

`initramfs/` is a reference snapshot of the original host inputs, including
the two N1x early-panel-brightness hook files. Its `inputs.json` maps original
absolute filenames to hashes; copies are stored under the corresponding
relative paths. These files contain no disk identifiers or encryption keys.
Review them alongside the destination Omarchy configuration; the build and
installation workflow does not blindly copy them into `/etc`.
