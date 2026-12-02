#!/bin/bash
# XAGA-PORT: 把 mtk-isp/imgsys 移植到 6.12：
#  1) vzalloc()/vfree() 需要 <linux/vmalloc.h>（6.12 不再间接头文件带入）；
#  2) of_find_device_by_node() 需要 <linux/of_platform.h>；
#  3) v4l2_subdev_get_try_format/crop() 已被 v4l2_subdev_state_get_*() 取代；
#  4) vb2_queue.min_buffers_needed 已删除（默认值就是 0，等价去掉赋值）；
#  5) dma_set_max_seg_size() 改为返回 void；
#  6) platform_driver.remove 返回 void。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
D=$WS/kernel/kernel_device_modules-6.12/drivers/media/platform/mtk-isp/imgsys
DH=$D/mtk_imgsys-dev.h
CQ=$D/mtk_imgsys-cmdq.c
V4=$D/mtk_imgsys-v4l2.c
PH=$D/mtk_imgsys-probe.h
grep -q 'XAGA-PORT: imgsys-linux612' "$V4" && { echo "已打过补丁: imgsys-linux612"; exit 0; }

python3 - "$DH" "$CQ" "$V4" "$PH" <<'PY'
import sys

dh, cq, v4, ph = sys.argv[1:5]

# 1. vmalloc helpers used by dev/sys/v4l2/cmdq-plat (all include mtk_imgsys-dev.h)
src = open(dh, encoding='utf-8').read()
anchor = "#include <linux/types.h>\n"
if anchor not in src:
    sys.exit("mtk_imgsys-dev.h: types include anchor not found")
src = src.replace(anchor, anchor + "#include <linux/vmalloc.h>\n", 1)
# marker lives in the .c file; this header change is covered by the same patch
open(dh, 'w', encoding='utf-8').write(src)

# 2. of_find_device_by_node
src = open(cq, encoding='utf-8').read()
anchor = "#include <linux/platform_device.h>\n"
if anchor not in src:
    sys.exit("mtk_imgsys-cmdq.c: platform_device include anchor not found")
src = src.replace(anchor, anchor + "#include <linux/of_platform.h>\n", 1)
old = """static int mtk_imgsys_cmdq_remove(struct platform_device *pdev)
{
\tdev_dbg(&pdev->dev, "- E. imgsys cmdq driver remove\\n");
\tdevm_kfree(&pdev->dev, imgsys_cmdq_dev);
\tdev_dbg(&pdev->dev, "- X. imgsys cmdq driver remove success\\n");
\treturn 0;
}
"""
new = """static void mtk_imgsys_cmdq_remove(struct platform_device *pdev)
{
\tdev_dbg(&pdev->dev, "- E. imgsys cmdq driver remove\\n");
\tdevm_kfree(&pdev->dev, imgsys_cmdq_dev);
\tdev_dbg(&pdev->dev, "- X. imgsys cmdq driver remove success\\n");
}
"""
if old not in src:
    sys.exit("mtk_imgsys-cmdq.c: mtk_imgsys_cmdq_remove definition not found")
src = src.replace(old, new, 1)
open(cq, 'w', encoding='utf-8').write(src)

src = open(v4, encoding='utf-8').read()

# marker + v4l2 state API
src = src.replace(
    "static int mtk_imgsys_subdev_get_fmt(struct v4l2_subdev *sd,\n",
    "/* XAGA-PORT: imgsys-linux612 */\n"
    "static int mtk_imgsys_subdev_get_fmt(struct v4l2_subdev *sd,\n", 1)

pairs = [
    ("v4l2_subdev_get_try_format(sd, state, pad)",
     "v4l2_subdev_state_get_format(state, pad)"),
    ("v4l2_subdev_get_try_crop(sd, state, sel->pad)",
     "v4l2_subdev_state_get_crop(state, sel->pad)"),
]
for old, new in pairs:
    if old not in src:
        sys.exit("mtk_imgsys-v4l2.c: %s not found" % old)
    src = src.replace(old, new)

# 3. vb2_queue.min_buffers_needed removed; 0 was the default anyway
old = "\tvbq->min_buffers_needed = 0;\n"
if old not in src:
    sys.exit("mtk_imgsys-v4l2.c: min_buffers_needed assignment not found")
src = src.replace(old, "", 1)

# 4. dma_set_max_seg_size returns void
old = """\tif (pdev->dev.dma_parms) {
\t\tret = dma_set_max_seg_size(imgsys_dev->dev, (unsigned int)DMA_BIT_MASK(34));
\t\tif (ret)
\t\t\tdev_info(imgsys_dev->dev, "Failed to set DMA segment size\\n");
\t}
"""
new = """\tif (pdev->dev.dma_parms)
\t\tdma_set_max_seg_size(imgsys_dev->dev, (unsigned int)DMA_BIT_MASK(34));
"""
if old not in src:
    sys.exit("mtk_imgsys-v4l2.c: dma_set_max_seg_size block not found")
src = src.replace(old, new, 1)

# 5. platform_driver.remove -> void
old = "int mtk_imgsys_remove(struct platform_device *pdev)\n"
new = "void mtk_imgsys_remove(struct platform_device *pdev)\n"
if old not in src:
    sys.exit("mtk_imgsys-v4l2.c: mtk_imgsys_remove definition not found")
src = src.replace(old, new, 1)
old = """\timgsys_cmdq_release(imgsys_dev);

\treturn 0;
}
EXPORT_SYMBOL(mtk_imgsys_remove);
"""
new = """\timgsys_cmdq_release(imgsys_dev);
}
EXPORT_SYMBOL(mtk_imgsys_remove);
"""
if old not in src:
    sys.exit("mtk_imgsys-v4l2.c: mtk_imgsys_remove tail not found")
src = src.replace(old, new, 1)
open(v4, 'w', encoding='utf-8').write(src)

src = open(ph, encoding='utf-8').read()
old = "int mtk_imgsys_remove(struct platform_device *pdev);\n"
new = "void mtk_imgsys_remove(struct platform_device *pdev);\n"
if old not in src:
    sys.exit("mtk_imgsys-probe.h: mtk_imgsys_remove declaration not found")
src = src.replace(old, new, 1)
open(ph, 'w', encoding='utf-8').write(src)

print("patched imgsys for linux 6.12")
PY
