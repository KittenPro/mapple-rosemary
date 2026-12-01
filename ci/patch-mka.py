#!/usr/bin/env python3
"""Teach mka's lk-chain bootimage step the installer's --no-android (solo) mode.

device.conf says `chain solo` for a phone whose stock boot image has no room for Android's
kernel and the XNU payload (rosemary). Applied to the upstream copy after ci/assemble.sh
clones it; a changed upstream line is an error, not a silent fallback.
"""
import pathlib
import sys

OLD = '\t"$OBJ/installer/mapple-install" chain "$ANDROID_BOOT" "$P/mtkloader.bin" "$P/xnup.bin" --out "$P/boot.img" >/dev/null\n'

NEW = '''\tlocal solo=
\t[ "$(conf chain "$DEV/device.conf")" != solo ] || solo=--no-android
\t"$OBJ/installer/mapple-install" chain "$ANDROID_BOOT" "$P/mtkloader.bin" "$P/xnup.bin" $solo --out "$P/boot.img" >/dev/null
'''

path = pathlib.Path(sys.argv[1])
text = path.read_text()
if NEW in text:
    sys.exit(0)
if OLD not in text:
    sys.exit(f"{path}: the mapple-install chain line is not the one this patch knows")
path.write_text(text.replace(OLD, NEW, 1))
