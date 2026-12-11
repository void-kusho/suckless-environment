# AGENTS.md — working in this repository

This file is the working context: what the project is, how to verify a
change, and the traps that cost time before. `README.md` is the manual.
There is no second context file — the reasoning behind a decision lives in
the commit that made it, so `git log` is the record.

## What this is

A Wayland suckless desktop — dwl 0.9 (bar, snail, dwindle, adaptive-sync,
locale),
foot, wmenu behind a dmenu shim, slstatus 1.1, a C utility suite, Doom
Emacs — declared for **NixOS** as a flake. The compositor IS the display
server; there is no X server, and XWayland is compiled into dwl for the
clients that still need one. The editor is Doom Emacs; there is no Neovim,
no Helix, no Yazi.

This is the `nixos-wayland` branch. Its sibling `nixos` is the X11 build it
came from — dwm 6.8, st 0.9.3, dmenu 5.4 — and that branch is still the one
`origin/artix` keeps parity with. Also: `guix`, `origin/artix` (the
imperative build and the machine), `guix-wayland` (abandoned, but the prior
art for the Wayland ports in `utils/`).

**Six vendored trees now, three of them dead weight.** `dwm/`, `st/` and
`dmenu/` are still vendored and still build, so `nix flake check` still
proves them, but nothing installs them and nothing in a session reaches
them. Do not theme them, and do not treat a change there as reaching the
desktop — `dwl/config.h`, `foot/foot.ini` and `utils/dmenu-shim/dmenu` are
where those three used to speak from.

## The gate — run both before saying you are done

```bash
nix flake check
nixfmt $(git ls-files '*.nix')
```

`nix flake check` builds the six tools, the utils test suite, the QEMU
host, the entire `nixos-btw` machine (home-manager and disks included), and
— against a throwaway root — `nixosModules.laptop` and the install
template. Nothing that fails it reaches `nixos-rebuild switch`.

**It is not the whole gate on this branch.** Everything this file warns
about below was found by booting the VM and driving it, and a check that
passes proves only that it evaluates and compiles. The session is proven
like this, headless, with no window on anyone's screen:

```bash
nix build .#vm
QEMU_OPTS="-display none -serial file:$D/serial.log -monitor unix:$D/mon.sock,server,nowait" \
  NIX_DISK_IMAGE=$D/disk.qcow2 TMPDIR=$D ./result/bin/run-suckless-vm-vm &
# then over the monitor socket: `sendkey meta_l-ret', `screendump $D/x.ppm'
```

QEMU takes a second `-display`, last one wins, so the gtk option baked into
`hosts/vm.nix` does not have to be removed to do this. `screendump` writes
a PPM of the real framebuffer; read it and look. Four defects on this
branch were invisible to `nix flake check` and obvious in one screenshot:
slstatus' status2d escapes drawn as literal text, foot's deprecated
`[colors]` section, fcitx5 warning about `GTK_IM_MODULE`, and a greeting
gated on `TERM = st-256color` that could never fire again.

`nix fmt` is `nixfmt-tree`, walks out of this tree and exits non-zero on
files that are not ours. Use `nixfmt` on the tracked files.

Faster loops while iterating on one tool:

```bash
nix build .#dwl .#slstatus .#utils
nix run .#vm          # boots to dwl, grabs the keyboard via -display gtk,grab-on-hover=on
```

Only a booted session proves runtime behaviour. Every finding this file
warns about was found by booting or driving the session, not by reading.

## Where things live

| Path | Owns | Never contains |
|---|---|---|
| `dwl/` | the compositor: vendored dwl 0.9, its `config.h`, its four patches | a host fact |
| `foot/foot.ini` | the terminal, in place of `st/config.h` | — |
| `utils/dmenu-shim/` | `dmenu` → `wmenu` translation, and the two desktop-entry scripts, as shell | C |
| `nix/module.nix` | the desktop: `programs.suckless-environment`, the `dwl-session` launcher and the `dwl-autostart` script it passes to `dwl -s`, fonts, fcitx5/mozc, Ly, nix-ld, `/etc/xdg` files | a disk, a user, a hostname |
| `nix/laptop.nix` | the chipset: firmware, microcode, modesetting, VA-API, QuickSync, flatpak portal | same |
| `nix/lib.nix` | the shared builder for the five vendored Makefiles | tool-specific flags |
| `nix/packages.nix` | the derivations themselves | host or user config |
| `hosts/nixos-btw/` | the reference machine, whole — disks, user, bootloader, monitor layout | anything anyone imports |
| `hosts/vm.nix` | the disposable QEMU host | real disks |
| `templates/laptop/` | a teaching copy of the host with the disks removed, for `nix flake init -t .#laptop` | UUIDs |

