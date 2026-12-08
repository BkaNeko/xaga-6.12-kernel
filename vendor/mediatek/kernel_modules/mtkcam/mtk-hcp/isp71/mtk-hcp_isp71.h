/* SPDX-License-Identifier: GPL-2.0 */
/*
 * Copyright (c) 2019 MediaTek Inc.
 */

#ifndef MTK_HCP_ISP71_H
#define MTK_HCP_ISP71_H

#include "mtk-hcp.h"

/* Shared with consumers that validate offsets into the GCE allocation. */
#if !SMVR_DECOUPLE
enum isp71_rsv_mem_id_t {
	DIP_MEM_FOR_HW_ID,
	IMG_MEM_FOR_HW_ID = DIP_MEM_FOR_HW_ID, /*shared buffer for ipi_param*/
	/*need replace DIP_MEM_FOR_HW_ID & DIP_MEM_FOR_SW_ID*/
	WPE_MEM_C_ID,	/*module cq buffer*/
	WPE_MEM_T_ID,	/*module tdr buffer*/
	TRAW_MEM_C_ID,	/*module cq buffer*/
	TRAW_MEM_T_ID,	/*module tdr buffer*/
	DIP_MEM_C_ID,	/*module cq buffer*/
	DIP_MEM_T_ID,	/*module tdr buffer*/
	PQDIP_MEM_C_ID,	/*module cq buffer*/
	PQDIP_MEM_T_ID,	/*module tdr buffer*/
	ADL_MEM_C_ID,	/*module cq buffer*/
	ADL_MEM_T_ID,	/*module tdr buffer*/
	IMG_MEM_G_ID,	/*gce cmd buffer*/
	NUMS_MEM_ID,
};
#else
enum isp71_rsv_mem_id_t {
	/*need replace DIP_MEM_FOR_HW_ID & DIP_MEM_FOR_SW_ID*/
	WPE_MEM_C_ID,	/*module cq buffer*/
	WPE_MEM_T_ID,	/*module tdr buffer*/
	TRAW_MEM_C_ID,	/*module cq buffer*/
	TRAW_MEM_T_ID,	/*module tdr buffer*/
	DIP_MEM_C_ID,	/*module cq buffer*/
	DIP_MEM_T_ID,	/*module tdr buffer*/
	PQDIP_MEM_C_ID,	/*module cq buffer*/
	PQDIP_MEM_T_ID,	/*module tdr buffer*/
	ADL_MEM_C_ID,	/*module cq buffer*/
	ADL_MEM_T_ID,	/*module tdr buffer*/
	IMG_MEM_G_ID,	/*gce cmd buffer*/
	NUMS_WB_MEM_ID,
};

enum isp71_rsv_gce_mem_id_t {
	DIP_MEM_FOR_HW_ID,
	IMG_MEM_FOR_HW_ID = DIP_MEM_FOR_HW_ID, /*shared buffer for ipi_param*/
	IMG_MEM_G_TOKEN_ID,
	NUMS_CM_MEM_ID,
};
#endif


#if SMVR_DECOUPLE
int isp71_release_working_buffer(struct mtk_hcp *hcp_dev, unsigned int mode);
int isp71_release_gce_working_buffer(struct mtk_hcp *hcp_dev);
int isp71_allocate_working_buffer(struct mtk_hcp *hcp_dev, unsigned int mode, unsigned int gmb_en);
int isp71_get_init_info(struct img_init_info *info);
void *isp71_get_gce_virt(unsigned int mode);
phys_addr_t isp71_get_reserve_mem_size(unsigned int id, unsigned int mode);
void *isp71_get_hwid_virt(unsigned int mode);
#else
int isp71_release_working_buffer(struct mtk_hcp *hcp_dev);
int isp71_allocate_working_buffer(struct mtk_hcp *hcp_dev, unsigned int mode);
int isp71_get_init_info(struct img_init_info *info);
void *isp71_get_gce_virt(void);
phys_addr_t isp71_get_reserve_mem_size(unsigned int id);
void *isp71_get_hwid_virt(void);
#endif


extern struct mtk_hcp_data isp71_hcp_data;

#endif /* _MTK_HCP_ISP71_H */
