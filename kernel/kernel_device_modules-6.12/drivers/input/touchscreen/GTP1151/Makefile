#
# Makefile for the Goodix GT1151 touchscreen driver.
#


obj-m += gtp1151.o
gtp1151-y += gt1x_generic.o gt1x_update.o tpd_control.o \
	    tpd_button.o  gt1x_tpd.o tpd_default.o \
	    tpd_misc.o tpd_setting.o tpd_debug.o


# XAGA-PORT: gtp1151-linux612 -- met_ftrace_touch.h is included
# via TRACE_INCLUDE_PATH "."; make the source dir an include root.
ccflags-y += -I$(src)
