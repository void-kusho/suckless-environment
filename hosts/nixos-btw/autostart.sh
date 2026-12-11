#!/usr/bin/env bash
#
# ~/.config/suckless/autostart.sh — machine-specific session setup for
# nixos-btw. Persisted declaratively: this file is installed into the user's
# home by the `suckless-autostart' activation script in ./default.nix, so
# edit THIS copy and rebuild — the one in ~/.config is overwritten.
#
# Sourced by dwl-autostart, which dwl runs through its -s flag once the
# compositor is up and WAYLAND_DISPLAY is set. That is later than on the
# X11 branch, where this ran before the window manager started: wlr-randr
# is a Wayland client and there is nothing for it to talk to until dwl
# exists. Anything here is this machine's state, which is why it belongs to
# the host and never to nix/module.nix.

# --- Monitors (reference layout) ---
#   eDP-1 1920x1080@59.997  at 0,0     (internal, its only mode)
#   DP-1  1920x1080@180.003 at 1920,0  (external, with adaptive sync)
#
# dwl/config.h declares the POSITION of each output (its monrules carry
# x/y) and, through patches/dwl-adaptive-sync-*.diff, whether the output
# runs at a variable refresh rate. What config.h has no field for is the
# MODE: createmon() always takes wlr_output_preferred_mode(). So the modes
# are set here, which is the same division of labour the X11 branch had
# between config.h and xrandr.
#
# Adaptive sync is deliberately NOT set here: wlr-randr 0.5.0 has no flag
# for it at all. Passing --adaptive-sync makes wlr-randr exit on an
# unrecognised option, and because this file is sourced the whole hook dies
# with it — the monitors would be left at their preferred modes and the
# pointer would never move. That is why it lives in config.h.
#
# The guard keeps the internal panel intact on laptop-only sessions, when
# no DP-1 cable is attached.
#
# The REFRESH RATE IS MATCHED EXACTLY, in mHz, and that is not a detail:
# wlr-randr 0.5.0 compares the parsed rate against the mode's refresh with
# no tolerance whatever. `@180Hz' is 180000 mHz, this panel's mode is
# 180003, and the answer is `unknown mode: 1920x1080@180Hz' with status 1 —
# measured, not guessed, along with `@180.003Hz' succeeding. Round numbers
# are the wrong guess here; read the rate out of `wlr-randr' and copy it.
#
# eDP-1 is given NO --mode at all. It advertises exactly one, 59.997002 Hz,
# which is already preferred and current, so there is nothing to select —
# and asking for the plausible `@60Hz' is precisely the error above.
#
# Both outputs share ONE invocation on purpose, so the layout moves in a
# single atomic commit rather than flashing through an intermediate one.
# The cost is that a bad mode on either output abandons the whole command
# and BOTH keep their preferred modes: that is how DP-1 came to sit at
# 60 Hz while this file claimed to set 180: the eDP-1 half failed first and
# took the DP-1 half with it, silently, because nothing reads the status.
if wlr-randr | grep -q '^DP-1 '; then
  if ! wlr-randr --output eDP-1 --pos 0,0 \
                 --output DP-1 --mode 1920x1080@180.003Hz --pos 1920,0; then
    # Not fatal — the session is perfectly usable at the preferred modes —
    # but it must not fail silently a second time.
    echo "autostart: monitor layout failed; outputs left at preferred modes" >&2
  fi

  # Pointer onto the right-hand monitor, so dwl selects it at startup:
  # run() picks selmon with xytomon(cursor->x, cursor->y) (dwl.c:2639).
  #
  # This is a deliberate over-move and not a coordinate. xdotool could warp
  # to an absolute 2880x540; wlrctl drives the virtual-pointer protocol,
  # which dwl implements (dwl.c:2997), and `pointer move' there is
  # RELATIVE displacement only — there is no absolute form in wlrctl 0.2.2.
  # Asking for 5000 pixels of rightward motion from any starting point
  # lands against the right edge of the layout, because the compositor
  # clamps the cursor to it, and that edge is DP-1. The exact number does
  # not matter as long as it exceeds the layout's width.
  wlrctl pointer move 5000 0
fi

# Adaptive sync, honestly: config.h asks for it on DP-1, and wlroots grants
# it only while that output alone is presenting. With both monitors lit,
# DP-1 runs a fixed 180 Hz — the same single-CRTC limitation the X11 branch
# recorded for `vrr on'. The declaration is still correct; it simply does
# nothing until eDP-1 is off, which ./default.nix's `monitor' script is
# for.
