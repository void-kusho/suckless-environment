# Prune what the machine can make again -- and nothing else.
#
# Every path below is either a cache, which XDG says may be deleted at any
# moment and which the application that owns it has to cope with losing, or
# an entry in the freedesktop trash that has sat there long enough. No
# configuration, no profile, no document, no source tree is touched. The
# timer in home.nix runs this every three days; running it by hand at any
# moment is equally safe.
#
# Measured on this machine 2026-11-27, which is why these paths and not
# others: ~/.cache was 17G of a 136G root -- Brave 4.4G, extracted
# AppImages 4.3G, claude-code 4.2G, Spotify 1.4G.

AGE=14        # days. A cache not read in two weeks is cold.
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

# Generations of the USER profile -- `nix profile install'. The system
# timer's nix-collect-garbage walks /nix/var/nix/profiles and never sees
# this one, so its old generations would pin dead closures forever.
if nix profile wipe-history --older-than 30d >/dev/null 2>&1; then
  echo "nix: user profile generations older than 30d wiped"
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
