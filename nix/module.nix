# NixOS module: the whole desktop behind a single toggle.
#
#   programs.suckless-environment.enable = true;
#
# What it provides:
#
#   * Tools:    dwl (+ bar, snail, dwindle), foot, bemenu behind the dmenu
#               shim, slstatus (fed into dwl's bar with -s)
#   * Utils:    battery-notify, brightness-notify, dmenu-session,
#               dmenu-cpupower, dmenu-clip, dmenu-clipd
#   * Session:  dunst, clipboard daemon, polkit agent, fcitx5 (mozc),
#               battery monitor loop, slstatus supervisor loop --
#               all started by dwl-autostart, handed to `dwl -s'
#   * Desktop:  thunar, brave, grim+slurp, swaybg, swaylock,
#               brightnessctl, wl-clipboard, pactl ...
#   * System:   br/abnt2 keyboard, backlight udev rules,
#               power-profiles-daemon (for dmenu-cpupower), bluetooth,
#               PipeWire audio, NetworkManager, CJK/Nerd fonts
#
# Login: Ly, on tty1, themed to the symbiote palette, with dwl as its
# default session.
# Set services.displayManager.ly.enable = false and the session is started
# by running `dwl-session' from a TTY. There is no startx equivalent to wire
# up any more and none is needed: dwl needs no display server to be brought
# up first, so the launcher IS the whole flow. Another greeter (greetd,
# SDDM) works too -- all it has to do is read share/wayland-sessions.
#
# Machine-specific bits (monitor layouts, pointer warp) do NOT belong here:
# the session sources ~/.config/suckless/autostart.sh if present. The
# wallpaper used to be left there too, but nothing ever created that file, so
# it is an option now -- see programs.suckless-environment.wallpaper.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.suckless-environment;

  packages = import ./packages.nix { inherit pkgs; };

  # The lock screen's image: the wallpaper, blurred and darkened, computed
  # at BUILD time.
  #
  # swaylock 1.8.5 cannot blur anything. `--effect-blur' belongs to
  # swaylock-effects, which is a fork; upstream's options stop at --image
  # and --scaling. So the blur is baked into the file rather than asked for
  # at runtime, and Nix computes it once instead of the CPU computing it at
  # every lock.
  #
  # Neither number was chosen by eye. Both were measured on this image:
  #
  #   -blur 0x32     a Gaussian at sigma 32. Mean edge energy over the
  #                  1920x1080 frame falls 6.005 -> 0.391 and the strongest
  #                  edge left is 35/255, so no detail survives -- the
  #                  spider is a shape and not a picture.
  #   -colorize 40%  40 % of #151515 mixed in. The indicator is drawn at the
  #                  CENTRE of each output, and the centre of this image is
  #                  the emblem: white, luminance 1.0, which is why the
  #                  unblurred wallpaper puts a white ring at 1.00:1 against
  #                  what is behind it. Measured over the annulus the ring
  #                  occupies (r 70..82 px) at the WORST pixel, 40 % is the
  #                  first step at which every colour this lock screen uses
  #                  clears 3:1 -- #8a8a8a 3.13:1, #c67777 3.25:1, #b4b4b4
  #                  5.22:1, #ffffff 10.81:1 -- and the resting ring clears
  #                  the 4.5:1 floor for text. At 30 % #8a8a8a is 2.81:1.
  #
  # imagemagick is a nativeBuildInput of this one derivation and so is not
  # in the system closure; what the system references is the PNG.
  lockImage =
    pkgs.runCommand "dwl-lock-wallpaper.png"
      {
        nativeBuildInputs = [ pkgs.imagemagick ];
      }
      ''
        magick ${cfg.wallpaper} -blur 0x32 -fill '#151515' -colorize 40% png24:$out
      '';

  # Every colour swaylock takes, and the two sizes.
  #
  # All of them, deliberately. A slot left alone keeps a default that
  # belongs to no palette here, and swaylock has thirty: its resting ring is
  # #337D00, its text #E5A445, its "wrong" ring #7D3300 and its background
  # #A3A3A3. That is the same trap the bemenu shim recorded, where the
  # prompt measured #005577 on a desktop whose brightest colour is #ffffff.
  #
  # The STATE is told by the RING and never by the field -- the same
  # division dunstrc makes, where urgency is the frame and not the text. So
  # the five inside-colours are one colour, and the ring carries all five
  # meanings.
  lockArgs = [
    # The field: what shows where the image does not reach, and before it
    # is loaded. dwl paints the same value one layer below it, from
    # `lockcolor' in dwl/config.h.
    "--color 151515"

    # 72/8 against upstream's 50/10, for the reason the cursor is 32
    # against upstream's 24: on this desktop the ring is the only thing on
    # the screen, and the stock size was picked for nobody in particular.
    "--indicator-radius 72"
    "--indicator-thickness 8"
    # Caps Lock on the indicator -- without it the two caps-lock colours
    # below can never appear, and a wrong password is all you learn.
    "--indicator-caps-lock"
    # Draw the ring at rest, not only while a key is down. Upstream hides it
    # until the first keystroke, which on this wallpaper leaves a screen with
    # nothing on it at all -- no ring, no prompt, no cursor -- so a locked
    # session and a sleeping monitor look alike, and the theme is invisible
    # until you have already typed into it.
    "--indicator-idle-visible"

    # swaylock draws text through cairo's toy API
    # (cairo_select_font_face, render.c:124) and not pango, so this is a
    # family name with no fallback chain behind it. Everything it draws is
    # Latin -- "Caps Lock", a failed-attempt count, a layout name -- which
    # Iosevka covers. --font-size is left at 0, which means radius/3, so
    # the 72 above sizes the text too.
    ''--font "Iosevka Nerd Font"''

    # The field, in all five states.
    "--inside-color 151515"
    "--inside-clear-color 151515"
    "--inside-caps-lock-color 151515"
    "--inside-ver-color 151515"
    "--inside-wrong-color 151515"
    # The line between field and ring takes the field's colour, so there
    # is no third grey in between.
    "--line-uses-inside"

    # The ring, which is where the state is.
    "--ring-color b4b4b4" # at rest and typing: the abdomen, 5.22:1
    "--ring-clear-color 8a8a8a" # cleared: the inked edge, recedes
    "--ring-ver-color ffffff" # verifying: the emblem, brightest moment
    "--ring-caps-lock-color c67777" # a warning
    "--ring-wrong-color c67777" # denied -- the one non-grey, as always

    # Text on the field: body grey, 8.81:1, and urgent where the ring is.
    "--text-color b4b4b4"
    "--text-clear-color b4b4b4"
    "--text-ver-color b4b4b4"
    "--text-caps-lock-color c67777" # 5.49:1 on the field
    "--text-wrong-color c67777"

    # The per-keystroke segments drawn over the ring: white for a key,
    # urgent for a backspace, and the field between them.
    "--key-hl-color ffffff"
    "--bs-hl-color c67777"
    "--caps-lock-key-hl-color ffffff"
    "--caps-lock-bs-hl-color c67777"
    "--separator-color 151515"

    # The keyboard-layout box. Only shown with -k, which nothing here
    # passes; themed anyway, so it cannot turn up in swaylock's colours.
    "--layout-bg-color 151515"
    "--layout-border-color 8a8a8a"
    "--layout-text-color b4b4b4"
  ]
  ++ lib.optionals (cfg.wallpaper != null) [
    "--image ${lockImage}"
    # fill is already swaylock's default (main.c:1098); passed anyway,
    # because the one thing you cannot see going wrong is a default that
    # moved.
    "--scaling fill"
  ];

  # The lock screen.
  #
  # Themed through a WRAPPER and not a config file, and that is not a
  # preference. swaylock reads $XDG_CONFIG_HOME/swaylock/config,
  # ~/.swaylock/config and SYSCONFDIR/swaylock/config -- and on a Nix build
  # the third one is $out/etc/swaylock/config, inside the package's own
  # store path, under its hash. There is no /etc/swaylock for a NixOS module
  # to write into, so a system-wide lock theme has to be argv. (Read out of
  # the binary with `strings': all three paths are in there and the system
  # one is the store's.)
  #
  # Installed AS `swaylock', with pkgs.swaylock itself left out of
  # systemPackages -- two packages offering the same bin/ name collide.
  # dmenu-session and swayidle both spawn `swaylock' by name and neither has
  # to learn about any of this, and a `swaylock' typed by hand is themed
  # too. "$@" is last, so a flag passed by hand still wins.
  swaylock-themed = pkgs.writeShellScriptBin "swaylock" ''
    exec ${pkgs.swaylock}/bin/swaylock \
      ${lib.concatStringsSep " \\\n      " lockArgs} \
      "$@"
  '';

  # slurp, with the crash taken out of it.
  #
  # Stock slurp 1.5.0 segfaults on this desktop before it can paint. It
  # builds its XKB state in keyboard_handle_keymap() and checks nothing --
  # xkb_state_new() passes a NULL keymap straight through -- while both of
  # its keyboard handlers dereference that state unguarded. dwl delivers
  # wl_keyboard.enter and .modifiers on a keyboard it has not yet sent a
  # keymap to, which is wlroots' behaviour when the seat has no active
  # keyboard as the client binds, and the first modifiers event then reads
  # through NULL.
  #
  # Measured, not inferred: SIGSEGV in xkb_state_update_mask with rdi = 0,
  # 9 runs in 10. It is a race, so once in ten the dim reaches the screen
  # first, and it disappears entirely under gdb and WAYLAND_DEBUG=1 -- both
  # slow enough that the keymap always wins. On screen it reads as a
  # crosshair and nothing else: no dim, no selection box, and an empty
  # geometry handed to grim. See nix/patches/ for the whole account.
  #
  # Installed AS `slurp', with pkgs.slurp left out of systemPackages, for
  # the same reason swaylock-themed is: two packages carrying one bin/ name
  # collide.
  slurp-fixed = pkgs.slurp.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./patches/slurp-xkb-null-20261214-1.5.0.diff ];
  });

  # slurp's palette, and all four of it.
  #
  # slurp has exactly four colour slots -- background, selection, border
  # and the option box (render.c draws nothing else) -- and every one is
  # set here, the rule the bemenu shim and the swaylock wrapper already
  # follow: a slot left alone keeps a colour that belongs to no palette on
  # this desktop. Stock slurp washes the whole screen in 25 % WHITE, which
  # on a field that is 59.6 % #151515 inverts the desktop for as long as
  # the selection lasts.
  #
  # render() paints under CAIRO_OPERATOR_SOURCE throughout, so each of
  # these REPLACES what is under it rather than blending with it -- which
  # is what makes -s 00000000 a hole rather than a tint.
  #
  #   -b  the field at 65 %. Measured on this desk: the brightest pixel on
  #       screen, 255, comes through the dim at 102, which is 3.18:1
  #       against the field -- the rest of the screen stays legible enough
  #       to aim at instead of going black. (0.35*255 + 0.65*21 = 102.9.)
  #   -s  fully transparent, so the selection shows exactly the pixels grim
  #       is about to capture, untouched.
  #   -c  the emblem. The border is the one thing that has to be found at a
  #       glance, and #ffffff is this palette's brightest value. It is also
  #       the colour of the -d dimensions text: render.c draws that with
  #       colors.border too, so there is no fifth slot hiding behind it.
  #   -B  the option box, drawn only under -r, which nothing here passes.
  #       Themed anyway so it cannot turn up in slurp's own colours.
  #   -w  2, slurp's own default, stated rather than inherited.
  slurpArgs = [
    "-b 151515a6"
    "-s 00000000"
    "-c ffffffff"
    "-B 151515a6"
    "-w 2"
    "-F 'Iosevka Nerd Font'"
    "-d"
  ];

  # Print, Shift+Print and Ctrl+Print, in one script.
  #
  # It replaces `grim -g "$(slurp)" - | wl-copy', which had three faults
  # beyond slurp's crash, all of them measured on the live session:
  #
  #   * Cancelling DESTROYED the clipboard. Escape makes slurp print
  #     nothing and exit non-zero; `grim -g ""' then fails with "invalid
  #     geometry" and writes zero bytes, and wl-copy publishes those zero
  #     bytes as an empty text/plain selection. Whatever had been copied
  #     was gone, silently. Here the geometry is taken first and checked,
  #     and a cancel exits 0 having touched nothing.
  #   * Nothing was ever saved. flameshot, which this replaced on the X11
  #     branches, wrote files; the clipboard holds one image and loses it
  #     at logout. A dated PNG is written as well as copied.
  #   * Nothing was ever said. A failed grab and a successful one looked
  #     identical. dunst is already running for battery and brightness.
  #
  # The notification carries -i "$file", so dunst draws the capture itself
  # as the icon: the shot is confirmed by looking at it, not by reading a
  # path. The replace-id follows the convention the C utilities use -- two
  # shots in a row update one notification instead of stacking.
  screenshot = pkgs.writeShellScriptBin "screenshot" ''
    set -u

    dir="''${XDG_PICTURES_DIR:-$HOME/Pictures}/screenshots"
    file="$dir/$(${pkgs.coreutils}/bin/date +%Y-%m-%d_%H-%M-%S).png"

    # 9005 continues the series the C utilities keep: dmenu-cpupower is
    # 9003, dmenu-locale 9004, brightness-notify 9101. Two shots in a row
    # update one notification instead of stacking.
    notify() { ${pkgs.libnotify}/bin/notify-send -r 9005 "$@"; }

    case "''${1-region}" in
    region)
      # No quotes lost here: slurp prints one line, `x,y wxh', and grim
      # wants it as a single -g argument.
      geom=$(${slurp-fixed}/bin/slurp ${lib.concatStringsSep " " slurpArgs}) || exit 0
      [ -n "$geom" ] || exit 0
      set -- -g "$geom"
      ;;
    output)
      geom=$(${slurp-fixed}/bin/slurp -o ${lib.concatStringsSep " " slurpArgs}) || exit 0
      [ -n "$geom" ] || exit 0
      set -- -g "$geom"
      ;;
    screen)
      # grim with no -g and no -o captures every output into one image --
      # 3840x1080 on this desk, the two 1920x1080 panels side by side.
      set --
      ;;
    *)
      echo "usage: screenshot [region|output|screen]" >&2
      exit 2
      ;;
    esac

    if ! ${pkgs.coreutils}/bin/mkdir -p "$dir"; then
      notify -u critical "Screenshot failed" "cannot create $dir"
      exit 1
    fi

    if ! ${pkgs.grim}/bin/grim "$@" "$file"; then
      ${pkgs.coreutils}/bin/rm -f "$file"
      notify -u critical "Screenshot failed" "grim could not capture"
      exit 1
    fi

    # --type is explicit on purpose. wl-copy infers a MIME type by handing
    # the data to xdg-mime, and xdg-utils is not a dependency of anything
    # here -- the day it leaves the closure, an inferred type silently
    # becomes text/plain and every paste gets PNG bytes as text.
    ${pkgs.wl-clipboard}/bin/wl-copy --type image/png < "$file"

    notify -i "$file" "Screenshot" "$file"
  '';

  # The chooser xdg-desktop-portal-wlr runs when a client asks to record.
  #
  # Without this OBS lists no monitors at all, and the reason is not in OBS
  # and not in dwl. xdpw's default chooser is a hardcoded list it walks in
  # order (src/screencast/chooser.c:223), and only the FIRST entry is slurp:
  #
  #     {XDPW_CHOOSER_SIMPLE, "slurp -f 'Monitor: %o' -or"},
  #     {XDPW_CHOOSER_DMENU,  "wmenu ..."}, wofi, rofi, bemenu, mew, fuzzel
  #
  # Both halves of that list fail here, each for its own reason.
  #
  # The slurp entry is SKIPPED, not tried. wlr_chooser_default() opens with
  #
  #     if (chooser->type == XDPW_CHOOSER_SIMPLE && type_mask != MONITOR)
  #             continue;
  #
  # and OBS 32's unified screen-capture source asks for monitors AND
  # windows -- its own log says so at startup: "Available capture sources:
  # - Monitor source - Window source". A drag-a-rectangle chooser cannot
  # name a window, so xdpw steps over it. Measured: not one slurp core or
  # selection appears for any of the five attempts at 19:25-19:26, while
  # every other chooser in the list logs "command not found".
  #
  # The six dmenu entries are then all missing. bemenu IS installed -- it
  # is this desktop's menu -- but the portal cannot see it: the NixOS unit
  # for xdpw hardcodes a minimal PATH of coreutils, findutils, grep, sed and
  # systemd, and nothing else. So /bin/sh reports "bemenu: command not
  # found" with bemenu sitting in /run/current-system/sw/bin.
  #
  # The list exhausted, screencast.c:185 logs "wlroots: no output found"
  # and OBS is told the request failed -- which it reports as "Failed to
  # select source, denied or cancelled by user", in the same second, with
  # nobody having denied or cancelled anything.
  #
  # Naming a chooser explicitly fixes both halves at once. An explicit
  # chooser_cmd is not subject to the type_mask skip (chooser.c:263-278),
  # and dmenu is the right TYPE rather than simple: xdpw feeds a dmenu
  # chooser one line per source -- "Monitor: DP-1 <description>" and
  # "Window: <title> (<identifier>)" -- so window capture works too, which
  # slurp could never offer.
  #
  # PATH is SET here rather than prefixed, and it is set here rather than on
  # the unit, because the shim execs a bare `bemenu' and the unit's PATH is
  # the NixOS module's to own. Setting it means naming everything the shim
  # reaches for: gnused is in the list because dmenu-shim line 208 shells
  # out to sed once, to turn a fontconfig "Family:size=N" into Pango's
  # "Family N". Found by driving this script rather than reading it -- a
  # PATH of bemenu and the shim alone died with "sed: command not found",
  # printed nothing, and exited 0, which from the portal's side is
  # indistinguishable from a user pressing Escape.
  #
  # The flags are MENUARGS from dwl/config.h, so this menu is the same
  # object as Super+d; -l 10 rather than the shim's 5 because a desk with
  # two monitors and a day's windows overflows five rows.
  screencast-chooser = pkgs.writeShellScript "dwl-screencast-chooser" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.bemenu
        packages.utils
        pkgs.gnused
      ]
    }
    exec dmenu -p 'Share which screen or window?' -l 10 \
      -c -bw 1 -fn 'Iosevka Nerd Font:size=14' \
      -nb '#151515' -nf '#b4b4b4' -sb '#ffffff' -sf '#151515'
  '';

  # What runs INSIDE the session, once the compositor is up.
  #
  # This is a separate script and not a few lines of the launcher because
  # of how Wayland starts: on X11 the server was already running and
  # $DISPLAY already set when the window manager was exec'd, so daemons
  # could be started before it. Here nothing exists until dwl does --
  # there is no socket, no WAYLAND_DISPLAY, and every one of these
  # programs is a Wayland client. Started early they do not fail loudly;
  # swaybg and swayidle exit, fcitx5 comes up without a compositor to
  # talk to, and the desktop looks merely "wrong".
  #
  # dwl's own -s flag is the hook for this: run() creates the socket, sets
  # WAYLAND_DISPLAY, starts the backend, and only then forks /bin/sh -c on
  # this script (dwl.c:2603-2626). So everything below can assume a
  # compositor.
  dwl-autostart = pkgs.writeShellScript "dwl-autostart" ''
    start_daemon() {
      command -v "$1" >/dev/null || return 0
      # Match the full store path rather than the process name. A package
      # built with makeWrapper runs as `.dunst-wrapped` (and comm is capped
      # at 15 characters), which `pgrep -x dunst` can never match. The
      # wrapper keeps argv[0], so the full path is still in cmdline.
      pgrep -f "^$1" >/dev/null || "$@" &
    }

    # Hand the session's environment to the systemd user manager before
    # anything else, so user services -- xdg-desktop-portal above all --
    # can find the compositor. Without WAYLAND_DISPLAY the portal starts,
    # fails to connect, and every file chooser in a Flatpak or a GTK
    # application falls back to the toolkit's own, or to nothing.
    ${pkgs.systemd}/bin/systemctl --user import-environment \
      WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP
    ${pkgs.systemd}/bin/systemctl --user start dwl-session.target || true

    start_daemon ${pkgs.lxsession}/bin/lxpolkit
    start_daemon ${config.i18n.inputMethod.package}/bin/fcitx5 -d
    start_daemon ${packages.utils}/bin/dmenu-clipd
    start_daemon ${pkgs.dunst}/bin/dunst
    ${lib.optionalString (cfg.wallpaper != null) ''
      # Wallpaper. swaybg replaces feh, and it is a daemon rather than a
      # one-shot: there is no root window on Wayland, so the image is a
      # layer-shell surface on the background layer and something has to
      # stay alive to hold it. feh painted once and exited.
      start_daemon ${pkgs.swaybg}/bin/swaybg -m fill -i ${cfg.wallpaper}
    ''}

    # Idle lock after 10 minutes. swayidle and swaylock both go through
    # ext-session-lock-v1, which dwl 0.9 implements -- so the screen is
    # locked by the COMPOSITOR, and a swaylock that crashes leaves the
    # session locked instead of falling open, which was never true of
    # i3lock on X11.
    start_daemon ${pkgs.swayidle}/bin/swayidle -w \
      timeout 600 '${swaylock-themed}/bin/swaylock -f'

    # Battery monitor: 30 second tick, as on the X11 branch.
    (
      while :; do
        ${packages.utils}/bin/battery-notify
        sleep 30
      done
    ) &

    # Machine-specific setup: the monitor MODE and refresh rate, pointer
    # warp, a different wallpaper. Nothing creates this file; it is yours
    # to write.
    #
    # It runs HERE, not in the launcher, and that is a real difference from
    # the X11 branch: the hook drives wlr-randr, which is a Wayland client
    # and needs the compositor that dwl/config.h cannot configure. config.h
    # declares the monitor order, position and the adaptive-sync bit; it
    # has no field for a mode.
    if [ -f "$HOME/.config/suckless/autostart.sh" ]; then
      . "$HOME/.config/suckless/autostart.sh"
    fi
  '';

  # dwl session launcher: the ONE entry point. Ly runs it through the
  # .desktop below, and a bare TTY can run `dwl-session' by hand, so the
  # two paths cannot drift apart.
  #
  # Design notes:
  #   * no manual pipewire/pulse/wireplumber: systemd user services do it
  #   * everything that needs a compositor is in dwl-autostart, above
  #   * the status line is slstatus, and it now writes to stdout
  #     UNCONDITIONALLY -- dwl's bar patch reads its text from dwl's stdin.
  #     Upstream's other branch called XStoreName on an X root window, which
  #     is how dwm read its status; patches/slstatus-nox11-*.diff removes
  #     that branch, so the binary links no X library at all. `-s' is still
  #     passed below and still accepted: it selects what is now the only
  #     behaviour. config.h and the locale patch are untouched by this.
  dwl-session = pkgs.writeShellScriptBin "dwl-session" ''
    # Interface language for THIS session, written by dmenu-locale. Read
    # first, so everything below inherits it: dwl, the daemons it starts
    # through -s, and every program dwl ever spawns. A running session
    # keeps the environment it started with, which is why dmenu-locale asks
    # for a logout rather than pretending to apply the change live.
    #
    # Plain `KEY=value' lines, the shape of /etc/locale.conf, and NOT
    # exported by the file itself -- the export belongs here, where the
    # names are known. Nothing creates this file; without it the session
    # runs in the locale declared in i18n.defaultLocale below.
    if [ -f "$HOME/.config/suckless/locale" ]; then
      . "$HOME/.config/suckless/locale"
      export LANG LANGUAGE LC_TIME
    fi

    # Wayland session identity. Set here and not in the shell profile: a
    # TTY login is not a Wayland session and must not claim to be one.
    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=dwl
    export XDG_SESSION_DESKTOP=dwl

    # Toolkit backends. Without these, GTK and Qt applications pick X11 and
    # arrive through XWayland -- which works, but is blurry on a scaled
    # output and invisible to the Wayland clipboard.
    export GDK_BACKEND=wayland,x11
    # Quoted: the semicolon is part of Qt's fallback list, not a shell
    # separator. Unquoted, the shell runs `xcb' as a command and Qt keeps
    # the X11 plugin.
    export QT_QPA_PLATFORM="wayland;xcb"
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
    export MOZ_ENABLE_WAYLAND=1
    export SDL_VIDEODRIVER=wayland
    export _JAVA_AWT_WM_NONREPARENTING=1

    # Input method.
    #
    # ONLY XMODIFIERS, and that is deliberate. The X11 branch exported
    # GTK_IM_MODULE=fcitx and QT_IM_MODULE=fcitx as well, and carrying
    # them over looks harmless but is not: dwl 0.9 implements
    # text-input-v3 and runs an input-method relay (dwl.c:964), GTK and Qt
    # speak that protocol natively on a Wayland backend, and setting the
    # module variables puts a SECOND im module in front of it. fcitx5
    # detects exactly this and says so -- the first thing the test VM
    # displayed was its notification, in Japanese, advising that
    # GTK_IM_MODULE be unset in favour of the Wayland frontend.
    #
    # XMODIFIERS stays because XWayland clients have no text-input-v3 to
    # reach for; it is how fcitx5 gets to them, and it is inert everywhere
    # else.
    #
    # On dwl 0.8 there was no such protocol at all and Japanese input would
    # have worked in XWayland alone -- which is why this branch is on 0.9.
    export XMODIFIERS=@im=fcitx

    # The bar's status text arrives on dwl's STDIN (the `bar' patch), one
    # line per update, last line wins, with slstatus under the supervisor
    # loop the X11 session had: if it dies it is restarted and keeps feeding
    # the same reader.
    #
    # The compositor runs in the FOREGROUND and the supervisor is a
    # background job writing into a FIFO. The obvious shape is a pipeline,
    # it is what this launcher was, and it is why logging out never came
    # back to the greeter:
    #
    #     exec bash -c 'while :; do slstatus -s; sleep 1; done | exec dwl -s ...'
    #
    # A pipeline's STATUS is its last member's; its LIFETIME is all of them,
    # and bash does not return until every member has. The left member here
    # never ends. When dwl exits and the read end closes it is SLSTATUS that
    # takes the SIGPIPE -- the shell running the loop never writes to the
    # pipe itself, so it never gets one -- and the supervisor then does
    # exactly what a supervisor is for: restarts it, once a second, forever.
    # bash stays alive, dwl-session never exits, and ly's waitpid() on the
    # session process never returns (ly 1.4.1 src/auth.zig:151). What that
    # looks like is a greeter that will not come back; what it is, is ly
    # waiting correctly for a session that cannot end.
    #
    # Nothing ELSE in the session needed fixing, which is worth knowing
    # before reaching for more pkill: dwl's -s child is setsid()'d
    # (dwl.c:2713) and cleanup() SIGTERMs that entire process group
    # (dwl.c:986), so every daemon dwl-autostart starts is torn down by the
    # compositor on its way out. slstatus was the one process outside that
    # group, because it belongs to the launcher and not to dwl.
    statusdir=$(${pkgs.coreutils}/bin/mktemp -d "''${XDG_RUNTIME_DIR:-/tmp}/dwl-status.XXXXXX")
    ${pkgs.coreutils}/bin/mkfifo "$statusdir/status"

    (
      while :; do
        ${packages.slstatus}/bin/slstatus -s
        sleep 1
      done
    ) >"$statusdir/status" &
    statusloop=$!

    ${packages.dwl}/bin/dwl -s ${dwl-autostart} <"$statusdir/status" &
    dwlpid=$!

    # ly sends SIGTERM to the session's DIRECT child when it is asked to
    # stop -- on `systemctl reboot', say -- and after the change above that
    # child is this shell and no longer the compositor itself. Forward it,
    # or dwl is orphaned and never reaches the cleanup() that hands the DRM
    # device back and takes the daemons with it.
    trap 'kill -TERM "$dwlpid" 2>/dev/null' HUP INT TERM

    # `wait' returns the moment a trapped signal has been handled, with dwl
    # still shutting down, so ask again until it is really gone. The last
    # answer is its exit status, which is this session's.
    while :; do
      wait "$dwlpid"
      rc=$?
      kill -0 "$dwlpid" 2>/dev/null || break
    done

    # The supervisor, and with it the restarting. Any slstatus still running
    # is writing into a FIFO whose reader is gone and dies of SIGPIPE at its
    # next line, within the second -- the mechanism the comment here used to
    # credit for ending the session, which only ever reached the child.
    kill "$statusloop" 2>/dev/null
    rm -rf "$statusdir"
    exit "$rc"
  '';

  # Backlight permissions for the `video` group (and kbd backlight for
  # `input`). sysfs attributes have no /dev node, hence RUN+= chgrp/chmod
  # instead of udev GROUP=/MODE= directives.
  backlightUdevRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness"
    ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="*::kbd_backlight", RUN+="${pkgs.coreutils}/bin/chgrp input /sys/class/leds/%k/brightness"
    ACTION=="add", SUBSYSTEM=="leds", KERNEL=="*::kbd_backlight", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/leds/%k/brightness"
  '';

  # Adapter between foot and exo's fallback calling convention.
  #
  # exo 4.20 delegates "run this in the preferred terminal" to
  # `xfce4-mime-helper', which ships in xfce4-settings -- a 1.5 GiB
  # closure for one 30 KiB binary, so it is not installed here. Without
  # it exo_execute_preferred_application_on_screen() takes its fallback
  # path, which resolves the helpers.rc value with g_find_program_in_path
  # and then spawns exactly
  #
  #     <that binary> "<the whole command line, as ONE argv entry>"
  #
  # with no -e and no shell. The terminal reads that single string as
  # argv[0] and
  # dies with "child exited with status 1", which is what Thunar's error
  # dialog was reporting: *nothing* could be run in a terminal from the
  # file manager -- a compiled binary, a script, a Terminal=true desktop
  # entry, any of them. The real helper framework would have used the
  # `X-XFCE-CommandsWithParameter=%B -e %s' line of an X-XFCE-Helper
  # file; this does the same job in three lines.
  footExoHelper = pkgs.writeShellScriptBin "foot-exo-helper" ''
    # No argument: plain terminal (Thunar's "Open Terminal Here", which
    # passes the directory through exo's --working-directory instead).
    [ "$#" -eq 0 ] && exec ${pkgs.foot}/bin/foot
    exec ${pkgs.foot}/bin/foot ${pkgs.bash}/bin/sh -c "$*"
  '';

  # foot ships its own foot.desktop, so nothing here has to write a desktop
  # entry for the terminal.

  # Doom Emacs: $DOOMDIR is read-only configuration, and Doom honours the
  # environment variable, so it can live in the store -- no seed copy and no
  # first-run hook. Doom's mutable state lives in ~/.config/emacs and
  # ~/.local/share/doom, both untouched by this.
  #
  # The framework itself stays a git checkout (`doom install'); pinning it
  # here would mean vendoring Doom, which is not this repository's job.
  #
  # **$DOOMDIR is /etc/doom and NOT the store path, because `doom sync' BAKES
  # it.** The generated profile init carries the resolved directory as an
  # absolute path, in `.local/etc/@/init.d/20-user.init.el' and in the
  # `init.<version>.el' built from it -- the `doom-load' of init.el and the
  # `:user' module's root both. Pointed at /nix/store/<hash>-doom-config that
  # is a snapshot of the config as it stood at the last sync, and it fails in
  # two stages: an edit to doom/*.el builds a new derivation that the running
  # Emacs never reads, and the breakage only ARRIVES later, when nix-prune
  # collects the old path and Doom greets the next start with `Cannot open
  # load file ... /doom-config/config'. Measured 2026-12-14: config.el was
  # edited on the 11th at 14:18 (ad65f13, the palette), the last sync was that
  # same day at 14:04, and Doom had been loading the previous greys for three
  # days before the path went away.
  #
  # /etc/doom is a symlink NixOS rewrites on every activation, and Doom
  # expands $DOOMDIR with `expand-file-name' rather than `file-truename'
  # (`doom.el:169'), so what gets baked is the stable path. Verified by
  # syncing against a symlink to the store and grepping the generated init:
  # the store hash appears zero times and the symlink once. Adding or
  # removing a MODULE in init.el still needs a `doom sync' -- the module
  # table is generated -- but editing config.el does not.
  doomDir = pkgs.runCommand "doom-config" { } ''
    mkdir -p $out
    install ${../doom/init.el} $out/init.el
    install ${../doom/config.el} $out/config.el
    install ${../doom/packages.el} $out/packages.el
  '';

