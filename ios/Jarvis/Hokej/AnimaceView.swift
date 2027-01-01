import SwiftUI

struct AnimaceCviceni<Obraz: View>: View {
    let c: Cviceni
    @ViewBuilder var obraz: Obraz
    @EnvironmentObject var v: Velin
    @State private var kluziste: [[String: Any]] = []
    @State private var nacteno = false
    @State private var vybrane = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if kluziste.count > 1 {
                Picker("Kluziště", selection: $vybrane) { ForEach(kluziste.indices, id: \.self) { Text("Kluziště \($0 + 1)").tag($0) } }.pickerStyle(.segmented)
            }
            if kluziste.indices.contains(vybrane) {
                PrehravacKluziste(rink: kluziste[vybrane]).id(vybrane)
            } else if nacteno {
                obraz
                Text("K tomuhle cvičení není co přehrát, jen obrázek.").font(.footnote).foregroundStyle(Barva.slabsi)
            } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
        }
        .task(id: v.spojeno) { await nacti() }
    }

    private func nacti() async {
        let k = Velin.klicAnimace(c.id)
        if kluziste.isEmpty, let u = Uloziste.nacti(k) { pouzij(u.data) }
        if let d = try? await v.spojeni?.volej("GET", "api/velin/hokej/cviceni/\(v.cast(c.id))", nil) { Uloziste.uloz(k, d); pouzij(d) }
        nacteno = true
    }
    private func pouzij(_ d: Data) {
        let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
        kluziste = (o?["rinks"] as? [[String: Any]] ?? []).filter { !($0["elements"] as? [Any] ?? []).isEmpty || $0["anim"] is [String: Any] }
    }
}

extension Velin {
    static func klicAnimace(_ id: String) -> String { "hokej-kluziste-" + id }
    func stahniAnimace(_ p: PlanTreninku) async {
        for id in Set(p.radky.compactMap { Cviceni.proRadek($0, cviceni.data ?? [])?.id }) where Uloziste.nacti(Velin.klicAnimace(id)) == nil {
            if let d = try? await spojeni?.volej("GET", "api/velin/hokej/cviceni/\(cast(id))", nil) { Uloziste.uloz(Velin.klicAnimace(id), d) }
        }
    }
}

