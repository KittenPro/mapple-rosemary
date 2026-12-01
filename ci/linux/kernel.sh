#!/bin/bash
# Build Open Mapple's XNU on Linux, without Xcode, a KDK or darwin-xnu-build.
#
# This is the "Linux harness" path: stock clang targets arm64-apple-ios16.5,
# cctools ld64 comes from theos, and a small set of patches makes the source
# tree compile with a non-Apple clang and link without Apple's compiler-rt
# and C++ runtime. It is the same idea as HakiOS's xnu-deps, and this script
# reuses that prepared dependency directory.
#
#   XNU_DEPS=~/hakios-xnu-kernel/xnu-deps ./ci/linux/kernel.sh mt6781
#   XNU_DEPS=... ./ci/linux/kernel.sh mt6785
#
# Assumes `ci/build.sh` (or `ci/assemble.sh`) has laid out ./tree already:
#   tree/kernel/mediatek/common and tree/kernel/mediatek/<soc>.
#
# Nothing Apple's is kept here. The SDK and cctools are found in XNU_DEPS at
# build time; the script refuses to start if they are missing.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
SOC=${1:-mt6781}
OUT=${OUT:-$ROOT/out/ci}
TREE=${TREE:-$ROOT/tree}
XNU_DEPS=${XNU_DEPS:-$HOME/hakios-xnu-kernel/xnu-deps}
SDK=${XNU_SDK_PATH:-$XNU_DEPS/sdk/iPhoneOS16.5.xnu.sdk}
W=$OUT/xnu-$SOC

[ -d "$TREE/kernel/mediatek/common" ] || { echo "no $TREE/kernel/mediatek/common (run ci/assemble.sh)" >&2; exit 1; }
[ -d "$TREE/kernel/mediatek/$SOC" ] || { echo "no $TREE/kernel/mediatek/$SOC" >&2; exit 1; }
[ -d "$XNU_DEPS/host/bin" ] && [ -d "$XNU_DEPS/hostinc" ] && [ -d "$SDK" ] ||
	{ echo "no prepared Linux harness in $XNU_DEPS (host/bin, hostinc, sdk/iPhoneOS16.5.xnu.sdk)" >&2; exit 1; }
command -v clang >/dev/null || { echo "no clang" >&2; exit 1; }
[ -x "$XNU_DEPS/host/bin/xnu-clang" ] || { echo "no $XNU_DEPS/host/bin/xnu-clang" >&2; exit 1; }
[ -x "$XNU_DEPS/host/bin/ld64" ] || { echo "no $XNU_DEPS/host/bin/ld64 (theos cctools)" >&2; exit 1; }

# The machine config, from the device tree's spelling (mt6781 -> MT6781).
MACHINE=$(echo "$SOC" | tr a-z A-Z)

say() { echo "== $*"; }

say "tree: $W"
rm -rf "$W"
mkdir -p "$W"
(cd "$TREE/kernel/mediatek/common" && git ls-files -z -c -o --exclude-standard 2>/dev/null | rsync -a -0 --files-from=- ./ "$W/" 2>/dev/null) ||
	cp -a "$TREE/kernel/mediatek/common/." "$W/"
(cd "$TREE/kernel/mediatek/$SOC" && git ls-files -z -c -o --exclude-standard iokit osfmk 2>/dev/null | rsync -a -0 --files-from=- ./ "$W/" 2>/dev/null) ||
	{ mkdir -p "$W/iokit" "$W/osfmk"; cp -a "$TREE/kernel/mediatek/$SOC/." "$W/"; }

say "harness patches"
(cd "$W" && patch -p1 --forward --no-backup-if-mismatch < "$ROOT/ci/linux/harness.patch")
# Stubs the open-source tree leaves to Apple's compiler-rt and C++ runtime. Kept
# out of the patch because a macOS build must not define these twice.
cp "$ROOT/ci/linux/generic_arm64_support.c" "$W/osfmk/arm64/generic_arm64_support.c"
grep -q '^osfmk/arm64/generic_arm64_support.c' "$W/osfmk/conf/files.arm64" ||
	echo 'osfmk/arm64/generic_arm64_support.c optional nos_arm_asm' >> "$W/osfmk/conf/files.arm64"
