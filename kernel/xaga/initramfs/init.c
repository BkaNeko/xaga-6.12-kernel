/*
 * XAGA no-libc C init - minimal:
 *   1. mount devtmpfs/proc/sysfs
 *   2. list disks (/dev/sd*)
 *   3. mount nvdata (read-only), copy the WiFi NVRAM blob into the rootfs
 *   4. mount BOOT_PARTITION and switch_root to /sbin/init
 *
 * Build:
 *   aarch64-linux-gnu-gcc -nostdlib -static -fno-stack-protector \
 *       -fno-builtin -ffreestanding -Os -o root/init init.c
 *
 * aarch64 syscall numbers:
 *   mount=40 umount2=39 openat=56 close=57 read=63 write=64 mkdirat=34
 *   chdir=49 chroot=51 nanosleep=101 getdents64=61 execve=221
 */

#ifndef BOOT_PARTITION
#define BOOT_PARTITION "/dev/sdc86"
#endif

/* nvdata partition on xaga (mt6895), see /dev/disk/by-partlabel/nvdata */
#ifndef NVDATA_PARTITION
#define NVDATA_PARTITION "/dev/sdc13"
#endif

/*
 * XAGA-PORT: 6.12 bring-up always enters the ADB path instead of waiting for
 * the volume-up key.  Rationale: the xaga/xagapro port has no UART brought out
 * and no usable console (CONFIG_VT is off), so USB adb is the only shell on a
 * first boot.  Build with -DXAGA_DEFAULT_ADB=0 to restore the upstream
 * behaviour (volume-up selects adb, otherwise the rootfs is booted).
 */
#ifndef XAGA_DEFAULT_ADB
#define XAGA_DEFAULT_ADB 0
#endif

/*
 * XAGA-PORT: bring-up diagnostic switch.  1 = the init parks itself as the
 * very first thing (see _start) so a reset loop can be classified as an early
 * kernel panic vs. something init does afterwards.  Default 0; the Makefile
 * passes XAGA_HANG_AT_INIT from its variable.
 */
#ifndef XAGA_HANG_AT_INIT
#define XAGA_HANG_AT_INIT 0
#endif

/*
 * XAGA-PORT: 1 = never load mtk_wdt.  LK arms the MTK watchdog before jumping
 * to Linux; without the driver the phone resets on its own, and that reset is
 * the only trigger that makes LK run its aee app and write a fresh expdb dump
 * (app/aee/aee.c: aee_init -> kedump_mini -> kedump_to_expdb).  Diagnostic
 * builds only -- otherwise the phone reboots every ~30 s.
 */
#ifndef XAGA_NO_WDT
#define XAGA_NO_WDT 0
#endif

/*
 * XAGA-PORT: bring-up trace sink.
 *
 * There is no UART on xaga/xagapro, adb is still being brought up, and both
 * the kernel's XAGR ring (inside LK's log_store, overwritten by LK on the next
 * boot) and expdb (LK only writes it for a crash, and this LK build has
 * MTK_MRDUMP disabled: "fastboot oem mrdump" is an unknown command) failed as
 * log channels.  So init writes its trace straight into a raw partition we can
 * read back with SP Flash Tool:
 *
 *   vendor_boot_b = /dev/sdc73 (64 MiB, unused while we boot slot A)
 *   verified mapping from the reference xaga: expdb=sdc11, nvdata=sdc13,
 *   userdata=sdc86, boot_b=sdc72, vendor_boot_b=sdc73, dtbo_b=sdc74
 *
 * The log starts at offset 0, one text line per kmsg(), fsync'ed.  Read it back
 * with SP Flash Tool "Readback" of vendor_boot_b and grep for "XAGA".
 */
#define LOG_PARTITION "/dev/sdc73"

/*
 * expdb, see /dev/disk/by-partlabel/expdb.  LK's AEE stage only records the
 * first exception: while the ipanic header there is valid it logs "skip due
 * to expdb has data" and never dumps the next crash.  Stock Android's aee
 * daemon clears it after collecting; nothing in our userspace does, so every
 * WDT/cold reset lost ramoops.  Invalidate the magic (the XAGR log scan does
 * not need the header) so the next reset can be dumped and restored by LK.
 */
#ifndef EXPDB_PARTITION
#define EXPDB_PARTITION "/dev/sdc11"
#endif

/* WiFi NVRAM blob lives on nvdata; the driver requests it from
 * /lib/firmware/mediatek/mt6895/WIFI on the rootfs.
 */
#define NVDATA_WIFI_SRC "/nvdata/APCFG/APRDEB/WIFI"
#define WIFI_DST_INITRAMFS "/lib/firmware/mediatek/mt6895/WIFI"
#define WIFI_DST_ROOTFS "/newroot/lib/firmware/mediatek/mt6895/WIFI"

/* BT address blob is also stored on nvdata; copy it out for the BT driver /
 * userspace to apply before BlueZ starts.
 */
#define NVDATA_BT_ADDR_SRC "/nvdata/APCFG/APRDEB/BT_Addr"
#define BT_ADDR_DST_INITRAMFS "/lib/firmware/mediatek/mt6895/BT_Addr"
#define BT_ADDR_DST_ROOTFS "/newroot/lib/firmware/mediatek/mt6895/BT_Addr"

/*
 * Firmware that is requested after switch_root and so must also be present on
 * the real rootfs (not just the initramfs tmpfs):
 *  - WiFi/connectivity blobs loaded by the deferred mt6895 connectivity
 *    power-on,
 *  - Novatek touchscreen firmware needed at runtime resume.
 * They all ship in the initramfs /lib/firmware; mirror them onto rootfs.
 */
static const char *const ROOTFS_FW_FILES[] = {
    "BT_FW.cfg",
    "soc7_0_ram_bt_1b_t_1_hdr.bin",
    "soc7_0_ram_wmmcu_1b_t_1_hdr.bin",
    "wifi.cfg",
    "conninfra.cfg",
    "soc7_0_ram_mcu_1b_t_1_hdr.bin",
    "WIFI_RAM_CODE_soc7_0_1b_t_1.bin",
    "novatek_nt36672e_l16_fw01.bin",
    "novatek_nt36672e_l16_fw02.bin",
    /* 52-byte RISC-V ELF header the VCP remoteproc expects; without it the
     * VCP never boots and the hardware video encoder/decoder are dead
     * (firmware load for mediatek/mt6895/vcp.img fails with -ENOENT). */
    "mediatek/mt6895/vcp.img",
};

#define AT_FDCWD -100
#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2
#define O_APPEND 0x400
#define O_CREAT 0x40
#define O_TRUNC 0x200
#define O_NONBLOCK 0x800
#define O_CLOEXEC 0x80000

#define MS_RDONLY 1
#define MS_NOSUID 2
#define MS_NOEXEC 8
#define MS_MOVE 0x2000
#define MS_RELATIME 0x200000
#define MS_STRICTATIME 0x1000000

struct timespec {
    long tv_sec;
    long tv_nsec;
};

struct dirent64 {
    unsigned long long d_ino;
    long long d_off;
    unsigned short d_reclen;
    unsigned char d_type;
    char d_name[];
};

static long ksys(long n, long a, long b, long c, long d, long e)
{
    register long x0 asm("x0") = a;
    register long x1 asm("x1") = b;
    register long x2 asm("x2") = c;
    register long x3 asm("x3") = d;
    register long x4 asm("x4") = e;
    register long x8 asm("x8") = n;
    asm volatile("svc 0"
                 : "+r"(x0)
                 : "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x8)
                 : "memory");
    return x0;
}

static long mount_(const char *src, const char *tgt, const char *fstype,
                   unsigned long flags, const void *data)
{
    return ksys(40, (long)src, (long)tgt, (long)fstype, flags, (long)data);
}

