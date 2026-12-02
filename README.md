# mapple-rosemary

Open Mapple for the Redmi Note 10S (rosemary, MediaTek Helio G95 / MT6785).

## What works today

- `ci/assemble.sh` lays an Open Mapple tree over the upstream repositories and applies the
  rosemary overlay: the device repository, the MT6785 kernel layer, the installer, the SoC
  addresses and four small source patches.
- `ci/build.sh` builds both loaders (`mtkloader-mt6781.bin`, `mtkloader-mt6785.bin`), the
  shim and a static `mapple-install` on Linux.
- `ci/linux/kernel.sh` builds **XNU itself on Linux**, without Xcode, a KDK or
  `darwin-xnu-build`, for both `MT6781` and `MT6785`. It uses a prepared HakiOS-style
  `xnu-deps` directory (host clang wrapper, theos cctools, `iig`/`mig` stubs and the
  iPhoneOS 16.5 SDK). See `ci/linux/README.md`.
- `mapple-install chain ... --no-android` makes a **solo** boot image: the MT6785 loader and
  a real 16,128,808-byte `xnup.bin` (MT6785 kernel + spaced-style ADT + shim), no Android
  kernel, with the stock ramdisk/DTB and the stock AVB tail. The sections end at 23,580,672;
  the embedded vbmeta at 0x2271000 and the AVB footer stay byte-identical.
- On the phone the loader reaches `Jumping to XNU`; the red screen after it is XNU's panic,
  not a loader fault. `xnusys` currently holds HakiOS's APFS root (`NXSB`), while Open Mapple
  uses the staged Apple OSS HFS+ filesystem; the panic is the expected root failure. The
  Open Mapple root is a case-sensitive HFS+ image built on macOS from the user's IPSW.

## What does not work yet

- The MT6785 kernel's cpufreq, audio AFE, SCP, camera and GPU entry points are **stubs**:
  they answer every common-tree call without touching hardware. UFS, display, GIC and UART
  are the common MediaTek code. A kernel builds and links, but it has not been booted on the
  phone.
- The MT6785 loader branch changes the DRAM window (0xc1000000 + 0xfcf00000) and the display
  map (LK framebuffer 0x7bd20000, OVL0 0x14008000, mutex 0x14016020). UFS, pstore and the
  parked-core path still use the MT6781 code; the touch controller (Goodix) and MT6359 key
  path are not ported.
- `device/xiaomi/rosemary/adt.py` still has an empty `devices()`: no keypad, PMIC or touch
  nodes. The RAM and framebuffer values are the ones HakiOS's loader used, not values read
  back from this phone under Open Mapple.
- `xnusys` exists but holds HakiOS's APFS root. Open Mapple's root is a case-sensitive HFS+
  image built on macOS from the user's IPSW; `.github/workflows/rootimage.yml` is the manual
  build for it. Nothing writes that image to the phone automatically.
- Upstream `mka` still wants Xcode 15.4 and KDK 13.5; the macOS kernel job has been replaced
  by a Linux host job. The kernel is built locally with `ci/linux/kernel.sh`.

## The kernel on Linux

Upstream `mka` stops at its Xcode 15.4 check before any step. `ci/linux/kernel.sh` is a
separate, reproducible path:

```
ci/assemble.sh
XNU_DEPS=~/hakios-xnu-kernel/xnu-deps ci/linux/kernel.sh mt6785
```

It copies `kernel/mediatek/common`, overlays `kernel/mediatek/mt6785`, applies
`ci/linux/harness.patch` (the non-Apple-clang fixes), adds the three compiler-rt/C++ stubs,
and runs the XNU make with `MACHINE_CONFIGS=MT6785`. The result is
`out/ci/kernel-mt6785`, a Mach-O arm64 `mach.development.mt6785` (15,975,232 bytes).

The MT6785 machine config is `kernel/mediatek/mt6785/config/MASTER.arm64.mt6785`, with its
flags and the `SUPPORTED_ARM64_MACHINE_CONFIGS` entry added by `ci/patch-kernel.py`. It keeps
`ARM64_BOARD_CONFIG_MT6781` as the common tree's "MediaTek board" flag; a real MT6785 board
definition is future work.

## Layout

| path | what |
| --- | --- |
| `ci/assemble.sh` | clone upstream and apply the rosemary overlay and the patches |
| `ci/build.sh` | Linux build of both loaders, the shim and `mapple-install` |
| `ci/linux/kernel.sh` | Linux XNU build for MT6781/MT6785 |
| `ci/linux/harness.patch` | the stock-clang and no-Apple-runtime fixes |
| `ci/patch-loader.py` | MT6785 DRAM window and display map in `mtkloader` |
| `ci/patch-kernel.py` | the MT6785 machine config, `files.arm64` options and stubs |
| `ci/patch-mka.py` | `device.conf`'s `chain solo` → `mapple-install chain --no-android` |
| `device/xiaomi/rosemary/` | the phone's configuration and ADT inputs |
| `kernel/mediatek/mt6785/` | the MT6785 kernel layer: machine config and stubs |
| `build/mapple/installer/` | `mapple-install`, including the AVB-tail-preserving solo `chain` |
| `build/mapple/tools/soc/mt6785.py` | MT6785 addresses for `mkadt.py` |

Nothing of Apple's, nothing of Xiaomi's firmware and no phone image is kept here. See
`NOTICE` for the licences.
