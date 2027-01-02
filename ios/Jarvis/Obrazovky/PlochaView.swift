import SwiftUI

struct PlochaView: View {
    let otevri: (String) -> Void
    @Environment(Velin.self) var v
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    @Environment(\.scenePhase) private var faze
    @State private var prace: Plocha?
    @State private var nahled: Plocha?
    @State private var tah: Tah?
    @State private var bod = CGPoint.zero
    @State private var strana = 0
    @State private var zamer: Zamer?
    @State private var casovac: Task<Void, Never>?
    @State private var doSlozky: String?
    @State private var slozka: String?
    @State private var knihovna = false
    @State private var naPlose = UzNaPlose()
    @State private var ubratSlozku: NaPlose?
    @State private var schovanaKarta = false
    @State private var pusteno = Date.distantPast
    @State private var stisk: (od: Date, vUprave: Bool)?
    @State private var konecDrzeni = Date.distantPast
    @GestureState private var drzeno: Drzeno?
    @GestureState(wrappedValue: 0, resetTransaction: Transaction(animation: .snappy(duration: 0.34))) private var posun: CGFloat
    private struct Tah: Equatable { var p: NaPlose, zaklad: Plocha, uchop: CGSize }
    private struct Drzeno: Equatable { var id: String, zvednuto: Bool }
    private enum Zamer: Equatable { case strana(Int), cil(Plocha.Cil), slozka(String) }

