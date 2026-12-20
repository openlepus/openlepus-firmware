# OpenLepus U-Boot

Build the BPI-R3 SD firmware for the OpenLepus QEMU standalone Rescue target.
The firmware exports a versioned Ethernet frame interface. The separately
built OpenLepus application owns lwIP, IP addresses, TCP and HTTP.

## Build

Use an x86-64 Linux build host with GNU Make, a U-Boot-capable host compiler,
an AArch64 GNU cross-toolchain, flex, bison, device tree compiler, patch and the
TF-A `fiptool`. The build pins the inputs:

- [OpenWrt v25.12.6](https://github.com/openwrt/openwrt/tree/v25.12.6), including
  its full `package/boot/uboot-mediatek/patches` directory.
- [U-Boot 2025.10 source archive](https://sources.openwrt.org/u-boot-2025.10.tar.bz2).
- [OpenWrt 25.12.6 BPI-R3 SD image](https://downloads.openwrt.org/releases/25.12.6/targets/mediatek/filogic/openwrt-25.12.6-mediatek-filogic-bananapi_bpi-r3-sdcard.img.gz).
- [OpenWrt-pinned TF-A sources](https://github.com/mtk-openwrt/arm-trusted-firmware/tree/78a0dfd927bb00ce973a1f8eb4079df0f755887a)
  for building `fiptool` with `make -C tools/fiptool`.

Supply absolute paths. Use a fresh `BUILD` directory for each build.

```sh
make -j8 OPENWRT=/path/to/openwrt UBOOT_ARCHIVE=/path/to/u-boot-2025.10.tar.bz2 \
  REFERENCE_SD=/path/to/openwrt-25.12.6-mediatek-filogic-bananapi_bpi-r3-sdcard.img.gz \
  FIPTOOL=/path/to/arm-trusted-firmware/tools/fiptool/fiptool
```

The resulting `build/bpi-r3-sd.fip` contains the reference SD BL31 and
the custom U-Boot. Pair it with the original SD BL2 on a disposable OpenLepus
QEMU card. The supported lab wires only the designated simulated LAN port.
Physical switch isolation and physical boot are outside this target.

After loading the application, run `rescueapi` followed by
`go <entry> ${rescue_api_addr}`. The application owns all passed buffers. Receive
returns a frame length, zero when the ring is empty, and a negative error on
failure. Transmit returns zero when the driver has accepted the frame and
copied it into its ring. The driver is closed when Rescue returns. The console
can request an exit with Ctrl-C.

The firmware adapter uses GPL-2.0-or-later. The independently defined
`rescue_abi.h` uses BSD-2-Clause for exchange between the two source trees.
U-Boot source and OpenWrt patches retain their upstream license terms.
