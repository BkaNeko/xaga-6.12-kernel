// SPDX-License-Identifier: GPL-2.0
/*
 * Copyright (c) 2015-2019, MICROTRUST Incorporated
 * All Rights Reserved.
 *
 */
#include <linux/slab.h>
#include <linux/module.h>
#include <linux/mutex.h>
#include "teei_fp.h"
#include "teei_client_transfer_data.h"
#include <imsg_log.h>
#include <linux/vmalloc.h>

static DEFINE_MUTEX(fp_context_lock);
static DEFINE_MUTEX(fp_uuid_lock);
static struct TEEC_Context context;
static int context_initialized;
static struct TEEC_UUID uuid_fp = { 0x7778c03f, 0xc30c, 0x4dd0,
{ 0xa3, 0x19, 0xea, 0x29, 0x64, 0x3d, 0x4d, 0x4b } };
static int __send_fp_command(void *buffer, unsigned long size)
{
	int ret = 0;
	struct TEEC_UUID uuid;

	IMSG_INFO("TEEI start %s\n", __func__);

	if (buffer == NULL || size < 1)
		return -1;

	if (context_initialized == 0) {
		memset(&context, 0, sizeof(context));
		ret = ut_pf_gp_initialize_context(&context);
		if (ret) {
			IMSG_ERROR("Failed to initialize fp context ,err: %x",
			ret);
			goto release_1;
		}
		context_initialized = 1;
	}
	teei_fp_get_uuid(&uuid);
	ret = ut_pf_gp_transfer_user_data(&context, &uuid, 1, buffer, size);
	if (ret) {
		IMSG_ERROR("Failed to transfer data,err: %x", ret);
		goto release_2;
	}
release_2:
	if (ret) {
		ut_pf_gp_finalize_context(&context);
		context_initialized = 0;
	}
release_1:
	IMSG_INFO("TEEI end of %s\n", __func__);
	return ret;
}

void teei_fp_get_uuid(struct TEEC_UUID *uuid)
{
	mutex_lock(&fp_uuid_lock);
	*uuid = uuid_fp;
	mutex_unlock(&fp_uuid_lock);
}

/* Transfers use a snapshot. UUID queries never wait for a TEE RPC. */
int teei_fp_set_uuid(const struct TEEC_UUID *uuid)
{
	if (!uuid)
		return -EINVAL;
	mutex_lock(&fp_uuid_lock);
	uuid_fp = *uuid;
	mutex_unlock(&fp_uuid_lock);
	return 0;
}
EXPORT_SYMBOL_GPL(teei_fp_set_uuid);

int send_fp_command(void *buffer, unsigned long size)
{
	int ret;

	mutex_lock(&fp_context_lock);
	ret = __send_fp_command(buffer, size);
	mutex_unlock(&fp_context_lock);
	return ret;
}
