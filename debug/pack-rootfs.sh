#!/bin/bash
# Pack the guest initramfs. hello.ko is already in /opt/debug/share.
set -euo pipefail

STAGE=$(mktemp -d)
BB=$(command -v busybox)
mkdir -p "$STAGE/bin" "$STAGE/proc" "$STAGE/sys" "$STAGE/dev" "$STAGE/mnt"
cp "$BB" "$STAGE/bin/busybox"
ln -sfn busybox "$STAGE/bin/sh"
ln -sfn busybox "$STAGE/bin/mount"
ln -sfn busybox "$STAGE/bin/mkdir"
ln -sfn busybox "$STAGE/bin/echo"
ln -sfn busybox "$STAGE/bin/insmod"
ln -sfn busybox "$STAGE/bin/rmmod"
ln -sfn busybox "$STAGE/bin/cat"
ln -sfn busybox "$STAGE/bin/ls"
cp /opt/debug/init "$STAGE/init"
chmod 755 "$STAGE/init"
cp /opt/debug/share/hello.ko "$STAGE/hello.ko"
if [[ -f /opt/debug/share/hello_user ]]; then
	cp /opt/debug/share/hello_user "$STAGE/hello_user"
	chmod 755 "$STAGE/hello_user"
fi
(cd "$STAGE" && find . -print0 | cpio --null -o -H newc | gzip -9) > /opt/debug/rootfs.cpio.gz
rm -rf "$STAGE"
echo "rootfs: /opt/debug/rootfs.cpio.gz"