static long umount2_(const char *tgt, long flags)
{
    return ksys(39, (long)tgt, flags, 0, 0, 0);
}

static long openat(long dirfd, const char *path, long flags, long mode)
{
    return ksys(56, dirfd, (long)path, flags, mode, 0);
}

static long close_(long fd)
{
    return ksys(57, fd, 0, 0, 0, 0);
}

static long read_(long fd, void *buf, unsigned long len)
{
    return ksys(63, fd, (long)buf, len, 0, 0);
}

static long write_(long fd, const void *buf, unsigned long len)
{
    return ksys(64, fd, (long)buf, len, 0, 0);
}

/* aarch64: lseek = 62 */
static long lseek_(long fd, long off, long whence)
{
    return ksys(62, fd, off, whence, 0, 0);
}

static long fsync_(long fd)
{
    return ksys(82, fd, 0, 0, 0, 0);
}

static long mkdirat(long dirfd, const char *path, long mode)
{
    return ksys(34, dirfd, (long)path, mode, 0, 0);
}

static long unlinkat_(long dirfd, const char *path, long flags)
{
    return ksys(35, dirfd, (long)path, flags, 0, 0);
}

static long fchownat_(long dirfd, const char *path, unsigned uid, unsigned gid,
                      long flags)
{
    return ksys(54, dirfd, (long)path, uid, gid, flags);
}

static long mknodat_(long dirfd, const char *path, long mode, unsigned dev)
{
    return ksys(33, dirfd, (long)path, mode, dev, 0);
}

static long fchmodat_(long dirfd, const char *path, long mode, long flags)
{
    return ksys(53, dirfd, (long)path, mode, flags, 0);
}

static long sync_(void)
{
    return ksys(81, 0, 0, 0, 0, 0);
}

static long chdir_(const char *path)
{
    return ksys(49, (long)path, 0, 0, 0, 0);
}

static long chroot_(const char *path)
{
    return ksys(51, (long)path, 0, 0, 0, 0);
}

static long nanosleep(const struct timespec *req, struct timespec *rem)
{
    return ksys(101, (long)req, (long)rem, 0, 0, 0);
}

static long getdents64(long fd, void *buf, unsigned long len)
{
    return ksys(61 /* getdents64 (arm64; 217 is the x86_64 number) */,
                fd, (long)buf, len, 0, 0);
}

static long execve_(const char *path, const char **argv, const char **envp)
{
    return ksys(221, (long)path, (long)argv, (long)envp, 0, 0);
}

static long ioctl_(long fd, unsigned long req, void *arg)
{
    return ksys(29, fd, (long)req, (long)arg, 0, 0);
}

/* clone(SIGCHLD, ...) is the only fork-like primitive available without libc. */
static long clone_(unsigned long flags, void *stack, int *ptid, int *ctid,
                   unsigned long tls)
{
    return ksys(220, (long)flags, (long)stack, (long)ptid, (long)ctid, tls);
}

static long symlinkat_(const char *target, const char *linkpath)
{
    return ksys(36, (long)target, AT_FDCWD, (long)linkpath, 0, 0);
}

static long exit_(long code)
{
    return ksys(93, code, 0, 0, 0, 0);
}

static long strlen_(const char *s)
{
    long n = 0;
    while (s[n])
        n++;
    return n;
}

/* Concatenate a + b into out (max bytes incl. NUL). */
static void concat(char *out, const char *a, const char *b, long max)
{
    long n = 0;
    long i;

    for (i = 0; a[i] && n < max - 1; i++)
        out[n++] = a[i];
    for (i = 0; b[i] && n < max - 1; i++)
        out[n++] = b[i];
    out[n] = '\0';
}

static int starts_with(const char *s, const char *prefix)
{
    int i;
    for (i = 0; prefix[i]; i++) {
        if (s[i] != prefix[i])
            return 0;
    }
    return 1;
}

static int exists(const char *path)
{
    long fd = openat(AT_FDCWD, path, O_RDONLY, 0);
    if (fd < 0)
        return 0;
    close_(fd);
    return 1;
}

/* Trace partition layout (see LOG_PARTITION block).
 *
 * vendor_boot_b is 64 MiB and nothing else uses it, so use all of it:
 *
 *   [0, 1 MiB)        our own text trace, append-only (capped)
 *   [1 MiB, 63 MiB)   31 rotating slots, each holding a full copy of the
 *                     kernel ring (CONFIG_LOG_BUF_SHIFT=21 -> 2 MiB)
 *
 * The kernel ring wraps every few minutes during boot, so a single copy at a
 * fixed offset loses the early probes.  Rotating full snapshots keeps them.
 * Each slot starts with a 64-byte text header (magic, slot, seq, len) that
 * hw/xagapro/parse-vbootb-trace.py uses to put the snapshots back in order.
 */
#define TRACE_LIMIT_DECL (1024UL * 1024)
#define KLOG_BASE_DECL   (1024UL * 1024)
#define KLOG_SLOT_DECL   (2UL * 1024 * 1024)
#define KLOG_SLOTS_DECL  31

static void clear_region(unsigned long off, unsigned long len);

static long g_kmsg_fd = -1;
static long g_log_fd = -1;
/* Bytes written to the text trace, so it can never run into the slot area. */
static unsigned long g_trace_len;

/* Lines emitted before the trace partition could be opened (UFS module load
 * ordering); flushed by log_open_device(). */
static char g_early_log[32768];
static unsigned g_early_len;

/*
 * Every init message goes to both /dev/kmsg and /android/boot.log.  The
 * kernel ring is flooded by the Android boot and the console scrolls it away,
 * so the file is the only reliable trace of how far init got.
 */
static void kmsg(const char *s)
{
    unsigned long n = (unsigned long)strlen_(s);
    unsigned long i;

    if (g_kmsg_fd >= 0)
        write_(g_kmsg_fd, s, n);
    if (g_log_fd >= 0 && g_trace_len + n <= TRACE_LIMIT_DECL) {
        write_(g_log_fd, s, n);
        g_trace_len += n;
        /* Flush now: a hang is usually followed by a hard power-off.  fsync
         * on the fd (a raw partition during bring-up) instead of a global
         * sync_, which would stall on the not-yet-mounted UFS filesystems. */
        fsync_(g_log_fd);
    } else if (g_log_fd < 0 && g_early_len + n <= sizeof(g_early_log)) {
        /* Trace partition not open yet (UFS driver still loading): buffer the
         * early lines and flush them as soon as log_open_device() succeeds. */
        for (i = 0; i < n; i++)
            g_early_log[g_early_len++] = s[i];
    }
}

static void log_reset(void)
{
    if (g_log_fd >= 0) {
        close_(g_log_fd);
        g_log_fd = -1;
    }
    /* O_CLOEXEC: this fd must not leak into init/system_server, which abort
     * on any non-allowlisted descriptor ("JNI FatalError ... Not allowlisted"). */
    g_log_fd = openat(AT_FDCWD, "/mnt/userdata/android/boot.log",
                      O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0644);
}

/* Flush and close the trace file before the switch_root hand-off. */
static void log_close(void)
{
    if (g_log_fd >= 0) {
        sync_();
        close_(g_log_fd);
        g_log_fd = -1;
    }
}

/*
 * XAGA-PORT: point the trace sink at the raw vendor_boot_b partition.
 * Called from _start before the first kmsg(), so every line from "minimal init
 * start" onwards lands on the partition and survives any reset.
 */
