#!/bin/bash
# XAGA-PORT: 把 auto_mbraink/mbrain_vhost 移植到 6.12：
#  1) 本文件使用了 NETLINK_EVENT_VIRTIOMSG，但 OSS drop 的 mbraink 公共头
#     没有该前缀常量（同目录另有一份被 vendor-inc 选中的同名头文件）。
#     只在本驱动内补一个兜底定义，避免改动公共头影响其它 mbraink 模块；
#     命名与同族常量保持一致 "NLEvent_VirtioMsg"。
#  2) 6.12 的 virtio_find_vqs() 改为接收 struct virtqueue_info[]（name+
#     callback 合一），不再接收分开的 vq_cbs[]/names[] 两个数组。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
C=$WS/kernel/kernel_device_modules-6.12/drivers/misc/mediatek/auto_mbraink/mbrain_vhost/mbraink_virtio_client.c
grep -q 'XAGA-PORT: mbraink-linux612' "$C" && { echo "已打过补丁: mbraink-linux612"; exit 0; }

python3 - "$C" <<'PY'
import sys
c = sys.argv[1]
src = open(c, encoding='utf-8').read()

anchor = '#include <mbraink_ioctl_struct_def.h>\n'
if anchor not in src:
    sys.exit("mbraink_virtio_client.c: mbraink_ioctl_struct_def.h include not found")
src = src.replace(anchor, anchor +
    '/* XAGA-PORT: mbraink-linux612 -- virtio event netlink prefix; the OSS\n'
    ' * mbraink header does not provide it.\n'
    ' */\n'
    '#ifndef NETLINK_EVENT_VIRTIOMSG\n'
    '#define NETLINK_EVENT_VIRTIOMSG\t\t"NLEvent_VirtioMsg"\n'
    '#endif\n', 1)

src = src.replace(
    "static int virtio_mbraink_probe(struct virtio_device *vdev)\n",
    "/* XAGA-PORT: mbraink-linux612 */\n"
    "static int virtio_mbraink_probe(struct virtio_device *vdev)\n", 1)

old = """\tvq_callback_t *vq_cbs[VIRTIO_MBRAINK_Q_COUNT] = {
\t\t\tmbraink_cmd_done,
\t\t\tmbraink_evt_done
\t};
\tconst char *names[VIRTIO_MBRAINK_Q_COUNT] = { "command", "event" };
"""
new = """\tstruct virtqueue_info vqs_info[VIRTIO_MBRAINK_Q_COUNT] = {
\t\t\t{ .name = "command", .callback = mbraink_cmd_done },
\t\t\t{ .name = "event", .callback = mbraink_evt_done },
\t};
"""
if old not in src:
    sys.exit("mbraink_virtio_client.c: vq_cbs/names block not found")
src = src.replace(old, new, 1)

old = """\terr = virtio_find_vqs(vdev, VIRTIO_MBRAINK_Q_COUNT, g_mbraink->vqs, vq_cbs, names,
\t\t\t      NULL);
"""
new = """\terr = virtio_find_vqs(vdev, VIRTIO_MBRAINK_Q_COUNT, g_mbraink->vqs, vqs_info,
\t\t\t      NULL);
"""
if old not in src:
    sys.exit("mbraink_virtio_client.c: virtio_find_vqs call not found")
src = src.replace(old, new, 1)
open(c, 'w', encoding='utf-8').write(src)

print("patched mbraink vhost for linux 6.12")
PY
