/* SPDX-License-Identifier: GPL-2.0 */
#ifndef XAGA_CAMERA_LEGACY_CONTROLS_H
#define XAGA_CAMERA_LEGACY_CONTROLS_H
/* Internal aliases avoid changing the native control sizes or IDs. The
 * camera ioctl frontend maps the 5.10 wire IDs to these controls.
 */
#define V4L2_CID_XAGA_SENSOR_STATIC_PARAM 0x00986a00
#define V4L2_CID_XAGA_STAGGER_AE_CTRL     0x00986a01
struct xaga_sensor_static_param {
	__u32 scenario_id, fps, vblank, hblank, pixelrate, cust_pixelrate;
};
struct xaga_hdr_ae {
	__u32 exposure[5];
	__u32 gain[5];
	__u32 actions, subsample_tags;
};
#endif
