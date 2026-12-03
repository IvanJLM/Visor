# private-temp.sh: a build or a test run leaves nothing in the Mac's temporary
# folders. The same file in every Swift project of Iván's (it started in
# QuickShot, with what Faro and PiDF had found): a change here goes to all.
#
# Sourced by the project's scripts, in bash or zsh, once they are in the
# project folder:
#
#     cd "$(dirname "$0")/.."
#     source scripts/private-temp.sh
#
# What the compiler, SwiftPM, XcodeGen, Xcode and anything else in the run
# write to the user's temporary and cache folders goes to one subfolder of
# each, named after the project and this process, and both are deleted on the
# way out, also when the run fails or is interrupted. Without it every
# `swift build` leaves some ten TemporaryDirectory.* folders there for good,
# XcodeGen an empty folder, and Xcode its package lock files and ibtool's
# pipes.
#
# Five things escape the subfolders and are dealt with on the way out too.
# Swift Build (SwiftPM's build system) runs the compiler and the linker
# without the run's environment, so they use the user's temporary folder:
#   - swift-generated-sources, where the compiler writes one file for every
#     macro it expands (each #expect of a test): those written during the run
#     are removed, and the folder with them if nothing else is in it;
#   - the empty TemporaryDirectory.* folder a link can leave;
#   - the empty TemporaryItems/NSIRD_xcodebuild_* and NSIRD_swift-* folders;
#   - the folder, named with a UUID, where the system renders an Icon Composer
#     icon (<name>1024x1024_NSAppearanceName….png) when Xcode compiles one;
#   - ibtoold, the helper Xcode leaves running after compiling an asset
#     catalog or a xib: the one started by this run is stopped.
# Of these three kinds of folders only those that appeared during the run are
# removed, and only once they have been still for five seconds, so a build
# going on in another project loses nothing; the run waits for them a few
# seconds if it has to.
#
# The same rule outside the temporary folders: Xcode registers every app it
# builds with Launch Services, and a test run launches its copy, so each copy
# under build/ would show up in Finder's "Open With" as one more of the app.
# They are taken out of it on the way out; the files stay.
#
# A script called by another that has already sourced this file uses the
# caller's folders and removes nothing: the caller does, when it ends.
#
# Paths added to private_temp_also_remove are deleted on the way out as well:
#     private_temp_also_remove+=("build/test/scratch")
# A script with an EXIT trap of its own sets it after sourcing this file and
# calls private_temp_clean from it.
#
# Never run `swift build`, `swift test` or `xcodebuild` by hand in the
# project: use its scripts, which is what keeps the temporary folder clean.

private_temp_also_remove=()
private_temp_nl='
'

if [ -n "${PRIVATE_TEMP_RUN:-}" ] && [ -d "$PRIVATE_TEMP_RUN" ]; then
  private_temp_owner=
else
  private_temp_owner=1
  private_temp_project="$PWD"
  private_temp_root="$(getconf DARWIN_USER_TEMP_DIR)"
  private_temp_cache_root="$(getconf DARWIN_USER_CACHE_DIR)"
  if [ ! -d "$private_temp_root" ] || [ ! -d "$private_temp_cache_root" ]; then
    echo "No temporary folder for this user" >&2
    exit 1
  fi
  private_temp_name="$(basename "$PWD" | LC_ALL=C tr -cd 'A-Za-z0-9')-$$"
  PRIVATE_TEMP_RUN="$private_temp_root$private_temp_name"
  private_temp_cache="$private_temp_cache_root$private_temp_name"
  # What is already there is not this run's.
  private_temp_before="$private_temp_nl$(ls "$private_temp_root" 2>/dev/null || true)$private_temp_nl"
  private_temp_before_items="$private_temp_nl$(ls "${private_temp_root}TemporaryItems" 2>/dev/null || true)$private_temp_nl"
  mkdir -p "$PRIVATE_TEMP_RUN" "$private_temp_cache"
  touch "$PRIVATE_TEMP_RUN/.start"
  export PRIVATE_TEMP_RUN
  export DIRHELPER_USER_DIR_SUFFIX="$private_temp_name"
  export TMPDIR="$PRIVATE_TEMP_RUN/"
