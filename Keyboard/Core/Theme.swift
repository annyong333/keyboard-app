import Foundation

/// A colour as 0xRRGGBBAA, so this file needs no UIKit and the app, keyboard and tests can all share it.
typealias RGBA = UInt32

/// The colours for one look of the keyboard, in light or dark mode.
struct Palette {
    let bg: [RGBA]          // one colour, or two for a diagonal gradient
    let key: RGBA, keyText: RGBA
    let fn: RGBA, fnText: RGBA
    let ret: RGBA, retText: RGBA
    let hit: RGBA           // a key while it's pressed
    let shadow: RGBA
    let stripText: RGBA, stripMain: RGBA
    let stripBg: [RGBA]     // empty = same as the background
    let mark: RGBA          // the thumbprint button
}

/// The keyboard themes you can pick in the app's Settings.
struct Theme: Identifiable {
    let id: String, name: String, blurb: String
    let light: Palette, dark: Palette

    func palette(dark isDark: Bool) -> Palette { isDark ? dark : light }

    static let defaultID = "classic"
    static func named(_ id: String?) -> Theme { all.first { $0.id == id } ?? all[0] }

    static let all: [Theme] = [
        Theme(id: "classic", name: "Classic", blurb: "Familiar, with a violet return key",
              light: Palette(bg: [0xD1D3D9FF], key: 0xFFFFFFFF, keyText: 0x000000FF, fn: 0xABB0BAFF, fnText: 0x000000FF,
                             ret: 0x5B3FD0FF, retText: 0xFFFFFFFF, hit: 0xC7CBD3FF, shadow: 0x888B90FF,
                             stripText: 0x6B6F76FF, stripMain: 0x000000FF, stripBg: [], mark: 0x5B3FD0FF),
              dark: Palette(bg: [0x2B2B2EFF], key: 0x6B6B70FF, keyText: 0xFFFFFFFF, fn: 0x47474BFF, fnText: 0xFFFFFFFF,
                            ret: 0x7B5CFFFF, retText: 0xFFFFFFFF, hit: 0x8E8E93FF, shadow: 0x000000FF,
                            stripText: 0xAAAAAAFF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xA68CFFFF)),
        Theme(id: "midnight", name: "Midnight", blurb: "Dark and sleek, always",
              light: Palette(bg: [0x15161CFF], key: 0x2C2E38FF, keyText: 0xF2F2F7FF, fn: 0x1F2028FF, fnText: 0xC7C7D1FF,
                             ret: 0x7B5CFFFF, retText: 0xFFFFFFFF, hit: 0x4A4C5AFF, shadow: 0x000000FF,
                             stripText: 0x9A9AABFF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xA68CFFFF),
              dark: Palette(bg: [0x0B0B10FF], key: 0x24252EFF, keyText: 0xF2F2F7FF, fn: 0x17181FFF, fnText: 0xC7C7D1FF,
                            ret: 0x7B5CFFFF, retText: 0xFFFFFFFF, hit: 0x44465AFF, shadow: 0x000000FF,
                            stripText: 0x8A8A9BFF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xA68CFFFF)),
        Theme(id: "lavender", name: "Lavender", blurb: "Soft and friendly",
              light: Palette(bg: [0xE7E2F7FF], key: 0xFFFFFFFF, keyText: 0x1D1640FF, fn: 0xCFC6EEFF, fnText: 0x3B2A8AFF,
                             ret: 0x5B3FD0FF, retText: 0xFFFFFFFF, hit: 0xD9D0F5FF, shadow: 0xB3A8DCFF,
                             stripText: 0x6A5CA8FF, stripMain: 0x2A1C78FF, stripBg: [], mark: 0x5B3FD0FF),
              dark: Palette(bg: [0x1D1A2BFF], key: 0x3A3552FF, keyText: 0xF3F0FFFF, fn: 0x2A263DFF, fnText: 0xCBBFFFFF,
                            ret: 0x7B5CFFFF, retText: 0xFFFFFFFF, hit: 0x57507AFF, shadow: 0x000000FF,
                            stripText: 0xA99CE0FF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xCBBFFFFF)),
        Theme(id: "brandbar", name: "Brand bar", blurb: "Plain keys, purple suggestion bar",
              light: Palette(bg: [0xD1D3D9FF], key: 0xFFFFFFFF, keyText: 0x000000FF, fn: 0xABB0BAFF, fnText: 0x000000FF,
                             ret: 0xABB0BAFF, retText: 0x000000FF, hit: 0xC7CBD3FF, shadow: 0x888B90FF,
                             stripText: 0xFFFFFFCC, stripMain: 0xFFFFFFFF, stripBg: [0x2638A8FF, 0x7030BEFF], mark: 0xFFFFFFFF),
              dark: Palette(bg: [0x2B2B2EFF], key: 0x6B6B70FF, keyText: 0xFFFFFFFF, fn: 0x47474BFF, fnText: 0xFFFFFFFF,
                            ret: 0x47474BFF, retText: 0xFFFFFFFF, hit: 0x8E8E93FF, shadow: 0x000000FF,
                            stripText: 0xFFFFFFCC, stripMain: 0xFFFFFFFF, stripBg: [0x1B2878FF, 0x4F2290FF], mark: 0xFFFFFFFF)),
        Theme(id: "gradient", name: "Gradient", blurb: "The full logo colours",
              light: Palette(bg: [0x2638A8FF, 0x7030BEFF], key: 0xFFFFFFFF, keyText: 0x000000FF, fn: 0xFFFFFF3D, fnText: 0xFFFFFFFF,
                             ret: 0xFFFFFF3D, retText: 0xFFFFFFFF, hit: 0xCCCCF2FF, shadow: 0x00000047,
                             stripText: 0xFFFFFFBF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xFFFFFFFF),
              dark: Palette(bg: [0x171C54FF, 0x3D1766FF], key: 0xFFFFFF38, keyText: 0xFFFFFFFF, fn: 0xFFFFFF1A, fnText: 0xFFFFFFFF,
                            ret: 0xFFFFFF1A, retText: 0xFFFFFFFF, hit: 0xFFFFFF73, shadow: 0x00000047,
                            stripText: 0xFFFFFFBF, stripMain: 0xFFFFFFFF, stripBg: [], mark: 0xFFFFFFFF)),
    ]
}

#if canImport(UIKit)
import UIKit
extension UIColor {
    convenience init(rgba v: RGBA) {
        self.init(red: CGFloat((v >> 24) & 0xFF) / 255, green: CGFloat((v >> 16) & 0xFF) / 255,
                  blue: CGFloat((v >> 8) & 0xFF) / 255, alpha: CGFloat(v & 0xFF) / 255)
    }
}
#endif
