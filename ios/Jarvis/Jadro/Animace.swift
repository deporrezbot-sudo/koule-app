import Foundation

enum Animace {
    struct Bod: Equatable {
        var x: Double, y: Double
        init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    }
    static func vzdalenost(_ a: Bod, _ b: Bod) -> Double { hypot(a.x - b.x, a.y - b.y) }

    static let sirka = 880.0, vyska = 374.0, roh = 52.0, modra = 598.4
    static let brankaP = Bod(857, 187), brankaL = Bod(23, 187)
    static let polomer = 11.0, hokejka = 28.0, otaceni = 6.0

    enum Druh: String { case skate, carry, backward, lateral, lateralPuck, pass, shot
        var rychlost: Double { switch self { case .skate: return 100; case .carry: return 88; case .backward: return 70; case .lateral: return 55; case .lateralPuck: return 50; case .pass: return 240; case .shot: return 420 } }
        var pohyb: Bool { self != .pass && self != .shot }
        var bocni: Bool { self == .lateral || self == .lateralPuck }
    }

    struct Hrac {
        var id: String
        var role: String
        var barva: String?
        var x: Double
        var y: Double
        var popis: String?
        var smer: Bod?
        var face: Bod?
    }
    struct Puk {
        var id: String?
        var drzi: String?
        var x: Double
        var y: Double
    }

    final class Akce {
        var id = "", who = "", typ = Druh.skate
        var start: Double?, after: String?, with: String?, to: String?, puk: String?, goal: String?, endWith: String?
        var delay = 0.0, dur: Double?, durFix: Double?, speed = 1.0, aim = 0.0, endOffset = 0.0
        var target: Bod?, faceTo: Bod?, trasa: [Bod]?
        var smooth = true, endWithEnd = false, konec: String?, nakres = true
        var idx = 0, auto = false, autoG: String?, aimY: Double?
        var t0 = 0.0, t1 = 0.0, ei = true, eo = true, kratky = false
        var pm: Akce?, ep: (v0: Double, b: Double, ao: Double)?
        var full: [Bod] = [] { didSet { useky = zip(full, full.dropFirst()).map { vzdalenost($0, $1) }; delka = useky.reduce(0, +) } }
        private(set) var useky: [Double] = [], delka = 0.0
        var od = Bod(0, 0), kam = Bod(0, 0), pukRes: String?, pukId: String?
    }

    struct Cviceni {
        var pulka = false
        var hraci: [Hrac] = [], puky: [Puk] = [], kuzely: [Bod] = [], akce: [[String: Any]] = [], ofsajd = false
        var ze_stareho = false
    }

    enum Chyba: Error, Equatable { case cyklus(String), neznamy(String), vadne(String) }


    static func cislo(_ a: Any?) -> Double? { if let n = a as? NSNumber { return n.doubleValue.isFinite ? n.doubleValue : nil }; return a as? Double }
    static func bod(_ a: Any?) -> Bod? { guard let p = a as? [Any], p.count >= 2, let x = cislo(p[0]), let y = cislo(p[1]) else { return nil }; return Bod(x, y) }
    private static func trasaZ(_ a: Any?) -> [Bod]? { (a as? [Any]).map { $0.compactMap(bod) }.flatMap { $0.isEmpty ? nil : $0 } }

    static func cti(_ rink: [String: Any]) throws -> Cviceni {
        guard let a = rink["anim"] as? [String: Any] else { return zeStareho(rink) }
        guard cislo(a["version"]) == 1, let hr = a["players"] as? [[String: Any]], let ak = a["actions"] as? [[String: Any]] else { throw Chyba.vadne("neznámý formát animace") }
        var c = Cviceni(); c.pulka = rink["rinkType"] as? String == "half"; c.akce = ak; c.ofsajd = a["ofsajd"] as? Bool ?? false
        c.hraci = try hr.map { p in
            guard let id = p["id"] as? String, let x = cislo(p["x"]), let y = cislo(p["y"]) else { throw Chyba.vadne("hráč bez id nebo polohy") }
            return Hrac(id: id, role: p["role"] as? String ?? "F", barva: p["team"] as? String, x: x, y: y, popis: p["label"] as? String, smer: bod(p["dir"]), face: bod(p["face"]))
        }
        c.puky = (a["pucks"] as? [[String: Any]] ?? []).map { Puk(id: $0["id"] as? String, drzi: $0["holder"] as? String, x: cislo($0["x"]) ?? 0, y: cislo($0["y"]) ?? 0) }
        c.kuzely = (a["cones"] as? [Any] ?? []).compactMap(bod)
        return c
    }