fi

# Removes the folders the run left outside its own; prints a line for each
# one that is still too recent to tell whether somebody is using it.
private_temp_sweep() {
  local now dir name
  now=$(date +%s)
  {
    find "${private_temp_root%/}" -mindepth 1 -maxdepth 1 -type d \
      \( -name 'TemporaryDirectory.*' -o -name '????????-????-????-????-????????????' \) 2>/dev/null
    find "${private_temp_root}TemporaryItems" -mindepth 1 -maxdepth 1 -type d \
      \( -name 'NSIRD_xcodebuild_*' -o -name 'NSIRD_swift-*' \) 2>/dev/null
  } | while IFS= read -r dir; do
    name="${dir##*/}"
    case "$name" in
      TemporaryDirectory.*)
        case "$private_temp_before" in *"$private_temp_nl$name$private_temp_nl"*) continue ;; esac
        [ "$(ls -A "$dir" 2>/dev/null)" = ".keep-directory" ] || continue
        [ ! -s "$dir/.keep-directory" ] || continue ;;
      ????????-????-????-????-????????????)
        case "$private_temp_before" in *"$private_temp_nl$name$private_temp_nl"*) continue ;; esac
        [ -n "$(ls -A "$dir" 2>/dev/null)" ] || continue
        [ -z "$(ls -A "$dir" 2>/dev/null | grep -v '_NSAppearanceName.*\.png$')" ] || continue ;;
      *)
        case "$private_temp_before_items" in *"$private_temp_nl$name$private_temp_nl"*) continue ;; esac
        [ -z "$(ls -A "$dir" 2>/dev/null)" ] || continue ;;
    esac
    if [ $(( now - $(stat -f %m "$dir" 2>/dev/null || echo "$now") )) -lt 5 ]; then
      echo "$name"
      continue
    fi
    find "$dir" -mindepth 1 -maxdepth 1 -type f \( -name '.keep-directory' -o -name '*_NSAppearanceName*.png' \) -delete 2>/dev/null
    rmdir "$dir" 2>/dev/null
  done
}

private_temp_clean() {
  set +e  # one step failing doesn't skip the rest
  local pid tries
  rm -rf ${private_temp_also_remove[@]+"${private_temp_also_remove[@]}"}
  [ -n "$private_temp_owner" ] || return 0
  for pid in $(pgrep -x ibtoold); do
    case " $(ps eww -o command= -p "$pid" 2>/dev/null) " in
      *" TMPDIR=$PRIVATE_TEMP_RUN/ "*|*" DIRHELPER_USER_DIR_SUFFIX=$private_temp_name "*) ;;
      *) continue ;;
    esac
    kill "$pid" 2>/dev/null
    tries=0
    while kill -0 "$pid" 2>/dev/null && [ "$tries" -lt 20 ]; do sleep 0.1; tries=$((tries + 1)); done
  done
  find "${private_temp_root}swift-generated-sources" -mindepth 1 -maxdepth 1 -type f -name '@__swiftmacro_*' \
    -newer "$PRIVATE_TEMP_RUN/.start" -delete 2>/dev/null
  rmdir "${private_temp_root}swift-generated-sources" 2>/dev/null
  rm -rf "$PRIVATE_TEMP_RUN" "$private_temp_cache"
  find "$private_temp_project/build" -maxdepth 6 -type d -name '*.app' -prune -exec \
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u {} \; \
    >/dev/null 2>&1
  tries=0
  while [ -n "$(private_temp_sweep)" ] && [ "$tries" -lt 6 ]; do sleep 1; tries=$((tries + 1)); done
}
trap private_temp_clean EXIT
trap 'exit 130' INT TERM HUP
