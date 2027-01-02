import SwiftUI
import AVFoundation
import CryptoKit
import CoreImage

struct SchvalitView: View {
    @Environment(Velin.self) var v
    @ObservedObject private var denni = Denni.spolecne
    @StateObject private var kino = Kino()
    @State private var naRade: Int?
    @State private var detail = false
    @State private var najed: Int?
    @State private var vystup: Vystup?
    @State private var uprava: Uprava?
    @Environment(\.scenePhase) private var faze
    struct Uprava: Identifiable { let o: Otazka, x: Vystup, cas: Double, md5: String?; var id: Int { o.id } }
    @State private var zamceno = false
    @State private var zahlavi: CGFloat = 110
    @State private var mereno: CGFloat = 110
    @State private var rozbalena: String?
    @State private var zamek: Task<Void, Never>?
    @State private var zamcenoDo = Date.distantPast

    static var otevriUpravu: Double?
    static var otevriDetail = false
    private var veci: [Otazka] { v.keSchvaleni.filter(\.oVideu) }
    private var ted: Otazka? { veci.first { $0.id == naRade } ?? veci.first }
    private var poradi: Int { (veci.firstIndex { $0.id == ted?.id } ?? 0) + 1 }
    private var tmave: Bool { detail && ted != nil }
    private var smiHrat: Bool { detail && v.zalozka == .schvalit && uprava == nil && vystup == nil && !v.hlasOtevren && v.kPotvrzeni == nil && faze == .active }
    private func zamkni(_ s: Double) {
        zamcenoDo = max(zamcenoDo, Date().addingTimeInterval(s)); zamceno = true; zamek?.cancel()
        let k = zamcenoDo
        zamek = Task { try? await Task.sleep(for: .seconds(max(0, k.timeIntervalSinceNow))); if !Task.isCancelled { zamceno = false } }
    }

    var body: some View {
        ZStack(alignment: .top) {
            if tmave { OkoloVidea(obraz: kino.pozadi[ted?.vystupId ?? ""]).onChange(of: kino.pozadi[ted?.vystupId ?? ""], initial: true) { _, o in v.obrazVidea = o } } else { Pozadi() }
            if v.keSchvaleni.isEmpty && SeznamRozhodnuti<EmptyView>.naTebe(v).isEmpty { prazdno } else { seznam.opacity(tmave ? 0 : 1).allowsHitTesting(!tmave).accessibilityHidden(tmave) }
            if tmave { zasobnik; VStack(spacing: 8) { pocitadlo; pruhy; stavOdesilani }.onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { mereno = $0; if $0 > zahlavi { zahlavi = $0; zamkni(0.6) } } }
        }
        .animation(.snappy, value: v.jdouVratit.map(\.klic))
        .animation(.easeInOut(duration: 0.25), value: tmave)
        .environment(\.colorScheme, tmave ? .dark : denni.schema)
        .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
        .sheet(item: $uprava) { u in UpravaVidea(o: u.o, x: u.x, cas: u.cas, md5: u.md5, poslano: { dal(po: u.o) }).zakryt(list: true) }
        .task(id: "\(veci.map(\.id))\(ted?.id ?? 0)\(v.spojeno)\(detail)") {
            guard detail else { return }
            if kino.filmy.isEmpty { try? await Task.sleep(for: .milliseconds(300)); if Task.isCancelled { return } }
            await kino.pripravit(veci, od: ted?.id, v)
        }
        .onChange(of: veci.isEmpty) { _, p in if p { detail = false } }
        .onChange(of: v.zalozka) { _, z in if z != .schvalit { detail = false } }
        .onAppear { cil(); kino.zapni() }.onChange(of: tmave, initial: true) { _, t in v.tmavaLista = t }.onDisappear { kino.vypni() }
        .onChange(of: v.cil) { cil() }
        .onChange(of: smiHrat, initial: true) { _, s in kino.smi = s }
        .onChange(of: ted?.id) { a, _ in if a != nil { zamkni(0.6) }; zahlavi = mereno }
        .onChange(of: v.zavriListy) { vystup = nil; uprava = nil }
        .task { if Self.otevriDetail { for _ in 0..<80 where !detail { if let o = veci.first { ukazVideo(o) }; try? await Task.sleep(for: .milliseconds(100)) } }; if let c = Self.otevriUpravu { try? await Task.sleep(for: .seconds(2)); if let o = ted, let x = kino.vystupy[o.vystupId ?? ""] { uprava = Uprava(o: o, x: x, cas: c, md5: kino.filmy[x.id]?.md5) } } }
    }

