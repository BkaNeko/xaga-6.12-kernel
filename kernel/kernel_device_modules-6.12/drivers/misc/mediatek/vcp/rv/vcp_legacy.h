/* SPDX-License-Identifier: GPL-2.0 */
#ifndef __VCP_LEGACY_H__
#define __VCP_LEGACY_H__

/* MT6895 5.10 firmware channel numbers, indexed by the firmware ABI. */
static inline int vcp_legacy_channel(u32 wire_id)
{
	static const int channels[] = {
		IPI_OUT_VDEC_1, IPI_IN_VDEC_1, IPI_OUT_C_SLEEP_0,
		IPI_OUT_TEST_0, IPI_IN_VCP_ERROR_INFO_0, IPI_IN_VCP_READY_0,
		IPI_IN_VCP_RAM_DUMP_0, -EINVAL, -EINVAL,
		IPI_OUT_VENC_0, IPI_IN_VENC_0,
		IPI_OUT_VCP_MPOOL_0, IPI_IN_VCP_MPOOL_0,
		IPI_OUT_C_SLEEP_1, IPI_OUT_TEST_1, IPI_OUT_LOGGER_CTRL_0,
		IPI_OUT_VCPCTL_1, IPI_IN_VCP_ERROR_INFO_1,
		IPI_IN_LOGGER_CTRL_0, IPI_IN_VCP_READY_1,
		IPI_IN_VCP_RAM_DUMP_1, IPI_OUT_VCP_MPOOL_1,
		IPI_IN_VCP_MPOOL_1,
	};

	if (wire_id >= ARRAY_SIZE(channels))
		return -EINVAL;
	return channels[wire_id];
}

#endif