    private static func ctiAkci(_ d: [String: Any], _ i: Int) throws -> Akce {
        let a = Akce()
        a.id = d["id"] as? String ?? "a\(i)"; a.idx = i
        guard let who = d["who"] as? String, let t = (d["type"] as? String).flatMap(Druh.init) else { throw Chyba.vadne("akce \(a.id): chybí hráč nebo neznámý druh") }
        a.who = who; a.typ = t
        a.start = cislo(d["start"]); a.after = d["after"] as? String; a.with = d["with"] as? String; a.to = d["to"] as? String; a.puk = d["puck"] as? String; a.goal = d["goal"] as? String; a.endWith = d["endWith"] as? String
        a.delay = cislo(d["delay"]) ?? 0; a.dur = cislo(d["dur"]); a.durFix = cislo(d["durFix"]); a.speed = cislo(d["speed"]).flatMap { $0 > 0 ? $0 : nil } ?? 1; a.aim = cislo(d["aim"]) ?? 0; a.endOffset = cislo(d["endOffset"]) ?? 0
        a.target = bod(d["target"]); a.faceTo = bod(d["faceTo"]); a.trasa = trasaZ(d["path"])
        a.smooth = d["smooth"] as? Bool ?? true; a.endWithEnd = d["endWithEnd"] as? Bool ?? false; a.konec = d["end"] as? String; a.nakres = d["nakres"] as? Bool ?? true
        if t.pohyb, a.trasa == nil { throw Chyba.vadne("akce \(a.id): pohyb bez trasy") }
        return a
    }


