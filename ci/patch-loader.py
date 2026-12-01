#!/usr/bin/env python3
"""Make the upstream mtkloader refuse an MT6785 build until its paths exist.

ci/assemble.sh resets mapple/loader to upstream, so this is applied on every run instead of
keeping a full copy of mtkloader.c here. The guard turns the old hardcoded
`#define SOC_IS_MT6781 1` into an error for SOC_MT6785: a Linux build must not call the
resulting binary a rosemary loader.
"""
import pathlib
import sys

OLD = """#define XNU_PHYS_BASE       0xc0000000ULL
#define XNU_MEM_SIZE        0x7fffc000ULL
#define DRAM_END_GB         5
#define SOC_IS_MT6781       1
"""

NEW = """#define XNU_PHYS_BASE       0xc0000000ULL
#define XNU_MEM_SIZE        0x7fffc000ULL
#define DRAM_END_GB         5
/* The MT6781 paths below also carry the generic MediaTek UFS, display, pstore and core
 * selection code. MT6785 (rosemary) is not a third case yet: its memory window, display map,
 * PMIC and touch controller differ, so building it as an MT6781 loader would be a silent,
 * wrong binary. Define SOC_MT6785 only after those paths exist. */
#if defined(SOC_MT6781)
#define SOC_IS_MT6781       1
#elif defined(SOC_MT6785)
#error "mtkloader: the MT6785 (rosemary) paths are not written yet; build the MT6781 loader for now"
#else
#error "mtkloader: define SOC_MT6781 (SOC_MT6785 is not ported yet)"
#endif
"""

path = pathlib.Path(sys.argv[1])
text = path.read_text()
if NEW in text:
    sys.exit(0)
if OLD not in text:
    sys.exit(f"{path}: the SOC_IS_MT6781 block is not the one this patch knows")
path.write_text(text.replace(OLD, NEW, 1))
