# Run make from Ubuntu on WSL, not from Windows.
# module/     kernel module sources
# userspace/  example program
# include/    header shared by both
# build/      all generated files

KVER := $(shell uname -r 2>/dev/null)
KDIR ?= /lib/modules/$(KVER)/build

ifeq ($(wildcard $(KDIR)/Makefile),)
ifneq ($(wildcard $(HOME)/wsl-kernel/current/Makefile),)
KDIR := $(HOME)/wsl-kernel/current
endif
endif

MODULE_DIR := $(CURDIR)/module
USER_SRC := $(CURDIR)/userspace/hello_user.c
BUILD_DIR := $(CURDIR)/build
USER_BIN := $(BUILD_DIR)/hello_user
KO := $(BUILD_DIR)/hello.ko

.PHONY: all clean load unload module user

all: module user

module:
	@test -n "$(KVER)" || { echo "Run make inside Ubuntu WSL"; exit 1; }
	@test -f "$(KDIR)/Makefile" || { echo "Kernel build tree not found: $(KDIR)"; echo "Run: bash scripts/prepare-wsl.sh"; exit 1; }
	mkdir -p "$(BUILD_DIR)"
	$(MAKE) -C "$(KDIR)" LOCALVERSION= M="$(MODULE_DIR)" MO="$(BUILD_DIR)" modules

user: $(USER_BIN)

$(USER_BIN): $(USER_SRC) include/hello_uapi.h
	mkdir -p "$(BUILD_DIR)"
	$(CC) -Wall -Wextra -O2 -I$(CURDIR)/include -o $@ $(USER_SRC)

clean:
	@if [ -f "$(KDIR)/Makefile" ]; then $(MAKE) -C "$(KDIR)" LOCALVERSION= M="$(MODULE_DIR)" MO="$(BUILD_DIR)" clean; fi
	rm -rf "$(BUILD_DIR)"

load: module
	sudo insmod "$(KO)"
	dmesg | tail -n 5

unload:
	sudo rmmod hello
	dmesg | tail -n 5
