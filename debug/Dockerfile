FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
		build-essential \
		bc \
		bison \
		flex \
		libelf-dev \
		libssl-dev \
		qemu-system-x86 \
		gdb \
		cpio \
		gzip \
		wget \
		ca-certificates \
		xz-utils \
		python3 \
		busybox-static \
	&& rm -rf /var/lib/apt/lists/*

ARG KERNEL_VERSION=6.12.57

WORKDIR /usr/src
RUN wget -O linux.tar.xz \
		"https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${KERNEL_VERSION}.tar.xz" \
	&& tar -xf linux.tar.xz \
	&& rm linux.tar.xz \
	&& ln -s "linux-${KERNEL_VERSION}" linux

COPY debug/kernel.fragment /opt/debug/kernel.fragment

WORKDIR /usr/src/linux
RUN make defconfig \
	&& ./scripts/kconfig/merge_config.sh -m .config /opt/debug/kernel.fragment \
	&& make olddefconfig \
	&& grep -q '^CONFIG_DEBUG_INFO=y' .config \
	&& grep -q '^CONFIG_GDB_SCRIPTS=y' .config \
	&& grep -q '^CONFIG_9P_FS=y' .config \
	&& jobs=$(nproc) \
	&& if [ "$jobs" -gt 8 ]; then jobs=8; fi \
	&& make -j"$jobs" bzImage

COPY debug/init debug/pack-rootfs.sh debug/rebuild.sh debug/rebuild-module.sh debug/qemu.sh debug/entrypoint.sh debug/gdb.sh debug/gdbinit /opt/debug/
COPY module/ /opt/src/module/
COPY include/ /opt/src/include/
COPY userspace/ /opt/src/userspace/

RUN chmod +x /opt/debug/init /opt/debug/*.sh \
	&& /opt/debug/rebuild.sh

EXPOSE 1234
ENTRYPOINT ["/opt/debug/entrypoint.sh"]
