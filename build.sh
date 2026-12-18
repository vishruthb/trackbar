#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# sign outside synced folders, where finder metadata can invalidate a build.
stage=$(mktemp -d "${TMPDIR:-/tmp}/trackbar.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
flags=(-fobjc-arc -Wall -O2 -mmacosx-version-min=13.0
       -framework Cocoa -framework ImageIO -framework CoreAudio
       -framework AudioToolbox -framework ServiceManagement)

case "${1:-}" in
  --test)
    clang "${flags[@]}" ButtonTests.m -o "$stage/buttons"
    "$stage/buttons"
    exit 0 ;;
  --install)
    out="$HOME/Applications/TrackBar.app"
    if [[ -e "$out" || -L "$out" ]]; then
      echo "Already installed at $out. Quit TrackBar and move the old copy aside before reinstalling." >&2
      exit 1
    fi ;;
  "") out="$PWD/build/TrackBar.app" ;;
  *) echo "usage: ./build.sh [--install|--test]" >&2; exit 2 ;;
esac

app="$stage/TrackBar.app"
mkdir -p "$app/Contents/MacOS" "$(dirname "$out")"
cp Info.plist "$app/Contents/"
clang "${flags[@]}" main.m -o "$app/Contents/MacOS/TrackBar"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto --norsrc "$app" "$out"
codesign --verify "$out"
echo "Built $out"
if [[ "${1:-}" == --install ]]; then
  open -g "$out"
fi
