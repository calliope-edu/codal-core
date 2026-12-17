#!/usr/bin/env bash
# Builds a Calliope mini 3 hex (nRF52833) against this checkout of codal-core.
#
# codal-core is a library: it only compiles inside a CODAL application that pulls in a
# target (codal-microbit-v2) and its other libraries. This script keeps such an
# application (calliope-edu/microbit-v2-samples) in a build directory of its own on
# WSL's native disk, one per checkout, puts this checkout's sources in as
# libraries/codal-core, and builds it there.
#
# Run it from the repository root on Windows:   wsl.exe -e bash .obeya/build.sh [options]
# (or inside WSL:                               bash .obeya/build.sh [options])
#
# Options:
#   --main FILE   build FILE (a .cpp, relative to the repository root or absolute) as the
#                 program's only source, source/main.cpp; without it, .obeya/main.cpp
#   --clean       delete the build output first (do this after a header changed layout)
#
# Environment:
#   CODAL_TARGET_REF  branch or tag of calliope-edu/codal-microbit-v2 to build against
#                     (default: calliope, the branch whose target.json uses codal-core's
#                     pxt-calliope)
#   CODAL_BUILD_DIR   build directory (default: ~/obeya-codal-core/<checkout's folder name>)
#
# Output: .obeya/out/MICROBIT.hex in the checkout (git ignores it).
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_REF="${CODAL_TARGET_REF:-calliope}"
BUILD="${CODAL_BUILD_DIR:-$HOME/obeya-codal-core/$(basename "$SRC")}"
OUT="$SRC/.obeya/out"
MAIN=""
CLEAN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --main) MAIN="$2"; shift 2 ;;
    --clean) CLEAN=1; shift ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

for tool in arm-none-eabi-gcc cmake python3 git rsync; do
  command -v "$tool" >/dev/null || { echo "missing in WSL: $tool" >&2; exit 1; }
done

echo "codal-core:  $SRC"
echo "target:      calliope-edu/codal-microbit-v2 @ $TARGET_REF"
echo "build dir:   $BUILD"

if [ ! -f "$BUILD/build.py" ]; then
  mkdir -p "$(dirname "$BUILD")"
  git clone -q --depth 1 https://github.com/calliope-edu/microbit-v2-samples "$BUILD"
fi

# A different target ref needs fresh copies of the target and its libraries.
if [ "$(cat "$BUILD/.target-ref" 2>/dev/null)" != "$TARGET_REF" ]; then
  find "$BUILD/libraries" -mindepth 1 -maxdepth 1 ! -name codal-core -exec rm -rf {} + 2>/dev/null || true
  rm -rf "$BUILD/build"
  echo "$TARGET_REF" > "$BUILD/.target-ref"
fi

cat > "$BUILD/codal.json" <<EOF
{
    "target": {
        "name": "codal-microbit-v2",
        "url": "https://github.com/calliope-edu/codal-microbit-v2",
        "branch": "$TARGET_REF",
        "type": "git"
    }
}
EOF

# This checkout's sources stand in for the codal-core the target would clone.
mkdir -p "$BUILD/libraries/codal-core"
rsync -a --delete --exclude .git --exclude .obeya "$SRC/" "$BUILD/libraries/codal-core/"

# The program: the given main.cpp, else .obeya/main.cpp. The sample's own sources are left
# out: they lag behind codal-core and no longer compile against it.
MAIN="${MAIN:-.obeya/main.cpp}"
case "$MAIN" in /*) ;; *) MAIN="$SRC/$MAIN" ;; esac
rm -rf "$BUILD/source"
mkdir -p "$BUILD/source"
cp "$MAIN" "$BUILD/source/main.cpp"
echo "program:     $MAIN"

if [ "$CLEAN" = 1 ]; then rm -rf "$BUILD/build"; fi

cd "$BUILD"
# build.py exits 0 even when the compiler fails: only a fresh MICROBIT.hex counts.
rm -f MICROBIT.hex MICROBIT.bin "$OUT/MICROBIT.hex"
python3 build.py
[ -f MICROBIT.hex ] || { echo "BUILD FAILED: no MICROBIT.hex" >&2; exit 1; }

mkdir -p "$OUT"
cp MICROBIT.hex "$OUT/MICROBIT.hex"
echo "hex:         $OUT/MICROBIT.hex ($(stat -c%s "$OUT/MICROBIT.hex") bytes)"
