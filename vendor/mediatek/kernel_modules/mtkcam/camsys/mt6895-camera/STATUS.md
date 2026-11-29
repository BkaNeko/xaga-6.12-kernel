# MT6895 ISP driver port

The port targets the existing xaga 6.12.38-4k kernel ABI. The kernel source
matches the working baseline `3c31a43268688b6f3621b9e331095d31386dfb48`.
The earlier media-core fields, trace hooks, pipeline export and fd-table export
are reverted. No new kernel API is required by these drivers.

The driver owns compatibility with the stock 64-bit camera HAL:

- Video ioctl callbacks restore vendor request fields after native V4L2
  validation; saved input is serialized per open file, never stored globally.
- Media setup-link retains the request FD in the camera device while holding
  `graph_mutex`; all other media commands use the native operations.
- Legacy subdev request tails and old sensor control IDs are translated at
  this driver's subdev frontend. Native STREAMS clients and compat32 clients
  use the native ioctl path. The interval-which capability is respected.
- Control requests use exported V4L2 helpers, including bounded extended-control
  arrays, request FDs, error indices, event subscriptions and event IDs.
- Sensor pipeline transfer stops and restarts the ISP's embedded pipeline
  through exported media APIs. It restores references on a failed start;
  distinct active pipelines and core-allocated pipelines are rejected.
  The driver never writes media-core pad membership lists.

The overlay retains the ISP-private resource layout including `sink_fmt`.
Shared sensor definitions come from one common header; the stock control IDs
are recorded explicitly in `mtk_cam-legacy-controls.h`.

## Build and validation

Use Clang 22 with an existing output directory containing the exact kernel
configuration and `Module.symvers`. Build vendor dependencies first (CCU,
CCD remoteproc/RPMSG, VMM regulator, imgsensor/frame-sync, IOMMU, DRM and AEE),
then run:

```sh
CLANG=/path/to/llvm-22 LD_LIBRARY_PATH=/path/to/llvm-libraries \
  scripts/build-camera.sh
```

`build-vendor-one.sh` accepts a vendor/device_modules-relative directory,
including `../mediatek/kernel_modules/...`, followed by optional Kbuild
configuration overrides. All module paths must stay under `vendor/`.
`vendor-symbols.py` includes external vendor providers and removes self exports.

Intermediate builds may use `KBUILD_MODPOST_WARN=1` to resolve dependencies in
multiple passes. They are not evidence of a publishable module set. Run
`scripts/audit-modules.py` against the actual final .ko files and original
kernel symbol table; any missing provider, CRC mismatch, duplicate export,
namespace/license mismatch or dependency cycle is an error. Both packaging
entry points enforce this check.

Host regression tests (ASan/UBSan) cover legacy request tails/control IDs,
pipeline reference transfer/rollback and CCD fd reuse. Export installed UAPI
headers first for the camera ABI test:

```sh
make -C kernel O="$PWD/out" ARCH=arm64 headers_install
python3 tests/test-xaga-camera-abi.py
python3 tests/test-xaga-camera-pipeline.py
python3 tests/test-xaga-ccd-ownership.py
python3 tests/test-xaga-fp-context.py
python3 tests/test-module-audit.py
```

## Hardware validation still required

The changes have not yet been tested on a phone. Compilation and a valid
module ABI do not establish that the ISP probes or streams. Check DT nodes,
power domains, HAL requests and sensor switching on hardware.

CCD follows userspace ownership of exported dma-buf FDs. Its put operation
retires the driver's export record and does not close a potentially reused
process FD. Verify that the installed CCD consumer closes its descriptors
and that its descriptor count remains bounded across repeated camera sessions.

FPC1022 is the selected fingerprint variant. Goodix is an alternative driver,
not a prerequisite for an FPC platform node. The module exclusion list also
keeps Trustonic RPMB, alternate touch ICs, old MCUPM and the incompatible
legacy EMI ISR hook out of the xaga image.
