#!/usr/bin/env python3
"""Compile actual driver marshaling against the installed MT6895 firmware ABI.

Only the OF platform predicate is stubbed. Wire offsets/task IDs are independent
5.10 firmware fixtures, so changing the driver layout cannot update expectations.
Run on a 64-bit host with a C compiler; no phone or kernel headers required.
"""
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
DEV = ROOT / 'kernel/kernel_device_modules-6.12'
DSP = DEV / 'sound/soc/mediatek/audio_dsp'
IPI = DEV / 'drivers/misc/mediatek/audio_ipi'


def definition(text, pattern):
    match = re.search(pattern, text)
    assert match, pattern
    start = text.index('{', match.start())
    depth = 1
    end = start + 1
    while depth:
        depth += (text[end] == '{') - (text[end] == '}')
        end += 1
    return text[match.start():end]


header = (DSP / 'audio_buf.h').read_text()
source = (DSP / 'audio_buf.c').read_text()
code = '''#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include <errno.h>
static bool legacy;
static bool of_machine_is_compatible(const char *s) {(void)s; return legacy;}
'''
for name in ['buf_attr', 'ringbuf_bridge', 'audio_buffer', 'audio_hw_buffer',
             'mt6895_audio_hw_buffer']:
    code += definition(header, r'struct ' + name + r'\s*\{') + ';\n'
for name in ['mtk_dsp_hwbuf_to_firmware', 'mtk_dsp_hwbuf_from_firmware']:
    code += definition(source, r'void ' + name + r'\(') + '\n'
code += '#define IS_ENABLED(x) 0\n#include "audio_task.h"\n'
code += 'static bool mt6895_legacy_tasks;\n'
source = (IPI / 'common/audio_messenger_ipi.c').read_text()
for name in ['task_to_firmware', 'task_from_firmware']:
    code += definition(source, r'static (?:int|unsigned int) ' + name + r'\(') + '\n'
code += r'''
int main(void)
{
    struct audio_hw_buffer src = {0}, dst = {0};
    unsigned char expected[104] = {0}, wire[104], native[sizeof(src)];
    const int32_t fields[5] = {2, 11, 17, 1, 1};
    unsigned int task, firmware;
    _Static_assert(sizeof(struct audio_buffer) == 80, "firmware buffer prefix");
    _Static_assert(sizeof(struct mt6895_audio_hw_buffer) == 104, "firmware size");
    _Static_assert(offsetof(struct mt6895_audio_hw_buffer, ignore_irq) == 96,
                   "firmware ignore_irq offset");
    memset(&src.aud_buffer, 0x5a, sizeof(src.aud_buffer));
    src.hw_buffer = 2; src.audio_memiftype = 11; src.irq_num = 17;
    src.memory_type = 1; src.ignore_irq = 1; src.counter = 0x1234;
    memset(expected, 0x5a, 80);
    memcpy(expected + 80, fields, sizeof(fields));
    legacy = true;
    mtk_dsp_hwbuf_to_firmware(wire, &src);
    assert(!memcmp(wire, expected, sizeof(wire)));
    dst.counter = 0x4321;
    mtk_dsp_hwbuf_from_firmware(&dst, wire);
    assert(!memcmp(&dst.aud_buffer, &src.aud_buffer, sizeof(src.aud_buffer)));
    assert(dst.hw_buffer == 2 && dst.audio_memiftype == 11 && dst.irq_num == 17);
    assert(dst.memory_type == 1 && dst.ignore_irq == 1 && dst.counter == 0x4321);
    legacy = false;
    mtk_dsp_hwbuf_to_firmware(native, &src);
    assert(!memcmp(native, &src, sizeof(src)));
    mtk_dsp_hwbuf_from_firmware(&dst, native);
    assert(!memcmp(&dst, &src, sizeof(src)));
    mt6895_legacy_tasks = true;
    assert(task_to_firmware(TASK_SCENE_AUDPLAYBACK) == 9);
    assert(task_to_firmware(TASK_SCENE_AUDIO_CONTROLLER_HIFI3_A) == 26);
    assert(task_to_firmware(TASK_SCENE_AUDIO_CONTROLLER_CM4) == 30);
    for (firmware = 0; firmware <= 30; firmware++) {
        task = task_from_firmware(firmware);
        assert(task < TASK_SCENE_SIZE);
        assert(task_to_firmware(task) == (int)firmware);
    }
    assert(task_to_firmware(TASK_SCENE_DYNAMIC) == -EOPNOTSUPP);
    assert(task_to_firmware(TASK_SCENE_RV_SPK_PROCESS) == -EOPNOTSUPP);
    assert(task_from_firmware(31) == TASK_SCENE_INVALID);
    mt6895_legacy_tasks = false;
    for (task = 0; task < TASK_SCENE_SIZE; task++)
        assert(task_to_firmware(task) == (int)task);
    return 0;
}
'''
compiler = shutil.which('cc') or shutil.which('clang')
assert compiler, 'A host C compiler is required'
with tempfile.TemporaryDirectory(prefix='xaga-audio-abi-') as temp:
    c = Path(temp) / 'test.c'
    exe = Path(temp) / 'test'
    c.write_text(code)
    subprocess.run([compiler, '-std=c11', '-Wall', '-Wextra', '-Werror',
                    '-I', str(IPI / 'include'), str(c), '-o', str(exe)], check=True)
    subprocess.run([str(exe)], check=True)
print('PASS: MT6895 firmware task namespace and 104-byte buffer ABI; native passthrough')
