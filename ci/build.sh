#!/bin/bash
# The parts of a rosemary build that do not need Xcode, an IPSW or the Kernel Debug Kit.
# mka itself refuses to start without Xcode 15.4's iig, so this calls the same tools it would.
set -euo pipefail
CI="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$CI/.." && pwd)"
TREE="${1:-$ROOT/tree}"
OUT="${2:-$ROOT/out/ci}"
bash "$CI/assemble.sh" "$TREE"
mkdir -p "$OUT"
export LLD="${LLD:-ld.lld}"

echo "== loader (MT6781 smoke build; the MT6785 paths do not exist yet) =="
(
	cd "$TREE/mapple/loader/mtk/loader"
	# The guard in mtkloader.c refuses SOC_MT6785. Build the MT6781 loader that does exist,
	# and name it so nobody mistakes it for a rosemary binary.
	printf 'CONFIG_SOC="mt6781"\n' > "$TREE/mapple/loader/.config"
	TOUCH_IMG=none LLD="$LLD" ./build.sh -DXNU_SHIM=1 -DMENU_DEFAULT_XNU=1 -DROOT_ROOM_MIB=0 -fno-stack-protector
	cp mtkloader.bin "$OUT/mtkloader-mt6781.bin"
)

echo "== shim =="
(
	cd "$TREE/mapple/loader/shim"
	LLD="$LLD" ./build-rosemary.sh
	cp out/rosemary/Image "$OUT/shim.Image"
)

echo "== installer =="
ZDIR="$OUT/zlib-src"
if [ ! -f "$ZDIR/zlib-1.3.1/zlib.h" ]; then
	mkdir -p "$ZDIR"
	curl -fsSL -o "$ZDIR/zlib.tar.gz" https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
	tar -xzf "$ZDIR/zlib.tar.gz" -C "$ZDIR"
fi
z="$ZDIR/zlib-1.3.1"
zig cc -target aarch64-linux-musl -static -O2 -s -I"$z" \
	"$z/adler32.c" "$z/crc32.c" "$z/deflate.c" "$z/inflate.c" "$z/inffast.c" \
	"$z/inftrees.c" "$z/trees.c" "$z/zutil.c" \
	"$TREE/build/mapple/installer/mapple-install.c" \
	-o "$OUT/mapple-install"
# The same code for this host: the chain and its AVB checks can be tested against a stock
# boot image without a phone, a Mac or zig's target libc.
cc -O2 -I"$z" \
	"$z/adler32.c" "$z/crc32.c" "$z/deflate.c" "$z/inflate.c" "$z/inffast.c" \
	"$z/inftrees.c" "$z/trees.c" "$z/zutil.c" \
	"$TREE/build/mapple/installer/mapple-install.c" \
	-o "$OUT/mapple-install-host" -lz

ls -l "$OUT"