When the host and the template drift, the host is right.

## Traps

- **`src` is the working tree.** A binary you built by hand is newer than
  its sources, `make` skips the compile, and the store gets a foreign
  binary that asks for `/lib64/ld-linux-x86-64.so.2`. Three layers guard
  it: `preBuild = "make clean"` in `nix/lib.nix`, a `postFixup` that fails
  on any interpreter outside the store, and `.gitignore` for all eleven
  build products. If you add a tool, add its products to `.gitignore`.
- **Vendored tools keep their upstream Makefiles and `config.h`.** Fix
  behaviour in `config.h` or in `patches/*.diff`; do not restructure the
  C. A `config.def.h` is upstream's and stays untouched — with one
  exception, `dwl/config.def.h`, because `dwl-adaptive-sync-*.diff` adds a
  field to `MonitorRule` and a patch that changes a struct has to change
  the example that initialises it.
- **`dwl` needs `__structuredAttrs`.** Its make flags carry spaces
  (`XLIBS="xcb xcb-icccm"`); without it the attr is split on whitespace
  and `xcb-icccm` arrives as a make goal. `nix/lib.nix` takes a
  `structuredAttrs` argument for exactly this one caller.
- **`utils/` carries no `config.h` on this branch** — the backends are in
  the `.c` files. `.gitignore` blocks a `config.h` there. This branch
  speaks `systemctl` where `origin/artix` speaks `loginctl`: elogind and
  systemd disagree about who owns the power verbs.
- **An option that defaults to the wrong thing is how a decision comes
  back.** No compositor option remains for exactly this reason — and on
  this branch the compositor is not optional at all, it is dwl.
- **Nothing in a session exists before the compositor.** On X11 the server
  was already up and `$DISPLAY` already set when the window manager was
  exec'd, so daemons could start before it. Here there is no socket and no
  `WAYLAND_DISPLAY` until dwl runs, and a Wayland client started earlier
  does not fail loudly — swaybg and swayidle just exit, and the desktop
  merely looks wrong. That is why `dwl-autostart` is a separate script
  handed to `dwl -s`, which `run()` forks only after the socket exists
  (`dwl.c:2603`), and why the autostart hook is sourced there and not in
  the launcher.
- **Session state** (monitor MODE, pointer warp) lives in
  `~/.config/suckless/autostart.sh`, never in `nix/`. The POSITION of each
  output and its adaptive-sync bit live in `dwl/config.h`'s monrules
  instead — `wlr-randr` 0.5.0 has no `--adaptive-sync` flag, and passing
  one kills the sourced hook outright.
- **The parity rule is narrower on this branch.** On `nixos` it reads: keep
  `st/config.h`, `dmenu/config.h`, `dunst/dunstrc` and
  `fcitx5/{profile,config}` byte-identical with `origin/artix`. Here only
  `fcitx5/{profile,config}` still holds. The rest are **documented
  exceptions, on the owner's request**, and they must NOT be ported back:

  - `dunst/dunstrc` — the symbiote palette (`#151515` field, `#949494`
    body, `#ffffff` emblem, `#3d3d3d` edge, `#c67777` the only non-grey).
    Urgency is told apart by the frame, not by the text.
  - `slstatus/config.h` — a THIRD divergence on top of the two below: the
    `^c#RRGGBB^` status2d escapes are gone. `grep -c status2d dwl.c` is 0,
    so dwl's bar drew every one of them as literal text across the top of
    the screen. Only the escapes were removed; every glyph and separator
    is still artix's.
  - `st/config.h` and `dmenu/config.h` — still byte-identical with
    `origin/artix`, and that is now an accident rather than a rule:
    neither tool is installed, so nothing on this branch can diverge them.
    Leave them alone.

  The two files below are out of parity on BOTH NixOS branches, on the
  owner's request, and are to be ported to `origin/artix` to close it:
  - `dwm/config.h` — inert here (dwm is not installed), kept for the
    `nixos` branch. The same table and the same two bindings now live in
    `dwl/config.h`, backed by `dwl-locale-*.diff`, so the feature is not
    missing on this branch — it moved. `Super+i` spawns `dmenu-locale`
    and `incnmaster`
    moved to `Super+Shift+i` (plus the `localecmd` array); and the
    `translations` table that gives the tags and the layout names in the
    session's language, with `layouts` no longer `const` because
    `localize()` in `dwm.c` rewrites the symbols.
  - `slstatus/config.h` — the clock is `%x %H:%M`, the locale's own date
    order, rather than a hardcoded `%Y年%m月%d日`; `unknown_str` and the
    muted marker are symbols rather than English words.

  Both are backed by a C change recorded under the tool's `patches/`:
  `dwm-locale-*.diff` and `slstatus-locale-*.diff`. The second is one
  line — `setlocale(LC_ALL, "")` — and without it `%x` is frozen at the C
  locale's `12/09/26` whatever the session exports.
