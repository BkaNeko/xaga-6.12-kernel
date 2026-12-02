#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Host regression tests for actual MT6685 RTC driver function bodies.

Run: python3 tests/rtc_mt6685_test.py
Regmap, clocking, locking and RTC-core helpers are mocks: passing does not
validate real SPMI timing, battery retention, suspend wakeup or Android boot.
No device access is performed. Requires a C compiler with ASan/UBSan support.
"""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "kernel/kernel_device_modules-6.12/drivers/rtc/rtc-mt6685.c"
HEADER = ROOT / "kernel/kernel_device_modules-6.12/include/linux/mfd/mt6685/rtc.h"


def function(text, name):
    match = re.search(r"^(?:static )?int " + re.escape(name) + r"\s*\([^;]*?\)\s*\{", text, re.M)
    if not match:
        raise RuntimeError("Function not found: " + name)
    start = text.index("{", match.start())
    depth = 1
    end = start + 1
    while depth:
        depth += (text[end] == "{") - (text[end] == "}")
        end += 1
    return text[match.start():end]


PREAMBLE = r'''
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint16_t __le16;
typedef int64_t time64_t;
typedef int64_t ktime_t;
#define BIT(n) (1U << (n))
#define IS_ENABLED(x) 0
#define NSEC_PER_SEC 1000000000LL
#define RTC_IRQF 0x80
#define RTC_AF 0x20
#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
#define cpu_to_le16(x) ((u16)(x))
#define le16_to_cpu(x) ((u16)(x))
#else
#define cpu_to_le16(x) __builtin_bswap16((u16)(x))
#define le16_to_cpu(x) __builtin_bswap16((u16)(x))
#endif
#define dev_notice(dev, ...) ((void)(dev))
#define dev_err(dev, ...) ((void)(dev))
#define dev_info(dev, ...) ((void)(dev))
struct rtc_time { int tm_sec, tm_min, tm_hour, tm_mday, tm_mon, tm_year,
                      tm_wday, tm_yday, tm_isdst; };
struct rtc_wkalrm { unsigned char enabled, pending; struct rtc_time time; };
struct device { void *drvdata, *parent; };
struct rtc_device { struct device dev; };
struct mtk_rtc_data { bool single_read_write_is_supported; };
struct mt6685_rtc { struct mtk_rtc_data *data; void *regmap; int lock;
                    unsigned int addr_base; struct rtc_device *rtc_dev; };
static int rtc_shutdown_lock, rtc_is_shutdown;
static struct rtc_wkalrm p_alm, set_alm;
static unsigned char regs[4096];
static int read_calls, write_calls, fail_read, fail_write, trigger_calls;
static int trigger_error, clocks, check_ok = 1, checks;
static void mutex_lock(int *lock) { assert(!*lock); *lock = 1; }
static void mutex_unlock(int *lock) { assert(*lock); *lock = 0; }
static void *dev_get_drvdata(struct device *dev) { return dev->drvdata; }
static void power_on_mclk(struct mt6685_rtc *rtc) { clocks++; }
static void power_down_mclk(struct mt6685_rtc *rtc) { assert(clocks > 0); clocks--; }
static int regmap_bulk_read(void *map, unsigned int reg, void *val, size_t n) {
    assert(reg + n <= sizeof(regs));
    if (++read_calls == fail_read) return -EIO;
    memcpy(val, regs + reg, n); return 0;
}
static int regmap_bulk_write(void *map, unsigned int reg, const void *val, size_t n) {
    assert(reg + n <= sizeof(regs));
    if (++write_calls == fail_write) return -EIO;
    memcpy(regs + reg, val, n); return 0;
}
static int mtk_rtc_write_trigger(struct mt6685_rtc *rtc) {
    trigger_calls++; return trigger_error;
}
static bool mtk_rtc_check_set_time(struct mt6685_rtc *rtc, struct rtc_time *tm,
                                  int retry, int reg) { return check_ok; }
static void mtk_rtc_save_pwron_time(struct mt6685_rtc *rtc, bool en,
                                   struct rtc_time *tm) {}
static void rtc_update_irq(struct rtc_device *rtc, int n, int flags) {}
static struct tm to_libc(const struct rtc_time *t) {
    return (struct tm){ .tm_sec=t->tm_sec, .tm_min=t->tm_min, .tm_hour=t->tm_hour,
        .tm_mday=t->tm_mday, .tm_mon=t->tm_mon, .tm_year=t->tm_year };
}
static time64_t rtc_tm_to_time64(struct rtc_time *t) {
    struct tm x = to_libc(t); return timegm(&x);
}
static void rtc_time64_to_tm(time64_t s, struct rtc_time *t) {
    time_t seconds=s; struct tm x; assert(gmtime_r(&seconds, &x));
    *t=(struct rtc_time){x.tm_sec,x.tm_min,x.tm_hour,x.tm_mday,x.tm_mon,x.tm_year,
                         x.tm_wday,x.tm_yday,x.tm_isdst};
}
static int rtc_valid_tm(struct rtc_time *t) {
    struct rtc_time norm; time64_t seconds;
    if (t->tm_year < 70 || t->tm_year > 300 || t->tm_mon < 0 || t->tm_mon > 11)
        return -EINVAL;
    seconds=rtc_tm_to_time64(t); rtc_time64_to_tm(seconds,&norm);
    return norm.tm_sec!=t->tm_sec || norm.tm_min!=t->tm_min ||
        norm.tm_hour!=t->tm_hour || norm.tm_mday!=t->tm_mday ||
        norm.tm_mon!=t->tm_mon || norm.tm_year!=t->tm_year ? -EINVAL : 0;
}
static ktime_t rtc_tm_to_ktime(struct rtc_time t) { return rtc_tm_to_time64(&t)*NSEC_PER_SEC; }
static ktime_t ktime_add_ns(ktime_t t, int64_t ns) { return t+ns; }
static struct rtc_time rtc_ktime_to_tm(ktime_t t) {
    struct rtc_time out; rtc_time64_to_tm(t/NSEC_PER_SEC,&out); return out;
}
static int mtk_rtc_read_time(struct device *dev, struct rtc_time *tm) {
    *tm=(struct rtc_time){.tm_year=126,.tm_mon=10,.tm_mday=28}; return 0;
}
static void reset(struct mt6685_rtc *rtc) {
    assert(!clocks && !rtc->lock && !rtc_shutdown_lock);
    memset(regs,0,sizeof(regs)); read_calls=write_calls=trigger_calls=0;
    fail_read=fail_write=trigger_error=rtc_is_shutdown=0; check_ok=1;
    memset(&p_alm,0,sizeof(p_alm)); memset(&set_alm,0,sizeof(set_alm));
}
#define CHECK(expr) do { checks++; if (!(expr)) { \
    fprintf(stderr,"FAIL line %d: %s\n",__LINE__,#expr); return 1; } } while (0)
'''

TESTS = r'''
int main(void) {
    struct mtk_rtc_data data={true}; struct rtc_device rdev={0};
    struct mt6685_rtc rtc={.data=&data,.addr_base=0x580,.rtc_dev=&rdev};
    struct device dev={.drvdata=&rtc}; unsigned int val; u16 buf[3]={0};
    struct rtc_time t={.tm_year=126,.tm_mon=10,.tm_mday=28,.tm_hour=12,
                       .tm_min=34,.tm_sec=56,.tm_wday=-1}, saved=t;
    struct rtc_wkalrm alarm={.enabled=1,.time=t}, saved_alarm=alarm;
    reset(&rtc); val=0xdead0000; regs[0x12]=0x34; regs[0x13]=0x12;
    CHECK(rtc_read(&rtc,0x12,&val)==0 && val==0x1234);
    reset(&rtc); fail_read=1; val=0xdeadbeef;
    CHECK(rtc_read(&rtc,0x12,&val)==-EIO && val==0xdeadbeef);
    reset(&rtc); fail_write=1;
    CHECK(rtc_write(&rtc,0x12,0x1234)==-EIO);
    reset(&rtc); CHECK(rtc_write(&rtc,0x12,0x1234)==0);
    CHECK(regs[0x12]==0x34 && regs[0x13]==0x12);
    reset(&rtc); fail_read=1;
    CHECK(rtc_update_bits(&rtc,0x12,1,1)==-EIO && write_calls==0);
    reset(&rtc); fail_write=1;
    CHECK(rtc_update_bits(&rtc,0x12,1,1)==-EIO);
    data.single_read_write_is_supported=false;
    for (int fail=1; fail<=3; fail++) {
        reset(&rtc); fail_read=fail;
        CHECK(rtc_bulk_read(&rtc,0x12,buf,sizeof(buf))==-EIO && read_calls==fail);
        reset(&rtc); fail_write=fail;
        CHECK(rtc_bulk_write(&rtc,0x12,buf,sizeof(buf))==-EIO && write_calls==fail);
    }
    reset(&rtc); CHECK(rtc_bulk_read(&rtc,0x12,buf,0)==0 && read_calls==0);
    CHECK(rtc_bulk_write(&rtc,0x12,buf,0)==0 && write_calls==0);
    CHECK(rtc_bulk_read(&rtc,0x12,buf,3)==-EINVAL && read_calls==0);
    CHECK(rtc_bulk_write(&rtc,0x12,buf,3)==-EINVAL && write_calls==0);
    data.single_read_write_is_supported=true;
    reset(&rtc); CHECK(mtk_rtc_set_time(&dev,&t)==0);
    CHECK(!memcmp(&t,&saved,sizeof(t)));
    CHECK(regs[rtc.addr_base+RTC_TC_YEA]==58 && regs[rtc.addr_base+RTC_TC_MTH]==11);
    CHECK(regs[rtc.addr_base+RTC_TC_DOW]==6);
    CHECK(!clocks && !rtc.lock);
    reset(&rtc); fail_write=1; CHECK(mtk_rtc_set_time(&dev,&t)==-EIO);
    CHECK(!memcmp(&t,&saved,sizeof(t)) && !clocks && !rtc.lock);
    reset(&rtc); trigger_error=-ETIMEDOUT; CHECK(mtk_rtc_set_time(&dev,&t)==-ETIMEDOUT);
    CHECK(!memcmp(&t,&saved,sizeof(t)) && !clocks && !rtc.lock);
    reset(&rtc); check_ok=0; CHECK(mtk_rtc_set_time(&dev,&t)==-EIO);
    CHECK(!memcmp(&t,&saved,sizeof(t)) && !clocks && !rtc.lock);
    reset(&rtc); t.tm_year=196; CHECK(mtk_rtc_set_time(&dev,&t)==-ERANGE && !write_calls);
    reset(&rtc); t=saved; t.tm_mon=1; t.tm_mday=30;
    CHECK(mtk_rtc_set_time(&dev,&t)==-EINVAL && !write_calls);
    reset(&rtc); CHECK(mtk_rtc_set_alarm(&dev,&alarm)==0);
    CHECK(!memcmp(&alarm,&saved_alarm,sizeof(alarm)));
    CHECK(regs[rtc.addr_base+RTC_AL_SEC]==57 && !clocks && !rtc.lock && !rtc_shutdown_lock);
    reset(&rtc); check_ok=0; CHECK(mtk_rtc_set_alarm(&dev,&alarm)==-EIO);
    CHECK(!memcmp(&alarm,&saved_alarm,sizeof(alarm)) && !clocks);
    reset(&rtc); trigger_error=-ETIMEDOUT;
    CHECK(mtk_rtc_set_alarm(&dev,&alarm)==-ETIMEDOUT && !clocks);
    reset(&rtc); rtc_is_shutdown=1;
    CHECK(mtk_rtc_set_alarm(&dev,&alarm)==-ESHUTDOWN && !clocks && !rtc.lock);
    reset(&rtc); alarm.enabled=0; check_ok=0;
    CHECK(mtk_rtc_set_alarm(&dev,&alarm)==0 && !clocks);
    reset(&rtc); alarm=(struct rtc_wkalrm){.enabled=1,.time={.tm_year=195,.tm_mon=11,
        .tm_mday=31,.tm_hour=23,.tm_min=59,.tm_sec=59}};
    CHECK(mtk_rtc_set_alarm(&dev,&alarm)==-ERANGE && !write_calls && !clocks);
    reset(&rtc); regs[rtc.addr_base+RTC_IRQ_EN]=0xa0;
    CHECK(mtk_rtc_alarm_irq_enable(&dev,1)==0);
    CHECK(regs[rtc.addr_base+RTC_IRQ_EN]==(0xa0|RTC_IRQ_EN_ONESHOT_AL));
    CHECK(mtk_rtc_alarm_irq_enable(&dev,0)==0);
    CHECK(regs[rtc.addr_base+RTC_IRQ_EN]==0xa0 && trigger_calls==2);
    CHECK(!clocks && !rtc.lock && !rtc_shutdown_lock);
    reset(&rtc); fail_read=1;
    CHECK(mtk_rtc_alarm_irq_enable(&dev,1)==-EIO && !trigger_calls && !write_calls);
    CHECK(!clocks && !rtc.lock && !rtc_shutdown_lock);
    reset(&rtc); fail_write=1;
    CHECK(mtk_rtc_alarm_irq_enable(&dev,1)==-EIO && !trigger_calls);
    reset(&rtc); trigger_error=-ETIMEDOUT;
    CHECK(mtk_rtc_alarm_irq_enable(&dev,1)==-ETIMEDOUT);
    CHECK(!clocks && !rtc.lock && !rtc_shutdown_lock);
    reset(&rtc); rtc_is_shutdown=1;
    CHECK(mtk_rtc_alarm_irq_enable(&dev,1)==-ESHUTDOWN && !read_calls && !write_calls);
    reset(&rtc); fail_write=1; alarm=saved_alarm;
    CHECK(rtc_alarm_set_power_on(&dev,&alarm)==-EIO);
    CHECK(!clocks && !rtc.lock && !rtc_shutdown_lock);
    printf("PASS: %d checks (actual driver bodies, mocked hardware/core helpers)\n",checks);
    return 0;
}
'''


def main():
    source = SOURCE.read_text()
    names = ["rtc_bulk_read", "rtc_read", "rtc_bulk_write", "rtc_write",
             "rtc_update_bits", "mtk_rtc_set_time", "mtk_rtc_set_alarm",
             "rtc_alarm_set_power_on", "mtk_rtc_alarm_irq_enable"]
    constants = "\n".join(line for line in HEADER.read_text().splitlines()
                          if re.match(r"#define RTC_[A-Z0-9_]+\s", line)
                          and not line.endswith("\\"))
    code = PREAMBLE + "\n" + constants + "\n" + "\n".join(function(source, n) for n in names) + TESTS
    assert ".alarm_irq_enable = mtk_rtc_alarm_irq_enable" in source
    compiler = shutil.which("cc")
    if not compiler:
        raise RuntimeError("No host C compiler found")
    with tempfile.TemporaryDirectory(prefix="rtc-mt6685-test-") as temp:
        path = Path(temp)
        (path / "rtc_test.c").write_text(code)
        subprocess.run([compiler, "-std=gnu11", "-D_GNU_SOURCE", "-O1", "-g",
                        "-Wall", "-Wextra", "-Werror", "-Wno-unused-parameter",
                        "-Wno-unused-function", "-fsanitize=address,undefined",
                        "-fno-omit-frame-pointer", str(path / "rtc_test.c"),
                        "-o", str(path / "rtc_test")], check=True)
        result = subprocess.run([str(path / "rtc_test")], check=True, capture_output=True, text=True)
    print(json.dumps({"source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
                      "functions": names, "sanitizers": ["address", "undefined"],
                      "result": result.stdout.strip(), "hardware_validated": False}, indent=2))


if __name__ == "__main__":
    main()
