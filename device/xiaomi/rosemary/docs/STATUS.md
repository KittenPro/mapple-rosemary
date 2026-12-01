# rosemary port status

What is built, what blocks the next build, and the order of the remaining work. The hardware
facts and their `file:line` references are in `BRIEF.md`; the driver match map is in `report.md`.

## Built and checked on the Linux host

| item | result |
| --- | --- |
| `ci/assemble.sh` | clones the upstream trees and applies the overlay + two patches |
| `ci/build.sh` | `mtkloader-mt6781.bin` (32,664 B), `shim.Image` (139,264 B), static `mapple-install` |
| solo chain, 15 MiB payload | sections end at 33,443,840; embedded vbmeta at 0x2271000 untouched; footer's vbmeta offset still 0x2271000; tail byte-identical |
| solo chain, 16 KiB payload | sections end at 35,831,808 (282,624 bytes of headroom) |
| non-solo chain, 1 MiB / 15 MiB payload | refused: the image would cross 0x2271000 |

The 15 MiB test used `mapple-install chain ... --no-android`. The installed image keeps the
stock ramdisk and DTB, drops Android's 18.4 MB kernel, and puts the payload at `res3`
(`CHAIN_OFFSET`) with `res2 = 0`. The loader must be built to choose XNU without Android
(`-DMENU_DEFAULT_XNU=1` when `XNU_SHIM=1`).

## Blockers, in order

1. **No MT6785 loader paths.** `mtkloader.c` is the realme 8i MT6781 loader. Its memory window
   is 2 GiB at 0xc0000000; rosemary's HakiOS loader used 0xc1000000 + 0xfcf00000. Its display
   map is the MT6781 one (LK framebuffer 0x771b0000, OVL0 0x14005000, mutex 0x14001000);
   rosemary's is 0x7bd20000, OVL0 0x14008000, mutex 0x14016000. Its touch path is ILI7807S;
   rosemary's is a Goodix part. `ci/patch-loader.py` now makes `SOC_MT6785` a hard error, so a
   Linux build cannot silently produce the wrong binary. The working reference is
   `/home/delta/hakios-rosemary/rosemary/mtkloader/`.
2. **No MT6785 kernel machine target.** `MakeInc.def` lists only MT6781; there is no
   `MASTER.arm64.mt6785`; `osfmk/conf/files.arm64` lists five MT6781-only sources. The common
   tree uses `ARM64_BOARD_CONFIG_MT6781` as its "MediaTek board" flag in 65 files, so a real
   MT6785 config needs either `defined(MT6781) || defined(MT6785)` throughout or an MT6785
   layer that provides MT6785 versions of the five sources.
3. **No macOS build path that exists today.** `mka` requires Xcode 15.4's `iig` and KDK 13.5;
   GitHub's `macos-15` has neither. Either self-host a Mac with both, or port HakiOS's Linux
   `xnu-deps` harness.
4. **No `xnusys` partition.** `cmdline ... mp_ufsroot=xnusys` needs the 4 KiB-sector GPT carve
   described in `../rosemary/docs/rosemary-bringup.md`. Do not use `single_cmdline`'s
   `mp_ufsroot=userdata` unless wiping Android's data is intended.
5. **Unverified device data.** Touch (BRIEF says Goodix GT9885, HakiOS's loader says
   GT9886-family, the MT6781 loader's path is ILI7807S), PMIC (MT6359 vs the common MT6358
   code), RAM window and framebuffer need a boot log from this phone.

## Device.conf decisions

- `gpu none`: the common Metal driver is for the Mali-G57, rosemary has a Mali-G76 MC4.
- `chain solo`: `ci/patch-mka.py` turns this into `--no-android`.
- `payload_max 0x1000000`: 16 MiB is the conservative solo payload ceiling; the real check is
  the gzipped image against 0x2271000, which `mapple-install chain` performs.
- `loader -DXNU_SHIM=1 -DMENU_DEFAULT_XNU=1`: a solo image has no Android kernel, so the
  loader must not wait for a pmsg flag or a keypress.
- `mt6785.py`'s qcom compatibles are load-bearing until an MT6785 kernel config table exists.

## Next

1. Port the loader: MT6785 memory window, display constants and layer scan, `xnusys` root,
   Goodix touch probe, MT6359 keys. Build it with `-DSOC_MT6785` and a guard that fails when
   any MT6781-only path is selected.
2. Choose the kernel route (self-hosted Mac vs Linux `xnu-deps`) and add
   `MASTER.arm64.mt6785` + `MACHINE_FLAGS_ARM64_MT6785`.
3. Start with a kernel without cpufreq/AFE/SCP/camera: those common drivers call the MT6781
   layer unconditionally, so an MT6785 layer needs either stubs or the MT6785 register work.
4. Boot with pstore and a return timer; confirm the loader banner, CPU count, GIC, UART and
   the first XNU lines before touching storage, display or input.
5. Carve `xnusys`; build a real solo payload; flash **`boot_b` only**, after `chain` reports
   the kept tail and the image ends before 0x2271000.
