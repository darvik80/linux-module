#!/bin/bash
# Rebuild the module and the guest initramfs. QEMU is started separately.
set -euo pipefail

/opt/debug/rebuild-module.sh
/opt/debug/pack-rootfs.sh
echo "rootfs packed"
