// SPDX-License-Identifier: GPL-2.0 WITH Linux-syscall-note
#include <mali_kbase.h>
#include <mali_kbase_config.h>
#include <gpufreq_v2.h>

static struct kbase_platform_config mt6895_platform_config;

struct kbase_platform_config *kbase_get_platform_config(void)
{
	return &mt6895_platform_config;
}

static int mt6895_platform_init(struct kbase_device *kbdev)
{
	int ret;

	if (!gpufreq_driver_ready())
		return dev_err_probe(kbdev->dev, -EPROBE_DEFER, "GPUFREQ is not ready\n");

	/* Hold one power reference while validating the CSF and EGL interfaces. */
	ret = gpufreq_power_control(GPU_PWR_ON);
	if (ret < 0)
		return dev_err_probe(kbdev->dev, ret, "failed to power on MT6895 GPU\n");

	dev_info(kbdev->dev, "MT6895 GPU is powered for CSF bring-up\n");
	return 0;
}

static void mt6895_platform_term(struct kbase_device *kbdev)
{
	int ret = gpufreq_power_control(GPU_PWR_OFF);

	if (ret < 0)
		dev_err(kbdev->dev, "failed to release GPU power reference: %d\n", ret);
}

struct kbase_platform_funcs_conf mt6895_platform_funcs = {
	.platform_init_func = mt6895_platform_init,
	.platform_term_func = mt6895_platform_term,
};
