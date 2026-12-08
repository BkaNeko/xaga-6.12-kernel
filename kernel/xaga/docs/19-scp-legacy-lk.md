# SCP on the stock xaga bootloader

The stock LK consumes `scp_sramSize` from the `mediatek,scp` node before
Linux starts. Keep it alongside the modern `scp-sram-size`, with the same
0x180000 value. Removing the old spelling makes LK select zero as the
firmware length cap. LK still copies the first 0x2000 bytes of the loader,
so SCP starts but faults when it calls code beyond the loader. Region metadata
then reports `ap_firmware_size=0`, and SCP never sends READY.

This was verified against the device's LK binary: property lookup at payload
0x710fc, zero fallback at 0x71124, size getter at 0x71224, and firmware size
clamping/store at 0x2b8f4..0x2b904. Adding the old property restored firmware
size to 0x17e600 and SCP READY without modifying bootloader or firmware.
Zero code words in TCM during early AP init alone are not a fault: only the
loader may be present before SCP has copied the remaining firmware.

Load `sensorhub.ko` immediately after `scp.ko` in the normal boot manifest.
The deferred module is otherwise not loaded by Android's original 5.10
modules, and the sensor HAL caches an incomplete sensor list. Avoid late
HAL restarts: replacing its list after system_server starts caused a
SensorService abort during diagnosis. Recovery does not need sensorhub.

Validation on 6.12.58 with original firmware:

- SCP READY; full boot completed.
- Android enumerates 32 sensors including lsm6dsoq_acc and lsm6dsoq_gyro.
- An Android NDK event-queue probe enabled both sensors, received 176
  accelerometer and 84 gyroscope events, with no non-increasing timestamps.
- Accelerometer approximately (0.20, 0.30, 9.83) m/s² while resting;
  gyroscope delivered nonconstant measurements.

The current compatibility stack also retains the old SCP memory reservations,
SMC command limitations and hf_manager ioctl ABI.
These remain separate requirements from the LK property and load ordering.
Camera stabilization/recording must be verified separately after sensors return.

Extended testing found a periodic firmware assertion at sensorhub transceiver.c:370.
The branch at firmware 0x3bbc4 requires a 48-byte payload. The prior 16-byte
time-sync compatibility change must not be applied to this firmware; retain the
complete sensor_comm_timesync payload. The rebuilt image passed a 65-second NDK event test: 3401 accelerometer
and 3399 gyroscope samples, strictly increasing per-sensor timestamps. After
more than two minutes of uptime SCP remained READY, its recovery budget stayed
at the initial 100000, and dmesg contained zero SCP reset-work entries.
