# Prune what the machine can make again -- and nothing else.
#
# Every path below is either a cache, which XDG says may be deleted at any
# moment and which the application that owns it has to cope with losing, or
# an entry in the freedesktop trash that has sat there long enough. No
# configuration, no document, no source tree is touched. ONE profile is --
# the standalone home-manager profile, which on this host nothing writes
# and nothing reads; the comment at the bottom says how that is known. The
# timer in home.nix runs this every three days; running it by hand at any
# moment is equally safe.
#
# Measured on this machine 2026-11-27, which is why these paths and not
# others: ~/.cache was 17G of a 136G root -- Brave 4.4G, extracted
# AppImages 4.3G, claude-code 4.2G, Spotify 1.4G. Measured again
# 2026-12-09, which is why uv is here now and why AGE halved: ~/.cache had
# grown back to 22G and 12.6G of it was one directory this script had
# never looked at.

AGE=7         # days. A cache not read in a week is cold.
KEEP=3        # newest claude-code versions to keep. See the comment there.

cache=${XDG_CACHE_HOME:-$HOME/.cache}
data=${XDG_DATA_HOME:-$HOME/.local/share}

# `-P' and `--output' are mutually exclusive in GNU df, and --output
# already prints one field per line: asking for both aborts the run.
avail() { df --output=avail "$HOME" | tail -1 | tr -d ' '; }
before=$(avail)

# ---------------------------------------------------------------------
# The trash.
#
# The clock is the .trashinfo stub, not the file itself: moving a file into
# the trash on the same filesystem preserves its mtime, so a document
# written in 2019 and deleted this morning reads as ancient. The stub is
# written at the moment of deletion, and it is the only record of where the
# file came from -- so both halves go together, or the restore list keeps
# names it can no longer restore.
# ---------------------------------------------------------------------
if [ -d "$data/Trash/info" ]; then
  for info in "$data"/Trash/info/*.trashinfo; do
    [ -e "$info" ] || continue
    [ -n "$(find "$info" -maxdepth 0 -mtime +$AGE -print -quit)" ] || continue
    name=${info##*/}
    rm -rf -- "${data:?}/Trash/files/${name%.trashinfo}"
    rm -f -- "$info"
    echo "trash: dropped ${name%.trashinfo}"
  done
fi

# ---------------------------------------------------------------------
# Caches whose top-level entries are whole, disposable units.
#
# These go as entire directories or not at all: half of an extracted
# AppImage is worse than none, because the next launch would run it.
#   appimage-run  re-extracts on the next launch, a few seconds
#   thumbnails    regenerate the first time a folder is opened
#   _npx          npx re-fetches the package
# ---------------------------------------------------------------------
for dir in "$cache/appimage-run" "$cache/thumbnails" "$HOME/.npm/_npx"; do
  [ -d "$dir" ] || continue
  find "$dir" -mindepth 1 -maxdepth 1 -mtime +$AGE -exec rm -rf -- {} +
  echo "pruned $dir"
done

# Extracted crate sources, by crate. cargo re-extracts each one from the
# .crate archive in registry/cache, which stays -- so recovery is local and
# needs no network. 775M of src against 111M of archives here.
if [ -d "$HOME/.cargo/registry/src" ]; then
  find "$HOME/.cargo/registry/src" -mindepth 2 -maxdepth 2 -atime +$AGE \
    -exec rm -rf -- {} +
  echo "pruned $HOME/.cargo/registry/src"
fi