# The generated component Makefiles sometimes lose the target-specific
# _INCFLAGS (bearssl and the staged pthread headers). The flags are harmless
# globally and make the build independent of that.
if ! grep -q 'CI_LINUX_INCFLAGS' "$W/makedefs/MakeInc.def"; then
	cat >> "$W/makedefs/MakeInc.def" <<'EOF'

# CI_LINUX_INCFLAGS: kept on the global list so a component Makefile that
# drops its target-specific _INCFLAGS still finds these headers.
INCFLAGS += -I$(SOURCE_DIR)/bsd/pthread/libpthread_staged -I$(SOURCE_DIR)/bsd/pthread/libpthread_staged/private -I$(SOURCE_DIR)/bsd/pthread/libpthread_staged/include
INCFLAGS += -I$(SOURCE_DIR)/libkern/crypto/bearssl/inc -I$(SOURCE_DIR)/libkern/crypto/bearssl/src
EOF
fi

# The kernel sources include <TargetConditionals.h> with -nostdinc. Upstream's
# macOS build copies it from the Mac SDK into the pthread/HFS staging dirs; the
# Linux SDK has it at usr/include but that path is not searched.
TC=$(find "$XNU_DEPS" -path '*Kernel.framework*Headers/TargetConditionals.h' -print -quit 2>/dev/null || true)
[ -n "$TC" ] || TC=$(find "$XNU_DEPS" -name TargetConditionals.h -print -quit 2>/dev/null || true)
[ -n "$TC" ] || { echo "no TargetConditionals.h in $XNU_DEPS" >&2; exit 1; }
cp "$TC" "$W/bsd/pthread/TargetConditionals.h"
cp "$TC" "$W/bsd/pthread/libpthread_staged/TargetConditionals.h"
cp "$TC" "$W/bsd/hfs_staged/TargetConditionals.h"

# MakeInc.cmd finds MIG with `find $FAKEROOT_DIR -name mig`; the harness's mig
# is in host/bin, not the SDK. The other tools are in host/bin too.
export PATH="$XNU_DEPS/host/bin:$PATH"
export XNU_SDK_PATH="$SDK" XNU_SDK_VERSION=16.5
export XNU_PLATFORM_PATH="$SDK/Platforms/iPhoneOS.platform"

say "make $MACHINE"
(
	cd "$W"
	make SDKROOT=iphoneos FAKEROOT_DIR="$SDK" \
		MIG="$XNU_DEPS/host/bin/mig" MIGCOM="$XNU_DEPS/host/bin/migcom" IIG="$XNU_DEPS/host/bin/iig" \
		ARCH_CONFIGS=ARM64 MACHINE_CONFIGS="$MACHINE" KERNEL_CONFIGS=DEVELOPMENT \
		ARCH_STRING_FOR_CURRENT_MACHINE_CONFIG=arm64 \
		BUILD_WERROR=0 BUILD_LTO=0 DO_CTFMERGE=0 \
		HOST_CC="clang -include $XNU_DEPS/hostinc/hostcompat.h -I$XNU_DEPS/hostinc -Wno-unused-command-line-argument -Wno-error=implicit-function-declaration" \
		HOST_FLEX=flex HOST_BISON=bison HOST_GM4=m4 \
		CC=xnu-clang CXX=xnu-clang++ LOGCOLORS=n -j"$(nproc)" \
		> "$OUT/kernel-$SOC.log" 2>&1
)

K=$(ls "$W"/BUILD/obj/DEVELOPMENT_ARM64_"$MACHINE"/mach.development.* 2>/dev/null | grep -v -E '\.(dSYM|unstripped|link)$' | head -1)
[ -n "$K" ] || { echo "no kernel in $W/BUILD/obj (see $OUT/kernel-$SOC.log)" >&2; exit 1; }
cp "$K" "$OUT/kernel-$SOC"
say "kernel: $OUT/kernel-$SOC ($(stat -c %s "$OUT/kernel-$SOC") bytes)"
