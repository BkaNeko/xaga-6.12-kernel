/* Dump xaga MT6895 USB (mtu3) + U2 PHY registers and append the report to
 * /dev/kmsg, so an initramfs with no shell can still get it into the trace.
 * Used to compare a working 5.10/vendor stack with the 6.12 port. */
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdarg.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>

static int fd;
static char out[8192];
static size_t olen;

static void emit(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
static void emit(const char *fmt, ...)
{
    va_list ap;
    int n;
    va_start(ap, fmt);
    n = vsnprintf(out + olen, sizeof(out) - olen, fmt, ap);
    va_end(ap);
    if (n > 0) olen += (size_t)n < sizeof(out) - olen ? (size_t)n : sizeof(out) - olen - 1;
}

static uint32_t rd(uint32_t addr)
{
    long page = 4096;
    uint32_t off = addr & (page - 1);
    void *base = mmap(NULL, page, PROT_READ, MAP_SHARED, fd, addr - off);
    if (base == MAP_FAILED) return 0xdeadbeef;
    uint32_t v = *(volatile uint32_t *)((char *)base + off);
    munmap(base, page);
    return v;
}

static void dump(const char *tag, uint32_t base, uint32_t from, uint32_t to)
{
    for (uint32_t o = from; o <= to; o += 4) {
        uint32_t v = rd(base + o);
        if (v != 0)
            emit("%s+%03x = %08x\n", tag, o, v);
    }
}

int main(int argc, char **argv)
{
    int kmsg;
    const char *pfx = (argc > 1) ? argv[1] : "USBREG";

    fd = open("/dev/mem", O_RDWR | O_SYNC);
    kmsg = open("/dev/kmsg", O_WRONLY);
    if (fd < 0) {
        if (kmsg >= 0) { dprintf(kmsg, "%s: /dev/mem missing\n", pfx); }
        return 1;
    }

    emit("%s: MAC/IPPC (decode)\n", pfx);
    uint32_t u2 = rd(0x11203e50), pm = rd(0x11203404), dc = rd(0x1120340c);
    uint32_t otg = rd(0x11203e18), d1 = rd(0x11e4036c), d0 = rd(0x11e40368);
    emit("%s: U2CTRL=%08x PM=%08x DC=%08x OTGSTS=%08x DTM0=%08x DTM1=%08x\n",
         pfx, u2, pm, dc, otg, d0, d1);
    emit("%s: u2ctrl dis=%u pdn=%u host=%u otg_sel=%u f_iddig=%u rg_iddig=%u\n",
         pfx, u2 & 1, (u2 >> 1) & 1, (u2 >> 2) & 1, (u2 >> 7) & 1,
         (u2 >> 11) & 1, (u2 >> 12) & 1);
    emit("%s: pm softconn=%u hsen=%u suspendm_en=%u bit4=%u\n",
         pfx, (pm >> 6) & 1, (pm >> 5) & 1, pm & 1, (pm >> 4) & 1);
    emit("%s: otg vbus_valid=%u\n", pfx, (otg >> 9) & 1);
    emit("%s: dtm1 f_iddig=%u rg_iddig=%u vbusvalid=%u avalid=%u sessend=%u\n",
         pfx, (d1 >> 9) & 1, (d1 >> 1) & 1, (d1 >> 5) & 1, (d1 >> 2) & 1, (d1 >> 4) & 1);

    dump("PHY", 0x11e40000, 0x300, 0x340);
    dump("PHY", 0x11e40000, 0x360, 0x370);
    dump("MAC", 0x11200000, 0x400, 0x40c);
    dump("MAC", 0x11200000, 0xc80, 0xc88);

    if (kmsg >= 0) {
        write(kmsg, out, olen);
        close(kmsg);
    }
    /* Also leave a copy on the initramfs rootfs so init can copy it into the
     * text trace at offset 0, where no kernel ring wrap can evict it. */
    {
        int f = open("/usbregs.out", O_WRONLY | O_CREAT | O_TRUNC, 0600);
        if (f >= 0) {
            write(f, out, olen);
            close(f);
        }
    }
    fwrite(out, 1, olen, stdout);
    return 0;
}
