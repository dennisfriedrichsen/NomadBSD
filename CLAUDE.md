# CLAUDE.md

NomadBSD is a persistent live system for USB flash drives, based on FreeBSD
(currently `RELEASE=15.2-RELEASE`, set in `build.cfg`; amd64 + UFS is the
tested target). This repo is a fork of `github.com/nomadbsd/NomadBSD`;
`origin` points at the fork.

There is no application to "run" here: the repo is a POSIX `sh` build system
plus the files that get copied into the image.

## Building (FreeBSD host only, as root)

The build cannot run on Linux. It uses `chroot`, `mdconfig`, `gpart`, `glabel`,
`newfs`, `zpool`, `mkuzip`, `sysrc`, `pkg`, and needs a ports tree at
`PORTSTREE` (`/usr/ports`) plus `mkfontscale`, `markdown`, `git` installed.
The host must be FreeBSD 15: the base system is installed with the host's `pkg`
from the pkgbase repo and verified with `/usr/share/keys/pkgbase-15`.
On a non-FreeBSD dev machine, edits can only be checked statically
(e.g. `sh -n build`, `shellcheck -s sh`), not built.

```sh
./build all                # full build -> nomadbsd-<base>-<git tag/id>.<arch>.<fs>.img
./build -a mac -f ZFS all  # arch: amd64 | mac ; fs: UFS | ZFS (mac, ZFS untested on 15)
./build resume             # continue from the stage recorded in .failed-stage
./build clean              # wipe work/ (base system, repo conf, uzip)
./build <stage> ...        # run individual stages, e.g. ./build setupgui image
./build -d ...             # set -x tracing
./release [-P]             # build the release image (amd64 UFS)
```

`build.hlp` lists every stage command. Build state lives in `work/`
(`WORKDIR`), with the chroot base system in `work/sys` (`SYSDIR`).
`.failed-stage` and `.prev_build.cfg` are state files written in the repo root.

Submodules under `src/` must be checked out (`git submodule update --init`);
in this clone they are initialized.

A full `./build clean all` takes about 70 minutes (mkuzip alone ~7), so run
it in the background.

After a build, check:
- Free space on the image's root fs. `BASESIZE` must leave room for base
  upgrades, which write to `/` (a kernel is ~90 MiB); 2160 MiB leaves ~330 MiB.
- `pkg check -s -a` on the image should flag only `/boot/lua/drawer.lua`
  (changed on purpose by `set_boot_menu_pos`).

## Updating to a new FreeBSD release

- Change `RELEASE` in `build.cfg` **and** the minor version hardcoded in
  `BASE_REPO_URL` (`.../base_release_N`). The `base_release_N` repo appears
  around the release announcement.
- The legacy NVIDIA kmods (`NVIDIA_DRIVERS`, from quarterly) may be built
  for the previous minor's OSVERSION; check that they still load.
- pkg 3-way merges only files in a package's `config` list. Overlay files
  that pkgbase owns as config (`ttys`, `login.conf`, `sysctl.conf`,
  `syslog.conf`, `crontab`, `device.hints`, `/root/.profile`, `/root/.cshrc`,
  most base rc.d scripts) must stay minimal diffs over the stock versions;
  rebase them onto the new stock files. `/boot/lua/*.lua` is **not** config:
  put loader menu changes in `config/boot/lua/local.lua`, not in copies of
  the stock files.
- Don't override base files wholesale (`rc.subr`, `rc.shutdown`, `rc.d/geli`,
  `rc.d/ipfw` overrides were removed for this reason).
- `modules/fusefs2/prepare` applies `fusefs2.diff` to the installed
  `sys/fs/fuse`; a source change that breaks the patch fails the build.

## Releasing

- Tag with an annotated tag (e.g. `20261215-beta1`), then `sudo ./release`.
  It writes `.img`, `.img.lzma`, `.manifest` and `.sha256` files; the image
  name comes from the tag.
- The `.lzma` exceeds GitHub's 2 GiB asset limit, so GitHub releases carry
  notes only.

## Testing in a VM

- BIOS: QEMU q35 with `-rtc base=utc`. UEFI: QEMU with
  `edk2-x86_64-code.fd` and `-vga std` (falls back to scfb).
- VM-only quirks, not image bugs: QEMU usb-tablet pointer stuck at 0,0
  (libinput treats it as relative), X on ttyv3, dsbmixer errors without a
  sound device, bhyve RTC in localtime (clock off by the UTC offset).

## Layout

- `build` — the whole build pipeline (~1600 lines of sh). `all()` runs
  `_init` (create_base + init_base), then
  `BUILD_STAGES` in order. Each stage is saved to `.failed-stage` before it
  runs so `resume` can restart there. Add new stages to `BUILD_STAGES`, the
  command dispatcher `case` at the bottom, and `build.hlp`.
