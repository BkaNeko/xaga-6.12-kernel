// SPDX-License-Identifier: GPL-2.0
/* Old xaga HAL wire compatibility belongs to this driver, not V4L2 core. */
#include <linux/compat.h>
#include <linux/uaccess.h>
#include <media/media-devnode.h>
#include <media/v4l2-fh.h>
#include <media/v4l2-ctrls.h>
#include <media/v4l2-event.h>
#include <media/v4l2-ioctl.h>
#include <media/videobuf2-v4l2.h>
#include "mtk_cam.h"
#include "mtk_cam-compat.h"
#include "mtk_cam-legacy-abi.h"
#include "mtk_camera-v4l2-controls-common.h"
#include "mtk_cam-legacy-controls.h"

/* Native video_ioctl2 still checks priority, type, locks and device lifetime.
 * Only our callbacks see the original vendor tail, saved per file descriptor.
 */
struct mtk_cam_legacy_fh {
	struct v4l2_fh fh;
	struct mutex ioctl_lock;
	unsigned int cmd;
	union {
		struct v4l2_format format;
		struct v4l2_selection selection;
	} wire;
};

int mtk_cam_legacy_open(struct file *file)
{
	struct mtk_cam_legacy_fh *fh = kzalloc(sizeof(*fh), GFP_KERNEL);

	if (!fh)
		return -ENOMEM;
	mutex_init(&fh->ioctl_lock);
	v4l2_fh_init(&fh->fh, video_devdata(file));
	file->private_data = &fh->fh;
	v4l2_fh_add(&fh->fh, file);
	return 0;
}

int mtk_cam_legacy_release(struct file *file)
{
	struct mtk_cam_legacy_fh *fh = container_of(file->private_data,
		struct mtk_cam_legacy_fh, fh);

	mutex_destroy(&fh->ioctl_lock);
	/* fh is first: the standard release also frees our allocation. */
	return vb2_fop_release(file);
}

int mtk_cam_legacy_restore_format(struct file *file, struct v4l2_format *format)
{
	struct mtk_cam_legacy_fh *fh = container_of(file->private_data,
		struct mtk_cam_legacy_fh, fh);

	if (in_compat_syscall() ||
	    (fh->cmd != VIDIOC_S_FMT && fh->cmd != VIDIOC_TRY_FMT))
		return 0;
	if (format->type != fh->wire.format.type)
		return -EAGAIN;
	if (format->type == V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE ||
	    format->type == V4L2_BUF_TYPE_VIDEO_OUTPUT_MPLANE)
		memcpy(format->fmt.pix_mp.reserved, fh->wire.format.fmt.pix_mp.reserved,
			sizeof(format->fmt.pix_mp.reserved));
	return 0;
}

void mtk_cam_legacy_restore_selection(struct file *file, struct v4l2_selection *s)
{
	struct mtk_cam_legacy_fh *fh = container_of(file->private_data,
		struct mtk_cam_legacy_fh, fh);

	if (!in_compat_syscall() && fh->cmd == VIDIOC_S_SELECTION)
		s->reserved[0] = fh->wire.selection.reserved[0];
}

long mtk_cam_legacy_video_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct mtk_cam_legacy_fh *fh = container_of(file->private_data,
		struct mtk_cam_legacy_fh, fh);
	void __user *user = (void __user *)arg;
	long ret;

	if (mutex_lock_interruptible(&fh->ioctl_lock))
		return -ERESTARTSYS;
	fh->cmd = 0;
	if (!in_compat_syscall()) {
		size_t size = cmd == VIDIOC_S_FMT || cmd == VIDIOC_TRY_FMT ?
			sizeof(fh->wire.format) : cmd == VIDIOC_S_SELECTION ?
			sizeof(fh->wire.selection) : 0;

		if (size && copy_from_user(&fh->wire, user, size)) {
			ret = -EFAULT;
			goto unlock;
		}
		if (size)
			fh->cmd = cmd;
	}
	ret = video_ioctl2(file, cmd, arg);
	if (!ret && cmd == VIDIOC_ENUM_FMT) {
		struct v4l2_fmtdesc fmt;
		const char *description = NULL;

		if (copy_from_user(&fmt, user, sizeof(fmt))) {
			ret = -EFAULT;
			goto unlock;
		}
		mtk_cam_fill_format_description(&fmt, &description);
		if (description) {
			strscpy(fmt.description, description, sizeof(fmt.description));
			if (copy_to_user(user, &fmt, sizeof(fmt)))
				ret = -EFAULT;
		}
	}