    private var uprava: Bool { prace != nil }
    @State private var rozmer = CGSize(width: 390, height: 600)
    private var miry: Miry { Miry(rozmer, ubytek) }
    private var ubytek: CGFloat { rozhodni ? PruhRozhodni.vyska + 10 : 0 }
    private var rozhodni: Bool { !uprava && PruhRozhodni.je(v) }
    private struct Miry {
        var w: CGFloat, h: CGFloat, radku: Int
        var okraj: CGFloat { 16 }
        var bunka: CGFloat { (w - 2 * okraj) / 4 }
        static var pevna: CGFloat {
            let o = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.windows.first }.first?.safeAreaInsets ?? UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
            return UIScreen.main.bounds.height - o.top - o.bottom - 44 - 28 - 69
        }
        init(_ g: CGSize, _ ubytek: CGFloat) { let c = Self.pevna, p = c - ubytek; w = max(280, g.width); h = g.height > p * 0.9 ? min(g.height, p * 1.05) : p; radku = max(3, min(6, Int(c / 95))) }
        var vyska: CGFloat { min(h / CGFloat(radku), 118) }
        var ikona: CGFloat { min(68, bunka * 0.7, vyska - 30) }
        func stred(_ m: Plocha.Misto, _ p: NaPlose) -> CGPoint { CGPoint(x: okraj + (CGFloat(m.x) + CGFloat(p.sloupcu) / 2) * bunka, y: (CGFloat(m.y) + CGFloat(p.radku) / 2) * vyska) }
        func velikost(_ p: NaPlose) -> CGSize { p.widget ? CGSize(width: CGFloat(p.sloupcu) * bunka - (bunka - ikona), height: 2 * vyska - 34) : CGSize(width: bunka, height: vyska) }
    }
    private struct Kus: Identifiable { var p: NaPlose, s: Int, m: Plocha.Misto; var id: String { p.id } }

    var body: some View {
        VStack(spacing: 0) {
            nahore.frame(height: 44).padding(.horizontal, 20)
            if rozhodni { PruhRozhodni().padding(.horizontal, 16).padding(.top, 2).padding(.bottom, 8).transition(.opacity) }
            GeometryReader { g in
                let m = Miry(g.size, ubytek)
                let p = ukazana(m), k = kusy(p, m)
                Color.clear.onChange(of: g.size, initial: true) { _, x in rozmer = x }.allowsHitTesting(false)
                ZStack(alignment: .topLeading) {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { if uprava { hotovo() } }
                        .onLongPressGesture(minimumDuration: 0.5) { zacni() }
                    ZStack(alignment: .topLeading) {
                        ForEach(k) { x in kus(x, m) }
                    }.frame(width: m.w, height: m.h, alignment: .topLeading).offset(x: -CGFloat(strana) * m.w + posun)
                }
                .coordinateSpace(name: "plocha")
                .simultaneousGesture(listovani(m, pocet(p)))
                .onChange(of: drzeno?.zvednuto == true) { _, je in if !je { stisk = nil; pust(m) } }
                .onChange(of: strana >= pocet(p) - 1, initial: true) { _, k in v.plochaNaKonci = k }
                .onChange(of: uprava || slozka != nil, initial: true) { _, z in v.plochaZaneprazdnena = z }
                .onChange(of: v.plochaNaPosledni) { strana = max(0, pocet(p) - 1) }
                .onChange(of: p.vse, initial: true) { naPlose.nastav(p) }
                .onChange(of: pocet(p), initial: true) { _, n in pocetStran = n; if tah == nil, strana >= n { withAnimation(.snappy) { strana = max(0, n - 1) } } }
                .overlay(alignment: .bottom) { karty }
                .overlay { if let s = slozka, let x = p.kde(s).map({ p.stranky[$0.s][$0.i] }) { otevrenaSlozka(x, m) } }
            }
            tecky.frame(height: 28)
        }
        .allowsHitTesting(!knihovna)
        .background {
            ListMimo(otevreno: $knihovna) {
                Knihovna(uz: naPlose, v: v, pridej: { pridej($0, miry) }, vychozi: vychozi, zavri: { knihovna = false })
                    .overlay { Color.clear.allowsHitTesting(false).zakryt(list: true) }
                    .environment(\.locale, Locale(identifier: "cs_CZ")).environment(v).tint(Barva.akcent)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .confirmationDialog("Odebrat složku \(ubratSlozku?.nazev ?? "")?", isPresented: Binding(get: { ubratSlozku != nil }, set: { if !$0 { ubratSlozku = nil } }), titleVisibility: .visible) {
            Button("Odebrat i s tím, co v ní je", role: .destructive) { if let x = ubratSlozku { odeber(x.id) }; ubratSlozku = nil }; Button("Zpět", role: .cancel) { ubratSlozku = nil }
        } message: { Text("Věci zůstanou v knihovně pod plus.") }
        .sensoryFeedback(.selection, trigger: strana)
        .onAppear { HlidacStartu.spolecny.obsah(); if v.plocha == nil { v.nactiPlochu() } }
        .onDisappear { hotovo() }
        .onChange(of: faze) { _, f in if f == .active { if v.plocha == nil, prace == nil { v.nactiPlochu() } } }
        .onChange(of: v.zavriListy) { knihovna = false; slozka = nil; ubratSlozku = nil; hotovo() }
        .onChange(of: v.domuNahoru) { withAnimation(.snappy) { if slozka != nil { slozka = nil } else if uprava { hotovo() } else { strana = 0 } } }
    }

    private func ukazana(_ m: Miry) -> Plocha { (nahled ?? prace ?? v.plochaDomu).srovnana(radku: m.radku) }
    private func pocet(_ p: Plocha) -> Int { max(1, p.stranky.count + (uprava && p.stranky.last?.isEmpty == false ? 1 : 0)) }
    private func kusy(_ p: Plocha, _ m: Miry) -> [Kus] {
        var videno = Set<String>()
        return p.stranky.enumerated().flatMap { s, x in zip(x, Plocha.mista(x, radku: m.radku)).compactMap { a, b in b.flatMap { videno.insert(a.id).inserted ? Kus(p: a, s: s, m: $0) : nil } } }
    }
    private func kus(_ x: Kus, _ m: Miry) -> some View {
        let tazena = tah?.p.id == x.p.id, c = m.stred(x.m, x.p), vel = m.velikost(x.p), cil = doSlozky == x.p.id
        let misto = tazena ? CGPoint(x: bod.x + (tah?.uchop.width ?? 0) + CGFloat(strana) * m.w, y: bod.y + (tah?.uchop.height ?? 0)) : CGPoint(x: c.x + CGFloat(x.s) * m.w, y: c.y - (x.p.widget ? 9 : 0))
        return VecNaPlose(p: x.p, ikona: m.ikona, velikost: vel, uprava: uprava, cil: cil)
            .overlay(alignment: .topLeading) { if uprava, !tazena { minus(x.p, m) } }
            .modifier(Chveni(jede: uprava && !knihovna && !bezPohybu && !tazena, widget: x.p.widget, faze: Double(abs(x.p.id.hashValue % 100)) / 100))
            .scaleEffect(tazena ? 1.1 : drzeno?.id == x.p.id ? 0.94 : 1).opacity(tazena ? 0.9 : drzeno?.id == x.p.id && !uprava ? 0.75 : 1)
            .animation(.snappy(duration: 0.18), value: drzeno)
            .contentShape(Rectangle())
            .modifier(Stisky(drzeni: drzeni(x.p, m)) { if stisk == nil, Date().timeIntervalSince(konecDrzeni) > 0.25 { klepni(x.p) } })
            .accessibilityElement(children: .ignore).accessibilityLabel(VecNaPlose.nazev(x.p, v)).accessibilityValue(OdznakPlochy.slovy(x.p, v)).accessibilityAddTraits(.isButton)
            .accessibilityAction { klepni(x.p) }
            .accessibilityAction(named: uprava ? "Hotovo" : "Upravit plochu") { if uprava { hotovo() } else { zacni() } }
            .accessibilityAction(named: "Odebrat") { zacni(); if x.p.slozka { ubratSlozku = x.p } else { odeber(x.p.id) } }
            .accessibilityAction(named: "Posunout dopředu") { posunO(x.p, -1, m) }.accessibilityAction(named: "Posunout dozadu") { posunO(x.p, 1, m) }
            .accessibilityHidden(x.s != strana || slozka != nil)
            .position(misto).zIndex(tazena ? 10 : 0)
    }
    private func minus(_ p: NaPlose, _ m: Miry) -> some View {
        Button { if p.slozka { ubratSlozku = p } else { odeber(p.id) } } label: {
            Image(systemName: "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(.black.opacity(0.8)).frame(width: 24, height: 24).background(Color(white: 0.84), in: Circle()).shadow(color: .black.opacity(0.3), radius: 2, y: 1).frame(width: 40, height: 40).contentShape(Rectangle())
        }.buttonStyle(.plain).offset(x: p.widget ? -17 : (m.bunka - m.ikona) / 2 - 19, y: p.widget ? -17 : VecNaPlose.nad - 19)
    }

    private var nahore: some View {
        HStack {
            if uprava {
                Button { knihovna = true } label: { Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).frame(width: 54, height: 34).background(Barva.pruh, in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityLabel("Přidat na plochu")
                Spacer()
                Button { hotovo() } label: { Text("Hotovo").font(.system(size: 16, weight: .semibold)).padding(.horizontal, 17).frame(height: 34).background(Barva.pruh, in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk())
            } else {
                Color.clear.frame(width: 44, height: 44)
                Spacer()
                if let t = potiz {
                    Button { Task { await v.obnovPrehled() } } label: { Text(t).font(.footnote.weight(.medium)).lineLimit(1).padding(.horizontal, 14).frame(height: 30).background(Barva.pruh, in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityHint("Zkusí to znovu")
                    Spacer()
                }
                Button { zacni(); knihovna = true } label: { Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).frame(width: 34, height: 34).background(Barva.pruh, in: Circle()).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityLabel("Přidat na plochu")
            }
        }.foregroundStyle(Barva.text).transition(.opacity)
    }
    private var potiz: String? {
        if v.chybaServeru != nil { return "Server hlásí chybu" }
        if !v.spojeno { return v.zkuseno ? "Bez spojení, zkusit znovu" : "Připojuji se…" }
        return v.zastaveno ? "Agenti stojí" : nil
    }
    private var tecky: some View {
        let n = pocetStran
        return HStack(spacing: 9) { ForEach(0..<n, id: \.self) { i in Circle().fill(Barva.text.opacity(i == strana ? 1 : 0.32)).frame(width: 7.5, height: 7.5) } }
            .padding(.horizontal, 16).frame(maxHeight: .infinity).contentShape(Rectangle())
            .onTapGesture { withAnimation(.snappy) { strana = (strana + 1) % max(1, n) } }
            .opacity(n > 1 ? 1 : 0).animation(.snappy, value: strana)
            .accessibilityElement().accessibilityLabel("Stránka \(strana + 1) z \(n)").accessibilityHidden(n < 2)
            .accessibilityAdjustableAction { d in withAnimation(.snappy) { strana = min(n - 1, max(0, strana + (d == .increment ? 1 : -1))) } }
    }
    @State private var pocetStran = 1
    @ViewBuilder private var karty: some View {
        if !schovanaKarta, !uprava, v.obnova != nil || !v.cekajiciTelefony.isEmpty {
            VStack(spacing: 10) {
                if let x = v.obnova { Karta { KartaObnovy(x: x) } }
                ForEach(v.cekajiciTelefony) { t in Karta { KartaTelefonu(t: t) } }
            }
            .overlay(alignment: .topTrailing) { Button { withAnimation(.snappy) { schovanaKarta = true } } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Barva.text).frame(width: 30, height: 30).background(Barva.plocha2, in: Circle()).frame(width: 44, height: 44) }.buttonStyle(Stisk()).offset(x: 10, y: -14).accessibilityLabel("Schovat") }
            .padding(.horizontal, 16).transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func drzeni(_ p: NaPlose, _ m: Miry) -> some Gesture {
        LongPressGesture(minimumDuration: uprava ? Prst.zvednuti : Prst.podrzeni, maximumDistance: 12)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("plocha")))
            .updating($drzeno) { h, s, _ in
                switch h { case .first: s = Drzeno(id: p.id, zvednuto: false); case .second: s = Drzeno(id: p.id, zvednuto: true) }
            }
            .onChanged { h in
                guard case .second(true, let d) = h else { return }
                if stisk == nil { stisk = (Date(), uprava) }
                if !uprava { zacni() }
                guard let d else { return }
                if tah == nil {
                    guard Prst.pohnul(d) || !Prst.kratce(stisk) else { return }
                    zvedni(p, d.startLocation, m)
                }
                hybej(d.location, m)
            }
            .onEnded { h in
                var d: DragGesture.Value?; if case .second(_, let x) = h { d = x }
                let klep = tah == nil && !Prst.pohnul(d) && Prst.kratce(stisk)
                stisk = nil; konecDrzeni = Date()
                if klep { klepni(p) } else { pust(m) }
            }
    }
    private func listovani(_ m: Miry, _ n: Int) -> some Gesture {
        DragGesture(minimumDistance: 14, coordinateSpace: .named("plocha"))
            .updating($posun) { h, s, _ in
                guard tah == nil, slozka == nil, !knihovna, abs(h.translation.width) > abs(h.translation.height) || s != 0 else { return }
                let x = h.translation.width
                s = strana == 0 && x > 0 ? x / 3 : strana >= n - 1 && x < 0 ? (uprava ? x / 3 : 0) : x
            }
            .onEnded { h in
                guard tah == nil, slozka == nil, !knihovna, Date().timeIntervalSince(pusteno) > 0.3, abs(h.translation.width) > abs(h.translation.height) else { return }
                let o = h.predictedEndTranslation.width, k = o < -m.w * 0.4 ? 1 : o > m.w * 0.4 ? -1 : 0
                withAnimation(.snappy(duration: 0.34)) { strana = min(n - 1, max(0, strana + k)) }
            }
    }
    private func klepni(_ p: NaPlose) {
        guard slozka == nil else { return }
        if p.slozka { withAnimation(.snappy(duration: 0.28)) { slozka = p.id }; return }
        guard !uprava else { return }
        otevri(p.id)
    }
    private func zacni() {
        guard prace == nil else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        var p = v.plochaDomu; p.zname = Array(Set(p.zname + v.naPlochu)).sorted()
        withAnimation(.snappy) { prace = p }
    }
    private func hotovo() {
        guard prace != nil else { return }
        casovac?.cancel(); zamer = nil; doSlozky = nil
        withAnimation(.snappy) { tah = nil; nahled = nil; prace = nil; slozka = nil }
    }
    private func zapis(_ n: Plocha) { withAnimation(.snappy(duration: 0.3)) { prace = n }; v.plocha = n.uklizena() }
    private func odeber(_ id: String) { guard let p = prace else { return }; UIImpactFeedbackGenerator(style: .light).impactOccurred(); zapis(p.odebrano(id)) }
    private func pridej(_ x: NaPlose, _ m: Miry) {
        if prace == nil { zacni() }
        guard let p = prace else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let n = p.srovnana(radku: m.radku).pridano(x, strana: strana, radku: m.radku).srovnana(radku: m.radku)
        zapis(n)
        if let s = n.kde(x.id)?.s, s != strana { withAnimation(.snappy(duration: 0.34)) { strana = s } }
        guard x.widget else { return }
        knihovna = false
        if x.klic == "pocasi", PocasiStav.spolecny.mesto == nil { Task { try? await Task.sleep(for: .seconds(0.8)); otevri(x.id) } }
    }
    private func prejmenuj(_ id: String, _ t: String) {
        if let p = prace { zapis(p.uprava(id) { $0.nazev = t }); return }
        var p = v.plochaDomu; guard p.kde(id) != nil else { return }
        p.zname = Array(Set(p.zname + v.naPlochu)).sorted(); v.plocha = p.uprava(id) { $0.nazev = t }
    }
    private func vychozi() { knihovna = false; hotovo(); withAnimation(.snappy) { strana = 0; v.plocha = nil } }
    private func posunO(_ x: NaPlose, _ o: Int, _ m: Miry) {
        zacni()
        guard let p = prace?.srovnana(radku: m.radku) else { return }
        let vse = p.vse; guard let i = vse.firstIndex(where: { $0.id == x.id }), vse.indices.contains(i + o) else { return }
        zapis(p.bez(x.id).vlozeno(x, o < 0 ? .pred(vse[i + o].id) : .za(vse[i + o].id)).srovnana(radku: m.radku))
    }

    private func zvedni(_ p: NaPlose, _ b: CGPoint, _ m: Miry) {
        guard let pr = prace?.srovnana(radku: m.radku), let k = pr.kde(p.id), let misto = Plocha.mista(pr.stranky[k.s], radku: m.radku)[k.i] else { return }
        let c = m.stred(misto, p)
        bod = b
        tah = Tah(p: pr.stranky[k.s][k.i], zaklad: pr.bez(p.id), uchop: CGSize(width: c.x - b.x, height: c.y - b.y)); nahled = pr
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    private func hybej(_ b: CGPoint, _ m: Miry) {
        guard let t = tah else { return }
        bod = b
        let n = pocet(ukazana(m))
        if b.x < 22, strana > 0 { naplanuj(.strana(strana - 1), 0.5, m) }
        else if b.x > m.w - 22, strana < n - 1 { naplanuj(.strana(strana + 1), 0.5, m) }
        else { zamir(CGPoint(x: b.x + t.uchop.width - CGFloat(t.p.sloupcu - 1) / 2 * m.bunka, y: b.y + t.uchop.height - CGFloat(t.p.radku - 1) / 2 * m.vyska), t, m) }
    }
    private func zamir(_ b: CGPoint, _ t: Tah, _ m: Miry) {
        let p = ukazana(m), s = p.stranky.indices.contains(strana) ? p.stranky[strana] : []
        let x = min(3, max(0, Int((b.x - m.okraj) / m.bunka))), y = min(m.radku - 1, max(0, Int(b.y / m.vyska)))
        let pod = zip(s, Plocha.mista(s, radku: m.radku)).first { a, k in k.map { ($0.x..<$0.x + a.sloupcu).contains(x) && ($0.y..<$0.y + a.radku).contains(y) } ?? false }
        guard let (cil, k) = pod, let k else {
            if s.last?.id == t.p.id { zrusZamer() } else { naplanuj(.cil(.konec(strana)), 0.15, m) }
            return
        }
        if cil.id == t.p.id { zrusZamer(); return }
        let c = m.stred(k, cil), dx = b.x - c.x
        if !t.p.widget, !t.p.slozka, !cil.widget, abs(dx) < m.ikona * 0.3, abs(b.y - c.y) < m.ikona * 0.45 { naplanuj(.slozka(cil.id), 0.36, m) }
        else { naplanuj(.cil(dx < 0 ? .pred(cil.id) : .za(cil.id)), 0.16, m) }
    }
    private func zrusZamer() { casovac?.cancel(); zamer = nil; if doSlozky != nil { withAnimation(.snappy) { doSlozky = nil } } }
    private func naplanuj(_ z: Zamer, _ za: Double, _ m: Miry) {
        guard z != zamer else { return }
        casovac?.cancel(); zamer = z
        if doSlozky != nil { withAnimation(.snappy) { doSlozky = nil } }
        casovac = Task { @MainActor in
            try? await Task.sleep(for: .seconds(za))
            guard !Task.isCancelled, let t = tah, zamer == z else { return }
            switch z {
            case .cil(let c): withAnimation(.snappy(duration: 0.3)) { nahled = t.zaklad.vlozeno(t.p, c).srovnana(radku: m.radku) }; UISelectionFeedbackGenerator().selectionChanged()
            case .slozka(let id): withAnimation(.snappy(duration: 0.22)) { doSlozky = id }; UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            case .strana(let s):
                withAnimation(.snappy(duration: 0.34)) { strana = s }
                try? await Task.sleep(for: .seconds(0.45))
                if !Task.isCancelled, tah != nil { zamer = nil; hybej(bod, m) }
            }
        }
    }
    private func pust(_ m: Miry) {
        guard let t = tah else { return }
        casovac?.cancel(); pusteno = Date()
        var n = nahled ?? t.zaklad.vlozeno(t.p, .konec(strana))
        if let s = doSlozky { n = t.zaklad.vlozeno(t.p, .do_(s)) }
        else if case .cil(let c)? = zamer { n = t.zaklad.vlozeno(t.p, c) }
        else if case .slozka(let id)? = zamer { n = t.zaklad.vlozeno(t.p, .pred(id)) }
        if doSlozky == nil, n.kde(t.p.id)?.s != strana, zamer.map({ if case .cil = $0 { return false }; return true }) ?? true { n = t.zaklad.vlozeno(t.p, .konec(strana)) }
        zamer = nil
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.snappy(duration: 0.3)) { tah = nil; nahled = nil; doSlozky = nil }
        zapis(n.srovnana(radku: m.radku))
    }

    private func otevrenaSlozka(_ x: NaPlose, _ m: Miry) -> some View {
        SlozkaPlochy(x: x, ikona: m.ikona, uprava: uprava, zacni: zacni, zavri: { withAnimation(.snappy(duration: 0.25)) { slozka = nil } }, otevri: { id in otevri(id) },
                     prejmenuj: { t in prejmenuj(x.id, t) },
                     serad: { ids in if let p = prace { zapis(p.uprava(x.id) { $0.obsah = ids }) } },
                     ven: { id in if let p = prace { zapis(p.vyndano(id, ze: x.id).srovnana(radku: m.radku)) }; withAnimation(.snappy(duration: 0.25)) { slozka = nil } },
                     odeber: odeber)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
    }
}

private enum Prst {
    static let podrzeni = 0.5, zvednuti = 0.15
    static func kratce(_ s: (od: Date, vUprave: Bool)?) -> Bool { s.map { $0.vUprave && Date().timeIntervalSince($0.od) < 0.3 } ?? false }
    static func pohnul(_ d: DragGesture.Value?) -> Bool { d.map { hypot($0.translation.width, $0.translation.height) > 8 } ?? false }
}

private struct Stisky<G: Gesture>: ViewModifier {
    let drzeni: G, klep: () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        content.onTapGesture(perform: klep).simultaneousGesture(drzeni)
    }
}

private struct Chveni: ViewModifier {
    let jede: Bool, widget: Bool, faze: Double
    @State private var kyv = false
    private var pohyb: Animation {
        guard jede else { return .easeOut(duration: 0.12) }
        return kyv ? .easeInOut(duration: 0.139 + faze * 0.03).repeatForever(autoreverses: true) : .easeOut(duration: 0.06)
    }
    func body(content: Content) -> some View {
        let s = widget ? 0.5 : 1.7
        content.animation(pohyb) {
            $0.rotationEffect(.degrees(jede ? (kyv ? s : -s) : 0)).offset(y: jede ? (kyv ? 0.6 : -0.6) : 0)
        }
        .task(id: jede) {
            guard jede else { kyv = false; return }
            try? await Task.sleep(for: .milliseconds(60 + Int(faze * 120)))
            if !Task.isCancelled { kyv = true }
        }
    }
}

private struct SlozkaPlochy: View {
    let x: NaPlose, ikona: CGFloat, uprava: Bool
    let zacni: () -> Void, zavri: () -> Void, otevri: (String) -> Void, prejmenuj: (String) -> Void, serad: ([String]) -> Void, ven: (String) -> Void, odeber: (String) -> Void
    @Environment(Velin.self) var v
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    @State private var nazev = ""
    @State private var poradi: [String]?
    @State private var tazena: String?
    @State private var konecDrzeni = Date.distantPast
    @State private var bod = CGPoint.zero
    @FocusState private var pise: Bool
    @GestureState private var drzi = false
    private var ids: [String] { poradi ?? x.obsah ?? [] }
    private var sloupcu: Int { ids.count > 12 ? 4 : 3 }
    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width - 48, 360), bunka = (w - 24) / CGFloat(sloupcu), radku = max(1, (ids.count + sloupcu - 1) / sloupcu), vyska: CGFloat = min(ikona + 38, (g.size.height - 110) / CGFloat(radku))
            let h = CGFloat(radku) * vyska + 28
            ZStack {
                Color.black.opacity(0.62).ignoresSafeArea().padding(-60).contentShape(Rectangle()).onTapGesture { if pise { pise = false } else { uloz(); zavri() } }.accessibilityLabel("Zavřít složku").accessibilityAddTraits(.isButton)
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        TextField("Název složky", text: $nazev).focused($pise).multilineTextAlignment(.center).submitLabel(.done).onSubmit(uloz).accessibilityLabel("Název složky")
                        if pise, !nazev.isEmpty { Button { nazev = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Barva.slabsi).frame(width: 34, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel("Smazat název") }
                    }.font(.title3.weight(.semibold)).padding(.horizontal, 14).frame(width: w * 0.8, height: 48)
                        .background(Barva.plocha2.opacity(uprava || pise ? 1 : 0), in: RoundedRectangle(cornerRadius: 15, style: .continuous)).contentShape(Rectangle())
                        .simultaneousGesture(TapGesture().onEnded { pise = true }).animation(.snappy(duration: 0.2), value: pise)
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(ids.enumerated()), id: \.element) { i, id in
                            let t = tazena == id
                            VecNaPlose(p: NaPlose(id: id), ikona: min(ikona, vyska - 32), velikost: CGSize(width: bunka, height: vyska), uprava: uprava, cil: false)
                                .overlay(alignment: .topLeading) { if uprava, !t { Button { odeber(id) } label: { Image(systemName: "minus").font(.system(size: 12, weight: .heavy)).foregroundStyle(.black.opacity(0.8)).frame(width: 24, height: 24).background(Color(white: 0.84), in: Circle()).frame(width: 40, height: 40).contentShape(Rectangle()) }.buttonStyle(.plain).offset(x: (bunka - ikona) / 2 - 19, y: VecNaPlose.nad - 19) } }
                                .modifier(Chveni(jede: uprava && !bezPohybu && !t, widget: false, faze: Double(i) * 0.37))
                                .scaleEffect(t ? 1.1 : 1).contentShape(Rectangle())
                                .modifier(Stisky(drzeni: drzeni(id, bunka, vyska, w, h)) { if !uprava, !drzi, Date().timeIntervalSince(konecDrzeni) > 0.25 { otevri(id) } })
                                .accessibilityElement(children: .ignore).accessibilityLabel(DilDnes.nazev(id, v)).accessibilityValue(OdznakPlochy.slovy(NaPlose(id: id), v)).accessibilityAddTraits(.isButton).accessibilityAction { otevri(id) }
                                .accessibilityAction(named: "Vyndat na plochu") { zacni(); ven(id) }.accessibilityAction(named: "Odebrat") { zacni(); odeber(id) }
                                .position(t ? bod : CGPoint(x: 12 + (CGFloat(i % sloupcu) + 0.5) * bunka, y: 14 + (CGFloat(i / sloupcu) + 0.5) * vyska)).zIndex(t ? 5 : 0)
                        }
                    }.frame(width: w, height: h).background { RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Barva.plocha).overlay { RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(Barva.kartaOkraj, lineWidth: 1) } }
                        .coordinateSpace(name: "slozka")
                    if uprava { Text("Vytáhni ikonu ven a vrátí se na plochu.").font(.footnote).foregroundStyle(Barva.slabsi) }
                }.foregroundStyle(Barva.text)
            }.frame(width: g.size.width, height: g.size.height)
        }
        .onAppear { nazev = x.nazev ?? "Složka" }.onDisappear(perform: uloz)
        .onChange(of: pise) { _, p in if !p { uloz() } }
        .onChange(of: drzi) { _, d in if !d, tazena != nil { withAnimation(.snappy) { tazena = nil; poradi = nil } } }
        .accessibilityAction(.escape) { uloz(); zavri() }
    }
    private func uloz() { let t = nazev.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { nazev = x.nazev ?? "Složka" } else if t != x.nazev ?? "Složka" { prejmenuj(String(t.prefix(40))) } }
    private func drzeni(_ id: String, _ bunka: CGFloat, _ vyska: CGFloat, _ w: CGFloat, _ h: CGFloat) -> some Gesture {
        LongPressGesture(minimumDuration: uprava ? Prst.zvednuti : Prst.podrzeni, maximumDistance: 12)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("slozka")))
            .updating($drzi) { s, d, _ in if case .second = s { d = true } }
            .onChanged { s in
                guard case .second(true, let d) = s else { return }
                if !uprava { zacni() }
                guard let d else { return }
                if tazena == nil { tazena = id; poradi = x.obsah; UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                bod = d.location
                let i = Int((bod.y - 14) / vyska) * sloupcu + min(sloupcu - 1, max(0, Int((bod.x - 12) / bunka)))
                if var p = poradi, uvnitr(w, h, 0), let z = p.firstIndex(of: id), p.indices.contains(i), i != z { p.remove(at: z); p.insert(id, at: i); withAnimation(.snappy(duration: 0.28)) { poradi = p }; UISelectionFeedbackGenerator().selectionChanged() }
            }
            .onEnded { _ in
                konecDrzeni = Date()
                guard tazena == id else { return }
                let p = poradi, pryc = !uvnitr(w, h, 24)
                withAnimation(.snappy(duration: 0.28)) { tazena = nil; poradi = nil; if pryc { ven(id) } else if let p { serad(p) } }
            }

    }
    private func uvnitr(_ w: CGFloat, _ h: CGFloat, _ o: CGFloat) -> Bool { CGRect(x: -o, y: -o, width: w + 2 * o, height: h + 2 * o).contains(bod) }
}

