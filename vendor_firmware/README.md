# MT6895 vendor firmware (xaga bring-up)

These blobs are copied from the public
`RengokuSensei/android_kernel_modules_xiaomi_mt6895-6.12` reference tree
(originally extracted from the xaga stock firmware). They are **proprietary
Xiaomi/MediaTek binaries, not GPL**; they are included only for local
bring-up and must not be redistributed as part of a commercial release.

Layout:

```
vendor_firmware/mediatek/mt6895/
├── gz/        gz.bin / gz.img
├── tee/       tee.bin / tee.img
├── sspm/      sspm.bin / sspm.img
├── mcupm/     mcupm.bin / mcupm.img
└── pi_img/    pi_img.bin / pi_img.img
```

`make -C initramfs` copies these into both `/lib/firmware` and
`/vendor/firmware` inside the bring-up ramdisk. For a production image they
belong in the vendor_boot/vendor partition, not in the GPL source tree.
