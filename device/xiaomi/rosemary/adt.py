# The Redmi Note 10S's device tree values, for build/mapple/tools/mkadt.py (with tools/soc/mt6785.py). Written by mapple-bringup from the
# vendor's trees. Empty values are for you to fill: mkadt stops on one and names it.

# RAM XNU gets: (base, size): start of the largest free range (16 KiB pages).
# Rosemary's DRAM is 0x40000000..0x1c0000000, but mblock-20-framebuffer, ATF and the top
# dramc-rk1 reservation split it. The BRIEF's free range is 0xffe00000..0x1be000000, the
# same rule spaced uses; mtkloader.c's SOC_MT6785 branch must use this pair too.
RAM = (0xffe00000, 0xbe200000)
# LK's framebuffer, as on spaced: 0x7bd20000, pitch 4352 (1088 pixels: LK rounds 1080 up to
# 32). The overlay engine may scan a layer buffer (the live tree also names 0x7c716000), but the
# kernel's early console has to write where the panel already scans; the loader uses this base.
FB = dict(base=0x7bd20000, width=1080, height=2400, stride=4352)
FB['size'] = (FB['stride'] * FB['height'] + 0x3fff) & ~0x3fff
ECID = 0x524f534500000001  # 'ROSE' + 1, synthetic, the same shape as spaced's 'SPAC' + 1
PRODUCT_NAME = 'Redmi Note 10S'
# 8-bit BGRA, as spaced: CoreAnimation then does not compose in extended-range 10-bit.
DISPLAY_GAMUT = 'sRGB'
# serial-number is a placeholder the shim overwrites at each boot with the boot loader's serial. model and regulatory: the tree's PRODUCT_MODEL, which may be a sibling model's; check ro.product.model on your own phone.
ABOUT = dict(serial='MAPPLE0000000000', model='M2101K7BNY', region='', regulatory='M2101K7BNY')


def devices(a, ph, phandle, gic_ph, ecid, flags):
    """/arm-io devices, the spaced layout with rosemary's chips.

    The compatibles stay the ones Open Mapple's drivers match (mediatek,mt6781-* and
    mediatek,mt6366-*): the blocks are the same MediaTek IP. The PMIC on the phone reports
    MT6359, which the common MT6358/MT6366 code may or may not drive; the node is where the
    driver looks, and the boot log says whether the ID matches.
    """
    node, cstr, u32, spi, io = a.node, a.cstr, a.u32, a.spi, a.io
    IRQ_EDGE_RISING, IRQ_EDGE_FALLING, IRQ_LEVEL_HIGH = a.IRQ_EDGE_RISING, a.IRQ_EDGE_FALLING, a.IRQ_LEVEL_HIGH
    HID_CSMR_POWER, HID_CSMR_VOLUME_UP, HID_CSMR_VOLUME_DOWN = a.HID_CSMR_POWER, a.HID_CSMR_VOLUME_UP, a.HID_CSMR_VOLUME_DOWN
    audio, torch = flags['audio'], flags['torch']
    eint_ph = next(phandle)
    return [
        # Volume down is the keypad's; power and volume up are the PMIC's (BRIEF: keys, KPD_PWRKEY_USE_PMIC).
        node('keypad', [
            ph(),
            ('compatible', cstr('mediatek,mt6781-keypad')),
            ('reg', io(0x10010000, 0x1000)),
            ('interrupt-parent', u32(gic_ph)),
            ('interrupts', spi(0x49, IRQ_EDGE_RISING)),
            ('keymap', u32(1, HID_CSMR_VOLUME_DOWN)),
        ]),
        node('eint', [
            ('AAPL,phandle', u32(eint_ph)),
            ('compatible', cstr('mediatek,mt6781-eint')),
            ('reg', io(0x1000b000, 0x1000)),
            ('interrupt-controller', b''),
            ('#interrupt-cells', u32(2)),
            ('interrupt-parent', u32(gic_ph)),
            ('interrupts', spi(0xba, IRQ_LEVEL_HIGH)),
        ]),
        # BRIEF: pwrap at 0x1000d000, PMIC MT6359 (the live DT's mt6359-pmic), key 0 PWRKEY = power,
        # 1 HOMEKEY = volume up. The driver's name stays mt6366 because that is what it matches.
        node('pwrap', [
            ph(),
            ('compatible', cstr('mediatek,mt6781-pwrap')),
            ('reg', io(0x1000d000, 0x1000)),
        ], [node('pmic', [
            ph(),
            ('compatible', cstr('mediatek,mt6366-pmic')),
            ('interrupt-parent', u32(eint_ph)),
            ('interrupts', u32(144, IRQ_LEVEL_HIGH)),
        ], [node('keys', [
            ph(),
            ('compatible', cstr('mediatek,mt6366-keys')),
            ('keymap', u32(0, HID_CSMR_POWER, 1, HID_CSMR_VOLUME_UP)),
        ])])]),
        # Only the pins a driver drives by hand: the speaker amplifier's enable/one-wire (164) with --audio.
        # The Goodix touch is on I2C0, not the spaced SPI4 pins; its node is added when that driver is ported.
        node('gpio', [
            ph(),
            ('compatible', cstr('mediatek,mt6781-gpio')),
            ('reg', io(0x10005000, 0x1000)),
        ] + ([('output-pins', u32(164))] if audio else [])),
    ] + ([
        # --audio: I2C3 for the speaker amplifier. The live tree's amp nodes are awinic,aw87xxx; the
        # bus itself is the same MT6785 block as spaced's (0x1100f000, SPI 0x6c, gate 3, div 5).
        node('i2c3', [
            ph(),
            ('compatible', cstr('mediatek,mt6781-i2c')),
            ('reg', io(0x1100f000, 0x1000) + io(0x11017000, 0x1000)),
            ('interrupt-parent', u32(gic_ph)),
            ('interrupts', spi(0x6c, IRQ_LEVEL_HIGH)),
            ('bus-id', u32(3)),
            ('imp-cg-bit', u32(3)),
            ('clock-frequency', u32(400000)),
            ('source-clock', u32(124800000)),
            ('clock-div', u32(5)),
            ('ext-time-config', u32(0x1801)),
        ]),
    ] if audio else []) + ([
        # --torch: I2C5 for the MT6360 PMU/flash (BRIEF: MT6360_PMU_FLED); same bus block as spaced.
        node('i2c5', [
            ph(),
            ('compatible', cstr('mediatek,mt6781-i2c')),
            ('reg', io(0x11016000, 0x1000) + io(0x11017000, 0x1000)),
            ('interrupt-parent', u32(gic_ph)),
            ('interrupts', spi(0x162, IRQ_LEVEL_HIGH)),
            ('bus-id', u32(5)),
            ('imp-cg-bit', u32(5)),
            ('clock-frequency', u32(400000)),
            ('source-clock', u32(124800000)),
            ('clock-div', u32(5)),
            ('ext-time-config', u32(0x1801)),
        ]),
    ] if torch else [])
