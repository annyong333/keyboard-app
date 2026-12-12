package com.annyong.tapkeyboard

/** Converts a colour written as 0xRRGGBBAA (as in the iPhone version's Theme.swift) to Android's ARGB. */
fun rgba(v: Long): Int = (((v and 0xFF) shl 24) or (v ushr 8)).toInt()

/** The colours for one look of the keyboard, in light or dark mode (0xRRGGBBAA, same values as the iPhone version). */
class Palette(
    val bg: LongArray,          // one colour, or two for a diagonal gradient
    val key: Long, val keyText: Long,
    val fn: Long, val fnText: Long,
    val ret: Long, val retText: Long,
    val hit: Long,              // a key while it's pressed
    val shadow: Long,
    val stripText: Long, val stripMain: Long,
    val stripBg: LongArray,     // empty = same as the background
    val mark: Long,             // the thumbprint button
)

/** The keyboard themes you can pick in the app's Settings. Keep in step with Keyboard/Core/Theme.swift. */
class Theme(val id: String, val name: String, val blurb: String, val light: Palette, val dark: Palette) {
    fun palette(dark: Boolean) = if (dark) this.dark else light

    companion object {
        const val DEFAULT_ID = "classic"
        fun named(id: String?) = ALL.firstOrNull { it.id == id } ?: ALL[0]

        val ALL = listOf(
        Theme("classic", "Classic", "Familiar, with a violet return key",
            light = Palette(bg = longArrayOf(0xD1D3D9FFL), key = 0xFFFFFFFFL, keyText = 0x000000FFL, fn = 0xABB0BAFFL, fnText = 0x000000FFL, ret = 0x5B3FD0FFL, retText = 0xFFFFFFFFL, hit = 0xC7CBD3FFL, shadow = 0x888B90FFL, stripText = 0x6B6F76FFL, stripMain = 0x000000FFL, stripBg = longArrayOf(), mark = 0x5B3FD0FFL),
            dark = Palette(bg = longArrayOf(0x2B2B2EFFL), key = 0x6B6B70FFL, keyText = 0xFFFFFFFFL, fn = 0x47474BFFL, fnText = 0xFFFFFFFFL, ret = 0x7B5CFFFFL, retText = 0xFFFFFFFFL, hit = 0x8E8E93FFL, shadow = 0x000000FFL, stripText = 0xAAAAAAFFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xA68CFFFFL)),
        Theme("midnight", "Midnight", "Dark and sleek, always",
            light = Palette(bg = longArrayOf(0x15161CFFL), key = 0x2C2E38FFL, keyText = 0xF2F2F7FFL, fn = 0x1F2028FFL, fnText = 0xC7C7D1FFL, ret = 0x7B5CFFFFL, retText = 0xFFFFFFFFL, hit = 0x4A4C5AFFL, shadow = 0x000000FFL, stripText = 0x9A9AABFFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xA68CFFFFL),
            dark = Palette(bg = longArrayOf(0x0B0B10FFL), key = 0x24252EFFL, keyText = 0xF2F2F7FFL, fn = 0x17181FFFL, fnText = 0xC7C7D1FFL, ret = 0x7B5CFFFFL, retText = 0xFFFFFFFFL, hit = 0x44465AFFL, shadow = 0x000000FFL, stripText = 0x8A8A9BFFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xA68CFFFFL)),
        Theme("lavender", "Lavender", "Soft and friendly",
            light = Palette(bg = longArrayOf(0xE7E2F7FFL), key = 0xFFFFFFFFL, keyText = 0x1D1640FFL, fn = 0xCFC6EEFFL, fnText = 0x3B2A8AFFL, ret = 0x5B3FD0FFL, retText = 0xFFFFFFFFL, hit = 0xD9D0F5FFL, shadow = 0xB3A8DCFFL, stripText = 0x6A5CA8FFL, stripMain = 0x2A1C78FFL, stripBg = longArrayOf(), mark = 0x5B3FD0FFL),
            dark = Palette(bg = longArrayOf(0x1D1A2BFFL), key = 0x3A3552FFL, keyText = 0xF3F0FFFFL, fn = 0x2A263DFFL, fnText = 0xCBBFFFFFL, ret = 0x7B5CFFFFL, retText = 0xFFFFFFFFL, hit = 0x57507AFFL, shadow = 0x000000FFL, stripText = 0xA99CE0FFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xCBBFFFFFL)),
        Theme("brandbar", "Brand bar", "Plain keys, purple suggestion bar",
            light = Palette(bg = longArrayOf(0xD1D3D9FFL), key = 0xFFFFFFFFL, keyText = 0x000000FFL, fn = 0xABB0BAFFL, fnText = 0x000000FFL, ret = 0xABB0BAFFL, retText = 0x000000FFL, hit = 0xC7CBD3FFL, shadow = 0x888B90FFL, stripText = 0xFFFFFFCCL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(0x2638A8FFL, 0x7030BEFFL), mark = 0xFFFFFFFFL),
            dark = Palette(bg = longArrayOf(0x2B2B2EFFL), key = 0x6B6B70FFL, keyText = 0xFFFFFFFFL, fn = 0x47474BFFL, fnText = 0xFFFFFFFFL, ret = 0x47474BFFL, retText = 0xFFFFFFFFL, hit = 0x8E8E93FFL, shadow = 0x000000FFL, stripText = 0xFFFFFFCCL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(0x1B2878FFL, 0x4F2290FFL), mark = 0xFFFFFFFFL)),
        Theme("gradient", "Gradient", "The full logo colours",
            light = Palette(bg = longArrayOf(0x2638A8FFL, 0x7030BEFFL), key = 0xFFFFFFFFL, keyText = 0x000000FFL, fn = 0xFFFFFF3DL, fnText = 0xFFFFFFFFL, ret = 0xFFFFFF3DL, retText = 0xFFFFFFFFL, hit = 0xCCCCF2FFL, shadow = 0x00000047L, stripText = 0xFFFFFFBFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xFFFFFFFFL),
            dark = Palette(bg = longArrayOf(0x171C54FFL, 0x3D1766FFL), key = 0xFFFFFF38L, keyText = 0xFFFFFFFFL, fn = 0xFFFFFF1AL, fnText = 0xFFFFFFFFL, ret = 0xFFFFFF1AL, retText = 0xFFFFFFFFL, hit = 0xFFFFFF73L, shadow = 0x00000047L, stripText = 0xFFFFFFBFL, stripMain = 0xFFFFFFFFL, stripBg = longArrayOf(), mark = 0xFFFFFFFFL)),
        )
    }
}
