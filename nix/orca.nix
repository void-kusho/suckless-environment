# Orca -- Stably's Electron IDE for parallel agentic development, from
# upstream's own AppImage.
#
# WHY A DERIVATION AND NOT A PACKAGE NAME: `nix eval nixpkgs#orca' answers
# the GNOME screen reader, version 50.3, which is a different program that
# happens to share the name. The IDE is not in nixpkgs at all -- neither in
# the pinned nixos-26.05 nor in the nixos-unstable this flake also carries
# -- and stablyai publishes Linux builds as an AppImage, a .deb and an .rpm
# and nothing else. Fetching one and wrapping it is the only declarative
# route, exactly as with ./curseforge.nix.
#
# The pname is `orca-ide', which is what upstream names its own .desktop
# file, its icon and its binary inside the image. Keeping that name means
# this can never collide with nixpkgs' `orca' if the screen reader is ever
# installed beside it.
#
# BUMPING IT: upstream's electron-updater manifest is a release asset,
# https://github.com/stablyai/orca/releases/download/v<version>/latest-linux.yml
# and its `version:' field is the current release. Put it in `version'
# below; nix will then tell you the hash it wanted.
#
# THE HASH, checked twice. That same manifest publishes a sha512 for the
# AppImage, and `nix store prefetch-file' on the URL below produced a file
# whose sha512 is byte-for-byte that value:
#
#   1Wx97c/sgmBtXYI2n/btvlp+9R3q0Qphog4gedXsPQ+sMPFmFmc4lBU5x52U068LbsRLpZ99PAyRyhsWb4fKYA==
#
# at 285633504 bytes, the size the manifest states. So the digest below is
# not merely "what the server served once": it matches what the publisher
# says it built.
#
# UNFREE: Stably ships a proprietary binary with no licence file beyond
# Electron's and Chromium's. allowUnfree is already set in
# hosts/nixos-btw/default.nix; a host without it will refuse this.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "orca-ide";
  version = "1.4.301";

  src = fetchurl {
    url = "https://github.com/stablyai/orca/releases/download/v${version}/orca-linux.AppImage";
    hash = "sha256-c1S/bB4yYZOJls78qynT+O5NEcolBQd3YqNReUuf2TA=";
  };

  # The same AppImage unpacked, for the .desktop file and the icons:
  # wrapType2 installs the runnable binary and nothing else.
  contents = appimageTools.extractType2 { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${contents}/${pname}.desktop -t $out/share/applications

    # Upstream's Exec is `AppRun', which exists only inside the image that
    # was just extracted away.
    #
    # --no-sandbox is NOT cosmetic here and it is not upstream's flag: the
    # image carries its own chrome-sandbox, and Chromium's SUID sandbox
    # helper refuses to run unless that file is setuid root. A store path
    # cannot be, so without this flag the IDE dies at startup with
    # "The SUID sandbox helper binary was found, but is not configured
    # correctly". Every Electron AppImage in nixpkgs carries the same flag
    # for the same reason.
    substituteInPlace $out/share/applications/${pname}.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=${pname} --no-sandbox'

    cp -r ${contents}/usr/share/icons $out/share/icons
  '';

  meta = {
    description = "IDE for parallel agentic development";
    homepage = "https://github.com/stablyai/orca";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