    private func cil() {
        switch v.cil {
        case .otazka(let i)?:
            if let o = v.keSchvaleni.first(where: { $0.id == i }) { if o.oVideu { ukazVideo(o) } else { detail = false; najed = i } } else { v.hlaska = v.spojeno ? "Tahle otázka už je vyřízená." : "Bez spojení otázku nejde ukázat." }
            v.cil = nil
        case .video(let id)?:
            if let o = veci.first(where: { $0.vystupId == id }) { ukazVideo(o) } else { Task { vystup = await v.vystup(id) } }
            v.cil = nil
        default: break
        }
    }

    private func ukazVideo(_ o: Otazka) { naRade = o.id; zamkni(0.6); detail = true }
    private var seznam: some View {
        SeznamRozhodnuti(veci: v.keSchvaleni, najed: $najed, otevri: { vystup = await v.vystup($0) }, video: ukazVideo) { stavOdesilani }
            .overlay(alignment: .bottom) { VStack(spacing: 4) { ForEach(v.jdouVratit) { r in PruhVraceni(r: r).transition(.move(edge: .bottom).combined(with: .opacity)) } }.padding(.bottom, 8) }
    }

    private var zasobnik: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                ForEach(veci) { o in
                    StrankaVidea(o: o, kino: kino, jeNaRade: o.id == ted?.id, zamceno: zamceno, upravit: { x, c in uprava = Uprava(o: o, x: x, cas: c, md5: kino.filmy[x.id]?.md5) }, dal: { dal(po: o) })
                    .containerRelativeFrame([.horizontal, .vertical]).id(o.id)
                }
            }.scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging).scrollPosition(id: $naRade).ignoresSafeArea(edges: .top)
        .sensoryFeedback(.selection, trigger: naRade)
    }
    private func dal(po o: Otazka) {
        defer { zamkni(1.2) }
        let i = veci.firstIndex { $0.id == o.id } ?? 0
        naRade = veci.count > i + 1 ? veci[i + 1].id : veci.first { $0.id != o.id }?.id
    }

    private var pocitadlo: some View {
        HStack {
            Button { detail = false } label: { Label("Seznam", systemImage: "chevron.left").font(.subheadline.weight(.semibold)).padding(.horizontal, 14).frame(height: 36).background(.ultraThinMaterial, in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityLabel("Zpět na seznam")
            Spacer()
            Text("\(poradi) / \(veci.count)").font(.subheadline.weight(.semibold)).monospacedDigit().padding(.horizontal, 12).frame(height: 36).background(.ultraThinMaterial, in: Capsule()).frame(minHeight: 44).accessibilityLabel("\(poradi). z \(veci.count)")
        }.padding(.horizontal, 14).padding(.top, 4)
    }
    private var pruhy: some View { ForEach(v.jdouVratit) { r in PruhVraceni(r: r).transition(.move(edge: .top).combined(with: .opacity)) } }
    @ViewBuilder private var stavOdesilani: some View {
        if let c = v.cekajiRozhodnuti { Label(c, systemImage: "clock.arrow.circlepath").font(.footnote.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 8).background(.ultraThinMaterial, in: Capsule()).padding(.horizontal, 16) }
        ForEach(v.zadosti.filter { $0.chyba != nil }) { z in
            VStack(alignment: .leading, spacing: 8) {
                Button { withAnimation(.snappy) { rozbalena = rozbalena == z.vystup ? nil : z.vystup } } label: {
                    HStack { Label("\(Soukrome.komu) se neposlalo: \(z.popis)", systemImage: "exclamationmark.triangle.fill").multilineTextAlignment(.leading).lineLimit(rozbalena == z.vystup ? nil : 1); Spacer(minLength: 4); Image(systemName: rozbalena == z.vystup ? "chevron.up" : "chevron.down") }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Barva.pozor).frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if rozbalena == z.vystup {
                    Text(Cesky.porrez(z.chyba ?? "")).font(.footnote).foregroundStyle(Barva.slabsi)
                    HStack(spacing: 8) { Button("Zkusit znovu") { v.predej(z) }.buttonStyle(Tlacitko()); Button("Zahodit") { v.zadosti.removeAll { $0.vystup == z.vystup } }.buttonStyle(Tlacitko()) }
                }
            }.dynamicTypeSize(...DynamicTypeSize.xxLarge).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.vertical, 8).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).padding(.horizontal, 16).environment(\.colorScheme, denni.schema)
        }
    }
    @ViewBuilder private var prazdno: some View {
        VStack {
            VStack(spacing: 8) { pruhy; stavOdesilani }.padding(.top, 8)
            Spacer()
            if !v.zkuseno && !v.spojeno { ProgressView() }
            else if !v.spojeno { Prazdno(znak: "wifi.slash", text: "Bez spojení nevím, jestli něco čeká") }
            else if v.vOkne > 0 { Prazdno(znak: "desktopcomputer", text: v.rozhodnuti.isEmpty && v.zadosti.isEmpty ? "Tady máš hotovo" : "Nic dalšího tu nečeká", pod: "Jen v okně na PC \((2...4).contains(v.vOkne) ? "čekají" : "čeká") \(Cesky.pocet(v.vOkne, "věc", "věci", "věcí")).") }
            else if !v.vOkneZname { Prazdno(znak: "checkmark.circle", text: "Tady nic nečeká", pod: "Kolik věcí čeká v okně na PC, teď nevím.") }
            else if !v.rozhodnuti.isEmpty || !v.zadosti.isEmpty { Prazdno(znak: "tray", text: "Nic dalšího nečeká") }
            else { Prazdno(znak: "checkmark", text: "Máš hotovo", pod: "Nic na tebe nečeká.") }
            Spacer()
        }.frame(maxWidth: .infinity)
    }
}

