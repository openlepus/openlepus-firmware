# BPI-R3 SD boot stages

The SD profile follows OpenWrt 25.12.6. Its [TF-A package](https://github.com/openwrt/openwrt/blob/v25.12.6/package/boot/arm-trusted-firmware-mediatek/Makefile) inherits the [BSD-3-Clause declaration](https://github.com/openwrt/openwrt/blob/v25.12.6/include/trusted-firmware-a.mk#L22-L23). OpenLepus adopts that package-level determination for the [pinned MediaTek tree](https://github.com/mtk-openwrt/arm-trusted-firmware/blob/78a0dfd927bb00ce973a1f8eb4079df0f755887a/docs/license.rst). The upstream text also identifies components with separate terms.

The [input checksums](objects.sha256) identify the precompiled files. They are taken from the upstream archive. Their implementations are not rebuilt here.

| Object | Compact BL2 | Stock BL31 inside FIP |
| --- | --- | --- |
| dram.o | yes | no |
| plat_efuse.o | yes | yes |
| efuse_cmd.o | yes | yes |
| mtk_plat_key.o | yes | no |

No separate object-specific license statement was identified. Revisit the determination if [upstream clarifies the terms](https://github.com/mtk-openwrt/arm-trusted-firmware/issues/24). The archive also contains other SoCs and host tools. Do not infer that all its contents are needed or covered by this board review.

The patches retain BSD-3-Clause on the MMC driver (Copyright (c) 2018-2022, ARM Limited and Contributors) and MediaTek SD controller (Copyright (c) 2019, MediaTek Inc.). Retain the applicable copyright notices, terms and disclaimers. Do not use upstream names to endorse derived products.

U-Boot in the FIP remains subject to GPL-2.0 and its upstream component licenses. Keep the exact corresponding source, OpenWrt configuration and patches, build recipes and notices with the distribution review. The generated license copies are inputs to that review. A successful build does not by itself supply the corresponding source or authorize publication.