unlock:
	fh->cmd = 0;
	mutex_unlock(&fh->ioctl_lock);
	return ret;
}

/* These private copies live for the module lifetime, including open fds.
 * All operations other than the old wire commands go through the native ops.
 */
static DEFINE_MUTEX(frontend_lock);
static struct media_file_operations media_ops;
static const struct media_file_operations *native_media_ops;
static struct v4l2_file_operations subdev_ops;
static const struct v4l2_file_operations *native_subdev_ops;

static long mtk_cam_media_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct media_device *mdev = media_devnode_data(file)->media_dev;
	struct mtk_cam_device *cam = container_of(mdev, struct mtk_cam_device, media_dev);
	struct media_link_desc desc;
	struct media_entity *entity, *source = NULL, *sink = NULL;
	struct media_link *link;
	int ret = -EINVAL;

	if (cmd != MEDIA_IOC_SETUP_LINK)
		return native_media_ops->ioctl(file, cmd, arg);
	if (copy_from_user(&desc, (void __user *)arg, sizeof(desc)))
		return -EFAULT;
	if (mutex_lock_interruptible(&mdev->graph_mutex))
		return -ERESTARTSYS;
	media_device_for_each_entity(entity, mdev) {
		if (media_entity_id(entity) == desc.source.entity)
			source = entity;
		if (media_entity_id(entity) == desc.sink.entity)
			sink = entity;
	}
	if (!source || !sink || desc.source.index >= source->num_pads ||
	    desc.sink.index >= sink->num_pads)
		goto unlock;
	link = media_entity_find_link(&source->pads[desc.source.index],
		&sink->pads[desc.sink.index]);
	if (!link)
		goto unlock;
	cam->link_request_fd = desc.reserved[0];
	ret = __media_entity_setup_link(link, desc.flags);
	cam->link_request_fd = 0;
unlock:
	mutex_unlock(&mdev->graph_mutex);
	if (!ret && copy_to_user((void __user *)arg, &desc, sizeof(desc)))
		ret = -EFAULT;
	return ret;
}

/* Match video_usercopy's bounded extended-control array handling. Payload
 * pointers remain userspace pointers: the native ctrl helpers copy payloads.
 */
static long mtk_cam_legacy_ext_ctrls(struct file *file, unsigned int cmd,
	unsigned long arg)
{
	struct video_device *vdev = video_devdata(file);
	struct v4l2_subdev *sd = vdev_to_v4l2_subdev(vdev);
	struct v4l2_fh *fh = file->private_data;
	struct v4l2_ext_controls controls;
	struct v4l2_ext_control __user *user_controls;
	struct v4l2_ext_control *array = NULL;
	unsigned int count, i;
	int ret;

	if (!fh->ctrl_handler)
		return -ENOTTY;
	if (copy_from_user(&controls, (void __user *)arg, sizeof(controls)))
		return -EFAULT;
	user_controls = controls.controls;
	count = controls.count;
	if (count > V4L2_CID_MAX_CTRLS)
		return -EINVAL;
	if (count) {
		array = memdup_user(user_controls, array_size(count, sizeof(*array)));
		if (IS_ERR(array))
			return PTR_ERR(array);
	}
	for (i = 0; i < count; i++)
		array[i].id = mtk_cam_ctrl_to_native(array[i].id);
	controls.controls = array;
	switch (cmd) {
	case VIDIOC_G_EXT_CTRLS:
		ret = v4l2_g_ext_ctrls(fh->ctrl_handler, vdev,
			sd->v4l2_dev->mdev, &controls);
		break;
	case VIDIOC_S_EXT_CTRLS:
		ret = v4l2_s_ext_ctrls(fh, fh->ctrl_handler, vdev,
			sd->v4l2_dev->mdev, &controls);
		break;
	default:
		ret = v4l2_try_ext_ctrls(fh->ctrl_handler, vdev,
			sd->v4l2_dev->mdev, &controls);
		break;
	}
	for (i = 0; i < count; i++)
		array[i].id = mtk_cam_ctrl_from_native(array[i].id);
	/* Native extended-control ioctls return error_idx and sizes on error. */
	controls.controls = user_controls;
	if ((count && copy_to_user(user_controls, array, count * sizeof(*array))) ||
	    copy_to_user((void __user *)arg, &controls, sizeof(controls)))
		ret = -EFAULT;
	kfree(array);
	return ret;
}

