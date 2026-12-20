# SPDX-License-Identifier: GPL-2.0-or-later
SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.ONESHELL:
.DEFAULT_GOAL := firmware

BUILD ?= build
CACHE ?= $(BUILD)/cache
CROSS_COMPILE ?= aarch64-linux-gnu-
OPENWRT_COMMIT := 64900e756efa667774214f9c6b17c113222e01f7
TFA_COMMIT := 78a0dfd927bb00ce973a1f8eb4079df0f755887a
SD_IMAGE := openwrt-25.12.6-mediatek-filogic-bananapi_bpi-r3-sdcard.img.gz

# Download atomically and recheck cache hits before using them.
define fetch
if [[ ! -f "$(CACHE)/$(1)" ]]; then
    curl -fLsS --retry 3 --output "$$stage/$(1)" "$(2)"
    printf '%s  %s\n' '$(3)' "$$stage/$(1)" | sha256sum -c
    mv -- "$$stage/$(1)" "$(CACHE)/$(1)"
else
    printf '%s  %s\n' '$(3)' "$(CACHE)/$(1)" | sha256sum -c
fi
endef

.PHONY: firmware release
firmware:
	@mkdir -p -- "$(BUILD)" "$(CACHE)"
	stage=$$(mktemp -d "$(BUILD)/.firmware.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	$(call fetch,openwrt.tar.gz,https://codeload.github.com/openwrt/openwrt/tar.gz/$(OPENWRT_COMMIT),c80b17d67a75b3a647d82187329bfdbf83b237f895d45b2beae3aad8a73f813a)
	$(call fetch,u-boot-2025.10.tar.bz2,https://sources.openwrt.org/u-boot-2025.10.tar.bz2,b4f032848e56cc8f213ad59f9132c084dbbb632bc29176d024e58220e0efdf4a)
	$(call fetch,tf-a.tar.gz,https://codeload.github.com/mtk-openwrt/arm-trusted-firmware/tar.gz/$(TFA_COMMIT),571786d512856ed58f61ab95c404b22685135a5795664f9a724117faa87a4b5d)
	$(call fetch,$(SD_IMAGE),https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/$(SD_IMAGE),47dd1a7d09a61accfdddfded1a7a2968b4fe008a77bdd08ee07fecafec6282cf)

	mkdir -- "$$stage/u-boot" "$$stage/openwrt" "$$stage/tf-a"
	tar -xf "$(CACHE)/openwrt.tar.gz" --strip-components=1 -C "$$stage/openwrt"
	tar -xf "$(CACHE)/u-boot-2025.10.tar.bz2" --strip-components=1 -C "$$stage/u-boot"
	tar -xf "$(CACHE)/tf-a.tar.gz" --strip-components=1 -C "$$stage/tf-a"
	export LC_ALL=C
	for patch_file in "$$stage"/openwrt/package/boot/uboot-mediatek/patches/*.patch; do
	    patch --batch --forward -d "$$stage/u-boot" -p1 < "$$patch_file"
	done
	cp standalone_api.c "$$stage/u-boot/cmd/openlepus_standalone_api.c"
	cp standalone_abi.h "$$stage/u-boot/cmd/"
	printf '\nobj-y += openlepus_standalone_api.o\n' >> "$$stage/u-boot/cmd/Makefile"
	$(MAKE) -C "$$stage/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" mt7986a_bpi-r3-sd_defconfig
	"$$stage/u-boot/scripts/config" --file "$$stage/u-boot/.config" --disable TOOLS_LIBCRYPTO --set-str LOCALVERSION -openlepus
	$(MAKE) -C "$$stage/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" u-boot.bin
	$(MAKE) -C "$$stage/tf-a/tools/fiptool"

	gzip -dc -- "$(CACHE)/$(SD_IMAGE)" > "$$stage/reference.img"
	dd if="$$stage/reference.img" of="$$stage/reference.fip" bs=512 skip=13312 count=8192 status=none
	fiptool="$$stage/tf-a/tools/fiptool/fiptool"
	"$$fiptool" unpack --soc-fw "$$stage/bl31.bin" "$$stage/reference.fip"
	"$$fiptool" create --soc-fw "$$stage/bl31.bin" --nt-fw "$$stage/u-boot/u-boot.bin" "$$stage/bpi-r3-sd.fip"
	test "$$(stat -c %s "$$stage/bpi-r3-sd.fip")" -le 4194304
	"$$fiptool" info "$$stage/bpi-r3-sd.fip"
	mv -- "$$stage/bpi-r3-sd.fip" "$(BUILD)/bpi-r3-sd.fip"

release: firmware
	@stage=$$(mktemp -d "$(BUILD)/.source.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	git archive --format=tar HEAD > "$$stage/openlepus-uboot.tar"
	cp "$(CACHE)"/{openwrt.tar.gz,u-boot-2025.10.tar.bz2,tf-a.tar.gz} "$$stage/"
	tar -czf "$$stage/firmware-sources.tar.gz" -C "$$stage" openlepus-uboot.tar openwrt.tar.gz u-boot-2025.10.tar.bz2 tf-a.tar.gz
	mv -- "$$stage/firmware-sources.tar.gz" "$(BUILD)/firmware-sources.tar.gz"
	(cd "$(BUILD)" && sha256sum bpi-r3-sd.fip firmware-sources.tar.gz) > "$$stage/SHA256SUMS"
	mv -- "$$stage/SHA256SUMS" "$(BUILD)/SHA256SUMS"
