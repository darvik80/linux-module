#!/bin/bash
exec gdb \
	-iex "set auto-load safe-path /usr/src/linux" \
	-iex "set pagination off" \
	-x /opt/debug/gdbinit \
	/usr/src/linux/vmlinux \
	"$@"
