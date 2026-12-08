/* SPDX-License-Identifier: GPL-2.0 */
/* Xaga 5.10 HAL ABI: 20 scenarios. Modern callbacks retain their ABI. */
#ifndef _XAGA_LEGACY_HAL_H
#define _XAGA_LEGACY_HAL_H
struct xaga_legacy_sensor_info {

	MUINT8 SensorClockFreq; /* MHz */
	MUINT8 SensorCameraPreviewFrameRate;
	MUINT8 SensorVideoFrameRate;
	MUINT8 SensorStillCaptureFrameRate;
	MUINT8 SensorWebCamCaptureFrameRate;

	/* SENSOR_CLOCK_POLARITY_HIGH/SENSOR_CLOCK_POLARITY_Low */
	MUINT8 SensorClockPolarity;
	MUINT8 SensorClockFallingPolarity;
	MUINT8 SensorClockRisingCount;  /* 0..15 */
	MUINT8 SensorClockFallingCount; /* 0..15 */
	MUINT8 SensorClockDividCount;   /* 0..15 */
	MUINT8 SensorPixelClockCount;   /* 0..15 */
	MUINT8 SensorDataLatchCount;    /* 0..15 */
	MUINT8 SensorHsyncPolarity;
	MUINT8 SensorVsyncPolarity;
	MUINT8 SensorInterruptDelayLines;
	MINT32 SensorResetActiveHigh;
	MUINT32 SensorResetDelayCount;
	enum ACDK_SENSOR_INTERFACE_TYPE_ENUM SensroInterfaceType;
	enum ACDK_SENSOR_OUTPUT_DATA_FORMAT_ENUM SensorOutputDataFormat;
	enum ACDK_SENSOR_MIPI_LANE_NUMBER_ENUM SensorMIPILaneNumber;
	MUINT32 YUVAwbDelayFrame;
	MUINT32 YUVEffectDelayFrame;
	MUINT32 DelayFrame[20];
	MUINT16 SensorDrivingCurrent;
	MUINT8 SensorMasterClockSwitch;

	/* The frame of setting shutter default 0 for TG int */
	MUINT8 AEShutDelayFrame;

	/* The frame of setting sensor gain */
	MUINT8 AESensorGainDelayFrame;
	MUINT8 AEISPGainDelayFrame;

	/* The delay frame of setting frame length  */
	MUINT8 FrameTimeDelayFrame;
	MUINT8 SensorWidthSampling;
	MUINT8 SensorHightSampling;
	MUINT8 SensorPacketECCOrder;
	enum SENSOR_MIPI_TYPE_ENUM MIPIsensorType;
	MUINT8 SensorCaptureOutputJPEG; /* JPEG file or not? */
	MUINT8 SensorModeNum;
	MUINT8 IHDR_Support;
	MUINT16 IHDR_LE_FirstLine;
	MUINT8 TEMPERATURE_SUPPORT;
	MUINT8 ZHDR_Mode;
	/* 0: NO PDAF, 1: PDAF Raw Data mode, 2:PDAF VC mode(Full),
	 * 3:PDAF VC mode(Binning), 4: PDAF DualPD Raw Data mode,
	 * 5: PDAF DualPD VC mode
	 */
	MUINT8 PDAF_Support;
	MUINT8 HDR_Support;/*0: NO HDR, 1: iHDR, 2:mvHDR, 3:zHDR*/
	MUINT8 DPCM_INFO;

