# Reproducing the tested P16 kernel

This directory contains the changes and procedure for
`7.3.0-26-omarchy-p16-sleep1`: Omarchy's `linux-omarchy 7.3-26`, the existing
MT7925 Wi-Fi fix, the opt-in P16 LPS0 timing fix, and matching NVIDIA 620.73.04
modules in package revision `7.3-26.2`. The kernel release and local sleep/Wi-Fi
patches remain unchanged from the original build. It targets ASUS ProArt P16
H7607BA, BIOS `H7607BA.304.L38`, using ACPI and s2idle. The exact platform
guards are in `fix.patch`.

## What is pinned

- `source.lock.json`: kernel/recipe/NVIDIA source archives, their SHA-256
  hashes, the recipe commit, original kernel configuration, local patches,
  release name, and locally extracted build-tool packages.
- `provenance/kernel-patch-order.json` and `source-checksums.json`: the 448
  distribution patches in order and the recipe input checksums.
- `reproduction.lock.json`: the host compiler/toolchain versions, packaged
  NVIDIA source format, and checksums of the additional reproduction records.
- `provenance/nvidia-source-checksums.json`: all 4,060 pristine NVIDIA 620.73.04
  source files extracted from the
  checksum-pinned Omarchy DKMS package, including its GB20B suspend regression
  fix and ARM display patches. It does not copy `/usr/src`.
  `nvidia-dkms.conf` retains the recipe-generated package metadata.
- `provenance/baseline-audit.json`: module-list, exported-symbol CRC, and
  patched Wi-Fi executable-code reference hashes. A rebuild can run the
  original comparisons without the old kernel, headers, or Wi-Fi override
  installed. The Wi-Fi reference includes `../wifi-mt7925-reset/fix.patch`.
- `provenance/build-environment.json`: build and boot-tool package versions.
  The original distribution's complete environment is also recorded in
  `provenance/package.BUILDINFO`.

The input source and configuration can be reproduced exactly. The final
package is **not promised to be byte-identical**: each fresh kernel build
generates a module-signing key, and initramfs creation uses the destination
machine's firmware, userspace, and hardware configuration. Compare source,
configuration, module set, symbol CRCs, and driver code using the builder's
checks. Historical binary hashes identify the original tested artifacts only.

## Build from a fresh checkout

Use native aarch64 Arch/Omarchy with the host compiler versions pinned in
`reproduction.lock.json`. `provenance/build-environment.json` preserves the
original build environment. `build.py doctor` checks GCC, binutils, pahole,
locally extracted Clang/LLVM and required commands. It does not install or
downgrade anything. The system's Clang/LLVM may be newer because the builder
uses its locally extracted copies; GCC, binutils and pahole must still match.

The host prerequisites are `base-devel`, `clang`, `llvm-libs`, `pahole`,
`libelf`, `openssl`, `cpio`, `gettext`, `perl`, `python`, `xxhash`, `xz`,
`zlib`, `zstd`, `libarchive`, `curl`, `kmod`, and `mkinitcpio`. Use the normal
Arch/Omarchy package manager to provision a compatible build environment.
The Omarchy/Arch signing keyring must be available to `pacman-key --verify`.
The `tools` step separately downloads, verifies and extracts the pinned
`bc`, `lld`, `rust`, `rust-bindgen`, `rust-src`, `clang`, `clang-libs`, and
`llvm-libs` packages into `.cache/tools/`.

Allow approximately 40 GiB free disk space for a complete build and staging,
plus time for a full kernel and NVIDIA compilation. The original build used
six jobs. Do not run the build commands as root.

```bash
git clone https://github.com/jiwenc-nv/n1x-ormarchy-patch.git
cd n1x-ormarchy-patch/patches/sleep-p16-lps0-timing
python build.py tools
python build.py doctor
python build.py prepare
python build.py build --jobs 6
python build.py package --jobs 6
```

`prepare` downloads checksum-pinned inputs, applies the 448 distribution
patches with `--fuzz=0`, applies the Wi-Fi and sleep patches, reconstructs and
checks every NVIDIA source file, and runs `olddefconfig`. It refuses any
kernel configuration change. No installed NVIDIA source, previous build
directory, boot backup, or raw validation log is needed.

`build` runs the callback tests, compiles the kernel and all modules, and
checks the kernel parameter and NVIDIA module versions. `package` checks
all 8,506 module paths, all 32,943 exported symbol CRCs and the Wi-Fi driver's
machine code against the archived baseline before staging the separate
package. It does not install it. For an interrupted compilation, rerun
`build`; `prepare` deliberately refuses to overwrite an existing source tree.

`release/build-info.json` records the checksums of **your** new artifacts.
The original package's `721bdbd3...` checksum in `results/original-build.json`
is historical and should not be imposed on a newly signed rebuild.

## Existing checkout and historical evidence

The full preparation path refuses to overwrite `build/`. Preserve an existing
615.78.08 build by renaming that directory before running `prepare`; do not
change its lock hashes merely to bypass validation. The locally integrated
620.73.04 build has already had its kernel artifacts checked against the
previous build before adopting the new source pins.