- `build.cfg` — user-tunable settings: ARCH, FILESYSTEM, RELEASE, partition
  sizes, labels (`nomadroot`/`nomaddata`), ZFS pool name, `BASE_REPO_URL` +
  `BASE_PKGS` (pkgbase packages; GENERIC kernel via `FreeBSD-kernel-generic`),
  `PORTSLIST` (ports built from source: `NO_PACKAGE` firmware, and ports
  NomadBSD patches with `patches/<category>/<port>/patch-*`, plus make
  variables such as `PORTREVISION` in `Makefile.local` there; `build`
  scopes both to that port, not its dependencies), NVIDIA driver
  versions, `GIT_REPOS` + `<repo>_BUILD_CMD` (DSBExec, ipfwGUI). Settings that
  differ by filesystem are shell functions named `${FILESYSTEM}_...`
  (e.g. `UFS_LOADER_SETTINGS`), invoked indirectly by `build`.
- `common` — shared helpers sourced by `build` and `release`: `cecho`,
  `printmsg`/`printwarn`/`printerr`, `get_version`, `imagename`.
- `pkg.list` — binary packages (`category/port`, quarterly) installed into the
  image; `pkglist()` resolves each origin to its default flavor's name.
- `config/` — overlay copied verbatim (tar, owned root:wheel) onto the image's
  `/`. Notable: `config/etc/rc.d/*` (NomadBSD-specific rc scripts such as
  `mount_uzip`, `initgfx`, `mount_enc_zfs`, `load_acpi`), `config/boot/`
  (loader.conf, branding, `boot/lua/local.lua` menu hook), `config/usr/bin/*` (helper
  scripts), `config/usr/local/etc/*`, themes/icons under `config/usr/local/share`.
  Some files are not copied as-is: `etc/fstab`, `sysctl.conf`, `loader.conf`,
  `rc.conf` are rewritten by `write_config_files()` in `build`,
  which appends filesystem-specific settings.
- `nomad/` — dotfiles for the default `nomad` user's home (Xfce/Openbox
  config, shell rc files, icons). Packed into `/usr/share/nomadbsd/home.nomad.tgz`
  and used by the setup GUI when creating the real user on first boot.
- `src/` — NomadBSD's own tools, built inside the chroot:
  - in-tree: `nomadbsd-setup-gui` (first-boot wizard; see its CLAUDE.md),
    `nomadbsd-reset` (BSD make, installed to `/usr/libexec`; separate `.mac` variant).
  - git submodules (upstream nomadbsd repos): `lbi-gui`, `nomadbsd-chusr`,
    `nomadbsd-adduser-gui`, `nomadbsd-dmconfig`, `nomadbsd-install-gui`.
    Changes to these belong in their own repos.
- `modules/` — kernel modules copied to `/usr/src/sys/modules` in the chroot
  and built there against `FreeBSD-src-sys` (currently `fusefs2`). An optional
  `modules/<m>/prepare` script runs first (fusefs2 copies `sys/fs/fuse` and
  applies `fusefs2.diff`). `/usr/src` is not shipped; the image's pkg db has
  `FreeBSD-src*` unregistered (`stage_var_db`).
- `upload` — release upload script.

## How the image works (relevant when editing rc scripts / build)

- `/usr/local` is not on the root fs directly: it is packed into a
  zstd-compressed uzip image (`/uzip/usr.local.uzip`) and combined with a
  writable layer via unionfs-fuse at `/unionfs/usr/local`
  (`config/etc/rc.d/mount_uzip`). `/usr/local/etc` lives uncompressed at
  `/usr.local.etc`, hence `local_startup="/usr.local.etc/rc.d"` in rc.conf.
- On first boot `nomadbsd-setup-gui` asks for locale/keyboard/user/password,
  grows the root fs (UFS or ZFS) to the full drive, and optionally creates a
  data partition labelled `nomaddata`.
- Disk layout: amd64 uses MBR (+ EFI partition on amd64) with a glabel
  `nomadroot`; the `mac` target uses GPT with `gpt/nomadroot`.

## Conventions

- Scripts are POSIX `/bin/sh` (FreeBSD sh), not bash. Use `local`, `bail`
  for fatal errors (it runs `cleanup` to unmount and detach md devices), and
  `printmsg`/`printerr` for output. Indentation in `build` is 2 spaces;
  rc.d scripts follow FreeBSD style with tabs.
- New rc.d scripts need the `PROVIDE/REQUIRE/BEFORE` header and an
  `*_enable` entry in `config/etc/rc.conf` if enabled by default.
- Trim package files with `FILES_IGNORE_GLOB` in
  `config/usr/local/etc/pkg.conf`, not by deleting them after install: ignored
  files are never registered, so `pkg upgrade` doesn't restore them. No
  comments inside the UCL array (parse error). The llvm patterns are generated
  at build time by `ignore_unneeded_llvm_files`.
- Deliberately dropped; don't reintroduce: a custom kernel (GENERIC gets
  fixes via `pkg upgrade`, kmods are built against it), `pkg lock` on kmods
  (blocks fixes, breaks minor upgrades), UFS1 (spurious fsck with SU+J,
  2038 limit; use `newfs -O 2`).
- `unionfs-fuse` is the static `nomadbsd/unionfs-fuse` fork in `/usr/bin`
  (it mounts `/usr/local`); the fuse3 port is not a drop-in replacement.
- Files carry the BSD 2-clause license header of "The NomadBSD Project".
- Commit messages upstream are short, imperative, one line
  (e.g. "Load cpuctl module").
