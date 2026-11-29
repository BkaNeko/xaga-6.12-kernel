# mt6895-camera — builds and closes

`mtk-cam-isp`, `mtk-cam-plat-mt6895` and `mtk-cam-plat-util` for MT6895,
ported from the xaga 6.12 reference tree (kurukurunel-xaga,
`vendor/mediatek/kernel_modules/platform/mt6895/mtk-cam-isp/`) together with
that tree's camera header overlay under `overlay/`.

    mtk-cam-isp.ko          5.8 MB   317 imports, all resolved
    mtk-cam-plat-mt6895.ko  116 KB     2 imports, all resolved
    mtk-cam-plat-util.ko    118 KB     1 import,  all resolved

## How to build

Needs the vendor symbol table, so it has to go through an `M=` build rather
than the plain in-tree `make modules`:

    SY=$(mktemp)
    python3 scripts/vendor-symbols.py "$PWD/vendor/device_modules" "$PWD/out" \
            vendor/mediatek/kernel_modules/mtkcam/camsys/mt6895-camera src > "$SY"
    for f in $(find "$PWD/vendor" -name Module.symvers); do cat "$f"; done >> "$SY"
    sort -u "$SY" -o "$SY"
    make -C kernel O="$PWD/out" M="$PWD/$CAM" KBUILD_EXTRA_SYMBOLS="$SY" modules

without `KBUILD_EXTRA_SYMBOLS` modpost fails on the ten symbols that
mediatek-drm / ccd_rpmsg / iommu / aee export.

## What had to be fixed

1. **Header version mismatch.** This port is written against the *overlay*
   `mtk_camera-v4l2-controls.h` (348 lines, has `sink_fmt`), not this tree's
   `mtkcam/include/` one (488 lines, newer, no `sink_fmt`, and it also defines
   `mtk_cam_shutter_gain` / `mtk_cam_mstream_exposure` which `mtk_cam-raw.h`
   defines again). Fix: put `overlay/mtk-isp` ahead of `mtkcam/include` in
   `CAM_EXTRA`. Both directories stay on the search path because
   `imgsensor-user.h` needs `mtk_camera-v4l2-controls-common.h` from the
   latter.
2. **Kernel media patches** (in the kernel tree, committed separately):
   - `struct media_device.preserve_legacy_request_fields`
   - `media_pipeline_swap_entities()` in mc-entity.c
   - `v4l_legacy_requests` / `v4l_preserve_legacy_format` in v4l2-ioctl.c
     (also needed `video_get_user()` to take the `file` argument)
   - `subdev_legacy_requests` + the three legacy translators from
     `v4l2-subdev-legacy.h`
   - trace hooks `trace/hooks/v4l2core.h` and `v4l2mc.h`
3. **GenieZone headers.** `mtk_cam-seninf-ca.h` includes `<kree/system.h>`;
   this tree already has it under
   `vendor/device_modules/drivers/misc/mediatek/geniezone/public/kree/`, so
   only the include path was missing.

## Not verified

Nothing has been run on hardware yet. Compiling and closing the symbol table
is not the same as the ISP probing and streaming; expect DT/property and
power-domain work on top of this.
