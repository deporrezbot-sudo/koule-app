import SwiftUI
import AVKit
import PDFKit

struct Slozka: Hashable { let id: String? }
extension View {
    func cile() -> some View {
        navigationDestination(for: Vic.self) { $0.obrazovka.vec(.vic($0)).rozvinuto("vic:" + $0.rawValue) }
            .navigationDestination(for: Slozka.self) { s in Group { if let i = s.id { OblastView(id: i) } else { Galerie(oblast: nil, vnorena: true).vec(.vic(.oblasti)) } }.rozvinuto("oblast:" + (s.id ?? "")) }
            .navigationDestination(for: StavOblasti.self) { DomenaView(id: $0.id, jenStav: true) }
            .navigationDestination(for: Hledat.self) { _ in HledaniView() }
            .navigationDestination(for: AgentiAppka.self) { _ in AgentiView().rozvinuto("vec:agenti") }
            .navigationDestination(for: PocasiAppka.self) { _ in PocasiView().rozvinuto("widget:pocasi") }
            .navigationDestination(for: AgentKroky.self) { AgentKrokyView(jmeno: $0.jmeno) }
            .navigationDestination(for: UgcAppka.self) { _ in UgcView().rozvinuto("vec:ugc") }
            .navigationDestination(for: Stranka.self) { StrankaView(id: $0.id).rozvinuto("stranka:" + $0.id) }
            .navigationDestination(for: Mistnost.self) { MistnostView(jmeno: $0.jmeno).rozvinuto("agent:" + $0.jmeno) }
    }
}

struct OblastiView: View {
    @Environment(Velin.self) var v
    @State private var vystup: Vystup?
    var body: some View {
        Group {
            Group {
            if v.oblasti.data?.isEmpty ?? true, v.umi.contains("vystupy") || (!v.spojeno && v.galerieUlozena) { Galerie(oblast: nil) } else {
            Obrazovka(nazev: "Oblasti", zdroj: v.oblasti, prazdne: { $0.isEmpty }, znak: "square.grid.2x2", nic: "Zatím žádné oblasti", obnov: { await v.obnovOblasti() }) { o in
                Karta {
                    VStack(spacing: 10) {
                        ForEach(o) { x in
                            NavigationLink(value: Slozka(id: x.id)) { radek(x) }.buttonStyle(.plain)
                            if x.id != o.last?.id { Cara() }
                        }
                    }
                }
                if v.umi.contains("vystupy") || v.galerieUlozena { NavigationLink(value: Slozka(id: nil)) { Karta { HStack(spacing: 12) { Ikona(znak: "rectangle.stack", strana: 40); Text("Všechny hotové věci").font(.body.weight(.medium)).multilineTextAlignment(.leading); Spacer(minLength: 0); Sipka() }.frame(minHeight: 44).contentShape(Rectangle()) } }.buttonStyle(.plain) }
            }
            .safeAreaInset(edge: .top) { if v.oblasti.data == nil { DnesniUkazky() } }
            } }
        }
        .onChange(of: v.zavriListy) { vystup = nil }
        .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
        .onAppear(perform: cil).onChange(of: v.cil) { cil() }
    }
    private func cil() {
        guard case .vystup(let id)? = v.cil else { return }
        v.cil = nil
        Task { vystup = await v.vystup(id) }
    }
    private func radek(_ o: Oblast) -> some View {
        HStack(spacing: 12) {
            LogoVeci(vec: .oblast(o.id, o.nazev, o.barva), strana: 40).rozvin("oblast:" + o.id, 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(Cesky.porrez(o.nazev)).font(.body.weight(o.neprectene > 0 ? .semibold : .medium))
                if o.ceka > 0 { Text("čeká na tebe: \(o.ceka)").font(.subheadline).foregroundStyle(Barva.akcent) }
            }
            Spacer()
            if o.ztisenoDo.map({ $0 > v.ted() }) ?? false { Image(systemName: "bell.slash").foregroundStyle(Barva.slabsi).accessibilityLabel("Ztišeno") }
            if o.neprectene > 0 { Text("\(o.neprectene)").font(.footnote.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 3).foregroundStyle(Barva.naBarve).background(Barva.akcent, in: Capsule()).accessibilityLabel("Nepřečtené: \(o.neprectene)") }
            Sipka()
        }.frame(minHeight: 44).contentShape(Rectangle())
    }
}

