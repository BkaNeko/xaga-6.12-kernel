# Xaga camera compatibility with the 5.10 vendor HAL

The 6.12 camera modules now enumerate five logical devices (three public).
Main-camera preview and a saved JPEG were verified on the device. The owner
also verified front, macro and ultrawide operation.

The legacy sensor HAL uses an 88-byte sensor-info ioctl and an 8-byte
scenario/pixel-clock ioctl. Keep their modern equivalents and translate the
old requests separately. Losing the latter query made AE submit zero exposure;
restoring it returned a 1.44 GHz clock and restored real preview images.

Other wire layouts also need conversion: 20 scenarios rather than 67,
184-byte sensor information, 80-byte resolution arrays, nine 18-byte VC
entries in a 176-byte VC object, and a 460-byte PDAF object. The static-parameter
and AE controls use independent 24-byte and 48-byte legacy aliases, preserving
the modern control sizes and callbacks.

ISP71 shares `swfrm_info_t` with the vendor daemon. Xaga includes a
`req_sbuf_kva` pointer after the first offset; omitting it shifts the echoed
request pointer and caused a kernel fault in `imgsys_scp_handler`. Resolve the
job from the running list and validate its echoed address before dereferencing.
Ordinary requests must enter and leave that list even without `JOB_RUN`.

Select the ISP71 AIE backend for MT6895. The ISP7S/7SP backend does not bind
`mediatek,aie-hw3.0`, leaving the HAL's `/dev/media2` absent. Keep the ISP71
headers ahead of the flattened vendor header pool for ISP, HCP and CMDQ builds.
CCU uses the old 1 MiB log allocation and message-before-ack shared layout.

## Reproducible runtime package

Build modules against `out/gki-device` with `build-vendor-one.sh`, then package
an audited module pool with:

```
python3 kernel/xaga/scripts/package-camera-runtime.py \
  --modules out/gki-device/package-camera-preview-working/lib/modules \
  --output camera-compat-ksu.zip
```

The reversible KernelSU service loads the explicit closure after boot and
sets `/dev/mtk_ccd` to cameraserver:camera 0660, which stock ueventd lacks a
rule for. It restarts the camera HAL once the modules are available. The
vendor_boot image keeps the boot-tested normal/recovery module lists;
installing that image alone does not replace this late-load step.

## Recording limitation and evidence

Without SCP, Android lists neither gyroscope nor accelerometer. Vidhance
crashes on a null sensor reader in `Platform::enableSensor`. The runtime
service disables `vendor.vidhance.enabled` only while either required motion
sensor is missing, and enables it when both are enumerated. This is ordinary
recording without electronic stabilization, not a repair of SCP.

A saved recording was validated with ffprobe and fully decoded with ffmpeg:
1920x1080 H.264, 30 fps, 188 frames, 6.272 seconds; AAC stereo at 48 kHz;
19,434,208 bytes; no decode errors. Camera HAL PID remained unchanged.
SCP readiness and EIS remain open; higher resolutions/frame rates are not
covered by this check.

Validation also included camera ABI/pipeline sanitizer tests, legacy control
conversion and buffer guards, old pixel-clock ioctl/error propagation, all
ISP71 shared-frame field offsets against the original Xiaomi 5.10 headers,
and full 474-module vendor_boot/DTB/DTBO integrity checks.
