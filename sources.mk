# SPDX-License-Identifier: GPL-2.0-or-later
OPENWRT_COMMIT := 64900e756efa667774214f9c6b17c113222e01f7
TFA_COMMIT := 78a0dfd927bb00ce973a1f8eb4079df0f755887a

OPENWRT_ARCHIVE := openwrt-$(OPENWRT_COMMIT).tar.gz
UBOOT_ARCHIVE := u-boot-2025.10.tar.bz2
TFA_ARCHIVE := tf-a-$(TFA_COMMIT).tar.gz
SD_IMAGE := openwrt-25.12.6-mediatek-filogic-bananapi_bpi-r3-sdcard.img.gz

url-$(OPENWRT_ARCHIVE) := https://codeload.github.com/openwrt/openwrt/tar.gz/$(OPENWRT_COMMIT)
url-$(UBOOT_ARCHIVE) := https://sources.openwrt.org/$(UBOOT_ARCHIVE)
url-$(TFA_ARCHIVE) := https://codeload.github.com/mtk-openwrt/arm-trusted-firmware/tar.gz/$(TFA_COMMIT)
url-$(SD_IMAGE) := https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/$(SD_IMAGE)

sha-$(OPENWRT_ARCHIVE) := c80b17d67a75b3a647d82187329bfdbf83b237f895d45b2beae3aad8a73f813a
sha-$(UBOOT_ARCHIVE) := b4f032848e56cc8f213ad59f9132c084dbbb632bc29176d024e58220e0efdf4a
sha-$(TFA_ARCHIVE) := 571786d512856ed58f61ab95c404b22685135a5795664f9a724117faa87a4b5d
sha-$(SD_IMAGE) := 47dd1a7d09a61accfdddfded1a7a2968b4fe008a77bdd08ee07fecafec6282cf

legacy-$(OPENWRT_ARCHIVE) := openwrt.tar.gz
legacy-$(TFA_ARCHIVE) := tf-a.tar.gz

ARCHIVES := $(OPENWRT_ARCHIVE) $(UBOOT_ARCHIVE) $(TFA_ARCHIVE) $(SD_IMAGE)

# The SD production profile follows the OpenWrt release tree.
SD_COMMIT := 981c978eff636fc7d81f0ed17b00e2a6317c949a
SD_ARCHIVE := openwrt-$(SD_COMMIT).tar.gz
SD_SDK := openwrt-toolchain-25.12.6-mediatek-filogic_gcc-14.3.0_musl.Linux-x86_64.tar.zst
url-$(SD_ARCHIVE) := https://codeload.github.com/openwrt/openwrt/tar.gz/$(SD_COMMIT)
url-$(SD_SDK) := https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/$(SD_SDK)
sha-$(SD_ARCHIVE) := b17aacd2ee31faf64c1d8d99bdb194ae1a4ff68e008ca4f6a504a9985b134174
sha-$(SD_SDK) := 1f97639d6bc9606d23552f7dd9830e8fb17d4ae478dc7e8dc9e1735cb981dd63
SD_INPUTS := $(SD_ARCHIVE) $(SD_SDK) $(TFA_ARCHIVE) $(UBOOT_ARCHIVE)