`provenance/nvidia-615.78.08/` preserves both old locks, the old NVIDIA manifest
and DKMS metadata. `results/original-build.json` and the earlier runtime
results remain historical. The old NVIDIA archive is still fetched because
it is a checksum input of the unchanged baseline kernel recipe.

Old and new package revisions may coexist in `release/`; packaging selects the
current revision. `release/build-info.json` always describes the most recent
package, whose `.BUILDINFO` includes the PKGBUILD hash, and module validation.
Binaries, caches
and local release evidence remain ignored by git.

When the original `26.1` package remains in `release/`, run
`python verify-package.py` to compare every package payload entry. This local
regression check expects only the five NVIDIA modules to differ and writes
`release/package-validation.json`. It is not required for a fresh checkout
without the historical binary package.

## Boot-image prerequisites and installation

Generate and install boot images on the configured P16 Omarchy system.
The baseline setup includes encrypted Btrfs root, the stock `linux-omarchy`
and `linux-omarchy-fallback` UKIs, NVIDIA userspace/firmware compatible with
620.73.04, and Limine 12.9.6. The test package requires
`nvidia-utils=620.73.04`. Rebuilding just this historical kernel does not make
it compatible with arbitrary newer NVIDIA userspace.

`provenance/initramfs/` preserves the original initramfs configuration and
the N1x early-panel-brightness hooks. These are reference files, not an
automatic overwrite of another machine's configuration. The important inputs
are early-loaded NVIDIA, MediaTek I2C/HID and Thunderbolt modules, encryption,
NVMe and Btrfs support, plus the N1x brightness hook at the unlock prompt.
The original host used `MKINITCPIO_FALLBACK=linux-omarchy`, preserving the stock
rescue image without generating another large test fallback UKI.

For a full system upgrade from 615.78.08, use the repository installer rather
than installing the kernel package alone:

```bash
bash install-and-update.sh --check
bash install-and-update.sh
```

It installs the rebuilt package and matching userspace in a single transaction.
The `--check` mode resolves against private database copies without changing
system packages. It then remains necessary to verify the generated boot image,
reboot and test the driver and supervised sleep behavior.

On a system already configured with matching 620.73.04 firmware/userspace:

```bash
python build.py image
```

This stages an initramfs locally, with post hooks disabled. It checks required
modules, NVIDIA firmware, encryption support and kernel version, and reports
the image size and `/boot` free space. It uses the host's current mkinitcpio
inputs and records their hashes; no boot partition is modified.

Continue with [TESTING.md](TESTING.md) for saving **fresh** original-image
hashes/configuration, installing the test package, generating its UKI,
off/on lid testing, selecting the default, and recovery. Existing users of
the validated setup should follow the current checkpoint rather than repeat
installation. Never substitute the historical results for another machine's
own recovery backups.

The enabled configuration is:

```text
Kernel argument: power_wrap_drv.p16_lps0_late=1
Limine default:  Omarchy/linux-omarchy-p16-sleep
Sleep mode:      s2idle
```

`prepare-test-mode.py` derives the command line from the destination's stock
entry, preserving its root identifier. `set-default.py` changes the default
by menu path, checks images before and after, and retains a configuration
backup. The boot flag is still necessary because the compiled parameter
defaults to false. No other sleep-policy or graphics-driver change was made
for this experiment.

## Validation and retained evidence

```bash
python tests/test_reproduction.py
python tests/test_boot_default.py
python tests/test_capture_input.py
python tests/test_battery_metrics.py
python tests/test_lps0_timing.py build/linux-7.3
python build.py audit
```

The callback harness includes ASan/UBSan and needs an environment supporting
their runtime. For the independent repository manager tests, run
`python -m unittest discover -s tests` from the repository root.

`results/` retains the original build hashes and audit, the five valid AC lid
tests, the reboot confirmation, and the fresh-checkout reproduction check.
The two off-mode tests repeatedly woke after about 1.6–3 seconds; the three
on-mode tests each slept continuously, including 1131.942415 seconds. The later
battery run slept for 1817.864748 seconds and resumed successfully, but its
unchanged energy readings left that run's drain unresolved. The later two-hour
battery run slept continuously for 7357.740068 seconds and measured 2.985 Wh
lost, averaging about 1.45 W over the capture; its timing and gauge caveats
are retained in `results/battery-2h-2026-11-07.json`. Longer battery operation
and long-term reliability remain unverified. The invalid early
capture and deferred off-mode graphics crash are described in the runbook.

Large downloaded sources, compiled artifacts, module-signing keys, raw
journals, and host-specific boot backups remain git-ignored. A fresh checkout
downloads the inputs from their pinned URLs and rejects a checksum mismatch;
it requires network access and upstream availability. For an offline archive,
retain the verified `.cache/baseline/` archives and `.cache/tools/` package/signature
pairs separately. The repository contains the changes, source identities,
checks and procedure, rather than a vendored OS/toolchain or signed binary backup.