static void log_open_device(void)
{
    if (g_log_fd >= 0) {
        close_(g_log_fd);
        g_log_fd = -1;
    }
    g_log_fd = openat(AT_FDCWD, LOG_PARTITION, O_WRONLY | O_CLOEXEC, 0);
    if (g_log_fd < 0) {
        g_log_fd = -1;
        return;
    }
    lseek_(g_log_fd, 0, 0);
    clear_region(0, TRACE_LIMIT_DECL);   /* our own trace area */
    g_trace_len = 0;
    /* Invalidate the previous boot's snapshot headers (64 bytes each); the
     * snapshots themselves are overwritten as they are written, and the
     * header carries the valid length. */
    {
        unsigned i;
        for (i = 0; i < KLOG_SLOTS_DECL; i++)
            clear_region(KLOG_BASE_DECL + (unsigned long)i * KLOG_SLOT_DECL, 64);
    }
    /* Flush whatever was buffered while UFS was still coming up. */
    if (g_early_len) {
        write_(g_log_fd, g_early_log, g_early_len);
        fsync_(g_log_fd);
        g_early_len = 0;
    }
}

/* kmsg(prefix) + decimal value + kmsg(suffix), e.g. "errno=-2\n". */
static void kmsg_num(const char *prefix, long value, const char *suffix)
{
    char buf[64];
    char digits[12];
    int n = 0, i, neg = 0;
    unsigned v;

    if (value < 0) {
        neg = 1;
        v = (unsigned)(-value);
    } else {
        v = (unsigned)value;
    }
    if (v == 0)
        digits[n++] = '0';
    while (v) {
        digits[n++] = (char)('0' + (v % 10));
        v /= 10;
    }

    i = 0;
    while (prefix[i] && i < (int)sizeof(buf) - 16)
        buf[i] = prefix[i], i++;
    if (neg)
        buf[i++] = '-';
    while (n > 0)
        buf[i++] = digits[--n];
    buf[i] = '\0';

    kmsg(buf);
    kmsg(suffix);
}

static void sleep_ms(long ms)
{
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (ms % 1000) * 1000000;
    nanosleep(&ts, 0);
}

/* Wait up to ~5s for a block device node to appear. */
static void wait_for_dev(const char *path)
{
    int i;

    for (i = 0; i < 50; i++) {
        if (exists(path))
            return;
        sleep_ms(100);
    }
}

/* Create every directory component of an absolute path (ignore EEXIST). */
static void mkdir_p(const char *path)
{
    char buf[256];
    long n = 0;
    long i;

    if (path[0] != '/')
        return;
    buf[n++] = '/';

    for (i = 1; path[i] != '\0'; i++) {
        if (path[i] == '/') {
            if (n > 1) {
                buf[n] = '\0';
                mkdirat(AT_FDCWD, buf, 0755);
            }
            buf[n++] = path[i];  /* keep the separator */
            continue;
        }
        buf[n++] = path[i];
    }
    if (n > 1) {
        buf[n] = '\0';
        mkdirat(AT_FDCWD, buf, 0755);
    }
}

/* ---------------------------------------------------------------------------
 * Volume-down / ADB recovery mode
 * ------------------------------------------------------------------------- */

#define KEY_VOLUMEDOWN 114
#define KEY_VOLUMEUP 115
#define KEY_BITMAP_BYTES 96
#define EVIOCGKEY(len) \
    (0x80000000UL | ((unsigned long)(len) << 16) | (0x45UL << 8) | 0x18UL)
#define ADBD_PATH "/adbd"

static int streq_(const char *a, const char *b)
{
    while (*a && *b && *a == *b) {
        a++;
        b++;
    }
    return *a == '\0' && *b == '\0';
}

static int itoa10(unsigned v, char *out)
{
    char tmp[12];
    int n = 0, i;

    if (v == 0)
        tmp[n++] = '0';
    while (v) {
        tmp[n++] = (char)('0' + (v % 10));
        v /= 10;
    }
    for (i = 0; i < n; i++)
        out[i] = tmp[n - 1 - i];
    out[n] = '\0';
    return n;
}

static void event_path(char *out, long max, const char *base, int idx,
                       const char *suffix)
{
    char num[12];
    int n = itoa10((unsigned)idx, num);
    long p = 0;
    int i;

    for (i = 0; base[i] && p < max - 1; i++)
        out[p++] = base[i];
    for (i = 0; i < n && p < max - 1; i++)
        out[p++] = num[i];
    for (i = 0; suffix[i] && p < max - 1; i++)
        out[p++] = suffix[i];
    out[p] = '\0';
}

static int read_file(const char *path, char *buf, long max)
{
    long fd, n;

    fd = openat(AT_FDCWD, path, O_RDONLY, 0);
    if (fd < 0)
        return -1;
    n = read_(fd, buf, (unsigned long)(max - 1));
    close_(fd);
    if (n < 0)
        return -1;
    buf[n] = '\0';
    return (int)n;
}

static int write_file(const char *path, const char *s)
{
    long fd, n, off, w;

    fd = openat(AT_FDCWD, path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0)
        return -1;

    n = strlen_(s);
    off = 0;
    while (off < n) {
        w = write_(fd, s + off, (unsigned long)(n - off));
        if (w <= 0) {
            close_(fd);
            return -1;
        }
        off += w;
    }
    close_(fd);
    return 0;
}

/*
 * Find an input device by name (never by eventN), then read its current key
 * bitmap once.  Used to detect a key already held when init starts.
 */
static int key_pressed_by_name(const char *want, int keycode)
{
    char name[64], path[160], dev[160];
    unsigned char keys[KEY_BITMAP_BYTES];
    int attempt, e, i;

    for (attempt = 0; attempt < 30; attempt++) {
        for (e = 0; e < 32; e++) {
            long fd, rc;

            event_path(path, sizeof(path), "/sys/class/input/event", e,
                       "/device/name");
            if (read_file(path, name, sizeof(name)) <= 0)
                continue;

            for (i = 0; name[i]; i++) {
                if (name[i] == '\n' || name[i] == '\r') {
                    name[i] = '\0';
                    break;
                }
            }
            if (!streq_(name, want))
                continue;

            event_path(dev, sizeof(dev), "/dev/input/event", e, "");
            fd = openat(AT_FDCWD, dev, O_RDONLY, 0);
            if (fd < 0)
                continue;

            for (i = 0; i < KEY_BITMAP_BYTES; i++)
                keys[i] = 0;
            rc = ioctl_(fd, EVIOCGKEY(KEY_BITMAP_BYTES), keys);
            close_(fd);
            if (rc < 0)
                return 0;

            kmsg("CINIT: key bitmap checked for ");
            kmsg(want);
            kmsg("\n");
            return (keys[keycode / 8] &
                    (1u << (keycode % 8))) != 0;
        }
        sleep_ms(100);
    }

    return 0;
}

static int volume_down_pressed(void)
{
    return key_pressed_by_name("mtk-kpd", KEY_VOLUMEDOWN);
}

static int volume_up_pressed(void)
{
    return key_pressed_by_name("mtk-spmi-keys", KEY_VOLUMEUP);
}

static void mkdir_gadget(const char *g, const char *sub)
{
    char path[256];
    concat(path, g, sub, sizeof(path));
    mkdir_p(path);
}

static int write_gadget(const char *g, const char *sub, const char *value)
{
    char path[256];
    concat(path, g, sub, sizeof(path));
    return write_file(path, value);
}

static void copy_wifi_from_nvdata(int copy_rootfs);
static void copy_firmware_to_rootfs(void);
static int copy_file(const char *src, const char *dst);

/*
 * The Arch rootfs (BOOT_PARTITION) also hosts the second boot stage: /init2nd
 * picks a boot entry under /rootfs and execs that entry's own init3rd.  Keeping
 * the choice and the per-OS setup out of the initramfs means both can change
 * without rebuilding and flashing it.
 *
 * The second stage runs when volume-down is held, or when the rootfs carries a
 * /bootnext.init2nd request.  That file names the entry to boot; reading it and
 * consuming it is init2nd's job, not ours.
 */
