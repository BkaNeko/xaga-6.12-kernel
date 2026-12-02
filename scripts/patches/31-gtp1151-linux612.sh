#!/bin/bash
# XAGA-PORT: 把 Goodix GT1151 触摸驱动移植到 6.12：
#  1) mm_segment_t 已在 5.10 随 set_fs() 一起删除，fw_update_info.old_fs
#     本来就是未使用字段，直接去掉；
#  2) i2c_driver 的 probe 不再带 id 参数、remove 改为 void；
#     platform_driver 的 remove 同样改为 void；
#  3) gpio_set_debounce(int, int) 整数 GPIO API 已删除，改成
#     gpiod_set_debounce(gpio_to_desc(), ...)，保留原 debounce 语义；
#  4) pinctrl consumer API 缺头文件；
#  5) met_ftrace_touch.h 用 TRACE_INCLUDE_PATH "."，需要把源码目录加入
#     include path，否则 define_trace.h 里的 "./met_ftrace_touch.h" 找不到。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
D=$WS/kernel/kernel_device_modules-6.12/drivers/input/touchscreen/GTP1151
H=$D/gt1x_tpd_common.h
C=$D/gt1x_tpd.c
P=$D/tpd_control.c
MK=$D/Makefile
grep -q 'XAGA-PORT: gtp1151-linux612' "$C" && { echo "已打过补丁: gtp1151-linux612"; exit 0; }

python3 - "$H" "$C" "$P" "$MK" <<'PY'
import sys

h, c, p, mk = sys.argv[1:5]

# 1. mm_segment_t field (never referenced anywhere)
src = open(h, encoding='utf-8').read()
old = "\tmm_segment_t old_fs;\n"
new = ("\t/* XAGA-PORT: gtp1151-linux612 -- 6.12 已无 mm_segment_t/set_fs，"
       "本字段从未使用 */\n")
if old not in src:
    sys.exit("gt1x_tpd_common.h: mm_segment_t field not found")
open(h, 'w', encoding='utf-8').write(src.replace(old, new, 1))

# 2. gt1x_tpd.c API fixups
src = open(c, encoding='utf-8').read()
anchor = "#include <linux/suspend.h>\n"
if anchor not in src:
    sys.exit("gt1x_tpd.c: suspend include anchor not found")
src = src.replace(anchor, anchor +
    "#include <linux/pinctrl/consumer.h>\n"
    "#include <linux/gpio/consumer.h>\n"
    "/* XAGA-PORT: gtp1151-linux612 */\n", 1)

old = """static int tpd_i2c_probe(struct i2c_client *client,
\t\t\t\tconst struct i2c_device_id *id);
static int tpd_i2c_detect(struct i2c_client *client,
\t\t\t\tstruct i2c_board_info *info);
static int tpd_i2c_remove(struct i2c_client *client);
"""
new = """static int tpd_i2c_probe(struct i2c_client *client);
static int tpd_i2c_detect(struct i2c_client *client,
\t\t\t\tstruct i2c_board_info *info);
static void tpd_i2c_remove(struct i2c_client *client);
"""
if old not in src:
    sys.exit("gt1x_tpd.c: i2c forward declarations not found")
src = src.replace(old, new, 1)

old = """static s32 tpd_i2c_probe(struct i2c_client *client,
\t\t\t\tconst struct i2c_device_id *id)
"""
new = "static s32 tpd_i2c_probe(struct i2c_client *client)\n"
if old not in src:
    sys.exit("gt1x_tpd.c: tpd_i2c_probe definition not found")
src = src.replace(old, new, 1)

old = """static int tpd_i2c_remove(struct i2c_client *client)
{
\tgt1x_deinit();

\treturn 0;
}
"""
new = """static void tpd_i2c_remove(struct i2c_client *client)
{
\tgt1x_deinit();
}
"""
if old not in src:
    sys.exit("gt1x_tpd.c: tpd_i2c_remove definition not found")
src = src.replace(old, new, 1)

old = "\t\t\tgpio_set_debounce(ints[0], ints[1]);\n"
new = ("\t\t\t/* XAGA-PORT: gtp1151-linux612 -- 整数 GPIO 接口已删除，"
       "改用 descriptor API */\n"
       "\t\t\tgpiod_set_debounce(gpio_to_desc(ints[0]), ints[1]);\n")
if old not in src:
    sys.exit("gt1x_tpd.c: gpio_set_debounce call not found")
src = src.replace(old, new, 1)
open(c, 'w', encoding='utf-8').write(src)

# 3. tpd_control.c platform_driver remove is void since 6.11
src = open(p, encoding='utf-8').read()
old = "static int tpd_remove(struct platform_device *pdev);\n"
new = "static void tpd_remove(struct platform_device *pdev);\n"
if old not in src:
    sys.exit("tpd_control.c: tpd_remove declaration not found")
src = src.replace(old, new, 1)
old = """static int tpd_remove(struct platform_device *pdev)
{
\tinput_unregister_device(tpd->dev);
\treturn 0;
}
"""
new = """static void tpd_remove(struct platform_device *pdev)
{
\tinput_unregister_device(tpd->dev);
}
"""
if old not in src:
    sys.exit("tpd_control.c: tpd_remove definition not found")
src = src.replace(old, new, 1)
open(p, 'w', encoding='utf-8').write(src)

# 4. Makefile: TRACE_INCLUDE_PATH "." resolves against -I dirs
src = open(mk, encoding='utf-8').read()
if 'XAGA-PORT: gtp1151-linux612' not in src:
    if not src.endswith('\n'):
        src += '\n'
    src += ("# XAGA-PORT: gtp1151-linux612 -- met_ftrace_touch.h is included\n"
            "# via TRACE_INCLUDE_PATH \".\"; make the source dir an include root.\n"
            "ccflags-y += -I$(src)\n")
    open(mk, 'w', encoding='utf-8').write(src)

print("patched GTP1151 for linux 6.12")
PY
