# home-manager for `void' on nixos-btw: what belongs to the USER rather
# than to the machine.
#
# home-manager enters as a NixOS module, not as a standalone profile, with
# useGlobalPkgs -- so it uses the SAME pkgs as the system, and the
# nixpkgs.config.allowUnfree declared in ./default.nix applies here
# too. With useUserPackages the packages land in
# /etc/profiles/per-user/void and are part of the system closure: one
# `nixos-rebuild switch' applies everything, and there is no separate
# `home-manager switch' to forget.
{ pkgs, pkgs-unstable, ... }:

{
  home.username = "void";
  home.homeDirectory = "/home/void";

  # Plain packages: the ones with no home-manager module worth using.
  #
  # spotify and pavucontrol have none (what exists is
  # `programs.spotify-player', a TUI client -- a different program). The two
  # below that do have modules use them, for the same reason Thunar does in
  # nix/module.nix: the module is what builds the wrapper and writes the
  # configuration.
  home.packages = with pkgs; [
    # Spotify from ../../nix/spotify-adblock.nix, not `pkgs.spotify': the
    # same official client, wrapped so that abba23/spotify-adblock is
    # preloaded into it, which drops the requests that fetch an ad. The
    # file explains the mechanism and what it does not do. `pkgs.spotify'
    # is what to put back here to undo it -- nothing else in this
    # repository depends on the wrapper.
    (callPackage ../../nix/spotify-adblock.nix { })
    dosfstools
    ntfs3g
    clang-tools
    # The graphical mixer: per-application volume and routing -- sending
    # Spotify to one sink while OBS captures another. The desktop already
    # ships pulsemixer (TUI) and pamixer (what slstatus/config.h:76 calls),
    # which cover the terminal; this is the case where pointing at it is
    # easier, which is the rule written in nix/module.nix itself.
    pavucontrol

    # Toolchains. Deliberately absent from the system module (decision 4 --
    # `nix shell nixpkgs#rust-analyzer' in the project that needs one), and
    # present here, because a language used daily is the user's call rather
    # than the machine's.
    rustc
    cargo
    rust-analyzer
    zig
    zls

    # The same argument, for the two runtimes. `npm' is not a package of
    # its own: it ships inside nodejs, and `pkgs.npm' does not exist at all
    # -- asking for it is an evaluation error, not a missing binary.
    nodejs
    bun

    # And the C side of the same argument: the compiler, make, pkg-config
    # and the one library a current project links against. Not the system's
    # -- `nix shell nixpkgs#gcc' still works for a one-off -- but the user's.
    gcc
    gnumake
    pkg-config
    libpcap
    python3

    libreoffice

    # Everyday tools the desktop does not ship -- it has Helix and no
    # process viewer at all -- and which are one person's habits, not the
    # environment's.
    vim
    gh
    btop

    # The Steam CLIENT is not here. It is `programs.steam' in ./default.nix,
    # the SYSTEM module -- see the comment there for why it cannot be a user
    # package. These two are different programs and stay packages: steamcmd
    # is the headless content downloader, steam-tui a terminal front end
    # that drives it.
    steamcmd
    steam-tui
    audacity
    yt-dlp
    ffmpeg

    # The docker CLIENT is not here either, for the same reason as Steam's:
    # it is `virtualisation.docker' in ./default.nix, which is what also
    # brings the daemon, the socket unit and the `docker' group. The package
    # it installs is the very derivation this list used to carry, so the
    # entry here was a duplicate and nothing else.
    #
    # compose STAYS a user package: pkgs.docker ships `docker', `dockerd'
    # and `dockerd-rootless' and no cli-plugins at all, so nothing in the
    # system provides it. As a plain binary it is `docker-compose ...'; for
    # `docker compose ...' to work as a subcommand the plugin has to be on
    # the CLI's plugin path, which would be
    # `virtualisation.docker.extraPackages' in ./default.nix -- a decision
    # for whoever needs the subcommand form.
    docker-compose

    kdePackages.kdenlive
    modrinth-app

    # The other half of Minecraft modding. Modrinth above reaches what is
    # hosted on Modrinth; CurseForge reaches what never left CurseForge,
    # which is where most of the large modpacks still live. Both are
    # launchers in their own right, each with its own instance directory
    # under ~/.local/share -- they do not share installs, so a pack
    # installed in one is invisible to the other.
    #
    # Not in nixpkgs at all, so it comes from ../../nix/curseforge.nix:
    # upstream's own AppImage, wrapped. That file carries the reasoning
    # and the one line to edit when a new version ships.
    (callPackage ../../nix/curseforge.nix { })

    # From nixos-unstable (flake.nix says why): the free tier refuses any
    # client older than 1.18.0, and nixos-26.05 had 1.15.10. This replaces
    # the curl installer's ~/.opencode/bin, which updated itself outside
    # the store and outside any rollback.
    pkgs-unstable.opencode

    # The other agentic editor, and the second AppImage in this list for
    # the same reason as CurseForge: `nixpkgs#orca' is the GNOME screen
    # reader, a different program with the same name, and Stably's IDE is
    # in neither channel. ../../nix/orca.nix fetches upstream's own
    # AppImage, checks it against the sha512 upstream publishes beside it,
    # and wraps it -- which is what makes this an entry here instead of a
    # file in ~/Downloads that updates itself outside any rollback.
    (callPackage ../../nix/orca.nix { })
  ];

  # OBS through its module: it is what builds the wrapper that can find
  # plugins, which a bare package in the list above cannot. Plugins go here:
  #
  #   programs.obs-studio.plugins = with pkgs.obs-studio-plugins; [ obs-vkcapture ];
  #
  # The virtual camera is not from here: it is a kernel module
  # (v4l2loopback), and on NixOS it sits behind the SYSTEM obs-studio
  # module's `mkIf cfg.enable' -- turning on
  # programs.obs-studio.enableVirtualCamera would mean enabling the system
  # obs-studio too, installing a second OBS beside this one. If it is ever
  # needed, the clean path is declaring the kernel module in default.nix
  # directly, which is exactly what that module does.
  programs.obs-studio.enable = true;

  # Obsidian through its module for one concrete reason: it writes
  # `updateDisabled = true' into ~/.config/obsidian/obsidian.json. Obsidian's
  # built-in updater cannot work on NixOS -- the binary is in the read-only
  # store -- and without this it keeps trying and failing. Activation merges
  # with jq into the existing file, so vaults created through the interface
  # survive a rebuild.
  #
  # If the vaults should ever be declarative too (plugins, themes, hotkeys),
  # that is `programs.obsidian.vaults.<name>' -- empty on purpose today,
  # because nothing here asked for it.
  programs.obsidian.enable = true;

  # Deliberately NOT declaring `programs.bash' here. It would write its own
  # ~/.bashrc, which does not load the /etc/bashrc where nix/module.nix
  # injects history, shopts, the monochrome prompt, the aliases and the
  # hyfetch greeting. The `btw' alias stays in default.nix for the same
  # reason.

  # ------------------------------------------------------------------
  # nixpkgs config for AD-HOC evaluations -- `nix-shell -p <pkg>'.
  #
  # Separate from nixpkgs.config in ./default.nix, and not a duplicate of
  # it: that one configures the pkgs this system is built from, and an
  # ad-hoc `nix-shell -p' is a different evaluation that never sees it.
  # nixpkgs looks for this file by path ($XDG_CONFIG_HOME/nixpkgs/config.nix,
  # or $NIXPKGS_CONFIG), so writing it is the only way to set a default for
  # a command typed at a prompt.
  #
  # It fixes `nix-shell -p ventoy' and every other unfree package, with no
  # flags and no environment variable.
  #
  # It does NOT fix the flake form, `nix shell nixpkgs#ventoy'. That
  # evaluation is pure: it ignores this file AND the environment, so it
  # still wants `NIXPKGS_ALLOW_UNFREE=1 NIXPKGS_ALLOW_INSECURE=1 ...
  # --impure'. Use the `nix-shell -p' form for unfree packages.
  #
  # allowInsecurePredicate is narrow where allowUnfree is blanket, because
  # the two marks mean different things. Unfree is a licence. Insecure is
  # nixpkgs saying this code is known to be unsafe -- ventoy is listed
  # because its tarball ships prebuilt blobs whose sources upstream does
  # not publish (NixOS/nixpkgs#404663), and `ventoy -i' writes them into a
  # USB stick's boot area. Naming it keeps that one yes from becoming a
  # standing yes for the next package to be marked.
  # ------------------------------------------------------------------
  # ------------------------------------------------------------------
  # Helix: the editor's configuration and the symbiote theme.
  #
  # This is HERE and not in nix/module.nix beside /etc/xdg/dunst/dunstrc
  # and /etc/xdg/foot/foot.ini, and the reason is measured rather than
  # stylistic: Helix reads its config from the USER's config directory and
  # does not consult XDG_CONFIG_DIRS at all. A deliberately malformed
  # config.toml placed on XDG_CONFIG_DIRS drew no complaint from
  # `hx --health'; the identical file under XDG_CONFIG_HOME drew
  # "Configuration file malformed" with the parse error. There is no
  # system-wide Helix config to write.
  #
  # The theme has to sit beside it. themes/ in the user's config directory
  # is the one place Helix searches that this repository can write to --
  # nixpkgs' `hx' is a wrapper that --sets HELIX_RUNTIME to its own store
  # path, so adding a theme to the runtime would mean re-wrapping
  # helix-unwrapped to no benefit.
  xdg.configFile."helix/config.toml".source = ../../helix/config.toml;
  xdg.configFile."helix/themes/symbiote.toml".source = ../../helix/themes/symbiote.toml;

  xdg.configFile."nixpkgs/config.nix".text = ''
    {
      allowUnfree = true;
      allowInsecurePredicate = pkg: (pkg.pname or "") == "ventoy";
    }
  '';

  # ------------------------------------------------------------------
  # Housekeeping: every day, drop what the machine can make again.
  #
  # The USER half of keeping this install light. The system half is in
  # ./default.nix -- nix-prune for the store and the generations, a cap on
  # the journal, /tmp cleared at boot -- and the two are separate because
  # they clean different things: that one owns /nix and /var, this one
  # owns $HOME. The home side is still the larger pile, and by a wider
  # margin than before: measured 2026-12-09, 22G of ~/.cache against 28G
  # of store, with a single uv directory accounting for 12.6G of it.
  #
  # ../../hosts/nixos-btw/housekeeping.sh is the list, and it explains
  # itself path by path -- including what it refuses to delete.
  # writeShellApplication and not writeShellScriptBin for one reason:
  # it runs shellcheck at BUILD time, so `nix flake check' is what
  # catches an unquoted path before a timer runs it unattended at 04:00.
  #
  # Idle priority, both CPU and I/O: this must never be the reason the
  # desktop stutters, and it has no deadline of its own.
  # ------------------------------------------------------------------
  systemd.user.services.housekeeping = {
    Unit.Description = "Prune regenerable caches and the aged trash";
    Service = {
      Type = "oneshot";
      Nice = 19;
      IOSchedulingClass = "idle";
      ExecStart = "${
        pkgs.writeShellApplication {
          name = "housekeeping";
          runtimeInputs = with pkgs; [
            coreutils
            findutils
            procps
            nodejs
            nix
          ];
          text = builtins.readFile ./housekeeping.sh;
        }
      }/bin/housekeeping";
    };
  };

  # Daily, at 04:00 -- an hour after the system's nix-prune, so the two
  # never read the same disk at the same moment. Unlike OnUnitActiveSec a
  # calendar does not drift later every time the laptop is asleep at the
  # appointed hour.
  #
  # Persistent: a laptop is suspended at 04:00 more often than not, and
  # without this the run is simply skipped. With it, a missed sweep happens
  # shortly after the next login instead.
  systemd.user.timers.housekeeping = {
    Unit.Description = "Prune regenerable caches every day";
    Timer = {
      OnCalendar = "*-*-* 04:00:00";
      Persistent = true;
      RandomizedDelaySec = "30m";
    };
    Install.WantedBy = [ "timers.target" ];
  };

  # Same meaning as system.stateVersion: the defaults this was written
  # against. Changing it is not an upgrade, it is a change of behaviour.
  home.stateVersion = "25.05";
}
