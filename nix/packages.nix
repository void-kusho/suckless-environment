# All tools of this environment as Nix derivations, built from the
# vendored sources in this repository (each uses its own Makefile and the
# customized config.h sitting next to it).
#
# Standalone usage:
#   nix-build nix/packages.nix -A st        # build one tool
#   nix-build nix/packages.nix -A dwm --no-out-link && ls result/bin

{
  pkgs ? import <nixpkgs> { },
}:

let
  mkSuckless = pkgs.callPackage ./lib.nix { };
in

{
  dwm = mkSuckless {
    name = "dwm";
    version = "6.8";
    src = ../dwm;
    buildInputs = with pkgs; [
      libx11
      libxinerama
      libxft # pulls in Xrender
      fontconfig # included directly by drw.c
      freetype # included directly by drw.c
    ];
  };

  # The compositor. Unlike the X11 tools, dwl generates Wayland protocol
  # headers at build time, so it needs wayland-scanner and the protocol XML
  # on top of the usual compiler inputs.
  #
  # Paths: dwl's Makefile reads MANDIR and DATADIR, not dwm's MANPREFIX --
  # and DATADIR is not cosmetic, it is where share/wayland-sessions/dwl.desktop
  # lands, which is the file a display manager reads to offer the session at
  # all. nix/lib.nix passes PREFIX; the rest is here.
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
      # XWayland. st is gone from this branch, but Brave, Steam and every
      # AppImage that has not learned Wayland still land here.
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

  dmenu = mkSuckless {
    name = "dmenu";
    version = "5.4";
    src = ../dmenu;
    buildInputs = with pkgs; [
      libx11
      libxinerama
      libxft
      fontconfig
      freetype
    ];
  };

  st = mkSuckless {
    name = "st";
    version = "0.9.3";
    src = ../st;
    nativeBuildInputs = with pkgs; [
      pkg-config # config.mk queries pkg-config for imlib2/fonts/harfbuzz
      ncurses # provides `tic`, used to compile st.info
    ];
    buildInputs = with pkgs; [
      libx11
      libxft
      libxrender # kitty-graphics patch links -lXrender
      imlib2 # kitty-graphics patch (graphics.c)
      harfbuzz # ligatures patch (hb.c)
      fontconfig
      freetype
    ];
    preInstall = ''
      # The Makefile compiles st.info with `tic` during install. Redirect
      # it into our own output instead of $HOME.
      mkdir -p $out/share/terminfo
      export TERMINFO=$out/share/terminfo
    '';
    postInstall = ''
      # st sets TERM=st-256color, so at runtime it must be able to find
      # its own terminfo entry.
      wrapProgram $out/bin/st --set TERMINFO $out/share/terminfo
    '';
  };

  slstatus = mkSuckless {
    name = "slstatus";
    version = "1.1";
    src = ../slstatus;
    buildInputs = with pkgs; [ libx11 ];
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
