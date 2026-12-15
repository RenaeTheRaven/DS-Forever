#!/bin/bash
# custom-thor: DXVK 3.2.1 for DS Forever on the AYN Thor (opt-in via the game folder's ".ds-dxvk" file containing "3.2.1"), built as plain
# Windows ARM64 PE DLLs and packed as bundled_components/dxvk-3.2.1-wow-aarch64-custom.wcp. Same recipe as build.sh (3.1.1).
#
#   tools/dxvk-custom/build-3.2.1.sh <llvm-mingw dir> <work dir>
#
# Source: https://github.com/doitsujin/dxvk tag v3.2.1 (83247ae0) + dxvk-3.2-custom-thor.patch (applies unchanged).
set -euo pipefail
MINGW=$(readlink -f "$1"); W=$(readlink -f "$2"); HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$HERE/../../app/src/main/assets/bundled_components/dxvk-3.2.1-wow-aarch64-custom.wcp
mkdir -p "$W"; cd "$W"
[ -d dxvk-3.2.1 ] || git clone --branch v3.2.1 --depth 1 --recurse-submodules --shallow-submodules https://github.com/doitsujin/dxvk dxvk-3.2.1
git -C dxvk-3.2.1 apply --check "$HERE/dxvk-3.2-custom-thor.patch" 2>/dev/null && git -C dxvk-3.2.1 apply "$HERE/dxvk-3.2-custom-thor.patch"
sed "s|@LLVM_MINGW@|$MINGW|" "$HERE/aarch64-windows.ini.in" > aarch64-windows.ini
[ -d build-3.2.1 ] || (cd dxvk-3.2.1 && meson setup --cross-file ../aarch64-windows.ini --buildtype release -Db_ndebug=if-release --strip ../build-3.2.1)
ninja -C build-3.2.1
rm -rf pkg-3.2.1; mkdir -p pkg-3.2.1/system32 pkg-3.2.1/licenses
cp build-3.2.1/src/dxgi/dxgi.dll build-3.2.1/src/d3d11/d3d11.dll pkg-3.2.1/system32/
cp dxvk-3.2.1/LICENSE pkg-3.2.1/licenses/DXVK.txt
cp "$HERE/profile-3.2.1.json" pkg-3.2.1/profile.json
tar --owner=0 --group=0 --numeric-owner -C pkg-3.2.1 -cf - . | zstd -19 -f -o "$OUT"
sha256sum "$OUT"
