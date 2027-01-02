import SwiftUI
import AVFoundation

struct KartaCeka: View {
    var akce = false
    @EnvironmentObject var cesty: Cesty
    @Environment(\.scenePhase) private var faze
    @Environment(\.accessibilityReduceMotion) private var bezPohybu
    @State private var film: FilmDomu?
    @State private var uprava: SchvalitView.Uprava?
    @State private var kPotvrzeni: Otazka?
    @State private var posila = false
    @State private var videt = true
    @State private var zamceno = true
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    @Environment(\.podrzeno) private var podrzeno
    @State private var nacteno: Nacteno?
    struct Nacteno { let id: String; var obraz: UIImage?, popis: String, mime: String }
    private static var minule: Nacteno?
    private var veci: [Otazka] { v.keSchvaleni }

    var body: some View {
        VStack(spacing: 0) {
            if let o = veci.first {
                Button { jdi(o) } label: { if akce, o.oVideu { sVideem(o) } else if akce, o.vystupId != nil { sObrazem(o) } else if o.vystupId != nil { velka(o) } else { slovem(o) } }.buttonStyle(Stisk())
                    .accessibilityElement(children: .ignore).accessibilityLabel("Čeká na tebe \(v.cekaNaTebe): \(nazev(o))").accessibilityAddTraits(.isButton)
                    .overlay(alignment: .bottomTrailing) { if akce, o.oVideu, !pismo.isAccessibilitySize { tlacitkaVidea(o).frame(maxWidth: .infinity).padding(.leading, Self.sirkaVidea + 28).padding([.trailing, .bottom], 14) } }
                if akce, !o.oVideu || pismo.isAccessibilitySize { rozhodnout(o).padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 16) }
            }
            if veci.count > 1 { radek(veci[1]) }
            if zbytek > 0 { konec }
        }
        .sklo().clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: Barva.stin, radius: 12, y: 7)
        .animation(.snappy, value: veci.map(\.id))
        .task(id: "\(veci.first?.vystupId ?? "")\(v.spojeno)") { await nacti(veci.first?.vystupId); await nactiFilm(veci.first) }
        .task(id: "\(veci.first?.id ?? 0) \(veci.first?.text ?? "") \(obraz?.obraz != nil)") { zamceno = true; try? await Task.sleep(for: .milliseconds(900)); if !Task.isCancelled { zamceno = false } }
        .onChange(of: smiHrat, initial: true) { _, s in if s { film?.hraj() } else { film?.hrac.pause() } }
        .onDisappear { film?.hrac.pause() }.onAppear { if smiHrat { film?.hraj() } }
        .background { GeometryReader { g in Color.clear.onChange(of: g.frame(in: .global).maxY > 160, initial: true) { _, x in videt = x } } }
        .sheet(item: $uprava) { u in UpravaVidea(o: u.o, x: u.x, cas: u.cas, md5: u.md5, poslano: {}).zakryt(list: true) }
        .sheet(item: $kPotvrzeni) { PotvrzeniUtraty(o: $0).zakryt(list: true) }
        .onChange(of: v.zavriListy) { uprava = nil; kPotvrzeni = nil }
    }
    private var smiHrat: Bool { akce && videt && v.zalozka == .dnes && cesty.dnes.isEmpty && !v.hlasOtevren && v.kPotvrzeni == nil && uprava == nil && kPotvrzeni == nil && faze == .active }
    private func smi() -> Bool { if podrzeno?.wrappedValue == true { podrzeno?.wrappedValue = false; return false }; return !zamceno && !posila && !v.otazkySePosunuly }

    private static let sirkaVidea: CGFloat = 148
    private func sVideem(_ o: Otazka) -> some View {
        (pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(alignment: .top, spacing: 14))) {
            Color(red: 0.09, green: 0.08, blue: 0.12)
                .overlay { if let i = obraz?.obraz { Image(uiImage: i).resizable().scaledToFill().opacity(filmJe(o) ? 0.35 : 1) } }
                .overlay { if filmJe(o), let f = film { Platno(hrac: f.hrac) } }
                .overlay(alignment: .bottomTrailing) { Image(systemName: filmJe(o) ? "speaker.slash.fill" : "play.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).frame(width: 32, height: 32).background(.black.opacity(0.55), in: Circle()).padding(8) }
                .frame(width: Self.sirkaVidea, height: Self.sirkaVidea * 16 / 9).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                Text("Čeká na tebe").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
                Text(nazev(o)).font(.title3.weight(.bold)).foregroundStyle(Barva.text).lineLimit(4).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                Text([Cesky.jmeno(o.agent), film?.x.cas.map { Cas.stari($0, v.ted()) }].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2).multilineTextAlignment(.leading)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
    private func sObrazem(_ o: Otazka) -> some View {
        VStack(spacing: 0) {
            if let i = obraz?.obraz {
                Color(red: 0.09, green: 0.08, blue: 0.12).frame(height: 200)
                    .overlay { Image(uiImage: i).resizable().scaledToFill().blur(radius: 24).opacity(0.5) }
                    .overlay { Image(uiImage: i).resizable().interpolation(.high).scaledToFit() }.clipped()
                    .overlay(alignment: .bottomTrailing) { Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).frame(width: 32, height: 32).background(.black.opacity(0.55), in: Circle()).padding(10) }
                    .transition(.opacity)
            }
            slovem(o)
        }
    }
    private func filmJe(_ o: Otazka) -> Bool { film != nil && film?.x.id == o.vystupId }
    private func tlacitkaVidea(_ o: Otazka) -> some View {
        VStack(spacing: 8) {
            if filmJe(o) {
                Button("Schválit") { schval(o) }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 46))
                Button("Upravit") { if smi(), let f = film { uprava = SchvalitView.Uprava(o: o, x: f.x, cas: f.cas, md5: f.md5) } }.buttonStyle(Tlacitko(siroke: true, vyska: 46))
            } else { Button("Otevřít video") { jdi(o) }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 46)) }
        }.dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }
    private func schval(_ o: Otazka) {
        guard smi(), let f = film, f.x.id == o.vystupId, let volba = o.moznosti.first else { return }
        zamceno = true
        v.rozhodni(Rozhodnuti(otazka: o.id, vystup: f.x.id, popis: f.x.popis, volba: volba, md5: f.md5, schvaleno: true, odejde: Date().addingTimeInterval(Rozhodnuti.vraceni)))
    }
    private func jdeTady(_ o: Otazka) -> Bool { !o.oKreditech && !o.vOkne && !o.oVideu && (1...3).contains(o.moznosti.count) && o.moznosti.allSatisfy { $0.count <= 28 } && celaOtazka(o) }
    private func celaOtazka(_ o: Otazka) -> Bool { akce && !o.oKreditech && o.text.count <= 260 && (o.vystupId == nil || obraz?.obraz != nil && obraz?.mime.hasPrefix("image/") == true) }
    @ViewBuilder private func rozhodnout(_ o: Otazka) -> some View {
        VStack(spacing: 8) {
            if let n = v.nejiste[o.id] { Label(n, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Barva.pozor).frame(maxWidth: .infinity, alignment: .leading) }
            if o.oVideu { tlacitkaVidea(o) }
            else if o.oKreditech, o.kPodpisu != nil, v.smiKredity, !o.vyprsela(v.ted()) {
                Moznosti {
                    Button("Schválit…") { if smi() { kPotvrzeni = o } }.buttonStyle(Tlacitko(hlavni: true, siroke: true))
                    Button("Zamítnout") { spust { await v.zamitni(o, "") } }.buttonStyle(Tlacitko(siroke: true))
                }
            } else if jdeTady(o) {
                Moznosti { ForEach(o.moznosti, id: \.self) { m in Button(Cesky.nelamat(m)) { spust { await v.odpovez(o, m) } }.buttonStyle(Tlacitko(hlavni: m == o.moznosti.first, siroke: true)) } }
            } else { Button("Otevřít a rozhodnout") { jdi(o) }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
        }.disabled(posila || !v.spojeno)
    }
    private func spust(_ p: @escaping () async -> Void) { guard smi() else { return }; posila = true; Task { await p(); posila = false } }
    private func nactiFilm(_ o: Otazka?) async {
        guard akce, !bezPohybu, !ProcessInfo.processInfo.isLowPowerModeEnabled, v.spojeno, let o, o.oVideu, let id = o.vystupId else { film?.hrac.pause(); film = nil; return }
        if film?.x.id == id { return }
        film?.hrac.pause(); film = nil
        guard let j = try? await v.nacti("api/vystupy?id=\(v.cast(id))", uloz: false), let x = j.pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == id }), x.souborPryc == nil,
              let (u, cele) = try? await v.video(x) else { return }
        let otisk = cele ? await Kino.md5(u) : x.md5
        guard let f = await FilmDomu(x: x, soubor: u, md5: otisk), !Task.isCancelled, veci.first?.vystupId == id else { return }
        withAnimation(.easeOut(duration: 0.25)) { film = f }
        if smiHrat { f.hraj() }
    }
    private func jdi(_ o: Otazka?) {
        if podrzeno?.wrappedValue == true { podrzeno?.wrappedValue = false; return }
        if let o { v.cil = .otazka(o.id) }
        v.zalozka = .schvalit
    }

    private var obraz: Nacteno? { [nacteno, Self.minule].compactMap { $0 }.first { $0.id == veci.first?.vystupId } }
    private func velka(_ o: Otazka) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(red: 0.23, green: 0.19, blue: 0.36), Color(red: 0.09, green: 0.08, blue: 0.12)], startPoint: .top, endPoint: .bottom)
                .overlay { if let i = obraz?.obraz { Image(uiImage: i).resizable().interpolation(.high).scaledToFill().transition(.opacity) } }.clipped()
            LinearGradient(stops: [.init(color: .clear, location: 0.1), .init(color: Color(red: 0.09, green: 0.08, blue: 0.12).opacity(0.72), location: 0.42), .init(color: Color(red: 0.09, green: 0.08, blue: 0.12).opacity(0.92), location: 1)], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Čeká na tebe").font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                    Text(nazev(o)).font(.title2.weight(.bold)).foregroundStyle(.white).lineLimit(pismo.isAccessibilitySize ? 5 : o.oVideu ? 2 : 3).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if !akce { Image(systemName: o.oVideu ? "play.fill" : "arrow.right").font(.system(size: 19, weight: .semibold)).foregroundStyle(Barva.cerna).frame(width: 50, height: 50).background(.white, in: Circle()) }
            }.padding(18)
        }.frame(height: pismo.isAccessibilitySize ? 400 : 238).frame(maxWidth: .infinity).contentShape(Rectangle())
    }
    private func slovem(_ o: Otazka) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(o.castka != nil ? "Žádost o kredity" : "Čeká na tebe").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if celaOtazka(o) { Text(Cesky.nelamat(o.text.replacingOccurrences(of: "**", with: ""))).font(o.text.count < 120 ? .title3.weight(.bold) : .body.weight(.semibold)).foregroundStyle(Barva.text).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) }
                    else { Text(nazev(o)).font(.title2.weight(.bold)).foregroundStyle(Barva.text).lineLimit(4).minimumScaleFactor(0.8).multilineTextAlignment(.leading) }
                    if let c = o.castka { Text("Nejvýš \(c)").font(.subheadline).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 0)
                if !akce { Image(systemName: "arrow.right").font(.system(size: 19, weight: .semibold)).foregroundStyle(Barva.naBarve).frame(width: 50, height: 50).background(Barva.hlavni, in: Circle()) }
            }
        }.padding(akce ? 16 : 20).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }
    private func radek(_ o: Otazka) -> some View {
        Button { jdi(o) } label: {
            HStack(spacing: 14) {
                LogoVeci(vec: o.oKreditech ? Vec(znak: "creditcard") : .agent(o.agent))
                VStack(alignment: .leading, spacing: 2) {
                    Text(nazev(o)).font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1)
                    Text(o.oKreditech ? "Žádost o kredity" + (o.castka.map { ", nejvýš \($0)" } ?? "") : o.oVideu ? "Video, \(Cesky.jmeno(o.agent))" : Cesky.jmeno(o.agent)).font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1)
                }
                Spacer(minLength: 0); Sipka()
            }.padding(.horizontal, 18).padding(.vertical, 12).contentShape(Rectangle())
        }.buttonStyle(Stisk()).accessibilityElement(children: .combine)
    }
    private var zbytek: Int { max(0, veci.count - 2) + v.vOkne }
    private var konec: some View {
        let d = max(0, veci.count - 2), pc = v.vOkne
        let t = veci.isEmpty ? "\((2...4).contains(pc) ? "Čekají" : "Čeká") \(Cesky.pocet(pc, "věc", "věci", "věcí")) jen v okně na PC" : [d > 0 ? "A \(Cesky.pocet(d, "další", "další", "dalších"))" : nil, pc > 0 ? (d > 0 ? "" : "Ještě ") + "\(pc) jen na PC" : nil].compactMap { $0 }.joined(separator: ", ")
        return VStack(spacing: 0) {
            if !veci.isEmpty { Divider().padding(.horizontal, 18) }
            Button { jdi(nil) } label: {
                HStack(spacing: 14) { if veci.isEmpty { Ikona(znak: "desktopcomputer") }; Text(t).font(veci.isEmpty ? .body.weight(.semibold) : .subheadline).foregroundStyle(veci.isEmpty ? Barva.text : Barva.slabsi).multilineTextAlignment(.leading); Spacer(minLength: 0); Sipka() }
                    .padding(.horizontal, 18).padding(.vertical, 12).contentShape(Rectangle())
            }.buttonStyle(Stisk())
        }
    }
    private func nazev(_ o: Otazka) -> String {
        if o.id == veci.first?.id, let p = obraz?.popis, o.oVideu, !p.isEmpty { return Cesky.nelamat(p) }
        if o.oKreditech, let u = o.ucel, !u.isEmpty { return Cesky.nelamat(u) }
        let r = o.text.split(separator: "\n").first.map(String.init) ?? o.text
        let bez = ["Schválit video: ", "Schválit video "].first(where: r.hasPrefix).map { String(r.dropFirst($0.count)) } ?? r
        return Cesky.nelamat(bez.replacingOccurrences(of: "**", with: ""))
    }
    private func nacti(_ id: String?) async {
        guard let id else { return }
        if obraz?.obraz != nil { return }
        guard let j = try? await v.nacti("api/vystupy?id=\(v.cast(id))", uloz: false), let x = j.pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == id }) else { return }
        var n = Nacteno(id: id, obraz: nil, popis: x.popis, mime: x.mime)
        nacteno = n
        guard let u = x.nahled, let d = try? await v.spojeni?.volej("GET", u, nil), let i = UIImage(data: d) else { return }
        n.obraz = await i.byPreparingForDisplay() ?? i
        withAnimation(.easeOut(duration: 0.25)) { nacteno = n }
        Self.minule = n
    }
}

