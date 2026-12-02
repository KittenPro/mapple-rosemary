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
| real solo image | MT6785 loader + 16,128,808-byte `xnup.bin` (with the spaced-style ADT nodes); sections end at 23,580,672; 43,528,192-byte stock tail kept; footer and vbmeta byte-identical |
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

- `ci/patch-loader.py` adds the rosemary DRAM window the BRIEF's live tree leaves
  (0xffe00000 + 0xbe200000, ending at 0x1be000000) and the display map (LK framebuffer
  0x7bd20000, pitch 4352, 1080x2400, OVL0 0x14008000, mutex 0x14016020).
- The loader still defines `SOC_IS_MT6781` for MT6785, so the generic MediaTek UFS, pstore,
  park and core paths are compiled. Touch is off (`XNU_TOUCH_ILI=0`).
- The touch controller (Goodix GT9886-family) and the MT6359 key path are not ported; the
  menu is skipped in solo mode (`MENU_DEFAULT_XNU=1`).

## Blockers, in order

1. **XNU starts, then panics.** The loader reaches `Jumping to XNU` on the phone; the red
   screen that follows is XNU's panic screen, not a loader fault. Its text is not readable
   (the kernel's early console writes a small, sheared font). The likely panic is the missing
   root filesystem, as on HakiOS's first rosemary boot, but that has not been confirmed. The
   next run needs a readable panic: a loader return channel or a larger/cleaner console.
2. **`xnusys` holds HakiOS's APFS root, not an Open Mapple one.** The partition exists
   (BRIEF) and its first block is `NXSB` (APFS). Open Mapple's common tree has the staged
   Apple OSS HFS, not APFS, so `mp_ufsroot=xnusys` cannot mount it; the red panic is the
   expected root failure, not proof of a kernel fault. The spaced-style root is a case-
   sensitive HFS+ image built by `tools/mkiosroot-macos.sh` from the user's IPSW; it needs
   macOS and sudo, and it will replace HakiOS's root in `xnusys`.
3. **The ADT is only partly ported.** `adt.py` now has the spaced-style keypad, EINT,
   PWRAP/PMIC/keys, GPIO and I2C3/I2C5 nodes. The Goodix touch, Mali-G76 GPU, CONNSYS WLAN
   and the audio codec (MT6359 vs the common MT6358/MT6366 code) are still missing or
   untested.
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

1. Make the panic readable: the loader's return channel (`osfmk/arm64/loader_return.c` in
   HakiOS's working tree) or a larger, non-sheared kernel console. One boot with the string
   decides whether the kernel is healthy and only missing its root.
2. Build the Open Mapple HFS+ root image from the user's IPSW on macOS
   (`sudo tools/mkiosroot-macos.sh IPSW system.img 16g rosemary out/root`) and write it to
   `xnusys`, then boot with `mp_ufsroot=xnusys`. This replaces HakiOS's APFS root; keep a
   dump of the partition first if it is still wanted.
3. Port the Goodix touch probe, the Mali-G76 GPU (the common driver targets the G57) and the
   MT6359 audio path; add each node to `adt.py` only when its driver exists.
4. Keep `backup/boot_b_stock.img` as the way back: every test flashes **`boot_b` only** and
   restores it before reading pstore or booting Android.
5. Compare each remaining difference with `device/realme/spaced`: the compatible strings,
   the I2C/GPIO pins and the boot-arg set should be the same shape, with rosemary's
   addresses only where the BRIEF says they differ.