private struct PrehravacKluziste: View {
    let rink: [String: Any]
    private enum Stav { case chysta, jede(Animace.Model), jenNakres(Animace.Model?, String) }
    @State private var stav = Stav.chysta
    @State private var t = 0.0
    @State private var od: (kdy: Date, t: Double)?
    @State private var rychlost = 1.0
    @State private var jenNakres = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch stav {
            case .chysta:
                Hriste(rink: rink, model: nil, t: nil)
                HStack(spacing: 10) { ProgressView(); Text("Chystám animaci…").font(.footnote).foregroundStyle(Barva.slabsi) }
            case .jenNakres(let m, let proc):
                Hriste(rink: rink, model: m, t: nil)
                Label(proc, systemImage: "info.circle").font(.subheadline).foregroundStyle(Barva.pozor).fixedSize(horizontal: false, vertical: true)
            case .jede(let m):
                TimelineView(.animation(paused: od == nil)) { kdy in
                    let ted = cas(m, kdy.date)
                    VStack(spacing: 12) {
                        Hriste(rink: rink, model: m, t: jenNakres ? nil : ted)
                        if !jenNakres { ovladani(m, ted) }
                    }
                    .onChange(of: ted >= m.T) { _, konec in if konec, od != nil { t = m.T; od = nil } }
                }
                Toggle("Jen nákres", isOn: $jenNakres).toggleStyle(Prepinac()).onChange(of: jenNakres) { _, _ in zastav(m) }
            }
        }
        .task { await priprav() }
    }

    private func priprav() async {
        let r = rink
        let vysledek: Stav = await Task.detached(priority: .userInitiated) {
            do {
                let m = try Animace.sestav(Animace.cti(r))
                if m.akce.isEmpty { return Stav.jenNakres(nil, "V nákresu nejsou trasy, není co přehrát.") }
                let k = Animace.zkontroluj(m)
                if !k.ok { return Stav.jenNakres(m.cviceni.ze_stareho ? nil : m, "Animaci nepouštím, kontrola našla chybu: " + k.chyby.prefix(2).joined(separator: "; ") + ".") }
                return Stav.jede(m)
            } catch { return Stav.jenNakres(nil, "Animaci z tohohle nákresu nejde sestavit.") }
        }.value
        stav = vysledek
    }

    private func cas(_ m: Animace.Model, _ ted: Date) -> Double {
        guard let od else { return t }
        return min(m.T, max(0, od.t + ted.timeIntervalSince(od.kdy) * rychlost))
    }
    private func zastav(_ m: Animace.Model) { t = cas(m, Date()); od = nil }
    private func krok(_ m: Animace.Model, _ dopredu: Bool) {
        zastav(m)
        t = dopredu ? m.kroky.first { $0 > t + 0.02 } ?? m.T : m.kroky.last { $0 < t - 0.02 } ?? 0
    }

    private func ovladani(_ m: Animace.Model, _ ted: Double) -> some View {
        VStack(spacing: 10) {
            Slider(value: Binding(get: { ted }, set: { t = $0; od = nil }), in: 0...m.T).tint(Barva.text)
                .accessibilityLabel("Čas").accessibilityValue(String(format: "%.0f z %.0f sekund", ted, m.T))
            HStack(spacing: 14) {
                tlacitko("backward.frame.fill", "Krok zpět") { krok(m, false) }
                Button {
                    if od != nil { zastav(m) } else { if t >= m.T - 0.01 { t = 0 }; od = (Date(), t) }
                } label: { Image(systemName: od == nil ? "play.fill" : "pause.fill").font(.system(size: 24, weight: .bold)).foregroundStyle(Barva.naBarve).frame(maxWidth: .infinity, minHeight: 56).background(Barva.hlavni, in: Capsule()) }
                    .buttonStyle(Stisk()).accessibilityLabel(od == nil ? "Pustit" : "Pauza")
                tlacitko("forward.frame.fill", "Krok vpřed") { krok(m, true) }
            }
            Picker("Rychlost", selection: Binding(get: { rychlost }, set: { n in if od != nil { let x = cas(m, Date()); od = (Date(), x) }; rychlost = n })) {
                Text("0,25×").tag(0.25); Text("0,5×").tag(0.5); Text("1×").tag(1.0); Text("2×").tag(2.0)
            }.pickerStyle(.segmented)
        }
    }
    private func tlacitko(_ znak: String, _ nazev: String, _ co: @escaping () -> Void) -> some View {
        Button(action: co) { Image(systemName: znak).font(.system(size: 20, weight: .semibold)).foregroundStyle(Barva.text).frame(width: 64, height: 56).background(Barva.plocha2, in: Capsule()) }.buttonStyle(Stisk()).accessibilityLabel(nazev)
    }
}

private struct Hriste: View {
    let rink: [String: Any]
    let model: Animace.Model?
    let t: Double?
    private var pulka: Bool { rink["rinkType"] as? String == "half" }
    private var sirka: Double { pulka ? 440 : Animace.sirka }

    var body: some View {
        Canvas { g, velikost in
            let m = velikost.width / sirka
            g.scaleBy(x: m, y: m)
            plocha(&g)
            if let model { animace(&g, model) } else { nakres(&g) }
        }
        .aspectRatio(sirka / Animace.vyska, contentMode: .fit)
        .accessibilityElement().accessibilityLabel(t == nil ? "Nákres cvičení" : "Animace cvičení")
    }


