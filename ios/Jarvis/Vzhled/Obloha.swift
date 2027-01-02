import SwiftUI

struct Obloha: View {
    let druh: DruhOblohy, den: Bool
    var t: Double = 3.3
    var body: some View {
        Canvas { g, r in
            Self.pozadi(&g, r, druh, den)
            Self.nebeska(&g, r, druh, den, t)
            for m in Mrak.pro(druh) { m.kresli(&g, r, druh, den, t) }
            Self.srazky(&g, r, druh, den, t, blesk: 1)
            Self.stin(&g, r, den)
        }.accessibilityHidden(true)
    }

    typealias RGB = (Double, Double, Double)
    static func rgb(_ h: UInt32) -> RGB { (Double(h >> 16 & 255) / 255, Double(h >> 8 & 255) / 255, Double(h & 255) / 255) }
    static func barva(_ c: RGB, _ a: Double = 1) -> Color { Color(.sRGB, red: c.0, green: c.1, blue: c.2, opacity: a) }
    struct Nahoda { var s: Int; mutating func dalsi() -> Double { s = (s * 16807) % 2147483647; return Double(s) / 2147483647 } }

    static func prechod(_ d: DruhOblohy, _ den: Bool) -> (RGB, RGB) {
        let h: (UInt32, UInt32)
        switch (d, den) {
        case (.jasno, true): h = (0x1a5ba6, 0x4386cc); case (.jasno, false): h = (0x070b22, 0x2a2f5c)
        case (.pol, true): h = (0x2a66a8, 0x4f86ba); case (.pol, false): h = (0x0b1029, 0x2f3557)
        case (.zat, true): h = (0x56657b, 0x6d7c8d); case (.zat, false): h = (0x1a2030, 0x363e52)
        case (.mlha, true): h = (0x5f6976, 0x747d88); case (.mlha, false): h = (0x22272f, 0x434a55)
        case (.dest, true): h = (0x3c495e, 0x62718a); case (.dest, false): h = (0x121825, 0x2b3549)
        case (.snih, true): h = (0x5c6c86, 0x7686a0); case (.snih, false): h = (0x1c2438, 0x414c66)
        case (.bour, true): h = (0x232a40, 0x4b5270); case (.bour, false): h = (0x0e1120, 0x2b3050)
        }
        return (rgb(h.0), rgb(h.1))
    }
    static func pozadi(_ g: inout GraphicsContext, _ r: CGSize, _ d: DruhOblohy, _ den: Bool) {
        let p = prechod(d, den)
        g.fill(Path(CGRect(origin: .zero, size: r)), with: .linearGradient(Gradient(colors: [barva(p.0), barva(p.1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: r.height)))
    }
    static func stin(_ g: inout GraphicsContext, _ r: CGSize, _ den: Bool) {
        g.fill(Path(CGRect(origin: .zero, size: r)), with: .linearGradient(Gradient(stops: [.init(color: .black.opacity(den ? 0.06 : 0), location: 0), .init(color: .black.opacity(den ? 0.08 : 0.02), location: 0.35), .init(color: .black.opacity(den ? 0.24 : 0.14), location: 1)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: r.height)))
    }
    static func spodek(_ d: DruhOblohy, _ den: Bool) -> Color { let c = prechod(d, den).1, k = den ? 0.76 : 0.86; return barva((c.0 * k, c.1 * k, c.2 * k)) }
    static func skvrna(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: RGB, _ a: Double) {
        guard rx > 0.1, ry > 0.1 else { return }
        var k = g; k.translateBy(x: x, y: y); k.scaleBy(x: 1, y: ry / rx)
        k.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: 2 * rx, height: 2 * rx)), with: .radialGradient(Gradient(stops: [.init(color: barva(c, a), location: 0), .init(color: barva(c, a * 0.62), location: 0.45), .init(color: barva(c, a * 0.2), location: 0.75), .init(color: barva(c, 0), location: 1)]), center: .zero, startRadius: 0, endRadius: rx))
    }

