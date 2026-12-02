#!/bin/bash
set -euo pipefail

cmd=${1:-qemu}
case "$cmd" in
qemu)
	/opt/debug/rebuild.sh
	exec /opt/debug/qemu.sh
	;;
rebuild)
	exec /opt/debug/rebuild.sh
	;;
gdb)
	shift || true
	exec /opt/debug/gdb.sh "$@"
	;;
*)
	echo "commands: qemu, rebuild, gdb" >&2
	exit 1
	;;
esac
