include ../utils/rt.mk

ROOTDIR := $(abspath ../../../..)
BUILDDIR = $(CURDIR)/build
JOBS ?= 4
TUTORIAL_ENV = bash "$(CURDIR)/setup.sh" run

.DEFAULT_GOAL := all
.PHONY: setup clean all gvsoc prepare run

setup:
	JOBS=$(JOBS) bash "$(CURDIR)/setup.sh" setup

clean:
	rm -rf $(BUILDDIR)

all:
	mkdir -p $(BUILDDIR)
	$(TUTORIAL_ENV) riscv64-unknown-elf-gcc -g -o $(BUILDDIR)/test main.c $(RT_SRCS) $(RT_FLAGS)

gvsoc:
	$(TUTORIAL_ENV) $(MAKE) -C $(ROOTDIR) TARGETS=my_system MODULES=$(CURDIR) CMAKE_FLAGS="-j $(JOBS)" build

prepare:
	cp solution/my_system.py .

run:
	$(TUTORIAL_ENV) gvsoc --target-dir=$(CURDIR) --target=my_system --work-dir=$(BUILDDIR) --binary=$(BUILDDIR)/test run $(runner_args)
