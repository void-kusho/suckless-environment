# nixos-btw — the reference machine, complete.
#
# This is the one host in this repository that describes a real disk. Every
# parity claim is checked against it, and it is the machine the whole
# repository was written on: Intel i5-1135G7, 16 GiB, eDP-1 + DP-1.
#
# On the machine, /etc/nixos is a symlink to the clone and nothing else, so
# the daily command is
#
#   sudo nixos-rebuild switch
#
# which is the same store path as
#
#   sudo nixos-rebuild switch --flake /home/void/suckless-environment#nixos-btw
#
# Three layers, as before -- only the outer one moved here from /etc/nixos:
#
#   ../../nix/laptop.nix     the desktop and the chipset
#   this file                the installation: boot, identity, user, language
#   ./home.nix               this user: their applications
#
# hardware-configuration.nix is a SNAPSHOT of what nixos-generate-config
# wrote on this machine. It holds the UUIDs of these disks and is true only
# for as long as they are not reformatted. Refresh it with:
#
#   nixos-generate-config --show-hardware-config \
#     | nixfmt > hosts/nixos-btw/hardware-configuration.nix
#
# Anyone reproducing this desktop on OTHER hardware wants
# `nix flake init -t .#laptop' instead, which writes an /etc/nixos with no
# disks in it. See README.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    # The desktop plus the Intel TigerLake facts.
    ../../nix/laptop.nix
    # Generated on this machine: disks, initrd modules. Do not hand-edit.
    ./hardware-configuration.nix
  ];

  # ------------------------------------------------------------------
  # Boot: systemd-boot on the ESP this machine was installed with.
  # ------------------------------------------------------------------
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # How many generations the menu offers. Unset, systemd-boot writes one
  # entry per surviving generation -- and this host declares a `japanese'
  # specialisation, which is a SECOND entry for every one of them. Counted
  # on 2026-12-09: five generations, ten files in /boot/loader/entries.
  # Two is what the store keeps (nix-prune below), so a larger menu could
  # only offer generations that no longer exist.
  #
  # What this option cannot touch is the FIRMWARE's own menu. The UEFI
  # variables on this machine still carry
  #
  #   Boot0000  Artix  ->  \EFI\Artix\grubx64.efi
  #
  # from the install that preceded this one. That path is long gone from
  # the ESP, but NVRAM is memory on the motherboard: formatting the disk
  # does not clear it and no nixos-rebuild can see it. One command, once,
  # by hand, removes it -- `sudo efibootmgr -b 0000 -B'.
  boot.loader.systemd-boot.configurationLimit = 2;

  # The date in that menu is not a build date, and within a week it is not
  # even close. The builder reads it from the generation's STORE PATH --
  # `system_dir(...).stat().st_ctime', systemd-boot-builder.py:211 -- and
  # ctime is the last time an inode's METADATA changed, not the time
  # anything was built. `nix.optimise' below hard-links identical files
  # across the store, which changes the link count of files inside every
  # generation and bumps exactly that field.
  #
  # Measured on 2026-12-14: nix-optimise ran at 08:39, nix-prune rewrote
  # the entries at 08:40, and generation 65 (switched on the 13th) and
  # generation 64 (switched on the 11th) then BOTH read `built on
  # 2026-12-14'. A weekly optimise flattens the whole menu onto one date,
  # and it is the single date on which none of them was built.
  #
  # The generation SYMLINK does carry the real moment: the switch creates
  # /nix/var/nix/profiles/system-65-link and nothing rewrites it
  # afterwards, and `stat' without `-L' reads the link itself rather than
  # its target, so optimising the store cannot reach it. This rewrites the
  # stamp from that link after the builder has written the directory. It
  # runs on every activation that installs the loader -- the
  # `switch-to-configuration boot' at the end of nix-prune included -- so
  # the repair lands in the same minute as the damage.
  boot.loader.systemd-boot.extraInstallCommands = ''
    for entry in ${config.boot.loader.efi.efiSysMountPoint}/loader/entries/nixos-generation-*.conf; do
      [ -e "$entry" ] || continue

      # nixos-generation-65.conf and
      # nixos-generation-65-specialisation-japanese.conf are one
      # generation, so the cut stops at the first `-' or `.' either way.
      gen=''${entry##*/nixos-generation-}
      gen=''${gen%%[-.]*}

      link=/nix/var/nix/profiles/system-$gen-link
      [ -L "$link" ] || continue

      built=$(${pkgs.coreutils}/bin/date \
        -d "@$(${pkgs.coreutils}/bin/stat -c %Y "$link")" +%F)
      ${pkgs.gnused}/bin/sed -i \
        "/^version /s/built on [0-9-]\{10\}/built on $built/" "$entry"
    done
  '';

  # ------------------------------------------------------------------
  # Identity.
  # ------------------------------------------------------------------
  networking.hostName = "nixos-btw";
  networking.networkmanager.enable = true;
  time.timeZone = "America/Sao_Paulo";

  # ------------------------------------------------------------------
  # Store and system housekeeping, DAILY, keeping exactly one rollback.
  # Policy of this installation, not of the desktop -- someone importing
  # the module decides their own. The USER half of it is the housekeeping
  # timer in ./home.nix, which owns $HOME; this half owns /nix and /var.
  #
  # nix.gc is OFF, and that is the point of everything below it. The
  # option cannot express "keep one rollback": its only two settings are
  # a clock and a cliff.
  #
  #   --delete-older-than 7d  keeps every generation newer than the
  #                           period AND the newest one older than it, so
  #                           a generation from twelve days ago stayed in
  #                           the boot menu. Measured here 2026-12-09:
  #                           five generations alive, 28G of store.
  #   -d / --delete-old       keeps none, which leaves nothing to roll
  #                           back to after a bad switch.
  #
  # `nix-env --delete-generations +2' says it exactly: keep the two newest
  # -- the running system and one step back. Nothing in nix.gc takes that
  # argument, so this is a unit of its own rather than nix.gc.options.
  # ------------------------------------------------------------------
  nix.gc.automatic = false;

  systemd.services.nix-prune = {
    description = "Keep one rollback generation, collect the rest";

    # nix-collect-garbage reads $HOME for the user's nix.conf, and a unit
    # has no environment at all unless one is declared: without this it
    # warns on every run.
    environment.HOME = "/root";
    path = [ pkgs.nix ];

    serviceConfig = {
      Type = "oneshot";
      # Same posture as the user timer in ./home.nix: this must never be
      # why the desktop stutters, and it has no deadline of its own.
      Nice = 19;
      IOSchedulingClass = "idle";
    };

    script = ''
      set -eu

      # EVERY profile, not just the system one. `nix-collect-garbage -d'
      # walks /nix/var/nix/profiles for exactly this reason -- root's
      # channels and root's own `nix-env' profile are generations too, and
      # each dead one pins a whole closure that the collection below would
      # then refuse to drop.
      #
      # The glob also matches the generation links themselves
      # (`system-58-link'), which are not profiles; the case skips them.
      for profile in /nix/var/nix/profiles/* /nix/var/nix/profiles/per-user/*/*; do
        case "$profile" in
          *-link) continue ;;
        esac
        [ -L "$profile" ] || continue

        # Tolerated, not ignored: nix-env REFUSES a profile that
        # `nix profile' wrote ("profile ... is not a nix-env profile"),
        # and under `set -e' that one refusal would abort the run before
        # the collection below ever happened. Those profiles have their
        # own verb, `nix profile wipe-history', which the user sweep in
        # ./housekeeping.sh calls for the one profile of that kind here.
        nix-env --profile "$profile" --delete-generations +2 \
          || echo "nix-prune: left $profile alone"
      done

      # Now the store itself. Unreachable paths go, and so do the stale
      # entries in /nix/var/nix/gcroots/auto -- which is where a
      # `nix develop' or `nix shell' leaves its root: the symlink outlives
      # the shell, and collecting is what notices the target is gone.
      nix-collect-garbage

      # The ESP last, and it is not optional. systemd-boot's entries are
      # written at ACTIVATION, so deleting a generation above leaves its
      # .conf file behind pointing at an init that is no longer in the
      # store -- a menu line that cannot boot. The builder rewrites the
      # whole directory from the generations that survive, which is what
      # makes `configurationLimit' above true rather than aspirational.
      /run/current-system/bin/switch-to-configuration boot
    '';
  };

  systemd.timers.nix-prune = {
    description = "Daily store collection";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*-*-* 03:00:00";
      RandomizedDelaySec = "30min";
      # A laptop is asleep at 03:00 more often than not. Without this the
      # run is simply skipped; with it, it happens after the next boot.
      Persistent = true;
    };
  };

  # Hard-linking identical store files stays weekly. It is the one job
  # here that reads the whole store, and its yield does not grow with
  # frequency -- what it would deduplicate in three days is what the next
  # weekly pass finds anyway.
  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # The journal, capped. Default is 10% of the filesystem, which on this
  # 229G root means journald may grow to some 22G before it rotates
  # anything; it was already at 687M. 200M is more scrollback than any
  # debugging session here has needed, and the cap is enforced at write
  # time, so this needs no timer at all.
  services.journald.extraConfig = ''
    SystemMaxUse=200M
  '';

  # /tmp is a directory on the root filesystem, not a tmpfs -- it survives
  # a reboot and nothing has ever cleared it, so it was 3.8G of extracted
  # archives, build leftovers and agent scratch directories. Some of those
  # scratch directories hold `result' symlinks, which are gcroots: they
  # pin whole closures in the store that nix.gc above then refuses to
  # collect, so this line is what lets that one do its job.
  boot.tmp.cleanOnBoot = true;

  # ------------------------------------------------------------------
  # Variable refresh on DP-1.
  #
  # The external monitor is an AOC 27G4: Adaptive-Sync 48-180 Hz in its
  # EDID, `vrr_capable: 1' on the connector.
  #
  # On X11 this took two halves, and both are gone. The first was
  # services.xserver.deviceSection's `Option "VariableRefresh" "true"',
  # because modesetting shipped with it off; there is no X server here to
  # configure. The second was the finding that cost the time: Xorg's
  # Present page-flips a window only when it covers the WHOLE root, so
  # with eDP-1 lit the root was 3840x1080, a window filling DP-1 was
  # blitted rather than flipped, and VRR_ENABLED stayed 0 whatever the
  # driver had been told. Measured on this desk with glxgears -fullscreen
  # and drm_info: 0 with both outputs, 1 the moment eDP-1 was off.
  #
  # Wayland removes the root window and with it that whole mechanism. The
  # conclusion was carried over anyway, and that was a mistake: this file
  # used to say wlroots drives a variable rate only while one output alone
  # presents, so the single-output requirement survived for a new reason.
  # Nobody measured it here. With BOTH outputs lit, wlr-randr reported
  # `Adaptive Sync: enabled' on DP-1 -- it engages with two monitors.
  #
  # What it does when it engages is drop frames. On 2026-12-13 wlroots was
  # failing page-flips on DP-1 all session -- `Atomic commit failed: Device
  # or resource busy', 690 in 50 minutes -- and each one is a frame the
  # panel never got, which looks like a flickering screen. Clearing the bit
  # stopped it dead. So dwl/config.h's monrule for DP-1 now declares VRR
  # OFF, and the measurement lives next to that rule.
  #
  # This script is therefore the OPT-IN rather than the enabler, and it can
  # be, because the other claim that stood here was wrong too: wlr-randr
  # 0.5.0 does have `--adaptive-sync enabled|disabled'. It sets the bit the
  # compositor no longer asks for, at runtime, with no rebuild.
  #
  # Blanking eDP-1 is kept. It is not what makes VRR engage, but it is
  # still the state you want a game in, and it is what `vrr on' has always
  # done here.
  # ------------------------------------------------------------------

  #   vrr on     eDP-1 off AND adaptive sync on for DP-1. dwl moves
  #              whatever was on the laptop panel over to DP-1, and it
  #              stays there. Expect dropped frames; that is the trade.
  #   vrr off    adaptive sync off, then the two-monitor layout again from
  #              ./autostart.sh -- the one place the wlr-randr line lives.
  #   vrr        what is actually set, read back rather than inferred.
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "vrr" ''
      set -eu
      wlr_randr=${pkgs.wlr-randr}/bin/wlr-randr

      # Read one field out of DP-1's own stanza. `grep -A<n>' cannot do
      # this: DP-1 lists 41 modes, so any -A big enough to reach its
      # Adaptive Sync line also runs into eDP-1's stanza below it. Track
      # the stanza instead -- a line with no leading blank ends it.
      dp1_field() {
        "$wlr_randr" | ${pkgs.gawk}/bin/awk -v pat="$1" '
          /^DP-1 /        { in_dp1 = 1; next }
          /^[^[:space:]]/ { in_dp1 = 0 }
          in_dp1 && $0 ~ pat { print $NF; exit }'
      }

      case "''${1-}" in
        on)
          "$wlr_randr" --output eDP-1 --off
          "$wlr_randr" --output DP-1 --adaptive-sync enabled
          echo "on: eDP-1 off, DP-1 adaptive sync $(dp1_field 'Adaptive Sync:')"
          echo "watch for dropped frames: journalctl -b | grep -c 'Atomic commit failed'" ;;
        off)
          "$wlr_randr" --output DP-1 --adaptive-sync disabled || true
          exec ${pkgs.runtimeShell} "$HOME/.config/suckless/autostart.sh" ;;
        "")
          sync_state=$(dp1_field 'Adaptive Sync:')
          edp1_lit=$("$wlr_randr" | ${pkgs.gnugrep}/bin/grep -A20 '^eDP-1 ' \
            | ${pkgs.gnugrep}/bin/grep -ci 'Enabled: yes' || true)
          echo "DP-1 adaptive sync: ''${sync_state:-unknown (no DP-1?)}"
          if [ "$edp1_lit" != "0" ]; then
            echo "eDP-1: lit. That does not stop VRR engaging -- it was never the gate."
          else
            echo "eDP-1: off."
          fi ;;
        *) echo "usage: vrr [on|off]" >&2; exit 64 ;;
      esac
    '')

    # The second browser -- see the note further down for why it is a bare
    # package rather than a `programs.*' option.
    pkgs.librewolf
  ];

  # nix-ld is on because this machine runs binaries built somewhere else --
  # see nix/module.nix, which is where the library list lives. Declared
  # there as mkDefault; kept here because it was here first and because it
  # is a property of how this machine is used, not of the desktop.
  programs.nix-ld.enable = true;

  # ------------------------------------------------------------------
  # Docker: present, and asleep until something asks for it.
  #
  # enableOnBoot = false is the whole point of this block. The module wires
  # the service as `wantedBy = optional cfg.enableOnBoot "multi-user.target"`,
  # so with it off the daemon belongs to no target and boot starts nothing.
  # The socket is wired unconditionally (`wantedBy = [ "sockets.target" ]`),
  # costs no process while idle, and wakes dockerd on the first client call.
  # Nothing to start by hand; `systemctl stop docker.service docker.socket`
  # puts it back to sleep.
  #
  # Do not reach for virtualisation.docker.socketActivation. It was removed
  # from the module -- "socket activation is now always active" -- and a
  # rebuild that mentions it fails.
  #
  # The `docker` group is root-equivalent: a member can bind-mount / into a
  # container and write it as root. Taken deliberately, on a single-user
  # machine. virtualisation.docker.rootless is the trade in the other
  # direction and pays for it in bind-mount and networking edges.
  #
  # The client is also in ./home.nix. Both resolve to the same derivation
  # (docker-29.7.2 here and as the module's package default), so the
  # duplicate is inert -- and that list is the user's call, not this file's.
  # ------------------------------------------------------------------
  virtualisation.docker = {
    enable = true;
    enableOnBoot = false;
  };

  # ------------------------------------------------------------------
  # The user.
  #
  #   wheel          -> sudo, and the polkit rule that mounts internal disks
  #   networkmanager -> nmcli/nmtui without sudo
  #   video, input   -> the backlight udev rules the module installs
  #   docker         -> the daemon socket without sudo; root-equivalent,
  #                     see the Docker block above
  #
  # No initialPassword: this account already exists with a password of its
  # own, and activation must never touch it.
  # ------------------------------------------------------------------
  users.users.void = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "input"
      "docker"
    ];
    packages = with pkgs; [ tree ];
  };

  # ------------------------------------------------------------------
  # Interface language: English.
  #
  # nix/module.nix makes this desktop Japanese-first -- ja_JP.UTF-8 with
  # LANGUAGE=ja:en -- and declares both with mkDefault exactly so an
  # installation can decide otherwise. A plain assignment here outranks it.
  #
  # This is the *interface* language and nothing else. The keyboard is a
  # separate set of options and is untouched: br/abnt2 on X and br-abnt2 on
  # the TTYs, both still owned by the module. fcitx5 + mozc stay, so typing
  # Japanese is one hotkey away.
  #
  # en_US.UTF-8 is already in i18n.supportedLocales, so this generates no
  # new locale and rebuilds no glibc-locales: it changes /etc/locale.conf
  # and nothing else.
  # ------------------------------------------------------------------
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings.LANGUAGE = "en";

  # ...and the way back, kept symmetric. The module ships
  # specialisation.english, which against the system above is now identical
  # to its own parent -- two English entries in the boot menu, one of them
  # named for the thing that no longer distinguishes it. mkForce replaces
  # the whole attribute set, so this host owns the specialisations: the
  # parent is English, and there is exactly one alternative entry.
  #
  # What mkForce costs: a specialisation added to nix/module.nix later would
  # be dropped here silently. Taken deliberately -- the module has had
  # exactly one since it was written, and it is this one, inverted.
  #
  # mkForce on the values too, and this part is not optional: the parent now
  # declares both at normal priority, and a specialisation's configuration
  # merges as just another module, so without it the definitions collide.
  #
  # Switch without rebooting, then log out and back in (a running session
  # keeps the LANG it was started with):
  #
  #   sudo /run/current-system/specialisation/japanese/bin/switch-to-configuration switch
  #
  # For a single program none of this is needed -- `LANG=ja_JP.UTF-8 hx'
  # works as-is, because the locale is generated either way.
  #
  # And for this user's own session, neither is needed: Super+i
  # (menu-locale) writes ~/.config/suckless/locale, the dwl launcher reads
  # it at the next login, and it reaches any locale in
  # i18n.supportedLocales without root or a rebuild. The specialisation is
  # for the SYSTEM -- the Ly greeter, the TTYs, the services -- which no
  # session-level switch can move.
  specialisation = lib.mkForce {
    japanese.configuration = {
      i18n.defaultLocale = lib.mkForce "ja_JP.UTF-8";
      i18n.extraLocaleSettings = lib.mkForce { LANGUAGE = "ja:en"; };
    };
  };

  # ------------------------------------------------------------------
  # Monitor layout -- declaratively persisted.
  #
  # dwl-autostart sources ~/.config/suckless/autostart.sh on every login
  # (see nix/module.nix). This activation script regenerates that file from
  # ./autostart.sh at every switch, so the layout is part of the
  # configuration and cannot drift from it. Manual edits to
  # ~/.config/suckless/autostart.sh are overwritten -- change the layout
  # here instead, and apply it without rebooting with
  # `sudo /nix/var/nix/profiles/system/activate'.
  # ------------------------------------------------------------------
  system.activationScripts.suckless-autostart = {
    deps = [ "users" ];
    text = ''
      install -D -m 0644 -o void -g users \
        ${./autostart.sh} /home/void/.config/suckless/autostart.sh
    '';
  };

  # ------------------------------------------------------------------
  # Unfree licences.
  #
  # This lives here rather than in home.nix for a mechanical reason: the
  # flake sets home-manager.useGlobalPkgs, so home-manager receives this
  # same finished pkgs and never evaluates nixpkgs again -- `nixpkgs.config'
  # inside home.nix would be ignored in silence. This is the only place the
  # option has any effect.
  #
  # Blanket, on the owner's decision, replacing a predicate that named the
  # eight packages one by one. What the predicate bought was a tripwire: an
  # unfree dependency arriving through an update had to be accepted by name
  # before it could enter the closure. That tripwire is gone -- the cost of
  # this line is that `nixos-rebuild' no longer reports a new unfree package
  # and `nix-store -q --tree' is what tells you one arrived.
  #
  # This does NOT reach ad-hoc `nix-shell -p': that evaluation reads
  # ~/.config/nixpkgs/config.nix instead, which ./home.nix writes. Both
  # exist because neither covers the other.
  # ------------------------------------------------------------------
  nixpkgs.config.allowUnfree = true;

  # A convenience alias. It goes here and not into home-manager on purpose:
  # declaring `programs.bash' for the user would make home-manager write its
  # own ~/.bashrc, which does not load the /etc/bashrc where nix/module.nix
  # injects bash/bashrc -- history, shopts, the monochrome prompt, the
  # aliases and the hyfetch greeting. One line of convenience is not worth
  # trading the whole shell for.
  programs.bash.interactiveShellInit = lib.mkAfter ''
    alias btw='echo I use nixos, btw'
  '';

  # Brave is this desktop's browser; LibreWolf is the second engine. It is
  # in the environment.systemPackages list above, because an attribute set
  # holds one definition of a name and that list was here first.
  #
  # A PACKAGE and not a `programs.*' option, because this nixpkgs has no
  # `programs.librewolf' module -- checked, not assumed: `builtins.hasAttr
  # "librewolf" options.programs' evaluates false here where `firefox' is
  # true. The Firefox module exists for policies, native messaging hosts
  # and a wrapper; LibreWolf compiles its policy defaults in, which is the
  # point of it, so there is nothing left for a module to set.

  # ------------------------------------------------------------------
  # Steam.
  #
  # A SYSTEM option, and that is the whole point: `programs.steam' does not
  # exist in home-manager, so declaring it beside the user's applications
  # fails the evaluation outright -- "The option
  # `home-manager.users.void.programs.steam' does not exist".
  #
  # The placement is not a matter of taste either. The module does three
  # things no user profile can reach:
  #
  #   hardware.graphics.enable32Bit = true  the 32-bit libraries the client
  #                                         and the games link against
  #   networking.firewall.allowed{TCP,UDP}Ports
  #                                         UDP 10400/10401 and 27015/27036,
  #                                         TCP 27015/27036/27037 -- what the
  #                                         two openFirewall below turn on
  #   udev rules + steam-run + the FHS wrapper
  #                                         gamepads, and the sandbox Steam
  #                                         actually runs inside
  #
  # It is also why the client is not a package in ./home.nix: a bare
  # pkgs.steam in the user profile would be a second client with none of
  # that around it.
  # ------------------------------------------------------------------
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = true;
  };

  # ------------------------------------------------------------------
  # Minecraft, "Open to LAN".
  #
  # The launcher in ./home.nix is a client, and a client needs no hole at
  # all: this firewall filters inbound, so connecting out to a public
  # server was always allowed. Hosting is the case that needs a rule.
  #
  # Vanilla's "Open to LAN" asks the kernel for any free port -- the
  # ephemeral range, 32768-60999 here -- and announces the one it got by
  # UDP multicast to 224.0.2.60:4445 every 1.5 s. The announce leaves on
  # its own, OUTPUT being accepted. What a guest cannot reach is the
  # random TCP port behind it.
  #
  # Opening 28k ports is the wrong trade on a laptop: `interfaces' keys on
  # the device, not on the network, so the hole would follow this machine
  # onto every access point it ever joins. The port is pinned client-side
  # instead -- Lan Server Properties, or OpenToPublic, both client-only
  # mods that add a port field to the Open to LAN screen, and both
  # profiles here are modded already -- and exactly that one port is
  # opened. The announce carries whatever port was pinned, so the guests'
  # Multiplayer list keeps working; Direct Connect to 192.168.15.7:25565
  # is the fallback for a router that drops multicast between wireless
  # clients.
  #
  # wlo1 is the only interface with an address on this machine. Ethernet
  # (enp2s0) has never been used and gets no rule it does not need.
  # ------------------------------------------------------------------
  networking.firewall.interfaces.wlo1.allowedTCPPorts = [ 25565 ];

  # ------------------------------------------------------------------
  # Installed as 25.05. Keeping the older value means the 26.05 upgrade does
  # not quietly turn on new defaults. Bump deliberately, after reading the
  # release notes, or never.
  # ------------------------------------------------------------------
  system.stateVersion = "25.05";
}