static long mtk_cam_legacy_ctrl_ioctl(struct file *file, unsigned int cmd,
	unsigned long arg)
{
	struct video_device *vdev = video_devdata(file);
	struct v4l2_subdev *sd = vdev_to_v4l2_subdev(vdev);
	struct v4l2_fh *fh = file->private_data;
	union {
		struct v4l2_queryctrl query;
		struct v4l2_query_ext_ctrl query_ext;
		struct v4l2_querymenu menu;
		struct v4l2_control ctrl;
		struct v4l2_event_subscription subscription;
		struct v4l2_event event;
	} wire = {};
	void __user *user = (void __user *)arg;
	size_t size;
	int ret;

	switch (cmd) {
	case VIDIOC_G_EXT_CTRLS:
	case VIDIOC_S_EXT_CTRLS:
	case VIDIOC_TRY_EXT_CTRLS:
		return mtk_cam_legacy_ext_ctrls(file, cmd, arg);
	case VIDIOC_QUERYCTRL: size = sizeof(wire.query); break;
	case VIDIOC_QUERY_EXT_CTRL: size = sizeof(wire.query_ext); break;
	case VIDIOC_QUERYMENU: size = sizeof(wire.menu); break;
	case VIDIOC_G_CTRL:
	case VIDIOC_S_CTRL: size = sizeof(wire.ctrl); break;
	case VIDIOC_SUBSCRIBE_EVENT:
	case VIDIOC_UNSUBSCRIBE_EVENT: size = sizeof(wire.subscription); break;
	case VIDIOC_DQEVENT: size = sizeof(wire.event); break;
	default: return -ENOIOCTLCMD;
	}
	if (cmd != VIDIOC_DQEVENT && copy_from_user(&wire, user, size))
		return -EFAULT;
	if (cmd == VIDIOC_SUBSCRIBE_EVENT || cmd == VIDIOC_UNSUBSCRIBE_EVENT) {
		if (wire.subscription.type == V4L2_EVENT_CTRL)
			wire.subscription.id = mtk_cam_ctrl_to_native(wire.subscription.id);
		return cmd == VIDIOC_SUBSCRIBE_EVENT ?
			v4l2_subdev_call(sd, core, subscribe_event, fh, &wire.subscription) :
			v4l2_subdev_call(sd, core, unsubscribe_event, fh, &wire.subscription);
	}
	if (cmd == VIDIOC_DQEVENT) {
		if (!(sd->flags & V4L2_SUBDEV_FL_HAS_EVENTS))
			return -ENOIOCTLCMD;
		ret = v4l2_event_dequeue(fh, &wire.event, file->f_flags & O_NONBLOCK);
		if (!ret && wire.event.type == V4L2_EVENT_CTRL)
			wire.event.id = mtk_cam_ctrl_from_native(wire.event.id);
	} else {
		if (!fh->ctrl_handler)
			return -ENOTTY;
		/* These four native structures all begin with their u32 control ID. */
		wire.ctrl.id = mtk_cam_ctrl_to_native(wire.ctrl.id);
		switch (cmd) {
		case VIDIOC_QUERYCTRL:
			ret = v4l2_queryctrl(fh->ctrl_handler, &wire.query); break;
		case VIDIOC_QUERY_EXT_CTRL:
			ret = v4l2_query_ext_ctrl(fh->ctrl_handler, &wire.query_ext); break;
		case VIDIOC_QUERYMENU:
			ret = v4l2_querymenu(fh->ctrl_handler, &wire.menu); break;
		case VIDIOC_G_CTRL:
			ret = v4l2_g_ctrl(fh->ctrl_handler, &wire.ctrl); break;
		default:
			ret = v4l2_s_ctrl(fh, fh->ctrl_handler, &wire.ctrl); break;
		}
		wire.ctrl.id = mtk_cam_ctrl_from_native(wire.ctrl.id);
	}
	if (!ret && copy_to_user(user, &wire, size))
		ret = -EFAULT;
	return ret;
}

