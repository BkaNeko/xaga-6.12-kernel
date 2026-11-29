# mt6895-camera — ported, not yet buildable

Sources for the MT6895 camera ISP (`mtk-cam-isp`), `mtk-cam-plat-mt6895` and
`mtk-cam-plat-util` vendored from the xaga 6.12 reference tree
(kurukurunel-xaga, `vendor/mediatek/kernel_modules/platform/mt6895/mtk-cam-isp`),
with its companion header overlay under `overlay/` taken from
`legacy-mt6895-camera/`.

`Kbuild` has been rewritten to this tree's layout (no more `$(XAGA_ROOT)`
references). **The directory is inert**: nothing descends into it, so it does
not affect the normal build. Point `M=` at it to work on it.

## What still blocks it

Three things, in rough order of difficulty:

1. **Header duplication.** `mtk_cam-raw.h` exists both at the top of this
   directory (from the reference's `mtk-cam-isp/`) and under
   `overlay/mtk-isp/camsys/isp7_1/cam/`. Both get pulled in and the structs
   `mtk_cam_shutter_gain` / `mtk_cam_mstream_exposure` collide. One of the two
   is stale; reconciling them is the first job.

2. **Kernel media patches.** The driver expects vendor additions to the media
   core that the reference tree carries as kernel patches:
   - `struct media_device` needs `preserve_legacy_request_fields`
   - `media_pipeline_swap_entities()` (called from mtk_cam-ctrl.c)
   Both are in the reference tree's `drivers/media/`; porting them means
   touching kernel core, so it wants its own commit and its own testing.

3. **GenieZone / KREE headers.** `mtk_cam-seninf-ca.h` includes
   `<kree/system.h>`, from the GenieZone hypervisor SDK. Needs the KREE
   headers vendored (the reference keeps them under its
   `drivers/misc/mediatek/geniezone/`).

## Also unresolved

`struct mtk_cam_resource` in this port has no `sink_fmt` member, which
mtk_cam-raw.c expects — that is the same header-version mismatch as (1).