private struct Pohlti: View { var body: some View { Color.clear.contentShape(Rectangle()).onTapGesture {}.accessibilityHidden(true) } }

struct PruhVraceni: View {
    let r: Rozhodnuti
    @ObservedObject private var denni = Denni.spolecne
    @Environment(Velin.self) var v
    @State private var zbyva: CGFloat = 1
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: r.schvaleno ? "checkmark.circle.fill" : "pencil.circle.fill").foregroundStyle(Barva.text).font(.title3)
            VStack(alignment: .leading, spacing: 1) { Text(Cesky.porrez(r.hlaska)).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text); if !r.popis.isEmpty { Text(Cesky.porrez(r.popis)).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) } }
            Spacer(minLength: 8)
            Button("Vrátit") { v.vrat(r) }.font(.subheadline.weight(.semibold)).buttonStyle(Textove())
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 4)
        .background(alignment: .bottomLeading) { GeometryReader { g in Barva.akcent.frame(width: g.size.width * zbyva, height: 3).frame(maxHeight: .infinity, alignment: .bottom) } }
        .background(Barva.plocha).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(color: .black.opacity(0.25), radius: 14, y: 4)
        .padding(.horizontal, 16).environment(\.colorScheme, denni.schema).dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear { withAnimation(.linear(duration: max(0, r.odejde.timeIntervalSinceNow))) { zbyva = 0 } }
        .sensoryFeedback(.success, trigger: r.klic)
    }
}

@MainActor
final class Kino: ObservableObject {
    struct Film { let hrac: AVPlayer, soubor: URL, md5: String?, konec: NSObjectProtocol }
    @Published private(set) var filmy: [String: Film] = [:]
    @Published private(set) var vystupy: [String: Vystup] = [:]
    @Published private(set) var chyby: [String: String] = [:]
    @Published private(set) var hraje = true
    @Published private(set) var pozadi: [String: UIImage] = [:]
    @Published var smi = true { didSet { if smi != oldValue { pust() } } }
    private var ted: String?
    private var zapnuto = false

