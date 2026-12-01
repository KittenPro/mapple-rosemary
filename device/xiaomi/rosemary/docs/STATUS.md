# rosemary port status

What is built, what blocks the next build, and the order of the remaining work. The hardware
facts and their `file:line` references are in `BRIEF.md`; the driver match map is in `report.md`.

## Built and checked on the Linux host

| item | result |
| --- | --- |
| `ci/assemble.sh` | clones upstream, applies the overlay, the loader/kernel/mka patches |
| `ci/build.sh` | `mtkloader-mt6781.bin` and `mtkloader-mt6785.bin` (32,664 B each), `shim.Image` (139,264 B), static `mapple-install` |
| `ci/linux/kernel.sh mt6781` | `kernel-mt6781`, 16,074,200 B, Mach-O arm64 |
| `ci/linux/kernel.sh mt6785` | `kernel-mt6785`, 15,975,232 B, Mach-O arm64 |
| real solo image | MT6785 loader + 16,126,136-byte `xnup.bin`; sections end at 23,580,672; 43,528,192-byte stock tail kept; footer and vbmeta byte-identical |
| 15 MiB synthetic solo | sections end at 33,443,840; tail and vbmeta byte-identical |
| 16 KiB synthetic solo | sections end at 35,831,808 (282,624 bytes of headroom) |
| non-solo 1 MiB / 15 MiB | refused: the image would cross 0x2271000 |

The kernel builds are real XNU builds on Linux. They use the HakiOS-style `xnu-deps`
directory (host clang wrapper, theos cctools `ld64`, `iig`/`mig` stubs, iPhoneOS 16.5 SDK)
and `ci/linux/harness.patch`; no Xcode or KDK is involved.

## What the MT6785 kernel is

- `kernel/mediatek/mt6785/config/MASTER.arm64.mt6785`: the MT6781 machine config with
  `config_mt6785` in `KERNEL_BASE`, jetsam/freeze and the minimal UBSAN runtime.
- `kernel/mediatek/mt6785/osfmk/arm64/mt6785_stubs.c`: cpufreq, AFE, SCP, camera, GPU
  probe. They return "not started" and write no register. This is enough to link and boot
  to UART/UFS/display; it is not an MT6785 driver set.
- `MACHINE_FLAGS_ARM64_MT6785` defines both `ARM64_BOARD_CONFIG_MT6785` and
  `ARM64_BOARD_CONFIG_MT6781`: the common tree uses the latter as its generic MediaTek flag
  in 65 files. A real board table is future work.

## What the MT6785 loader is

- `ci/patch-loader.py` adds the rosemary DRAM window (0xc1000000 + 0xfcf00000, 7 GB) and the
  display map (LK framebuffer 0x7bd20000, pitch 4352, 1080x2400, OVL0 0x14008000, mutex
  0x14016020).
- The loader still defines `SOC_IS_MT6781` for MT6785, so the generic MediaTek UFS, pstore,
  park and core paths are compiled. Touch is off (`XNU_TOUCH_ILI=0`).
- The touch controller (Goodix GT9886-family) and the MT6359 key path are not ported; the
  menu is skipped in solo mode (`MENU_DEFAULT_XNU=1`).

## Blockers, in order

1. **No boot on hardware yet.** The MT6785 kernel is stubs; the loader's UFS/pstore and the
   ADT's device nodes are unverified. Boot with `debug=0x8 serial=3` and a return timer
   before enabling storage, display or input.
2. **No `xnusys` partition.** `cmdline ... mp_ufsroot=xnusys` needs the 4 KiB-sector GPT carve
   described in `../rosemary/docs/rosemary-bringup.md`. Do not use `single_cmdline`'s
   `mp_ufsroot=userdata` unless wiping Android's data is intended.
3. **The ADT has no device nodes.** `device/xiaomi/rosemary/adt.py`'s `devices()` is empty:
   no keypad, PMIC or touch. `--ufs --audio --torch` add only the generic nodes.
4. **Unverified device data.** Touch (BRIEF says Goodix GT9885; HakiOS's loader says
   GT9886-family; the MT6781 loader's path is ILI7807S), PMIC (MT6359 vs the common MT6358
   code), framebuffer layer and the exact DRAM carve need a boot log from this phone.
5. **CI is host-only.** The old `macos-15` kernel job could never pass: `mka` needs Xcode
   15.4 + KDK 13.5. The workflow now builds the loader, shim and installer on Ubuntu; the
   kernel is built by `ci/linux/kernel.sh` with a local `xnu-deps`.

## Device.conf decisions

- `gpu none`: the common Metal driver is for the Mali-G57, rosemary has a Mali-G76 MC4.
- `chain solo`: `ci/patch-mka.py` turns this into `--no-android`.
- `payload_max 0x1000000`: 16 MiB is the conservative solo payload ceiling; the real check is
  the gzipped image against 0x2271000, which `mapple-install chain` performs. The real
  MT6785 payload is 16,126,136 bytes, under the ceiling.
- `loader -DXNU_SHIM=1 -DMENU_DEFAULT_XNU=1`: a solo image has no Android kernel, so the
  loader must not wait for a pmsg flag or a keypress.
- `mt6785.py`'s qcom compatibles are load-bearing until an MT6785 kernel config table exists.

## Next

1. Flash **`boot_b` only** with `out/ci`-built `solo-rosemary.img` after a chain run reports
   the kept tail and the sections end before 0x2271000. Keep `backup/boot_b_stock.img`.
2. Read the loader banner and the first XNU lines. If the loader hangs, the MT6781 UFS/pstore
   paths are the first suspect; if XNU starts and panics, the ADT/RAM/CPU match is the first.
3. Port the Goodix touch probe and MT6359 key path; then the real cpufreq/AFE/SCP/camera
   drivers, one at a time, each with a boot log.
4. Carve `xnusys` and boot with `emmc_root=1` (the HakiOS kernel reached that panic).
5. Add real device nodes to `adt.py` as each driver is ported.