# uv's unpacked wheels -- the largest single pile on this disk when it was
# measured on 2026-12-09: 12.6 GiB in 217 directories under archive-v0,
# every one of them written on 2026-12-07 by a single install, the biggest
# 1.5 GiB. uv unzips each wheel once and HARDLINKS the files into every
# environment that needs them, so removing the copy here does not break a
# virtualenv that already exists -- the inode survives as long as a link to
# it does. What it costs is a download the next time that package is
# installed into a NEW environment.
#
# Why an age rule and not `uv cache prune', which is uv's own collector:
# because it was tried, on this cache, and freed exactly 0 bytes. It drops
# what uv's index no longer references, and all 12.6 GiB is still
# referenced -- a collector cannot know that nobody intends to use those
# packages again. Age can.
#
# The test is on the FILES, not on the directory. A directory's atime moves
# every time anything lists it, this script included, so a rule keyed on it
# would keep cold entries forever. A file's atime is shared with every
# hardlink to it, which is precisely what makes it the right clock here:
# importing the package from a live virtualenv touches the same inode this
# sees.
uv_archive=$cache/uv/archive-v0
if [ -d "$uv_archive" ]; then
  for entry in "$uv_archive"/*/; do
    [ -d "$entry" ] || continue
    [ -z "$(find "$entry" -type f -atime -$AGE -print -quit)" ] || continue
    rm -rf -- "${entry%/}"
    echo "uv: dropped ${entry%/}"
  done
fi

# ---------------------------------------------------------------------
# Application caches that are the whole directory.
#
# Brave and Spotify keep their real state -- profiles, logins, playlists --
# in ~/.config, and treat ~/.cache as scratch they rebuild on demand. So
# the directory can go whole. But not from under a live process: a running
# Chromium whose cache tree vanishes logs errors for the rest of the
# session. While the owner is up, individual cold files go instead; the
# cache index treats a missing entry as a miss, which is the case it was
# designed for. Either way the pressure is steady, which matters because
# Brave is almost always up.
# ---------------------------------------------------------------------
prune_app_cache() {
  proc=$1
  dir=$2
  [ -d "$dir" ] || return 0
  if pgrep -x "$proc" >/dev/null 2>&1; then
    find "$dir" -type f -atime +$AGE -delete
    find "$dir" -mindepth 1 -type d -empty -delete
    echo "pruned $dir (cold files only: $proc is running)"
  else
    rm -rf -- "$dir"
    echo "dropped $dir ($proc is not running)"
  fi
}
prune_app_cache brave "$cache/BraveSoftware"
prune_app_cache spotify "$cache/spotify"

# ---------------------------------------------------------------------
# claude-code.
#
# This one is not a copy of anything in the store: the CLI RUNS from
# ~/.cache/claude-code-selfupdate/versions, so wiping it uninstalls the
# tool. Keep the newest few. `current' is a tab-separated line whose first
# field is the version in use -- that one stays whatever its age, because
# the running process is reading it.
# ---------------------------------------------------------------------
versions=$cache/claude-code-selfupdate/versions
if [ -d "$versions" ]; then
  current=""
  if [ -r "$cache/claude-code-selfupdate/current" ]; then
    current=$(cut -f1 "$cache/claude-code-selfupdate/current")
  fi
  # Newest first, then everything past the Nth. `ls' and not `find -printf'
  # because a version is a bare semver directory -- no spaces, no newlines,
  # nothing for the parse to get wrong.
  # shellcheck disable=SC2012
  ls -1t "$versions" | tail -n +$((KEEP + 1)) | while read -r v; do
    if [ "$v" != "$current" ]; then
      rm -rf -- "${versions:?}/${v:?}"
      echo "claude-code: dropped $v"
    fi
  done
fi

# ---------------------------------------------------------------------
# Caches with a garbage collector of their own, which knows what is still
# referenced and what is not. Better than any age rule.
# ---------------------------------------------------------------------
if [ -d "$HOME/.npm/_cacache" ]; then
  if npm cache verify >/dev/null; then
    echo "npm: cache verified, unreferenced content dropped"
  fi
fi

# Generations that live in $HOME, which is the half nix-prune.service in
# ../../hosts/nixos-btw/default.nix cannot reach: it runs as root and
# walks /nix/var/nix/profiles, and neither of these is under there. Each
# dead generation pins a whole closure, so the daily collection on the
# system side would keep finding those closures alive.
#
# The policy is the system's: keep the current one and one rollback.
#
#   home-manager  the profile `home-manager switch' writes -- and on this
#                 host, a corpse. See below.
#   nix profile   `nix profile install'. nix-env cannot prune this one --
#                 it refuses a profile written by `nix profile' -- so it
#                 has its own verb, and `wipe-history' always keeps the
#                 current generation whatever the period says.
#
# Trimming the home-manager profile's HISTORY, which is what this did
# until 2026-12-14, was treating it as a profile in use. It is not one.
# Home-manager enters this host as a NixOS module: the unit
# /etc/systemd/system/home-manager-$USER.service activates a generation
# that is part of the SYSTEM closure, and the activation script's own
# `nix-env --profile ... --set' sits behind `if (( $hmDriverVersion < 1 ))',
# a branch the module does not take. Nothing has written that profile
# since the machine was installed.
#
# `--delete-generations +2' could never notice: it keeps the two newest,
# and a profile holding exactly one generation loses none of them.
# Measured 2026-12-14 -- the link was still home-manager-1-link from
# 2026-09-05, installation day, and 205 of the 207 store paths under it
# were referenced by NEITHER live system generation: 545M, by the sum of
# their nar sizes. Three months of a closure nothing could reach and
# nothing would collect, because a gcroot is a gcroot whether or not
# anything reads it.
#
# That figure is a nar sum and not a `nix path-info -S' sum for a reason:
# -S prints CLOSURE size, which is not additive. Added up over the same
# 205 paths it reports 8.2G -- every shared dependency counted once per
# path that reaches it. Measure what a root really costs by the nar sizes
# of the paths nothing else references.
#
# So while that unit exists the profile is dead by construction and all of
# it goes, current generation included. The store is freed by nix-prune on
# the system side, which collects once these roots are gone. If this host
# ever drops the module, the unit goes with it and the `elif' trims
# history as before. A standalone `home-manager switch' run anyway, on top
# of the module, would also be swept -- correctly: the module relinks
# $HOME at every activation, so that generation would not survive the next
# boot either.
# What must NOT be swept, and is not: the module keeps its own gcroot at
# ~/.local/state/home-manager/gcroots/current-home, rewritten at every
# activation and pointing at the generation actually in use. Nothing below
# goes near it, and both live system generations reference that path
# anyway.
hmdir=$HOME/.local/state/nix/profiles
if [ -e "/etc/systemd/system/home-manager-$(id -un).service" ]; then
  if [ -L "$hmdir/home-manager" ]; then
    rm -f "$hmdir"/home-manager "$hmdir"/home-manager-*-link
    echo "nix: standalone home-manager profile removed, the NixOS module owns it"
  fi
elif [ -L "$hmdir/home-manager" ]; then
  nix-env --profile "$hmdir/home-manager" --delete-generations +2 >/dev/null 2>&1 \
    && echo "nix: home-manager history trimmed to one rollback"
fi

if nix profile wipe-history --older-than 1d >/dev/null 2>&1; then
  echo "nix: user profile generations older than a day wiped"
fi

# ---------------------------------------------------------------------
# Deliberately NOT here:
#   ~/.cache/ms-playwright  1.2G of downloaded browsers, not a cache of
#                           cheap things: losing it breaks the next test
#                           run until a long download finishes.
#   ~/.cache/nix            the eval cache. Small, and it is what makes
#                           every `nix' command after the first one fast.
#   ~/.cache/mesa_shader_cache
#                           Mesa caps it itself (1G default) and rebuilding
#                           it costs frame stutter in every game.
#   result symlinks         a `result' in a project directory is a gcroot
#                           the owner made on purpose. Deleting it is a
#                           decision about their work, not housekeeping.
# ---------------------------------------------------------------------

after=$(avail)
printf 'housekeeping: %s MiB reclaimed on %s\n' \
  "$(((after - before) / 1024))" "$HOME"
