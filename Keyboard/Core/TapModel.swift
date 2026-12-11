import Foundation

/// Where taps for one key land (centre offset in points) and how spread out they are.
struct Zone { let mx: Double, my: Double, vx: Double, vy: Double }

/// Zones for a-z and space (indexed like `LetterPairs.alpha`) plus one shared zone for function keys.
struct Params {
    let z: [Zone]
    let fn: Zone
    /// Learned centres, but never a tighter spread than `plain` (overconfidence hurt whole-word accuracy in the lab).
    func forgiving(_ plain: Params) -> Params {
        Params(z: (0..<27).map { Zone(mx: z[$0].mx, my: z[$0].my, vx: max(z[$0].vx, plain.z[$0].vx), vy: max(z[$0].vy, plain.z[$0].vy)) }, fn: fn)
    }
}

/// The part of the model that's saved on the phone.
struct ModelState: Codable { var w: [Double]; var sx: [Double]; var sy: [Double]; var g: [Double] }

/// Each key keeps a recency-weighted average of where you actually hit it. Old taps fade, so a key's estimate is
/// mostly its last ~25-30 taps and the keyboard follows you as your habits change. A straight port of the web lab's model.
final class TapModel {
    static let alpha = LetterPairs.alpha
    static let decaySpread = 0.995, n0 = 3.0, ng = 10.0, lmw = 0.7
    private static let fnPrior = log(0.02)

    var w = [Double](repeating: 0, count: 27)
    var sx = [Double](repeating: 0, count: 27)
    var sy = [Double](repeating: 0, count: 27)
    var gw = 0.0, rxx = 0.0, ryy = 0.0
    var decayKey = 0.96

    func params(_ g: Geometry) -> Params {
        let dvx = pow(0.3 * g.px, 2), dvy = pow(0.3 * g.py, 2)
        let vx = max(pow(0.15 * g.px, 2), (rxx + Self.ng * dvx) / (gw + Self.ng))
        let vy = max(pow(0.15 * g.py, 2), (ryy + Self.ng * dvy) / (gw + Self.ng))
        var z: [Zone] = []
        z.reserveCapacity(27)
        for c in 0..<27 {
            let kc = g.byCh[Self.alpha[c]]!
            // Keys with few taps borrow the drift of nearby keys (taps drift similarly in one area of the keyboard).
            var nx = 0.0, ny = 0.0, nw = 0.0
            if c != 26 {
                for d in 0..<26 where d != c && w[d] != 0 {
                    let kd = g.byCh[Self.alpha[d]]!
                    let ux = (kd.cx - kc.cx) / (1.5 * g.px), uy = (kd.cy - kc.cy) / g.py
                    let k = exp(-(ux * ux + uy * uy) / 2)
                    nx += k * sx[d]; ny += k * sy[d]; nw += k * w[d]
                }
            }
            let bx = nw > 0 ? nx / (nw + 2) : 0, by = nw > 0 ? ny / (nw + 2) : 0
            z.append(Zone(mx: (sx[c] + Self.n0 * bx) / (w[c] + Self.n0), my: (sy[c] + Self.n0 * by) / (w[c] + Self.n0), vx: vx, vy: vy))
        }
        return Params(z: z, fn: Zone(mx: 0, my: 0, vx: vx, vy: vy))
    }

    func learn(_ c: Int, _ dx: Double, _ dy: Double, _ p: Params) {
        w[c] = w[c] * decayKey + 1; sx[c] = sx[c] * decayKey + dx; sy[c] = sy[c] * decayKey + dy
        let q = p.z[c]
        gw = gw * Self.decaySpread + 1
        rxx = rxx * Self.decaySpread + pow(dx - q.mx, 2)
        ryy = ryy * Self.decaySpread + pow(dy - q.my, 2)
    }

    func reset() {
        w = [Double](repeating: 0, count: 27); sx = w; sy = w
        gw = 0; rxx = 0; ryy = 0
    }

    var state: ModelState {
        get { ModelState(w: w, sx: sx, sy: sy, g: [gw, rxx, ryy]) }
        set {
            guard newValue.w.count == 27, newValue.sx.count == 27, newValue.sy.count == 27, newValue.g.count == 3 else { return }
            w = newValue.w; sx = newValue.sx; sy = newValue.sy
            gw = newValue.g[0]; rxx = newValue.g[1]; ryy = newValue.g[2]
        }
    }

    /// Pick the key whose learned zone best explains the tap, weighing in which letter usually comes next.
    static func decode(_ g: Geometry, _ p: Params, _ x: Double, _ y: Double, prev: Character) -> Key {
        var best = g.keys[0], bs = -Double.infinity
        for k in g.keys {
            var q = p.fn
            if let ch = k.ch, let ci = LetterPairs.index[ch] { q = p.z[ci] }
            let o = Geometry.offset(k, x, y)
            var s = -(pow(o.dx - q.mx, 2) / (2 * q.vx) + pow(o.dy - q.my, 2) / (2 * q.vy))
            s += lmw * (k.ch != nil ? LetterPairs.lp(prev, k.ch!) : fnPrior)
            if s > bs { bs = s; best = k }
        }
        return best
    }
}
