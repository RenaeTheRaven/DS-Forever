#!/bin/bash
# custom-thor (2026-12-04): StevenMXZ's Turnip v27.0.0-R3 patch set rebased onto Mesa main 88cac0c4 (2026-12-04), so the Thor gets
# Mesa's later Turnip fixes (ir3 (ss)/(sy) sync a4a7807c / 046f0aea / 5d986098 / 923686d1, ir3 RA 7e40a350, occlusion queries
# 98d11362 / 62c89fff / a21787b3, descriptor prefetch limits 8d91b023, CS Z-first 38c71656, ...).
#
# How the tree was made (the result is mesa27-r3-main-dsf.diff, applied below):
#   1. Mesa c5ef4bdf + R3's patches in build_mesa27_r3.sh's order, committed (identical to the shipped R3 tree's src/freedreno diff);
#   2. git rebase --onto 88cac0c4 c5ef4bdf; four conflicts:
#      - freedreno_devices.py: Mesa now has the A812 as 0xffff44010200; R3's KGSL id 0x44010200 kept beside it;
#      - tu_cmd_buffer.cc: R3 removes the old A6XX D32S8 EARLY_Z_LATE_Z workaround (as in R3); Mesa's newer, narrower
#        QCTDD05884411_stencil_toggle quirk (15d4459e, A6xx only) kept;
#      - tu_device.cc: Mesa's cross-instance heap budget (a5b7ecdf, vk_memory_budget) replaces R3's process_heap_usage.py counter;
#        its static tu_process_heap_used and the add in tu_add_to_heap removed;
#      - tu_pipeline.cc: both kept (Mesa's TU_MAX_PRELOAD_COMBINED_SAMPLERS_PER_STAGE, R3's load_state_stages);
#   3. follow Mesa 2cf3bd78 (cmd->state.program is a const pointer) in R3's mesh code: two uses in tu_cmd_buffer.cc;
#   4. R3's Android NDK source fixes and DS Forever's vk_icd export (../mkpatch.py), as build_mesa27_r3.sh.
#
#   PATH=~/dev/turnip-build/venv/bin:$PATH NDK=~/Android/Sdk/ndk/27.2.12479018 PATCHES=<StevenMXZ repo at 4b796491> W=<workdir> \
#     bash build_mesa27_r3_main.sh
# then: python3 -I pack_mesa27_r3_main.py "$W/pack-input" <out dir>
set -eo pipefail
: "${NDK:?}" "${PATCHES:?}" "${W:?}"
MESA_COMMIT=88cac0c436c7fcf6f8b196808aeb525babf84a6b
HERE=$(cd "$(dirname "$0")" && pwd)
TC=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
SRC=$W/mesa; BUILD=$W/build; PREFIX=$W/install
mkdir -p "$W"
if [ ! -f "$W/patched.stamp" ]; then
  rm -rf "$SRC"; mkdir -p "$SRC"
  git -C "$SRC" init -q
  git -C "$SRC" fetch -q --depth=1 https://gitlab.freedesktop.org/mesa/mesa.git "$MESA_COMMIT"
  git -C "$SRC" checkout -q --detach FETCH_HEAD
  git -C "$SRC" apply --check "$HERE/mesa27-r3-main-dsf.diff"
  git -C "$SRC" apply "$HERE/mesa27-r3-main-dsf.diff"
  grep -q vk_icdGetInstanceProcAddr "$SRC/src/vulkan/vulkan-android.sym"
  cp "$HERE/mesa27-r3-main-dsf.diff" "$W/"
  touch "$W/patched.stamp"
fi
# configure, build and pack input: exactly build_mesa27_r3.sh's (same cross file and meson options)
sed -n '/^API=36$/,/^ninja /p' "$HERE/build_mesa27_r3.sh" > "$W/.build-part.sh"
. "$W/.build-part.sh"
OUT=$W/pack-input; rm -rf "$OUT"; mkdir -p "$OUT/licenses"
cp "$PREFIX/lib/libvulkan_freedreno.so" "$W/mesa27-r3-main-dsf.diff" "$OUT/"
for f in "$SRC"/licenses/*; do [ -f "$f" ] && cp "$f" "$OUT/licenses/LICENSE-$(basename "$f")"; done
cp "$SRC/docs/license.rst" "$OUT/licenses/mesa-docs-license.rst"
cp "$PATCHES/LICENSE" "$OUT/licenses/StevenMXZ-Adreno-Tools-Drivers-LICENSE.txt"
cp "$PATCHES/CREDITS.md" "$OUT/licenses/StevenMXZ-Adreno-Tools-Drivers-CREDITS.md"
sha256sum "$OUT/libvulkan_freedreno.so"
echo "pack input: $OUT"
