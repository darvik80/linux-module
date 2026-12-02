#!/bin/bash
set -euo pipefail
mkdir -p /opt/debug/share
exec qemu-system-x86_64 \
	-accel tcg,thread=multi \
	-m 512 \
	-smp 2 \
	-kernel /usr/src/linux/arch/x86/boot/bzImage \
	-initrd /opt/debug/rootfs.cpio.gz \
	-append "console=ttyS0,115200 nokaslr loglevel=7" \
	-nographic \
	-gdb tcp::1234 \
	-virtfs local,path=/opt/debug/share,mount_tag=host,security_model=none,id=host