private struct DnesniUkazky: View {
    @Environment(Velin.self) var v
    @State private var u: [Vystup] = []
    @State private var kdy: Date?
    @State private var cerstve = false
    @State private var otevreny: Vystup?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !u.isEmpty {
                Nadpis("Naposledy ukázali agenti")
                if !cerstve, v.zkuseno, let kdy { StaraData(kdy: kdy) }
                ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 10) { ForEach(u) { x in Button { otevreny = x } label: { DlazdiceVystupu(v: x).frame(width: 150) }.buttonStyle(.plain) } } }
            }
        }
        .padding(.horizontal, 16)
        .task(id: v.spojeno) {
            if u.isEmpty, let s = Uloziste.nacti("api/ukazky") { u = Self.cti(J(data: s.data)); kdy = s.kdy }
            if let j = try? await v.nacti("api/ukazky") { u = Self.cti(j); cerstve = true; kdy = v.ted() } else { cerstve = false }
        }
        .onChange(of: v.zavriListy) { otevreny = nil }
        .sheet(item: $otevreny) { Prohlizec(vystup: $0).zakryt(list: true) }
    }
    private static func cti(_ j: J) -> [Vystup] { j.pole("ukazky").compactMap(Vystup.init).filter { $0.druh != "jine" }.reversed() }
}

struct OblastView: View {
    let id: String
    @Environment(Velin.self) var v
    @AppStorage private var galerie: Bool
    init(id: String) { self.id = id; _galerie = AppStorage(wrappedValue: false, "galerie:" + id) }
    var body: some View {
        let o = v.oblasti.data?.first { $0.id == id }
        VStack(spacing: 0) {
            Picker("Zobrazit", selection: $galerie) { Text("Rozhovor").tag(false); Text("Hotové věci").tag(true) }.pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 8)
            Group { if galerie { Galerie(oblast: id) } else { ChatView(chat: v.chat("oblast:" + id), nazev: Cesky.porrez(o?.nazev ?? id), vlozeny: true) } }.environment(\.bezPozadi, true)
        }
        .background(Pozadi()).hlavicka(.oblast(id, o?.nazev, o?.barva), o?.nazev ?? id, o.map { $0.ceka > 0 ? "čeká na tebe: \($0.ceka)" : $0.neprectene > 0 ? "nové: \($0.neprectene)" : "nic nového" }, tecka: o.map { $0.ceka > 0 || $0.neprectene > 0 ? Barva.akcent : Barva.nevim })
        .toolbar {
            Menu {
                if o?.ztisenoDo.map({ $0 > v.ted() }) ?? false { Button("Zrušit ztišení", systemImage: "bell") { ztis(nil) } }
                else { Button("Ztišit do rána", systemImage: "bell.slash") { ztis(rano(v.ted())) }; Button("Ztišit na týden", systemImage: "bell.slash") { ztis(v.ted().addingTimeInterval(7 * 86400)) } }
            } label: { Image(systemName: "bell") }.accessibilityLabel("Upozornění oblasti")
        }
        .onChange(of: v.chat("oblast:" + id).zpravy.last?.id, initial: true) { _, posl in
            guard let posl, v.spojeno, (o?.neprectene ?? 0) > 0 else { return }
            Task { _ = try? await v.posli("POST", "api/oblasti/\(v.cast(id))/precteno", ["az_do": posl]); await v.obnovOblasti() }
        }
    }
    private func ztis(_ kdy: Date?) { Task { if await v.akce({ try await v.posli("POST", "api/oblasti/\(v.cast(id))/ztis", ["do": kdy.map { Cas.iso($0) as Any } ?? NSNull()]) }) { await v.obnovOblasti() } } }
}

