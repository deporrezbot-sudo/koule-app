import SwiftUI

struct SeznamRozhodnuti<Stav: View>: View {
    let veci: [Otazka]
    @Binding var najed: Int?
    let otevri: (String) async -> Void
    let video: (Otazka) -> Void
    @ViewBuilder let stav: Stav
    @Environment(Velin.self) var v
    @State private var pokyn: Pokyn?

    static func naTebe(_ v: Velin) -> [Pokyn] { v.pokynyZive ? (v.pokyny ?? []).filter { $0.stav == "na_tebe" && $0.coChce != nil } : [] }

    var body: some View {
        ScrollViewReader { s in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Rozhodni").font(.largeTitle.weight(.bold)).foregroundStyle(Barva.text).accessibilityAddTraits(.isHeader)
                        Text(bezSpojeni ? "Bez spojení, teď nejde odpovědět." : podtitul).font(.body).foregroundStyle(bezSpojeni ? Barva.pozor : Barva.slabsi).contentTransition(.numericText())
                    }.padding(.horizontal, 4).padding(.top, 12)
                    stav.padding(.horizontal, -16)
                    ForEach(veci) { o in
                        Group { if o.oVideu { KartaVidea(o: o) { if !v.otazkySePosunuly { video(o) } } } else { KartaOtazky(o: o, otevri: otevri) } }.geometryGroup().id(o.id).transition(.pribude)
                    }
                    pokyny
                    if v.vOkne > 0 { Label("Jen v okně na PC \((2...4).contains(v.vOkne) ? "čekají" : "čeká") \(Cesky.pocet(v.vOkne, "věc", "věci", "věcí")).", systemImage: "desktopcomputer").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.horizontal, 4).padding(.top, 6) }
                }
                .plynule(pri: veci.map(\.id)).padding(.horizontal, 16).padding(.bottom, 32)
            }
            .mask { Ztracena() }
            .scrollDismissesKeyboard(.interactively).refreshable { await v.obnovPrehled() }
            .task(id: najed) {
                guard let i = najed else { return }
                try? await Task.sleep(for: .milliseconds(150)); if Task.isCancelled { return }
                withAnimation(.snappy) { s.scrollTo(i, anchor: .top) }; najed = nil
            }
        }
        .sheet(item: $pokyn) { p in PokynyList(zacit: p.id) { _ in v.zalozka = .jarvis }.zakryt(list: true) }
        .onChange(of: v.zavriListy) { pokyn = nil }
        .onChange(of: veci.map(\.id)) { a, b in if !a.isEmpty, !b.starts(with: a) { v.zamkniKarty() } }
        .onChange(of: "\(v.cekajiRozhodnuti ?? "")\(v.zadosti.filter { $0.chyba != nil }.count)") { v.zamkniKarty() }
    }
    private var bezSpojeni: Bool { !v.spojeno && v.zkuseno }
    private var podtitul: String {
        let n = v.cekaNaTebe
        if n == 0 { return v.vOkneZname ? "Žádná otázka nečeká." : "Tady nic nečeká. Kolik čeká na PC, teď nevím." }
        return "\((2...4).contains(n) ? "Čekají" : "Čeká") na tebe \(Cesky.pocet(n, "věc", "věci", "věcí"))\(v.vOkne == 0 ? "" : veci.isEmpty ? ", jen v okně na PC" : ", z toho \(v.vOkne) jen na PC")."
    }
    @ViewBuilder private var pokyny: some View {
        let p = Self.naTebe(v)
        if !p.isEmpty {
            Text("Co chybí k tvým pokynům").font(.headline).foregroundStyle(Barva.text).padding(.horizontal, 4).padding(.top, 10).accessibilityAddTraits(.isHeader)
            ForEach(p) { x in
                Karta {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(Cesky.nelamat(Cesky.porrez(x.nazev))).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(2)
                        TextOdpovedi(text: Cesky.porrez(x.coChce ?? "")).font(.body.weight(.medium))
                        Button("Odpovědět") { pokyn = x }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 50)).disabled(!v.spojeno)
                            .accessibilityLabel("Odpovědět na \(Cesky.porrez(x.nazev))")
                    }
                }
            }
        }
    }
}

private struct Ztracena: View {
    var body: some View {
        VStack(spacing: 0) { Rectangle(); LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 20) }
            .overlay(alignment: .top) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 14).offset(y: -14) }
    }
}

struct HlavickaOtazky: View {
    let o: Otazka
    var vec: Vec?
    var projekt: String?
    @Environment(Velin.self) var v
    var body: some View {
        HStack(spacing: 10) {
            LogoVeci(vec: vec ?? (o.oKreditech ? Vec(znak: "creditcard") : .agent(o.agent)), strana: 36).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(Cesky.jmeno(o.agent)).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text)
                let radek = [projekt, o.cas.map { "čeká \(Cas.trvani($0, v.ted()))" }].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
                if !radek.isEmpty { Text(radek).font(.footnote).foregroundStyle(Barva.slabsi) }
            }
            Spacer(minLength: 0)
        }.accessibilityElement(children: .combine)
    }
}

