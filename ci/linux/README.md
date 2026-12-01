# Building XNU on Linux

`kernel.sh` builds Open Mapple's kernel without macOS, Xcode, a KDK or
`darwin-xnu-build`. It is the same idea as HakiOS's `xnu-deps` harness: stock
clang targets `arm64-apple-ios16.5`, the theos cctools `ld64` links the Mach-O,
and small patches make the source build with a non-Apple clang.

## What it needs

Set `XNU_DEPS` to a prepared harness directory containing:

| path | what |
| --- | --- |
| `host/bin/xnu-clang` | the clang wrapper that adds `-target arm64-apple-ios16.5` and `--ld-path=host/bin/ld64` |
| `host/bin/ld64` | the theos cctools linker (`toolchain/linux/iphone/bin/ld`) |
| `host/bin/mig`, `migcom`, `iig` | the host tools the XNU build calls |
| `hostinc/` | the Linux compatibility headers (`hostcompat.h`, `xnu_clang_compat.h`) |
| `sdk/iPhoneOS16.5.xnu.sdk/` | the staged iPhoneOS 16.5 SDK and `usr/local/lib/kernel` |
| a `TargetConditionals.h` | found under the SDK or a MacOSX framework in the same tree |

HakiOS's `xnu-deps/setup.sh` creates exactly this layout; the theos toolchain is
downloaded by the theos installer and the SDK by `theos/sdks`. Nothing of it is
kept in this repository.

## Run

```sh
ci/assemble.sh
XNU_DEPS=~/hakios-xnu-kernel/xnu-deps ci/linux/kernel.sh mt6785
```

The output is `out/ci/kernel-mt6785` and the log `out/ci/kernel-mt6785.log`.
`mt6781` is also supported and is the closer-to-upstream reference.

## What the patch does

`harness.patch` changes only build-system and compiler-compatibility lines:

- absolute macOS tool paths → `PATH`;
- `sysctl`/`meminfo`, `/bin/pwd`, `cp -R` style portability;
- `-lpthread_kext` from the harness instead of Apple's `libcc_kext`;
- `XNU_NO_TYPE_BUILTINS`, the `arm64_isa_compatibility.h` vector syntax, and one
  `UIO_STACKBUF` cast;
- `-DCONFIG_UBSAN_MINIMAL=1` for the stock tree's missing `OPTIONS` header.

`generic_arm64_support.c` supplies `__cxa_atexit` and the two LLVM profile
hooks that Apple's compiler-rt normally provides. It is copied separately so a
macOS build never defines them twice.

`ci/patch-kernel.py` supplies the MT6785 machine config and the two Makefile
conditions (`bsd/conf`, `libkern/conf`) that upstream spells `MT6781` by name.

## Limits

- The MT6785 drivers are stubs; see `device/xiaomi/rosemary/docs/STATUS.md`.
- The kernel has not been booted on the phone.
- The versions differ slightly: the harness is built for `xnu-8796.121.2`
  (iOS 16.5) and Open Mapple's common tree is `xnu-8796.141.3`, but the SDK
  headers the kernel compiles against are the same generation.
