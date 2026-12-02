# xaga bring-up initramfs (6.12)

Copied from the mainline work tree and reduced to what the Android 6.12 port
needs: a freestanding `init` that mounts devtmpfs, loads the curated stage-1
modules, copies the WiFi/BT NVRAM blobs out of `nvdata`, and (by default)
brings up adbd over USB.

## Source tree location

`initramfs/` remains at the repository root alongside `scripts/` and `docs/`; it is not part of the relocated kernel, vendor device-module, or `dtbo/` source trees.


```
make -C initramfs            # -> initramfs.cpio.lz4
make -C initramfs clean
```

Knobs: `KO_DIR` (module pool, default `../out/vb-modules`), `STAGE1_NAMES`
(`../out/images/layers/stage1.names`), `XAGA_DEFAULT_ADB`, `XAGA_HANG_AT_INIT`,
`XAGA_NO_WDT`. `build-all.sh` calls this with the defaults.

## Where the log goes

There is no UART and adb is usually the thing being debugged, so init writes
to the raw `vendor_boot_b` partition (`/dev/sdc73`, 64 MiB, unused while
booting slot A). The whole partition is used:

```
[0, 1 MiB)        init text trace, append-only, capped (CINIT:, USBREG: ...)
[1 MiB, 63 MiB)   31 rotating slots x 2 MiB, each a full kernel-ring copy
                  prefixed with "XAGAKLOG slot=<n> seq=<n> len=<n>"
```

The kernel ring is 2 MiB (`CONFIG_LOG_BUF_SHIFT=21`) and wraps within minutes
of Android boot, so rotating full snapshots keeps the early probes; the
snapshot header lets the parser put them back in order.

Read it back with SP Flash Tool and run:

```
python3 ../hw/xagapro/parse-vbootb-trace.py <readback> [--init|--kernel|--grep RE]
```

## Register dump

`usbregs.c` is a static aarch64 binary that mmaps `/dev/mem` and dumps the
mtu3 MAC/IPPC and U2 PHY registers (needs `CONFIG_DEVMEM`). init runs it right
after the UDC bind and every 60 s, and copies `/usbregs.out` into the text
trace. It is what identified the LK-left `DTM0` PHY overrides.
