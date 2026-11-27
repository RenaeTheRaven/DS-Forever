#!/bin/bash
# custom-thor: DXVK 3.2 for DS Forever on the AYN Thor (opt-in via the game folder's ".ds-dxvk" file containing "3.2"), built as plain
# Windows ARM64 PE DLLs and packed as bundled_components/dxvk-3.2-wow-aarch64-custom.wcp. Same recipe as build.sh (3.1.1).
#
#   tools/dxvk-custom/build-3.2.sh <llvm-mingw dir> <work dir>
#
# Source: https://github.com/doitsujin/dxvk tag v3.2 (1011dd9) + dxvk-3.2-custom-thor.patch (the 3.1.1 patch, rebased: offsets only).
set -euo pipefail
MINGW=$(readlink -f "$1"); W=$(readlink -f "$2"); HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$HERE/../../app/src/main/assets/bundled_components/dxvk-3.2-wow-aarch64-custom.wcp
mkdir -p "$W"; cd "$W"
[ -d dxvk-3.2 ] || git clone --branch v3.2 --depth 1 --recurse-submodules --shallow-submodules https://github.com/doitsujin/dxvk dxvk-3.2
git -C dxvk-3.2 apply --check "$HERE/dxvk-3.2-custom-thor.patch" 2>/dev/null && git -C dxvk-3.2 apply "$HERE/dxvk-3.2-custom-thor.patch"
sed "s|@LLVM_MINGW@|$MINGW|" "$HERE/aarch64-windows.ini.in" > aarch64-windows.ini
[ -d build-3.2 ] || (cd dxvk-3.2 && meson setup --cross-file ../aarch64-windows.ini --buildtype release -Db_ndebug=if-release --strip ../build-3.2)
ninja -C build-3.2
rm -rf pkg-3.2; mkdir -p pkg-3.2/system32 pkg-3.2/licenses
cp build-3.2/src/dxgi/dxgi.dll build-3.2/src/d3d11/d3d11.dll pkg-3.2/system32/
cp dxvk-3.2/LICENSE pkg-3.2/licenses/DXVK.txt
cp "$HERE/profile-3.2.json" pkg-3.2/profile.json
tar --owner=0 --group=0 --numeric-owner -C pkg-3.2 -cf - . | zstd -19 -f -o "$OUT"
sha256sum "$OUT"
