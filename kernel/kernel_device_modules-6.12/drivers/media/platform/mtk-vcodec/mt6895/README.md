# MT6895 firmware ABI on GKI 6.12

This implementation retains the codec message IDs and shared VSI structures
used by the original xaga VCP firmware. The generic codec one directory above
uses a newer firmware protocol and cannot be substituted for this interface.

Baseline: MiCode/Xiaomi_Kernel_OpenSource, `xaga-s-oss`, commit
`56ec519f688b624acf71a2dc3b81dd29dd23664b`,
`drivers/media/platform/mtk-vcodec` (root, vdec, venc and v2).
`source-manifest.json` records the original blob and SHA-256 for each file.
The vb2 private view came from that tree's `mtk-videobuf/mtk_dma_contig.h`.

The VCU control module remains the native 6.12 `../../mtk-vcu` implementation;
all callers use its current header. VCP calls use the real exported status API,
including feature-specific readiness, generation and reset operations. No GKI
exports or core configuration are added.

Linux adaptations include the vb2 buffer-count API and DMA attach callbacks,
current private vb2 layout, unlocked dma-buf mapping helpers, iosys_map,
runtime-PM larb ownership, void platform remove callbacks, codec control-class
names and DMA_BUF namespace imports. Strict Clang 22 diagnostics are retained.
Unused host-only property scratch space was removed from venc_enc_param;
firmware-visible structures were not resized. Log parsing scratch space uses
heap allocation instead of exceeding the kernel stack-frame limit.

Run `python3 kernel/xaga/tests/test-vcodec-mt6895-abi.py` from the repository.
It checks compiled firmware record layouts and numeric message IDs, the
mailbox slot layout and the vb2 view against the unchanged GKI binary.

Runtime decoding is still under investigation; module load and codec
registration alone are not evidence of working hardware decoding.