#define INIT2ND_PATH "/mnt/userdata/init2nd"
#define INIT2ND_SENTINEL "/mnt/userdata/bootnext.init2nd"

static int userdata_mount(void)
{
    mkdir_p("/mnt/userdata");
    if (mount_(BOOT_PARTITION, "/mnt/userdata", "ext4", 0, 0) != 0) {
        kmsg("CINIT: init2nd: userdata mount failed\n");
        return -1;
    }
    return 0;
}

static int init2nd_requested(void)
{
    int pressed = volume_down_pressed();

    if (userdata_mount() != 0)
        return 0;

    if (!exists(INIT2ND_SENTINEL)) {
        if (!pressed) {
            kmsg("CINIT: init2nd: no request, normal boot\n");
            umount2_("/mnt/userdata", 0);
            return 0;
        }
        kmsg("CINIT: init2nd: requested by volume down\n");
        return 1;
    }

    /* init2nd reads the entry name and consumes the request itself. */
    kmsg("CINIT: init2nd: request present\n");
    return 1;
}

static void init2nd_boot(void)
{
    const char *argv[2];
    const char *envp[3];

    chdir_("/");
    kmsg("CINIT: init2nd: exec " INIT2ND_PATH "\n");
    argv[0] = INIT2ND_PATH;
    argv[1] = 0;
    envp[0] = "PATH=/bin:/sbin:/usr/bin:/usr/sbin";
    envp[1] = "HOME=/";
    envp[2] = 0;
    execve_(INIT2ND_PATH, argv, envp);

    kmsg("CINIT: init2nd: exec failed\n");
    for (;;)
        sleep_ms(60000);
}

/*
 * Clear the expdb ipanic magic so LK's AEE stage is allowed to dump the next
 * exception.  Only the first 4 bytes (magic) are touched: the rest of the
 * partition, including the XAGR snapshots read by read-lastboot-log.sh, stays
 * intact.  The kernel has already consumed the restored pstore image by the
 * time this runs.
 */
static void expdb_invalidate(void)
{
    static const unsigned int zero = 0;
    long fd = -1;
    int i;

    for (i = 0; i < 100; i++) {
        fd = openat(AT_FDCWD, EXPDB_PARTITION, O_WRONLY, 0);
        if (fd >= 0)
            break;
        sleep_ms(100);
    }
    if (fd < 0) {
        kmsg("CINIT: expdb: not found, skip invalidate\n");
        return;
    }

    if (write_(fd, &zero, sizeof(zero)) != (long)sizeof(zero))
        kmsg("CINIT: expdb: invalidate failed\n");
    else
        kmsg("CINIT: expdb: ipanic header invalidated\n");
    fsync_(fd);
    close_(fd);
}

/*
 * XAGA-PORT: modules loaded explicitly during bring-up.
 *
 * The 6.12 kernel builds these as modules (the mainline kernel has them built
 * in) and nothing else loads them here: there is no Android init and no udev
 * in this initramfs.  Every module is shipped in /lib/modules; the rest of the
 * pool stays unloaded on purpose.
 *
 *   mtk_wdt      first: LK arms the MTK watchdog before jumping to Linux, and
 *                CONFIG_WATCHDOG_HANDLE_BOOT_ENABLED=y makes the kernel take
 *                over (and keep pinging) a running boot watchdog only once a
 *                driver binds.  Without it the phone resets on its own some
 *                time after init starts, which looks exactly like a bootloop.
 *   phy/extcon/mtu3  then the USB gadget stack so /sys/class/udc exists for
 *                adbd (the USB part is still being brought up, this is what
 *                tells us how far it gets).
 */
static const char *const BOOT_MODULES[] = {
    "/lib/modules/mtk_wdt.ko",
    "/lib/modules/phy-mtk-xsphy.ko",
    "/lib/modules/extcon-mtk-usb.ko",
    "/lib/modules/mtu3.ko",
};

/* aarch64: finit_module = 273.  Loading is best effort: a missing module or a
 * -EEXIST only produces a log line, the caller continues either way. */
static long insmod_one(const char *path)
{
    long fd = openat(AT_FDCWD, path, O_RDONLY | O_CLOEXEC, 0);
    long ret;

    if (fd < 0)
        return -1;
    ret = ksys(273, fd, (long)"", 0, 0, 0);
    close_(fd);
    return ret;
}

static void load_boot_modules(void)
{
    unsigned i;

    for (i = 0; i < sizeof(BOOT_MODULES) / sizeof(BOOT_MODULES[0]); i++) {
        long ret = insmod_one(BOOT_MODULES[i]);

        kmsg("CINIT: insmod ");
        kmsg(BOOT_MODULES[i]);
        kmsg(ret == 0 ? " ok\n" : (ret == -17 ? " already\n" : " failed\n"));
    }
}

/*
 * XAGA-PORT: UFS must be up before anything on /dev/sdc* can be opened --
 * including our trace partition (vendor_boot_b) and nvdata/userdata.
 *
 * ufs-mediatek-mod is a vendor composite whose modpost dependencies are not
 * resolved by the kernel alone; on the first attempt it failed with
 *   Unknown symbol mtk_btag_ufs_{init,exit,send_command,transfer_req_compl}
 *   Unknown symbol rpmb_mtk_dev_register
 *   Unknown symbol aee_kernel_warning_api_func / aee_is_printk_too_much
 * so the providers are loaded first, in this order (verified against
 * out/Module.symvers: every module's undefined symbols resolve against the
 * kernel plus the modules above it, 0 missing):
 *
 *   aee-proc   -> aee_proc_dir_get           (needed by aee_aed)
 *   aee_aed    -> aee_kernel_warning_api_func, aee_is_printk_too_much
 *   rpmb-core  -> rpmb core helpers          (needed by rpmb.ko)
 *   rpmb       -> rpmb_mtk_dev_register
 *   blocktag   -> mtk_btag_ufs_*
 *   phy-mtk-ufs-> the UFS PHY
 *   ufs-mediatek-mod -> the host driver (vendor one; upstream ufs-mediatek.ko
 *                       does not understand LK's handoff and is on
 *                       scripts/modules-deny.txt, so it is never loaded)
 */
static const char *const STORAGE_MODULES[] = {
    "/lib/modules/aee-proc.ko",
    "/lib/modules/aee_aed.ko",
    "/lib/modules/rpmb-core.ko",
    "/lib/modules/rpmb.ko",
    "/lib/modules/blocktag.ko",
    "/lib/modules/phy-mtk-ufs.ko",
    "/lib/modules/ufs-mediatek-mod.ko",
};

/*
 * Load every module named in /etc/modules.load (one name per line, no .ko).
 * The file is the curated first-stage list (scripts/modules-stage1.txt via
 * pack-all.sh layers).  Three passes: a module whose providers are listed
 * later simply fails on pass 1 and succeeds on a later one, so no topological
 * sort is needed here.  -EEXIST counts as success (already loaded).
 */
static char g_modlist[8192];