private struct KartaVidea: View {
    let o: Otazka
    let otevri: () -> Void
    @Environment(Velin.self) var v
    @State var x: Vystup?
    var body: some View {
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                HlavickaOtazky(o: o, vec: x.map(Vec.vystup) ?? Vec(znak: "play.rectangle.fill"), projekt: x?.projekt)
                TextOdpovedi(text: o.text).font(.title3.weight(.semibold))
                if let id = o.vystupId { NahledOtazky(id: id, video: true) { otevri() } }
                Button(action: otevri) { Label("Podívat se a rozhodnout", systemImage: "play.fill") }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 50))
            }
        }
        .task(id: v.spojeno) {
            guard x == nil, v.spojeno, let id = o.vystupId, let n = try? await v.nacti("api/vystupy?id=\(v.cast(id))", uloz: false).pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == id }) else { return }
            withAnimation(.easeInOut(duration: 0.2)) { x = n }
        }
    }
}

struct NahledOtazky: View {
    let id: String
    var video = false
    let otevri: () async -> Void
    @Environment(Velin.self) var v
    @State private var obrazek: UIImage?
    @State private var otevira = false
    var body: some View {
        Button { guard !otevira else { return }; otevira = true; Task { await otevri(); otevira = false } } label: {
            Color.clear.frame(height: 176).frame(maxWidth: .infinity)
                .background {
                    if let obrazek { Image(uiImage: obrazek).resizable().scaledToFill().blur(radius: 24, opaque: true).overlay(Color.black.opacity(0.35)) } else { Barva.plocha2 }
                }
                .overlay {
                    if let obrazek { Image(uiImage: obrazek).resizable().scaledToFit() }
                    else if !video, !otevira { Image(systemName: "doc.text.image").font(.system(size: 34)).foregroundStyle(Barva.slabsi) }
                }
                .overlay {
                    if otevira { ProgressView().tint(.white).padding(14).background(.black.opacity(0.55), in: Circle()) }
                    else if video { Image(systemName: "play.fill").font(.system(size: 22, weight: .semibold)).foregroundStyle(.white).frame(width: 58, height: 58).background(.black.opacity(0.55), in: Circle()) }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !video { Label("Podívat se", systemImage: "eye").font(.footnote.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 7).background(.black.opacity(0.62), in: Capsule()).padding(10).dynamicTypeSize(...DynamicTypeSize.xxLarge) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)).contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(Stisk()).accessibilityLabel("Podívat se, o co jde").accessibilityHidden(video)
        .task(id: "\(v.spojeno)\(v.vystupyZmena)") {
            guard obrazek == nil, let s = v.spojeni, let d = try? await s.volej("GET", "api/vystupy/\(v.cast(id))/nahled", nil), let u = UIImage(data: d) else { return }
            let m = min(1, 900 / max(u.size.width, u.size.height, 1))
            let n = await u.byPreparingThumbnail(ofSize: CGSize(width: u.size.width * m, height: u.size.height * m))
            withAnimation(.snappy) { obrazek = n ?? u }
        }
    }
}

struct PruhRozhodni: View {
    static let vyska: CGFloat = 58
    @Environment(Velin.self) var v
    static func je(_ v: Velin) -> Bool { v.spojeno && v.cekaNaTebe > 0 }
    private let tmava = Color(red: 0.078, green: 0.063, blue: 0.075)
    var body: some View {
        let n = v.cekaNaTebe
        Button { v.zalozka = .schvalit } label: {
            HStack(spacing: 12) {
                Text("\(n)").font(.title3.weight(.bold)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1).foregroundStyle(Barva.pozor).frame(width: 36, height: 36).background(tmava, in: Circle()).contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 0) {
                    Text("Rozhodni").font(.headline)
                    if let o = v.keSchvaleni.first { Text(Cesky.porrez(o.text.replacingOccurrences(of: "**", with: ""))).font(.subheadline).lineLimit(1) } else { Text("Jen v okně na PC").font(.subheadline).lineLimit(1) }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold))
            }
            .foregroundStyle(tmava).dynamicTypeSize(...DynamicTypeSize.xLarge)
            .padding(.leading, 11).padding(.trailing, 18).frame(height: Self.vyska).frame(maxWidth: .infinity)
            .background(Barva.pozor, in: Capsule()).contentShape(Capsule())
        }
        .buttonStyle(Stisk())
        .accessibilityLabel("Rozhodni, \(Cesky.pocet(n, "věc", "věci", "věcí"))").accessibilityHint("Otevře seznam otázek")
    }
}