static long mtk_cam_subdev_legacy_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct video_device *vdev = video_devdata(file);
	struct v4l2_subdev *sd = vdev_to_v4l2_subdev(vdev);
	struct v4l2_subdev_fh *fh = to_v4l2_subdev_fh(file->private_data);
	struct v4l2_subdev_state *state;
	union {
		struct v4l2_subdev_format format;
		struct v4l2_subdev_selection selection;
		struct v4l2_subdev_frame_interval interval;
	} wire;
	u32 which;
	size_t size;
	int ret;

	if (!sd->v4l2_dev)
		return -ENODEV;
	ret = mtk_cam_legacy_ctrl_ioctl(file, cmd, arg);
	if (ret != -ENOIOCTLCMD)
		return ret;
	switch (cmd) {
	case VIDIOC_SUBDEV_S_FMT: size = sizeof(wire.format); break;
	case VIDIOC_SUBDEV_S_SELECTION: size = sizeof(wire.selection); break;
	case VIDIOC_SUBDEV_S_FRAME_INTERVAL: size = sizeof(wire.interval); break;
	default: return -ENOIOCTLCMD;
	}
	if (copy_from_user(&wire, (void __user *)arg, size))
		return -EFAULT;
	which = cmd == VIDIOC_SUBDEV_S_FMT ? wire.format.which :
		cmd == VIDIOC_SUBDEV_S_SELECTION ? wire.selection.which : wire.interval.stream;
	if (which != V4L2_SUBDEV_FORMAT_TRY && which != V4L2_SUBDEV_FORMAT_ACTIVE)
		return -EINVAL;
	if (which == V4L2_SUBDEV_FORMAT_ACTIVE &&
	    test_bit(V4L2_FL_SUBDEV_RO_DEVNODE, &vdev->flags))
		return -EPERM;
	state = which == V4L2_SUBDEV_FORMAT_TRY ? fh->state :
		v4l2_subdev_get_unlocked_active_state(sd);
	if (state)
		v4l2_subdev_lock_state(state);
	switch (cmd) {
	case VIDIOC_SUBDEV_S_FMT:
		ret = mtk_cam_legacy_set_fmt(sd, state, &wire.format); break;
	case VIDIOC_SUBDEV_S_SELECTION:
		ret = mtk_cam_legacy_set_selection(sd, state, &wire.selection); break;
	default:
		ret = mtk_cam_legacy_set_frame_interval(sd, &wire.interval); break;
	}
	if (state)
		v4l2_subdev_unlock_state(state);
	if (!ret && copy_to_user((void __user *)arg, &wire, size))
		ret = -EFAULT;
	return ret;
}

/* Preserve the native subdev lock and registered-device checks for every
 * translated operation. Forwarding to native fops is always done unlocked.
 */
static long mtk_cam_subdev_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
	struct video_device *vdev = video_devdata(file);
	struct v4l2_subdev *sd = vdev_to_v4l2_subdev(vdev);
	struct v4l2_subdev_fh *fh = to_v4l2_subdev_fh(file->private_data);
	long ret = -ENODEV;

	if (in_compat_syscall() || (fh->client_caps & V4L2_SUBDEV_CLIENT_CAP_STREAMS) ||
	    (cmd == VIDIOC_SUBDEV_S_FRAME_INTERVAL &&
	     (fh->client_caps & V4L2_SUBDEV_CLIENT_CAP_INTERVAL_USES_WHICH)))
		return native_subdev_ops->unlocked_ioctl(file, cmd, arg);
	switch (cmd) {
	case VIDIOC_SUBDEV_S_FMT:
	case VIDIOC_SUBDEV_S_SELECTION:
	case VIDIOC_SUBDEV_S_FRAME_INTERVAL:
	case VIDIOC_QUERYCTRL:
	case VIDIOC_QUERY_EXT_CTRL:
	case VIDIOC_QUERYMENU:
	case VIDIOC_G_CTRL:
	case VIDIOC_S_CTRL:
	case VIDIOC_G_EXT_CTRLS:
	case VIDIOC_S_EXT_CTRLS:
	case VIDIOC_TRY_EXT_CTRLS:
	case VIDIOC_SUBSCRIBE_EVENT:
	case VIDIOC_UNSUBSCRIBE_EVENT:
	case VIDIOC_DQEVENT:
		break;
	default:
		return native_subdev_ops->unlocked_ioctl(file, cmd, arg);
	}
	if (vdev->lock && mutex_lock_interruptible(vdev->lock))
		return -ERESTARTSYS;
	if (video_is_registered(vdev) && sd->v4l2_dev)
		ret = mtk_cam_subdev_legacy_ioctl(file, cmd, arg);
	if (vdev->lock)
		mutex_unlock(vdev->lock);
	return ret == -ENOIOCTLCMD ? -ENOTTY : ret;
}

