#!/bin/bash
# Compile hello.ko and hello_user into the 9p share. Does not pack the
# initramfs and does not reboot QEMU. The guest then loads /mnt/hello.ko.
set -euo pipefail

if [[ -f /src/module/hello.c ]]; then
	SRC=/src
else
	SRC=/opt/src
fi

if [[ ! -f /usr/src/linux/scripts/module.lds ]]; then
	# bzImage does not build scripts/module.lds. Needed once per kernel tree.
	make -C /usr/src/linux modules_prepare
	cp -f /usr/src/linux/vmlinux.symvers /usr/src/linux/Module.symvers
fi

DEST=/opt/debug/modbuild
mkdir -p "$DEST/module" "$DEST/include" /opt/debug/share
cp "$SRC/module/hello.c" "$SRC/module/Makefile" "$DEST/module/"
cp "$SRC/include/hello_uapi.h" "$DEST/include/"
# kbuild already passes -O2 and -fomit-frame-pointer. KCFLAGS is appended,
# and gcc keeps the last of each, so the module keeps arguments and line numbers.
make -C /usr/src/linux M="$DEST/module" \
	KCFLAGS="-Og -fno-omit-frame-pointer -fno-inline" \
	modules
cp "$DEST/module/hello.ko" /opt/debug/share/hello.ko
gcc -static -Wall -Wextra -g -Og \
	-I"$SRC/include" \
	-o /opt/debug/share/hello_user \
	"$SRC/userspace/hello_user.c"
chmod 755 /opt/debug/share/hello_user
echo "module: /opt/debug/share/hello.ko"
echo "userspace: /opt/debug/share/hello_user"
