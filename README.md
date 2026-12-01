# mapple-rosemary

Open Mapple for the Redmi Note 10S (rosemary, MediaTek Helio G95 / MT6785).

## What works today

- `ci/assemble.sh` lays an Open Mapple tree over the upstream repositories.
- `ci/build.sh` builds the loader, the shim and `mapple-install` on Linux. The loader it
  builds is **the MT6781 loader**, named `mtkloader-mt6781.bin`: the MT6785 paths do not
  exist yet and `mtkloader.c` refuses `SOC_MT6785` rather than produce a wrong binary.
- `mapple-install chain ... --no-android` makes a **solo** boot image: the loader and the
  XNU payload, no Android kernel and no Android ramdisk, with the stock DTB and the stock
  AVB tail. A 15 MiB synthetic payload fits with room to spare (33,443,840 bytes of
  sections before the embedded vbmeta at 0x2271000); the tail and vbmeta stay byte-identical.

## What does not work yet

- The kernel has no MT6785 machine target. `MACHINE_CONFIG=MT6781` with `SOC=mt6785`
  overlays the empty `kernel/mediatek/mt6785` layer and cannot link the MT6781-only
  sources in `osfmk/conf/files.arm64`.
- GitHub's `macos-15` runner has no Xcode 15.4 and no KDK 13.5, which upstream `mka`
  requires. The kernel job is therefore not green, and a hosted runner cannot make it
  green without Apple Developer assets.
- The device's touch controller, PMIC, RAM window and framebuffer are not verified under
  Open Mapple. `device.conf` says `gpu none` because the common Metal driver targets the
  Mali-G57, not rosemary's Mali-G76 MC4.

## The Linux and macOS split

Linux builds everything that does not need Xcode: the loader, the shim, the installer and,
with a ported harness, XNU itself. Upstream `mka` stops at its Xcode 15.4 check before any
step, so this repository does not pretend that `ci/build.sh` is `mka`.

The kernel path to choose is either a self-hosted macOS machine with Xcode 15.4 and
KDK 13.5, or porting HakiOS's Linux XNU harness (`xnu-deps`: `iig` stubs and the
iPhoneOS16.5 SDK) into Open Mapple. The second keeps the build on Linux and removes the
Apple Developer dependency.

## Layout

| path | what |
| --- | --- |
| `ci/assemble.sh` | clone upstream and apply the rosemary overlay and the two small patches |
| `ci/build.sh` | Linux build of the MT6781 loader (smoke), shim and installer |
| `ci/patch-loader.py` | the `SOC_MT6785` guard in `mtkloader.c` |
| `ci/patch-mka.py` | `device.conf`'s `chain solo` → `mapple-install chain --no-android` |
| `device/xiaomi/rosemary/` | the phone's configuration and ADT inputs |
| `kernel/mediatek/mt6785/` | the MT6785 kernel layer (skeleton) |
| `build/mapple/installer/` | `mapple-install`, including the AVB-tail-preserving solo `chain` |
| `build/mapple/tools/soc/mt6785.py` | MT6785 addresses for `mkadt.py` |

Nothing of Apple's, nothing of Xiaomi's firmware and no phone image is kept here. See
`NOTICE` for the licences.