    func zapni() { zapnuto = true; hraje = true; pust() }
    func vypni() {
        zapnuto = false; filmy.values.forEach { $0.hrac.pause() }
        Self.ticho(zvukId)
    }
    private(set) static var vlastnik: UUID?
    private let zvukId = UUID()
    static func ticho(_ kdo: UUID) { guard vlastnik == kdo else { return }; vlastnik = nil; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    func hraj(_ ano: Bool) { hraje = ano; pust() }
    private func naZacatek(_ id: String?) { if let id { filmy[id]?.hrac.seek(to: .zero) } }
    func rychlost(_ r: Float) { if hraje, smi, let t = ted { filmy[t]?.hrac.rate = r } }
    private func pust() {
        for (id, f) in filmy {
            if zapnuto, smi, hraje, id == ted { Self.zvuk(zvukId); f.hrac.play() } else { f.hrac.pause() }
        }
    }
    static func zvuk(_ kdo: UUID) { vlastnik = kdo; let s = AVAudioSession.sharedInstance(); if s.category != .playback { try? s.setCategory(.playback, mode: .moviePlayback) }; try? s.setActive(true) }

    func pripravit(_ veci: [Otazka], od: Int?, _ v: Velin) async {
        let i = veci.firstIndex { $0.id == od } ?? 0
        let okoli = veci.dropFirst(i).prefix(3).filter(\.oVideu).compactMap(\.vystupId)
        let nove = veci.indices.contains(i) && veci[i].oVideu ? veci[i].vystupId : nil
        if nove != ted { ted = nove; hraje = true; naZacatek(nove); pust() }
        for (id, f) in filmy where !okoli.contains(id) { f.hrac.pause(); NotificationCenter.default.removeObserver(f.konec); filmy[id] = nil; pozadi[id] = nil }
        for id in okoli where filmy[id] == nil {
            if Task.isCancelled { return }
            guard let x = await v.vystup(id) else { chyby[id] = v.spojeno ? "Video už na serveru není." : "Bez spojení video nejde načíst."; continue }
            vystupy[id] = x
            if let p = x.souborPryc { chyby[id] = p; continue }
            do {
                let (u, cele) = try await v.video(x)
                let otisk = cele ? await Self.md5(u) : x.md5
                if Task.isCancelled { return }
                pridej(id, u, otisk); chyby[id] = nil
            } catch is CancellationError { return } catch { chyby[id] = error.localizedDescription }
        }
    }
    private func pridej(_ id: String, _ u: URL, _ md5: String?) {
        let h = AVPlayer(url: u); h.actionAtItemEnd = .none
        let k = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: h.currentItem, queue: .main) { [weak h] _ in h?.seek(to: .zero) }
        filmy[id] = Film(hrac: h, soubor: u, md5: md5, konec: k); pust()
        Task { if let o = await Self.okoli(u), filmy[id] != nil { pozadi[id] = o } }
    }
    nonisolated static func md5(_ u: URL) async -> String? {
        await Task.detached(priority: .userInitiated) {
            guard let f = try? FileHandle(forReadingFrom: u) else { return nil }
            defer { try? f.close() }
            var h = Insecure.MD5()
            while let d = try? f.read(upToCount: 1 << 20), !d.isEmpty { h.update(data: d) }
            return h.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }
    nonisolated static func okoli(_ u: URL) async -> UIImage? {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: 48, height: 86)
        guard let o = try? await g.image(at: CMTime(seconds: 0.5, preferredTimescale: 600)).image else { return nil }
        let i = CIImage(cgImage: o), r = i.clampedToExtent().applyingGaussianBlur(sigma: 3.5).cropped(to: i.extent)
        return CIContext().createCGImage(r, from: i.extent).map { UIImage(cgImage: $0) }
    }
    nonisolated static func snimek(_ u: URL, _ cas: Double, do cil: URL) async -> Bool {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: 1080, height: 1920)
        g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero
        guard let o = try? await g.image(at: CMTime(seconds: cas, preferredTimescale: 600)).image, let d = UIImage(cgImage: o).jpegData(compressionQuality: 0.8) else { return false }
        return (try? d.write(to: cil, options: [.atomic, .completeFileProtection])) != nil
    }
}

struct OkoloVidea: View {
    static let dole = 0.55
    let obraz: UIImage?
    var body: some View {
        let o = UIScreen.main.bounds
        Color(red: 0.09, green: 0.08, blue: 0.12).overlay(alignment: .top) {
            if let obraz { Image(uiImage: obraz).resizable().interpolation(.high).scaledToFill().frame(width: o.width, height: o.height).clipped().overlay(.black.opacity(0.14)).transition(.opacity) }
        }.clipped().animation(.easeInOut(duration: 0.4), value: obraz).ignoresSafeArea().accessibilityHidden(true)
    }
}

struct Platno: UIViewRepresentable {
    let hrac: AVPlayer
    final class Okno: UIView { override class var layerClass: AnyClass { AVPlayerLayer.self } }
    func makeUIView(context: Context) -> Okno { let o = Okno(); (o.layer as? AVPlayerLayer)?.videoGravity = .resizeAspect; (o.layer as? AVPlayerLayer)?.player = hrac; return o }
    func updateUIView(_ o: Okno, context: Context) { let l = o.layer as? AVPlayerLayer; if l?.player !== hrac { l?.player = hrac } }
}

private struct StrankaVidea: View {
    let o: Otazka
    @ObservedObject var kino: Kino
    let jeNaRade: Bool, zamceno: Bool
    let upravit: (Vystup, Double) -> Void
    let dal: () -> Void
    @Environment(Velin.self) var v
    @State private var cas = 0.0
    @State private var tahne = false
    @GestureState private var drziOsu = false
    @State private var pomalu = false
    @State private var ptaSe = false
    @State private var minule: AVPlayer?
    @State private var nacitaMinule = false
    @State private var celyText = false
    private var id: String { o.vystupId ?? "" }
    private var film: Kino.Film? { kino.filmy[id] }
    private var x: Vystup? { kino.vystupy[id] }
    private var delka: Double { let d = (minule ?? film?.hrac)?.currentItem?.duration.seconds ?? 0; return d.isFinite && d > 0 ? d : 0 }