in

{
  options.programs.suckless-environment = {
    enable = lib.mkEnableOption "the suckless-environment desktop (dwl + foot + bemenu + slstatus + utils)";

    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = ''
        Extra packages added to the system alongside the environment
        (personal apps like discord, steam, editors, ...).
      '';
      example = lib.literalExpression "[ pkgs.discord pkgs.steam ]";
    };

    wallpaper = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = ../wallpapers/spider_wallpaper_full_hd_1920x1080.jpg;
      description = ''
        Image swaybg holds on the background layer for the session.

        Not "painted onto the root window": Wayland has no root window, so
        the wallpaper is a layer-shell surface and swaybg has to stay
        running to hold it. feh painted once and exited; swaybg cannot.

        The default is the image the desktop's palette was sampled from --
        dwl/config.h, foot.ini and Ly all take their colours from it, so
        replacing it here leaves the rest of the theme behind. Set to null
        to show nothing and handle it from the autostart hook yourself.
      '';
      example = lib.literalExpression "./my-wallpaper.png";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      [
        dwl-session # session launcher (sets the env, execs dwl -s)

        packages.utils # includes the dmenu->bemenu shim, installed as `dmenu'
        packages.slstatus # fed into dwl's bar with -s; links no X library
        packages.dwl
        foot # terminal (Super+Return)
        # bemenu: the menu the dmenu shim execs. It is here and not wmenu
        # because dwl/config.h passes `-c' and `-bw 1' on every menu and
        # wmenu honours neither -- it has no geometry options at all, so
        # Super+d opened a full-width strip along the top edge instead of a
        # centred box. bemenu has dmenu's own geometry and border flags.
        # utils/dmenu-shim/dmenu holds the whole translation.
        bemenu

        # session daemons & helpers referenced above or by keybinds
        dunst # notifications (battery/brightness alerts)
        lxsession # provides lxpolkit, the polkit authentication agent
        # Screenshot. flameshot is an X11/Qt application and is gone;
        # grim+slurp is the Wayland pair that replaced it, and `screenshot'
        # above is what dwl/config.h actually binds Print to -- the three
        # modes, the dated file, the clipboard and the notification.
        #
        # pkgs.slurp is NOT here: slurp-fixed carries its name, and the
        # patch that stops it segfaulting with it. grim is, because it is
        # useful by hand and has nothing wrong with it.
        grim
        slurp-fixed
        screenshot
        swaybg # wallpaper (a layer-shell surface, held by the daemon)
        swayidle # idle timer
        # The lock screen dmenu-session and swayidle spawn, as `swaylock'.
        # pkgs.swaylock is NOT here: the wrapper carries its name, and the
        # theme with it. See swaylock-themed above.
        swaylock-themed
        wlr-randr # monitor modes, from the autostart hook
        # wlrctl: the pointer warp the autostart hook used xdotool for. It
        # drives the virtual-pointer protocol, which dwl implements
        # (dwl.c:2997), but only with RELATIVE motion -- there is no
        # absolute form, so the hook over-moves and lets the compositor
        # clamp. See hosts/nixos-btw/autostart.sh.
        wlrctl
        brightnessctl # brightness engine used by brightness-notify
        # wl-clipboard: `wl-copy' is what dmenu-clip restores through, and
        # `wl-paste --watch' IS dmenu-clipd's watcher -- the daemon execs
        # it. Not optional on this branch.
        wl-clipboard
        pulseaudio # provides pactl for the volume media keys
        pamixer # slstatus' volume segment shells out to it (slstatus/config.h)
        libnotify # notify-send -- battery-notify and brightness-notify call it

        # applications bound in dwl/config.h
        brave

        # gtk-launch: dmenu_run_desktop pipes the selection into it, so
        # Super+d lists applications and launches nothing without this.
        gtk3

        # Thunar itself comes from programs.thunar below, which is what wires
        # up its D-Bus services; these are the backends its plugins call.
        #   * "Open Terminal Here" goes through exo-open -> helpers.rc (below)
        #     -> foot-exo-helper (above).
        #   * "Extract Here" delegates to xarchiver.
        xfce4-exo
        xarchiver
        p7zip
        zip
        unzip

        # Look and feel. dwl draws nothing but window borders, so without a
        # GTK theme every GTK app -- Thunar, Brave's dialogs, lxappearance
        # itself -- comes up in raw light Adwaita against a black desktop.
        # lxappearance is the GUI that changes it.
        # Configuring the system without a desktop environment. TUI where one
        # exists, GUI only where it does not.
        wifitui # TUI: wifi -- the same 0.13.0 the reference machine runs
        # nmtui also ships with networkmanager, and covers wired and VPN.
        pulsemixer # TUI: audio devices, volume, default sink
        bluetuith # TUI: bluetooth pairing
        # No arandr: it writes xrandr lines, and there is no X server to
        # run them against. `wlr-randr' above is the equivalent, and the
        # line it prints goes in autostart.sh exactly as xrandr's did.
        lxappearance # GUI: GTK theme, icons, cursor, UI font

        # Graphite in place of Arc-Dark. Arc-Dark is a BLUE theme -- #383c4a
        # panels, a #5294e2 accent -- which was right beside Tokyo Night and
        # is wrong beside this one. Graphite's `default' variant is its grey
        # one (there is no "grey" in themeVariants; blue is what you get by
        # naming nothing), and the `black' tweak takes the backgrounds down
        # to #0F0F0F/#121212 against #E0E0E0 text -- close enough to
        # #151515/#b4b4b4 that a GTK dialog no longer announces itself.
        # `rimless' drops the border GTK draws around dialogs, which only
        # ever fought dwl's own.
        #
        # The accents it keeps (#F28B82, #FDD633, #81C995) are semantic --
        # error, warning, success -- and are the same concession foot makes
        # by keeping red: a monochrome desktop still has to be able to say
        # "this went wrong".
        (graphite-gtk-theme.override {
          themeVariants = [ "default" ];
          colorVariants = [ "dark" ];
          tweaks = [
            "black"
            "rimless"
          ];
        })

        # Papirus with GREY folders. The icon set is otherwise unchanged --
        # it is a full, coherent icon theme and redrawing one would be a
        # project -- but its default folders are a saturated blue, and on a
        # black desktop a file manager full of them is the one thing that
        # breaks the whole effect. `color' feeds papirus-folders at build
        # time, so this is still just the store path, with no activation
        # script and nothing written into $HOME.
        (papirus-icon-theme.override { color = "grey"; })
        # The pointer, and the one theme on this desktop that is not grey by
        # subtraction: Bibata-Modern-Ice is a WHITE cursor with a dark edge,
        # which is the emblem's colour and the only shape on screen that
        # cannot be lost in a #151515 field. What it replaces is the stock
        # `default' theme dwl fell back to -- a thin black arrow with a
        # one-pixel white outline, whose fill IS the background here.
        # dwl/config.h names it and dwl-cursor-*.diff is what lets it; the
        # GTK and dconf settings below name it again for toolkits that read
        # their own setting instead of XCURSOR_THEME.
        bibata-cursors
        adwaita-icon-theme # cursor fallback, and what GTK expects to exist
        qt6Packages.fcitx5-configtool # GUI: input methods and switch keys

        # nixpkgs dropped neofetch as unmaintained. hyfetch ships neowofetch,
        # the maintained fork, which reads the same ~/.config/neofetch/config.conf
        # -- so the greeting is the one from the reference machine, not a
        # different tool with a different config format.
        hyfetch

        # Doom Emacs and what `doom doctor' asks for. Language servers and
        # compilers are deliberately absent: `nix shell nixpkgs#rust-analyzer'
        # in the project that needs one beats installing every toolchain on
        # every machine.
        emacs
        git
        ripgrep
        fd
        cmake
        libtool
        gnumake
        pkg-config
        poppler-utils
        autoconf
        automake

        # the shim exo's helpers.rc points at (see below)
        footExoHelper
      ]
      ++ lib.optionals (cfg.extraPackages != [ ]) cfg.extraPackages;

    # No services.xserver at all. XWayland is compiled INTO dwl (see
    # nix/packages.nix) and dwl starts it on demand, so X clients still
    # run -- but nothing here needs an X server, a display manager that
    # launches one, or an xinitrc. The keyboard map that used to live in
    # services.xserver.xkb is now dwl/config.h's xkb_rules, and the key
    # repeat rates are repeat_delay/repeat_rate in the same file: the
    # compositor owns input on Wayland, and a second declaration here
    # could only disagree with it.
    #
    # Register the session instead. A display manager offers whatever it
    # finds in share/wayland-sessions, and this is the entry it reads:
    # Exec is the launcher at the top of this file, daemons and all.
    services.displayManager.sessionPackages = [
      # The whole application is parenthesised, and it has to be: inside a
      # list, `(f).overrideAttrs (x)' is TWO elements and not one call, so
      # without the outer parens the option gets handed a function and the
      # error names a type mismatch rather than a syntax problem.
      (
        (pkgs.writeTextFile {
          name = "dwl-session-desktop";
          destination = "/share/wayland-sessions/dwl.desktop";
          text = ''
            [Desktop Entry]
            Name=dwl
            Comment=dwm for Wayland
            Exec=${dwl-session}/bin/dwl-session
            Type=Application
          '';
          # providedSessions is what makes `defaultSession = "dwl"' legal:
          # NixOS asserts the named session is provided by some package in
          # this list, and the assertion fires at BUILD time, not at login.
        }).overrideAttrs
          (_: {
            passthru.providedSessions = [ "dwl" ];
          })
      )
    ];
    # NOT what selects the session under Ly, and it never was. nixpkgs'
    # Ly module (nixos/modules/services/display-managers/ly.nix) reads
    # defaultSession in exactly one place -- `auto_login_session', inside
    # `optionalAttrs dmcfg.autoLogin.enable' -- so with autologin off the
    # value never reaches /etc/ly/config.ini, and the generated file names
    # no session of any kind. What Ly starts is in the Ly block below.
    #
    # The declaration stays because it is still the correct one: it is what
    # the module's own assertion demands the moment autologin is turned on,
    # and what a second display manager would read. It is a default, not a
    # mechanism.
    services.displayManager.defaultSession = lib.mkDefault "dwl";

    # The portal. On X11 nothing needed one; on Wayland a screenshot, a
    # screen share or a GTK file chooser inside a Flatpak all go through
    # xdg-desktop-portal, and it picks its backend from XDG_CURRENT_DESKTOP
    # -- which dwl-session sets to "dwl" and imports into the systemd user
    # manager. wlr is the backend that knows the wlroots protocols dwl
    # implements (screencopy, ext-image-copy-capture); gtk is the fallback
    # that provides the file chooser, which wlr has no opinion about.
    xdg.portal = {
      enable = true;
      wlr.enable = true;
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
      config.dwl.default = lib.mkDefault [
        "wlr"
        "gtk"
      ];

      # wlr.enable alone generates an EMPTY ini, and an empty ini means
      # xdpw falls back to a chooser list that cannot run on this desktop.
      # screencast-chooser above records the whole measurement; the short
      # version is that a screen recording silently found no monitors.
      wlr.settings.screencast.chooser_type = "dmenu";
      wlr.settings.screencast.chooser_cmd = "${screencast-chooser}";
    };

    # The systemd user target dwl-autostart starts once the compositor is
    # up. Nothing in this module requires it, but it is the conventional
    # anchor a user service binds to with `PartOf=dwl-session.target', and
    # declaring it here means a host can add one without also having to
    # invent the target.
    systemd.user.targets.dwl-session = {
      description = "dwl compositor session";
      documentation = [ "man:systemd.special(7)" ];
      bindsTo = [ "graphical-session.target" ];
      wants = [ "graphical-session-pre.target" ];
      after = [ "graphical-session-pre.target" ];
    };

    # Ly is this desktop's display manager. The dwl.desktop registered
    # above is what Ly LISTS -- its Exec is dwl-session, the launcher at
    # the top of this file, daemons and all.
    #
    # Which entry Ly STARTS is a different question, and the answer is not
    # in this file. Ly keeps the last session per user, by INDEX, in
    # /etc/ly/save.txt (`save', default true; there is no `load' option in
    # 1.4.1), and its list opens with two entries of its own -- `shell',
    # then `xinitrc' -- before any desktop file it crawls, so here the
    # three indices are 0 shell, 1 xinitrc, 2 dwl (ly 1.4.1
    # src/main.zig:766-860, src/config/Config.zig:82-101; `xinitrc'
    # defaults to a non-null string, so that entry exists whether or not
    # ~/.xinitrc does).
    #
    # Two consequences, both read out of the same source:
    #
    #   * A user with no line in save.txt is seeded at index 0
    #     (main.zig:325) -- so the FIRST login on a fresh machine offers a
    #     bare bash shell on tty1, not this session, and the greeter's
    #     arrow keys are the only thing that changes it.
    #   * A user who ever picked the shell -- while debugging a compositor
    #     that crashed at login, say -- keeps it at every boot afterwards.
    #     A saved index is clamped to the list, never reset
    #     (main.zig:1119), so it also survives a session appearing or
    #     disappearing.
    #
    # At the screen that is indistinguishable from a broken session;
    # underneath it is trivial: dwl leaves no journal line, no process and
    # no core, because it was never started. Measured 2026-12-11 --
    # save.txt read `void:0', and the one child of the PAM session was
    # /run/current-system/sw/bin/bash with XDG_SESSION_TYPE=tty.
    #
    # mkDefault, so a host that sets this to false gets the other flow: a
    # TTY login and `dwl-session' by hand. There is nothing left for the
    # module to wire up in that case -- no X server to start, no xinitrc to
    # generate -- which is why the displayManagerEnabled helper the X11
    # branch needed is gone. hosts/vm.nix takes that path.
    services.displayManager.ly.enable = lib.mkDefault true;
    services.displayManager.ly.settings = {
      # The symbiote palette, same values as dwl/config.h and foot.ini.
      # Ly takes 0xAARRGGBB where the top byte is an ATTRIBUTE rather than
      # alpha: 0x01 is bold, which is why the upstream default error
      # colour is 0x01FF0000 and the rest are 0x00.
      bg = "0x00151515"; # the wallpaper's field
      fg = "0x00b4b4b4"; # the spider's abdomen
      border_fg = "0x008a8a8a"; # its inked edges, lifted to 5.29:1
      error_fg = "0x01c67777"; # the one non-grey, bold

      # ASCII on purpose. slstatus prints 年月日 and it is tempting to match
      # it, but Ly draws on the Linux console, whose font has no CJK -- the
      # greeter would show tofu before the compositor ever starts.
      clock = "%Y-%m-%d %H:%M";
    };

    # The lock screen's PAM stack. dmenu-session locks with swaylock, and
    # swaylock authenticates against the PAM service named "swaylock" --
    # the name is baked into the binary, exactly as "i3lock" was on the X11
    # branch. NixOS declares that service but gates it on this option, so
    # with the option off there is no /etc/pam.d/swaylock and PAM falls
    # through to /etc/pam.d/other, which is pam_warn + pam_deny: the screen
    # locks and the password is never even read.
    #
    # That is the same trap the X11 branch hit with i3lock, found there
    # with `pamtester i3lock void authenticate' denying without prompting
    # at all. The shape of the bug does not change with the display server,
    # so neither does the fix.
    #
    # Not mkDefault: a host that turns this off has a lock screen that
    # cannot be dismissed.
    security.pam.services.swaylock = { };

    # The virtual terminals. services.xserver.xkb above only reaches X, so
    # the TTYs stayed on the US map -- and with startx as the default login
    # flow, the password prompt is a TTY. br-abnt2 is kbd's own name for
    # this keyboard.
    console.keyMap = lib.mkDefault "br-abnt2";

    # A console font with Latin-1/Latin-2 coverage, so accented Portuguese
    # is readable at the Ly greeter and on a TTY. The kernel's built-in font
    # is ASCII, which is fine right up to the first "ç".
    console.font = lib.mkDefault "Lat2-Terminus16";

    # The console's sixteen colours, repainted.
    #
    # This is what makes Ly follow the theme, and it is not where anyone
    # would look for it. Ly 1.4.1 takes genuine 24-bit colour -- the
    # generated config really does say bg=0x00151515, fg=0x00b4b4b4 -- but
    # it draws on the Linux VT, and the VT has sixteen colours. The kernel
    # quantises every 24-bit SGR sequence down to one of them and then
    # renders that index out of the CURRENT palette. So the greeter came up
    # #000000 on #aaaaaa, the stock palette, with the configured values
    # thrown away in between. Measured: a screendump of the greeter was
    # 99.6 % #000000 and 0.4 % #aaaaaa, and not one pixel of #151515.
    #
    # Repainting the palette fixes it from the other end: the indices Ly's
    # colours land on now hold the symbiote values, so the greeter renders
    # in-theme without Ly knowing anything about it. Every TTY and every
    # boot message follows for free, which is the rest of the answer to
    # "the desktop is monochrome" -- a console is part of the desktop the
    # first time something goes wrong.
    #
    # Same sixteen as foot.ini, in the same order, so a program that draws
    # the same box on a TTY and in the terminal draws it the same way.
    console.colors = lib.mkDefault [
      "151515" # 0  black -- the field
      "c67777" # 1  red -- the only non-grey
      "d8d8d8" # 2  green -- "added", read as lighter
      "b4b4b4" # 3  yellow
      "a0a0a0" # 4  blue -- the dimmest printable grey, 6.98:1
      "c0c0c0" # 5  magenta
      "d0d0d0" # 6  cyan
      "e4e4e4" # 7  white
      "a0a0a0" # 8  bright black -- what every TUI dims with; NOT darker
      "d89090" # 9  bright red
      "ffffff" # 10 bright green
      "d8d8d8" # 11 bright yellow
      "b4b4b4" # 12 bright blue
      "d8d8d8" # 13 bright magenta
      "f0f0f0" # 14 bright cyan
      "ffffff" # 15 bright white
    ];

    # Bash: the user's interactive shell configuration (history, shopts,
    # the monochrome prompt, aliases, neofetch greeting). Injected
    # into every interactive bash via /etc/bashrc.
    programs.bash = {
      interactiveShellInit = builtins.readFile ../bash/bashrc;
      completion.enable = true;

      # NixOS's stock prompt, silenced. Both of these land in /etc/bashrc,
      # and promptInit is emitted AFTER interactiveShellInit -- so the stock
      # block reassigned PS1 over the prompt that bash/bashrc
      # sets, unconditionally, on every terminal where TERM is not "dumb".
      # The result was NixOS's green [user@host:dir]$ on a desktop where
      # everything else is the symbiote palette, and nothing in bash/bashrc could
      # have fixed it: the overwrite happens later in the same file.
      #
      # No such default exists on origin/artix either, which is where this
      # bashrc came from -- though it is no longer that file: `git ls-tree
      # origin/artix' has no bash/ at all (the imperative build deploys the
      # shell by hand), and the palette and the attribute vocabulary have
      # moved it a long way since. The one thing given up with promptInit is
      # the xterm title escape, which that prompt sets and this one never
      # did -- nor on Artix, so no terminal in this lineage has ever been
      # titled by the working directory.
      promptInit = "";

      # The same overwrite again, one option over, and it had been winning
      # since this branch began. enableLsColors DEFAULTS TO TRUE and emits
      # `eval "$(dircolors -b)"' into promptPluginInit, which /etc/bashrc
      # places AFTER interactiveShellInit -- so stock dircolors replaced the
      # LS_COLORS that bash/bashrc exports, on every shell, silently.
      #
      # Silently is the whole problem: the default database paints
      # directories 01;34 and symlinks 01;36, and the sixteen console
      # colours on this desktop map blue and cyan onto greys, so a listing
      # came out monochrome and plausible. Measured rather than guessed --
      # `echo ${#LS_COLORS}' in the test VM printed 1906 (the stock database)
      # where bash/bashrc sets a few hundred characters, and `ls --color
      # | cat -v' showed ^[[01;36m on a symlink that this desktop styles
      # with italics and no colour at all.
      enableLsColors = false;
    };

    # And a third time, in the same file, from a different option.
    #
    # `environment.shellAliases' carries NixOS defaults -- ls, ll and l --
    # and programs.bash emits them from the same template as promptInit and
    # promptPluginInit, which is to say AFTER bash/bashrc. So `ll' was
    # NixOS's `ls -l' and not this repo's `ls -lh --color=auto': the -h was
    # gone, and a listing printed 10485760 where it meant to print 10M.
    # (`ls' collided too and did not matter -- `--color=tty' is GNU ls'
    # synonym for `--color=auto' -- but it is dropped here anyway, so that
    # bash/bashrc is the only file in this repo that defines what `ls' is.)
    #
    # null and not a value: the generator filters nulls out
    # (programs/bash/bash.nix, `bashAliases'), so this REMOVES the default
    # rather than restating it somewhere it would drift from. The defaults
    # are mkDefault, so a plain null outranks them. `l' is NixOS's alone and
    # is left alone.
    environment.shellAliases = {
      ll = null;
      ls = null;
    };
    # NixOS defaults EDITOR to nano at the same priority. emacsclient reuses a
    # running daemon and falls back to a fresh emacs when there is none.
    environment.variables = {
      EDITOR = lib.mkForce "emacsclient -a emacs";
      DOOMDIR = "/etc/doom";
    };

    # The directory that name points at. A symlink into the store, rewritten
    # on every activation, which is what keeps the path `doom sync' bakes
    # from outliving the configuration it was built from -- see doomDir above.
    environment.etc."doom".source = doomDir;

    # Japanese input: fcitx5 + mozc.
    i18n.inputMethod = {
      # `type` alone is inert: without `enable` the module installs no
      # fcitx5, no mozc, and exports none of the input-method variables --
      # so nothing could ever type Japanese. (The option pair replaced the
      # old `i18n.inputMethod.enabled = "fcitx5"` string.)
      enable = true;
      type = "fcitx5";
      fcitx5.addons = with pkgs; [ fcitx5-mozc ];

      # The Wayland frontend, and the reason this line exists:
      #
      # nixpkgs' fcitx5 module otherwise exports GTK_IM_MODULE=fcitx and
      # QT_IM_MODULE=fcitx into environment.sessionVariables for every
      # session. On X11 that was the only way in. Under dwl it puts a
      # second input-method path in front of text-input-v3, which the
      # compositor already implements (dwl.c:964) and which GTK and Qt
      # speak natively on a Wayland backend.
      #
      # Not a theoretical conflict: the very first thing the test VM put on
      # screen was fcitx5's own notification, in Japanese, reporting that
      # GTK_IM_MODULE was set while the Wayland frontend was running and
      # advising that it be unset. Unsetting it in the session launcher
      # does not help, because /etc/profile has already exported it by the
      # time the launcher runs -- the fix has to be here, at the source.
      #
      # With this true the module sets XMODIFIERS only, which is what
      # XWayland clients need and what the launcher relies on.
      fcitx5.waylandFrontend = true;
    };
    # Seed configuration (rest on br keyboard, mozc on demand). Deployed
    # system-wide; fcitx5 copies/rewrites these into ~/.config on change.
    environment.etc."xdg/fcitx5/profile".source = ../fcitx5/profile;
    environment.etc."xdg/fcitx5/config".source = ../fcitx5/config;

    # Notification daemon settings (urgency levels, geometry, theme).
    environment.etc."xdg/dunst/dunstrc".source = ../dunst/dunstrc;

    # foot reads $XDG_CONFIG_HOME/foot/foot.ini first and then every
    # XDG_CONFIG_DIRS entry, so this is a default a user file can override
    # rather than something imposed -- the same arrangement as dunstrc.
    environment.etc."xdg/foot/foot.ini".source = ../foot/foot.ini;

    # tmux, with the reference machine's configuration: the symbiote palette,
    # C-Space as the prefix, vi copy-mode piping through wl-copy, Alt+hjkl and
    # Alt+1..9 for panes and windows. programs.tmux writes /etc/tmux.conf,
    # which tmux reads before anything in $HOME.
    #
    # One papercut: the file's own `bind r' reloads
    # $HOME/.config/tmux/tmux.conf, which nothing here creates -- on NixOS the
    # config is read-only and changes come from a rebuild, exactly like
    # $DOOMDIR. The binding is left as-is so tmux/tmux.conf stays byte
    # identical to the Arch/Artix build.
    programs.tmux = {
      enable = true;
      extraConfig = builtins.readFile ../tmux/tmux.conf;
    };

    # Thunar through its own NixOS module rather than as a bare package: the
    # module is what registers thunar's D-Bus services and loads the plugins.
    # A Thunar dropped into systemPackages -- which is what this module used
    # to do -- has no thumbnails, no trash and cannot mount removable media.
    programs.thunar = {
      enable = true;
      plugins = with pkgs; [
        # "Extract Here" / "Create Archive...". The plugin runs
        # <default archiver>.tap, looked up ONLY in its own
        # $out/libexec/thunar-archive-plugin (the path is compiled into the
        # .so). It ships taps for ark, engrampa and file-roller; xarchiver
        # ships its own, in xarchiver's store path, where the plugin never
        # looks -- so both entries failed with "Failed to determine tap
        # provider". Link it in. The tap calls `xarchiver' from PATH, which
        # the systemPackages entry above provides.
        (thunar-archive-plugin.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            ln -s ${xarchiver}/libexec/thunar-archive-plugin/xarchiver.tap \
              $out/libexec/thunar-archive-plugin/xarchiver.tap
          '';
        }))
        thunar-volman # removable media; moved out of xfce. in 26.05
      ];
    };
    services.gvfs.enable = true; # trash, mounting, network shares
    services.tumbler.enable = true; # thumbnails

    # Disks. udisks2 is what actually mounts them; gvfs and thunar-volman
    # are the front ends. No filesystem is declared anywhere in this
    # repository on purpose -- partitions belong to the installation, not to
    # a desktop module.
    services.udisks2.enable = true;

    # ...and this is what makes clicking a disk in Thunar work. udisks2
    # treats anything not hot-pluggable as "system internal", and that
    # polkit action defaults to auth_admin_keep -- so a fixed second drive
    # asks for a password on every login, where a USB stick does not. Let
    # wheel mount and unmount without the prompt; the mount itself still
    # goes through udisks2 (nosuid, nodev, /run/media/$USER/<label>).
    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if ((action.id == "org.freedesktop.udisks2.filesystem-mount-system" ||
             action.id == "org.freedesktop.udisks2.filesystem-mount" ||
             action.id == "org.freedesktop.udisks2.filesystem-unmount-others") &&
            subject.isInGroup("wheel") && subject.local && subject.active) {
          return polkit.Result.YES;
        }
      });
    '';

    # NO generic AppImage runner. `programs.appimage` used to install
    # appimage-run -- an FHS sandbox carrying the /usr/lib an AppImage
    # expects -- with `binfmt = true' so an executable .AppImage started
    # from a shell or a double click in Thunar. It is gone because its whole
    # purpose is to make a downloaded binary run from outside the store,
    # which is how nothing else here arrives. An AppImage worth keeping gets
    # wrapped into a package instead, the way nix/curseforge.nix and
    # nix/orca.nix do -- those use appimageTools.wrapType2 and never needed
    # this runner.
    #
    # It is NOT removed to save space, and the numbers are worth recording
    # because the obvious one is wrong. `nix path-info -S' reports a 1.4 GiB
    # closure for appimage-run, but `nix store diff-closures' across this
    # removal reports -7.0 MiB: the sandbox's rootfs references packages
    # this system already has, so almost none of that 1.4 GiB was its own.
    # Four paths leave the closure (appimage, appimage-run,
    # appimage-run-fhsenv, unit-systemd-binfmt.service).
    #
    # To run one ad hoc without bringing it back:
    #   nix run nixpkgs#appimage-run -- ./Foo.AppImage
    # GTK and Flutter AppImages also want libepoxy, which that stock sandbox
    # lacks; the override this module carried added it.

    # The same problem one layer down, for a plain ELF binary that was not
    # built by Nix -- something compiled on another distribution, or on this
    # machine before it was reinstalled.
    #
    # nix-ld answers /lib64/ld-linux-x86-64.so.2, which NixOS otherwise does
    # not have, so such a binary starts at all; but it hands the program only
    # the libraries listed here, and the stock list is libc, libstdc++, zlib,
    # openssl, curl and systemd. Anything with a window or a terminal UI dies
    # one step later with `error while loading shared libraries', naming
    # whichever of these it wanted first -- libgdk-3 for a Tauri app, libX11
    # for Blender, and so on.
    #
    # The list is long and costs almost nothing: every one of these is
    # already in this system's closure, because the desktop itself is GTK and
    # X11 and drags in the same GTK, cairo, pango, fontconfig, Xlib -- and
    # webkitgtk, which is what a Tauri binary links against. Measured against
    # the same system without it, this whole block plus the libepoxy override
    # above adds **238 KiB**: nix-ld itself and a symlink farm.
    #
    # Listing a direct dependency is enough. Each library found here carries
    # its own RUNPATH into the store, so its transitive dependencies resolve
    # without appearing in this list.
    programs.nix-ld = {
      enable = lib.mkDefault true;
      libraries = with pkgs; [
        # GTK and webkit: Tauri, Electron and anything GTK-based
        glib
        gtk3
        gdk-pixbuf
        cairo
        pango
        atk
        at-spi2-atk
        at-spi2-core
        harfbuzz
        webkitgtk_4_1
        libsoup_3
        dbus
        libepoxy

        # X11, and the extensions toolkits actually ask for
        libx11
        libxext
        libxrender
        libxi
        libxfixes
        libxcursor
        libxrandr
        libxcomposite
        libxdamage
        libxxf86vm
        libxcb
        libxkbcommon
        libxtst
        libxinerama
        libxscrnsaver
        libsm
        libice

        # OpenGL/Vulkan, and the Wayland stubs a binary may link even when
        # it ends up running under X
        libglvnd
        mesa
        libgbm
        libdrm
        vulkan-loader
        wayland
        libdecor

        # audio
        alsa-lib
        libpulseaudio

        # fonts and images
        fontconfig
        freetype
        libpng
        libjpeg

        # terminal UIs and the usual suspects
        ncurses
        readline
        sqlite
        nss
        nspr
        expat
        libxml2
        zlib
        openssl
        cups
        libnotify
      ];
    };

    # Preferred applications for exo-open, which is how Thunar opens a
    # terminal and how it runs anything marked "run in a terminal".
    #
    # Two things about this file are not what they look like.
    #
    # The values are *binary names*, not desktop-file ids: exo's fallback
    # feeds them straight to g_find_program_in_path. `brave-browser' was
    # therefore a dead entry -- the binary is `brave' -- and a bare `foot'
    # cannot be called the way exo calls it, hence foot-exo-helper above.
    #
    # And exo reads it from g_get_user_config_dir() only. Not
    # XDG_CONFIG_DIRS, so not /etc/xdg: this /etc copy is where the
    # content lives, and the tmpfiles rule below is what actually puts it
    # somewhere exo will look. Removing the ~/.config symlink and writing
    # a real file there overrides it; tmpfiles never touches a path that
    # already exists.
    environment.etc."xdg/xfce4/helpers.rc".text = ''
      TerminalEmulator=foot-exo-helper
      WebBrowser=brave
    '';

    systemd.user.tmpfiles.rules = [
      "L %h/.config/xfce4/helpers.rc - - - - /etc/xdg/xfce4/helpers.rc"
    ];

    # Thunar's custom actions -- which is where its "Open Terminal Here"
    # actually comes from; Thunar ships no such entry of its own. This one
    # lived only in the reference machine's home directory, so every fresh
    # install of this desktop had a file manager that could not open a
    # terminal. Unlike helpers.rc above, Thunar does search XDG_CONFIG_DIRS
    # for it, so /etc/xdg is enough and no tmpfiles rule is needed.
    environment.etc."xdg/Thunar/uca.xml".source = ../thunar/uca.xml;

    # Timezone. Was never set, so the system -- the test VM included -- ran
    # in UTC.
    time.timeZone = lib.mkDefault "America/Sao_Paulo";

    # Language: Japanese, falling back to English wherever a program has no
    # Japanese translation. That fallback is LANGUAGE, gettext's priority
    # list -- LANG alone would leave untranslated programs in the C locale
    # rather than in English.
    #
    # LC_TIME follows suit, which also matches the status bar: slstatus
    # already prints 年月日.
    #
    # This is the SYSTEM default -- the greeter, the TTYs, every systemd
    # service. `localectl set-locale' cannot change it, and no settings
    # panel can either: /etc/locale.conf is a symlink into the store. The
    # two switches that do work are the english specialisation below, which
    # moves the whole system, and dmenu-locale, which moves one user session
    # (see the launcher at the top of this file).
    i18n.defaultLocale = lib.mkDefault "ja_JP.UTF-8";
    #
    # The locales glibc generates, and therefore the whole list that
    # dmenu-locale can offer: the interface language is a choice between
    # these, made per session, with no rebuild.
    #
    # Measured rather than guessed -- the four below against these seven:
    # the locale archive goes 4.0 MiB -> 9.5 MiB. Generating every locale
    # glibc knows (`supportedLocales = [ "all" ]', 842 of them) costs
    # 222.4 MiB instead, which buys 835 languages nobody here reads.
    #
    # Fonts need nothing: `fc-list :lang=zh-cn' already answers
    # "Noto Sans CJK SC" from noto-fonts-cjk-sans below, and fr_CA and
    # it_IT are Latin, which Iosevka covers.
    i18n.supportedLocales = lib.mkDefault [
      "C.UTF-8/UTF-8"
      "ja_JP.UTF-8/UTF-8"
      "en_US.UTF-8/UTF-8"
      "pt_BR.UTF-8/UTF-8"
      "zh_CN.UTF-8/UTF-8" # Mandarin, simplified
      "fr_CA.UTF-8/UTF-8" # Canadian French
      "it_IT.UTF-8/UTF-8" # Italian
    ];
    i18n.extraLocaleSettings = lib.mkDefault {
      LANGUAGE = "ja:en";
    };

    # A whole second system in English, built alongside the Japanese one.
    # Both live in the store at once, so switching costs no rebuild and no
    # network: pick "english" in the boot menu, or
    #
    #   sudo /run/current-system/specialisation/english/bin/switch-to-configuration switch
    #
    # then log out and back in -- a running session keeps the environment it
    # started with. For one session only, none of this is needed:
    # `LANG=en_US.UTF-8 dwl-session' from a TTY is enough, because the locale
    # is already generated -- the launcher exports what it is given.
    #
    # Note this is the *interface* language. TYPING Japanese is fcitx5 + mozc
    # below, which toggles with a hotkey and needs no system change at all.
    specialisation.english.configuration = {
      i18n.defaultLocale = lib.mkForce "en_US.UTF-8";
      i18n.extraLocaleSettings = lib.mkForce { LANGUAGE = "en"; };
    };

    # System-wide GTK defaults. A user ~/.config/gtk-3.0/settings.ini -- which
    # is exactly what lxappearance writes -- overrides all of this.
    environment.etc."xdg/gtk-3.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=Graphite-Dark
      gtk-icon-theme-name=Papirus-Dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=32
      gtk-font-name=Sans 11
      gtk-application-prefer-dark-theme=1
      gtk-xft-antialias=1
      gtk-xft-hinting=1
      gtk-xft-hintstyle=hintmedium
    '';

    # GTK 4 reads its own settings.ini and ignores the GTK 3 one, so the
    # same values have to be stated twice. Not a copy for tidiness: without
    # this, a GTK 4 application comes up in light Adwaita while a GTK 3 one
    # beside it is dark, which is exactly what the file manager and the
    # fcitx5 configuration tool do.
    #
    # gtk-theme-name is honoured only by GTK 4 apps that are NOT libadwaita;
    # libadwaita ignores themes entirely and follows the colour-scheme
    # preference instead, which is what prefer-dark-theme sets here.
    environment.etc."xdg/gtk-4.0/settings.ini".text = ''
      [Settings]
      gtk-theme-name=Graphite-Dark
      gtk-icon-theme-name=Papirus-Dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=32
      gtk-font-name=Sans 11
      gtk-application-prefer-dark-theme=1
      gtk-xft-antialias=1
      gtk-xft-hinting=1
      gtk-xft-hintstyle=hintmedium
    '';

    # dconf defaults, and the reason they are here rather than the obvious
    # place.
    #
    # /etc/xdg/gtk-3.0/settings.ini above is correct and is kept, but it is
    # not sufficient and on this desktop it was not working: a GTK 3 window
    # in the test VM measured 63.6 % #2d2d2d and 16 % #353535 -- Adwaita's
    # dark greys -- when Graphite's are #0F0F0F and #121212. The theme was
    # installed (lxappearance listed it) and the file named it, and the
    # application still came up Adwaita with only the dark PREFERENCE
    # honoured. This is very likely not new: the X11 branch set the same
    # file and nobody caught it, because Arc-Dark and Adwaita-dark are both
    # "a dark window" at a glance, and only a palette this specific makes
    # the difference measurable.
    #
    # org.gnome.desktop.interface is the setting GTK 4, libadwaita and
    # xdg-desktop-portal all read, and it is what a desktop environment
    # would be setting. Declaring it here is the same gesture as the
    # settings.ini: a default, in a profile the user's own dconf writes
    # over, so lxappearance still wins.
    programs.dconf = {
      enable = true;
      profiles.user.databases = [
        {
          settings."org/gnome/desktop/interface" = {
            gtk-theme = "Graphite-Dark";
            icon-theme = "Papirus-Dark";
            cursor-theme = "Bibata-Modern-Ice";
            # mkInt32 and not a bare 32: every other value here is a string,
            # and a bare number is the one thing this attrset cannot take --
            # dconf writes GVariants, and nixpkgs refuses to guess between
            # i/u/x/t/n/q/y. org.gnome.desktop.interface declares cursor-size
            # as `i'. The error names seven constructors and not the schema,
            # so it reads like a nixpkgs problem rather than a typed one.
            cursor-size = lib.gvariant.mkInt32 32;
            font-name = "Sans 11";
            color-scheme = "prefer-dark";
          };
        }
      ];
    };

    # Qt had no theme at all on the X11 branch, and it showed: the only Qt
    # application installed is the fcitx5 configuration tool, and it opened
    # in default light Fusion. `gnome' is the platform theme that reads the
    # GTK settings above for fonts and the colour-scheme preference, and
    # adwaita-dark is the style; together they need no qt5ct, no Kvantum and
    # no second configuration file to keep in step.
    qt = {
      enable = true;
      platformTheme = "gnome";
      style = "adwaita-dark";
    };

    # Fonts: Iosevka Nerd Font everywhere in the configs; Noto CJK covers the
    # Japanese tag glyphs and status text; emoji for notifications.
    #
    # Noto Sans CJK is the interface font: it covers Latin and CJK in one
    # family, which a Japanese-first desktop needs everywhere and not just in
    # the tag names. WHICH face of it -- JP, SC, TC, HK, KR -- is decided per
    # session by the fontconfig rules below, from the locale dmenu-locale
    # wrote. That is also why the GTK font above is the generic `Sans' and
    # not a family by name: a pinned family is a pinned set of glyphs, and
    # fontconfig cannot steer what the application has already decided.
    fonts.packages = with pkgs; [
      nerd-fonts.iosevka
      # nerd-icons.el -- the icons in Doom's modeline, dashboard and dired --
      # looks up the family "Symbols Nerd Font Mono" by that exact name. A
      # patched Iosevka does not answer to it: nerd-fonts.iosevka installs
      # "Iosevka Nerd Font", so `doom doctor' reported the symbols font
      # missing and every icon fell back to tofu.
      nerd-fonts.symbols-only
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
    ];
    fonts.fontconfig.defaultFonts = {
      monospace = [
        "Iosevka Nerd Font Mono"
        "Noto Sans Mono CJK JP"
      ];
      sansSerif = [ "Noto Sans CJK JP" ];
      serif = [ "Noto Serif CJK JP" ];
      emoji = [ "Noto Color Emoji" ];
    };

    # Han unification, and the one thing dmenu-locale cannot fix by itself.
    #
    # 国, 漢, 直: Japanese and Simplified Chinese write these with the same
    # Unicode codepoints and different strokes. A font answers for one of
    # them -- Noto Sans CJK ships JP, SC, TC, HK and KR as separate faces of
    # one family precisely because the glyphs differ -- so a zh_CN session
    # rendered through the JP face is Chinese text in Japanese handwriting.
    # Measured before this block existed:
    #
    #   LANG=zh_CN.UTF-8 fc-match sans-serif  ->  Noto Sans CJK JP
    #
    # fontconfig already knows which language is being rendered:
    # FcDefaultSubstitute() fills `lang' in from LC_CTYPE, which is what
    # dmenu-locale sets. So the rule is keyed on it, and it follows the
    # session with no rebuild and nothing else to configure.
    #
    # Two things about the shape of these rules, both of them found by
    # measuring a build rather than by reading the DTD:
    #
    #   * The test is on `Noto Sans CJK JP', NOT on `sans-serif'. By the
    #     time a conf.d file numbered 99 is read, the generic alias is gone
    #     from the pattern -- 52-nixos-default-fonts.conf (which is what
    #     defaultFonts above compiles to) has already resolved it to the
    #     concrete face. A rule testing the generic never fires, silently.
    #     So these divert the default rather than competing with it, which
    #     also means defaultFonts stays the single place the default lives.
    #   * The last rule has no family test and appends WEAKLY. That is the
    #     one that reaches dwl's bar and foot: they ask for Iosevka Nerd Font
    #     and fall back per missing glyph through fcft, which runs
    #     FcConfigSubstitute + FcDefaultSubstitute before FcFontSort
    #     (fcft.c:561-570), so the pattern carries the session's lang and the
    #     sorted list is the fallback chain. Appended and weak, so
    #     Iosevka still wins for Latin and only the CJK fallback is steered;
    #     a prepend would replace the terminal font outright.
    #
    # Another CJK language means another block in the same shape -- TC for
    # zh_TW, HK for zh_HK, KR for ko_KR -- and the locale in
    # i18n.supportedLocales to go with it.
    #
    # NOT fonts.fontconfig.localConf: that option writes
    # /etc/fonts/local.conf, which fontconfig's own 51-local.conf pulls in
    # at position 51 -- BEFORE the defaults at 52. confPackages is the
    # supported way past them.
    fonts.fontconfig.confPackages = [
      (pkgs.writeTextFile {
        name = "fc-99-suckless-cjk-lang";
        destination = "/etc/fonts/conf.d/99-suckless-cjk-lang.conf";

        # fontconfig skips a malformed conf file and carries on: one
        # "Fontconfig error: not well-formed" on a stderr nobody is reading,
        # and every rule below silently stops applying -- including the ones
        # that were working. That is how it happened here: a "--" inside an
        # XML comment, which XML forbids, took the whole file out and sent
        # zh_CN back to the JP faces. xmllint at build time instead, so
        # `nix flake check' refuses the typo rather than the desktop
        # absorbing it.
        checkPhase = "${pkgs.libxml2}/bin/xmllint --noout $target";

        text = ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
          <fontconfig>
            <!-- Simplified Chinese: the SC faces in place of the JP ones. -->
            <match target="pattern">
              <test name="lang" compare="contains"><string>zh-cn</string></test>
              <test name="family"><string>Noto Sans CJK JP</string></test>
              <edit name="family" mode="assign" binding="strong"><string>Noto Sans CJK SC</string></edit>
            </match>
            <match target="pattern">
              <test name="lang" compare="contains"><string>zh-cn</string></test>
              <test name="family"><string>Noto Serif CJK JP</string></test>
              <edit name="family" mode="assign" binding="strong"><string>Noto Serif CJK SC</string></edit>
            </match>
            <match target="pattern">
              <test name="lang" compare="contains"><string>zh-cn</string></test>
              <test name="family"><string>Noto Sans Mono CJK JP</string></test>
              <edit name="family" mode="assign" binding="strong"><string>Noto Sans Mono CJK SC</string></edit>
            </match>

            <!-- ...and the per-glyph fallback in dwl's bar and foot. -->
            <match target="pattern">
              <test name="lang" compare="contains"><string>zh-cn</string></test>
              <edit name="family" mode="append_last" binding="weak"><string>Noto Sans CJK SC</string></edit>
            </match>

            <!-- French, and a different bug with the same symptom. In a
                 fr_CA session a Han character fell through to Unifont,
                 whose bitmap-era glyphs next to Iosevka are unmistakable:

                   LC_ALL=fr_CA fc-match 'Iosevka Nerd Font:charset=56fd'
                     -> Unifont

                 The cause is not family order. Unifont claims EVERY
                 language, and Noto Sans CJK JP claims it, pt, en, ja and
                 zh-cn, but not fr: fontconfig's fr.orth wants
                 U+0178 (Y with diaeresis) and U+02BC (modifier apostrophe)
                 and the face has neither. So for lang=fr the CJK face
                 loses the language comparison and Unifont wins it. French
                 is the only one of the six locales here that this hits;
                 the others were measured and tie.

                 binding="strong" is the whole fix. A weak append cannot
                 outrank a language penalty; tried, and it left Unifont
                 in place AND dropped sans-serif to DejaVu Sans. Strong
                 outranks it, and nothing else moves: Latin in a French
                 terminal is still Iosevka, Y-diaeresis and the apostrophe
                 included, and the other five locales are unchanged
                 character for character. -->
            <match target="pattern">
              <test name="lang" compare="contains"><string>fr</string></test>
              <edit name="family" mode="append_last" binding="strong"><string>Noto Sans CJK JP</string></edit>
            </match>
          </fontconfig>
        '';
      })
    ];

    # Backlight access for the video/input groups (brightnessctl +
    # brightness-notify). Add your user to those groups!
    services.udev.extraRules = backlightUdevRules;

    # CPU profile switching for dmenu-cpupower (Super+p).
    services.power-profiles-daemon.enable = lib.mkDefault true;
    # power-profiles-daemon learns AC-or-battery from UPower alone
    # (org.freedesktop.UPower "OnBattery", proxied with DO_NOT_AUTO_START)
    # and never from /sys. Without it `balanced' is balance_performance on
    # battery too, and `configure-battery-aware' is a switch wired to
    # nothing; wireplumber and the browsers ask the same name and log its
    # absence at every login. UPower's own contribution is a critical
    # action 20 s after 2 % on battery: HybridSleep, falling through to
    # Hibernate and then PowerOff wherever logind cannot do the first two
    # (a host with no resume device gets the power-off). Its low and
    # critical levels, 20 and 5 %, are the ones battery-notify already uses.
    services.upower.enable = lib.mkDefault true;

    # Bluetooth stack (pairing tools: bluetoothctl, bluetuith,
    # blueman-manager). services.blueman is what registers
    # blueman-mechanism, the privileged half; blueman as a bare package --
    # which is what this module used to install -- has no way to pair or
    # trust a device. The service brings its own copy, so blueman is no
    # longer in the package list above.
    hardware.bluetooth.enable = lib.mkDefault true;
    services.blueman.enable = lib.mkDefault true;

    # Audio: pamixer/pactl talk PulseAudio; PipeWire implements it.
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    # Speech synthesis: off, said out loud.
    #
    # nixpkgs turns this on for us. `services.speechd.enable' is
    # `lib.mkDefault true' in nixos/modules/services/misc/graphical-desktop.nix,
    # which every graphical configuration imports, so the desktop inherits a
    # screen reader back end it never asked for.
    #
    # What turning it off is worth, measured rather than guessed: the system
    # closure goes 22.4 GiB -> 21.7 GiB, and `nix store diff-closures' names
    # the 699 MiB that leave -- mbrola-voices 644.7 MiB, speech-dispatcher
    # 28.9 MiB, espeak-ng 18.6 MiB, picotts 6.8 MiB, then dotconf, sonic,
    # pcaudiolib, pyxdg, alsa-plugins and the mbrola binaries. (The
    # speech-dispatcher path alone reports a 1.2 GiB *closure* under
    # `nix path-info -Sh'; the difference is glibc and the rest of the base,
    # which the desktop keeps either way. 699 MiB is the honest number.)
    #
    # Nothing here consumes it: no Orca, no at-spi client that speaks, and
    # the only binaries it puts on PATH are `spd-conf' and `spd-say'. (The
    # `orca' in ~/.config is a different program entirely.)
    #
    # Declared false rather than left alone because an inherited default is
    # how a decision comes back: the next person to read this file should
    # find the choice, not the absence of one. Flip it to true if a screen
    # reader is ever wanted -- that is a real need, and it is cheap to say.
    #
    # Plain `false', not `lib.mkDefault false', and that is not a slip. Both
    # definitions would then sit at priority 1000 and the module system
    # refuses to pick: "The option `services.speechd.enable' has conflicting
    # definition values". Overriding an upstream mkDefault needs a stronger
    # priority, and a bare value (100) is the weakest one that is strong
    # enough -- `lib.mkForce' would also work and would additionally stop any
    # host from saying otherwise, which is not the intent.
    services.speechd.enable = false;

    networking.networkmanager.enable = true;
  };
}
