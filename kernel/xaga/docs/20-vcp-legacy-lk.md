# Stock xaga LK VCP loading

Keep both `core_nums = <1>` and `core-nums = <1>` in the VCP node.
The stock LK reads the underscore spelling, while the new Linux driver reads
the hyphen spelling. LK also requires vcp_sramSize and vcp_dramSize.

On the actual phone LK, the core_nums property lookup is at payload address
0x3aadc..0x3aaf8. A missing property selects zero. Subsequent reservation and
firmware load logic uses that count. Keeping only the Linux spelling produced
a reproducible firmware instruction-fetch exception about 15 ms after normal
RTOS feature registration. The original frame saved RA 0xf332; the preceding
firmware code dispatches a callback through initialized DRAM data.

Adding only core_nums to the already bootable DTB removed that failure:

- Normal RTOS feature registration starts VCP and receives READY.
- Held powered from uptime 27.410 to 89.041 seconds, still READY at shutdown.
- Three additional power-up/power-down cycles each returned READY.
- Kernel log recorded zero VCP watchdog handlers and zero reset workers.
- SCP remains READY after testing; no permanent diagnostic RTOS vote remains.

The original 5.10 xaga helper does not use the modern slp_ctrl_data sleep
commands. The old IPI test sends exactly one 0x5a5a word, rather than the modern
three-word profiling structure. Restore that legacy test path, reject modern
sleep debug commands for legacy firmware, and exclude legacy firmware from the
always-on sleep-IPI voting path. Use the GPR vcp_awake_lock/unlock handshake.

Live protocol validation using normal VDEC and VENC feature registration:
20 iterations for each client, all awake locks, single-word test sends and awake
unlocks return zero while READY remains true. These tests verify firmware
communication, not the end-to-end codec data path.

A temporary test of an explicit LK-range IOMMU mapping did not fix the original
failure and was removed. The startup repair requires no new permanent mapping,
no bootloader/firmware writes and no always-on VCP diagnostic module.