static void load_modules_from_list(void)
{
    long fd, n;
    int pass;

    fd = openat(AT_FDCWD, "/etc/modules.load", O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) {
        kmsg("CINIT: /etc/modules.load missing\n");
        return;
    }
    n = read_(fd, g_modlist, sizeof(g_modlist) - 1);
    close_(fd);
    if (n <= 0) {
        kmsg("CINIT: empty module list\n");
        return;
    }
    g_modlist[n] = '\0';

    for (pass = 0; pass < 3; pass++) {
        unsigned off = 0;
        char path[160];
        char firstfail[64] = "";
        unsigned ok = 0, skip = 0, fail = 0;

        /* Copy each name out of g_modlist; the buffer itself must stay
         * intact or the next pass would only see the first entry. */
        while (off < (unsigned)n) {
            char name[64];
            unsigned k = 0;
            long ret;

            while (off < (unsigned)n && g_modlist[off] != '\n' &&
                   k < sizeof(name) - 1)
                name[k++] = g_modlist[off++];
            while (off < (unsigned)n && g_modlist[off] != '\n')
                off++;
            if (off < (unsigned)n)
                off++;
            name[k] = '\0';

            if (!k || name[0] == '#' || name[0] == '\r')
                continue;
            if (XAGA_NO_WDT && starts_with(name, "mtk_wdt"))
                continue;

            concat(path, "/lib/modules/", name, sizeof(path));
            concat(path, path, ".ko", sizeof(path));
            ret = insmod_one(path);
            if (ret == 0)
                ok++;
            else if (ret == -17)            /* -EEXIST */
                skip++;
            else {
                fail++;
                if (!firstfail[0])
                    concat(firstfail, name, "", sizeof(firstfail));
            }
        }

        kmsg("CINIT: modpass ");
        kmsg_num("", pass + 1, " ");
        kmsg_num("ok=", ok, " ");
        kmsg_num("skip=", skip, " ");
        kmsg_num("fail=", fail, "\n");
        if (pass == 2 && firstfail[0]) {
            kmsg("CINIT: first failing module still unresolved: ");
            kmsg(firstfail);
            kmsg("\n");
        }
    }
}

/*
 * XAGA-PORT: copy the kernel log ring into a rotating slot on vendor_boot_b.
 *
 * The init trace alone cannot explain a driver problem (USB, PHY, typec...):
 * the kernel prints those, and with no UART/console/adb the only way to read
 * them is to park a copy in vendor_boot_b.  syslog(READ_ALL) returns the whole
 * ring (2 MiB, CONFIG_LOG_BUF_SHIFT=21); we write it into the next slot of the
 * 63 MiB slot area so old snapshots survive until the ring area wraps around.
 *
 *   aarch64: syslog = 116, pwrite64 = 68
 *   SYSLOG_ACTION_READ_ALL = 3, SYSLOG_ACTION_SIZE_BUFFER = 10
 */
#define KLOG_SLOT_HDR 64
static char g_klog[KLOG_SLOT_DECL];
static unsigned g_klog_slot;     /* next slot to write */
static unsigned long g_klog_seq; /* monotonic per dump, for the parser */

/* Append a decimal number to *p (no libc). */
static void put_dec(char **p, unsigned long v)
{
    char tmp[24];
    int i = 0;

    do {
        tmp[i++] = (char)('0' + (v % 10));
        v /= 10;
    } while (v && i < (int)sizeof(tmp));
    while (i > 0)
        *(*p)++ = tmp[--i];
}

static void put_str(char **p, const char *s)
{
    while (*s)
        *(*p)++ = *s++;
}

static void dump_kernel_log(void)
{
    long total, n;
    unsigned long base;
    char hdr[KLOG_SLOT_HDR];
    char *p = hdr;
    unsigned i;

    if (g_log_fd < 0)
        return;

    total = ksys(116, 10, 0, 0, 0, 0);      /* SYSLOG_ACTION_SIZE_BUFFER */
    if (total <= 0 || total > (long)sizeof(g_klog))
        total = (long)sizeof(g_klog);

    n = ksys(116, 3, (long)g_klog, total, 0, 0);  /* READ_ALL, from the start */
    if (n <= 0)
        return;

    for (i = 0; i < sizeof(hdr); i++)
        hdr[i] = 0;
    /* "XAGAKLOG slot=7 seq=12 len=2097152\n" */
    put_str(&p, "XAGAKLOG slot=");
    put_dec(&p, g_klog_slot);
    put_str(&p, " seq=");
    put_dec(&p, g_klog_seq);
    put_str(&p, " len=");
    put_dec(&p, (unsigned long)n);
    put_str(&p, "\n");

    base = KLOG_BASE_DECL + (unsigned long)g_klog_slot * KLOG_SLOT_DECL;
    ksys(68, g_log_fd, (long)hdr, KLOG_SLOT_HDR, (long)base, 0);
    ksys(68, g_log_fd, (long)g_klog, n, (long)(base + KLOG_SLOT_HDR), 0);
    fsync_(g_log_fd);

    kmsg("CINIT: klog snapshot slot=");
    kmsg_num("", (long)g_klog_slot, "");
    kmsg_num(" seq=", (long)g_klog_seq, "");
    kmsg_num(" len=", n, "\n");

    g_klog_seq++;
    g_klog_slot++;
    if (g_klog_slot >= KLOG_SLOTS_DECL)
        g_klog_slot = 0;
}

/* Zero @len bytes at @off of the trace partition, so a readback never mixes
 * this boot's text with whatever the partition held before. */
static void clear_region(unsigned long off, unsigned long len)
{
    static const char zero[4096];
    unsigned long n;

    if (g_log_fd < 0)
        return;
    for (n = 0; n < len; n += sizeof(zero))
        ksys(68, g_log_fd, (long)zero, (long)sizeof(zero), (long)(off + n), 0);
}

/* List a sysfs directory into the trace (names only), e.g. /sys/bus/i2c/devices. */
static void kmsg_dir(const char *path)
{
    unsigned char buf[2048];
    struct dirent64 *de;
    long fd, got, off;

    kmsg("CINIT: ls ");
    kmsg(path);
    kmsg(": ");
    fd = openat(AT_FDCWD, path, O_RDONLY, 0);
    if (fd < 0) {
        kmsg("<missing>\n");
        return;
    }
    while ((got = ksys(61 /* getdents64 */, fd, (long)buf, sizeof(buf), 0, 0)) > 0) {
        for (off = 0; off < got; off += de->d_reclen) {
            de = (struct dirent64 *)(buf + off);
            if (de->d_name[0] == '.')
                continue;
            kmsg(de->d_name);
            kmsg(" ");
        }
    }
    close_(fd);
    kmsg("\n");
}

/* Copy up to @max bytes of a small text file into the trace (used for
 * /proc/partitions so the readback shows whether UFS produced sd* nodes). */
static void kmsg_file(const char *path, unsigned max)
{
    char buf[512];
    long fd, n;
    unsigned total = 0;

    fd = openat(AT_FDCWD, path, O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) {
        kmsg("CINIT: cannot read ");
        kmsg(path);
        kmsg("\n");
        return;
    }
    while (total < max && (n = read_(fd, buf, sizeof(buf) - 1)) > 0) {
        if (n > (long)(max - total))
            n = (long)(max - total);
        buf[n] = '\0';
        kmsg(buf);
        total += (unsigned)n;
    }
    close_(fd);
    kmsg("\n");
}

/* XAGA-PORT: substring test, used by the /proc/interrupts line filter. */
static int contains(const char *hay, const char *needle)
{
    long i, j;

    for (i = 0; hay[i]; i++) {
        for (j = 0; needle[j] && hay[i + j] == needle[j]; j++)
            ;
        if (!needle[j])
            return 1;
    }
    return 0;
}

/* XAGA-PORT: dump only the lines of a (larger) procfs file that mention one
 * of two needles.  /proc/interrupts does not fit in a trace line budget, but
 * the mtu3/xhci lines are exactly what tells us whether the controller ever
 * saw a connect. */
