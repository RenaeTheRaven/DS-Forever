#!/bin/bash
# custom-thor (2026-12-14): the R3 Dec 4 tree (build_mesa27_r3_main.sh, mesa27-r3-dec15-dsf.diff) re-applied onto Mesa main 3ae7f8c8
# (2026-12-15), for Mesa's Turnip changes since 88cac0c4: generic clear on every A7XX incl. the 740 (7a43431e), per-tile occlusion
# sample counting for autotune and queries in GMEM (0dd04efa / a51bb292), ir3 (ei) outside the start block (7578f49e), kill/bary.f
# scheduling (c0eb605a), lower optimalBufferCopy alignments (f657bc38), FDM/LRZ fixes, ...
#
# How the tree was made (the result is mesa27-r3-dec15-dsf.diff, applied below): git apply --3way of mesa27-r3-dec15-dsf.diff on
# 3ae7f8c8; three conflicts, each two independent changes side by side, both kept:
#   - freedreno_dev_info.h: Mesa's new has_fs_wave_pair_mode (a8xx) beside R3's cube_coord_hang_quirk;
#   - tu_device.cc: maxComputeWorkgroupSubgroups = R3's formula on Mesa's new max_wg_waves (ae269c12 split occupancy/WG wave limits;
#     max_wg_waves = max_waves on the 740), i.e. max_wg_waves * threadsize_base / minSubgroupSize; Mesa's QCTDD11454083 KGSL-only
#     quirk line beside R3's FD740 enable_tp_ubwc_flag_hint;
#   - tu_image.cc: R3 drops format_list_ubwc_possible (as before); Mesa's new tu_fdm_offset_max_tile_size kept.
#
#   PATH=~/dev/turnip-build/venv/bin:$PATH NDK=~/Android/Sdk/ndk/27.2.12479018 PATCHES=<StevenMXZ repo at 4b796491> W=<workdir> \
#     bash build_mesa27_r3_dec15.sh
# then: python3 -I pack_mesa27_r3_dec15.py "$W/pack-input" <out dir>
set -eo pipefail
: "${NDK:?}" "${PATCHES:?}" "${W:?}"
MESA_COMMIT=3ae7f8c86114598137975e5707560a2d9419e623
HERE=$(cd "$(dirname "$0")" && pwd)
TC=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
SRC=$W/mesa; BUILD=$W/build; PREFIX=$W/install
mkdir -p "$W"
if [ ! -f "$W/patched.stamp" ]; then
  rm -rf "$SRC"; mkdir -p "$SRC"
  git -C "$SRC" init -q
  git -C "$SRC" fetch -q --depth=1 https://gitlab.freedesktop.org/mesa/mesa.git "$MESA_COMMIT"
  git -C "$SRC" checkout -q --detach FETCH_HEAD
  git -C "$SRC" apply --check "$HERE/mesa27-r3-dec15-dsf.diff"
  git -C "$SRC" apply "$HERE/mesa27-r3-dec15-dsf.diff"
  grep -q vk_icdGetInstanceProcAddr "$SRC/src/vulkan/vulkan-android.sym"
  cp "$HERE/mesa27-r3-dec15-dsf.diff" "$W/"
  touch "$W/patched.stamp"
fi
# configure, build and pack input: exactly build_mesa27_r3.sh's (same cross file and meson options)
sed -n '/^API=36$/,/^ninja /p' "$HERE/build_mesa27_r3.sh" > "$W/.build-part.sh"
. "$W/.build-part.sh"
OUT=$W/pack-input; rm -rf "$OUT"; mkdir -p "$OUT/licenses"
cp "$PREFIX/lib/libvulkan_freedreno.so" "$W/mesa27-r3-dec15-dsf.diff" "$OUT/"
for f in "$SRC"/licenses/*; do [ -f "$f" ] && cp "$f" "$OUT/licenses/LICENSE-$(basename "$f")"; done
cp "$SRC/docs/license.rst" "$OUT/licenses/mesa-docs-license.rst"
cp "$PATCHES/LICENSE" "$OUT/licenses/StevenMXZ-Adreno-Tools-Drivers-LICENSE.txt"
cp "$PATCHES/CREDITS.md" "$OUT/licenses/StevenMXZ-Adreno-Tools-Drivers-CREDITS.md"
sha256sum "$OUT/libvulkan_freedreno.so"
echo "pack input: $OUT"
