# SPDX-License-Identifier: GPL-2.0-or-later
SHELL := bash
.SHELLFLAGS := -eu -o pipefail -c
.ONESHELL:
.DEFAULT_GOAL := firmware

MMC_DEBUG ?= 0
ifneq ($(MMC_DEBUG),0)
ifneq ($(MMC_DEBUG),1)
$(error MMC_DEBUG must be 0 or 1)
endif
endif

BUILD ?= $(if $(filter 1,$(MMC_DEBUG)),build/mmc-debug,build)
CACHE ?= $(BUILD)/cache
CROSS_COMPILE ?= aarch64-linux-gnu-

include sources.mk

.PHONY: firmware sources FORCE
firmware: $(BUILD)/bpi-r3-sd.fip | sources

# Existing cache entries are checked before use without making the build stale.
sources: $(addprefix $(CACHE)/,$(ARCHIVES))
	@printf '%s\n' $(foreach a,$(ARCHIVES),'$(sha-$(a))  $(CACHE)/$(a)') | sha256sum -c

$(addprefix $(CACHE)/,$(sort $(ARCHIVES) $(SD_INPUTS))):
	@mkdir -p -- "$(@D)"
	temp=$$(mktemp "$@.XXXXXXXX")
	trap 'rm -f -- "$$temp"' EXIT
	legacy="$(CACHE)/$(legacy-$(@F))"
	if [[ -f "$$legacy" ]] && printf '%s  %s\n' '$(sha-$(@F))' "$$legacy" | sha256sum -c --status; then
	    cp --reflink=auto -- "$$legacy" "$$temp"
	else
	    curl -fLsS --retry 3 --output "$$temp" "$(url-$(@F))"
	fi
	printf '%s  %s\n' '$(sha-$(@F))' "$$temp" | sha256sum -c
	mv -- "$$temp" "$@"

$(BUILD)/toolchain: FORCE
	@mkdir -p -- "$(@D)"
	temp=$$(mktemp "$@.XXXXXXXX")
	trap 'rm -f -- "$$temp"' EXIT
	{
	    command -v "$(CROSS_COMPILE)gcc"
	    "$(CROSS_COMPILE)gcc" --version | sed -n '1p'
	    printf 'MMC_MTK_DEBUG=%s\n' '$(MMC_DEBUG)'
	} > "$$temp"
	if ! cmp -s -- "$$temp" "$@"; then mv -- "$$temp" "$@"; fi

$(BUILD)/u-boot.bin: Makefile sources.mk standalone_api.c standalone_abi.h $(BUILD)/toolchain $(CACHE)/$(OPENWRT_ARCHIVE) $(CACHE)/$(UBOOT_ARCHIVE) | sources
	@stage=$$(mktemp -d "$(BUILD)/.uboot.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	mkdir -- "$$stage/u-boot" "$$stage/openwrt"
	tar -xf "$(CACHE)/$(OPENWRT_ARCHIVE)" --strip-components=1 -C "$$stage/openwrt"
	tar -xf "$(CACHE)/$(UBOOT_ARCHIVE)" --strip-components=1 -C "$$stage/u-boot"
	export LC_ALL=C
	for patch_file in "$$stage"/openwrt/package/boot/uboot-mediatek/patches/*.patch; do
	    patch --batch --forward -d "$$stage/u-boot" -p1 < "$$patch_file"
	done
	cp standalone_api.c "$$stage/u-boot/cmd/openlepus_standalone_api.c"
	cp standalone_abi.h "$$stage/u-boot/cmd/"
	printf '\nobj-y += openlepus_standalone_api.o\n' >> "$$stage/u-boot/cmd/Makefile"
	$(MAKE) -C "$$stage/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" mt7986a_bpi-r3-sd_defconfig
	"$$stage/u-boot/scripts/config" --file "$$stage/u-boot/.config" --disable TOOLS_LIBCRYPTO --set-str LOCALVERSION -openlepus
	"$$stage/u-boot/scripts/config" --file "$$stage/u-boot/.config" $(if $(filter 1,$(MMC_DEBUG)),--enable,--disable) MMC_MTK_DEBUG
	"$$stage/u-boot/scripts/config" --file "$$stage/u-boot/.config" $(if $(filter 1,$(MMC_DEBUG)),--enable,--disable) MMC_SPEED_MODE_SET
	$(MAKE) -C "$$stage/u-boot" CROSS_COMPILE="$(CROSS_COMPILE)" u-boot.bin
	mv -- "$$stage/u-boot/u-boot.bin" "$@"

$(BUILD)/fiptool: Makefile sources.mk $(CACHE)/$(TFA_ARCHIVE) | sources
	@mkdir -p -- "$(@D)"
	stage=$$(mktemp -d "$(BUILD)/.fiptool.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	tar -xf "$(CACHE)/$(TFA_ARCHIVE)" --strip-components=1 -C "$$stage"
	$(MAKE) -C "$$stage/tools/fiptool"
	mv -- "$$stage/tools/fiptool/fiptool" "$@"

$(BUILD)/bl31.bin: Makefile sources.mk $(CACHE)/$(SD_IMAGE) $(BUILD)/fiptool | sources
	@stage=$$(mktemp -d "$(BUILD)/.bl31.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	gzip -dc -- "$(CACHE)/$(SD_IMAGE)" > "$$stage/reference.img"
	dd if="$$stage/reference.img" of="$$stage/reference.fip" bs=512 skip=13312 count=8192 status=none
	"$(BUILD)/fiptool" unpack --soc-fw "$$stage/bl31.bin" "$$stage/reference.fip"
	mv -- "$$stage/bl31.bin" "$@"

$(BUILD)/bpi-r3-sd.fip: Makefile $(BUILD)/u-boot.bin $(BUILD)/fiptool $(BUILD)/bl31.bin | sources
	@stage=$$(mktemp -d "$(BUILD)/.firmware.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	"$(BUILD)/fiptool" create --soc-fw "$(BUILD)/bl31.bin" --nt-fw "$(BUILD)/u-boot.bin" "$$stage/bpi-r3-sd.fip"
	test "$$(stat -c %s "$$stage/bpi-r3-sd.fip")" -le 4194304
	"$(BUILD)/fiptool" info "$$stage/bpi-r3-sd.fip"
	mv -- "$$stage/bpi-r3-sd.fip" "$@"

include boards/bpi-r3/compact.mk