static void kmsg_file_grep(const char *path, const char *n1, const char *n2,
                           unsigned max)
{
    static char buf[8192];
    long fd, n;
    unsigned len = 0, i, start;

    fd = openat(AT_FDCWD, path, O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) {
        kmsg("CINIT: cannot read ");
        kmsg(path);
        kmsg("\n");
        return;
    }
    while (len < sizeof(buf) - 1 &&
           (n = read_(fd, buf + len, sizeof(buf) - 1 - len)) > 0)
        len += (unsigned)n;
    close_(fd);
    buf[len] = '\0';
    for (i = 0, start = 0; i <= len; i++) {
        if (buf[i] != '\n' && buf[i] != '\0')
            continue;
        buf[i] = '\0';
        if (contains(buf + start, n1) ||
            (n2 && contains(buf + start, n2))) {
            kmsg("CINIT: ");
            kmsg(buf + start);
            kmsg("\n");
        }
        start = i + 1;
    }
    (void)max;
}

/* XAGA-PORT: mtu3 hardware snapshot.
 *
 * The kernel-side state is the only way to distinguish "the MAC believes VBUS
 * is valid and raised SOFT_CONN" from "the U2 PHY never presented the D+
 * pull-up".  reg-ippc carries SSUSB_OTG_STS / SSUSB_U2_CTRL_0P, reg-csr has
 * POWER_MANAGEMENT (SOFT_CONN) / DEVICE_CONTROL (DC_SESSION) / USB20_OPSTATE
 * (the U2 line state seen by the PHY), and /proc/interrupts tells us whether
 * the controller received any connect/reset interrupt at all.
 */
static void dump_mtu3_state(void)
{
    kmsg("CINIT: --- mtu3 ---\n");
    kmsg_file("/sys/class/udc/11201000.usb0/state", 64);
    kmsg_file("/sys/class/usb_role/11201000.usb0-role-switch/role", 64);
    kmsg_file("/sys/kernel/debug/usb/11201000.usb0/link-state", 256);
    kmsg_file("/sys/kernel/debug/usb/11201000.usb0/regs/reg-ippc", 1024);
    kmsg_file("/sys/kernel/debug/usb/11201000.usb0/regs/reg-dev", 1024);
    kmsg_file("/sys/kernel/debug/usb/11201000.usb0/regs/reg-csr", 1024);
    kmsg_file_grep("/proc/interrupts", "usb0", "xhci", 0);
    kmsg("CINIT: --- end mtu3 ---\n");
}

/* XAGA-PORT: run /usbregs, which dumps the mtu3 MAC/IPPC and the U2 PHY
 * registers into /dev/kmsg.  This is the same tool the working 5.10 stack was
 * measured with, so the two traces can be compared field by field.  Needs
 * CONFIG_DEVMEM (bring-up only). */
static void dump_usb_regs(void)
{
    const char *argv[3] = { "/usbregs", "USBREG", 0 };
    const char *envp[3] = { "PATH=/bin:/sbin", "HOME=/", 0 };
    long pid;
    int st = 0;

    if (!exists("/usbregs"))
        return;
    pid = clone_(17 /* SIGCHLD */, 0, 0, 0, 0);
    if (pid == 0) {
        execve_("/usbregs", argv, envp);
        exit_(127);
    }
    if (pid > 0)
        ksys(260 /* wait4 */, pid, (long)&st, 0, 0, 0);
    /* Copy the report into the text trace: the kernel ring wraps, and these
     * few hundred bytes are the whole point of the dump. */
    kmsg_file("/usbregs.out", 4096);
}

static void adb_recovery(void)

{
    const char *g = "/sys/kernel/config/usb_gadget/g1";
    const char *argv[2] = { ADBD_PATH, 0 };
    const char *envp[4] = {
        "PATH=/bin:/sbin:/usr/bin:/usr/sbin",
        "HOME=/",
        "TERM=linux",
        0,
    };
    char ffs_target[256], ffs_link[256];
    long pid, i;

    kmsg(XAGA_DEFAULT_ADB ? "CINIT: default -> ADB recovery\n"
                          : "CINIT: volume up -> ADB recovery\n");

    /* Keep the WiFi/BT NVRAM blobs available to drivers in this initramfs
     * shell, but do not touch /newroot: normal boot is not happening.
     */
    copy_wifi_from_nvdata(0);

    /* XAGA-PORT: bring up PHY + controller first so /sys/class/udc is
     * populated when the gadget is bound below. */
    load_boot_modules();

    mkdir_p("/sys/kernel/config");
    mount_("configfs", "/sys/kernel/config", "configfs", 0, 0);

    mkdir_gadget(g, "");
    write_gadget(g, "/idVendor", "0x18d1\n");
    write_gadget(g, "/idProduct", "0x4e26\n");

    mkdir_gadget(g, "/strings/0x409");
    write_gadget(g, "/strings/0x409/serialnumber", "xaga-mainline\n");
    write_gadget(g, "/strings/0x409/manufacturer", "LineageOS\n");
    write_gadget(g, "/strings/0x409/product", "adbd\n");

    mkdir_gadget(g, "/configs/c.1/strings/0x409");
    write_gadget(g, "/configs/c.1/strings/0x409/configuration", "adb\n");

    mkdir_gadget(g, "/functions/ffs.adb");
    concat(ffs_target, g, "/functions/ffs.adb", sizeof(ffs_target));
    concat(ffs_link, g, "/configs/c.1/ffs.adb", sizeof(ffs_link));
    symlinkat_(ffs_target, ffs_link);

    mkdir_p("/dev/usb-ffs/adb");
    if (mount_("adb", "/dev/usb-ffs/adb", "functionfs", 0, 0) != 0)
        kmsg("CINIT: functionfs mount failed\n");

    /* adbd creates a pty for interactive `adb shell`; without devpts the
     * shell fails with "failed to create pty master".
     */
    mkdir_p("/dev/pts");
    if (mount_("devpts", "/dev/pts", "devpts",
               MS_NOSUID | MS_NOEXEC, "mode=0620,ptmxmode=0666") != 0)
        kmsg("CINIT: devpts mount failed\n");
    if (!exists("/dev/ptmx"))
        symlinkat_("pts/ptmx", "/dev/ptmx");

    if (!exists(ADBD_PATH)) {
        kmsg("CINIT: /adbd missing, staying in initramfs\n");
        for (;;)
            sleep_ms(60000);
    }

    pid = clone_(17 /* SIGCHLD */, 0, 0, 0, 0);
    if (pid == 0) {
        execve_(ADBD_PATH, argv, envp);
        exit_(127);
    }
    if (pid < 0)
        kmsg("CINIT: clone(adbd) failed\n");

    /* adbd writes the FunctionFS descriptors before it opens ep1/ep2.
     * Only after that is it safe to bind the UDC.
     */
    for (i = 0; i < 100; i++) {
        if (exists("/dev/usb-ffs/adb/ep1"))
            break;
        sleep_ms(50);
    }

    /* XAGA-PORT: ep1 only appears after adbd has opened the functionfs and
     * written its descriptors.  Without it the UDC binds but never enumerates,
     * which looks exactly like "no adb on the host". */
    {
        int st = 0;
        long w = ksys(260 /* wait4 */, pid, (long)&st, 1 /* WNOHANG */, 0, 0);

        if (w == pid) {
            kmsg("CINIT: adbd EXITED, status=");
            kmsg_num("", st, "\n");
        } else {
            kmsg("CINIT: adbd still running\n");
        }
    }
    kmsg(exists("/dev/usb-ffs/adb/ep1")
         ? "CINIT: ffs ep1 up (adbd wrote descriptors)\n"
         : "CINIT: ffs ep1 MISSING (adbd died or never opened functionfs)\n");
    kmsg_file("/sys/class/udc/11201000.usb0/state", 64);
    kmsg_file("/sys/class/extcon/extcon_usb/state", 128);
    kmsg_file("/sys/class/power_supply/usb/online", 32);

    if (write_gadget(g, "/UDC", "11201000.usb0\n") == 0) {
        kmsg("CINIT: adb gadget bound to 11201000.usb0\n");
        kmsg_file("/sys/class/udc/11201000.usb0/state", 64);
        /* XAGA-PORT: snapshot right away, while SOFT_CONN is up and before
         * mtu3's 4 s autosuspend can power the PHY off. */
        dump_usb_regs();
    } else {
        kmsg("CINIT: failed to bind adb gadget\n");
    }

    /* XAGA-PORT: the Type-C/role chain decides whether the port is a device.
     * Report it, then ask the mtu3 role switch for "device" explicitly (the
     * switch allows userspace control), and look at the UDC state again. */
    kmsg_file("/sys/class/typec/port0/role", 64);
    kmsg_file("/sys/class/typec/port0/data_role", 64);
    kmsg_file("/sys/class/usb_role/11201000.usb0-role-switch/role", 64);
    if (write_file("/sys/class/usb_role/11201000.usb0-role-switch/role",
                   "device\n") == 0)
        kmsg("CINIT: role switch <- device\n");
    else
        kmsg("CINIT: role switch write failed\n");
    sleep_ms(1500);
    kmsg_file("/sys/class/udc/11201000.usb0/state", 64);
    dump_usb_regs();
    dump_mtu3_state();
    dump_kernel_log();

    kmsg("CINIT: adb recovery ready\n");

    /* XAGA-PORT: heartbeat.  The kernel log is mirrored into LK's log_store
     * (CONFIG_XAGA_MARKER_WRITER) and LK dumps it to expdb on the next boot,
     * so the timestamp of the last "alive" line tells us when the device died
     * and whether it was still running userspace at that point.
     */
    for (i = 1;; i++) {
        sleep_ms(15000);
        kmsg("CINIT: alive\n");
        if ((i % 4) == 0) {
            /* Re-snapshot the port so a cable plugged in after boot shows up
             * as a change (line state / interrupt count / UDC state). */
            dump_usb_regs();
            dump_mtu3_state();
            dump_kernel_log();
        }
    }
}

