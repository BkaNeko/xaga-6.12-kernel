/* SPDX-License-Identifier: GPL-2.0 */
#ifndef MTK_CAM_COMPAT_H
#define MTK_CAM_COMPAT_H
int mtk_cam_legacy_open(struct file *file);
int mtk_cam_legacy_release(struct file *file);
long mtk_cam_legacy_video_ioctl(struct file *file, unsigned int cmd, unsigned long arg);
int mtk_cam_legacy_restore_format(struct file *file, struct v4l2_format *format);
void mtk_cam_legacy_restore_selection(struct file *file, struct v4l2_selection *selection);
void mtk_cam_legacy_install_media(struct mtk_cam_device *cam);
void mtk_cam_legacy_install_subdevs(struct v4l2_device *v4l2);
void mtk_cam_fill_format_description(struct v4l2_fmtdesc *format, const char **description);
int mtk_cam_switch_pipeline(struct media_entity *old, struct media_entity *next);
#endif