struct Galerie: View {
    let oblast: String?
    var vnorena = false
    var jen: String? = nil
    @State private var agent = ""
    @Environment(Velin.self) var v
    @State private var z = Zdroj<[Vystup]>()
    @State private var dal = false
    @State private var cte = false
    @State private var znovu = false
    @State private var otevreny: Vystup?
    @Namespace private var prostor
    private let sloupce = [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), alignment: .top)]
    var body: some View {
        Obrazovka(nazev: oblast.map { o in v.oblasti.data?.first { $0.id == o }.map { Cesky.porrez($0.nazev) } ?? "" } ?? "Hotové věci", zdroj: z, prazdne: { $0.isEmpty }, znak: "photo.on.rectangle", nic: oblast == nil ? "Zatím nic. Objeví se tu, co ti agenti ukážou." : "Zatím nic hotového", obnov: { await nacti() }) { nactene in
            let agenti = Array(Set(nactene.compactMap(\.agent))).sorted()
            if oblast == nil, jen == nil, agenti.count > 1 || !agent.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach([""] + agenti, id: \.self) { a in Button(a.isEmpty ? "Všichni" : Cesky.jmeno(a)) { agent = a }.buttonStyle(Tlacitko(hlavni: agent == a, naPozadi: true, vyska: 44)).accessibilityAddTraits(agent == a ? .isSelected : []) } } }
            }
            let kdo = jen ?? agent, vse = kdo.isEmpty ? nactene : nactene.filter { $0.agent == kdo }
            if vse.isEmpty { Poznamka(jen == nil ? "Od něj tu teď nic není." : dal ? "Mezi posledními věcmi od něj nic není, zkus načíst starší." : "Zatím neukázal nic hotového.") }
            let skupina = { (x: Vystup) in x.projekt ?? (oblast == nil ? x.cas.map { Cas.den($0, v.ted()) } : nil) ?? "Ostatní" }
            let projekty = vse.map(skupina).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            ForEach(projekty, id: \.self) { p in
                Nadpis(Cesky.nelamat(p))
                LazyVGrid(columns: sloupce, spacing: 10) { ForEach(vse.filter { skupina($0) == p }) { x in Button { otevreny = x } label: { DlazdiceVystupu(v: x) }.buttonStyle(Stisk()) } }
            }
            if dal { Button("Načíst starší") { Task { await nacti(pred: nactene.last?.id) } }.disabled(cte).padding() }
        }
        .onChange(of: v.zavriListy) { otevreny = nil }
        .fullScreenCover(item: $otevreny) { Prohlizec(vystup: $0).zakryt(list: true).rozvinuto($0.id).environment(\.prostor, prostor).environment(\.bezPozadi, false) }
        .environment(\.prostor, prostor).sensoryFeedback(.impact(weight: .light), trigger: otevreny?.id)
        .onChange(of: v.vystupyZmena) { Task { await nacti() } }
        .onChange(of: v.spojeno) { _, je in if je { Task { await nacti() } } }
        .onAppear { if z.data == nil, let u = Uloziste.nacti(cesta) { let j = J(data: u.data); z = Zdroj(data: j.pole("vystupy").compactMap(Vystup.init), kdy: j.cas("data_z") ?? u.kdy, pcSpi: j.b("pc_spi") ?? false); dal = j.b("starsi") ?? false } }
    }
    private var cesta: String { "api/vystupy" + (oblast.map { "?oblast=" + v.cast($0) } ?? "") }
    private func nacti(pred: String? = nil) async {
        guard !cte else { if pred == nil { znovu = true }; return }
        cte = true
        defer { cte = false; if znovu { znovu = false; Task { await nacti() } } }
        do {
            let j = try await v.nacti(cesta + (pred.map { (oblast == nil ? "?" : "&") + "pred=" + v.cast($0) } ?? ""), uloz: pred == nil)
            let n = j.pole("vystupy").compactMap(Vystup.init)
            let mame = z.data ?? [], jsouStarsi = j.b("starsi") ?? false
            let nove: [Vystup]
            if pred == nil {
                let s = Vystup.sluc(mame, melo: dal, prvni: n, ma: jsouStarsi)
                nove = s.data; dal = s.starsi
            } else { nove = mame + n.filter { x in !mame.contains { $0.id == x.id } }; dal = jsouStarsi }
            z = Zdroj(data: nove, kdy: j.cas("data_z") ?? v.ted(), pcSpi: j.b("pc_spi") ?? false)
        } catch is CancellationError {} catch Chyba.neumi { z = Zdroj(neumi: true) } catch { z.chyba = error.localizedDescription }
    }
}

