/* SPDX-License-Identifier: GPL-2.0 */
#ifndef MTK_CAM_LEGACY_CONTROLS_H
#define MTK_CAM_LEGACY_CONTROLS_H
#include "../../include/xaga-camera-legacy-controls.h"

/* 5.10 xaga sensor IDs, decoded before invoking the native 6.12 ctrl helpers. */
struct mtk_cam_ctrl_id { u32 wire, native; };
static const struct mtk_cam_ctrl_id mtk_cam_ctrl_ids[] = {
	{ 0x00981bdd, V4L2_CID_FRAME_SYNC },
	{ 0x00981be5, V4L2_CID_MAX_EXP_TIME },
	{ 0x00981bd2, V4L2_CID_MTK_ANTI_FLICKER },
	{ 0x00981bd3, V4L2_CID_MTK_AWB_GAIN },
	{ 0x00981bed, V4L2_CID_MTK_CSI_PARAM },
	{ 0x00981bec, V4L2_CID_MTK_CUST_SENSOR_PIXEL_RATE },
	{ 0x00981be4, V4L2_CID_MTK_DEBUG_CMD },
	{ 0x00981bd5, V4L2_CID_MTK_DUAL_GAIN },
	{ 0x00981be7, V4L2_CID_MTK_FRAME_DESC },
	{ 0x00981bda, V4L2_CID_MTK_HDR_ATR },
	{ 0x00981bd7, V4L2_CID_MTK_HDR_SHUTTER },
	{ 0x00981bdc, V4L2_CID_MTK_HDR_TRI_GAIN },
	{ 0x00981bdb, V4L2_CID_MTK_HDR_TRI_SHUTTER },
	{ 0x00981bd6, V4L2_CID_MTK_IHDR_SHUTTER_GAIN },
	{ 0x00981bde, V4L2_CID_MTK_MAX_FPS },
	{ 0x00981bea, V4L2_CID_MTK_MSTREAM_MODE },
	{ 0x00981beb, V4L2_CID_MTK_N_1_MODE },
	{ 0x00981bd9, V4L2_CID_MTK_PDFOCUS_AREA },
	{ 0x00981bf0, V4L2_CID_MTK_SENSOR_INIT },
	{ 0x00981be6, V4L2_CID_MTK_SENSOR_PIXEL_RATE },
	{ 0x00981be9, V4L2_CID_MTK_SENSOR_POWER },
	{ 0x00981bef, V4L2_CID_MTK_SENSOR_RESET },
	{ 0x00981be8, V4L2_CID_XAGA_SENSOR_STATIC_PARAM },
	{ 0x00981bee, V4L2_CID_MTK_SENSOR_TEST_PATTERN_DATA },
	{ 0x00981bd8, V4L2_CID_MTK_SHUTTER_FRAME_LENGTH },
	{ 0x00981bd4, V4L2_CID_MTK_SHUTTER_GAIN_SYNC },
	{ 0x00981bf1, V4L2_CID_MTK_SOF_TIMEOUT_VALUE },
	{ 0x00981bdf, V4L2_CID_XAGA_STAGGER_AE_CTRL },
	{ 0x00981be1, V4L2_CID_MTK_STAGGER_INFO },
	{ 0x00981bd1, V4L2_CID_MTK_TEMPERATURE },
	{ 0x00981be0, V4L2_CID_SEAMLESS_SCENARIOS },
	{ 0x00981be2, V4L2_CID_STAGGER_TARGET_SCENARIO },
	{ 0x00981be3, V4L2_CID_START_SEAMLESS_SWITCH },
};
static inline u32 mtk_cam_ctrl_to_native(u32 id)
{
	u32 flags = id & (V4L2_CTRL_FLAG_NEXT_CTRL | V4L2_CTRL_FLAG_NEXT_COMPOUND);
	u32 value = id & ~(V4L2_CTRL_FLAG_NEXT_CTRL | V4L2_CTRL_FLAG_NEXT_COMPOUND);
	unsigned int i;

	for (i = 0; i < ARRAY_SIZE(mtk_cam_ctrl_ids); i++)
		if (value == mtk_cam_ctrl_ids[i].wire)
			return mtk_cam_ctrl_ids[i].native | flags;
	return id;
}
static inline u32 mtk_cam_ctrl_from_native(u32 id)
{
	unsigned int i;

	for (i = 0; i < ARRAY_SIZE(mtk_cam_ctrl_ids); i++)
		if (id == mtk_cam_ctrl_ids[i].native)
			return mtk_cam_ctrl_ids[i].wire;
	return id;
}
#endif