    static func nebeska(_ g: inout GraphicsContext, _ r: CGSize, _ d: DruhOblohy, _ den: Bool, _ t: Double) {
        guard d == .jasno || d == .pol else { return }
        let W = r.width, H = r.height, m = min(W, H)
        if den {
            let x = W * 0.86, y = H * 0.1
            skvrna(g, x, y, 1.15 * m, 1.15 * m, rgb(0xbfe0ff), 0.5)
            skvrna(g, x, y, 0.5 * m, 0.5 * m, rgb(0xfff3cf), 0.9)
            skvrna(g, x, y, 0.2 * m, 0.2 * m, (1, 1, 1), 1); skvrna(g, x, y, 0.16 * m, 0.16 * m, (1, 1, 1), 1)
            for (k, q, a) in [(0.45, 0.05, 0.14), (0.62, 0.09, 0.09), (0.9, 0.05, 0.1)] { skvrna(g, x - W * k * 0.9, y + H * k * 0.95, 1.6 * m * q, 1.6 * m * q, rgb(0xdff0ff), a) }
        } else {
            hvezdy(g, r, d, t); mesic(g, r)
        }
    }
    static func hvezdy(_ g: GraphicsContext, _ r: CGSize, _ d: DruhOblohy, _ t: Double) {
        let W = r.width, H = r.height
        var n = Nahoda(s: 77)
        for _ in 0..<(d == .jasno ? 70 : 30) {
            let x = n.dalsi() * W, y = n.dalsi() * H * 0.95, p = 0.35 + 0.75 * n.dalsi(), f = 6.28 * n.dalsi(), a = (0.35 + 0.55 * n.dalsi()) * (0.75 + 0.25 * sin(1.3 * t + f))
            g.fill(Path(ellipseIn: CGRect(x: x - p, y: y - p, width: 2 * p, height: 2 * p)), with: .color(.white.opacity(a)))
        }
    }
    static func mesic(_ g: GraphicsContext, _ r: CGSize) { mesic(g, r.width * 0.82, r.height * 0.2, min(r.width, r.height) * 0.1) }
    private static func mesic(_ g: GraphicsContext, _ x: Double, _ y: Double, _ p: Double) {
        skvrna(g, x, y, 4.5 * p, 4.5 * p, rgb(0xaebcf0), 0.35)
        let srp = Path(ellipseIn: CGRect(x: x - p, y: y - p, width: 2 * p, height: 2 * p)).subtracting(Path(ellipseIn: CGRect(x: x - p * 1.5, y: y - p * 1.25, width: 2 * p, height: 2 * p)))
        g.fill(srp, with: .color(barva(rgb(0xf1f0e2), 0.96)))
    }

