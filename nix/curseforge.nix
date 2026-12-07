# The CurseForge desktop app, from upstream's own AppImage.
#
# WHY A DERIVATION AND NOT A PACKAGE NAME: CurseForge is not in nixpkgs.
# `grep -ril curseforge' over the whole of pkgs/ -- both the pinned
# nixos-26.05 and the nixos-unstable this flake also carries -- returns
# nothing at all. Overwolf ships Linux builds as an AppImage and a .deb and
# nothing else, so the only declarative route is to fetch one and wrap it.
#
# WHY wrapType2 AND NOT THE AppImage SUPPORT ALREADY IN nix/module.nix:
# `programs.appimage' with binfmt already runs a .AppImage on a double
# click, but only one sitting in the user's home -- downloaded by hand,
# outside the store, outside the gate and outside any rollback.
# appimageTools.wrapType2 unpacks the same file into the store and runs it
# in an FHS sandbox, which is what makes this an entry in home.packages
# instead of a file in ~/Downloads. It also drops the fuse2 dependency the
# Arch package carries: nothing is mounted at runtime because the squashfs
# is already extracted at build time.
#
# BUMPING IT: upstream publishes the current version as a one-line
# `version:' field at
# https://curseforge.overwolf.com/electron/linux/latest-linux.yml
# Put it in `version' below; nix will then tell you the hash it wanted.
#
# THE HASH is the one byte-for-byte check available here. The AUR's
# curseforge-appimage PKGBUILD pins sha256
# 3921b9bc7998eb9e25b9a1c2fb480a6f405d8f19e7d35db3fab1aa5f9317e34c for this
# same file, and `nix store prefetch-file' answered the same digest -- so
# two unrelated parties agree on what Overwolf served.
#
# UNFREE: Overwolf's EULA, not a free licence. allowUnfree is already set in
# hosts/nixos-btw/default.nix; a host without it will refuse this.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "curseforge";
  version = "1.328.0-43478";

  src = fetchurl {
    url = "https://curseforge.overwolf.com/electron/linux/CurseForge-${version}.AppImage";
    hash = "sha256-OSG5vHmY654luaHC+0gKb0Bdjxnn012z+rGqX5MX40w=";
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
    # was just extracted away. --no-sandbox is upstream's own flag and
    # stays: Electron's setuid sandbox helper cannot work from the store.
    substituteInPlace $out/share/applications/${pname}.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=${pname}'

    cp -r ${contents}/usr/share/icons $out/share/icons
  '';

  meta = {
    description = "Mod manager and launcher for Minecraft and World of Warcraft";
    homepage = "https://www.curseforge.com/download/app";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
