# DS Forever — custom-thor fork

An unofficial fork of [Jreese702/DS-Forever](https://github.com/Jreese702/DS-Forever), tuned for the **AYN Thor with the
Snapdragon 8 Gen 2 (Adreno 740, 16 GB)**. It tracks every upstream release (branch `custom-thor-<version>`, currently
**1.0.56**); everything upstream does is unchanged except the points below. Not affiliated with or supported by upstream —
please don't report bugs from this build there.

It installs **beside** the official app (package `app.dsforever.custom`, name "DS Forever Custom", its own signing key, no
self-update) and shares the same `WoW Forever` game folder, so you can switch between the two.

## Results at a glance

All measured on one Thor, WoW Forever, 1280x720 render, frame generation x2 from a 30 fps base (60 Hz panel).
"GPU load" is clock-adjusted: busy % × current clock / 680 MHz max, so 100% = the GPU flat out.

| | Before | After |
|---|---|---|
| Displayed frame rate | ~40 fps, uneven (stock 1080p, no frame gen) | **59.6–59.7 fps**, 16.7 ms frames |
| Frame-gen frame limit | ignored: game ran uncapped at 33–40 fps, panel-bound | locked at **30.0** → 60 shown |
| Periodic freezes | 200–320 ms freeze **every 15 s** | **none** over 58 s |
| 33 ms hitches (per ~60 s) | 8 | 1 |
| GPU at the 30 → 60 target | 77% busy at 680 MHz, ~71 °C | 72–82% busy at **550–615 MHz**, **57–59 °C** |
| Graphics settings at a steady 60 | low textures, no shadows | **High textures, FXAA High, Fair shadows** |

The scenes for the GPU row were not identical (see the honest notes per change below), but every row was repeated in play.

## The changes, and why

**Upstream adopted much of this in 1.0.43** ([PR #615](https://github.com/Jreese702/DS-Forever/pull/615)): its Render size
setting with 720p as the default (1), the 30 fps choice (2), the frame limit with native frame generation (3), the surface fix (4),
`ResampleQuality` no longer forced (5) and the staged heartbeat (7) are now upstream's own code, which this fork uses as it is.
They stay described below for the measurements. What only this fork has today: DXVK 3.1.1 / 3.2 / 3.2.1 (6, 11), the driver choices
(9, 10, 12), frame generation paced to the panel (13) and the Linux build (14).

### 1. Render at 1280x720 on the Adreno 740
Upstream renders the 740 at the panel's 1920x1080. Measured at a fixed spot with every limiter off, 1080p was **GPU-bound at
41–46 fps** (GPU 95–98% busy at its 680 MHz maximum). The Thor's 8 Elite profiles already render at 720p; this fork does the
same on the 740. Since 1.0.43 upstream's Settings › Render size does this (720p by default), and it takes precedence over
the older game-folder file `.ds-resolution`.

### 2. A 30 fps limit option for frame generation
Upstream offers 40 / 60 / off. With Lossless Scaling frame generation x2, a **30 base gives an exact 60** on the 60 Hz panel:
first test 59.3 fps shown, every frame 16.7 ms, GPU 77% at 680 MHz. 40 x2 = 80 can't be shown on a 60 Hz panel.

### 3. The frame limit actually applies with frame generation on (bug fix, present upstream since 1.0.16)
With frame gen ≥ x2, `XServerScreen.applyFpsLimiterToEngines` switches off the renderer's and the Present extension's limiters
because "the lsfg-vk layer owns pacing", but DS Forever runs the **native** frame-gen backend, which got target 0. Result: the
limit you picked in Settings or the quick menu did nothing; the game ran uncapped at 33–40 fps and the panel couldn't keep up.
Fix: the Present extension keeps pacing the game unless the lsfg-vk *layer* backend is really active.
**Measured:** guest locked at 30.0, frame gen asks 60 Hz, "PANEL-BOUND" warnings gone.

### 4. X surface fixed at the game's resolution (`XServerView.fixSurfaceToScreen`)
Nothing sized the Android surface, so the X server's Vulkan renderer — compositing, **frame generation** and present — ran at
the full 1920x1080 even though the game draws 1280x720. Fixing the surface's buffers at the X screen's size lets the display
hardware do the upscale for free and gives LSFG **2.25× fewer pixels** (its flow pass drops to 640x360). Checked in
SurfaceFlinger: swapchain 1280x720, scaled by the display controller. A game-folder file `.ds-fullsurface` turns it off.

### 5. `ResampleQuality` no longer forced
DS Forever forced it to 0 on every start, which blocks WoW's own FSR 1.0 upscaler (`ResampleQuality 3`). Now it's yours to set.

### 6. DXVK 3.1.1 instead of 2.4.1
Stock [DXVK](https://github.com/doitsujin/dxvk) v3.1.1, built as plain Windows ARM64 DLLs (`tools/dxvk-custom/`). DXVK 2.6+
added a **tiler mode** for mobile GPUs (render-pass secondary command buffers, store-op discards, cached memory), auto-enabled on
Turnip — the log confirms `driverID 18, tiler mode on`. 3.x needs Vulkan 1.4, so the wrapper is asked for `vulkanVersion=1.4`.

Getting it to start needed one patch: DXVK creates a **mutable-format swapchain** (to draw sRGB views of the swap images), the
Winlator wrapper accepts the flag but its real images aren't mutable, and Turnip's debug driver aborts at `vk_image.c:569
"image_view->format == image->format"`. The patch skips the mutable swapchain (`tools/dxvk-custom/dxvk-3.1.1-custom-thor.patch`,
plus two log lines). First comparison, frame gen x2 and the limiter off: **guest 33–40 fps at GPU 88–91%** with 3.1.1 versus
**30–35 fps at 95–99%** with 2.4.1 earlier — different scenes, so treat it as indicative. A game-folder file `.ds-dxvk`
containing `2.4.1` goes back to the bundled 2.4.1 (read at every Play).

### 7. The 15-second freeze: WowCompanion's heartbeat spread over five frames
Measured with SurfaceFlinger frame timestamps: a **200–320 ms freeze exactly every 15 s**. That is the WowCompanion add-on's
heartbeat (`C_Timer.NewTicker(15, ...)`), which collected the action bars, equipment, player, map and bags, JSON-encoded ~53 KB
and flushed it, all inside one game frame. Timed in game: bar 20–24 ms, equipment 14–30, bags 17–18, encode 15–18, map 3, send
5–7 — **82–97 ms of Lua in a single frame**, which the frame generator turned into a visible stall.
`WC.heartbeatStaged()` does the identical work across five consecutive frames (`C_Timer.After(0)` chain; same message, same
dedup keys). Largest single stage now 31–33 ms.

| 58–60 s sample, limit 30, frame gen x2 | fps shown | freezes > 100 ms | 33 ms hitches |
|---|---|---|---|
| Before | 58.6 | 4 (every 15 s) | 8 |
| After | **59.7** | **0** | 1 |

The add-on manifest's md5 for `Core.lua` is updated to match; the manifest *set* number is upstream's, so upstream add-on updates
still install over it.

### 8. Spending the headroom on looks
With 3–7 in place the GPU had room left, so the in-game settings were raised one at a time and each step measured for 30 s
(Brackenwall Village at night, frame gen x2, limit 30). GPU load is clock-adjusted, average / peak:

| Setting | fps shown | GPU load | Kept |
|---|---|---|---|
| Starting point | 59.7 | 61% / 69% | |
| Textures High (`graphicsTextureResolution 2`) | 59.7 | 61% / 70% | ✅ |
| FXAA High (`ffxAntiAliasingMode 2`) | 59.7 | 63% / 71% | ✅ |
| Shadows Fair (`graphicsShadowQuality 1`) | 59.6 | 71% / 82% | ✅ |
| Fair shadows, 2 cascades instead of 3 | — | 71% / 81% (no saving) | ❌ |
| `shadowMode 1` | — | 70% / 78% (worse in daylight) | ❌ |
| View distance 2 | **58.8, 17 hitches** | 72% / 82% | ❌ |
| **Final mix** | **59.6** | **72% / 80%** | |

These are game settings, not code. Turn **off** DS Forever's Settings › Performance › *Low-memory graphics* on a 16 GB Thor, or it
puts textures back to low at every start.

### 9. Mesa 26.3.1 test driver that works with DXVK 3
Upstream 1.0.40 adds an opt-in "Test: Mesa 26.3.1" Turnip driver. With DXVK 3.1.1 it failed with **"Your 3D accelerator card is
not supported"**: DXVK found the GPU but skipped it — `Device does not support required feature 'khrLoadStoreOpNone'`.
Turnip always supports that extension, but upstream builds for Android API 29 with Mesa's `android-strict` option on, and Mesa's
Android allowlist only permits `VK_KHR_load_store_op_none` from API 35, so the driver hid it. This fork rebuilds the **same**
Mesa 26.3.1 tarball, patch and NDK r27c with `-Dandroid-strict=false` (`tools/turnip-test/custom-thor/`), shipped as
`turnip-test-mesa-26.3.1-nostrict.zip`. With it DXVK 3.1.1 starts, tiler mode on, guest 30.1–30.3 / 60 Hz, GPU 75–83% busy at
550–615 MHz. **Still experimental:** some UI elements (e.g. the personal resource bars) have been seen drawing as flat grey with
this driver; Mesa 27 R3 (below) fixes that.

### 10. Mesa 27 R3 is the default driver on the Thor
StevenMXZ's [Turnip v27.0.0-R3](https://github.com/StevenMXZ/Adreno-Tools-Drivers/releases/tag/v40) (Mesa main `c5ef4bdf` plus
their a6xx/a7xx/a8xx and Android gralloc/UBWC patches) fixes the grey UI bars. Their release exports only the HMI entry point,
so the Vulkan wrapper can't load it; this fork rebuilds it from source with all of their patches in their order, adds the same
`vk_icd*` export patch and `-Dandroid-strict=false` (`tools/turnip-test/custom-thor/build_mesa27_r3.sh` and
`pack_mesa27_r3.py`), shipped as `turnip-test-mesa-27.0-r3.zip`. With DXVK 3.1.1: tiler mode on, guest 30.0–30.2 / 60 Hz, GPU
76–81% busy at 615–680 MHz, no DXVK errors. DXVK names it "Wrapper driver 26.99.99", Mesa's version for 27.0-devel.

Settings › General › Graphics driver: **Recommended** runs Mesa 27 R3 on the Adreno 740 / 650 profiles (the 8xx profile keeps
its own driver), **Stock** is the profile's own driver (what Recommended was before), and **Test: Mesa 26.3.1** stays. If the
zip is missing or doesn't unpack, Recommended falls back to the profile's own driver.

### 11. DXVK 3.2 as an opt-in test
Stock DXVK v3.2 built the same way, with the same patch rebased (`tools/dxvk-custom/build-3.2.sh`,
`dxvk-3.2-custom-thor.patch`), tried for 3.2's D3D11 upload and shader changes. A game-folder file `.ds-dxvk` containing `3.2`
selects it; 3.1.1 stays the default. Smoke-tested: tiler mode on, login renders, no new errors.

Since 1.0.56 there is also **DXVK 3.2.1** (`build-3.2.1.sh`, the same patch, which applies unchanged): `.ds-dxvk` containing
`3.2.1`. It brings DXVK's Turnip fix (no linking of pre-raster-only pipelines, which crashed inside the driver) and newer shader
compiler (dxbc-spirv) code generation. Expect stability, not a big speed-up: DXVK's other recent memory work is for discrete GPUs and
skips unified-memory chips like the Thor's. Not yet measured in play.

### 12. Driver choices since 1.0.46
Settings › General › Graphics driver keeps this fork's **Recommended** (Mesa 27 R3 on the 740 / 650), **Stock** and
**Test: Mesa 26.3.1** (nostrict), and adds upstream 1.0.46's **DD-Turnip 1.1.0** and **Test: Mesa 27 R3 (Dec 4)**: the R3 patch
set rebased onto Mesa main `88cac0c4`, for Mesa's newer freedreno fixes (ir3 sync, occlusion queries, a740 descriptor
prefetch). Recipe: `tools/turnip-test/custom-thor/build_mesa27_r3_main.sh` and `pack_mesa27_r3_main.py`, shipped as
`turnip-test-mesa-27.0-r3-main.zip`. Not yet played much; Recommended stays R3.

1.0.56 adds **Test: Mesa 27 R3 (Dec 15)**: the same tree re-applied onto Mesa main `3ae7f8c8`, for Mesa's Turnip changes since
Dec 4 that touch the 740: the generic clear path, now enabled on every A7XX (it was A750 only; Qualcomm's driver uses it on the
740 too), per-tile sample counting for autotune and occlusion queries in GMEM (a count could come out wrong when the GPU switched
work between tiles), and the shader compiler releasing inputs early in more shaders. Recipe: `build_mesa27_r3_dec15.sh` and
`pack_mesa27_r3_dec15.py` (the three conflict resolutions are listed in the script), shipped as `turnip-test-mesa-27.0-r3-dec15.zip`.
Not yet played; Recommended stays R3.

### 13. Frame generation paced to the panel
The native frame-gen backend was always given target 0, so every real frame got exactly (multiplier − 1) generated frames.
Present telemetry (log tag `PresentPacing`, log only) showed the guest's frames arriving 20–60 ms apart: two close real
frames then needed four frames in two refreshes, the swapchain ran dry (`dequeueBuffer timed out` ~20 a minute) and the
screen hitched. With the panel's refresh rate as the target, the pacer only generates what fits before the next refresh. A
game-folder file `.ds-fgpace` containing `fixed` restores the old behaviour.

### 14. Building on Linux, and DS Forever Desktop on Linux
Upstream builds on Windows. Small path fixes let the native helpers build with the Linux NDK, and `desktop/linux/` runs
DS Forever Desktop under Proton with a native Linux [Sunshine](https://github.com/LizardByte/Sunshine) (see its README).

## Building

Same as upstream (`./gradlew :app:assembleModernRelease`, JDK 17, Android SDK + NDK r27c), with your own keystore in
`WC_KEYSTORE` / `WC_KEYSTORE_PASS` / `WC_KEY_ALIAS` / `WC_KEY_PASS`. The git-ignored inputs:

- `app/src/main/assets/bundled_components/`: the four upstream components (`tools/fetch_components.sh`; the Proton wcp must be
  the trimmed one pinned in `tools/components-trimmed.sha256` — copying it out of the official APK is simplest), plus
  `dxvk-3.1.1-wow-aarch64-diag2.wcp` (`tools/dxvk-custom/build.sh`), `dxvk-3.2-wow-aarch64-custom.wcp`
  (`build-3.2.sh`), `dxvk-3.2.1-wow-aarch64-custom.wcp` (`build-3.2.1.sh`), the driver zips
  `turnip-test-mesa-26.3.1-nostrict.zip`, `turnip-test-mesa-27.0-r3.zip`, `turnip-test-mesa-27.0-r3-main.zip` and
  `turnip-test-mesa-27.0-r3-dec15.zip` (`tools/turnip-test/custom-thor/`), and upstream's `dd-turnip-1.1.0.zip` (copy it out of
  the official APK; its sha256 is pinned upstream).
- `app/src/main/assets/wow-session-bridge.exe` and the native libraries: as upstream documents.

## Licence

GPL-3.0, as upstream. DXVK is zlib; Mesa is mostly MIT (see the driver zip's licence files).
