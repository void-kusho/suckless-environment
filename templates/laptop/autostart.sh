#!/usr/bin/env bash
#
# ~/.config/suckless/autostart.sh — machine-specific session setup.
#
# Installed into the user's home by the `suckless-autostart' activation
# script in configuration.nix, so the layout is declarative even though the
# file itself lives in $HOME. Edit THIS file, not the copy in ~/.config:
# that one is overwritten on every switch.
#
# Sourced by dwl-autostart, which dwl runs through its -s flag once the
# compositor is up. That is the only moment this CAN run: wlr-randr is a
# Wayland client, and before dwl there is no compositor for it to talk to.
#
# Nothing below is required. An empty file is a valid answer.

# --- Monitors ---
#   eDP-1 1920x1080@60  at 0,0     (internal)
#   DP-1  1920x1080@180 at 1920,0  (external)
#
# `wlr-randr' with no arguments lists the real names, modes and refresh
# rates. There is no arandr here — it writes xrandr lines and there is no X
# server to run them against.
#
# Only the MODE belongs in this file. The POSITION of each output is
# declared in dwl/config.h's monrules, and so is adaptive sync; dwl reads
# both at startup, before this runs. Setting a position here as well works,
# but then two files disagree about the same fact.
#
# The guard is what makes one file work in both places: with no external
# monitor attached, the internal panel is left at its preferred mode.
if wlr-randr | grep -q '^DP-1 '; then
  wlr-randr --output eDP-1 --mode 1920x1080@60Hz --pos 0,0 \
            --output DP-1 --mode 1920x1080@180Hz --pos 1920,0

  # Pointer onto the right-hand monitor, so dwl selects it at startup and
  # the first dmenu and the first window land where you are looking.
  #
  # A deliberate over-move, not a coordinate: wlrctl speaks the
  # virtual-pointer protocol, whose motion is RELATIVE, so there is no
  # absolute form to ask for. 5000 pixels rightward from anywhere lands on
  # the right edge of the layout because the compositor clamps there. Any
  # number wider than the layout does the same job.
  wlrctl pointer move 5000 0
fi
