# All tools of this environment as Nix derivations, built from the
# vendored sources in this repository (each uses its own Makefile and the
# customized config.h sitting next to it).
#
# Standalone usage:
#   nix-build nix/packages.nix -A dwl       # build one tool
#   nix-build nix/packages.nix -A slstatus --no-out-link && ls result/bin

{
  pkgs ? import <nixpkgs> { },
}:

let
  mkSuckless = pkgs.callPackage ./lib.nix { };
in

{
  # The compositor. dwl generates its Wayland protocol headers at build
  # time, so it needs wayland-scanner and the protocol XML on top of the
  # usual compiler inputs.
  #
  # Paths: dwl's Makefile reads MANDIR and DATADIR rather than the MANPREFIX
  # the suckless X11 Makefiles used, and DATADIR is not cosmetic -- it is
  # where share/wayland-sessions/dwl.desktop lands, which is the file a
  # display manager reads to offer the session at all. nix/lib.nix passes
  # PREFIX; the rest is here.
  dwl = mkSuckless {
    name = "dwl";
    version = "0.9";
    src = ../dwl;
    structuredAttrs = true;
    nativeBuildInputs = with pkgs; [
      pkg-config
      wayland-scanner
    ];
    buildInputs = with pkgs; [
      wayland
      wayland-protocols
      wlroots_0_20 # dwl 0.9 builds against 0.20.x; 0.19 is for dwl 0.8
      libinput
      libxkbcommon
      pixman # the bar patch draws through it
      fcft # ...and shapes text with it
      libdrm
      # XWayland. No X11 client of this repository's own is left, but Brave,
      # Steam and every AppImage that has not learned Wayland still land here.
      xwayland
      libx11
      libxcb
      libxcb-wm
    ];
    extraMakeFlags = [
      "PKG_CONFIG=${pkgs.stdenv.cc.targetPrefix}pkg-config"
      "WAYLAND_SCANNER=wayland-scanner"
      "MANDIR=${placeholder "out"}/share/man"
      "DATADIR=${placeholder "out"}/share"
      ''XWAYLAND="-DXWAYLAND"''
      ''XLIBS="xcb xcb-icccm"''
    ];
  };

  slstatus = mkSuckless {
    name = "slstatus";
    # NOT the 1.1 release. The vendored tree is upstream master at
    # 614c275 ("license: bump copyright year", 2026-02-12), ten commits
    # past the 1.1 tag, and suckless has cut no release since -- master's
    # own config.mk still says `VERSION = 1.1', which is why `slstatus -v'
    # prints 1.1 and why nothing here contradicts upstream by saying so.
    # This attribute is Nix metadata, not the Makefile's VERSION (lib.nix
    # only inherits it), so it is free to be the honest one.
    #
    # Identified by reversing both patches in slstatus/patches/ off the
    # vendored tree and diffing the result against every commit from the
    # 1.1 tag to master: 614c275 is the only one that matches, exactly,
    # across every file upstream owns.
    version = "1.1-unstable-2026-02-12";
    src = ../slstatus;
    # No buildInputs. Upstream links -lX11 for the XStoreName branch that
    # wrote the status onto an X root window; patches/slstatus-nox11-*.diff
    # removes that branch, because there is no X server here to hold a root
    # window and `-s' (stdout, into dwl's bar) was the only reachable mode.
    buildInputs = [ ];
  };

  # Custom C utilities: battery-notify, brightness-notify, dmenu-session,
  # dmenu-cpupower, dmenu-clip, dmenu-clipd. Built by utils/Makefile.
  utils = mkSuckless {
    name = "suckless-utils";
    version = "1.0";
    src = ../utils;
    # No buildInputs at all on this branch. dmenu-clipd was the only util
    # that linked anything beyond libc, and it watched the X11 selection
    # through XFixes; it now execs `wl-paste --watch', so the X libraries
    # are gone and nothing replaced them -- wl-clipboard is a runtime
    # dependency, not a link-time one.
    buildInputs = [ ];

    # `make test' runs here, so `nix flake check' covers the three suites in
    # utils/tests rather than trusting that someone ran them by hand. They
    # need no X and no display: test-dmenu drives the pipe protocol and
    # expects the NULL that a dmenu with nowhere to draw returns.
    doCheck = true;
  };
}