/* Copy one file. Returns 0 on success, nonzero on failure. */
static int copy_file(const char *src, const char *dst)
{
    unsigned char buf[4096];
    long fd_in, fd_out, got, w;

    fd_in = openat(AT_FDCWD, src, O_RDONLY, 0);
    if (fd_in < 0)
        return -1;

    fd_out = openat(AT_FDCWD, dst, O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd_out < 0) {
        close_(fd_in);
        return -1;
    }

    while ((got = read_(fd_in, buf, sizeof(buf))) > 0) {
        long off = 0;
        while (off < got) {
            w = write_(fd_out, buf + off, got - off);
            if (w <= 0) {
                close_(fd_in);
                close_(fd_out);
                return -1;
            }
            off += w;
        }
    }

    close_(fd_in);
    close_(fd_out);
    return 0;
}

/*
 * Mount nvdata read-only and copy the WiFi NVRAM blob out of it.  The copy on
 * the mounted rootfs (/newroot) is the important one, because the WiFi driver
 * may load only after switch_root and the initramfs tmpfs is gone by then.
 * Also place it in the initramfs tree for any early retry before the pivot.
 */
static void copy_wifi_from_nvdata(int copy_rootfs)
{
    kmsg("CINIT: nvdata: waiting for ");
    kmsg(NVDATA_PARTITION);
    kmsg("\n");
    wait_for_dev(NVDATA_PARTITION);

    mkdirat(AT_FDCWD, "/nvdata", 0755);
    if (mount_(NVDATA_PARTITION, "/nvdata", "ext4", MS_RDONLY, 0) != 0) {
        kmsg("CINIT: nvdata mount failed (continuing without WiFi NVRAM)\n");
        return;
    }

    mkdir_p("/lib/firmware/mediatek/mt6895");
    if (copy_rootfs)
        mkdir_p("/newroot/lib/firmware/mediatek/mt6895");

    if (!exists(NVDATA_WIFI_SRC)) {
        kmsg("CINIT: nvdata WIFI blob not found (continuing)\n");
    } else {
        if (copy_rootfs) {
            if (copy_file(NVDATA_WIFI_SRC, WIFI_DST_ROOTFS) == 0)
                kmsg("CINIT: copied WiFi NVRAM to rootfs\n");
            else
                kmsg("CINIT: failed to copy WiFi NVRAM to rootfs\n");
        }
        if (copy_file(NVDATA_WIFI_SRC, WIFI_DST_INITRAMFS) == 0)
            kmsg("CINIT: copied WiFi NVRAM to initramfs\n");
        else
            kmsg("CINIT: failed to copy WiFi NVRAM to initramfs\n");
    }

    if (!exists(NVDATA_BT_ADDR_SRC)) {
        kmsg("CINIT: nvdata BT_Addr not found (continuing)\n");
    } else {
        if (copy_rootfs) {
            if (copy_file(NVDATA_BT_ADDR_SRC, BT_ADDR_DST_ROOTFS) == 0)
                kmsg("CINIT: copied BT_Addr to rootfs\n");
            else
                kmsg("CINIT: failed to copy BT_Addr to rootfs\n");
        }
        if (copy_file(NVDATA_BT_ADDR_SRC, BT_ADDR_DST_INITRAMFS) == 0)
            kmsg("CINIT: copied BT_Addr to initramfs\n");
        else
            kmsg("CINIT: failed to copy BT_Addr to initramfs\n");
    }

    umount2_("/nvdata", 0);
}

/*
 * Some firmware is only requested after switch_root (WiFi power-on, touch
 * runtime resume), so it must be on the real rootfs, not only in the
 * initramfs tmpfs.  Mirror the blobs from /lib/firmware (initramfs) to
 * /newroot/lib/firmware (rootfs).
 */
static void copy_firmware_to_rootfs(void)
{
    char src[128], dst[128], msg[160];
    int i, nfiles;

    mkdir_p("/newroot/lib/firmware");
    mkdir_p("/newroot/lib/firmware/mediatek/mt6895");
    nfiles = (int)(sizeof(ROOTFS_FW_FILES) / sizeof(ROOTFS_FW_FILES[0]));

    for (i = 0; i < nfiles; i++) {
        concat(src, "/lib/firmware/", ROOTFS_FW_FILES[i], sizeof(src));
        concat(dst, "/newroot/lib/firmware/", ROOTFS_FW_FILES[i], sizeof(dst));

        concat(msg, "CINIT: copying fw ", ROOTFS_FW_FILES[i], sizeof(msg));
        concat(msg, msg, "\n", sizeof(msg));
        kmsg(msg);

        if (copy_file(src, dst) == 0) {
            concat(msg, "CINIT: copied fw ", ROOTFS_FW_FILES[i], sizeof(msg));
            concat(msg, msg, "\n", sizeof(msg));
            kmsg(msg);
        } else {
            concat(msg, "CINIT: failed fw ", ROOTFS_FW_FILES[i], sizeof(msg));
            concat(msg, msg, "\n", sizeof(msg));
            kmsg(msg);
        }
    }

    kmsg("CINIT: firmware mirror done\n");
}

/* Wait up to ~5s for any /dev/sd* to appear, then list them. */
static void list_disks(void)
{
    unsigned char buf[4096];
    long fd, got, off;
    int i, count = 0;

    for (i = 0; i < 50; i++) {
        if (exists("/dev/sda") || exists("/dev/sdb") ||
            exists("/dev/sdc") || exists("/dev/sdd"))
            break;
        sleep_ms(100);
    }

    kmsg("CINIT: disks:\n");
    fd = openat(AT_FDCWD, "/dev", O_RDONLY, 0);
    if (fd < 0) {
        kmsg("CINIT: /dev open failed\n");
        return;
    }

    while ((got = getdents64(fd, buf, sizeof(buf))) > 0) {
        for (off = 0; off < got; off += ((struct dirent64 *)(buf + off))->d_reclen) {
            struct dirent64 *d = (struct dirent64 *)(buf + off);
            char line[64];
            long n = 0, j;

            if (d->d_reclen == 0)
                break;
            if (!starts_with(d->d_name, "sd"))
                continue;
            for (j = 0; d->d_name[j] && n < (long)sizeof(line) - 2; j++)
                line[n++] = d->d_name[j];
            line[n++] = '\n';
            kmsg("CINIT:   ");
            write_(g_kmsg_fd, line, n);
            count++;
        }
    }
    close_(fd);

    if (count == 0)
        kmsg("CINIT: no sd disks found\n");
}

