# SPDX-License-Identifier: GPL-2.0-or-later
SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := firmware

BUILD ?= build
CROSS_COMPILE ?= aarch64-linux-gnu-
FIPTOOL ?= fiptool
OPENWRT_COMMIT := 64900e756efa667774214f9c6b17c113222e01f7
UBOOT_SHA := b4f032848e56cc8f213ad59f9132c084dbbb632bc29176d024e58220e0efdf4a
SD_SHA := 47dd1a7d09a61accfdddfded1a7a2968b4fe008a77bdd08ee07fecafec6282cf

.PHONY: firmware
firmware:
	test -n "$(OPENWRT)" && test -n "$(UBOOT_ARCHIVE)" && test -n "$(REFERENCE_SD)"
	test "$$(git -C "$(OPENWRT)" rev-parse HEAD)" = "$(OPENWRT_COMMIT)"
	test -z "$$(git -C "$(OPENWRT)" status --porcelain -- package/boot/uboot-mediatek)"
	printf '%s  %s\n' "$(UBOOT_SHA)" "$(UBOOT_ARCHIVE)" | sha256sum -c
	printf '%s  %s\n' "$(SD_SHA)" "$(REFERENCE_SD)" | sha256sum -c
	mkdir -p -- "$(BUILD)"
	test ! -e "$(BUILD)/u-boot"
	mkdir -- "$(BUILD)/u-boot"
	tar -xf "$(UBOOT_ARCHIVE)" --strip-components=1 -C "$(BUILD)/u-boot"
	export LC_ALL=C; for p in "$(OPENWRT)"/package/boot/uboot-mediatek/patches/*.patch; do \
		patch --batch --forward -d "$(BUILD)/u-boot" -p1 < "$$p"; \
	done
	cp rescue.c "$(BUILD)/u-boot/cmd/openlepus_rescue.c"
	cp rescue_abi.h "$(BUILD)/u-boot/cmd/"
	printf '\nobj-y += openlepus_rescue.o\n' >> "$(BUILD)/u-boot/cmd/Makefile"
	$(MAKE) -C "$(BUILD)/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" mt7986a_bpi-r3-sd_defconfig
	"$(BUILD)/u-boot/scripts/config" --file "$(BUILD)/u-boot/.config" --disable TOOLS_LIBCRYPTO --set-str LOCALVERSION -openlepus-rescue
	$(MAKE) -C "$(BUILD)/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" u-boot.bin
	gzip -dc -- "$(REFERENCE_SD)" > "$(BUILD)/reference.img"
	dd if="$(BUILD)/reference.img" of="$(BUILD)/reference.fip" bs=512 skip=13312 count=8192 status=none
	rm -- "$(BUILD)/reference.img"
	"$(FIPTOOL)" unpack --soc-fw "$(BUILD)/bl31.bin" "$(BUILD)/reference.fip"
	"$(FIPTOOL)" create --soc-fw "$(BUILD)/bl31.bin" --nt-fw "$(BUILD)/u-boot/u-boot.bin" "$(BUILD)/bpi-r3-sd.fip"
	test "$$(stat -c %s "$(BUILD)/bpi-r3-sd.fip")" -le 4194304
	"$(FIPTOOL)" info "$(BUILD)/bpi-r3-sd.fip"