    static func delka(_ p: [Bod]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + vzdalenost($1.0, $1.1) } }
    private static func naTrase(_ p: [Bod], _ useky: [Double], _ L: Double, _ f: Double) -> (pt: Bod, dir: Bod) {
        if L == 0 || p.count < 2 { return (p.first ?? Bod(0, 0), Bod(1, 0)) }
        var chci = f * L
        for i in 1..<p.count {
            let d = useky[i - 1]
            if chci <= d || i == p.count - 1 {
                let k = d != 0 ? min(1, chci / d) : 0, dx = p[i].x - p[i - 1].x, dy = p[i].y - p[i - 1].y, l = hypot(dx, dy), n = l == 0 ? 1 : l
                return (Bod(p[i - 1].x + dx * k, p[i - 1].y + dy * k), Bod(dx / n, dy / n))
            }
            chci -= d
        }
        return (p[p.count - 1], Bod(1, 0))
    }
    static func bodNa(_ p: [Bod], _ f: Double) -> (pt: Bod, dir: Bod) { let u = zip(p, p.dropFirst()).map { vzdalenost($0, $1) }; return naTrase(p, u, u.reduce(0, +), f) }
    private static func naTrase(_ a: Akce, _ f: Double) -> (pt: Bod, dir: Bod) { naTrase(a.full, a.useky, a.delka, f) }
    private static func tecna(_ a: Akce, _ f: Double) -> Bod {
        let L = a.delka == 0 ? 1 : a.delka, d = min(0.5, 8 / L)
        let x = naTrase(a, max(0, f - d)).pt, y = naTrase(a, min(1, f + d)).pt
        let dx = y.x - x.x, dy = y.y - x.y, l = hypot(dx, dy)
        return l > 1e-6 ? Bod(dx / l, dy / l) : naTrase(a, f).dir
    }
    static func vyhlad(_ p: [Bod], _ kolik: Int = 2) -> [Bod] {
        if p.count < 3 { return p }
        var q = p
        for _ in 0..<kolik {
            var r = [q[0]]
            for i in 0..<(q.count - 1) {
                let a = q[i], b = q[i + 1]
                r.append(Bod(a.x * 0.75 + b.x * 0.25, a.y * 0.75 + b.y * 0.25)); r.append(Bod(a.x * 0.25 + b.x * 0.75, a.y * 0.25 + b.y * 0.75))
            }
            r.append(q[q.count - 1]); q = r
        }
        return q
    }
    static func vzdalenostOdUsecky(_ p: Bod, _ a: Bod, _ b: Bod) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy
        if l2 == 0 { return vzdalenost(p, a) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2))
        return vzdalenost(p, Bod(a.x + t * dx, a.y + t * dy))
    }
    static func zjednodus(_ p: [Bod], _ eps: Double) -> [Bod] {
        if p.count < 3 { return p }
        let a = p[0], b = p[p.count - 1]; var md = 0.0, mi = 0
        for i in 1..<(p.count - 1) { let d = vzdalenostOdUsecky(p[i], a, b); if d > md { md = d; mi = i } }
        if md > eps { return zjednodus(Array(p[0...mi]), eps).dropLast() + zjednodus(Array(p[mi...]), eps) }
        return [a, b]
    }


    private static func uvolneni(_ a: Akce) -> (ai: Double, ao: Double) {
        if a.autoG != nil || a.kratky { return (0.45, 0.45) }
        if a.auto { return (0.9, 0.9) }
        let zaklad = a.typ.bocni ? 0.3 : 0.12, d = (a.dur ?? 0) == 0 ? 1 : a.dur!
        let ao = min(0.45, max(zaklad, 0.35 / d))
        var ai = min(0.45, max(zaklad, 0.9 / d)); ai = min(ai, a.eo ? 0.4 - ao : 0.2)
        return (max(zaklad, a.eo ? ao : zaklad, ai), ao)
    }
    private static func prof(_ u: Double, _ v0: Double, _ b: Double, _ ao: Double) -> Double {
        let v = (1 - v0 * b / 2) / (1 - b / 2 - ao / 2)
        if u < b { return v0 * u + (v - v0) * u * u / (2 * b) }
        let f1 = (v0 + v) * b / 2
        if u <= 1 - ao { return f1 + v * (u - b) }
        let w = 1 - u; return 1 - v * w * w / (2 * ao)
    }
    private static func profV(_ v0: Double, _ b: Double, _ ao: Double) -> Double { (1 - v0 * b / 2) / (1 - b / 2 - ao / 2) }
    private static func ep(_ a: Akce) -> (v0: Double, b: Double, ao: Double)? {
        if let e = a.ep { return e }
        guard !a.ei, let pm = a.pm, !pm.full.isEmpty, !a.full.isEmpty, !a.auto, a.autoG == nil else { return nil }
        let aoE = uvolneni(a).ao, ao = a.eo ? aoE : 0, L = a.delka == 0 ? 1 : a.delka, d = (a.dur ?? 0) == 0 ? 1 : a.dur!
        let naKonci: Double
        if let e = ep(pm) { naKonci = profV(e.v0, e.b, 0) } else { naKonci = pm.ei ? 1 / (1 - uvolneni(pm).ai / 2) : 1 }
        let vin = naKonci * pm.delka / ((pm.dur ?? 0) == 0 ? 1 : pm.dur!)
        let b = min(0.5, 0.3 / d, max(0.02, 0.9 - ao))
        a.ep = (min(3, vin * d / L), b, ao)
        return a.ep
    }
    private static func ease(_ u: Double, _ ei: Bool, _ eo: Bool, _ a: Double, _ ao: Double) -> Double {
        if ei && eo {
            let v = 1 / (1 - a / 2 - ao / 2)
            if u < a { return v * u * u / (2 * a) }
            if u > 1 - ao { return 1 - v * (1 - u) * (1 - u) / (2 * ao) }
            return v * (u - a / 2)
        }
        let D = 1 - a / 2
        if ei { return u < a ? (u * u) / (2 * a) / D : (a / 2 + (u - a)) / D }
        if eo { return 1 - ease(1 - u, true, false, ao, ao) }
        return u
    }


    struct Udalost { var t: Double, drzi: String?, misto: Bod?, vBrance: Bool = false, let_: Akce?; var poradi: Int }
    struct StopaPuku { var id: String, udalosti: [Udalost] }
    struct Model {
        var cviceni: Cviceni
        var hraci: [String: Hrac] = [:]
        var poradi: [String] = []
        var akce: [Akce] = [], podle: [String: Akce] = [:], stopy: [String: [Akce]] = [:]
        var puky: [StopaPuku] = [], chybyPuku: [String] = []
        var T = 0.0, kroky: [Double] = []
    }

    static func sestav(_ c: Cviceni) throws -> Model {
        var m = Model(cviceni: c)
        for p in c.hraci { if m.hraci[p.id] == nil { m.poradi.append(p.id) }; m.hraci[p.id] = p }
        var akce = try c.akce.enumerated().map { try ctiAkci($0.element, $0.offset) }
        func pridej(_ a: Akce) { a.idx = akce.count; akce.append(a) }
        for r in akce where !r.typ.pohyb {
            let pred = akce.contains { $0.id == r.after && $0.who == r.who && $0.typ.pohyb }
            let dal = akce.contains { $0.who == r.who && $0.typ.pohyb && ($0.after == r.id || $0.with == r.id) }
            if pred && !dal { let a = Akce(); a.id = r.id + "_dojezd"; a.who = r.who; a.typ = .skate; a.after = r.id; a.auto = true; a.konec = "none"; pridej(a) }
        }
        for s in akce.filter({ $0.typ == .shot && $0.target == nil }) {
            let gx = s.goal == "L" ? brankaL.x : brankaP.x
            guard let g = c.hraci.first(where: { $0.role == "G" && abs($0.x - gx) < 45 }), !akce.contains(where: { $0.who == g.id && $0.typ == .lateral && $0.with == s.id }) else { continue }
            let a = Akce(); a.id = s.id + "_brankar"; a.who = g.id; a.typ = .lateral; a.with = s.id; a.delay = -0.7; a.endWith = s.id; a.endOffset = 0.1; a.autoG = s.id; a.konec = "none"; a.auto = true; a.smooth = false; pridej(a)
        }
        for a in akce { m.podle[a.id] = a }
        var posledni: [String: String] = [:]
        for a in akce { if a.start == nil, a.after == nil, a.with == nil, let p = posledni[a.who] { a.after = p }; posledni[a.who] = a.id }
        for a in akce {
            a.dur = a.dur ?? 0.6
            guard m.hraci[a.who] != nil else { throw Chyba.neznamy("Akce \(a.id): neznámý hráč \(a.who)") }
            if let t = a.to, m.hraci[t] == nil { throw Chyba.neznamy("Akce \(a.id): neznámý příjemce \(t)") }
        }
        m.akce = akce
        var predchozi: Model?
        for _ in 0..<6 {
            var memo: [String: Double] = [:], zasobnik = Set<String>()
            func t0(_ a: Akce) throws -> Double {
                if let t = memo[a.id] { return t }
                if zasobnik.contains(a.id) { throw Chyba.cyklus("Cyklus v navázání u " + a.id) }
                zasobnik.insert(a.id)
                var t = 0.0
                let ref = a.after.flatMap { m.podle[$0] }
                if let s = a.start { t = s }
                else if let ref, a.typ.pohyb, !ref.typ.pohyb, ref.who == a.who { t = try t0(ref) }
                else if let after = a.after { guard let ref else { throw Chyba.vadne("akce \(a.id): navazuje na neznámou \(after)") }; t = try t0(ref) + (ref.dur ?? 0.6) }
                else if let w = a.with { guard let x = m.podle[w] else { throw Chyba.vadne("akce \(a.id): neznámá \(w)") }; t = try t0(x) }
                t += a.delay
                memo[a.id] = t
                return t
            }
            for a in akce { a.t0 = try t0(a) }
            var stopy: [String: [Akce]] = [:], kde: [String: Bod] = [:], minuly: [String: Akce] = [:]
            for id in m.poradi { stopy[id] = []; kde[id] = Bod(m.hraci[id]!.x, m.hraci[id]!.y) }
            let pohyby = akce.filter { $0.typ.pohyb }.sorted { $0.t0 != $1.t0 ? $0.t0 < $1.t0 : $0.idx < $1.idx }
            for a in pohyby {
                let pm = minuly[a.who]; a.pm = pm; a.ep = nil
                if let pm, a.t0 < pm.t1 { a.t0 = pm.t1 }
                a.ei = !(pm.map { a.t0 - $0.t1 < 0.05 && ($0.typ == .backward) == (a.typ == .backward) } ?? false); pm?.eo = a.ei
                a.eo = true; minuly[a.who] = a
                let c0 = kde[a.who]!
                if let g = a.autoG {
                    let s = m.podle[g]!
                    let strelec = predchozi.map { hul($0, s.who, s.t0) } ?? c0
                    let dy = strelec.y - vyska / 2, sd: Double = abs(dy) < 12 ? -1 : (dy > 0 ? 1 : -1)
                    a.aimY = sd * 8; a.trasa = [c0, Bod(c0.x, vyska / 2 - sd * 16)]; a.faceTo = strelec; a.durFix = nil
                } else if a.auto {
                    let dir = pm.map { naTrase($0, 0.999).dir } ?? Bod(1, 0); var L = 45.0
                    func volno(_ q: Bod) -> Bool { vHristi(q, polomer + 2) && c.hraci.allSatisfy { $0.role != "G" || vzdalenost(q, Bod($0.x, $0.y)) > 62 } }
                    while L > 5 && !volno(Bod(c0.x + dir.x * L, c0.y + dir.y * L)) { L -= 5 }
                    a.trasa = [c0, Bod(c0.x + dir.x * L, c0.y + dir.y * L)]; a.durFix = L / (Druh.carry.rychlost * (1 - 0.45)); a.smooth = false
                }
                var p = a.trasa ?? [c0]
                if vzdalenost(p[0], c0) > 3 { p.insert(c0, at: 0) } else { p[0] = c0 }
                if let pm, !a.ei, p.count > 1 {
                    let d0 = naTrase(pm, 0.999).dir, dx = p[1].x - p[0].x, dy = p[1].y - p[0].y, h = hypot(dx, dy), l1 = h == 0 ? 1 : h
                    if (d0.x * dx + d0.y * dy) / l1 < 0.8 {
                        let R = min(60, l1 * 0.7), k = Bod(c0.x + d0.x * R, c0.y + d0.y * R), e = p[1]
                        var oblouk: [Bod] = []
                        for i in 1..<12 {
                            let u = Double(i) / 12
                            oblouk.append(Bod((1 - u) * (1 - u) * c0.x + 2 * u * (1 - u) * k.x + u * u * e.x, (1 - u) * (1 - u) * c0.y + 2 * u * (1 - u) * k.y + u * u * e.y))
                        }
                        p.insert(contentsOf: oblouk, at: 1)
                    }
                }
                a.full = a.smooth ? vyhlad(p, 3) : p
                var dur = a.durFix ?? (a.delka / (a.typ.rychlost * a.speed))
                a.kratky = (dur < 1 || a.delka < 80) && a.durFix == nil && a.endWith == nil
                if a.kratky { dur = max(0.7, dur * 1.4) }
                if let w = a.endWith, let e = m.podle[w] { dur = max(a.delka / (a.typ.rychlost * 1.3), (a.endWithEnd ? e.t0 + (e.dur ?? 0.6) : e.t0) + a.endOffset - a.t0) }
                a.dur = dur; a.t1 = a.t0 + dur
                stopy[a.who]!.append(a); kde[a.who] = a.full[a.full.count - 1]
            }
            m.stopy = stopy
            let lety = akce.filter { !$0.typ.pohyb }.sorted { $0.t0 != $1.t0 ? $0.t0 < $1.t0 : $0.idx < $1.idx }
            var klice: [String] = [], drzi: [String: String] = [:]
            for pk in c.puky { let k = pk.id ?? "undefined"; if !klice.contains(k) { klice.append(k) }; drzi[k] = pk.drzi }
            for a in lety {
                let pid = a.puk ?? klice.first { drzi[$0] == a.who }
                a.pukRes = pid
                if let pid { if !klice.contains(pid) { klice.append(pid) }; drzi[pid] = a.typ == .pass ? a.to : nil }
            }
            for a in akce where !a.typ.pohyb {
                let od = drzeni(m, a.who, a.t0, a.pukRes), kam = cil(m, a, a.t0 + (a.dur ?? 0.6))
                let dur = a.durFix ?? max(a.typ == .shot ? 0.25 : 0.18, vzdalenost(od, kam) / (a.typ.rychlost * a.speed))
                a.dur = dur; a.t1 = a.t0 + dur; a.od = od; a.kam = cil(m, a, a.t1)
            }
            predchozi = m
        }
        for a in akce { a.ep = nil }
        m.T = max(0.5, akce.map { $0.t0 + ($0.dur ?? 0) }.max() ?? 0) + 0.6
        postavPuky(&m)
        m.kroky = Set(akce.map { ($0.t0 * 1000).rounded() / 1000 }).sorted()
        return m
    }

    private static func cil(_ m: Model, _ a: Akce, _ t: Double) -> Bod {
        if let c = a.target { return c }
        if a.typ == .shot {
            let g = a.goal == "L" ? brankaL : brankaP, gk = m.akce.first { $0.autoG == a.id }
            return Bod(g.x + (a.goal == "L" ? -5 : 5), g.y + (gk?.aimY ?? a.aim))
        }
        if let to = a.to { return drzeni(m, to, t, a.pukRes) }
        return hul(m, a.who, t)
    }

    private struct Poloha { var pos: Bod, dir: Bod, face: Bod, jede: Akce? }
    private static func hruba(_ m: Model, _ id: String, _ t: Double) -> Poloha {
        let p = m.hraci[id]!, tr = m.stopy[id] ?? []
        var pos = Bod(p.x, p.y), dir = p.smer ?? Bod(1, 0), jede: Akce?
        for a in tr {
            if t < a.t0 { break }
            if t <= a.t1 {
                let dur = a.dur ?? 0, u = dur != 0 ? (t - a.t0) / dur : 1, uu = max(0, min(1, u))
                let f: Double
                if let e = ep(a) { f = prof(uu, e.v0, e.b, e.ao) } else { let q = uvolneni(a); f = ease(uu, a.ei, a.eo, q.ai, q.ao) }
                pos = naTrase(a, f).pt; dir = tecna(a, f); jede = a; break
            }
            pos = a.full[a.full.count - 1]; dir = naTrase(a, 0.999).dir
        }
        func k(_ c: Bod) -> Bod { let dx = c.x - pos.x, dy = c.y - pos.y, h = hypot(dx, dy), l = h == 0 ? 1 : h; return Bod(dx / l, dy / l) }
        if p.role == "G" {
            let akt = jede ?? tr.last { $0.t1 < t }
            if let akt, let c = akt.faceTo, t > akt.t0 - 0.01 { return Poloha(pos: pos, dir: dir, face: k(c), jede: jede) }
            return Poloha(pos: pos, dir: dir, face: p.face ?? Bod(1, 0), jede: jede)
        }
        var face = dir
        if let j = jede, j.typ == .backward { face = Bod(-dir.x, -dir.y) }
        if jede == nil {
            let la = tr.last { $0.t1 < t }
            if let la, let c = la.faceTo { return Poloha(pos: pos, dir: dir, face: k(c), jede: nil) }
            if let la, la.typ == .backward { face = Bod(-dir.x, -dir.y) }
            if la == nil { face = p.face ?? tr.first.map { naTrase($0, 0.02).dir } ?? face }
        }
        return Poloha(pos: pos, dir: dir, face: face, jede: jede)
    }

    struct StavHrace { var pos: Bod, face: Bod, jede: Akce? }
    static func hrac(_ m: Model, _ id: String, _ t: Double) -> StavHrace {
        let s = hruba(m, id, t), dt = 1.0 / 120, N = 132, alfa = 40.0
        var uhel: Double?, w = 0.0
        var k = N
        while k >= 0 {
            let tt = t - Double(k) * dt
            if tt >= 0 {
                let r = k == 0 ? s : hruba(m, id, tt), cilovy = atan2(r.face.y, r.face.x)
                if let u = uhel {
                    var d = cilovy - u
                    while d > .pi { d -= 2 * .pi }
                    while d < -.pi { d += 2 * .pi }
                    let wmax = r.jede?.typ == .carry ? 3.5 : otaceni
                    let chci = (d > 0 ? 1.0 : d < 0 ? -1.0 : 0) * min(wmax, (2 * alfa * abs(d)).squareRoot(), abs(d) / dt)
                    w += max(-alfa * dt, min(alfa * dt, chci - w)); uhel = u + w * dt
                } else { uhel = cilovy }
            }
            k -= 1
        }
        let face = uhel.map { Bod(cos($0), sin($0)) } ?? s.face
        return StavHrace(pos: s.pos, face: face, jede: s.jede)
    }
    private static func hul(_ m: Model, _ id: String, _ t: Double) -> Bod {
        let s = hrac(m, id, t), k = m.hraci[id]!.role == "G" ? 16 : hokejka
        return Bod(s.pos.x + s.face.x * k, s.pos.y + s.face.y * k)
    }
    private static func drzeni(_ m: Model, _ id: String, _ t: Double, _ puk: String?) -> Bod {
        if m.hraci[id]!.role != "T" { return hul(m, id, t) }
        let i = max(0, m.cviceni.puky.firstIndex { $0.id == puk } ?? -1), s = hrac(m, id, t)
        return Bod(s.pos.x, s.pos.y + (i % 2 != 0 ? -17 : 17))
    }


    private static func udalost(_ pk: StopaPuku, _ t: Double) -> Udalost {
        var e = pk.udalosti[0]
        for x in pk.udalosti where x.t <= t + 1e-6 { e = x }
        return e
    }
    private static func postavPuky(_ m: inout Model) {
        var puky = m.cviceni.puky.enumerated().map { i, p in
            StopaPuku(id: p.id ?? "p\(i)", udalosti: [Udalost(t: -1, drzi: p.drzi, misto: p.drzi != nil ? nil : Bod(p.x, p.y), let_: nil, poradi: 0)])
        }
        var chyby: [String] = []
        let lety = m.akce.filter { !$0.typ.pohyb }.sorted { $0.t0 != $1.t0 ? $0.t0 < $1.t0 : $0.idx < $1.idx }
        for a in lety {
            let i = a.puk != nil ? puky.firstIndex { $0.id == a.puk } : puky.firstIndex { udalost($0, a.t0).drzi == a.who }
            guard let i, udalost(puky[i], a.t0).drzi == a.who else {
                chyby.append("\(a.typ == .pass ? "Přihrávka" : "Střela") \(a.id): hráč \(a.who) v čase \(String(format: "%.1f", a.t0)) s nemá puk"); continue
            }
            a.pukId = puky[i].id
            puky[i].udalosti.append(Udalost(t: a.t0, drzi: nil, misto: nil, let_: a, poradi: puky[i].udalosti.count))
            if a.typ == .pass, let to = a.to { puky[i].udalosti.append(Udalost(t: a.t1, drzi: to, misto: nil, let_: nil, poradi: puky[i].udalosti.count)) }
            else { puky[i].udalosti.append(Udalost(t: a.t1, drzi: nil, misto: a.kam, vBrance: a.typ == .shot, let_: nil, poradi: puky[i].udalosti.count)) }
        }
        for a in m.akce where a.typ == .carry {
            if puky.contains(where: { udalost($0, a.t0 + 0.01).drzi == a.who }) { continue }
            let st = hrac(m, a.who, a.t0).pos
            let i = puky.firstIndex { p in let e = udalost(p, a.t0); return e.drzi == nil && e.let_ == nil && !e.vBrance && e.misto.map { vzdalenost($0, st) < 30 } == true }
            if let i {
                puky[i].udalosti.append(Udalost(t: a.t0, drzi: a.who, misto: nil, let_: nil, poradi: puky[i].udalosti.count))
                puky[i].udalosti.sort { $0.t != $1.t ? $0.t < $1.t : $0.poradi < $1.poradi }
            } else { chyby.append("Vedení puku \(a.id): hráč \(a.who) v čase \(String(format: "%.1f", a.t0)) s nemá puk") }
        }
        m.puky = puky; m.chybyPuku = chyby
    }

    enum StavPuku: String { case drzi, let_ = "let", branka, lezi }
    struct Kotouc { var id: String, pos: Bod, stav: StavPuku, akce: Akce? }
    private static func puk(_ m: Model, _ pk: StopaPuku, _ t: Double) -> Kotouc {
        let e = udalost(pk, t)
        if let a = e.let_ {
            let u = max(0, min(1, (t - a.t0) / (a.dur ?? 1))), k = a.typ == .shot ? u : 1 - pow(1 - u, 1.2)
            return Kotouc(id: pk.id, pos: Bod(a.od.x + (a.kam.x - a.od.x) * k, a.od.y + (a.kam.y - a.od.y) * k), stav: .let_, akce: a)
        }
        if let d = e.drzi { return Kotouc(id: pk.id, pos: drzeni(m, d, t, pk.id), stav: .drzi, akce: nil) }
        return Kotouc(id: pk.id, pos: e.misto ?? Bod(0, 0), stav: e.vBrance ? .branka : .lezi, akce: nil)
    }

    struct Stav { var hraci: [(id: String, stav: StavHrace)], puky: [Kotouc] }
    static func stav(_ m: Model, _ t: Double) -> Stav {
        Stav(hraci: m.poradi.map { ($0, hrac(m, $0, t)) }, puky: m.puky.map { puk(m, $0, t) })
    }


    static func vHristi(_ p: Bod, _ okraj: Double = 0) -> Bool {
        if p.x < okraj || p.y < okraj || p.x > sirka - okraj || p.y > vyska - okraj { return false }
        let cx = p.x < roh ? roh : p.x > sirka - roh ? sirka - roh : p.x, cy = p.y < roh ? roh : p.y > vyska - roh ? vyska - roh : p.y
        return hypot(p.x - cx, p.y - cy) <= roh - okraj + 0.01
    }

    struct Kontrola { var chyby: [String], varovani: [String]; var ok: Bool { chyby.isEmpty } }
    static func zkontroluj(_ m: Model) -> Kontrola {
        var chyby = m.chybyPuku, varovani: [String] = [], videno = Set<String>()
        func jednou(_ k: String) -> Bool { videno.insert(k).inserted }
        let ids = m.poradi, dt = 0.04
        let vsechny = m.cviceni.hraci.map(\.id)
        var uz = Set<String>()
        for id in vsechny where vsechny.filter({ $0 == id }).count > 1 && uz.insert(id).inserted { chyby.append("Dva hráči mají stejné id \(id)") }
        for id in ids { let tr = m.stopy[id] ?? []; for i in tr.indices.dropFirst() where tr[i].t0 < tr[i - 1].t1 - 1e-6 { chyby.append("Hráč \(id): pohyby \(tr[i - 1].id) a \(tr[i].id) se překrývají") } }
        func f1(_ t: Double) -> String { String(format: "%.1f", t) }
        var t = 0.0
        while t <= m.T {
            if Task.isCancelled { break }
            let S = stav(m, t)
            for i in ids.indices {
                let a = S.hraci[i].stav
                if !vHristi(a.pos, polomer - 3), jednou("r" + ids[i]) { chyby.append("Hráč \(ids[i]) v čase \(f1(t)) s je mimo hřiště") }
                for j in (i + 1)..<max(i + 1, ids.count) {
                    let b = S.hraci[j].stav, d = vzdalenost(a.pos, b.pos)
                    if d < 2 * polomer - 4, a.jede != nil || b.jede != nil, jednou(ids[i] + "|" + ids[j]) { chyby.append("Hráči \(ids[i]) a \(ids[j]) jedou skrz sebe v čase \(f1(t)) s (vzdálenost \(String(format: "%.0f", d)) px)") }
                }
            }
            for pk in S.puky {
                if !pk.pos.x.isFinite { chyby.append("Puk \(pk.id) v čase \(f1(t)) s nemá polohu") }
                else if !vHristi(pk.pos, -12), jednou("p" + pk.id) { chyby.append("Puk \(pk.id) v čase \(f1(t)) s je mimo hřiště") }
                guard pk.stav == .let_, let by = pk.akce else { continue }
                for (id, s) in S.hraci where id != by.who && id != by.to {
                    let d = vzdalenost(s.pos, pk.pos), f = s.face, dTip = vzdalenost(Bod(s.pos.x + f.x * 30, s.pos.y + f.y * 30), pk.pos), role = m.hraci[id]!.role
                    if role != "G", role != "T", dTip < 12, jednou("h" + by.id + id) { chyby.append("Puk z akce \(by.id) letí přes hokejku hráče \(id) (\(f1(t)) s)") }
                    if role == "G", by.typ == .shot, d < polomer + 4 || vzdalenost(Bod(s.pos.x + f.x * 16, s.pos.y + f.y * 16), pk.pos) < 8, jednou("g" + by.id) { chyby.append("Střela \(by.id) letí skrz brankáře (\(f1(t)) s) – miř do volného rohu") }
                    if d < polomer - 1, role != "G", jednou("x" + by.id + id) { varovani.append("Puk z akce \(by.id) letí přes hráče \(id) (\(f1(t)) s)") }
                }
            }
            t += dt
        }
        if m.cviceni.ofsajd {
            for pk in m.puky {
                guard let h0 = pk.udalosti[0].drzi, let tym = m.hraci[h0] else { continue }
                var tp: Double?
                var x = 0.0
                while x <= m.T { if puk(m, pk, x).pos.x - 7 > modra + 2 { tp = x; break }; x += 0.02 }
                guard let tp, puk(m, pk, 0).pos.x <= modra else { continue }
                for id in ids {
                    let p = m.hraci[id]!
                    if p.barva != tym.barva || p.role != "F" || p.x > modra { continue }
                    var u = 0.0
                    while u < tp - 0.02 {
                        if hrac(m, id, u).pos.x - polomer > modra + 2 { chyby.append("Ofsajd: hráč \(id) je v pásmu (\(f1(u)) s) dřív než puk (\(f1(tp)) s)"); break }
                        u += 0.02
                    }
                }
            }
        }
        return Kontrola(chyby: chyby, varovani: varovani)
    }


    static let barvaCervena = "#e5342a", barvaModra = "#1d6fd6"
    static func dvojice(_ a: Any?) -> [Bod] {
        let c = (a as? [Any])?.compactMap(cislo) ?? []
        return stride(from: 0, to: c.count - 1, by: 2).map { Bod(c[$0], c[$0 + 1]) }
    }
    static func zeStareho(_ rink: [String: Any]) -> Cviceni {
        let els = rink["elements"] as? [[String: Any]] ?? []
        var c = Cviceni(); c.pulka = rink["rinkType"] as? String == "half"; c.ze_stareho = true
        var n = 0
        var puky: [(Puk, lezi: Bool)] = []
        for e in els {
            let x = cislo(e["x"]), y = cislo(e["y"])
            guard let x, let y else { continue }
            switch e["kind"] as? String {
            case "player":
                let dx = 440 - x, dy = 187 - y, h = hypot(dx, dy), l = h == 0 ? 1 : h
                n += 1; c.hraci.append(Hrac(id: "H\(n)", role: "F", barva: e["color"] as? String, x: x, y: y, popis: nil, smer: nil, face: Bod(dx / l, dy / l)))
            case "cone": c.kuzely.append(Bod(x, y))
            case "puck": puky.append((Puk(id: nil, drzi: nil, x: x, y: y), true))
            default: break
            }
        }
        var pos: [String: Bod] = [:]; for p in c.hraci { pos[p.id] = Bod(p.x, p.y) }
        func nejblizsi(_ pt: Bod, _ maxD: Double = 40) -> String? {
            var best: String?, bd = maxD
            for p in c.hraci { let d = vzdalenost(pos[p.id]!, pt); if d < bd { bd = d; best = p.id } }
            return best
        }
        var drzi: [String: Bool] = [:], akce: [[String: Any]] = []
        func pole(_ b: Bod) -> [Any] { [b.x, b.y] }
        for e in els where e["kind"] as? String == "route" {
            var pts = dvojice(e["points"])
            if pts.count < 2 { continue }
            var who = nejblizsi(pts[0])
            if who == nil {
                n += 1; who = "H\(n)"
                c.hraci.append(Hrac(id: who!, role: "F", barva: e["color"] as? String, x: pts[0].x, y: pts[0].y, popis: nil, smer: nil, face: nil)); pos[who!] = pts[0]
            }
            let w = who!, typ = e["lineType"] as? String ?? "skate"
            var a: [String: Any] = ["id": "r\(akce.count)", "who": w, "type": typ == "pass" || typ == "shot" ? typ : "skate"]
            if typ == "pass" || typ == "shot" {
                if drzi[w] != true { puky.append((Puk(id: nil, drzi: w, x: 0, y: 0), false)); drzi[w] = true }
                let to = typ == "pass" ? nejblizsi(pts[pts.count - 1], 45) : nil
                if let to, to != w { a["to"] = to; drzi[w] = false; drzi[to] = true } else { a["target"] = pole(pts[pts.count - 1]); drzi[w] = false }
            } else {
                let volne = e["freehand"] as? Bool ?? false
                pos[w] = pts[pts.count - 1]
                if volne { pts = zjednodus(pts, 4) }
                a["path"] = pts.map(pole); a["end"] = volne ? "none" : "arrow"; a["smooth"] = !volne
            }
            akce.append(a)
        }
        for i in akce.indices.dropFirst() { akce[i]["after"] = akce[i - 1]["id"] }
        if !akce.isEmpty { akce[0]["start"] = 0.0 }
        for i in puky.indices where puky[i].lezi {
            let p = puky[i].0
            if let h = c.hraci.first(where: { vzdalenost(Bod($0.x, $0.y), Bod(p.x, p.y)) < 25 }) { puky[i].0.drzi = h.id }
        }
        c.puky = puky.map(\.0); c.akce = akce
        return c
    }
}
