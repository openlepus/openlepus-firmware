# SPDX-License-Identifier: GPL-2.0-or-later
SD_BOARD := $(abspath boards/bpi-r3)
SD_OUT := $(abspath $(BUILD)/compact)

.PHONY: compact compact-sources verify-compact
compact-sources: $(addprefix $(CACHE)/,$(SD_INPUTS))
	@printf '%s\n' $(foreach a,$(SD_INPUTS),'$(sha-$(a))  $(CACHE)/$(a)') | sha256sum -c

# Recreate both build trees. Keep BL2 addressing and U-Boot bus timing patches separate.
compact: compact-sources
	@export LC_ALL=C TZ=UTC SOURCE_DATE_EPOCH=1792273538
	cache="$(abspath $(CACHE))"
	board="$(SD_BOARD)"
	mkdir -p "$(BUILD)"
	stage=$$(mktemp -d "$(abspath $(BUILD))/.compact.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	cd "$$stage"
	mkdir -p toolchain/usr/{include,lib} compiler uboot stock compact openwrt out
	tar -xf "$$cache/$(SD_SDK)" --strip-components=1 -C toolchain
	tar -xf "$$cache/$(SD_ARCHIVE)" --strip-components=1 -C openwrt
	tar -xf "$$cache/$(UBOOT_ARCHIVE)" --strip-components=1 -C uboot
	tar -xf "$$cache/$(TFA_ARCHIVE)" --strip-components=1 -C stock \
	    --exclude='*/plat/mediatek/'{mt7622,mt7629,mt7981,mt7987,mt7988}'/drivers/*/release/*.o' \
	    --exclude='*/tools/dev/single_img_wrapper/bin/yq_linux_amd64' \
	    --exclude='*/tools/mediatek/bromimage/bromimage-linux-*'
	(cd stock && sha256sum -c "$$board/objects.sha256")
	for pkg in uboot-mediatek arm-trusted-firmware-mediatek; do
	    dir=uboot
	    if [[ "$$pkg" == arm-* ]]; then dir=stock; fi
	    for p in openwrt/package/boot/"$$pkg"/patches/*.patch; do
	        patch -s --batch --forward -p1 -d "$$dir" < "$$p"
	    done
	done
	patch -s --batch --forward --fuzz=0 -p1 -d uboot < "$$board/sd-clock.patch"
	cp -a stock/. compact/
	for p in order cmd; do
	    patch -s --batch --forward --fuzz=0 -p1 -d compact < "$$board/$$p.patch"
	done
	export STAGING_DIR="$$stage/toolchain"
	tc="$$STAGING_DIR/toolchain-aarch64_cortex-a53_gcc-14.3.0_musl/bin"
	# The SDK wrapper changes the compiler name embedded in the binary.
	ln -s "$$tc/aarch64-openwrt-linux-musl-gcc.bin" compiler/aarch64-openwrt-linux-musl-gcc
	export PATH="$$stage/compiler:$$tc:$$PATH"
	export CROSS_COMPILE=aarch64-openwrt-linux-musl-
	$(MAKE) -C uboot mt7986a_bpi-r3-sd_config
	sed -i 's/CONFIG_TOOLS_LIBCRYPTO=y/# CONFIG_TOOLS_LIBCRYPTO is not set/' uboot/.config
	$(MAKE) -C uboot LOCALVERSION=-OpenWrt-r33311-981c978eff HOSTCFLAGS="-O2 -std=gnu11" u-boot.bin
	for tree in stock compact; do
	    label='OpenWrt v2025.07.11~78a0dfd9-1'
	    if [[ "$$tree" == compact ]]; then label='OpenLepus both'; fi
	    $(MAKE) -C "$$tree" PLAT=mt7986 BOOT_DEVICE=sdmmc USE_MKIMAGE=1 \
	        MKIMAGE="$$stage/uboot/tools/mkimage" DRAM_USE_DDR4=1 BOARD_BGA=1 \
	        HAVE_DRAM_OBJ_FILE=yes BUILD_STRING="$$label (mt7986-sdmmc-ddr4)" all
	done
	$(MAKE) -C stock/tools/fiptool
	stock/tools/fiptool/fiptool create --soc-fw stock/build/mt7986/release/bl31.bin \
	    --nt-fw uboot/u-boot.bin out/u-boot.fip
	cp compact/build/mt7986/release/bl2.img out/
	(cd out && sha256sum -c "$$board/firmware.sha256")
	mkdir -p "$(SD_OUT)"
	mkdir -p "$(SD_OUT)/licenses"
	cp "$$board/NOTICE.md" "$$board/objects.sha256" stock/docs/license.rst "$(SD_OUT)/licenses/"
	cp -r uboot/Licenses/. "$(SD_OUT)/licenses/"
	cp uboot/.config "$(SD_OUT)/uboot.config"
	cp "$$board/firmware.sha256" "$(SD_OUT)/"
	cp uboot/tools/mkimage "$(SD_OUT)/"
	mv out/bl2.img out/u-boot.fip "$(SD_OUT)/"

verify-compact:
	@cd "$(SD_OUT)"
	sha256sum -c "$(SD_BOARD)/firmware.sha256"

# Stage private review files only. Never copy an existing output directory.
.PHONY: compact-bundle
compact-bundle:
	@export LC_ALL=C TZ=UTC
	mkdir -p "$(BUILD)"
	stage=$$(mktemp -d "$(abspath $(BUILD))/.bundle.XXXXXXXX")
	trap 'rm -rf -- "$$stage"' EXIT
	$(MAKE) compact BUILD="$$stage/build" CACHE="$(abspath $(CACHE))"
	mkdir -p "$$stage"/{bpi-r3-sd,bpi-r3-source/{boards/bpi-r3,build/cache},review}
	cp "$$stage/build/compact"/{bl2.img,u-boot.fip,firmware.sha256} "$$stage/bpi-r3-sd/"
	cp -r "$$stage/build/compact/licenses" "$$stage/bpi-r3-sd/"
	cp LICENSE README.md Makefile sources.mk "$$stage/bpi-r3-source/"
	cp boards/bpi-r3/{compact.mk,cmd.patch,order.patch,sd-clock.patch,NOTICE.md,objects.sha256,firmware.sha256} "$$stage/bpi-r3-source/boards/bpi-r3/"
	cp "$$stage/build/compact/uboot.config" "$$stage/bpi-r3-source/"
	cp "$(CACHE)/$(UBOOT_ARCHIVE)" "$$stage/bpi-r3-source/build/cache/"
	mkdir -p "$$stage/bpi-r3-source/openwrt"
	tar -xf "$(CACHE)/$(SD_ARCHIVE)" --strip-components=1 -C "$$stage/bpi-r3-source/openwrt" \
	    openwrt-$(SD_COMMIT)/package/boot/{uboot-mediatek,arm-trusted-firmware-mediatek}/patches
	cd "$$stage"
	(cd bpi-r3-sd && sha256sum -c firmware.sha256)
	for tree in bpi-r3-sd bpi-r3-source; do
	    tar --sort=name --mtime=@1792273538 --owner=0 --group=0 --numeric-owner \
	        --mode=u+rwX,go+rX,go-w -cf - "$$tree" | gzip -n > "review/$$tree.tar.gz"
	done
	cd review
	sha256sum bpi-r3-{sd,source}.tar.gz > SHA256SUMS
	mkdir -p "$(abspath $(BUILD))/review"
	mv bpi-r3-{sd,source}.tar.gz SHA256SUMS "$(abspath $(BUILD))/review/"