    var body: some View {
        ZStack(alignment: .bottom) {
            OkoloVidea(obraz: kino.pozadi[id])
            if let h = minule ?? film?.hrac { Platno(hrac: h).accessibilityLabel("Video \(x?.popis ?? "")") }
            else if let c = kino.chyby[id] { VStack(spacing: 12) { Prazdno(znak: "exclamationmark.triangle", text: c); Button("Zkusit znovu") { Task { await kino.pripravit(v.keSchvaleni, od: o.id, v) } }.buttonStyle(Tlacitko()) }.frame(maxHeight: .infinity) }
            else { ProgressView("Stahuji" + (x?.mega.map { " " + $0 } ?? "") + "…").tint(.white).frame(maxHeight: .infinity) }
            Color.clear.contentShape(Rectangle())
                .onTapGesture { if minule != nil { konecPorovnani() } else { kino.hraj(!kino.hraje) } }
                .onLongPressGesture(minimumDuration: 0.35, maximumDistance: 30) { pomalu = true; kino.rychlost(0.4) } onPressingChanged: { p in if !p, pomalu { pomalu = false; kino.rychlost(1) } }
                .accessibilityLabel(kino.hraje ? "Pozastavit" : "Přehrát").accessibilityAddTraits(.isButton)
            if film != nil, !kino.hraje, minule == nil, !tahne { Image(systemName: "play.fill").font(.system(size: 60)).foregroundStyle(.white.opacity(0.75)).shadow(radius: 8).frame(maxHeight: .infinity).allowsHitTesting(false) }
            if pomalu { stitek("Zpomaleno") } else if minule != nil { stitek("PŘED, klepni pro novou verzi") }
            LinearGradient(colors: [.clear, .black.opacity(OkoloVidea.dole)], startPoint: .top, endPoint: .bottom).frame(height: 260).allowsHitTesting(false)
            LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .leading, endPoint: .trailing).frame(width: 120, height: 460)
                .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.5), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(maxWidth: .infinity, alignment: .trailing).allowsHitTesting(false)
            HStack(alignment: .bottom, spacing: 12) { popis; tlacitka.overlay { if zamceno { Pohlti() } } }.padding(.horizontal, 14).padding(.bottom, 46)
            posuvnik
        }
        .foregroundStyle(.white).clipped()
        .task(id: "\(jeNaRade)\(film != nil)\(minule != nil)") {
            guard jeNaRade else { konecPorovnani(); return }
            while !Task.isCancelled { if !tahne, let t = (minule ?? film?.hrac)?.currentTime().seconds, t.isFinite { cas = t }; try? await Task.sleep(for: .milliseconds(100)) }
        }
        .onDisappear { konecPorovnani() }
        .onChange(of: kino.smi) { _, s in if !s { konecPorovnani() } }
        .confirmationDialog("Schválit a poslat \(Soukrome.komu)?", isPresented: $ptaSe, titleVisibility: .visible) {
            Button("Schválit a poslat") { schval(predat: true) }
            Button("Zpět", role: .cancel) {}
        } message: { Text("Porrez pošle čisté video \(Soukrome.kam). Pár vteřin to půjde vrátit.") }
    }
    private func stitek(_ t: String) -> some View { Text(t).font(.footnote.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 6).background(.black.opacity(0.55), in: Capsule()).frame(maxHeight: .infinity, alignment: .top).padding(.top, 110).allowsHitTesting(false) }

    private var popis: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                if let x, Vec.vystup(x).logo != nil { LogoVeci(vec: .vystup(x), strana: 38) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(Cesky.nelamat(x?.popis ?? "")).font(.subheadline.weight(.semibold)).lineLimit(celyText ? 8 : 3)
                    Text(Cesky.jmeno(x?.agent ?? o.agent)).font(.footnote).foregroundStyle(.white.opacity(0.9))
                }
            }
            if !chtel.isEmpty { Label { Text("Minule: " + chtel).lineLimit(celyText ? 12 : 3) } icon: { Image(systemName: "arrow.uturn.left") }.font(.footnote) }
            if let n = v.nejiste[o.id] { Label(n, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(.orange) }
            if x?.nahrazuje != nil, minule == nil, film != nil { Button { Task { await porovnej() } } label: { Label(nacitaMinule ? "Načítám…" : "Před a po", systemImage: "square.split.2x1").font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 36).background(.white.opacity(0.18), in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.disabled(nacitaMinule) }
        }
        .shadow(color: .black.opacity(0.6), radius: 3).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).onTapGesture { celyText.toggle() }
    }
    private var chtel: String {
        if let m = x?.minule, !m.isEmpty { return m.joined(separator: ", ") }
        return o.text.range(of: "\nMinule jsi chtěl: ").map { String(o.text[$0.upperBound...]) } ?? ""
    }
    private var tlacitka: some View {
        VStack(spacing: 14) {
            kulate("checkmark", "Schválit", .white) { schval(predat: false) }.disabled(film == nil)
            kulate("pencil", (v.poznamky[id] ?? []).isEmpty ? "Upravit" : "Upravit (\(v.poznamky[id]!.count))", Self.tmave) { if let x { konecPorovnani(); upravit(x, cas) } }.disabled(film == nil)
            kulate("paperplane.fill", Soukrome.komu, Self.tmave) { ptaSe = true }.disabled(film == nil)
            kulate("clock", "Později", Self.tmave) { dal(); v.pozdeji.removeAll { $0 == o.id }; v.pozdeji.append(o.id) }.disabled(v.keSchvaleni.filter(\.oVideu).count < 2)
        }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private static let tmave = Color(white: 0.2).opacity(0.75)
    private func kulate(_ znak: String, _ t: String, _ b: Color, _ akce: @escaping () -> Void) -> some View {
        Button(action: akce) { VStack(spacing: 4) { Image(systemName: znak).font(.system(size: 22, weight: .semibold)).foregroundStyle(b == .white ? Barva.cerna : .white).frame(width: 56, height: 56).background(b, in: Circle()); Text(t).font(.footnote.weight(.semibold)).shadow(color: .black.opacity(0.9), radius: 1).shadow(color: .black.opacity(0.7), radius: 4) } }
            .buttonStyle(Kulate())
    }
    private struct Kulate: ButtonStyle { @Environment(\.isEnabled) private var jde; func makeBody(configuration c: Configuration) -> some View { c.label.opacity(!jde ? 0.4 : c.isPressed ? 0.6 : 1).scaleEffect(c.isPressed ? 0.92 : 1).animation(.snappy(duration: 0.18), value: c.isPressed).sensoryFeedback(.impact(weight: .medium), trigger: c.isPressed) { _, n in n } } }

    private var posuvnik: some View {
        GeometryReader { g in
            let d = max(delka, 0.1)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.3)).frame(height: tahne ? 8 : 3)
                Capsule().fill(.white).frame(width: g.size.width * min(1, cas / d), height: tahne ? 8 : 3)
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .overlay(alignment: .top) { if tahne { Text("\(PoznamkaVidea.cas(cas)) / \(PoznamkaVidea.cas(delka))").font(.title3.weight(.semibold)).monospacedDigit().offset(y: -30) } }
            .highPriorityGesture(DragGesture(minimumDistance: 0).updating($drziOsu) { _, d, _ in d = true }.onChanged { p in tahne = true; ZalozkyVC.zakazDo = Date().addingTimeInterval(0.4); cas = d * min(1, max(0, p.location.x / g.size.width)); skoc(cas) }.onEnded { _ in tahne = false })
            .onChange(of: drziOsu) { _, d in ZalozkyVC.drziOsu = d; if !d { tahne = false } }.onDisappear { ZalozkyVC.drziOsu = false }
        }
        .frame(height: 44).contentShape(Rectangle()).padding(.horizontal, 14).animation(.easeOut(duration: 0.15), value: tahne)
        .accessibilityElement().accessibilityLabel("Čas videa").accessibilityValue("\(PoznamkaVidea.cas(cas)) z \(PoznamkaVidea.cas(delka))")
        .accessibilityAdjustableAction { cas = min(delka, max(0, cas + ($0 == .increment ? 1 : -1))); skoc(cas) }
    }
    private func skoc(_ t: Double) { (minule ?? film?.hrac)?.seek(to: CMTime(seconds: t, preferredTimescale: 600), toleranceBefore: CMTime(value: 1, timescale: 20), toleranceAfter: CMTime(value: 1, timescale: 20)) }

    private func schval(predat: Bool) {
        guard jeNaRade, !zamceno, let f = film, let volba = o.moznosti.first else { return }
        konecPorovnani()
        let r = Rozhodnuti(otazka: o.id, vystup: id, popis: x?.popis ?? "", volba: volba, md5: f.md5, schvaleno: true, predat: predat, odejde: Date().addingTimeInterval(Rozhodnuti.vraceni))
        Odlet.pust(); dal(); v.rozhodni(r)
    }
    private func porovnej() async {
        guard let n = x?.nahrazuje else { return }
        nacitaMinule = true; defer { nacitaMinule = false }
        guard let s = await v.vystup(n) else { return }
        if let p = s.souborPryc { v.hlaska = "Předchozí verze: " + p; return }
        do {
            let h = AVPlayer(url: try await v.video(s).0)
            guard jeNaRade else { return }
            let kde = min(cas, s.delka.map(Double.init) ?? cas)
            kino.hraj(false); await h.seek(to: CMTime(seconds: kde, preferredTimescale: 600)); minule = h; h.play()
        } catch is CancellationError {} catch { v.hlaska = error.localizedDescription }
    }
    private func konecPorovnani() { guard let m = minule else { return }; m.pause(); minule = nil; if jeNaRade { skoc(cas); kino.hraj(true) } }
}

