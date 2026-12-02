#!/bin/bash
# XAGA-PORT: audio-ipi-scp-guard
# 6.12 OSS 树把 5.10 的 CONFIG_MTK_AUDIO_CM4_SUPPORT 编译期保护丢了，SCP IPI
# 路径（scp_send_message / scp_audio_ipi_registration / hook_scp_ipi_queue_*）
# 变成无条件引用，即使 is_audio_scp_support() 运行时返回 false 也要链接。
# xaga 的 CONFIG_MTK_SCP_AUDIO=n，这些符号的提供者（connscp.ko）依赖
# connectivity_* 外部 vendor 模块，导致 audio_ipi 符号不闭合。
# 修复：用 CONFIG_MTK_SCP_AUDIO 把 SCP 路径包起来，ADSP 路径不受影响。
set -euo pipefail
WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
A=$WS/kernel/kernel_device_modules-6.12/drivers/misc/mediatek/audio_ipi/common
python3 - "$A" <<'PY'
import sys, os
A = sys.argv[1]

def patch(fn, pairs):
    p = os.path.join(A, fn)
    s = open(p, encoding='utf-8').read()
    if 'XAGA-PORT: audio-ipi-scp-guard' in s:
        print('skip', fn); return
    for old, new in pairs:
        assert old in s, f'{fn}: anchor not found:\n{old[:80]}'
        s = s.replace(old, new, 1)
    open(p, 'w', encoding='utf-8').write(s)
    print('patched', fn)

# audio_messenger_ipi.c: scp_audio_ipi_registration
patch('audio_messenger_ipi.c', [(
"\tint ret_scp = 0;\n", ""
), (
"""	if (is_audio_scp_support()) {
		ret_scp = scp_audio_ipi_registration(
			   SCP_AUDIO_IPI_AUDIO,
			   audio_ipi_msg_dispatcher,
			   "audio");
		if (ret_scp != 0)
			pr_notice("scp_audio_ipi_registration fail!!");
	}
""",
"""	/* XAGA-PORT: audio-ipi-scp-guard -- xaga 无音频 SCP，链接期隔离 */
#if IS_ENABLED(CONFIG_MTK_SCP_AUDIO)
	if (is_audio_scp_support()) {
		int ret_scp = scp_audio_ipi_registration(
			   SCP_AUDIO_IPI_AUDIO,
			   audio_ipi_msg_dispatcher,
			   "audio");

		if (ret_scp != 0)
			pr_notice("scp_audio_ipi_registration fail!!");
	}
#endif
""")])

# adsp_ipi_queue.c: hook_scp_* 与 scp_send_message
patch('adsp_ipi_queue.c', [
(
"""	if (is_audio_scp_support()) {
		hook_scp_ipi_queue_send_msg_handler(scp_send_msg_to_queue_wrap);
		hook_scp_ipi_queue_recv_msg_handler(scp_dispatch_ipi_handler_to_queue_wrap);
	}
""",
"""	/* XAGA-PORT: audio-ipi-scp-guard -- xaga 无音频 SCP，链接期隔离 */
#if IS_ENABLED(CONFIG_MTK_SCP_AUDIO)
	if (is_audio_scp_support()) {
		hook_scp_ipi_queue_send_msg_handler(scp_send_msg_to_queue_wrap);
		hook_scp_ipi_queue_recv_msg_handler(scp_dispatch_ipi_handler_to_queue_wrap);
	}
#endif
"""),
(
"""	ret = scp_send_message(
		      (enum scp_audio_ipi_id)p_dsp_msg->ipi_id,
		      (void *)p_dsp_msg->buf,
		      p_dsp_msg->len,
		      1, /* wait until sent or timeout */
		      (enum scp_core_id)core_id);
""",
"""#if IS_ENABLED(CONFIG_MTK_SCP_AUDIO)
	ret = scp_send_message(
		      (enum scp_audio_ipi_id)p_dsp_msg->ipi_id,
		      (void *)p_dsp_msg->buf,
		      p_dsp_msg->len,
		      1, /* wait until sent or timeout */
		      (enum scp_core_id)core_id);
#else
	/* XAGA-PORT: audio-ipi-scp-guard -- 未启用音频 SCP 时不应走到这里 */
	ret = SCP_IPI_ERROR;
#endif
""")])
PY