struct DlazdiceVystupu: View {
    let v: Vystup
    @Environment(Velin.self) var velin
    @State private var nahled: UIImage?
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack {
                Rectangle().fill(Barva.plocha2)
                if let nahled { Image(uiImage: nahled).resizable().scaledToFill() }
                else { Image(systemName: v.druh == "video" ? "play.rectangle" : v.druh == "pdf" ? "doc.richtext" : "photo").font(.title).foregroundStyle(Barva.slabsi) }
                if v.druh == "video", nahled != nil { Image(systemName: "play.circle.fill").font(.largeTitle).foregroundStyle(.white).shadow(radius: 4) }
            }
            .frame(height: 130).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .rozvin(v.id, 18)
            .overlay(alignment: .bottomTrailing) { if let s = v.stopaz { Text(s).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(.black.opacity(0.65), in: Capsule()).padding(6) } }
            Text(Cesky.nelamat(v.popis)).font(.footnote).lineLimit(2).multilineTextAlignment(.leading)
            if v.cekaNaTebe { Text("čeká na tebe").font(.footnote.weight(.semibold)).foregroundStyle(Barva.akcent) }
            else if let r = v.rozhodnuti { Label(Cesky.nelamat(r), systemImage: "checkmark").font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) }
            if let c = v.cas { Text(Cas.stari(c, velin.ted())).font(.footnote).foregroundStyle(Barva.slabsi) }
        }
        .task(id: v.nahled) {
            guard nahled == nil, let n = v.nahled, let s = velin.spojeni, let d = try? await s.volej("GET", n, nil), let u = UIImage(data: d) else { return }
            nahled = await u.byPreparingThumbnail(ofSize: CGSize(width: 480, height: 480 * u.size.height / max(u.size.width, 1)))
        }
    }
}

