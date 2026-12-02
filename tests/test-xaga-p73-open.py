#!/usr/bin/env python3
"""Exercise the real p73 open path with realistic I2C device naming."""
from pathlib import Path
import os, subprocess, tempfile
repo = Path(__file__).resolve().parents[1]
source = (repo / 'kernel/kernel_device_modules-6.12/drivers/misc/mediatek/nfc/p73-spi/p73.c').read_text()
start = source.index('static int p61_match_nfcc(')
end = source.index('\n/**', source.index('static int p61_dev_open(', start))
code = source[start:end]
prefix = r'''
#include <assert.h>
#include <stddef.h>
#include <string.h>
#include <errno.h>
#include <stdio.h>
#define P61_ERR_MSG(...) ((void)0)
#define P61_DBG_MSG(...) ((void)0)
#define imajor(i) 0
#define iminor(i) 0
#define container_of(p,t,m) ((t *)((char *)(p)-offsetof(t,m)))
struct nfc_dev { int unused; };
struct device { const char *name, *of_node; void *data; int refs; };
struct miscdevice { int unused; };
struct p61_dev {
 struct miscdevice p61_device;
 struct device *nfcc_device;
 struct nfc_dev *nfcc_data;
 const char *nfcc_name;
};
struct inode { int unused; };
struct file { void *private_data; };
static int i2c_bus_type;
static struct device *devices[2];
static int of_device_is_compatible(const char *node, const void *compat)
{ return !strcmp(node, compat); }
static void *dev_get_drvdata(struct device *dev) { return dev->data; }
static void put_device(struct device *dev) { if(dev) dev->refs--; }
static struct device *bus_find_device(void *bus, void *start, const void *data,
 int (*match)(struct device *,const void *)) {
 for (int i=0;i<2;i++) if (devices[i] && match(devices[i],data)) {
  devices[i]->refs++; return devices[i];
 }
 return NULL;
}
'''
suffix = r'''
int main(void) {
 struct nfc_dev data={0};
 struct device other={"0-0028","other,nfc",&data,0};
 struct device nfc={"1-0028","qcom,nq-nci",&data,0};
 struct p61_dev p={.nfcc_name="qcom,nq-nci"};
 struct inode inode={0}; struct file f={&p.p61_device};
 assert(strcmp(nfc.name,p.nfcc_name));
 devices[0]=&other; devices[1]=&nfc;
 assert(p61_dev_open(&inode,&f)==0);
 assert(p.nfcc_data==&data && p.nfcc_device==&nfc && nfc.refs==1);
 f.private_data=&p.p61_device;
 assert(p61_dev_open(&inode,&f)==0 && nfc.refs==1);
 put_device(p.nfcc_device); p.nfcc_data=NULL; p.nfcc_device=NULL;
 nfc.data=NULL; f.private_data=&p.p61_device;
 assert(p61_dev_open(&inode,&f)==-ENODEV && nfc.refs==0 && !p.nfcc_data);
 devices[1]=NULL; f.private_data=&p.p61_device;
 assert(p61_dev_open(&inode,&f)==-ENODEV && !p.nfcc_data);
 puts("PASS: compatible lookup with I2C N-0028 names, cached reference, missing/unbound NFC rejected");
}
'''
with tempfile.TemporaryDirectory(prefix='xaga-p73-test-') as t:
 p=Path(t);(p/'test.c').write_text(prefix+code+suffix)
 subprocess.run([os.environ.get('CC','cc'),'-std=gnu11','-Wall','-Werror',str(p/'test.c'),'-o',str(p/'test')],check=True)
 subprocess.run([str(p/'test')],check=True)
