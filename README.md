# suckless-environment

A minimal Wayland desktop for **NixOS**: dwl, foot, bemenu and slstatus, a
small suite of C utilities, and Helix. Monochrome everywhere, Japanese
input, one toggle:

```nix
programs.suckless-environment.enable = true;
```

## At a glance

| Command | What it does |
|---|---|
| `nix run .#vm` | boots the desktop in QEMU — no disk, nothing installed |
| `nix flake check` | the gate: builds every tool, the VM, the reference machine, the module and the template |
| `sudo nixos-rebuild switch` | rebuilds the reference machine (`/etc/nixos` is a symlink to this clone) |
| `nix flake init -t .#laptop` | writes an `/etc/nixos` for a **different** machine |
| `imports = [ nixosModules.default ]` | the desktop alone, inside a configuration you already have |

Two rules hold everywhere in this repository:

- **`nix/` describes a desktop and a chipset, never a disk.** No partitions,
  no bootloader, no users, no `stateVersion` in any module.
- **`hosts/` describes machines.** `hosts/nixos-btw/` is the laptop this was
  written on, UUIDs included. Nobody imports a host.

## Try it in QEMU

```bash
nix run .#vm
```

Boots `hosts/vm.nix` straight into dwl: no greeter, no `startx` — there is
no X server to start. Wallpaper, bar, keybindings and session daemons are
all there.

**Move the pointer onto the window before pressing anything.** Your host's
MODKEY is Super and so is the guest's; the window grabs input on hover
(`-display gtk,grab-on-hover=on`), and until it does, `Super+…` goes to your
own window manager. `Ctrl+Alt+G` toggles the grab, `Ctrl+Alt+F` goes full
screen.

The VM shares the host's `/nix/store`, so it costs a build, not a download.
It cannot show you backlight, WiFi firmware, VA-API or the two-monitor
layout — those need the hardware. Two knobs in `hosts/vm.nix`:
`virtualisation.memorySize` and `virtualisation.graphics` (`false` for a
serial console).

## Check it

```bash
nix flake check     # the gate
nixfmt $(git ls-files '*.nix')     # formatting; `nix fmt` walks past this tree and exits non-zero
```

`nix flake check` builds the six tools, the utils test suite, the QEMU
host, the whole
`nixos-btw` machine, and — against a throwaway root, so the fake disk lives
in the check and not in the thing checked — `nixosModules.laptop` and the
install template. It proves that everything evaluates and compiles; it
cannot prove the session runs. Only booting it does that — see
[Prove the session](#prove-the-session). Nothing that fails it should reach `nixos-rebuild switch`.

## Prove the session

`nix flake check` proves the thing builds. It cannot prove the desktop
*works* — on this branch four defects passed the gate and were obvious in
one screenshot: slstatus' colour escapes drawn as literal text across the
bar, foot warning about a deprecated section on every launch, fcitx5
complaining about `GTK_IM_MODULE`, and a shell greeting gated on a `TERM`
that no longer exists.

So the session is proven by booting it, headless, with no window on
anyone's screen:

```bash
nix build .#vm
D=$(mktemp -d)
QEMU_OPTS="-display none -serial file:$D/serial.log \
  -monitor unix:$D/mon.sock,server,nowait" \
  NIX_DISK_IMAGE=$D/disk.qcow2 TMPDIR=$D ./result/bin/run-suckless-vm-vm &
```

Then talk to the monitor socket: `sendkey meta_l-ret` opens a terminal,
`screendump $D/x.ppm` writes a PPM of the real framebuffer. Read it and
look at it — or better, sample it, because a thumbnail lies: a
notification that *looked* like the old palette measured 81 % `#151515`.

QEMU takes a second `-display` and the last one wins, so the `gtk` option
baked into `hosts/vm.nix` does not have to be removed first.

## Rebuild the reference machine

`hosts/nixos-btw/` is the laptop this was written on: disks, bootloader,
user, locale, monitor layout, home-manager applications. On that laptop,
`/etc/nixos` is a **symlink to this clone** and nothing else.

Once:

```bash
sudo ln -s /home/void/suckless-environment /etc/nixos
```

Every day after:

```bash
sudo nixos-rebuild switch
```

`nixos-rebuild` implies `--flake /etc/nixos` when `/etc/nixos/flake.nix`
exists and picks `nixosConfigurations.<hostname>`, so the plain command and
`sudo nixos-rebuild switch --flake .#nixos-btw` build the same store path.

**Why a symlink.** The alternative — a small flake in `/etc/nixos` that
imports this one as a `git+file:` input — sees only *committed* work and
only moves when someone runs `nix flake update`. That is what the machine
had, and it ran nine days behind this repository without any error to show
for it. A symlink has no lock file to go stale.

Two files in the host are generated on the machine and copied in, never
hand-edited:

| File | Refresh with |
|---|---|
| `hardware-configuration.nix` | `nixos-generate-config --show-hardware-config \| nixfmt > hosts/nixos-btw/hardware-configuration.nix` — after a reinstall |
| `autostart.sh` | it *is* the source: an activation script installs it into `~/.config/suckless/` on every switch |

**Installing on other hardware? Do not copy this host.** Its UUIDs are not
yours. Use the next section.

## Keep it light

Two timers, both on the reference machine and both daily, so nothing has
to be remembered. They clean different halves and neither touches a
configuration, a profile or a document.

| Timer | Where | What it drops |
|---|---|---|
| `nix-prune` (03:00) | `hosts/nixos-btw/default.nix` | every generation but the current one and one rollback, in every profile; then the dead store paths; then it rewrites the boot menu |
| `housekeeping` (user, 04:00) | `hosts/nixos-btw/home.nix` + `housekeeping.sh` | caches not read in 7d, trash entries older than 7d |

`nix.gc` is deliberately off: it takes a period, not a count, and
`--delete-older-than 7d` keeps every generation newer than the period
*plus* the newest one older than it — which is how a twelve-day-old
generation stays in the boot menu. `nix-env --delete-generations +2` is
the count, and `boot.loader.systemd-boot.configurationLimit = 2` is the
menu that matches it. The ESP is rewritten at the end of the same run,
because systemd-boot's entries are written at activation: a generation
collected without that step leaves a menu line pointing at an `init` that
is no longer in the store.

What it does **not** fix is the firmware's own menu. UEFI boot variables
live in motherboard NVRAM, so an entry from an earlier install — on this
machine, `Boot0000 Artix` — survives formatting the disk and is invisible
to every NixOS tool. `efibootmgr -v` lists them; `efibootmgr -b 0000 -B`
removes one, once, by hand.

Two more settings in the same host file need no timer at all:
`SystemMaxUse=200M` caps the journal at write time — the default is 10% of
the filesystem, some 22G on this disk — and `boot.tmp.cleanOnBoot` clears
`/tmp`, which is a directory on `/` here and not a tmpfs, so nothing else
ever did.

Run the user half by hand at any moment; it is safe and it says what it did:

```bash
systemctl --user start housekeeping.service   # or: journalctl --user -u housekeeping
```

`housekeeping.sh` is the list, and it documents itself path by path —
including what it refuses to delete and why: `ms-playwright` (a browser
download, not a cheap cache), `~/.cache/nix` (what makes every `nix`
command after the first one fast), Mesa's shader cache (capped by Mesa,
and rebuilding it costs frame stutter), and any `result` symlink, which is
a gcroot someone made on purpose.

