# OpenLepus firmware

## BPI-R3 compact SD

Use this profile for the MT7986 DDR4 SD boot chain. It builds the SDSC-aware
BL2 and pairs the OpenWrt 25.12.6 BL31 with a board-specific U-Boot. The
standalone ABI and MMC debug options below belong to a separate emulator
profile. They are not part of the production FIP.

On Linux x86-64, install the build dependencies below plus zstd. The target
downloads a pinned OpenWrt cross toolchain and upstream archives. Verify
the [input versions](sources.mk), [SD checksums](boards/bpi-r3/firmware.sha256)
and [third-party notices](boards/bpi-r3/NOTICE.md) when changing inputs.

```sh
make -j4 compact
make verify-compact
```

Use `build/compact/bl2.img` and `build/compact/u-boot.fip` together. The
directory also contains checksums, license materials and the host mkimage
tool for FIT assembly. Keep host tools off the card. Neither command
writes media or publishes artifacts. Run verification before consuming an
existing build. A failed build can leave previous outputs in place.

The SD controller returns a 136-bit response across four registers. The
[response patch](boards/bpi-r3/order.patch) presents them in the order
expected by the MMC core. For standard-capacity SD cards the
[block size patch](boards/bpi-r3/cmd.patch) selects 512-byte transfers
after capacity detection so GPT and FIP reads use the correct unit.
Only the compact BL2 uses these changes.

### Known issues

On one new 32 GB TF card, U-Boot intermittently failed to read the
environment or FIT on cold boots and restarts. The `MMC(0)` messages
refer to the TF slot. A USB reader also reported CRC errors on one
insertion. The cause remains unconfirmed.

The [Compact SD clock patch](boards/bpi-r3/sd-clock.patch) keeps U-Boot
in four-bit SD default speed mode with a 25 MHz ceiling. This applies
before the first environment read and through FIT and root filesystem
loading. Linux negotiates its own transfer mode after boot. With this
change, the same card passed [seven unattended cold boots, a Web restart
and a factory reset](https://github.com/openlepus/openlepus/issues/328#issuecomment-8212200311).
If boot fails, power off before switching to a known-good spare.

### Review a compact firmware pair

Run `make -j4 compact-bundle` from a reviewed checkout. The target rebuilds
in a private temporary directory and stages three files under
`build/review/`. It does not tag, upload or publish them.

- `bpi-r3-sd.tar.gz` contains BL2, the matching FIP, component checksums
  and license materials. It is only the SD boot chain. Do not write this
  archive as a whole disk or substitute a standalone emulator FIP.
- `bpi-r3-source.tar.gz` contains the compact build recipes, U-Boot
  configuration, unmodified U-Boot source archive, Compact patches and
  both OpenWrt patch sets. The OpenWrt tree, MediaTek TF-A archive and compiler are
  fetched separately by the build. See the [object inventory](boards/bpi-r3/NOTICE.md).
- `SHA256SUMS` covers both archives. Check it against a trusted record
  for the same revision. Keep all three files together.

In a fresh directory containing only these files, verify the pair on
Linux x86-64 with the compact build prerequisites installed.

```sh
sha256sum -c SHA256SUMS
tar -xzf bpi-r3-sd.tar.gz
tar -xzf bpi-r3-source.tar.gz
(cd bpi-r3-sd && sha256sum -c firmware.sha256)
make -C bpi-r3-source -j4 compact
cmp bpi-r3-source/uboot.config bpi-r3-source/build/compact/uboot.config
cmp bpi-r3-sd/bl2.img bpi-r3-source/build/compact/bl2.img
cmp bpi-r3-sd/u-boot.fip bpi-r3-source/build/compact/u-boot.fip
```

## Standalone U-Boot profile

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
[GitHub Releases](https://github.com/openlepus/openlepus-firmware/releases).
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

## Diagnose an SD read failure

Build an opt-in diagnostic FIP with the pinned OpenWrt driver's MMC error
logging and manual speed-mode selection enabled:

```sh
make -j"$(nproc)" MMC_DEBUG=1 CACHE=build/cache
```

The diagnostic output is `build/mmc-debug/bpi-r3-sd.fip`. Normal builds and
tagged releases continue to use `build/bpi-r3-sd.fip` with this logging
disabled. The build fingerprint includes the option even when an explicit
`BUILD` directory is reused. Use separate build directories for concurrent
builds.

The driver reports the failed command, argument and return code, which can
distinguish a failed multi-block read from its following stop command.
This does not retry an operation, change the default boot mode or repair a
card. It can change failure-path timing. For a read-only comparison at an
interrupted U-Boot prompt, `mmc rescan 0` requests legacy mode and
`mmc rescan 2` requests SD High Speed. Check the actual result with
`mmc info` before comparing reads. A mode must also be enabled in the board
device tree. Without `CONFIG_MMC_SPEED_MODE_SET`, accepting the numeric
argument does not establish that the mode changed.

Pair the diagnostic FIP with the matching SD BL2 and evaluate it on a
disposable virtual card first. Physical use needs a board-specific,
recoverable spare TF card and an independent fallback. Preserve the original
onboard media and the known-good TF image. Do not replace release firmware
or infer a cold-boot fix from a successful software reset or RAM boot.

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
