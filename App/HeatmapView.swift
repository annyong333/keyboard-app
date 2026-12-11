import SwiftUI

/// The letter keys, with a dot for each of your recent taps and a marker where the keyboard has learned you aim.
struct HeatmapView: View {
    @ObservedObject var insights: Insights
    var highlight: Set<Character> = []

    static let brand = Color(red: 0.36, green: 0.24, blue: 0.80)

    var body: some View {
        let infos = Dictionary(uniqueKeysWithValues: insights.keys.map { ($0.id, $0) })
        Canvas { ctx, size in
                let g = Geometry.of(Double(size.width))
                let scale = 1.0
                for k in g.keys where k.kind == .letter {
                    guard let c = k.ch else { continue }
                    let r = CGRect(x: k.x * scale, y: (k.y - g.top) * scale, width: k.w * scale, height: k.h * scale)
                    let key = Path(roundedRect: r, cornerRadius: 6)
                    ctx.fill(key, with: .color(Color(.secondarySystemBackground)))
                    if highlight.contains(c) { ctx.stroke(key, with: .color(.orange), lineWidth: 2) }
                    ctx.draw(Text(String(c).uppercased()).font(.system(size: 13, weight: .medium)).foregroundColor(.secondary),
                             at: CGPoint(x: r.midX, y: r.minY + 9))
                    // your recent taps
                    for p in insights.recent(c) {
                        let x = k.cx + Double(p.x) * g.px, y = k.cy - g.top + Double(p.y) * g.py
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: y - 2.5, width: 5, height: 5)), with: .color(Self.brand.opacity(0.35)))
                    }
                    // where it has learned you aim
                    if let info = infos[c], info.taps > 0 {
                        let x = k.cx + info.dx * g.px, y = k.cy - g.top + info.dy * g.py
                        let dot = Path(ellipseIn: CGRect(x: x - 4.5, y: y - 4.5, width: 9, height: 9))
                        ctx.fill(dot, with: .color(Self.brand))
                        ctx.stroke(dot, with: .color(.white), lineWidth: 1.5)
                    }
                }
        }
        .frame(height: 3 * 54 - 12)   // three rows of keys (key height 42, row gap 12, whatever the width)
    }
}
