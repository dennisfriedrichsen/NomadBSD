# CLAUDE.md

NomadBSD is a persistent live system for USB flash drives, based on FreeBSD
(currently `RELEASE=14.3-RELEASE`, set in `build.cfg`). This repo is a fork of
`github.com/nomadbsd/NomadBSD`; `origin` points at the fork.

There is no application to "run" here: the repo is a POSIX `sh` build system
plus the files that get copied into the image.

## Building (FreeBSD host only, as root)

The build cannot run on Linux. It uses `chroot`, `mdconfig`, `gpart`, `glabel`,
`newfs`, `zpool`, `mkuzip`, `sysrc`, `pkg`, and needs a ports tree at
`PORTSTREE` (`/usr/ports`) plus `mkfontscale`, `markdown`, `git` installed.
On a non-FreeBSD dev machine, edits can only be checked statically
(e.g. `sh -n build`, `shellcheck -s sh`), not built.

```sh
./build all                # full build -> nomadbsd-<base>-<git tag/id>.<arch>.<fs>.img
./build -a i386 -f ZFS all # arch: amd64 | i386 | mac ; fs: UFS | ZFS
./build resume             # continue from the stage recorded in .failed-stage
./build clean              # wipe work/ (base system, dists, uzip)
./build <stage> ...        # run individual stages, e.g. ./build setupgui image
./build -d ...             # set -x tracing
./release [-P]             # batch-build all release images (amd64/mac x ufs/zfs, i386 ufs)
```

`build.hlp` lists every stage command. Build state lives in `work/`
(`WORKDIR`), with the chroot base system in `work/sys` (`SYSDIR`).
`.failed-stage` and `.prev_build.cfg` are state files written in the repo root.

Submodules under `src/` must be checked out (`git submodule update --init`);
in this clone they are currently **not initialized**.

## Layout

- `build` — the whole build pipeline (~1600 lines of sh). `all()` runs
  `_init` (create_base + init_base), `update_base`, `build_kernel`, then
  `BUILD_STAGES` in order. Each stage is saved to `.failed-stage` before it
  runs so `resume` can restart there. Add new stages to `BUILD_STAGES`, the
  command dispatcher `case` at the bottom, and `build.hlp`.
- `build.cfg` — user-tunable settings: ARCH, FILESYSTEM, RELEASE, partition
  sizes, labels (`nomadroot`/`nomaddata`), ZFS pool name, kernel options,
  `PORTSLIST` (ports built from source with `<port>_OPTS`), NVIDIA driver
  versions, `GIT_REPOS` + `<repo>_BUILD_CMD` (DSB* tools). Settings that
  differ by filesystem are shell functions named `${FILESYSTEM}_...`
  (e.g. `UFS_LOADER_SETTINGS`), invoked indirectly by `build`.
- `common` — shared helpers sourced by `build` and `release`: `cecho`,
  `printmsg`/`printwarn`/`printerr`, `get_version`, `imagename`.
- `pkg.list` — binary packages (`category/port`) installed into the image.
  `PKG_EXCLUDE_i386` in `build.cfg` filters it for i386.
- `config/` — overlay copied verbatim (tar, owned root:wheel) onto the image's
  `/`. Notable: `config/etc/rc.d/*` (NomadBSD-specific rc scripts such as
  `mount_uzip`, `initgfx`, `mount_enc_zfs`, `load_acpi`), `config/boot/`
  (loader.conf, Lua/4th boot menu branding), `config/usr/bin/*` (helper
  scripts), `config/usr/local/etc/*`, themes/icons under `config/usr/local/share`.
  Some files are not copied as-is: `etc/fstab`, `sysctl.conf`, `loader.conf`,
  `rc.conf`, `rc.shutdown` are rewritten by `write_config_files()` in `build`,
  which appends filesystem-specific settings.
- `nomad/` — dotfiles for the default `nomad` user's home (Xfce/Openbox
  config, shell rc files, icons). Packed into `/usr/share/nomadbsd/home.nomad.tgz`
  and used by the setup GUI when creating the real user on first boot.
- `src/` — NomadBSD's own tools, built inside the chroot:
  - in-tree: `nomadbsd-setup-gui` (first-boot wizard; see its CLAUDE.md),
    `nomadbsd-reset` (BSD make, installed to `/usr/libexec`; separate `.mac` variant).
  - git submodules (upstream nomadbsd repos): `lbi-gui`, `nomadbsd-chusr`,
    `nomadbsd-adduser-gui`, `nomadbsd-dmconfig`, `nomadbsd-install-gui`,
    `nomadbsd-update`. Changes to these belong in their own repos.
- `modules/` — kernel modules copied to `/usr/src/sys/modules` in the chroot
  and built there (currently `fusefs2`).
- `patch/usr/src/*.diff` — patches applied to the base system source before
  `build_kernel`.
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
- Disk layout: amd64/i386 use MBR (+ EFI partition on amd64) with a glabel
  `nomadroot`; the `mac` target uses GPT with `gpt/nomadroot`.

## Conventions

- Scripts are POSIX `/bin/sh` (FreeBSD sh), not bash. Use `local`, `bail`
  for fatal errors (it runs `cleanup` to unmount and detach md devices), and
  `printmsg`/`printerr` for output. Indentation in `build` is 2 spaces;
  rc.d scripts follow FreeBSD style with tabs.
- New rc.d scripts need the `PROVIDE/REQUIRE/BEFORE` header and an
  `*_enable` entry in `config/etc/rc.conf` if enabled by default.
- Files carry the BSD 2-clause license header of "The NomadBSD Project".
- Commit messages upstream are short, imperative, one line
  (e.g. "Load cpuctl module").