The largest single entry it does drop is `~/.cache/uv/archive-v0`, uv's
unpacked wheels — 12.6G in 217 directories when it was measured on
2026-12-09. `uv cache prune`, uv's own collector, frees nothing there: it
drops what uv's index no longer references, and all of it is still
referenced. So the rule is age, and it is keyed on the atime of the files
rather than of the directory, because uv hardlinks those files into every
environment that uses them — reading one from a live virtualenv touches
the same inode the sweep looks at.

Two things it has to know. The claude-code CLI *runs from*
`~/.cache/claude-code-selfupdate/versions`, so that one is pruned to the
newest three rather than emptied. And a running Brave gets its cold files
pruned instead of the whole tree, because a Chromium whose cache vanishes
under it complains for the rest of the session — the tree goes whole only
when the browser is closed.

## Install on a new machine

Seven steps from a blank disk to the finished desktop. Steps 1–2 are plain
NixOS; the rest is this repository. Nothing is transcribed by hand — step 3
writes the whole configuration.

**Already on NixOS?** Start at step 3, read `/etc/nixos` wherever it says
`/mnt/etc/nixos`, and replace step 5 with `sudo nixos-rebuild switch --flake /etc/nixos#<hostname>`.

### 0. What you get

`nixosModules.laptop` = the desktop **plus** the Intel TigerLake this was
written on: redistributable firmware (the AX201 WiFi, the Jefferson Peak
bluetooth and the Iris Xe GuC load microcode at runtime and are dead
without it), Intel microcode, `modesetting`, the iHD VA-API driver, the
QuickSync runtime, thermald, fstrim, fwupd. On other hardware use
`nixosModules.default` — same desktop, no chipset — see
[Use it as a module](#use-it-as-a-module).

### 1. Boot the ISO and partition

Boot the official NixOS minimal ISO and get on a network (`wpa_cli`, or a
cable). Everything below runs from the installer, so the machine's first
boot is straight into the finished desktop.

UEFI, wiping `/dev/nvme0n1`. **Check the device with `lsblk` first — this
erases it.**

```bash
sudo -i
parted /dev/nvme0n1 -- mklabel gpt
parted /dev/nvme0n1 -- mkpart ESP fat32 1MiB 1GiB
parted /dev/nvme0n1 -- set 1 esp on
parted /dev/nvme0n1 -- mkpart swap linux-swap 1GiB 5GiB
parted /dev/nvme0n1 -- mkpart root ext4 5GiB 100%

mkfs.fat -F32 -n boot /dev/nvme0n1p1
mkswap -L swap /dev/nvme0n1p2 && swapon /dev/nvme0n1p2
mkfs.ext4 -L nixos /dev/nvme0n1p3

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot && mount /dev/disk/by-label/boot /mnt/boot
```

### 2. Generate the hardware configuration

```bash
nixos-generate-config --root /mnt
mv /mnt/etc/nixos/configuration.nix /mnt/etc/nixos/configuration.nix.orig
```

`hardware-configuration.nix` is your disks and initrd modules — the one
file that cannot come from anywhere else. The generated `configuration.nix`
is replaced by the template in the next step.

### 3. Write the configuration

```bash
cd /mnt/etc/nixos
nix --extra-experimental-features "nix-command flakes" \
    flake init -t github:void-kusho/suckless-environment#laptop
```

Writes `flake.nix`, `configuration.nix`, `home.nix` and `autostart.sh` next
to the hardware configuration. `nix flake init` never overwrites an
existing file.

### 4. Edit four lines

In `/mnt/etc/nixos/configuration.nix`, the lines marked `EDIT`:

| Line | Value |
|---|---|
| `networking.hostName` | the machine's name |
| `users.users.void` | your username — **also** in `flake.nix` and in the activation script at the bottom of the file |
| `time.timeZone` | from `timedatectl list-timezones` |
| `system.stateVersion` | the release you are installing |

Two choices, both explained in the file, both fine as they are:

- **Language.** The desktop is Japanese-first; the template makes the
  system English and keeps a `japanese` boot entry. Delete that block for a
  Japanese system.
- **home-manager.** The template uses it for user applications. Delete
  `home.nix` and the `HOME-MANAGER` blocks in `flake.nix` to declare
  everything in `configuration.nix` instead.

One monitor? Delete `autostart.sh` and the
`system.activationScripts.suckless-autostart` block.

### 5. Install

```bash
nixos-install --flake /mnt/etc/nixos#nixos-btw \
  --option extra-experimental-features "nix-command flakes"
reboot
```

`#nixos-btw` is the `nixosConfigurations.<name>` in `flake.nix`; if you
renamed it, rename it here. Expect a long build — dwl, slstatus and the
utilities compile. `nixos-install` asks for a root password at the end.

The `--option` is only for the ISO, which has flakes off. The installed
system turns them on, so afterwards it is:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#nixos-btw
```

### 6. First login

Ly greets you on tty1. **Move the session field with ←/→ until it reads
`dwl`** — Ly's list opens with its own `shell` entry and it remembers the
last choice per user, so nothing in this repository can select it for you;
see [Login](#login). Then log in with the `initialPassword` and:

```bash
passwd
```

and delete the `initialPassword` line — it applied at account creation only,
and a password in a file you may publish is a bad habit.

You should see a wallpaper and a bar. `Super+Return` opens a terminal,
`Super+d` lists applications, `Ctrl+Alt+Del` is the session menu. The full
map is under [Keybindings](#keybindings). WiFi is `wifitui` (or `nmtui`),
no `sudo` — your user is in the `networkmanager` group.

There is no step 7. Doom Emacs used to need one — a git clone and a
`doom install`, because its framework stayed imperative — and Helix needs
nothing: the editor is a package, its configuration and theme are written
by home-manager, and its tree-sitter grammars ship prebuilt in the runtime
that nixpkgs' wrapper points `HELIX_RUNTIME` at.

### Worth doing once

- **Icons and cursors.** The defaults are Papirus (grey) and Adwaita, both
  installed. Personal sets go in `~/.local/share/icons`; `lxappearance`
  switches.
- **Nothing to pre-render for the lock screen.** The blurred wallpaper it
  shows is built by Nix from `programs.suckless-environment.wallpaper`, so
  the `betterlockscreen -u` step X11 needed after every wallpaper change is
  gone: change the wallpaper, rebuild, and the lock screen follows.

### When something goes wrong

| Symptom | What to do |
|---|---|
| The rebuild fails | Read the *first* error. nixpkgs renames options between releases and names both. A failed `switch` changes nothing on the running system. |
| Black screen or a TTY after boot | Pick the previous generation in the boot menu, or `sudo nixos-rebuild switch --rollback`. |
| You log in at the greeter and land in a shell prompt | Ly started its own `shell` session and not `dwl`; it remembers the last one per user in `/etc/ly/save.txt` and ignores `defaultSession` — see [Login](#login). Pick `dwl` with ←/→ at the greeter, or run `dwl-session` from the shell you are in. Check which happened before blaming the compositor: a dwl that failed leaves a line in `journalctl -b` or a core in `coredumpctl list`, a shell session leaves neither. |
| The greeter rejects the password | The console keymap is `br-abnt2`. Not Brazilian? Set `console.keyMap` in your host (it is `mkDefault` in the module for this reason) and the session's own layout in `dwl/config.h`'s `xkb_rules` — the compositor owns that now, not the X server. |
| The keyboard "goes English" while typing | fcitx5 rewrote `~/.config/fcitx5/profile` to `DefaultIM=mozc`, routing every key through the Japanese engine. `rm` that file and log in again; the shipped seed keeps mozc on `Ctrl+Alt+Space`. |
| No microphone or no sound in Brave, Spotify, Obsidian, Meet — right after a rebuild | The switch restarted PipeWire (any rebuild that touches glibc restarts every user service), and Chromium/Electron apps do not reconnect to a new audio server. Close the app completely (`pkill -f brave`) and reopen it. A bluetooth headset exposes its microphone only in the HFP/Handsfree profile, not A2DP — `pavucontrol` → Configuration. |
| The 180 Hz monitor feels like 60 | On X11 this meant a compositor was painting the whole root through one vsynced swap. It cannot happen here: dwl *is* the compositor and wlroots gives each output its own presentation clock. Check the mode actually took — `wlr-randr` — and see [Monitors](#monitors). |
| The battery says `+` (charging) and the percentage still drops | The `+` is the kernel's `status`, which the EC sets whenever a charger is present — it describes the mode, not the balance. On the reference machine the battery is at 65 % health and tapers from ~84 %; under load the net goes negative. A charger with headroom (the original 65 W, plugged directly), a full calibration cycle, or a new battery. `/sys/class/power_supply/BAT1/charge_control_end_threshold` is Samsung's charge cap, kept in firmware. |
| A binary built elsewhere will not start | It names the library: `error while loading shared libraries: libfoo.so.1`. Add the package to `programs.nix-ld.libraries` and rebuild. |
| Not sure it will work | `nix flake check` in a clone, before `switch`. |

## Use it as a module

On other hardware, or in a configuration you already have:

```nix
imports = [ inputs.suckless-env.nixosModules.default ];
programs.suckless-environment.enable = true;
programs.suckless-environment.extraPackages = with pkgs; [ discord ];
```

| Module | Contents |
|---|---|
| `nixosModules.default` | the desktop, behind `programs.suckless-environment.enable` |
| `nixosModules.laptop` | the desktop plus the Intel TigerLake facts above |

Set `inputs.suckless-env.inputs.nixpkgs.follows = "nixpkgs"`, or you
evaluate and download a second nixpkgs — the one pinned in this repository's
own `flake.lock`.

Your user needs three groups: `video` and `input` (the backlight udev rules
grant brightness writes to them — without them the brightness keys do
nothing) and `wheel` (the polkit rule that mounts internal disks without a
password).

## Configure it

### Language

The desktop is **Japanese**, with English as the fallback for anything
untranslated (`LANGUAGE=ja:en`; `LANG` alone would fall back to the C locale).
`ja_JP`, `en_US`, `pt_BR`, `zh_CN`, `fr_CA`, `it_IT` and `C` are generated,
the UI font is Noto Sans CJK JP, and slstatus prints 年月日. The reference
machine inverts this: its host sets English and keeps a `japanese` boot
entry.

Four different things, and only the last one rebuilds:

| You want | Do |
|---|---|
| to type Japanese | nothing — fcitx5 + mozc are on; `Ctrl+Alt+Space` switches, `fcitx5-configtool` configures |
| this session in another language | `menu-locale`, then log out and in |
| one program in another language | `LANG=it_IT.UTF-8 thunar` |
| the whole system, greeter and TTYs included | pick the other entry in the boot menu, or `sudo /run/current-system/specialisation/<name>/bin/switch-to-configuration switch`, then log out and in |
| another locale on the menu, or a different default | `i18n.supportedLocales` and `i18n.defaultLocale` in your host, and rebuild |

`Super+i` opens `menu-locale`. It lists the generated locales, each with its native name, and
writes the pick to `~/.config/suckless/locale` — plain `KEY=value` lines that
`dwl-session` sources before it starts anything else. A running session
keeps the environment it was started with, so the change lands at the next
login; the notification says so. `(system default)` deletes the file again.

It needs no root, and it changes nothing about the *system*: the greeter, the
TTYs and every systemd service keep `i18n.defaultLocale`. There is no GUI or
TUI for that one on NixOS, and that is not an omission — `/etc/locale.conf`
is a store symlink, so `localectl set-locale` cannot write it. The
specialisation is the NixOS-shaped answer, and it is a different question
from "what language is my session in".

The **font follows the language too**, which matters for Chinese: Japanese
and Simplified Chinese write 国, 漢 and 直 with the same codepoints and
different strokes, and Noto Sans CJK ships JP and SC as separate faces for
exactly that reason. A `conf.d` rule keyed on fontconfig's `lang` swaps the
JP faces for the SC ones in a `zh_CN` session — interface fonts, and the
per-glyph fallback in dwl, bemenu and foot. Measured:

```
LANG=zh_CN.UTF-8 fc-match sans-serif              Noto Sans CJK JP -> Noto Sans CJK SC
LANG=zh_CN.UTF-8 fc-match 'Iosevka Nerd Font:charset=56fd'  (国)  -> Noto Sans CJK SC
LANG=ja_JP.UTF-8 fc-match sans-serif                              -> Noto Sans CJK JP
```

French gets a rule of its own, for a different bug with the same symptom: a
Han character in a `fr_CA` session fell through to **Unifont**, because
Unifont claims every language and Noto Sans CJK JP claims every one of these
*except* `fr` — fontconfig's `fr.orth` wants U+0178 (Ÿ) and U+02BC (ʼ), and
the face has neither, so it loses the language comparison. A strongly bound
append wins it back; a weakly bound one does not.

```
LANG=fr_CA.UTF-8 fc-match 'Iosevka Nerd Font:charset=56fd'  (国)  Unifont -> Noto Sans CJK JP
```

The terminal font is untouched: `monospace` still resolves to Iosevka Nerd
Font Mono in every locale, with the CJK face only behind it, and French
Latin — Ÿ and ʼ included — still comes from Iosevka.

The rule file is validated with `xmllint` at build time. fontconfig skips a
malformed conf file and carries on, so a stray `--` inside an XML comment
takes every rule in it out with one error on a stderr nobody reads. That
happened once here; `nix flake check` now refuses it instead.

The **status bar** follows it too, in three places:

| Piece | Where | ja_JP | pt_BR |
|---|---|---|---|
| the clock | `slstatus/config.h`, `%x %H:%M` | `2026年12月09日 09:27` | `09/12/2026 09:27` |
| the memory figure | the same `%x` change pulls `LC_NUMERIC` with it | `9.2 Gi` | `9,2 Gi` |
| the tags and the layout name | `translations` in `dwl/config.h` | `一 二 三 … \| 螺旋 \|` | `1 2 3 … \| Espiral \|` |

Neither is free: slstatus never called `setlocale`, so `%x` was frozen at
the C locale's `12/09/26` whatever the session exported, and dwl's tag
names are a compile-time array. Both are one small patch, recorded in the
tool's own `patches/` directory, and both read the environment
`dwl-session` exports — so the bar is drawn in the new language from the
first frame after the next login, with nothing to restart.

dwl's half carries one more constraint than dwm's did. `Monitor.ltsymbol`
is a fixed `char[32]` (widened from 16 by `dwl-locale-*.diff`), and a
translated layout name has to fit it: `| Decrescente |` is 15 bytes and
renders with its closing bar intact. A tenth tag without a tenth
translation does not compile at all — a negative-size array in `dwl.c`
catches it at build time rather than at the next login.

One thing deliberately does not follow the language: the **keyboard**
(`br`/`abnt2` in `dwl/config.h`'s `xkb_rules` for the session, `br-abnt2`
on the TTYs — a separate set of options, and changing the interface
language leaves it alone).

### Monitors

Layout lives in `~/.config/suckless/autostart.sh`, sourced by
`dwl-autostart` — the script dwl is handed with `dwl -s`, which it forks
only once the Wayland socket exists. On the reference machine that file is
installed from `hosts/nixos-btw/autostart.sh` by an activation script;
elsewhere, `wlr-randr` lists the outputs and you write the line yourself.

The reference machine drives its panel and an **AOC 27G4** on DP-1. What
the AOC offers and what the session takes:

| The monitor offers | dwl uses | Where |
|---|---|---|
| 1920×1080 at 180 Hz | yes — but verify it; it has been found at 60 | `autostart.sh` |
| Adaptive-Sync 48–180 Hz | **no — off on purpose, it dropped frames** | `dwl/config.h`, `vrr on` |
| 10 bits per colour | the link may negotiate 10 bpc; wlroots composites at 8 | — |
| HDR10 | not yet — wlroots 0.20 has no HDR path | — |

**dwl is the compositor, so the X11 warning here is void.** This section
used to say "there is no compositor, and that is what makes 180 Hz real",
because on X11 a compositor painted the whole root through one vsynced
swap and the server tied that swap to a single CRTC — with two monitors of
equal size, the 60 Hz panel. DP-1 scanned out 180 times a second and its
content changed 60. Wayland has no root window: wlroots gives every output
its own render pass and its own presentation clock, so the panel runs at
60 and DP-1 at 180 simultaneously, with nothing to switch off. The X11
trade-off goes with it — there is no global tear-free guarantee to lose,
because every surface is presented per-output and already tear-free.

**Adaptive sync is off, and that is the finding.** This section used to
say it merely wanted a single output. On X11 that was true and the cause
was Present: it page-flips a window only when it covers the whole root, so
with the panel lit the root was 3840×1080, a window filling DP-1 was
blitted rather than flipped, and `VRR_ENABLED` stayed 0 whatever the driver
had been told. Wayland deletes that mechanism, and the conclusion was
carried across by analogy without being measured. It is wrong twice over.

With both monitors lit, `wlr-randr` reports `Adaptive Sync: enabled` on
DP-1 — it engages with two outputs. And when it engages, this panel drops
frames: wlroots' DRM backend starts refusing page-flips with

```
[backend/drm/atomic.c:82] connector DP-1:
Atomic commit failed: Device or resource busy
```

690 of them in one 50-minute session, bursts of up to 8 a second, each one
a frame that never reached the glass. It does not look like a dropped
frame; it looks like the screen flickering. It needs a client that actually
presents — the bursts began six minutes after an Electron application came
up, not at login — and all but one landed on DP-1, the only output asking
for VRR. Clearing the bit with that client still running took the count to
zero over four minutes, at 60 Hz and at 180.003 Hz alike.

So the bit in `dwl/config.h`'s monrules — **one field, added by
`dwl-adaptive-sync-*.diff`**, because upstream dwl has none — is `0` for
DP-1. The patch requests the mode and then tests it with
`wlr_output_test_state()`, so an output that cannot do VRR comes up at a
fixed rate instead of coming up blank.

`wlr-randr` 0.5.0 **does** have `--adaptive-sync enabled|disabled`, whatever
this file said before, so turning it back on costs one command and no
rebuild. That is what `vrr` now does:

```
vrr on      eDP-1 off, adaptive sync on for DP-1 (expect dropped frames)
vrr off     adaptive sync off, both monitors again, from autostart.sh
vrr         what is actually set, read back rather than inferred
```

Blanking eDP-1 is kept because it is the state you want a game in, not
because it gates anything. If the desk ever flickers again,
`journalctl -b | grep -c "Atomic commit failed"` is the measurement.

dwl moves the panel's windows to DP-1 when it goes away and leaves them
there when it comes back — park what you want to keep on DP-1 first.

### Everything else

TUI where one exists, GUI only where it does not:

| | Tool | |
|---|---|---|
| WiFi | `wifitui` | TUI, same version as the reference machine |
| Network (wired, VPN) | `nmtui` | TUI, ships with NetworkManager |
| Audio | `pulsemixer` | TUI: devices, volume, default sink (`pavucontrol` is the GUI, on the reference machine) |
| Bluetooth | `bluetuith` | TUI: pairing (`blueman-manager` is the GUI) |
| Input methods | `fcitx5-configtool` | GUI: engines and switch keys |
| Theme | `lxappearance` | GUI: GTK theme, icons, cursor, UI font |
| Monitors | `wlr-randr`, `vrr` | see [Monitors](#monitors) |
| CPU profile | `Super+p` | `menu-cpupower` |
| Interface language | `Super+i` | `menu-locale`; this session, at the next login, see [Language](#language) |
| Disks | Thunar | click it in the sidebar; udisks2 mounts it |
| Bootable USB | `nix-shell -p ventoy` | not installed; see [Ventoy](#ventoy) |
| Mouse, touchpad | — | `services.libinput` in your host; dwl's own pointer settings live in `dwl/config.h` |

**Secondary drives** are not declared anywhere: a second disk is not part of
the desktop. udisks2 mounts them under `/run/media/$USER/<label>`, and a
polkit rule lets `wheel` do it silently — udisks2 treats a fixed internal
drive as "system internal", which would otherwise ask for a password on every
login.

#### Ventoy

Not installed. It is reached ad hoc, like any other toolchain here:

```bash
nix-shell -p ventoy
sudo ventoy -l /dev/sdX      # what is on the stick now
sudo ventoy -i -g /dev/sdX   # first install, GPT -- ERASES the stick
sudo ventoy -u /dev/sdX      # update Ventoy, keep the ISOs
```

Then mount the exfat partition it created and copy ISOs in as ordinary
files; Ventoy builds the boot menu from whatever is there. `ventoy-web`
serves the same installer over a browser.

No flags and no environment variable, because
`hosts/nixos-btw/home.nix` writes `~/.config/nixpkgs/config.nix` with
`allowUnfree` and an `allowInsecurePredicate` naming ventoy -- an ad-hoc
`nix-shell -p` reads that file. Ventoy needs both marks cleared, and
nixpkgs reports only the first gate it hits, which is why clearing one by
hand looks like it changed nothing.

The **flake form is the exception to the house habit**: `nix shell
nixpkgs#ventoy` evaluates purely, so it ignores that file and the
environment both, and still needs

```bash
NIXPKGS_ALLOW_UNFREE=1 NIXPKGS_ALLOW_INSECURE=1 \
  nix shell nixpkgs#ventoy --impure
```

Prefer `nix-shell -p` for anything unfree. The insecure mark is not a CVE
-- the Ventoy tarball ships prebuilt blobs whose sources upstream does not
publish, and `-i` writes them to the stick's boot area.

**AppImages** do not run on a double click, and that is deliberate. There
is no `appimage-run` and no `binfmt` registration: the runner's purpose is
to execute a downloaded binary from outside the store, which is how nothing
else here arrives. Not a space saving — `nix path-info -S` calls it 1.4 GiB
but `nix store diff-closures` measured the removal at **−7.0 MiB**, because
the sandbox shares nearly all of that with the system. For one off, without
installing anything:

```bash
nix run nixpkgs#appimage-run -- ./Foo.AppImage    # add --impure if it wants $HOME
```

An AppImage worth keeping gets **wrapped into a package** instead —
`nix/curseforge.nix` and `nix/orca.nix` are the two worked examples, both
`appimageTools.wrapType2`, each pinned to a hash and rolled back with the
generation. Note GTK and Flutter AppImages also want `libepoxy`, which the
stock sandbox lacks.

**Plain binaries built elsewhere** run through `programs.nix-ld`, which
answers the `/lib64/ld-linux-x86-64.so.2` a foreign ELF asks for, and
`programs.nix-ld.libraries`, which hands it GTK, webkit, X11, OpenGL, audio,
font and terminal libraries. A Tauri app from another distribution starts by
double-clicking it. A program that wants something outside the list says so
— `error while loading shared libraries: libfoo.so.1` — and the fix is one
package added to that list.

**Theme.** Monochrome everywhere: a near-black field (`#151515`), greys up
to white, and one warm accent (`#c67777`) used for urgency and nothing
else. Every foreground clears WCAG AA against the field, and the greys sit
a step above where the wallpaper put them — body text is `#b4b4b4` (8.81:1)
rather than the sampled `#949494` (6.02:1), because a wallpaper is looked at
and a bar is read. The field, the emblem and the accent are the image's own
values and do not move. The pointer is part of the theme too:
`Bibata-Modern-Ice` at 32 px, white with a dark edge, named in
`dwl/config.h`.

**Attributes are the second axis, and they carry meaning.** Seven greys is
not many once a syntax highlighter, a diff, a man page and `ls` all want to
say something, so each SGR attribute is spent on one meaning, and on the
same meaning everywhere:

| | means | you see it in |
|---|---|---|
| **bold** | a name that binds | keywords, definitions, directories, the active window |
| *italic* | commentary, not substance | comments, docstrings, symlinks, inactive windows |
| *oblique* | a name you did not write | builtins, preprocessor, changed lines |
| <u>underline</u> | something you can follow | paths, filenames, URLs, the matched paren |
| dim | present, not what you are looking at | grep context, line numbers, separators |
| reverse | stop and look | setuid, world-writable, a search hit, a selection |
| strikethrough | gone or broken | removed diff lines, orphan symlinks |

Italic and oblique are two different faces, not one face and a synonym:
Iosevka ships a true cursive italic — single-storey `a`, cursive `f` and `g`
— and a separate oblique that is the roman leaning over. `foot/foot.ini`
names the faces rather than letting fontconfig choose between them.

**The editor used to reach both, and no longer can.** Emacs asked for
either by `:slant`, so `doom/config.el` drew a comment in the cursive and a
builtin in the oblique and the two were told apart by letterform. A
terminal has one slant — SGR 3 — and foot resolves it to one face, so
`helix/themes/symbiote.toml` separates those two by luminance instead: a
builtin is `#d8d8d8` where the code around it is `#b4b4b4`. `semi-bold`
went the same way, for the same reason, and types are simply bold.

The vocabulary is spent in `bash/bashrc` (`LS_COLORS`, `GREP_COLORS`,
`GCC_COLORS`, `LESS_TERMCAP_*`, `diff --palette`),
`helix/themes/symbiote.toml`, `tmux/tmux.conf` and `foot/foot.ini`.

It is set in three places, because three different things read three
different sources:

| Surface | Set by | Read by |
|---|---|---|
| GTK 3 and GTK 4 apps | `programs.dconf` → `org/gnome/desktop/interface`, plus `/etc/xdg/gtk-{3,4}.0/settings.ini` | Thunar, blueman, Brave's dialogs, lxappearance |
| Qt apps | `qt.platformTheme` | `fcitx5-configtool` |
| the TTYs and the Ly greeter | `console.colors` | the kernel's VT |
| the lock screen | `swaylock`'s own flags, in `nix/module.nix` | swaylock |

The dconf half is not redundant with the settings file — it is the half
that works. A GTK 3 window with only `settings.ini` set came up in Adwaita
(measured: 63.6 % `#2d2d2d`, where Graphite's background is `#0F0F0F`),
honouring the dark *preference* and ignoring the theme name.
`org/gnome/desktop/interface` is what GTK 4, libadwaita and
xdg-desktop-portal actually consult. `lxappearance` still wins over both,
by writing the user's own `~/.config/gtk-3.0/settings.ini`.

`console.colors` is the odd one: the Linux VT has sixteen colours and
quantises 24-bit values down to them, so Ly's true-colour settings were
being discarded until the palette itself was repainted. It is passed as
kernel parameters, which means **it takes a reboot, not a logout**.

**The lock screen** is the wallpaper, blurred and darkened, with one ring on
a field of `#151515`. The blur is computed by Nix at build time — swaylock
cannot blur anything itself, `--effect-blur` belongs to a fork — and the
darkening is 40 % of the field mixed in, which is the first step at which
every colour the lock screen uses clears 3:1 against the worst pixel under
the ring. The ring carries the state and the field never changes, the same
way `dunstrc` tells urgency with the frame and not the text:

| | ring | means |
|---|---|---|
| at rest, typing | `#b4b4b4` | locked, waiting |
| a key, a backspace | `#ffffff`, `#c67777` | the segment you just typed |
| cleared | `#8a8a8a` | the field is empty again |
| verifying | `#ffffff` | PAM is deciding |
| wrong, Caps Lock | `#c67777` | the one non-grey, as everywhere else |

All thirty of swaylock's colours are set, because the ones you leave alone
keep defaults that belong to no palette here — its stock resting ring is
`#337D00`. They are flags on a wrapper and not a config file: swaylock's
system-wide config path is inside its own store path, so there is no
`/etc/swaylock` to write. `swaylock` on `PATH` *is* that wrapper, so a lock
from the menu, from the idle timer, or typed by hand all look the same.

Two things no configuration can reach. **libadwaita applications** ignore
custom GTK themes by design and follow only the dark/light preference, so
they are dark but Adwaita-shaped. And a handful of **Papirus icons keep
their colour** — the `color = "grey"` override repaints folders, not every
mime and place icon.

**tmux** is the reference machine's configuration — the symbiote palette,
`C-Space` prefix, vi copy-mode through `wl-copy`, `Alt+hjkl` panes,
`Alt+1..9` windows — deployed as `/etc/tmux.conf`. Like `helix/config.toml`
it is read-only: its `bind r` reloads a file that does not exist, and changes
come from a rebuild.

### Helix

`helix/` in this repository is the editor's whole configuration:
`config.toml` and `themes/symbiote.toml`, the palette this desktop uses
everywhere else. home-manager installs both into `~/.config/helix/`.

It is **not** in `/etc/xdg` beside `dunstrc` and `foot.ini`, and the reason
is measured rather than stylistic: Helix reads config from the user's own
directory and does not consult `XDG_CONFIG_DIRS` at all. A deliberately
malformed `config.toml` placed on `XDG_CONFIG_DIRS` drew no complaint from
`hx --health`; the identical file under `XDG_CONFIG_HOME` drew
`Configuration file malformed` with the parse error.

| To | Do |
|---|---|
| change the configuration | edit `helix/config.toml`, rebuild |
| change the colours | edit `helix/themes/symbiote.toml` — and the other six files that carry the palette, listed under [Theme](#theme) |
| check the editor's own view of the setup | `hx --health` |
| get a language server | `nix shell nixpkgs#rust-analyzer` in the project; toolchains are deliberately not on the system |

Helix replaced Doom Emacs on 2026-12-18. The theme is a face-for-face port
of what `doom/config.el` declared, and `helix/themes/symbiote.toml` records
the one decision that could not survive the move: Emacs could ask for a
true cursive *italic* and a separate *oblique* by `:slant`, which is how a
comment and a builtin were told apart by letterform. A terminal has one
slant, so builtins are told apart by luminance instead.

## Login

**Ly is the display manager**, on tty1, in the symbiote palette, with dwl
registered as the Wayland session. Ly is a TUI on the Linux console,
which has three consequences: the password is typed on the
**console** keymap (`br-abnt2`, set by the module); the clock is ASCII,
because the console font has no CJK; and its colours come from
`console.colors` rather than from Ly's own settings, which the VT quantises
away — see [Theme](#everything-else).

**Which session Ly starts is remembered, not declared.** Ly has no
default-session option. `services.displayManager.defaultSession = "dwl"`
in `nix/module.nix` is read by the nixpkgs Ly module in one place only,
`auto_login_session`, and only when autologin is enabled — which it is
not here, so the generated `/etc/ly/config.ini` names no session at all.
What Ly starts is the index it saved for that user in `/etc/ly/save.txt`:

```
1              <- which USER was selected last
root:2
void:0         <- which SESSION that user chose last
```

Ly's list opens with two entries of its own, `shell` then `xinitrc`,
before any desktop file it crawls, so on this machine 0 is a bash login
on tty1, 1 is `~/.xinitrc` (offered whether or not the file exists) and
2 is dwl. A user with no line yet is seeded at **0**, which is why the
very first login on a fresh machine lands in a shell unless the session
field is moved; and a saved index is clamped to the list rather than
reset, so a choice made once outlives any session being added or
removed. Choose with ←/→ at the greeter and Ly saves it. Nothing in this
repository writes that file, and `nixos-rebuild switch` does not touch
it.

To log in on a TTY instead:

```nix
services.displayManager.ly.enable = false;
```

There is no `startx` to fall back to and none is wanted: dwl needs no
display server brought up in front of it, so `dwl-session` *is* the whole
flow. `hosts/vm.nix` does exactly this — `getty` autologin, and a login
shell that execs `dwl-session` when `WAYLAND_DISPLAY` is unset on VT 1.
The guard tests the Wayland socket and not `DISPLAY`, because nothing sets
`DISPLAY` any more and the shell would otherwise re-exec the session on
every login shell dwl itself spawns.

## Layout

```
flake.nix           the interface: hosts, modules, packages, checks, template
nix/module.nix      the whole desktop behind programs.suckless-environment
nix/laptop.nix      nixosModules.laptop — Intel TigerLake facts, no disks
nix/packages.nix    one derivation per vendored tool
nix/lib.nix         the shared builder they all use
hosts/nixos-btw/    the reference machine, complete — disks, user, home-manager
hosts/vm.nix        the disposable QEMU host
templates/laptop/   the /etc/nixos that `nix flake init` writes for a NEW machine
dwl/                the compositor: vendored dwl 0.9, config.h, its patches
slstatus/           the bar's text, piped into dwl with -s
utils/              the C utilities, and the dmenu->bemenu shim (`menu`)
helix/              the editor: config.toml and themes/symbiote.toml
wallpapers/         the default wallpaper (programs.suckless-environment.wallpaper)
bash/ dunst/ fcitx5/ foot/ thunar/ tmux/   deployed by the module
```

## Keybindings

MODKEY is **Super**.

| Key | Action |
|-----|--------|
| `Super+d` / `Super+Return` | the `menu` shim (bemenu underneath) / foot |
| `Super+e` / `Super+Shift+b` | Thunar / Brave |
| `Super+v` / `Super+p` | clipboard history / power profile |
| `Super+i` | interface language (`menu-locale`) |
| `Super+j` `Super+k` | focus down / up the stack |
| `Super+Shift+i` | one more window in the master area |
| `Super+h` `Super+l` | shrink / widen master |
| `Super+z` | zoom to master |
| `Super+b` | toggle the bar |
| `Super+q` | close window |
| `Super+t` `Super+f` `Super+m` `Super+r` `Super+Shift+r` | 螺旋 Spiral / 並列 Tile / 浮遊 Float / 単窓 Monocle / 漸減 Dwindle |
| `Super+space` / `Super+Shift+space` | cycle layout / toggle floating |
| `Super+Shift+f` | toggle fullscreen |
| `Super+[1-9]` | view tag (`Ctrl` toggles, `Shift` sends the window) |
| `Super+0` / `Super+Shift+0` | view / tag all |
| `Super+,` `Super+.` | focus the monitor left / right (`Shift` sends) |
| `Super+Tab` | last tag |
| `Print` | screenshot a region (`Shift` every output, `Ctrl` one output) |
| `Ctrl+Alt+Delete` | session menu (lock / logout / reboot / shutdown) |
| `Super+Shift+q` | quit dwl |

**A screenshot is saved as well as copied.** Every mode writes a dated PNG
to `~/Pictures/screenshots` *and* puts it on the clipboard as `image/png`,
then says so through dunst with the capture itself as the notification's
icon. Cancelling the selection with `Escape` writes nothing and leaves the
clipboard exactly as it was. `screenshot region|output|screen` is the same
command by hand.

**A window joins the layout next to the master, never in it** — both when it
opens and when `Super+Shift+,`/`.` sends it to another monitor. Whatever is
in the master pane stays there; the arriving window takes the largest free
slot and the older ones move one step further in. `Super+z` is how a window
reaches the master. This is dwm's `attachaside` behaviour, which dwl does
not have on its own: it inserts every new client at the front of its list,
which the layouts draw as the master, and moving a window between monitors
reorders nothing at all — so a window opened in 螺旋 used to take the big
left pane, and one sent across took the other monitor's.
`dwl/patches/dwl-attachaside-*.diff` carries it across. With a single
output `Super+Shift+,` stays a no-op, as it always was.

## Utilities (`utils/`)

Plain POSIX C, no configuration file — the backends are in the sources.

| | |
|---|---|
| `battery-notify` | low/critical notifications, 30 s tick |
| `brightness-notify` | brightnessctl plus an OSD notification |
| `menu-clipd` / `menu-clip` | clipboard daemon (`wl-paste --watch`) and history browser |
| `menu-cpupower` | power profile selector, through `powerprofilesctl`; the outcome is a dunst notification |
| `menu-locale` | interface language for the next session, written to `~/.config/suckless/locale` |
| `menu-session` | lock / logout / reboot / shutdown, through `swaylock` and `systemctl` |

## Contributing

`AGENTS.md` is the working context: what the gate is, who owns which file,
and the traps that have already cost time. `git log` is the rest — the
reasoning behind each decision is in the message that made it, next to the
change.

## License

See the LICENSE files in each subdirectory (dwl/, slstatus/, utils/). dwl
carries three upstream notices of its own —
`LICENSE.dwm`, `LICENSE.sway` and `LICENSE.tinywl` — because it descends
from all three.