@MainActor
final class FilmDomu {
    let x: Vystup, md5: String?, hrac: AVQueuePlayer
    private let smycka: AVPlayerLooper
    private var hlidac: NSKeyValueObservation?, konec = 3
    func hraj() { konec = smycka.loopCount + 3; hrac.play() }
    var cas: Double { let c = hrac.currentTime().seconds; return c.isFinite ? max(0, c) : 0 }
    init?(x: Vystup, soubor: URL, md5: String?) async {
        let a = AVURLAsset(url: soubor), k = AVMutableComposition()
        guard let t = try? await a.loadTracks(withMediaType: .video).first, let d = try? await a.load(.duration), d.seconds > 0, let s = k.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              (try? s.insertTimeRange(CMTimeRange(start: .zero, duration: d), of: t, at: .zero)) != nil else { return nil }
        if let o = try? await t.load(.preferredTransform) { s.preferredTransform = o }
        let h = AVQueuePlayer(); h.isMuted = true
        self.x = x; self.md5 = md5; hrac = h; smycka = AVPlayerLooper(player: h, templateItem: AVPlayerItem(asset: k))
        h.preventsDisplaySleepDuringVideoPlayback = false
        hlidac = smycka.observe(\.loopCount) { [weak self] _, _ in Task { @MainActor in if let s = self, s.smycka.loopCount >= s.konec { s.hrac.pause() } } }
    }
}
