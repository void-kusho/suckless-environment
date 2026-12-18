# AGENTS.md — working in this repository

This file is the working context: what the project is, how to verify a
change, and the traps that cost time before. `README.md` is the manual.
There is no second context file — the reasoning behind a decision lives in
the commit that made it, so `git log` is the record.

## What this is

A Wayland suckless desktop — dwl 0.9 (bar, snail, dwindle, adaptive-sync,
locale, cursor, lockcolor, attachaside),
foot, bemenu behind the `menu` shim, slstatus 1.1, a C utility suite,
Helix — declared for **NixOS** as a flake. The compositor IS the display
server; there is no X server, and XWayland is compiled into dwl for the
clients that still need one. The editor is **Helix**, since 2026-12-18,
and before that it was Doom Emacs; there is no Neovim, no Vim beyond the
one in the user's own home-manager list, and no Yazi. The browsers are
Brave and LibreWolf.

This branch is **`main`**, the trunk. Every branch it grew from is
obsolete and kept as history only: `nixos` (the X11 build this came from —
dwm 6.8, st 0.9.3, dmenu 5.4), `origin/artix` (the imperative build and the
machine it ran on), `guix`, and `guix-wayland` (abandoned, but the prior art
for the Wayland ports in `utils/`). Nothing here is kept in step with any of
them.

**Three trees build, and the X11 trio is gone.** `dwl/`, `slstatus/` and
`utils/` are what `nix flake check` proves. `dwm/`, `st/` and `dmenu/` were
DELETED: they compiled under the gate while installing nothing and reaching
no session, which is a gate that can fail for a desktop nobody runs.
`dwl/config.h`, `foot/foot.ini` and `utils/menu-shim/menu` are where those
three used to speak from, and `git log` is where they still exist.

## The gate — run both before saying you are done

```bash
nix flake check
nixfmt $(git ls-files '*.nix')
```

`nix flake check` builds the three tools, the utils test suite, the QEMU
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
`hosts/vm.nix` does not have to be removed to do this.

`hosts/vm.nix` boots straight into dwl with `ly.enable = false`, so anything
about the GREETER — the logout path above all — cannot be driven there as it
stands. Build a throwaway host on top of it instead of editing the tracked
one: `ly.enable = mkForce true`, `getty.autologinUser = mkForce null` (ly
owns tty1), and seed `/etc/ly/save.txt` with `<user>:2`, or the greeter opens
on index 0, which is a bash prompt. `screendump` writes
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
| `dwl/` | the compositor: vendored dwl 0.9, its `config.h`, its nine patches | a host fact |
| `foot/foot.ini` | the terminal | — |
| `helix/` | the editor: `config.toml` and `themes/symbiote.toml`, installed by home-manager and NOT by the module — see the trap | a host fact |
| `utils/menu-shim/` | `menu`, the dmenu-flag → `bemenu` translation, and the two desktop-entry scripts, as shell | C |
| `nix/module.nix` | the desktop: `programs.suckless-environment`, the `dwl-session` launcher and the `dwl-autostart` script it passes to `dwl -s`, fonts, fcitx5/mozc, Ly, nix-ld, `/etc/xdg` files | a disk, a user, a hostname |
| `nix/laptop.nix` | the chipset: firmware, microcode, modesetting, VA-API, QuickSync, flatpak portal | same |
| `nix/lib.nix` | the shared builder for the three Makefiles | tool-specific flags |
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
  on any interpreter outside the store, and `.gitignore` for every build
  product. If you add a tool, add its products to `.gitignore`.
- **Vendored tools keep their upstream Makefiles and `config.h`.** Fix
  behaviour in `config.h` or in `patches/*.diff`; do not restructure the
  C. A `config.def.h` is upstream's and stays untouched — with one
  exception, `dwl/config.def.h`, because `dwl-adaptive-sync-*.diff` adds a
  field to `MonitorRule` and a patch that changes a struct has to change
  the example that initialises it.