struct Prohlizec: View {
    let vystup: Vystup
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @State private var soubor: URL?
    @State private var obrazek: UIImage?
    @State private var otazka: Int?
    @State private var chyba = ""
    @State private var prehravac: AVPlayer?
    @State private var pripominka = ""
    @State private var pisePripominku = false
    @State private var ptaSePredat = false
    @State private var cela = false
    @State private var celyPopis = false
    @State private var vyska: CGFloat = 200
    @State private var md5: String?
    @State private var uprava: SchvalitView.Uprava?
    @State private var ptaSeSchvalit = false
    @State private var zvuk = UUID()
    @State private var pokus = 0
    @Environment(\.scenePhase) private var faze
    private var smiHrat: Bool { uprava == nil && !v.hlasOtevren && v.kPotvrzeni == nil && faze == .active }
    private var ceka: Otazka? { rozhodnuto == nil ? v.otazky.first { $0.vystupId == vystup.id || $0.id == vystup.otazkaId } : nil }
    private var prevzato: Bool { v.predano[vystup.id]?.platiPro(vystup) ?? false }
    private var rozhodnuto: Rozhodnuti? { v.rozhodnuti.first { $0.vystup == vystup.id } }
    var body: some View {
        NavigationStack {
            GeometryReader { okno in
                let strop = okno.size.height * 0.6
                VStack(spacing: 0) {
                    obsah.frame(maxWidth: .infinity, maxHeight: .infinity)
                    ScrollView { panel.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { vyska = $0 } }
                        .scrollBounceBehavior(.basedOnSize).frame(height: cela ? 0 : min(vyska, strop)).opacity(cela ? 0 : 1).allowsHitTesting(!cela).accessibilityHidden(cela)
                    if !cela, vyska > strop + 1 { Label("Níž je toho víc, posuň.", systemImage: "arrow.up.and.down").font(.footnote.weight(.medium)).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity).padding(.vertical, 8) }
                }
            }
            .background(Pozadi()).navigationBarTitleDisplayMode(.inline).vec(.vystup(vystup))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { zavri() } label: { Image(systemName: "chevron.down") }.accessibilityLabel("Zavřít") }
                ToolbarItem(placement: .principal) { HlavickaVeci(vec: .vystup(vystup), nazev: vystup.popis, pod: ceka != nil ? "čeká na tebe" : rozhodnuto?.hlaska ?? vystup.rozhodnuti ?? vystup.agent.map(Cesky.jmeno), tecka: ceka != nil ? Barva.akcent : nil) }
                ToolbarItem(placement: .topBarTrailing) { Button { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil); withAnimation { cela.toggle() } } label: { Image(systemName: cela ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") }.accessibilityLabel(cela ? (ceka == nil ? "Zpět" : "Zpět k otázce") : "Celá obrazovka") }
                ToolbarItem(placement: .topBarTrailing) { if let soubor { ShareLink(item: soubor) } }
            }
        }
        .onAppear { if let k = v.koncepty["vystup" + vystup.id] { pripominka = k; pisePripominku = true } }
        .task(id: pokus) { await stahni() }
        .onChange(of: smiHrat) { _, s in if !s { prehravac?.pause() } }
        .onDisappear { prehravac?.pause(); prehravac?.replaceCurrentItem(with: nil); Kino.ticho(zvuk) }
        .sheet(item: $uprava) { u in UpravaVidea(o: u.o, x: u.x, cas: u.cas, md5: u.md5, poslano: { zavri() }).zakryt(list: true) }
        .confirmationDialog("Schválit a poslat \(Soukrome.komu)?", isPresented: $ptaSeSchvalit, titleVisibility: .visible) {
            Button("Schválit a poslat") { schval(predat: true) }
            Button("Zpět", role: .cancel) {}
        } message: { Text("Porrez pošle čisté video \(Soukrome.kam). Pár vteřin to půjde vrátit.") }
    }
    @ViewBuilder private var obsah: some View {
        if let soubor {
            switch vystup.druh {
            case "video": VideoPlayer(player: prehravac).aspectRatio(CGFloat(vystup.sirka ?? 9) / CGFloat(max(vystup.vyska ?? 16, 1)), contentMode: .fit).scaleEffect(cela ? 1 : 1.008).clipShape(RoundedRectangle(cornerRadius: cela ? 0 : 26, style: .continuous)).shadow(color: .black.opacity(cela ? 0 : 0.18), radius: 14, y: 8).padding(cela ? 0 : 10)
            case "pdf": PdfView(url: soubor)
            case "obrazek": if let i = obrazek { Zvetseni(rozmer: i.size) { Image(uiImage: i).resizable() } } else { Prazdno(znak: "photo", text: "Obrázek nejde otevřít") }
            default: Prazdno(znak: "doc", text: vystup.nazev)
            }
        } else if !chyba.isEmpty {
            ScrollView { VStack(spacing: 0) { DlazdiceVystupu(v: vystup).environment(\.prostor, nil).frame(maxWidth: 220).padding(.top, 20); Prazdno(znak: v.pcSpi ? "moon.zzz" : "exclamationmark.triangle", text: chyba); if vystup.souborPryc == nil { Button("Zkusit znovu") { pokus += 1 }.buttonStyle(Tlacitko(naPozadi: true)) } }.frame(maxWidth: .infinity) }
        }
        else { ProgressView("Stahuji" + (vystup.mega.map { " " + $0 } ?? "") + "…") }
    }
    private var panel: some View {
        VStack(alignment: .leading, spacing: 8) {
            if ceka == nil { Text(Cesky.nelamat(vystup.popis)).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading) }
            else {
                Button { celyPopis.toggle() } label: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Cesky.nelamat(vystup.popis)).font(.subheadline).lineLimit(celyPopis ? nil : 1).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: celyPopis ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi)
                    }.frame(minHeight: 36).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint(celyPopis ? "Zkrátí popis" : "Ukáže celý popis")
            }
            if let o = ceka { Group { if o.oVideu { rozhodovani(o) } else { KartaOtazky(o: o) } }.id(o.id).onAppear { otazka = o.id } }
            else {
                if let a = vystup.agent, !a.isEmpty { Text("Dělal: \(Cesky.jmeno(a))").font(.footnote).foregroundStyle(Barva.slabsi) }
                if let i = otazka ?? vystup.otazkaId, let t = v.vyrizeno[i] { Label(Cesky.nelamat(t), systemImage: "info.circle").font(.subheadline.weight(.medium)) }
            }
            if ceka == nil { predani }
            if ceka?.oVideu == true, chyba.isEmpty { EmptyView() }
            else if ceka != nil, !pisePripominku, pripominka.isEmpty { Button("Napsat připomínku") { pisePripominku = true }.buttonStyle(Textove()).font(.footnote) }
            else {
                HStack {
                    TextField("Připomínka", text: $pripominka, prompt: Text("Napsat připomínku").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...4).padding(12).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onChange(of: pripominka) { v.koncepty["vystup" + vystup.id] = pripominka.isEmpty ? nil : pripominka; if !pripominka.isEmpty { pisePripominku = true } }
                    Button("Poslat") { posli() }.buttonStyle(Tlacitko(hlavni: true)).disabled(pripominka.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if ceka != nil { Text("Připomínka se jen pošle agentovi, otázka zůstane otevřená.").font(.footnote).foregroundStyle(Barva.slabsi) }
            }
            if let d = vystup.disk { Link(destination: d) { Label("Otevřít na Disku", systemImage: "arrow.up.right.square") }.buttonStyle(Tlacitko(naPozadi: true)) }
        }.padding(.horizontal, 16).padding(.vertical, 10)
    }
    private func rozhodovani(_ o: Otazka) -> some View {
        VStack(spacing: 6) {
            if !vystup.minule.isEmpty { Label("Minule: " + vystup.minule.joined(separator: ", "), systemImage: "arrow.uturn.left").font(.footnote).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading) }
            if let n = v.nejiste[o.id] { Label(n, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Barva.pozor) }
            HStack(spacing: 10) {
                Button { schval(predat: false) } label: { Label("Schválit", systemImage: "checkmark") }.buttonStyle(Velke(barva: Barva.hlavni))
                Button { prehravac?.pause(); uprava = .init(o: o, x: vystup, cas: prehravac?.currentTime().seconds ?? 0, md5: md5) } label: { Label((v.poznamky[vystup.id] ?? []).isEmpty ? "Upravit" : "Upravit (\(v.poznamky[vystup.id]!.count))", systemImage: "pencil") }.buttonStyle(Velke())
            }.disabled(md5 == nil)
            HStack(spacing: 36) {
                Button { ptaSeSchvalit = true } label: { Label(Soukrome.komu, systemImage: "paperplane") }.disabled(md5 == nil)
                Button { zavri() } label: { Label("Později", systemImage: "clock") }
            }.buttonStyle(Textove()).font(.subheadline.weight(.semibold))
        }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private func schval(predat: Bool) {
        guard let o = ceka, o.oVideu, let md5, let volba = o.moznosti.first else { return }
        guard v.rozhodni(Rozhodnuti(otazka: o.id, vystup: vystup.id, popis: vystup.popis, volba: volba, md5: md5, schvaleno: true, predat: predat, odejde: Date().addingTimeInterval(Rozhodnuti.vraceni))) else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        zavri()
    }
    @ViewBuilder private var predani: some View {
        let z = v.zadosti.first { $0.vystup == vystup.id }
        if let r = rozhodnuto { Label(Cesky.porrez(r.hlaska) + ", čeká na odeslání", systemImage: "clock.arrow.circlepath").font(.footnote).foregroundStyle(Barva.slabsi) }
        if let c = z?.chyba { Label("\(Soukrome.komu) se to neposlalo: \(c)", systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(Barva.pozor) }
        else if z != nil { Label("Čeká na odeslání", systemImage: "clock.arrow.circlepath").font(.footnote).foregroundStyle(Barva.slabsi) }
        else if prevzato { Label("Porrez posílá \(Soukrome.komu)", systemImage: "paperplane").font(.footnote).foregroundStyle(Barva.slabsi) }
        else if let p = vystup.predani { Label(Cesky.nelamat(p), systemImage: vystup.predaniChyba ? "exclamationmark.triangle" : "paperplane").font(.footnote).foregroundStyle(vystup.predaniChyba ? Barva.pozor : Barva.slabsi) }
        if vystup.jdePredat, !prevzato, z == nil || z?.chyba != nil {
            Button { ptaSePredat = true } label: { Label("Poslat \(Soukrome.komu)", systemImage: "paperplane") }.buttonStyle(Tlacitko())
                .confirmationDialog("Poslat \(Soukrome.komu)?", isPresented: $ptaSePredat, titleVisibility: .visible) {
                    Button("Poslat") { v.predej(ZadostPredani(vystup: vystup.id, popis: vystup.popis, md5: vystup.md5, znala: vystup.predaniCas)) }
                    Button("Zpět", role: .cancel) {}
                } message: { Text("Porrez pošle čisté video \(Soukrome.kam).") }
        }
    }
    private func stahni() async {
        if let p = vystup.souborPryc { chyba = p; return }
        chyba = ""
        do {
            let u = try await v.soubor(vystup)
            if vystup.druh == "video" {
                let otisk = await Kino.md5(u), p = AVPlayer(url: u)
                for _ in 0..<300 where p.currentItem?.status == .unknown { try await Task.sleep(for: .milliseconds(50)) }
                try Task.checkCancellation()
                guard p.currentItem?.status == .readyToPlay, let otisk else { throw Chyba.text(p.currentItem?.status == .failed ? "Video se v telefonu nedá přehrát." : "Video se nepodařilo připravit.") }
                Kino.zvuk(zvuk); prehravac = p; md5 = otisk
                if smiHrat { p.play() }
            }
            if vystup.druh == "obrazek", let i = UIImage(contentsOfFile: u.path) { obrazek = await i.byPreparingForDisplay() ?? i }
            soubor = u
        } catch is CancellationError {} catch { chyba = error.localizedDescription }
    }
    private func posli() {
        let t = pripominka.trimmingCharacters(in: .whitespacesAndNewlines), co = "„\(vystup.popis)“ (výstup č. \(vystup.id)\((vystup.soubor ?? (vystup.nazev.isEmpty ? nil : vystup.nazev)).map { ", soubor " + $0 } ?? ""))"
        if let a = vystup.agent, v.umi.contains("agent"), v.psatelni.contains(a) { _ = v.zarad("Připomínka k \(co): \(t)", kontext: "agent:" + a) }
        else { _ = v.zarad("Připomínka k ukázce \(co)\(vystup.agent.map { ", dělal ji \($0)" } ?? ""), předej ji prosím: \(t)", kontext: "jarvis") }
        pripominka = ""; v.koncepty["vystup" + vystup.id] = nil; v.hlaska = "Připomínka odchází."
        zavri()
    }
}
private struct Velke: ButtonStyle {
    var barva: Color?
    @Environment(\.isEnabled) private var jde
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(barva == nil ? Barva.text : Barva.naBarve).frame(maxWidth: .infinity, minHeight: 50)
            .background { if let barva { RoundedRectangle(cornerRadius: 25, style: .continuous).fill(barva) } else { Color.clear.sklo(25) } }
            .scaleEffect(c.isPressed ? 0.97 : 1).opacity(!jde ? 0.45 : c.isPressed ? 0.85 : 1).animation(.snappy(duration: 0.18), value: c.isPressed).contentShape(Rectangle())
    }
}
struct Zvetseni<O: View>: View {
    let rozmer: CGSize
    @ViewBuilder var obsah: O
    @State private var m: CGFloat = 1
    @GestureState private var g: CGFloat = 1
    var body: some View {
        GeometryReader { okno in
            let z = max(1, m * g)
            let k = min(okno.size.width / max(rozmer.width, 1), okno.size.height / max(rozmer.height, 1)) * z
            ScrollView([.horizontal, .vertical], showsIndicators: false) { obsah.frame(width: rozmer.width * k, height: rozmer.height * k).frame(minWidth: okno.size.width, minHeight: okno.size.height) }
            .defaultScrollAnchor(.center)
            .gesture(MagnifyGesture().updating($g) { x, s, _ in s = x.magnification }.onEnded { m = min(5, max(1, m * $0.magnification)) })
            .onTapGesture(count: 2) { withAnimation { m = m > 1 ? 1 : 2.5 } }
        }
    }
}
struct PdfView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView { let v = PDFView(); v.autoScales = true; v.document = PDFDocument(url: url); return v }
    func updateUIView(_ v: PDFView, context: Context) {}
}
