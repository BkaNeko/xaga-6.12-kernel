# elliptic — ported, blocked on an SCP IPI ABI conflict

Sources for the MTK elliptic audio-offload interface, taken from the xaga 6.12
reference tree (kurukurunel-xaga, `platform/mt6895/elliptic/`). Kbuild is
written and the module compiles up to two undeclared identifiers.

## The blocker

`io_modules/mtk/elliptic_data_mtk_io.c` needs three symbols that this tree's
SCP headers do not define:

    SCP_ELLIPTIC_DEBUG_MEM      (reserved-memory slot)
    IPI_OUT_ELLIPTIC_ULTRA_0
    IPI_IN_ELLIPTIC_ULTRA_0

In the reference tree those IPI channels sit at **39 and 40** in
`scp/include/scp.h`. In *this* tree, `scp/include/scp_rv.h` already assigns
those two numbers to something else:

    39  IPI_OUT_AOV_SCP
    40  IPI_IN_SCP_AOV

So adding the elliptic entries at the reference's numbers would collide with
AOV, and — worse — an IPI channel number is an ABI with the SCP firmware
image in use. The stock xaga `scp.img` expects one particular numbering, and
nothing in this tree records which layout it uses. Guessing wrong means
audio-offload IPIs land on the wrong channel.

## To finish it

1. Determine which SCP firmware layout the device actually boots (stock 5.10
   `scp.img`), i.e. whether 39/40 is AOV or ELLIPTIC in that build.
2. Add `IPI_OUT_ELLIPTIC_ULTRA_0` / `IPI_IN_ELLIPTIC_ULTRA_0` at the numbers
   that firmware expects, and a free reserved-memory id for
   `SCP_ELLIPTIC_DEBUG_MEM` in `scp_reservedmem_define.h`.
3. Re-check that the AOV channels still point where that firmware expects.

Unresolved on purpose: an audio-offload interface is not worth risking the
SCP channel map during bring-up.
