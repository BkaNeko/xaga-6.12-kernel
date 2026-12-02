/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Copyright (c) 2015-2019, MICROTRUST Incorporated
 * All Rights Reserved.
 *
 */

#ifndef TEEI_FP_H
#define TEEI_FP_H

struct TEEC_UUID;
void teei_fp_get_uuid(struct TEEC_UUID *uuid);
int teei_fp_set_uuid(const struct TEEC_UUID *uuid);

#endif  /* end of TEEI_FP_H */