	MUINT8 PerFrameCTL_Support;
	enum SENSOR_SCAM_DATA_CHANNEL_ENUM SCAM_DataNumber;
	MUINT8 SCAM_DDR_En;
	MUINT8 SCAM_CLK_INV;
	MUINT8 SCAM_DEFAULT_DELAY;
	MUINT8 SCAM_CRC_En;
	MUINT8 SCAM_SOF_src;
	MUINT32 SCAM_Timeout_Cali;
	MUINT32 SensorMIPIDeskew;
	MUINT16 SensorHorFOV;
	MUINT16 SensorVerFOV;
	MUINT16 SensorOrientation;
	MUINT32 SensorModuleID;
};
static_assert(sizeof(struct xaga_legacy_sensor_info) == 184);
static void xaga_pack_legacy_sensor_info(void *buffer)
{
 const struct ACDK_SENSOR_INFO_STRUCT *src = buffer;
 struct xaga_legacy_sensor_info dst = { 0 };
 dst.SensorClockFreq = src->SensorClockFreq;
 dst.SensorCameraPreviewFrameRate = src->SensorCameraPreviewFrameRate;
 dst.SensorVideoFrameRate = src->SensorVideoFrameRate;
 dst.SensorStillCaptureFrameRate = src->SensorStillCaptureFrameRate;
 dst.SensorWebCamCaptureFrameRate = src->SensorWebCamCaptureFrameRate;
 dst.SensorClockPolarity = src->SensorClockPolarity;
 dst.SensorClockFallingPolarity = src->SensorClockFallingPolarity;
 dst.SensorClockRisingCount = src->SensorClockRisingCount;
 dst.SensorClockFallingCount = src->SensorClockFallingCount;
 dst.SensorClockDividCount = src->SensorClockDividCount;
 dst.SensorPixelClockCount = src->SensorPixelClockCount;
 dst.SensorDataLatchCount = src->SensorDataLatchCount;
 dst.SensorHsyncPolarity = src->SensorHsyncPolarity;
 dst.SensorVsyncPolarity = src->SensorVsyncPolarity;
 dst.SensorInterruptDelayLines = src->SensorInterruptDelayLines;
 dst.SensorResetActiveHigh = src->SensorResetActiveHigh;
 dst.SensorResetDelayCount = src->SensorResetDelayCount;
 dst.SensroInterfaceType = src->SensroInterfaceType;
 dst.SensorOutputDataFormat = src->SensorOutputDataFormat;
 dst.SensorMIPILaneNumber = src->SensorMIPILaneNumber;
 dst.YUVAwbDelayFrame = src->YUVAwbDelayFrame;
 dst.YUVEffectDelayFrame = src->YUVEffectDelayFrame;
 memcpy(dst.DelayFrame, src->DelayFrame, sizeof(dst.DelayFrame));
 dst.SensorDrivingCurrent = src->SensorDrivingCurrent;
 dst.SensorMasterClockSwitch = src->SensorMasterClockSwitch;
 dst.AEShutDelayFrame = src->AEShutDelayFrame;
 dst.AESensorGainDelayFrame = src->AESensorGainDelayFrame;
 dst.AEISPGainDelayFrame = src->AEISPGainDelayFrame;
 dst.FrameTimeDelayFrame = src->FrameTimeDelayFrame;
 dst.SensorWidthSampling = src->SensorWidthSampling;
 dst.SensorHightSampling = src->SensorHightSampling;
 dst.SensorPacketECCOrder = src->SensorPacketECCOrder;
 dst.MIPIsensorType = src->MIPIsensorType;
 dst.SensorCaptureOutputJPEG = src->SensorCaptureOutputJPEG;
 dst.SensorModeNum = src->SensorModeNum;
 dst.IHDR_Support = src->IHDR_Support;
 dst.IHDR_LE_FirstLine = src->IHDR_LE_FirstLine;
 dst.TEMPERATURE_SUPPORT = src->TEMPERATURE_SUPPORT;
 dst.ZHDR_Mode = src->ZHDR_Mode;
 dst.PDAF_Support = src->PDAF_Support;
 dst.HDR_Support = src->HDR_Support;
 dst.DPCM_INFO = src->DPCM_INFO;
 dst.PerFrameCTL_Support = src->PerFrameCTL_Support;
 dst.SCAM_DataNumber = src->SCAM_DataNumber;
 dst.SCAM_DDR_En = src->SCAM_DDR_En;
 dst.SCAM_CLK_INV = src->SCAM_CLK_INV;
 dst.SCAM_DEFAULT_DELAY = src->SCAM_DEFAULT_DELAY;
 dst.SCAM_CRC_En = src->SCAM_CRC_En;
 dst.SCAM_SOF_src = src->SCAM_SOF_src;
 dst.SCAM_Timeout_Cali = src->SCAM_Timeout_Cali;
 dst.SensorMIPIDeskew = src->SensorMIPIDeskew;
 dst.SensorHorFOV = src->SensorHorFOV;
 dst.SensorVerFOV = src->SensorVerFOV;
 dst.SensorOrientation = src->SensorOrientation;
 dst.SensorModuleID = src->SensorModuleID;
 memcpy(buffer, &dst, sizeof(dst));
}
static void xaga_pack_legacy_resolution(void *buffer)
{
 const struct ACDK_SENSOR_RESOLUTION_INFO_STRUCT *src = buffer;
 struct { u16 width[20]; u16 height[20]; } dst;
 memcpy(dst.width, src->SensorWidth, sizeof(dst.width));
 memcpy(dst.height, src->SensorHeight, sizeof(dst.height));
 memcpy(buffer, &dst, sizeof(dst));
}
struct xaga_legacy_vc_entry {
	MUINT16 VC_FEATURE;
	MUINT16 VC_ID;
	MUINT16 VC_DataType;
	MUINT16 VC_SIZEH_PIXEL;
	MUINT16 VC_SIZEV;
	MUINT16 DT_REMAP_TO_TYPE;
	MUINT16 VC_SIZEH_BYTE;
	MUINT16 VC_OUTPUT_FORMAT;
	MUINT16 pad;
};
struct xaga_legacy_vc_info {
	MUINT16 VC_Num;
	MUINT16 VC_PixelNum;
	MUINT16 ModeSelect;
	MUINT16 EXPO_Ratio;
	MUINT16 ODValue;
	MUINT16 RG_STATSMODE;
	struct xaga_legacy_vc_entry vc_info[9];
	MUINT16 updated;
};
static_assert(sizeof(struct xaga_legacy_vc_info) == 176);
static void xaga_pack_legacy_vc_info(void *buffer)
{
 const struct SENSOR_VC_INFO2_STRUCT *src = buffer;
 struct xaga_legacy_vc_info dst = { 0 };
 int i;
 memcpy(&dst, src, offsetof(struct xaga_legacy_vc_info, vc_info));
 for (i = 0; i < 9; i++)
  memcpy(&dst.vc_info[i], &src->vc_info[i], sizeof(dst.vc_info[i]));
 dst.updated = src->updated;
 memcpy(buffer, &dst, sizeof(dst));
}
#endif