    static func srazky(_ g: inout GraphicsContext, _ r: CGSize, _ d: DruhOblohy, _ den: Bool, _ t: Double, blesk z: Double) {
        let W = r.width, H = r.height
        func kolik(_ na: Double) -> Int { min(320, Int(W * H / na)) }
        switch d {
        case .mlha:
            for i in 0..<6 { skvrna(g, W * (0.5 + 0.25 * sin(0.12 * t + 2 * Double(i))), H * (0.1 + 0.17 * Double(i)), 0.95 * W, 0.13 * H, den ? rgb(0xd7dce2) : rgb(0x7c8694), den ? 0.24 : 0.34) }
        case .dest, .bour:
            if d == .bour, z > 0.01 { blesky(g, W, H, z) }
            var n = Nahoda(s: 33)
            var tahy = [Path](repeating: Path(), count: 8)
            for _ in 0..<kolik(360) {
                let h = n.dalsi(), x0 = n.dalsi(), f = n.dalsi(), y = (f + t * (0.9 + 0.9 * h)).truncatingRemainder(dividingBy: 1.15) * 1.1 * H - 12, L = 7 + 11 * h, x = 1.1 * x0 * W - 0.12 * y
                let k = min(7, Int(h * 8))
                tahy[k].move(to: CGPoint(x: x, y: y)); tahy[k].addLine(to: CGPoint(x: x - 0.14 * L, y: y + L))
            }
            for (k, p) in tahy.enumerated() {
                let h = (Double(k) + 0.5) / 8
                g.stroke(p, with: .color(Color(.sRGB, red: 0.843, green: 0.902, blue: 1, opacity: 0.1 + 0.28 * h)), style: StrokeStyle(lineWidth: 0.5 + 0.6 * h, lineCap: .round))
            }
        case .snih:
            var n = Nahoda(s: 21)
            for i in 0..<kolik(420) {
                let h = n.dalsi(), x0 = n.dalsi(), f = n.dalsi(), y = (f + t * (0.05 + 0.07 * h)).truncatingRemainder(dividingBy: 1.1) * 1.05 * H - 5, x = x0 * W + sin(t * (0.5 + h) + Double(i)) * 5 * h, p = 0.7 + 2.1 * h * h
                if h > 0.7 { skvrna(g, x, y, 1.5 * p, 1.5 * p, (1, 1, 1), 0.9) }
                else { g.fill(Path(ellipseIn: CGRect(x: x - p, y: y - p, width: 2 * p, height: 2 * p)), with: .color(.white.opacity(0.4 + 0.5 * h))) }
            }
        default: break
        }
    }
    private static func blesky(_ g: GraphicsContext, _ W: Double, _ H: Double, _ z: Double) {
        skvrna(g, 0.72 * W, 0.2 * H, 0.5 * W, 0.5 * H, rgb(0xc3c8ff), 0.4 * z)
        var p = Path(); p.addLines([(0.74, 0.1), (0.66, 0.34), (0.73, 0.37), (0.62, 0.66)].map { CGPoint(x: $0.0 * W, y: $0.1 * H) })
        var k = g; k.addFilter(.shadow(color: barva(rgb(0xcdd2ff), z), radius: 7))
        k.stroke(p, with: .color(.white.opacity(0.95 * z)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
    }
    static func blesk(_ t: Double) -> Double {
        let f = t.truncatingRemainder(dividingBy: 6.1)
        return f < 0.12 ? 1 : f < 0.2 ? 0.25 : f < 0.55 ? 0.9 * (0.55 - f) / 0.35 : 0
    }
}

struct Mrak {
    let x, y, sirka, sila, rychlost: Double, seed: Int
    static func pro(_ d: DruhOblohy) -> [Mrak] {
        let m: [[Double]]
        switch d {
        case .jasno, .mlha: m = []
        case .pol: m = [[0.62, 0.34, 0.75, 0.85, 0.5], [0.2, 0.14, 0.5, 0.45, 0.9], [0.95, 0.62, 0.6, 0.35, 0.7]]
        default: m = [[0.2, 0.1, 1.0, 0.6, 0.4], [0.75, 0.05, 1.1, 0.65, 0.6], [0.5, 0.3, 1.1, 0.42, 0.8], [1.0, 0.42, 0.9, 0.35, 0.5], [0.05, 0.5, 0.8, 0.25, 0.7]]
        }
        return m.enumerated().map { Mrak(x: $1[0], y: $1[1], sirka: $1[2], sila: $1[3], rychlost: $1[4], seed: 11 + 37 * $0) }
    }
    static func barvy(_ d: DruhOblohy, _ den: Bool) -> (Obloha.RGB, Obloha.RGB) {
        guard den else { return (Obloha.rgb(0x66708f), Obloha.rgb(0x141a2c)) }
        switch d { case .pol: return (Obloha.rgb(0xffffff), Obloha.rgb(0xa9bfdc)); case .bour: return (Obloha.rgb(0x8d94b2), Obloha.rgb(0x171b2c)); case .dest: return (Obloha.rgb(0x9aa6ba), Obloha.rgb(0x3a4558)); default: return (Obloha.rgb(0xd3dae4), Obloha.rgb(0x5f6c81)) }
    }
    func kde(_ t: Double) -> Double { (x + t * rychlost * 0.01 + 0.5).truncatingRemainder(dividingBy: 2) - 0.5 }
    func delka(_ r: CGSize) -> Double { sirka * max(r.width, 0.8 * min(r.height, r.width * 1.1)) }
    func kresli(_ g: inout GraphicsContext, _ r: CGSize, _ d: DruhOblohy, _ den: Bool, _ t: Double) { kresli(g, kde(t) * r.width, y * r.height, delka(r), d, den) }
    func kresli(_ g: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ d: DruhOblohy, _ den: Bool) {
        var n = Obloha.Nahoda(s: seed); let (sv, st) = Self.barvy(d, den), a = sila * (den ? 1 : 0.7)
        let b = (0..<16).map { i -> (Double, Double, Double) in
            let u = Double(i) / 15, k = sin(.pi * u), v = n.dalsi(), p = n.dalsi()
            return (x + (u - 0.5) * w, y - k * w * 0.11 * v * 1.5, w * (0.1 + 0.13 * k * (0.6 + 0.6 * p)))
        }
        for (x, y, p) in b { Obloha.skvrna(g, x, y + 0.35 * p, 1.25 * p, 0.8 * p, st, 0.55 * a) }
        for (x, y, p) in b { Obloha.skvrna(g, x - 0.1 * p, y - 0.18 * p, p, 0.72 * p, sv, 0.6 * a) }
    }
}

private struct ObrazMraku: View, Equatable {
    let m: Int, druh: DruhOblohy, den: Bool, delka: Double
    var body: some View {
        Canvas { g, r in Mrak.pro(druh)[m].kresli(g, r.width / 2, r.height * 0.55, delka, druh, den) }.frame(width: delka * 1.6, height: delka * 0.8)
    }
}

struct ZivaObloha: View {
    let druh: DruhOblohy, den: Bool, stoji: Bool
    @State private var od = Date()
    private func cas(_ d: Date) -> Double { stoji ? 3.3 : 3.3 + max(0, d.timeIntervalSince(od)) }
    private var hvezdy: Bool { !den && (druh == .jasno || druh == .pol) }
    private var srazky: Bool { [.mlha, .dest, .bour, .snih].contains(druh) }
    var body: some View {
        GeometryReader { o in
            ZStack {
                Canvas { g, r in Obloha.pozadi(&g, r, druh, den); if den { Obloha.nebeska(&g, r, druh, den, 0) } }
                if hvezdy {
                    TimelineView(.animation(minimumInterval: 1 / 12, paused: stoji)) { c in
                        let t = cas(c.date)
                        Canvas { g, r in Obloha.hvezdy(g, r, druh, t) }
                    }
                    Canvas { g, r in Obloha.mesic(g, r) }
                }
                let mraky = Mrak.pro(druh)
                if !mraky.isEmpty {
                    TimelineView(.animation(minimumInterval: 1 / 20, paused: stoji)) { c in
                        let t = cas(c.date)
                        ZStack {
                            ForEach(Array(mraky.enumerated()), id: \.offset) { i, m in
                                ObrazMraku(m: i, druh: druh, den: den, delka: m.delka(o.size)).equatable().position(x: m.kde(t * 1.6) * o.size.width, y: m.y * o.size.height * 0.62)
                            }
                        }.frame(width: o.size.width, height: o.size.height)
                    }
                }
                if srazky {
                    TimelineView(.animation(minimumInterval: 1 / 30, paused: stoji)) { c in
                        let t = cas(c.date)
                        Canvas { g, r in Obloha.srazky(&g, r, druh, den, t, blesk: stoji ? 1 : Obloha.blesk(t)) }
                    }
                }
                Canvas { g, r in Obloha.stin(&g, r, den) }
            }.frame(width: o.size.width, height: o.size.height).clipped()
        }.accessibilityHidden(true)
    }
}