- **Ly remembers the session; it does not read `defaultSession`.** The
  nixpkgs Ly module passes that option on only as `auto_login_session`,
  under `optionalAttrs dmcfg.autoLogin.enable`, so with autologin off the
  generated `/etc/ly/config.ini` names no session at all. What Ly starts
  is the index it saved for that user in `/etc/ly/save.txt`, and its list
  is `shell`, `xinitrc`, then the crawled desktop files — index 0 is a
  bash prompt on tty1, index 2 is dwl here. A user with no line yet is
  seeded at 0, and a saved index is clamped to the list rather than reset
  (ly 1.4.1 `src/main.zig:325`, `:766-860`, `:1119`), so both a fresh
  machine and a shell picked once while debugging keep landing in a
  shell. It looks exactly like "dwl does not open" and leaves nothing
  behind: no journal line, no process, no core, because the compositor
  was never started. Check that it ran before debugging it —
  `journalctl -b | grep dwl`, `coredumpctl list`,
  `ls /run/user/1000/wayland-*`, and the one child of the PAM session in
  `ps -ef --forest` — then read `/etc/ly/save.txt`.
- **The greeter and the TTY have sixteen colours, and they are not
  negotiable.** Ly 1.4.1 takes real 24-bit colour and the generated
  `/etc/ly/config.ini` really does say `bg=0x00151515`, but it draws on the
  Linux VT, which quantises every 24-bit sequence to one of sixteen and
  then renders that index from the current palette. A screendump of the
  greeter measured 99.6 % `#000000` and 0.4 % `#aaaaaa` -- the stock
  palette, with the configured values discarded in between. `console.colors`
  in `nix/module.nix` is the only lever that changes what the framebuffer
  can display; with it the same screendump is 99.6 % `#151515`. Setting a
  colour in Ly's own options and not in the palette changes nothing you can
  see. **The palette needs a reboot, not a logout**: NixOS does not apply
  `console.colors` with `setvtrgb`, it passes the sixteen as kernel
  parameters (`vt.default_red` and its two siblings), so the generation
  carries them but the running kernel was booted without them. After a
  `nixos-rebuild switch` the greeter is still stock black-and-grey, and
  `/proc/cmdline` says why -- compare it against
  `/run/current-system/kernel-params`. The dwl session itself is unaffected
  either way; it never touches the console palette.
- **`/etc/xdg/gtk-3.0/settings.ini` does not actually apply the GTK theme.**
  It is kept and it is correct, but on its own a GTK 3 window came up
  Adwaita: measured 63.6 % `#2d2d2d` and 16 % `#353535`, where Graphite's
  greys are `#0F0F0F` and `#121212`. The theme was installed and
  discoverable -- lxappearance listed it -- and only the dark PREFERENCE
  was honoured. `programs.dconf` and `org/gnome/desktop/interface` are what
  GTK 4, libadwaita and xdg-desktop-portal read, and with those set the
  window measures 78.3 % `#0F0F0F` and contains zero saturated pixels.
  This was almost certainly broken on the `nixos` branch too, where
  Arc-Dark and Adwaita-dark are both just "a dark window" to the eye; a
  palette this narrow is what made it measurable. Check a theme by sampling
  pixels, not by reading the config that names it.
- **No compiler in the system.** Toolchains are `nix shell nixpkgs#…`; the
  user's home-manager list is the user's call. nix-ld exists for foreign
  binaries — list *direct* dependencies only, anything reached through it
  carries its own RUNPATH.
- **Documents describe the state that exists.** Check a claim against the
  machine or the evaluation before writing it, and write it in the tense
  that is true. This is a rule, not a style preference.

## Working language

Talk to the owner in **English**. Write code, comments and docs in
**English**. No emojis unless asked. Do not commit unless asked.

## When a change is not obvious

`nix store diff-closures` against the running system measures the cost of
a change instead of guessing it. `nix eval` proves a claim about
evaluation. Driving the live session with `xdotool` (through dwm itself,
not around it) is how the keybinding findings were made. The commit
message records the method next to each finding, next to the change it
describes.