struct UpravaVidea: View {
    let o: Otazka, x: Vystup, cas: Double
    let md5: String?, poslano: () -> Void
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @StateObject private var h = Hlasovka()
    @State private var rozepsana: String?
    @State private var smazat: PoznamkaVidea?
    @FocusState private var pise: String?
    private var poznamky: [PoznamkaVidea] { v.poznamky[x.id] ?? [] }
    private var hotove: [PoznamkaVidea] { poznamky.filter(v.jdePoslat) }
    private var chybiText: Bool { poznamky.contains { $0.hlasovka && !v.jdePoslat($0) } }
    private var prepisujeSe: Bool { poznamky.contains { v.prepisuji.contains($0.id) } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(poznamky) { p in radek(p) }
                    if poznamky.isEmpty { Text("Podrž mikrofon a řekni, co změnit v čase \(PoznamkaVidea.cas(cas)).").font(.subheadline).foregroundStyle(Barva.slabsi).multilineTextAlignment(.center).padding(.top, 12) }
                    if let c = h.chyba { Label(c, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Barva.pozor) }
                }.padding(16)
            }
            .safeAreaInset(edge: .bottom) { ovladani }
            .background(Pozadi()).navigationTitle("Co upravit").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
        .presentationDetents([.medium, .large]).presentationBackground { Pozadi() }.presentationCornerRadius(34).interactiveDismissDisabled(h.nahrava)
        .task { await h.povol() }
        .onDisappear { h.zrus(); if let p = v.poznamky[x.id] { v.poznamky[x.id] = p.filter { !$0.prazdna || $0.hlasovka } } }
        .onChange(of: v.zavriListy) { zavri() }
    }
    private func radek(_ p: PoznamkaVidea) -> some View {
        Karta {
            HStack(alignment: .top, spacing: 12) {
                SnimekPoznamky(id: p.id, je: p.snimek).overlay(alignment: .bottom) { Text(PoznamkaVidea.cas(p.cas)).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(.black.opacity(0.65), in: Capsule()).padding(4) }
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Co změnit", text: Binding(get: { v.poznamky[x.id]?.first { $0.id == p.id }?.text ?? "" }, set: { t in zmen(p.id) { $0.text = t } }), axis: .vertical).lineLimit(1...8).focused($pise, equals: p.id)
                    if v.prepisuji.contains(p.id) { Label("Přepisuji…", systemImage: "waveform").font(.footnote).foregroundStyle(Barva.slabsi) }
                    else if p.hlasovka { Button { h.prehraj(p.id) } label: { Label(p.prazdna ? (v.jdePoslat(p) ? "Bez přepisu, pošle se hlasovka. Pustit" : "Přepis se nepovedl, dopiš text. Pustit") : "Pustit hlasovku", systemImage: "play.circle") }.font(.footnote).multilineTextAlignment(.leading).foregroundStyle(p.prazdna ? Barva.pozor : Barva.akcent).frame(minHeight: 44) }
                }
                Button { v.poznamky[x.id]?.removeAll { $0.id == p.id }; Uloziste.smazPoznamku(p.id) } label: { Image(systemName: "trash").foregroundStyle(Barva.slabsi).frame(width: 44, height: 44) }.accessibilityLabel("Smazat poznámku v čase \(PoznamkaVidea.cas(p.cas))")
            }
        }
    }
    private var ovladani: some View {
        VStack(spacing: 10) {
            HStack(spacing: 20) {
                Button { pridej { _ in } } label: { Label("Psát", systemImage: "keyboard") }.buttonStyle(Tlacitko()).disabled(h.nahrava)
                Mikrofon(nahrava: h.nahrava, sila: h.sila, zacni: zacni, dost: dost)
                Text(h.nahrava ? PoznamkaVidea.cas(h.trva) : "podrž").font(.subheadline.weight(.medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(h.nahrava ? Barva.chyba : Barva.slabsi).frame(width: 74)
            }
            Button("Odeslat úpravy" + (hotove.count > 1 ? " (\(hotove.count))" : "")) { odesli() }.buttonStyle(Tlacitko(hlavni: true, siroke: true, vyska: 52)).disabled(hotove.isEmpty || h.nahrava || prepisujeSe || chybiText)
            if chybiText, !prepisujeSe { Text("U hlasovky bez přepisu dopiš, co změnit, nebo ji smaž.").font(.footnote).foregroundStyle(Barva.pozor) }
            if !v.umiSchvalovani, poznamky.contains(where: \.hlasovka) { Text("Agent dostane přepis a čas. Hlasovku a snímek server zatím nebere.").font(.footnote).foregroundStyle(Barva.slabsi) }
        }.padding(16).pasDole()
    }
    private func zmen(_ id: String, _ z: (inout PoznamkaVidea) -> Void) { guard let i = v.poznamky[x.id]?.firstIndex(where: { $0.id == id }) else { return }; z(&v.poznamky[x.id]![i]) }
    @discardableResult private func pridej(_ z: (inout PoznamkaVidea) -> Void) -> String {
        var p = PoznamkaVidea(cas: cas); z(&p)
        v.poznamky[x.id, default: []].append(p)
        if !p.hlasovka { pise = p.id }
        Task { if let u = Uloziste.ulozeneVideo(x), await Kino.snimek(u, p.cas, do: Uloziste.snimek(p.id)) { zmen(p.id) { $0.snimek = true } } }
        return p.id
    }
    private func zacni() { pise = nil; let p = PoznamkaVidea(cas: cas); rozepsana = p.id; h.zacni(p.id) }
    private func dost() {
        guard let id = rozepsana else { return }
        rozepsana = nil
        guard h.konec() else { return }
        pridej { $0.id = id; $0.hlasovka = true }
        v.prepisuji.insert(id)
        Task {
            defer { v.prepisuji.remove(id) }
            let text = await h.prepis(id) { await v.prepis(PoznamkaVidea(id: id, cas: 0, hlasovka: true)) }
            zmen(id) { if $0.prazdna { $0.text = text ?? "" } }
        }
    }
    private func odesli() {
        guard v.otazky.contains(where: { $0.id == o.id }) else { v.hlaska = "Mezitím je to vyřízené jinde. Poznámky v telefonu zůstaly."; return }
        let r = Rozhodnuti(otazka: o.id, vystup: x.id, popis: x.popis, volba: o.moznosti.first ?? "", md5: md5 ?? x.md5, schvaleno: false, poznamky: hotove, odejde: Date().addingTimeInterval(Rozhodnuti.vraceni))
        poslano(); v.rozhodni(r); zavri()
    }
}
private struct SnimekPoznamky: View {
    let id: String, je: Bool
    var body: some View {
        Group { if je, let o = UIImage(contentsOfFile: Uloziste.snimek(id).path) { Image(uiImage: o).resizable().scaledToFill() } else { Barva.plocha2 } }
            .frame(width: 58, height: 96).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)).accessibilityHidden(true)
    }
}
private struct Mikrofon: View {
    let nahrava: Bool, sila: CGFloat, zacni: () -> Void, dost: () -> Void
    @GestureState private var drzi = false
    var body: some View {
        Image(systemName: "mic.fill").font(.system(size: 30, weight: .semibold)).foregroundStyle(Barva.naBarve).frame(width: 78, height: 78)
            .background(nahrava ? Barva.chyba : Barva.akcent, in: Circle())
            .background { if nahrava { Circle().fill(Barva.chyba.opacity(0.25)).scaleEffect(1.1 + sila * 0.5) } }
            .gesture(DragGesture(minimumDistance: 0).updating($drzi) { _, d, _ in d = true })
            .onChange(of: drzi) { _, d in if d { zacni() } else { dost() } }
            .sensoryFeedback(.impact, trigger: nahrava)
            .accessibilityElement().accessibilityLabel(nahrava ? "Skončit nahrávání" : "Nahrát poznámku").accessibilityAddTraits(.isButton)
            .accessibilityAction { nahrava ? dost() : zacni() }
    }
}
