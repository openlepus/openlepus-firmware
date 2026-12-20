# OpenLepus U-Boot

This repository adds a versioned interface for standalone applications
started with U-Boot's `go` command. [OpenLepus](https://github.com/openlepus/openlepus)
Web Rescue is the first consumer.

## Why this patch exists

U-Boot already drives the Ethernet hardware. Its stock standalone API does
not give applications raw Ethernet send and receive callbacks. This patch
publishes a compact callback table for raw Ethernet, timing and console
access. The standalone application owns its network stack and application
protocols. OpenLepus uses its own lwIP and MoonBit Web Rescue.

The ABI can serve other applications and boards. The published FIP uses the
MT7986 BPI-R3 SD configuration and its reference BL31. Reusing the binary on
another board requires compatibility with those boot stages, the SD layout
and the Ethernet device configuration. **BPI-R3 in QEMU is the tested target.**
Build for the appropriate board profile when these requirements differ.

## Get or build the firmware

Download `bpi-r3-sd.fip` from
[GitHub Releases](https://github.com/openlepus/openlepus-uboot/releases).
The tag identifies the adapter and the Makefile pins the upstream sources.
OpenLepus pins
the release and checksum for its [standalone QEMU test](https://github.com/openlepus/openlepus/blob/main/docs/testing.md#verify-standalone-u-boot-rescue-in-qemu).

On Ubuntu 24.04, install the build tools once:

```sh
sudo apt-get install \
  build-essential git curl patch xz-utils bzip2 \
  gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  bison flex bc device-tree-compiler \
  libssl-dev libgnutls28-dev pkg-config
```

Build from the repository root:

```sh
make -j"$(nproc)"
```

Make downloads and checksums the pinned OpenWrt 25.12.6, U-Boot 2025.10 and
TF-A inputs, then writes `build/bpi-r3-sd.fip`. Downloaded inputs remain in
`build/cache` and are verified on every run. Run `make sources` to prepare
the cache without compiling. A subsequent build reuses the existing FIP
when its inputs and toolchain match. GitHub Actions restores the download
cache using the pinned source list. Pair the FIP with the original SD
BL2. Use a disposable QEMU card for evaluation. Manual GitHub Actions runs
build the same package as a workflow artifact. Pushing a tag such as
`openlepus-uboot-20261220-r1` triggers GitHub Actions to publish the FIP.
Tags use `openlepus-uboot-YYYYMMDD-rN`, where `N` is the revision for that date.

## Standalone ABI

After loading the application into RAM, run these commands in U-Boot.
Replace `<entry>` with the application's entry address.

```text
standaloneapi
go <entry> ${standalone_api_addr}
```

The application owns the buffers it passes.
Receive returns a frame length, zero when the ring is empty, or a negative
error. Transmit returns zero after the driver has copied the frame into its
ring. The application closes the network device before returning to U-Boot.

The firmware adapter uses GPL-2.0-or-later. The shared `standalone_abi.h`
uses BSD-2-Clause. U-Boot, OpenWrt and TF-A retain their upstream licenses.
