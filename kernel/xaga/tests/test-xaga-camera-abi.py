#!/usr/bin/env python3
"""Exercise the driver translators using native 6.12 UAPI wire layouts."""
from pathlib import Path
import subprocess
import tempfile

repo = Path(__file__).resolve().parents[3]
cam = repo / 'vendor/mediatek/kernel_modules/mtkcam/camsys/mt6895-camera'
source = r'''
#include <assert.h>
#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <stdio.h>
#include <errno.h>
#include <linux/v4l2-subdev.h>
typedef uint32_t u32;
typedef uint64_t u64;
typedef uint8_t u8;
#define static_assert _Static_assert
#define ARRAY_SIZE(a) (sizeof(a)/sizeof((a)[0]))
#define BIT(n) (1U << (n))
#define ENOIOCTLCMD 515
struct v4l2_subdev_state {};
struct v4l2_subdev;
struct pad_ops {
 int (*set_frame_interval)(struct v4l2_subdev *, struct v4l2_subdev_state *, struct v4l2_subdev_frame_interval *);
};
struct sd_ops { struct pad_ops *pad; };
struct v4l2_subdev { struct {unsigned int num_pads;} entity; struct sd_ops *ops; };
static u32 request_fd = 123, observed;
static int driver_set_fmt(struct v4l2_subdev *sd, struct v4l2_subdev_state *state, struct v4l2_subdev_format *f)
{ assert(f->stream == 0 && f->reserved[0] == request_fd); observed++; f->reserved[0]++; return 0; }
static int driver_set_selection(struct v4l2_subdev *sd, struct v4l2_subdev_state *state, struct v4l2_subdev_selection *s)
{ assert(s->stream == 0 && s->reserved[0] == request_fd); observed++; return -EIO; }
static int driver_interval(struct v4l2_subdev *sd, struct v4l2_subdev_state *state, struct v4l2_subdev_frame_interval *f)
{ assert(f->stream == 0 && f->which == V4L2_SUBDEV_FORMAT_TRY); assert(state == NULL); observed++; return 0; }
#define v4l2_subdev_call(sd, group, op, state, data) driver_##op(sd, state, data)
#include "mtk_cam-legacy-abi.h"
#include "mtk_camera-v4l2-controls-common.h"
#include "mtk_cam-legacy-controls.h"
int main(void)
{
 struct pad_ops pad = {.set_frame_interval=driver_interval};
 struct sd_ops ops = {&pad};
 struct v4l2_subdev sd = {.entity.num_pads=2, .ops=&ops};
 struct v4l2_subdev_format f = {.which=V4L2_SUBDEV_FORMAT_ACTIVE,.stream=123};
 struct v4l2_subdev_selection s = {.which=V4L2_SUBDEV_FORMAT_TRY,.stream=123};
 struct v4l2_subdev_frame_interval fi = {.stream=V4L2_SUBDEV_FORMAT_TRY,.pad=1};
 /* Last old tail word must survive even though native reserved[] is shorter. */
 f.reserved[6] = 0x76543210;
 assert(!mtk_cam_legacy_set_fmt(&sd, NULL, &f));
 assert(f.stream == 124 && f.reserved[6] == 0x76543210);
 assert(mtk_cam_legacy_set_selection(&sd, NULL, &s) == -EIO);
 assert(s.stream == 123);
 assert(!mtk_cam_legacy_set_frame_interval(&sd, &fi));
 assert(fi.stream == V4L2_SUBDEV_FORMAT_TRY && observed == 3);
 fi.stream = 99; assert(mtk_cam_legacy_set_frame_interval(&sd, &fi) == -EINVAL);
 fi.stream = 0; fi.pad = 2; assert(mtk_cam_legacy_set_frame_interval(&sd, &fi) == -EINVAL);
 fi.pad = 0; pad.set_frame_interval = NULL;
 assert(mtk_cam_legacy_set_frame_interval(&sd, &fi) == -ENOIOCTLCMD);
 assert(observed == 3);
 /* Fixed stock IDs catch header-order regressions, including NEXT flags. */
 assert(mtk_cam_ctrl_to_native(0x00981bdd) == V4L2_CID_FRAME_SYNC);
 assert(mtk_cam_ctrl_to_native(0x00981bf0) == V4L2_CID_MTK_SENSOR_INIT);
 assert(mtk_cam_ctrl_to_native(V4L2_CID_BRIGHTNESS) == V4L2_CID_BRIGHTNESS);
 for (unsigned i = 0; i < ARRAY_SIZE(mtk_cam_ctrl_ids); i++) {
  u32 old = mtk_cam_ctrl_ids[i].wire, native = mtk_cam_ctrl_ids[i].native;
  assert(mtk_cam_ctrl_to_native(old) == native);
  assert(mtk_cam_ctrl_from_native(native) == old);
  assert(mtk_cam_ctrl_to_native(old | V4L2_CTRL_FLAG_NEXT_CTRL) == (native | V4L2_CTRL_FLAG_NEXT_CTRL));
  for (unsigned j = i+1; j < ARRAY_SIZE(mtk_cam_ctrl_ids); j++) {
   assert(old != mtk_cam_ctrl_ids[j].wire);
   assert(native != mtk_cam_ctrl_ids[j].native);
  }
 }
 puts("PASS: legacy request tails, invalid pads/which, callback errors, and sensor control IDs");
}
'''
with tempfile.TemporaryDirectory() as directory:
    c = Path(directory) / 'camera.c'
    binary = Path(directory) / 'camera'
    c.write_text(source)
    subprocess.run(['cc', '-std=gnu11', '-Werror', '-fsanitize=address,undefined',
                    '-I'+str(repo / 'out/gki-device/usr/include'), '-I'+str(cam),
                    '-I'+str(cam / '../../include'), str(c), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