- **A vendored tool's version is upstream's claim, not this repository's,
  and for slstatus the two disagreed.** `slstatus/config.mk` says
  `VERSION = 1.1`, and so does upstream master — suckless has cut no
  release since the 1.1 tag — so the Makefile and `slstatus -v` are
  faithful and must not be "corrected". What was wrong was
  `nix/packages.nix`, which labelled the derivation `1.1` when the source
  is master **ten commits past that tag**: `614c275` ("license: bump
  copyright year", 2026-02-12). It is now
  `version = "1.1-unstable-2026-02-12"`, which is Nix metadata only —
  `nix/lib.nix` merely does `inherit version src` and never passes
  `VERSION` to make, so the binary still reports upstream's `1.1`.

  How to pin a vendored revision, which is worth repeating for `dwl`:
  reverse every patch in the tool's `patches/` off the vendored tree, then
  diff the result against each commit from the last tag to master and look
  for the single exact match. Both slstatus patches reverse cleanly, and
  the first clue was cheaper still — `LICENSE` read `2016-2026` where the
  1.1 tarball reads `2016-2025`, and `util.h` carried an `lscanf()` the
  release does not have. Upstream is four commits ahead as of 2026-12-18
  (an IPv4 `getnameinfo` size fix, Linux wifi buffer overflows, an OSS
  mixer uninitialised read, an OpenBSD swap leak); none is reached by this
  `config.h`.

  **`slstatus/config.def.h` was the one file that broke the match, and it
  is upstream's again.** It had held a stale copy of the X11 branch's own
  config — Tokyo Night `status2d` escapes, `Muted` as a word, the
  hardcoded `%Y年%m月%d日` clock — all three of which this branch
  deliberately removed from `config.h`. Restoring it was measured, not
  assumed to be free: the Makefile's `config.h:` rule copies
  `config.def.h` only when `config.h` is ABSENT, `clean` does not remove
  `config.h`, and `slstatus/config.h` is TRACKED, so no compiler here ever
  reads the file. The proof is that the restore moved the derivation
  (`wddc63ay…` → `rxwvg213…`, because `src` is the whole directory) and
  left `bin/slstatus` byte-identical at sha256 `d72ba94c…`. There was no
  revision to choose either: upstream has not touched `config.def.h` since
  `af508f0`, which predates the 1.1 tag, so it is the same file at the
  tag, at `614c275` and at master. With it back, the vendored tree with
  both patches reversed differs from `614c275` in exactly ONE file —
  `config.h`, which upstream does not ship at all (33 files there, 34
  here). Build it by hand with `config.h` deleted and upstream's default
  compiles clean under `-pedantic -Wall -Wextra` and links no X.

  **A file no compiler reads still costs a rebuild.** That same restore
  changed no closure — `nix store diff-closures` between the two
  `nixos-btw` toplevels prints nothing, and their path-NAME sets are
  identical — and still rewrote 33 store paths, every one of them a path
  that embeds slstatus' own: the binary, `dwl-session` and its desktop
  entry, `system-path`, `etc`, `set-environment`, the dbus and polkit
  units with their restart triggers, and both system variants (the
  `japanese` specialisation doubles most of them). `src` is the working
  tree, so editing a comment is editing the derivation.

- **The menu utilities are `menu-*`, and the shim is `menu`: there is no
  dmenu here to be named after.** They were `dmenu-session`,
  `dmenu-cpupower`, `dmenu-clip`, `dmenu-clipd`, `dmenu-locale`,
  `dmenu_run_desktop`, `dmenu_path_desktop` and a shim installed as
  `dmenu`, which read as an X11 desktop to anyone opening `sw/bin`. The
  program underneath has been bemenu since the port, the `dmenu/` tree was
  deleted, and no dmenu derivation is in the closure at all. `menu` was
  free among all 1150 binaries in `sw/bin` before taking it — check that
  before renaming into a generic name, not after.

  **The flag vocabulary is still dmenu's, and that is not a leftover.**
  `utils/common/menu.c` builds a dmenu command line, `dwl/config.h`'s
  MENUARGS passes dmenu's `-c -bw -fn -nb -nf -sb -sf`, and
  `utils/menu-shim/menu` translates all of it into bemenu's fourteen
  slots. Renaming the binaries did not touch that, and the comments that
  still say "dmenu" about FLAGS are correct where they stand. What changed
  is only the name of the program being exec'd — one `execvp` in
  `common/menu.c`, one `SCRIPTS` entry in `utils/Makefile`, one pipeline in
  `menu-run-desktop`, one `exec` in the portal chooser, and the `pkill -x`
  guard in `menu-session`.

  **The one part that is NOT cosmetic is the clipboard cache.**
  `CACHE_DIR_NAME` went from `dmenu-clipboard` to `menu-clipboard` in all
  four of `menu-clip`'s and `menu-clipd`'s config headers, so an existing
  `~/.cache/dmenu-clipboard` is orphaned rather than migrated and the
  history looks empty on the first session after the switch. The daemon's
  `flock` is `$dir/.lock`, inside that directory, so it moves with it and
  needs nothing extra. One command fixes a machine that had history:

      mv ~/.cache/dmenu-clipboard ~/.cache/menu-clipboard

  Proved end to end rather than reasoned about: `menu-session` execs
  `menu` execs `bemenu` (fake `bemenu` on PATH, argv to stderr so every
  utility saw a cancel); all three test suites pass with `MenuCtx` and
  `menu_open/write/read/close`; and `Super+d` in the headless VM drew the
  real centred box with its 1px white border, an empty title, a visible
  cursor and the actual `.desktop` list — 27,965 pixels changed against
  the no-menu frame and `#151515` went from 32,159 to 91,852.

- **`dwl` needs `__structuredAttrs`.** Its make flags carry spaces
  (`XLIBS="xcb xcb-icccm"`); without it the attr is split on whitespace
  and `xcb-icccm` arrives as a make goal. `nix/lib.nix` takes a
  `structuredAttrs` argument for exactly this one caller.
- **Only two of `utils/`'s seven carry no `config.h`.** `menu-session`
  and `menu-cpupower` keep their backends in the `.c` files, and
  `.gitignore` blocks a `config.h` for those two alone, so the guix
  branch's generated copies cannot be committed here after a branch
  switch. The other four — `battery-notify`, `brightness-notify`,
  `menu-clip`, `menu-clipd` — track a `config.h` AND a `config.def.h`
  like any suckless tool. This file claimed the blanket version until
  2026-12-18; `git ls-files 'utils/*/config*'` is the check. This branch
  speaks `systemctl` where `origin/artix` speaks `loginctl`: elogind and
  systemd disagree about who owns the power verbs.
- **`/etc/bashrc` gets the last word, and it used it three times.**
  `programs.bash.interactiveShellInit` is a `lines` option that nixpkgs
  **also defines**, and the module system concatenates its definition after
  this repo's. That definition is, in order
  (`nixos/modules/programs/bash/bash.nix:142`):

      set +h / ${promptInit} / ${promptPluginInit} / ${bashAliases}

  so three NixOS defaults land after all of `bash/bashrc` and win:

  1. `promptInit` — reassigned `PS1`. Set to `""`.
  2. `promptPluginInit` — `enableLsColors` **defaults to true** and puts
     `eval "$(dircolors -b)"` there, replacing `LS_COLORS`. Set to `false`.
  3. `bashAliases` — `environment.shellAliases` defaults
     (`ls`, `ll`, `l`). `ll` became `ls -l`, losing `-h`. `ll` and `ls` are
     set to `null`, which the generator filters out.

  All three are silent, and the second and third stayed hidden for a
  different reason each: stock dircolors paints directories `01;34` and
  symlinks `01;36`, and `console.colors` maps blue and cyan onto greys, so
  a listing came out monochrome and plausible in the wrong vocabulary; and
  a wrong `ll` just prints bytes instead of `10M`.

  **The pattern is confined to text concatenation.** Everything else in
  this config is a typed option the module system MERGES, where a conflict
  is an evaluation error rather than a silent last-writer. Audited with the
  system built, not guessed: `/etc/bashrc` now has zero names assigned
  twice, `/etc/profile` has none, `/etc/set-environment`'s only two repeats
  are deliberate prepends (`PATH`, `NIX_PATH`), this repo's fontconfig rule
  sorts last at `99-suckless-cjk-lang.conf`, and no variable
  `dwl-session` exports is re-set by anything that runs after it. The check
  is worth repeating after a nixpkgs bump: read the generated
  `/etc/bashrc` and look for a name assigned twice.
- **The palette is in seven files, and one of them hides from grep.** The
  symbiote greys are declared in `dwl/config.h` (the reference, with the
  measurements), `foot/foot.ini`, `dunst/dunstrc`, `tmux/tmux.conf`,
  `helix/themes/symbiote.toml` (which replaced `doom/config.el` on
  2026-12-18), `nix/module.nix` (Ly's own options, `console.colors`
  AND all thirty of swaylock's colours in `lockArgs`)
  and `bash/bashrc`. The last one writes them as **decimal** SGR triples —
  `38;2;180;180;180` — so `grep b4b4b4` across the tree returns six files
  and a clean conscience, and the prompt keeps the old value. Found exactly
  that way: after the greys were lifted, the bar measured `#b4b4b4` and the
  shell prompt still measured `#8a8a8a` in the same screendump.
  The greys are the wallpaper's sample **lifted one step** and the anchors
  are not: `#151515`, `#ffffff` and `#c67777` are the image's own values and
  never move; everything between them does, together. Body text is
  `#b4b4b4` (8.81:1 on the field, was `#949494` at 6.02:1) and the dimmest
  printable grey is `#a0a0a0` (6.98:1), so even a TUI's "dim" clears the
  4.5:1 floor. A ramp that moves in one file only is two palettes — check a
  colour by sampling pixels, not by reading the file that names it.
- **The menu is bemenu, and the four dmenu colours are not four.**
  `dwl/config.h` passes `-c` and `-bw 1` on every menu, exactly as the X11
  build's `dwm/config.h` did, and wmenu honoured neither — it has no geometry
  options at all, so the shim dropped both and `Super+d` opened a
  full-width strip along the top edge where the X11 branch has a centred
  box. That is wmenu's only shape, and upstream declined to carry a
  centring patch (codeberg.org/adnano/wmenu issue #68), so the menu is
  **bemenu** and `utils/menu-shim/menu` translates into it. Two more
  settings came back with the centring, and neither is a flag dwl passes:
  `lines = 5` and `min_width = 500` were compiled into `dmenu/config.h`,
  which this branch no longer carries, so they live in the shim as `lines`
  and `width` — a fraction, because bemenu's `-W` is a fraction of the
  output and cannot fit a box to its content the way dmenu's centre patch
  does. And dmenu paints four colours where bemenu paints fourteen: every
  slot the shim leaves alone keeps a default that belongs to no palette
  here, which is why the prompt measured `#005577` on a desktop whose
  brightest colour is `#ffffff`. Two of those slots fail silently.
  `--cf` and **not** `--cb` is the text cursor, so a cursor set to the
  background is not missing, it is invisible; and `-p` must be passed even
  when empty, or bemenu titles the menu `bemenu` and draws that title in
  the input row. Screendump the menu after touching the shim: every one of
  these passed `nix flake check`.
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
- **A pipeline ends when its LAST member exits; it does not END until all
  of them have.** The launcher in `nix/module.nix` used to be
  `exec bash -c 'while :; do slstatus -s; sleep 1; done | exec dwl -s ...'`,
  and that one line is why logging out never came back to the greeter. When
  dwl closes the read end it is SLSTATUS that takes the SIGPIPE — the shell
  running the loop never writes to the pipe itself, so it never gets one —
  and the supervisor then does its job and restarts it, once a second,
  forever. bash never returns, `dwl-session` never exits, and ly's
  `waitpid()` on the session process never returns (ly 1.4.1
  `src/auth.zig:151`). It reads as a greeter that will not come back and it
  is ly waiting, correctly, for a session that cannot end. The compositor
  now runs in the FOREGROUND, with the supervisor a background job writing
  into a FIFO, and the launcher kills it after dwl returns.

  Two facts worth keeping, both read out of `dwl.c` rather than guessed:
  dwl's `-s` child is `setsid()`'d (`dwl.c:2713`) and `cleanup()` SIGTERMs
  that whole process group (`dwl.c:986`), so **every daemon
  `dwl-autostart` starts is torn down by the compositor itself** — reach
  for more `pkill` only for something outside that group, which slstatus
  was. And ly sends SIGTERM to the session's DIRECT child, which is now the
  launcher and no longer dwl, so the launcher forwards it.

- **The lock screen can only be themed through argv.** swaylock reads
  `$XDG_CONFIG_HOME/swaylock/config`, `~/.swaylock/config` and
  `SYSCONFDIR/swaylock/config` — and on a Nix build the last one is
  `$out/etc/swaylock/config`, inside the package's own store path, under
  its hash. There is no `/etc/swaylock` for a module to write, so
  `nix/module.nix` installs a wrapper named `swaylock` in place of
  `pkgs.swaylock` (two packages with the same `bin/` name collide) and
  `menu-session` and swayidle both just spawn `swaylock`. Every one of its
  thirty colours is set: a slot left alone keeps a default from no palette
  here, exactly as the bemenu prompt did. swaylock also cannot blur —
  `--effect-blur` is swaylock-effects, a fork — so the blurred wallpaper is
  a build-time derivation, and its two numbers were MEASURED: at sigma 32
  mean edge energy falls 6.005 → 0.391, and 40 % of `#151515` mixed in is
  the first step at which every colour used clears 3:1 against the
  brightest pixel under the ring. The emblem is white and the ring is drawn
  over the centre of the output, which is where the emblem is: unblurred,
  that is a white ring at 1.00:1.

- **A crosshair and nothing else is slurp dying, not slurp drawing.** Print
  opened a selection that had no dim and no rectangle, and the reason is
  that slurp 1.5.0 **segfaults** before it paints: it builds its XKB state
  in `keyboard_handle_keymap()` and checks nothing, `xkb_state_new()`
  passes a NULL keymap straight through, and both keyboard handlers
  dereference that state unguarded. dwl delivers `wl_keyboard.enter` and
  `.modifiers` on a keyboard it has not yet sent a keymap to -- wlroots'
  behaviour when the seat has no active keyboard as the client binds -- and
  the first modifiers event reads through NULL. Measured: SIGSEGV in
  `xkb_state_update_mask`, `rdi = 0x0` on `mov (%rdi),%eax` in the core,
  9 runs in 10. It is a RACE, so once in ten the dim reaches the screen
  first, and it vanishes under both `gdb` and `WAYLAND_DEBUG=1`, which are
  slow enough that the keymap always wins -- so the two tools you would
  reach for first both say the bug is not there. `nix/patches/` carries the
  fix and `coredumpctl info slurp` is how it was found; when a Wayland
  client "does nothing", check whether it is still alive before looking at
  what it drew (`pgrep -x`, exit 139, `coredumpctl list`).
- **A screenshot that only reaches the clipboard loses it on cancel.** The
  binding was `grim -g "$(slurp)" - | wl-copy`, and pressing Print then
  Escape WIPED the clipboard: slurp prints nothing and exits non-zero,
  `grim -g ""` then fails with `invalid geometry` and writes zero bytes,
  and wl-copy publishes those zero bytes as an empty `text/plain`
  selection. Measured both ways against a sentinel string -- the old
  pipeline left `[]`, the `screenshot` script leaves the sentinel. It also
  saved nothing (flameshot, which it replaced on the X11 branches, wrote
  files) and said nothing, so a failed grab and a good one looked alike.
  `screenshot` in `nix/module.nix` is region/output/screen, a dated PNG in
  `~/Pictures/screenshots` AND the clipboard, and a dunst notification with
  `-i "$file"` so the shot is confirmed by looking at it. `wl-copy
  --type image/png` is explicit: wl-copy infers the type through
  `xdg-mime`, which nothing here depends on, and an inferred type would
  silently become `text/plain`.
- **slurp has four colour slots and the defaults suit no desktop here.**
  Same trap as the bemenu prompt, one tool over: stock slurp washes the
  screen in 25 % WHITE, which on a field that is 59.6 % `#151515` inverts
  the desktop for as long as the selection lasts. `render.c` paints under
  `CAIRO_OPERATOR_SOURCE` throughout, so every colour REPLACES what is
  under it -- which is what makes `-s 00000000` a hole rather than a tint
  -- and `-d`'s dimensions text is drawn in `colors.border`, so `-c` is two
  things and there is no fifth slot. The dim is `#151515` at 65 %: measured
  on this desk the brightest pixel, 255, comes through at 102, 3.18:1
  against the field.
  Driving a selection to check it is harder than it looks: `wlrctl pointer`
  has only `click`, `move` and `scroll`, with no press/release, so a drag
  cannot be synthesised that way, and `-r` restricts a drag rather than
  highlighting a box under the pointer. The dim and the full-screen fill
  are measurable without one (`grim -o`, then compare means against a
  no-slurp reference); the border is not.
- **`pgrep -x` cannot see a wrapped package, and `pgrep -f` sees too much.**
  `menu-session` guarded against a duplicate lock with
  `pgrep -x swaylock`, which could never match: nixpkgs wraps swaylock, so
  the process is `.swaylock-wrapp` — `.swaylock-wrapped` cut to the 15 of
  `TASK_COMM_LEN`, the same trap `start_daemon` records for dunst. The
  obvious repair is worse: swayidle's own command line carries the word
  swaylock, because the lock command is an argument to it, so a `pgrep -f`
  guard matches the idle timer and the screen never locks at all. The guard
  is gone — on `ext-session-lock-v1` the COMPOSITOR refuses a second lock
  (`locksession()` destroys it, the client is sent `finished`, swaylock
  exits 2), so locks cannot stack the way two i3locks could.

- **A dwm behaviour the port dropped is invisible in a diff, because there
  is nothing to diff against.** dwl's `mapnotify()` does
  `wl_list_insert(&clients, &c->link)` — the FRONT of the list, which every
  layout here draws as the master — while dwm has called `attachaside()`
  since this repository's `nixos` branch was built, so a new window there
  never takes the master. Nothing in the port is wrong on its own terms and
  nothing warns: dwl simply never had the patch. It surfaced as "new
  windows always open on the left and push everything down the spiral", and
  `dwl-attachaside-*.diff` is the answer. When something about the Wayland
  desktop feels wrong rather than broken, suspect a dwm patch that was never
  carried across. That list is no longer a directory to read — the X11 trio
  was deleted — so it is reached through history:

      git log --diff-filter=D --name-only -- 'dwm/patches/*'   # the commit
      git show <that commit>^:dwm/patches                      # the list
      git show <that commit>^:dwm/dwm.c                        # the source

  It is in `mapnotify()` and `tagmon()` and deliberately NOT in `setmon()`,
  which would cover both for free: `closemon()` and `updatemons()` call
  `setmon()` from inside `wl_list_for_each(c, &clients, link)`, and
  attaching aside moves `c` within that very list, which walks a plain
  for_each into the list from wherever `c` landed. dwm has the same split
  for the same reason. `tagmon()` also needs a guard `sendmon()` does not:
  `dirtomon()` cannot fail, it falls back to `selmon`, so on a single
  output the window is sent to the monitor it is already on.

  Where a window LANDS is cheap to measure and needs no screen, with the
  headless recipe in `dwl/patches/README` and one terminal per window in a
  different colour:

      foot -o colors.background=882222 -T win1 sh -c 'sleep 600' &

  Open them a couple of seconds apart, `grim` after each, and read which
  pane holds which colour. Four terminals told the whole story twice: before
  the patch window 4 held the master and window 1 had been pushed into a
  small inner slot; after it window 1 keeps the master and window 4 takes
  the largest free slot in the spiral.

  The same recipe reaches the rest of the compositor. `WLR_HEADLESS_OUTPUTS=2`
  gives two monitors, `grim -o HEADLESS-1` captures one of them (they are
  not laid out in the order their names suggest — read the screenshots, do
  not assume), and **a keybinding can be driven**:
  `wlrctl keyboard type , modifiers SUPER,SHIFT` fires `Super+Shift+,`.
  That works because dwl 0.9 checks BOTH the unshifted and the shifted
  keysym of a keycode (`keypress()`), which is also why `config.h` can bind
  `XKB_KEY_comma` with Shift rather than `XKB_KEY_less`. For a change that
  should do NOTHING, `compare -metric AE` two frames and read the bounding
  box of what differs: a 7x22 box is one terminal's cursor cell, not a
  layout.

- **Session state** (monitor MODE, pointer warp) lives in
  `~/.config/suckless/autostart.sh`, never in `nix/`. The POSITION of each
  output and its adaptive-sync bit live in `dwl/config.h`'s monrules
  instead. The reason given here for years was wrong: `wlr-randr` 0.5.0
  **does** have `--adaptive-sync enabled|disabled` — it is in `--help`, it
  applies at runtime, and it does not kill the sourced hook. The bit lives
  in `config.h` because it has a field there, not because nothing else can
  set it; the runtime flag is how to A/B it without a rebuild.
- **Adaptive sync on DP-1 is what a flickering screen looks like, and it is
  off for that reason.** With `vrr 1`, wlroots' DRM backend rejected
  page-flips on that connector — `[backend/drm/atomic.c:82] connector
  DP-1: Atomic commit failed: Device or resource busy`, 690 in one
  50-minute session, bursts up to 8/s, every one a frame that never
  reached the panel. It presents as flicker, not as a dropped frame, and
  `nix flake check` cannot see it: it needs real hardware and a client
  that actually presents, so the bursts began six minutes after an
  Electron application came up rather than at login. All but one landed on
  DP-1, the only output asking for VRR; clearing the bit with that client
  still running took the count to 0 over four minutes at both 60 and
  180.003 Hz. `journalctl -b | grep -c "Atomic commit failed"` is the
  measurement — start there when the desk flickers, and re-enable with
  `wlr-randr --output DP-1 --adaptive-sync enabled` to confirm a
  suspicion costs one command and no rebuild.
- **A mode set by the hook does not stay set, and nothing says so.** DP-1
  was found at its preferred 60 Hz rather than the declared 180.003 with
  no journal line at all — the hook's own failure branch never fired, so
  the `wlr-randr` call had not failed, and the `^DP-1 ` guard cannot be
  the cause either, because `wlr_backend_start()` enumerates the outputs
  and the layout advertises them before dwl forks the `-s` hook
  (`dwl.c:2750` against `:2754`). `requestmonstate()` (`dwl.c:2704`)
  commits whatever state the DRM backend asks for, mode included, which a
  monitor that sleeps or retrains its link is enough to trigger. The
  mechanism is **not pinned down**; the hook now verifies the rate it
  asked for and complains, which makes it loud rather than fixed.
- **There is no parity rule any more, and that is a removal, not an
  oversight.** It used to read: keep `st/config.h`, `dmenu/config.h`,
  `dunst/dunstrc` and `fcitx5/{profile,config}` byte-identical with
  `origin/artix`, and port this branch's divergences back to close it.
  Every branch that rule bound this one to is obsolete, and two of the four
  files it named went with the X11 trio. Nothing here tracks another branch.
  What follows is why these files look the way they do — rationale, not an
  obligation, and nothing to port anywhere.

  - `dunst/dunstrc` — the symbiote palette (`#151515` field, `#b4b4b4`
    body, `#ffffff` emblem, `#8a8a8a` frame, `#c67777` the only non-grey).
    Urgency is told apart by the frame, not by the text.
  - `slstatus/config.h` — the `^c#RRGGBB^` status2d escapes are gone.
    `grep -c status2d dwl.c` is 0, so dwl's bar drew every one of them as
    literal text across the top of the screen. Only the escapes were
    removed; every glyph and separator is still the one the X11 build drew.
  - `slstatus/config.h` again, and `dwl/config.h` with it — the interface
    language. The clock is `%x %H:%M`, the locale's own date order, rather
    than a hardcoded `%Y年%m月%d日`, and `unknown_str` and the muted marker
    are symbols rather than English words; `Super+i` spawns `menu-locale`,
    `incnmaster` moved to `Super+Shift+i` (plus the `localecmd` array), and
    the `translations` table gives the tags and the layout names in the
    session's language. Backed by a C change recorded under each tool's
    `patches/`: `dwl-locale-*.diff` and `slstatus-locale-*.diff`. The second
    is one line — `setlocale(LC_ALL, "")` — and without it `%x` is frozen at
    the C locale's `12/09/26` whatever the session exports.
- **`built on` in the boot menu is not a build date.** systemd-boot's
  builder takes it from the generation's STORE PATH —
  `system_dir(...).stat().st_ctime`, `systemd-boot-builder.py:211` — and
  ctime is the last time an inode's METADATA changed, not the time
  anything was built. `nix.optimise` hard-links identical files across the
  store, which changes the link count of files inside every generation and
  bumps exactly that field. Measured 2026-12-14: nix-optimise ran at
  08:39, nix-prune rewrote the entries at 08:40, and generation 65
  (switched on the 13th) and generation 64 (switched on the 11th) then
  BOTH read `built on 2026-12-14` — a weekly optimise flattens the whole
  menu onto the single date none of them was built on. The generation
  SYMLINK does carry the real moment: the switch creates
  `/nix/var/nix/profiles/system-65-link`, nothing rewrites it afterwards,
  and `stat` without `-L` reads the link rather than its target.
  `boot.loader.systemd-boot.extraInstallCommands` in
  `hosts/nixos-btw/default.nix` re-stamps every entry from it once the
  builder has written the directory, on every activation that installs the
  loader — the `switch-to-configuration boot` at the end of nix-prune
  included. Four menu lines for two generations is a different thing and
  not a fault: that is the `japanese` specialisation, which systemd-boot
  writes one entry of per specialisation per generation.
- **A profile nothing writes is invisible to "keep the newest two".**
  `nix-env --delete-generations +2` keeps the two newest, so a profile
  holding exactly ONE generation loses nothing, ever. home-manager enters
  this host as a NixOS module: it activates a generation that is part of
  the system closure and never takes the `hmDriverVersion < 1` branch of
  its own activation script, the one that would write
  `~/.local/state/nix/profiles/home-manager`. That profile therefore stood
  untouched at `home-manager-1-link` from 2026-09-05 — installation day —
  while `housekeeping.sh` dutifully trimmed a history that did not exist.
  It is removed outright now, for as long as the unit
  `/etc/systemd/system/home-manager-$(id -un).service` exists. The root
  that must survive is the module's own,
  `~/.local/state/home-manager/gcroots/current-home`, rewritten at every
  activation. A gcroot is a gcroot whether or not anything reads it: find
  a dead one by its DATE, not by whether it has generations to spare.
- **Closure size is not additive, and summing it overstates by an order of
  magnitude.** `nix path-info -S` prints the size of a path's ENTIRE
  closure. Summed over the 205 store paths that profile held and nothing
  else referenced, it reported 8.2G — every shared dependency counted once
  per path that reaches it. The real cost was 545M, the sum of those
  paths' nar sizes. What a root costs is the nar sizes of the paths
  nothing else references, and that set is found with `comm -23` against
  `nix-store -qR` of the live roots — not with `-S` and addition.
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
- **Helix has no system-wide config, which is why its files are the only
  ones home-manager writes.** `dunst/dunstrc` and `foot/foot.ini` are
  `/etc/xdg` files from `nix/module.nix`, read as a default that a user can
  override. Helix cannot work that way: it reads config from the USER's
  config directory and does not consult `XDG_CONFIG_DIRS` at all. Measured
  rather than assumed -- a deliberately malformed `config.toml` placed in a
  directory on `XDG_CONFIG_DIRS` drew NO complaint from `hx --health`,
  while the identical file under `XDG_CONFIG_HOME` drew `Configuration
  file malformed` with the parse error and the caret. So
  `hosts/nixos-btw/home.nix` installs `helix/config.toml` and
  `helix/themes/symbiote.toml` into `~/.config/helix/`, and
  `templates/laptop/home.nix` does the same out of the `suckless-env`
  flake input's store path.

  The theme has to sit beside the config for the same kind of reason.
  Helix looks for a non-builtin theme in `themes/` under the config
  directory and under `$HELIX_RUNTIME` -- and nixpkgs' `hx` is a wrapper
  that **`--set`s** `HELIX_RUNTIME` to its own store path, so an exported
  value loses to it and putting the theme in the runtime would mean
  re-wrapping `helix-unwrapped` for nothing.

  How to check a theme actually loaded, without a screen: drive `hx` in a
  pty that has a SIZE -- `pty.fork()` then `TIOCSWINSZ`, because `script`
  inherits a 0x0 size from a non-tty and Helix renders 412 bytes of
  nothing -- capture the raw output and read the SGR triples back out of
  it. `grep -o '[34]8;2;[0-9]*;[0-9]*;[0-9]*' | sort -u` prints the whole
  set of colours the editor actually emitted, and on a correct theme every
  one of them is in the palette. Twelve distinct triples with a vertical
  split open, all of them ours, is what this theme measured. A theme that
  failed to load would show Helix's own defaults in that list instead.

- **Doom Emacs is gone, and so is the trap that used to be here.** It said
  `doom sync` BAKED `$DOOMDIR` as an absolute path into the generated
  profile init, so a store path there was a time bomb: an edit built a
  derivation the running Emacs never read, and the breakage arrived later,
  when nix-prune collected the old path. `/etc/doom` -- a symlink NixOS
  rewrites on every activation -- was the fix. None of it applies to
  Helix, which has no generated init, no sync step and no framework, so
  the trap is recorded here as history and not as something to check.
  `git log -- doom/` is the whole story if it is ever needed.

- **A screen recorder sees no monitors because the PORTAL has no menu to
  open.** OBS 32 listed nothing to capture and logged "Failed to select
  source, denied or cancelled by user" with nobody cancelling anything.
  Neither OBS nor dwl is at fault: `xdg.portal.wlr.enable` alone generates
  an EMPTY ini, and an empty ini puts xdpw on its default chooser, a
  hardcoded list it walks in order (`src/screencast/chooser.c:223`). Both
  halves of that list fail here. The slurp entry is SKIPPED rather than
  tried -- `wlr_chooser_default()` opens with `if (chooser->type ==
  XDPW_CHOOSER_SIMPLE && type_mask != MONITOR) continue;`, and OBS's
  unified source asks for monitors AND windows (its own log: "Available
  capture sources: - Monitor source - Window source"), which a
  drag-a-rectangle chooser cannot name. The six dmenu entries are then all
  missing, bemenu included, because the NixOS unit for xdpw hardcodes a
  PATH of coreutils, findutils, grep, sed and systemd and nothing else --
  so `/bin/sh` says "bemenu: command not found" with bemenu sitting in
  `/run/current-system/sw/bin`. The list exhausted,
  `screencast.c:185` logs `wlroots: no output found` and the client is
  told the request failed. Measured, not inferred: five attempts at
  19:25-19:26 on 2026-12-14 left no slurp core and no selection, while
  every dmenu entry logged "command not found", and OBS's own log carries
  the matching failure in the same second. `screencast-chooser` in
  `nix/module.nix` names a chooser explicitly, which is not subject to the
  type_mask skip (`chooser.c:263-278`) and is the dmenu TYPE, so windows
  are offered as well as monitors. Its PATH is SET rather than prefixed,
  so everything the shim reaches for has to be named: gnused is in the
  list because `utils/menu-shim/menu:209` shells out to `sed` once for
  the font translation, and without it the chooser printed nothing and
  exited 0 -- which from the portal's side is a user pressing Escape.
  Found by DRIVING the script, not reading it. When a Wayland client says
  a screen share was cancelled, read
  `journalctl --user -b -u xdg-desktop-portal-wlr` before believing it.
- **The portal carries its OWN slurp, and it is the unpatched one.**
  `slurp-fixed` in `nix/module.nix` is an `overrideAttrs`, not an overlay,
  so it reaches `systemPackages` and the `screenshot` script and nothing
  else. `pkgs.xdg-desktop-portal-wlr` wraps its libexec with
  `--prefix PATH` of nixpkgs' own `slurp`, which still has
  `patches = ""`, and xdpw's Screenshot backend runs
  `grim -g "$(slurp)"` (`src/screenshot/screenshot.c:46`). So the
  interactive screenshot a Flatpak or a browser asks for still segfaults:
  every slurp core on this machine is from
  `xwxnc7dd…-slurp-1.5.0`, never from the session's own
  `0l3c6jl7…`, and `Selection failed` at 14:04 on 2026-12-14 is that path.
  `Super+Print` is unaffected -- it calls `slurp-fixed` by store path.
  Closing it means an overlay on `slurp` rather than an override, which
  would also mean `slurp-fixed` becoming `pkgs.slurp` so the patch is not
  applied twice. NOT DONE: the chooser above took screencast off slurp
  entirely, so this is the Screenshot portal alone.
- **Removing X11 from a tool does not remove X11 from the machine, and the
  closure is where to check which you did.** slstatus linked `-lX11` and
  kept a real runtime reference to `libx11` (`ldd` showed `libX11.so.6`,
  `nix-store -q --references` listed it) for a branch it could never take:
  `slstatus.c` guarded `XOpenDisplay` behind `if (!sflag)`, and this desktop
  only ever ran `-s`. `patches/slstatus-nox11-*.diff` removes that branch;
  the binary now references glibc and nothing else. Two components had to go
  with it — `keymap.c` and `keyboard_indicators.c`, both X-only and neither
  in `args[]` — because the Makefile compiles every component whether
  `config.h` names it or not. They are kept as symbols that `warn()` and
  return NULL: Wayland gives an ordinary client neither the layout name nor
  the lock-LED state, so there is nothing to reimplement, and a `keymap`
  added to `args[]` should degrade to `unknown_str` rather than fail to
  link.

  **What it bought: 4 MiB of slstatus' own closure (40.0 → 36.0 MiB) and
  zero of the system's.** `libx11` is referenced by **117 paths** in the
  `nixos-btw` closure at the time of measurement — `bemenu`, `dunst`,
  `gtk+3`, `gtk4`, `cairo`, `brave`, `emacs`, `firefox`, every `ffmpeg` —
  so the 40 MiB stays whatever slstatus does. (`appimage-run`, `emacs` and
  `firefox` have all since left that list for unrelated reasons — the
  AppImage runner, the editor and the second browser were each replaced —
  and none of it made any difference to this, which is the point.
  `libxaw`, `libxaw3d`, `libxt` and `libxmu` did leave the closure with
  Emacs, so the count is lower now; it has not been re-measured.)
  Measured with `nix-store -q --referrers` on the libx11 path,
  intersected against `nix-store -qR` of
  the toplevel. Worth doing as hygiene, because a status generator on a
  branch with no display server has no business opening one; NOT worth
  doing to shrink anything. `dwl` itself references no `libx11` at all —
  its XWayland support goes through `libxcb` and `libxcb-wm` — so the X
  libraries left in the closure belong to third-party clients and to
  XWayland, which is deliberate.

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
evaluation. Driving the live session with `wlrctl` (through dwl itself,
not around it) is how the keybinding findings were made. The commit
message records the method next to each finding, next to the change it
describes.