void mtk_cam_legacy_install_media(struct mtk_cam_device *cam)
{
	mutex_lock(&frontend_lock);
	if (!native_media_ops) {
		native_media_ops = cam->media_dev.devnode->fops;
		media_ops = *native_media_ops;
		media_ops.owner = THIS_MODULE;
		media_ops.ioctl = mtk_cam_media_ioctl;
	}
	WRITE_ONCE(cam->media_dev.devnode->fops, &media_ops);
	mutex_unlock(&frontend_lock);
}

void mtk_cam_legacy_install_subdevs(struct v4l2_device *v4l2)
{
	struct v4l2_subdev *sd;

	mutex_lock(&frontend_lock);
	v4l2_device_for_each_subdev(sd, v4l2) {
		if (!sd->devnode || sd->devnode->fops == &subdev_ops)
			continue;
		if (!native_subdev_ops) {
			native_subdev_ops = sd->devnode->fops;
			subdev_ops = *native_subdev_ops;
			subdev_ops.owner = THIS_MODULE;
			subdev_ops.unlocked_ioctl = mtk_cam_subdev_ioctl;
		}
		WRITE_ONCE(sd->devnode->fops, &subdev_ops);
	}
	mutex_unlock(&frontend_lock);
}

/* Rebuild membership through exported media APIs; never edit pipe->pads.
 * The route is changed at the request boundary while graph_mutex is held.
 */
int mtk_cam_switch_pipeline(struct media_entity *old, struct media_entity *next)
{
	struct media_device *mdev = old->graph_obj.mdev;
	struct media_pipeline *pipe = NULL;
	struct media_pad *old_pad = NULL, *new_pad;
	unsigned int i, refs;
	int ret = 0;

	if (!mdev || mdev != next->graph_obj.mdev || !next->num_pads)
		return -EINVAL;
	mutex_lock(&mdev->graph_mutex);
	for (i = 0; i < old->num_pads; i++) {
		struct media_pipeline *p = media_pad_pipeline(&old->pads[i]);

		if (p && pipe && p != pipe) { ret = -EBUSY; goto unlock; }
		if (p) { pipe = p; old_pad = &old->pads[i]; }
	}
	if (!pipe || old == next)
		goto unlock;
	/* The ISP embeds its pipeline. Core-allocated pipelines are freed by
	 * the final stop, so they cannot be restarted through a saved pointer.
	 */
	if (pipe->allocated || !pipe->start_count) {
		ret = -EOPNOTSUPP;
		goto unlock;
	}
	for (i = 0; i < next->num_pads; i++) {
		struct media_pipeline *p = media_pad_pipeline(&next->pads[i]);

		if (p && p != pipe) { ret = -EBUSY; goto unlock; }
	}
	new_pad = &next->pads[0];
	refs = pipe->start_count;
	for (i = 0; i < refs; i++)
		__media_pipeline_stop(old_pad);
	for (i = 0; i < refs; i++) {
		ret = __media_pipeline_start(new_pad, pipe);
		if (ret)
			break;
	}
	if (ret) {
		while (i--)
			__media_pipeline_stop(new_pad);
		/* Restore the caller's original reference count on failure. */
		for (i = 0; i < refs; i++) {
			int rollback = __media_pipeline_start(old_pad, pipe);

			if (rollback) { ret = rollback; break; }
		}
	}
unlock:
	mutex_unlock(&mdev->graph_mutex);
	return ret;
}
