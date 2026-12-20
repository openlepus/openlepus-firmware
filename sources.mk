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