    private static func barva(_ h: String?, _ jinak: Color = Color(red: 0.07, green: 0.07, blue: 0.07)) -> Color {
        guard let h, h.hasPrefix("#"), h.count == 7, let v = UInt32(h.dropFirst(), radix: 16) else { return jinak }
        return Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
    private static let cervena = barva("#d6453f"), modra = barva("#1d6fd6"), cerna = barva("#111111"), kuzel = barva("#e0833f")
    private static func p(_ b: Animace.Bod) -> CGPoint { CGPoint(x: b.x, y: b.y) }
    private static func kruh(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
    private static func cara(_ a: Animace.Bod, _ b: Animace.Bod) -> Path { var x = Path(); x.move(to: p(a)); x.addLine(to: p(b)); return x }
    private static func lomena(_ body: [Animace.Bod]) -> Path { var x = Path(); x.addLines(body.map(p)); return x }

    private func plocha(_ g: inout GraphicsContext) {
        let W = sirka, H = Animace.vyska, gx = 26.0, modraX = pulka ? W * 0.6 : W * 0.32
        let obrys = Path(roundedRect: CGRect(x: 1.5, y: 1.5, width: W - 3, height: H - 3), cornerRadius: pulka ? 26 : 52)
        g.fill(obrys, with: .color(Self.barva("#eef6fc")))
        func sloupek(_ x: Double, _ b: Color) { g.fill(Path(CGRect(x: x - 2, y: 2, width: 4, height: H - 4)), with: .color(b)) }
        sloupek(modraX, Self.modra)
        if !pulka {
            sloupek(W / 2, Self.cervena); sloupek(W - modraX, Self.modra)
            g.stroke(Self.kruh(W / 2, H / 2, 58), with: .color(Self.cervena), lineWidth: 2); g.fill(Self.kruh(W / 2, H / 2, 4), with: .color(Self.cervena))
        }
        for x in pulka ? [gx + 82] : [gx + 82, W - gx - 82] {
            for y in [H * 0.25, H * 0.75] { g.stroke(Self.kruh(x, y, 40), with: .color(Self.cervena), lineWidth: 2); g.fill(Self.kruh(x, y, 4), with: .color(Self.cervena)) }
        }
        func branka(_ x: Double, _ smer: Double) {
            let bx = smer > 0 ? x - 8 : x - 30
            let uzemi = Path(roundedRect: CGRect(x: bx, y: H / 2 - 30, width: 38, height: 60), cornerRadius: 14)
            g.fill(uzemi, with: .color(Self.barva("#d3e9f8"))); g.stroke(uzemi, with: .color(Self.cervena), lineWidth: 2)
            g.fill(Path(CGRect(x: x - 1, y: H / 2 - 40, width: 3, height: 80)), with: .color(Self.cervena))
            var sit = Path(); sit.move(to: CGPoint(x: x, y: H / 2 - 13)); sit.addLine(to: CGPoint(x: x - 11 * smer, y: H / 2 - 13)); sit.addLine(to: CGPoint(x: x - 11 * smer, y: H / 2 + 13)); sit.addLine(to: CGPoint(x: x, y: H / 2 + 13))
            g.fill(sit, with: .color(.white)); g.stroke(sit, with: .color(Self.barva("#c0392b")), lineWidth: 3)
        }
        branka(gx, 1); if !pulka { branka(W - gx, -1) }
        g.stroke(obrys, with: .color(Self.barva("#1b3a5c")), lineWidth: 3)
    }


    private static func prevzorkuj(_ body: [Animace.Bod], _ krok: Double) -> [Animace.Bod] {
        guard var a = body.first else { return [] }
        var ven = [a], zbytek = 0.0
        for b in body.dropFirst() {
            let usek = Animace.vzdalenost(a, b); var t = krok - zbytek
            while t <= usek, usek > 0 { ven.append(Animace.Bod(a.x + (b.x - a.x) * t / usek, a.y + (b.y - a.y) * t / usek)); t += krok }
            zbytek = usek - (t - krok); a = b
        }
        if ven.last != body.last { ven.append(body[body.count - 1]) }
        return ven
    }
    private static func normala(_ b: [Animace.Bod], _ i: Int) -> Animace.Bod {
        let a = b[max(0, i - 1)], c = b[min(b.count - 1, i + 1)], dx = c.x - a.x, dy = c.y - a.y, h = hypot(dx, dy), l = h == 0 ? 1 : h
        return Animace.Bod(-dy / l, dx / l)
    }
    private static func uhelKonce(_ b: [Animace.Bod]) -> Double {
        let e = b[b.count - 1], a = b.dropLast().last { Animace.vzdalenost($0, e) > 6 } ?? b[0]
        return atan2(e.y - a.y, e.x - a.x)
    }
    private static func sipka(_ g: inout GraphicsContext, _ e: Animace.Bod, _ u: Double, _ b: Color, _ v: Double = 9) {
        var x = Path(); x.move(to: p(e))
        for a in [u + .pi * 0.85, u - .pi * 0.85] { x.addLine(to: CGPoint(x: e.x + v * cos(a), y: e.y + v * sin(a))) }
        x.closeSubpath(); g.fill(x, with: .color(b))
    }
    private func trasa(_ g: inout GraphicsContext, _ body: [Animace.Bod], _ druh: Animace.Druh, _ barva: Color, _ konec: String) {
        guard body.count > 1 else { return }
        let w = 2.4, styl = StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round), u = Self.uhelKonce(body), e = body[body.count - 1]
        let shader = GraphicsContext.Shading.color(barva)
        switch druh {
        case .skate: g.stroke(Self.lomena(body), with: shader, style: styl)
        case .pass: g.stroke(Self.lomena(body), with: shader, style: StrokeStyle(lineWidth: w, lineCap: .round, dash: [9, 6]))
        case .backward:
            let r = Self.prevzorkuj(body, 1)
            let ven = r.indices.map { i -> Animace.Bod in
                let n = Self.normala(r, i), f = Double(i) / 1.7, utlum = min(1, Double(r.count - 1 - i) / 8), tx = -n.y, ty = n.x
                return Animace.Bod(r[i].x + (n.x * sin(f) * 5 - tx * cos(f) * 4) * utlum, r[i].y + (n.y * sin(f) * 5 - ty * cos(f) * 4) * utlum)
            }
            g.stroke(Self.lomena(ven), with: shader, style: StrokeStyle(lineWidth: w * 0.85, lineCap: .round, lineJoin: .round))
        case .lateral, .lateralPuck:
            if druh == .lateralPuck { g.stroke(Self.lomena(body), with: shader, lineWidth: w) }
            let r = Self.prevzorkuj(body, 6)
            for i in r.indices.dropLast() { let n = Self.normala(r, i); g.stroke(Self.cara(Animace.Bod(r[i].x - n.x * 6, r[i].y - n.y * 6), Animace.Bod(r[i].x + n.x * 6, r[i].y + n.y * 6)), with: shader, lineWidth: w * 0.8) }
            if druh == .lateral { Self.sipka(&g, e, u, barva, 10); return }
        case .carry:
            let r = Self.prevzorkuj(body, 3)
            let vlna = r.indices.map { i -> Animace.Bod in let n = Self.normala(r, i), k = sin(Double(i) * 3 / 11 * .pi) * 4.5 * min(1, Double(r.count - 1 - i) / 4); return Animace.Bod(r[i].x + n.x * k, r[i].y + n.y * k) }
            g.stroke(Self.lomena(vlna), with: shader, style: styl)
        case .shot:
            let r = Self.prevzorkuj(body, 4)
            for strana in [-1.0, 1.0] {
                let o = r.indices.map { i -> Animace.Bod in let n = Self.normala(r, i); return Animace.Bod(r[i].x + n.x * 3 * strana, r[i].y + n.y * 3 * strana) }
                g.stroke(Self.lomena(Array(o.dropLast(2))), with: shader, lineWidth: w * 0.8)
            }
            Self.sipka(&g, e, u, barva, 13); return
        }
        let nx = -sin(u), ny = cos(u)
        if konec == "arrow" { Self.sipka(&g, e, u, barva) }
        if konec == "check" || konec == "stop" {
            for d in konec == "stop" ? [0.0, -5] : [0.0] {
                let c = Animace.Bod(e.x + cos(u) * d, e.y + sin(u) * d)
                g.stroke(Self.cara(Animace.Bod(c.x - nx * 8, c.y - ny * 8), Animace.Bod(c.x + nx * 8, c.y + ny * 8)), with: shader, lineWidth: w)
            }
        }
    }


    private func znacka(_ g: inout GraphicsContext, _ x: Double, _ y: Double, _ role: String, _ barva: String?, _ popis: String?) {
        let t = popis.flatMap { $0.count <= 2 ? $0 : nil }
        func text(_ s: String, _ b: Color, _ ty: Double) { g.draw(Text(s).font(.system(size: 13, weight: .bold)).foregroundColor(b), at: CGPoint(x: x, y: ty)) }
        switch role {
        case "T": let k = Self.kruh(x, y, 11); g.fill(k, with: .color(.white)); g.stroke(k, with: .color(Self.cerna), lineWidth: 2); text("T", Self.cerna, y)
        case "G":
            let r = Path(roundedRect: CGRect(x: x - 8, y: y - 9, width: 16, height: 18), cornerRadius: 5)
            g.fill(r, with: .color(.white)); g.stroke(r, with: .color(Self.cerna), lineWidth: 2); text("B", Self.cerna, y)
        case "D":
            var d = Path(); d.move(to: CGPoint(x: x, y: y - 13)); d.addLine(to: CGPoint(x: x + 12, y: y + 9)); d.addLine(to: CGPoint(x: x - 12, y: y + 9)); d.closeSubpath()
            g.fill(d, with: .color(Self.barva(barva, Self.modra))); g.stroke(d, with: .color(.white), lineWidth: 2); if let t { text(t, .white, y + 1) }
        default: let k = Self.kruh(x, y, 11); g.fill(k, with: .color(Self.barva(barva, Self.cervena))); g.stroke(k, with: .color(.white), lineWidth: 2); if let t { text(t, .white, y) }
        }
    }
    private func puk(_ g: inout GraphicsContext, _ b: Animace.Bod, _ r: Double = 6) {
        let k = Self.kruh(b.x, b.y, r); g.fill(k, with: .color(Self.cerna)); if r > 5 { g.stroke(k, with: .color(.white), lineWidth: 1.5) }
    }
    private func kuzely(_ g: inout GraphicsContext, _ kde: [Animace.Bod]) {
        for c in kde {
            var d = Path(); d.move(to: CGPoint(x: c.x, y: c.y - 7)); d.addLine(to: CGPoint(x: c.x + 6, y: c.y + 5)); d.addLine(to: CGPoint(x: c.x - 6, y: c.y + 5)); d.closeSubpath()
            g.fill(d, with: .color(Self.kuzel)); g.stroke(d, with: .color(Self.barva("#7a4313")), lineWidth: 1.5)
        }
    }


    private func nakres(_ g: inout GraphicsContext) {
        let els = rink["elements"] as? [[String: Any]] ?? []
        for e in els where e["kind"] as? String == "route" {
            let cara = e["lineType"] as? String
            let druh: Animace.Druh = cara == "pass" ? .pass : cara == "shot" ? .shot : .skate
            trasa(&g, Animace.dvojice(e["points"]), druh, Self.barva(e["color"] as? String), e["freehand"] as? Bool == true ? "none" : "arrow")
        }
        for e in els {
            guard let x = Animace.cislo(e["x"]), let y = Animace.cislo(e["y"]) else { continue }
            switch e["kind"] as? String {
            case "player": znacka(&g, x, y, "F", e["color"] as? String, nil)
            case "cone": kuzely(&g, [Animace.Bod(x, y)])
            case "puck": puk(&g, Animace.Bod(x, y), 4.5)
            default: break
            }
        }
    }

    private func animace(_ g: inout GraphicsContext, _ m: Animace.Model) {
        let S = Animace.stav(m, t ?? 0)
        kuzely(&g, m.cviceni.kuzely)
        for a in m.akce where !a.auto {
            if t == nil && !a.nakres { continue }
            var kryti = 1.0
            if let t {
                let orez = { (x: Double) in max(0, min(1, x)) }, konec = a.t0 + (a.dur ?? 0)
                let o: Double = t < a.t0 ? 0.45 + 0.55 * orez((t - a.t0 + 0.2) / 0.2) : t > konec ? 1 - 0.78 * orez((t - konec) / 0.2) : 1
                let r = min(1, t / 0.3); kryti = a.nakres ? 1 + (o - 1) * r : o * r
            }
            let p = m.hraci[a.who]!, barva = p.role == "T" || p.role == "G" ? Self.cerna : Self.barva(p.barva)
            var v = g; v.opacity = kryti
            if !a.full.isEmpty { if a.full.count > 1, a.delka >= 4 { trasa(&v, a.full, a.typ, barva, a.konec ?? "arrow") } }
            else if !a.typ.pohyb {
                var od = a.od, kam = a.kam
                if a.typ == .pass { let d = max(Animace.vzdalenost(od, kam), 1), ux = (kam.x - od.x) / d, uy = (kam.y - od.y) / d; od = Animace.Bod(od.x + ux * 6, od.y + uy * 6); kam = Animace.Bod(kam.x - ux * 10, kam.y - uy * 10) }
                trasa(&v, [od, kam], a.typ, barva, "arrow")
            }
        }
        for k in S.puky where k.stav == .branka || k.stav == .lezi { puk(&g, k.pos) }
        for (id, s) in S.hraci {
            let p = m.hraci[id]!
            if p.role == "T" { continue }
            let k = p.role == "G" ? 18.0 : 30.0, f = s.face
            g.stroke(Self.cara(Animace.Bod(s.pos.x + f.x * 8, s.pos.y + f.y * 8), Animace.Bod(s.pos.x + f.x * k - f.y * 3, s.pos.y + f.y * k + f.x * 3)), with: .color(Self.cerna), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        for k in S.puky where k.stav == .drzi { puk(&g, k.pos) }
        for (id, s) in S.hraci { let p = m.hraci[id]!; znacka(&g, s.pos.x, s.pos.y, p.role, p.barva, p.popis) }
        for k in S.puky where k.stav == .let_ { puk(&g, k.pos) }
    }
}
