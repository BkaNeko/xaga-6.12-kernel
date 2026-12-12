#!/bin/bash
set -euo pipefail
: "${OUT:?run gki-6.18-build.sh external}"
export OUT_DIR=$OUT MTK_PLATFORM=mt6895
s=kernel/xaga/scripts
bash "$s/build-cfg80211.sh"
bash "$s/build-gpu.sh"
# Probe the board variants before userspace starts the secure framework.
bash "$s/build-vendor-one.sh" drivers/input/fingerprint/goodix_tee CONFIG_GF_SPI_TEE_FINGERPRINT=m
bash "$s/build-vendor-one.sh" drivers/input/fingerprint/fpc CONFIG_FPC1022_TEE_FINGERPRINT=m
build() {
  bash "$s/build-vendor-one.sh" "../../vendor/mediatek/kernel_modules/$1" "${@:2}"
}
# Populate cross-directory exports before the strict pass.
for warn in 1 ''; do
  export KBUILD_MODPOST_WARN=$warn
  while read -r dir config; do
    build "mtkcam/$dir" ${config:+"$config"}
  done < "$s/camera-6.18.list"
  build hbt_driver_cus/hbt_driver
  for dir in connfem conninfra bt/mt66xx/6895 gps/gps_pwr gps/gps_scp gps/data_link/plat/v050 fmradio wlan/adaptor/build/connac2x wlan/adaptor/wlan_page_pool; do
    build "connectivity/$dir"
  done
done
# Match the SP firmware's 56-byte structure.
build connectivity/wlan/core/gen4m SEGMENT=SP MODULE_NAME=wlan_drv_gen4m_6895 \
  CONFIG_MTK_WIFI_6G_SUPPORT=n CONFIG_MTK_WIFI_DBDC_6G=n
