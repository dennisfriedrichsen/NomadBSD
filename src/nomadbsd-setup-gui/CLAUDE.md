# CLAUDE.md — nomadbsd-setup-gui

First-boot setup wizard for NomadBSD. Built and installed inside the image
chroot by `build_setupgui()` in the top-level `build` script
(`./build setupgui`), which passes `-DROOTLABEL -DDATALABEL -DPOOLNAME
-DASHIFT -DFILESYSTEM` and `-DMAC=1` for the mac target.

## Architecture

Two parts that talk over a command line interface:

- **Frontend** (`src/`, C++17 + Qt6 Widgets): `wizard.cpp` is a `QWizard`
  that collects locale, keyboard, timezone, user/password, shell, default
  apps, and data-partition/encryption choices. It never touches the disk itself.
- **Backend** (`backend/nomadbsd-setup.in`, Perl): installed as
  `/usr/libexec/nomadbsd-setup`. The frontend runs it via `QProcess` using the
  command strings in `src/backend.h` (`locales`, `kbdlayouts`, `timezones`,
  `shells`, ..., `commit`). Query commands print lists on stdout; `commit`
  reads the chosen configuration from stdin and applies it (creates the user
  from `/usr/share/nomadbsd/home.nomad.tgz`, grows the UFS/ZFS root, optional
  data partition / GELI or encrypted ZFS dataset, writes rc.conf, keymaps,
  Xorg config). `-n` is a dry-run mode that only prints what it would do.
  `bootstrap-gui` starts an X server and launches the frontend.
- **Disk-layout modules** (`backend/*.pm`): exactly one is loaded via
  `use nomadbsd_setup_@MODULE_ARCH@`, chosen in `CMakeLists.txt`:
  `pc` (UFS, MBR), `mac` (UFS, GPT), `zfs` (any arch). Each provides
  `get_rootdev`, and the UFS ones `get_datadev`/`mkdatapart`/`mkdatafs`/`mkgelidata`.

`@VAR@` placeholders in `defs.h.in` and `backend/nomadbsd-setup.in` are filled
by `configure_file()`; edit the `.in` files, not generated output.
`files/*` is installed to `/usr/share/nomadbsd-setup` (templates such as
`rc.conf.in`, `xinitrc`).

## Build / test

Requires FreeBSD with Qt6 (normally only built in the chroot):

```sh
mkdir build && cd build && cmake -DFILESYSTEM=UFS .. && make
```

The backend can be exercised without touching disks via
`nomadbsd-setup -n commit`. Perl syntax check: `perl -c` on the configured script.

## Conventions

- C++ uses FreeBSD style(9)-ish formatting: tabs, `return (x);`, function
  names on their own line.
- User-visible strings go through `tr()`. After changing them, update the
  `.ts` files in `locale/` (`lupdate`) — they are compiled into the binary by
  `qt_add_translations`.
- Keep frontend/backend command names in `src/backend.h` and `usage()` /
  the dispatcher in `nomadbsd-setup.in` in sync.