/* Mount BOOT_PARTITION at /newroot, move it over /, and exec /sbin/init. */
static void boot_rootfs(void)
{
    const char *argv[2], *envp[3];

    kmsg("CINIT: mounting ");
    kmsg(BOOT_PARTITION);
    kmsg("\n");

    mkdirat(AT_FDCWD, "/newroot", 0755);
    if (mount_(BOOT_PARTITION, "/newroot", "ext4", 0, 0) != 0) {
        kmsg("CINIT: mount failed\n");
        for (;;)
            sleep_ms(60000);
    }

    /* The WiFi driver is loaded after switch_root, so both the NVRAM blob
     * and the connectivity firmware must be on the real rootfs (not the
     * initramfs tmpfs).  Copy them out now, before we pivot.
     */
    copy_wifi_from_nvdata(1);
    copy_firmware_to_rootfs();

    mkdirat(AT_FDCWD, "/newroot/proc", 0755);
    mount_("proc", "/newroot/proc", "proc", MS_NOSUID | MS_NOEXEC, 0);
    mkdirat(AT_FDCWD, "/newroot/sys", 0755);
    mount_("sysfs", "/newroot/sys", "sysfs", MS_NOSUID | MS_NOEXEC, 0);
    mkdirat(AT_FDCWD, "/newroot/dev", 0755);
    mount_("devtmpfs", "/newroot/dev", "devtmpfs",
           MS_NOSUID, "mode=0755");
    mkdirat(AT_FDCWD, "/newroot/run", 0755);
    mount_("tmpfs", "/newroot/run", "tmpfs",
           MS_NOSUID | MS_NOEXEC, 0);
    mkdirat(AT_FDCWD, "/newroot/tmp", 0755);
    mount_("tmpfs", "/newroot/tmp", "tmpfs",
           MS_NOSUID, 0);
    mkdirat(AT_FDCWD, "/newroot/dev/pts", 0755);
    mount_("devpts", "/newroot/dev/pts", "devpts",
           MS_NOSUID | MS_NOEXEC, 0);

    kmsg("CINIT: switch_root -> /sbin/init\n");
    chdir_("/newroot");
    mount_(".", "/", 0, MS_MOVE, 0);
    chroot_(".");
    chdir_("/");

    argv[0] = "/sbin/init";
    argv[1] = 0;
    envp[0] = "HOME=/";
    envp[1] = "TERM=linux";
    envp[2] = 0;
    execve_("/sbin/init", argv, envp);

    kmsg("CINIT: exec /sbin/init failed\n");
    for (;;)
        sleep_ms(60000);
}

void _start(void)
{
#if XAGA_HANG_AT_INIT
    /*
     * XAGA-PORT diagnostic stage 0: park PID 1 before it touches anything.
     *
     * With this enabled the kernel runs, unpacks the initramfs and execs
     * /init, and then nothing else happens.  Interpretation on the phone:
     *   - bootloader logo stays forever -> no panic; the reset loop comes
     *     from something init does, not from an early kernel panic;
     *   - device still resets            -> the panic happens before/at
     *     userspace, i.e. in the kernel or while loading the ramdisk.
     *
     * Build with -DXAGA_HANG_AT_INIT=0 to disable (Makefile variable
     * XAGA_HANG_AT_INIT).
     */
    for (;;)
        sleep_ms(60000);
#endif

    mkdirat(AT_FDCWD, "/dev", 0755);
    mount_("devtmpfs", "/dev", "devtmpfs",
           MS_NOSUID | MS_STRICTATIME, "mode=0755");

    mkdirat(AT_FDCWD, "/proc", 0755);
    mount_("proc", "/proc", "proc", MS_NOSUID | MS_NOEXEC, 0);

    mkdirat(AT_FDCWD, "/sys", 0755);
    mount_("sysfs", "/sys", "sysfs", MS_NOSUID | MS_NOEXEC, 0);

    g_kmsg_fd = openat(AT_FDCWD, "/dev/kmsg", O_WRONLY | O_CLOEXEC, 0);
    if (g_kmsg_fd < 0)
        g_kmsg_fd = 0;

    kmsg("CINIT: minimal init start\n");

    /* XAGA-PORT: UFS is modular; bring it up first because the trace sink
     * (vendor_boot_b), nvdata and userdata all live on /dev/sdc*.  Lines
     * printed meanwhile are buffered and flushed once the partition opens. */
    /* Watchdog first: LK armed it and the kernel only pings after a driver
     * binds (CONFIG_WATCHDOG_HANDLE_BOOT_ENABLED).  Skipped in XAGA_NO_WDT
     * builds on purpose, so the phone resets and LK dumps expdb. */
#if !XAGA_NO_WDT
    insmod_one("/lib/modules/mtk_wdt.ko");
#endif
    load_modules_from_list();
    wait_for_dev(LOG_PARTITION);
    wait_for_dev(LOG_PARTITION);        /* ~10 s total for a slow UFS probe */
    log_open_device();
    kmsg(g_log_fd >= 0 ? "CINIT: trace sink ok -> " LOG_PARTITION "\n"
                       : "CINIT: trace sink FAILED, no UFS block device\n");
    kmsg_file("/proc/partitions", 2048);
    /* XAGA-PORT: why is nothing bound?  devices_deferred names every device
     * still waiting for a supplier, which is exactly what we need for the
     * i2c -> mt6375 -> tcpc -> typec -> mtu3 chain. */
    mkdir_p("/sys/kernel/debug");
    mount_("debugfs", "/sys/kernel/debug", "debugfs", 0, 0);
    kmsg_file("/sys/kernel/debug/devices_deferred", 3000);
    if (write_file("/sys/bus/platform/drivers/i2c-mt65xx/bind",
                   "11280000.i2c\n") == 0)
        kmsg("CINIT: manual i2c bind ok\n");
    else
        kmsg("CINIT: manual i2c bind failed\n");
    kmsg_dir("/sys/bus/i2c/devices");
    kmsg_dir("/sys/bus/platform/drivers/i2c-mt65xx");
    kmsg_dir("/sys/class/typec");
    kmsg_dir("/sys/class/usb_role");
    kmsg_file("/sys/bus/platform/devices/11280000.i2c/uevent", 256);
    dump_kernel_log();

    /* Allow LK to dump the next crash to expdb (stock aee does this). */
    expdb_invalidate();

    /* The kernel can request firmware on any boot path, so the nvdata blobs
     * are seeded into the initramfs /lib/firmware before we branch. */
    copy_wifi_from_nvdata(0);

    /* XAGA-PORT: the 6.12 bring-up initramfs goes straight to adb (see
     * XAGA_DEFAULT_ADB); volume-up still works when it is built as 0. */
    if (XAGA_DEFAULT_ADB || volume_up_pressed())
        adb_recovery();

    /* Volume down or a /bootnext.init2nd request hands the rest of the boot
     * to /init2nd on the Arch rootfs, which picks the boot entry. */
    if (init2nd_requested())
        init2nd_boot();

    list_disks();
    boot_rootfs();

    /* unreachable */
    for (;;)
        ;
}
