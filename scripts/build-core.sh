#!/bin/bash
# Builds mGBA's core as a static library. Usage: build-core.sh iphoneos|iphonesimulator|macosx
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
SDK="$1"; B="$ROOT/build/core-$SDK"
SYS=(-DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0)
[ "$SDK" = macosx ] && SYS=()
OFF=(); for o in USE_EPOXY USE_FFMPEG USE_ZLIB USE_MINIZIP USE_PNG USE_LZMA USE_LIBZIP USE_SQLITE3 USE_ELF USE_LUA USE_JSON_C USE_FREETYPE \
  USE_DISCORD_RPC USE_EDITLINE USE_GDB_STUB ENABLE_SCRIPTING ENABLE_DEBUGGERS BUILD_QT BUILD_SDL BUILD_GL BUILD_GLES2 BUILD_GLES3 BUILD_SHARED; do OFF+=("-D$o=OFF"); done
cmake -S "$ROOT/Vendor/mgba" -B "$B" ${SYS[@]+"${SYS[@]}"} -DCMAKE_OSX_SYSROOT="$SDK" -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DLIBMGBA_ONLY=ON -DBUILD_STATIC=ON -DSKIP_GIT=ON "${OFF[@]}"
cmake --build "$B" -j "${JOBS:-4}"
mkdir -p "$ROOT/build/lib/$SDK"
find "$B" -name '*.a' -exec cp {} "$ROOT/build/lib/$SDK/" \;
