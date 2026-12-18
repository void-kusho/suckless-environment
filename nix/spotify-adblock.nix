# The official Spotify client with abba23/spotify-adblock preloaded.
#
# WHAT IT IS: a 90-line Rust cdylib that wraps `cef_urlrequest_create' --
# the one function Spotify's embedded Chromium calls to start any HTTP
# request -- and returns a null request for every URL that matches the
# denylist. The client is not patched, nothing is injected into its UI, and
# no account state is touched: the five requests that fetch an ad slot, ask
# the ad scheduler what to play next and report telemetry simply never
# leave the machine, so the player has no ad to play and goes on to the
# next track.
#
# WHY IT REPLACED SPOTUBE: Spotube was the other answer to the same
# question -- a third-party client that streams the audio from YouTube
# after reading the metadata from Spotify. It cost a vendored prebuilt
# package, a bundled JVM, an LD_LIBRARY_PATH list that had to be
# re-derived after every upgrade, and a wrapper script that unmapped an X
# window to uncover its own login page. This is the official client, from
# nixpkgs, plus one library and one config file.
#
# ON "DOES NOT WORK WITH THE SNAP PACKAGE", which is upstream's first
# note: that is about running Spotify *as a snap* -- confined, with snapd's
# own loader and libraries, where LD_PRELOAD does not survive. It is not
# about where the bytes came from. `pkgs.spotify' unsquashfs's the snap and
# patchelfs the binary into an ordinary dynamically linked executable with
# a store RUNPATH, so the preload applies the way it does on the Debian
# package upstream recommends. Verified on this machine, not assumed: with
# the wrapper on, the log below prints the red `[-]' lines.
#
# THE PIN IS A COMMIT, NOT A TAG, and that is the point. Every tag up to
# v1.1.1 carried an ALLOWLIST as well -- 80-odd patterns naming every host
# Spotify is allowed to reach, with everything else dropped. That design
# breaks from the outside: when Spotify moved a CDN or a websocket
# subdomain, the new host was not in the list, and podcasts or the Discord
# presence stopped working with no ad-blocking reason at all. Upstream
# deleted the allowlist on 2026-08-14 (commit 45747b6, released as 1.2.0
# but not tagged yet) and kept the denylist alone, which cannot break what
# it does not name. Pin forward to the tag once there is one past v1.1.1.
#
# THE CONFIG FILE IS NOT OPTIONAL. src/config.rs ends in
# `find_config().expect("Failed to find config.")' and the release profile
# sets `panic = "abort"', so a missing config.toml does not mean "ads come
# back" -- it means the whole Spotify process dies at its first HTTP
# request. Upstream installs the file to /etc/spotify-adblock/config.toml;
# the substituteInPlace below points that lookup at this derivation's own
# store directory instead, so the package carries its own denylist and
# there is nothing to install outside the store. The user path is checked
# FIRST and still works:
#
#   $XDG_CONFIG_HOME/spotify-adblock/config.toml
#
# which is where to add a pattern without a rebuild. That file REPLACES
# this one rather than extending it: the first path that exists is the only
# one read, so a user config that forgets the five patterns below turns the
# blocking off and says nothing.
#
# HOW TO SEE THAT IT IS LOADED: the library logs every request to stderr
# through env_logger at info -- green `[+]' for a request it passed, red
# `[-]' for one it refused. Run `spotify' from a terminal and the ad
# endpoints show up in red. `RUST_LOG=off spotify' silences it; the
# blocking does not depend on the log.
#
# WHAT IT DOES NOT DO: it is not Premium. Offline sync, higher bitrates and
# arbitrary track selection on mobile are server-side entitlements and stay
# gone. Ads a podcast host read into the recording are part of the audio
# file and cannot be filtered by URL. And if Spotify moves the ad
# endpoints, the symptom is ads returning, not a crash: the fix is a new
# denylist pattern, in the user config above or here.
#
# HOW THIS WAS CHECKED without a Spotify account in the loop. Two facts
# make or break the preload, and both were measured:
#
#   nm -D --undefined-only .../share/spotify/.spotify-wrapped
#
# prints `U cef_urlrequest_create' -- the client imports the symbol from
# its bundled libcef.so instead of calling it internally, which is the
# precondition for interposing it at all. And a 40-line C harness (a fake
# _cef_request_t whose get_url returns one URL, linked against a stub
# libcef) run under this LD_PRELOAD answers NULL for
# `https://gew1-spclient.spotify.com/ads/v1/ads/0' and reaches the real
# function for `https://audio-fa.scdn.co/audio/...'. Running the client
# itself is still the only thing that proves the ads are gone.
#
# The wrapper replaces $out/bin/spotify only. The desktop entry that comes
# with the package keeps `Exec=spotify %U', which resolves through PATH to
# whichever spotify is in the profile -- this one -- so the menu, gtk-launch
# and the spotify: URI handler need no change.

{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  symlinkJoin,
  spotify,
}:

let
  adblock = rustPlatform.buildRustPackage (finalAttrs: {
    pname = "spotify-adblock";
    # No tag carries this; see the header. Date is the commit's.
    version = "1.2.0-unstable-2026-08-14";

    src = fetchFromGitHub {
      owner = "abba23";
      repo = "spotify-adblock";
      rev = "0f1873638f5dd0ccd62741a518bbe4ccc7670cf9";
      hash = "sha256-zQiEByj/OjOMgy3JSjk3RyPAX//yYt/2s84f5Ok1uTI=";
    };

    cargoHash = "sha256-IZ1KCEV2tljCsdmNGZ53nE4PCxcVuGLL5sk9UYWZWK0=";

    # The only change to upstream's source, and it is one string: where the
    # fallback config lives. "/etc" is a path this flake does not write and
    # a missing file is fatal (see the header), so the lookup points into
    # the store instead.
    postPatch = ''
      substituteInPlace src/config.rs \
        --replace-fail 'GLOBAL_CONFIG_DIR: &str = "/etc"' \
          'GLOBAL_CONFIG_DIR: &str = "${placeholder "out"}/share"'
    '';

    # A cdylib, not a binary: cargo's install hook has nothing to install,
    # so the artifact and the denylist are placed by hand.
    installPhase = ''
      runHook preInstall

      install -Dm644 target/*/release/libspotifyadblock.so \
        $out/lib/spotify-adblock.so
      install -Dm644 config.toml $out/share/spotify-adblock/config.toml

      runHook postInstall
    '';

    meta = {
      description = "Spotify adblocker that blocks requests to an URL denylist";
      homepage = "https://github.com/abba23/spotify-adblock";
      license = lib.licenses.gpl3Only;
      platforms = lib.platforms.linux;
    };
  });
in

symlinkJoin {
  name = "spotify-adblock-${spotify.version}";
  paths = [ spotify ];

  nativeBuildInputs = [ makeWrapper ];

  # `--prefix' rather than `--set': an LD_PRELOAD already in the
  # environment is somebody's debugging session, and clobbering it would be
  # a surprise coming from a music player.
  postBuild = ''
    rm $out/bin/spotify
    makeWrapper ${spotify}/bin/spotify $out/bin/spotify \
      --prefix LD_PRELOAD : ${adblock}/lib/spotify-adblock.so
  '';

  passthru = { inherit adblock; };

  meta = spotify.meta // {
    description = "${spotify.meta.description}, with the ad endpoints blocked";
    mainProgram = "spotify";
  };
}
