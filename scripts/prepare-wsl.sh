#!/bin/bash
# Prepare headers for the running Microsoft WSL2 kernel and build hello.ko.
# Ubuntu has no linux-headers package for *-microsoft-standard-WSL2.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
PROJECT=$(cd "$SCRIPT_DIR/.." && pwd)
ROOT="$HOME/wsl-kernel"
PREFIX="$ROOT/host"
SRC="$ROOT/src"
KVER=$(uname -r)
VER=${KVER%%-*}
TAG="linux-msft-wsl-${VER}"
URL="https://github.com/microsoft/WSL2-Linux-Kernel/archive/refs/tags/${TAG}.tar.gz"
KIMG="/mnt/c/Program Files/WSL/tools/kernel"

if [[ "$KVER" != *microsoft-standard-WSL2 ]]; then
	echo "Это не ядро WSL ($KVER). Соберите модуль обычным make." >&2
	exit 1
fi

mkdir -p "$ROOT"

if [[ ! -f "$PREFIX/usr/include/libelf.h" ]]; then
	echo "Ставлю заголовки libelf в $PREFIX (без sudo)"
	mkdir -p "$ROOT/debs"
	(cd "$ROOT/debs" && apt-get download libelf-dev)
	rm -rf "$PREFIX"
	mkdir -p "$PREFIX"
	dpkg-deb -x "$ROOT/debs"/libelf-dev_*.deb "$PREFIX"
	find "$PREFIX" -name 'libelf.so' -type l -exec ln -sfn /lib/x86_64-linux-gnu/libelf.so.1 {} \;
fi

INCDIR=$(find "$PREFIX" -name libelf.h -printf '%h\n' -quit)
LIBDIR=$(find "$PREFIX" -name libelf.so -printf '%h\n' -quit)
export CPATH="${INCDIR}${CPATH:+:$CPATH}"
export LIBRARY_PATH="${LIBDIR}${LIBRARY_PATH:+:$LIBRARY_PATH}"

# BTF fields are part of struct module in this kernel. pahole has to be
# visible while configuring and while linking the .ko, or the module is
# rejected with "this_module section size must match".
if [[ ! -x "$PREFIX/usr/bin/pahole" ]] && ! command -v pahole >/dev/null 2>&1; then
	echo "Ставлю pahole в $PREFIX (без sudo)"
	mkdir -p "$ROOT/debs" "$PREFIX"
	(cd "$ROOT/debs" && apt-get download pahole)
	dpkg-deb -x "$ROOT/debs"/pahole_*.deb "$PREFIX"
fi
export PATH="$PREFIX/usr/bin:${PATH}"
pahole --version

if [[ ! -f "$SRC/Makefile" ]]; then
	echo "Скачиваю $TAG"
	curl -fL --retry 3 -o "$ROOT/src.tar.gz" "$URL"
	rm -rf "$ROOT/unpack" "$SRC"
	mkdir -p "$ROOT/unpack"
	tar -xzf "$ROOT/src.tar.gz" -C "$ROOT/unpack"
	mv "$ROOT/unpack"/* "$SRC"
	rmdir "$ROOT/unpack"
fi
ln -sfn "$SRC" "$ROOT/current"

if ! grep -q "CONFIG_DEBUG_INFO_BTF_MODULES 1" "$SRC/include/generated/autoconf.h" 2>/dev/null; then
	echo "Готовлю дерево ядра (modules_prepare)"
	zcat /proc/config.gz > "$SRC/.config"
	(
		cd "$SRC"
		# No gcc-*-plugin-dev package is installed. No plugin is selected
		# in the WSL config (RANDSTRUCT_NONE), so dropping this does not
		# change struct layout. BTF stays on: it changes struct module.
		./scripts/config --disable GCC_PLUGINS
		make LOCALVERSION= olddefconfig
		grep -q '^CONFIG_DEBUG_INFO_BTF_MODULES=y' .config
		make LOCALVERSION= -j"$(nproc)" modules_prepare
	)
fi

RELEASE=$(tr -d '"' < "$SRC/include/config/kernel.release")
echo "kernel.release=$RELEASE"
if [[ "$RELEASE" != "$KVER" ]]; then
	echo "Версия дерева ($RELEASE) не совпала с запущенным ядром ($KVER)." >&2
	exit 1
fi

echo "Снимаю CRC экспортов из ядра WSL"
python3 "$SCRIPT_DIR/extract-symvers.py" \
	"$KIMG" \
	"$SRC/Module.symvers" \
	"$SRC/scripts/extract-vmlinux"

echo "Собираю модуль и пример userspace"
make -C "$PROJECT" KDIR="$SRC" clean
make -C "$PROJECT" KDIR="$SRC"
echo "Готово: $PROJECT/build/hello.ko и $PROJECT/build/hello_user"
modinfo "$PROJECT/build/hello.ko" | sed -n '1,12p'
