import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ChatView: View {
    @Environment(Velin.self) var v
    @ObservedObject var chat: Chat
    let nazev: String
    var vlozeny = false
    var hlavni = false
    private var text: String { get { chat.koncept } nonmutating set { chat.koncept = newValue } }
    @Environment(\.dynamicTypeSize) private var pismo
    @State private var vyber: String?
    @StateObject private var diktat = Diktat()
    @FocusState private var pise: Bool
    @State private var foto: PhotosPickerItem?
    @State private var soubory = false
    @State private var fotky = false
    private var prilohy: [Priloha] { get { chat.prilohy } nonmutating set { chat.prilohy = newValue } }
    @State private var nahrava = false
    @State private var drziDo = Date.distantPast
    @State private var pokynyOtevrene = false
    @State private var skok: Pokyn.Cast?
    @State private var odRadku: String?
    private var ukazane: ArraySlice<RadekChatu> {
        if let o = odRadku, let i = chat.radky.firstIndex(where: { $0.id == o }) { return chat.radky[i...] }
        return chat.radky.suffix(Self.naraz)
    }
    private static let naraz = 30
    @State private var vystup: Vystup?
    @State private var priloha: PrilohaZpravy?

    struct Priloha: Identifiable, Equatable { let id: String, nazev: String }

    var body: some View {
        VStack(spacing: 0) {
            if chat.kontext == "jarvis", let p = v.pokyny, !p.isEmpty { PruhPokynu(pokyny: p) { pokynyOtevrene = true } }
            seznam
            if let c = chat.chyba { Label(c, systemImage: "wifi.slash").font(.footnote).foregroundStyle(Barva.slabsi).padding(.horizontal, 16).padding(.vertical, 6) }
            PruhPrubehu(prubehy: v.prubehy(chat.kontext), nejvys: pise ? 1 : 4)
            if chat.kontext == "jarvis", !pise { PraveDela() }
            vstup
        }
        .background(Pozadi())
        .task(id: chat.kontext) {
            while !Task.isCancelled {
                await chat.obnov()
                try? await Task.sleep(nanoseconds: !chat.nacteno && chat.chyba == nil ? 1_500_000_000 : chat.pracuje || !chat.fronta.isEmpty ? 3_000_000_000 : 20_000_000_000)
            }
        }
        .photosPicker(isPresented: $fotky, selection: $foto, matching: .images)
        .onChange(of: foto) { _, f in if let f { foto = nil; Task { await nahrajFotku(f) } } }
        .fileImporter(isPresented: $soubory, allowedContentTypes: [.item]) { r in if case .success(let u) = r { Task { await nahrajSoubor(u) } } }
        .onDisappear { diktat.konec() }
        .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
        .sheet(item: $priloha) { ProhlizecPrilohy(p: $0).zakryt(list: true) }
        .sheet(isPresented: $pokynyOtevrene) { PokynyList { skok = $0 }.zakryt(list: true) }
        .onChange(of: v.zavriListy) { pokynyOtevrene = false; vystup = nil; priloha = nil }
    }

    private var seznam: some View {
        ScrollViewReader { p in
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if chat.starsi || ukazane.count < chat.radky.count { Button("Načíst starší") { Task { await dalsiStarsi(p) } }.font(.footnote).frame(maxWidth: .infinity, minHeight: 44) }
                    if chat.radky.isEmpty && chat.fronta.isEmpty {
                        if chat.nacteno || chat.chyba != nil { Prazdno(znak: "bubble.left.and.bubble.right", text: "Zatím žádné zprávy") } else { Kostra(kolik: 3) }
                    }
                    ForEach(ukazane) { r in
                        Group {
                            switch r {
                            case .zprava(let z): radek(z)
                            case .vystupy(let x): ukazano(x)
                            }
                        }.id(r.id)
                    }
                    ForEach(chat.fronta) { f in cekajici(f).id(f.klic) }
                    if !chat.rozepsane.isEmpty { odpovedi(chat.rozepsane, nil) }
                    if chat.pracuje && !v.spojeno && v.zkuseno { stitek("Spojení spadlo, odpověď možná není celá.", "wifi.slash") }
                    else if chat.pracuje && !v.zastaveno { Pracuje(kdo: komu, pise: !chat.rozepsane.isEmpty) }
                    Color.clear.frame(height: 1).id("konec")
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(.bottom).mekkyNahore()
            .onChange(of: [chat.zpravy.last?.id, chat.vystupy.last?.id]) { if drziDo < Date() { withAnimation { p.scrollTo("konec", anchor: .bottom) } } }
            .onChange(of: chat.fronta.map { "\($0.klic) \($0.stav)" }) { s, n in if n.count >= s.count { naKonec(p) } }
            .onChange(of: chat.nacteno) { naKonec(p) }
            .onChange(of: chat.pracuje) { if chat.pracuje, !chat.fronta.isEmpty || chat.zpravy.last?.moje == true { naKonec(p) } }
            .onChange(of: chat.rozepsane) { if drziDo < Date() { p.scrollTo("konec", anchor: .bottom) } }
            .onAppear { naKonec(p); cil(p) }
            .onChange(of: skok) { skokNaPokyn(p) }
            .onChange(of: v.cil) { cil(p) }
        }
    }
    private func naKonec(_ p: ScrollViewProxy) {
        guard drziDo < Date() else { return }
        withAnimation { p.scrollTo("konec", anchor: .bottom) }
        Task { try? await Task.sleep(for: .milliseconds(350)); if drziDo < Date() { withAnimation { p.scrollTo("konec", anchor: .bottom) } } }
    }
    private func dalsiStarsi(_ p: ScrollViewProxy) async {
        guard let ted = ukazane.first?.id else { await chat.nactiStarsi(); return }
        odRadku = ted
        if chat.radky.first?.id == ted { await chat.nactiStarsi() }
        guard let i = chat.radky.firstIndex(where: { $0.id == ted }), i > 0 else { return }
        odRadku = chat.radky[max(0, i - Self.naraz)].id
        try? await Task.sleep(nanoseconds: 60_000_000)
        p.scrollTo(ted, anchor: .top)
    }
    private func cil(_ p: ScrollViewProxy) {
        guard case .zprava(let id)? = v.cil, hlavni else { return }
        v.cil = nil
        skoc(p) { _ in chat.zpravy.first { $0.id == id || $0.zpravaId == id }?.id }
    }
    private func skokNaPokyn(_ p: ScrollViewProxy) {
        guard let c = skok else { return }
        skok = nil
        skoc(p) { Pokyn.najdi(c, v: chat.zpravy, presne: $0) }
    }
    private func skoc(_ p: ScrollViewProxy, _ radek: @escaping (_ presne: Bool) -> String?) {
        drziDo = Date().addingTimeInterval(20)
        Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            for _ in 0..<6 where radek(true) == nil && chat.starsi && v.spojeno { await chat.nactiStarsi() }
            guard let r = radek(chat.starsi) else {
                drziDo = .distantPast
                v.hlaska = !chat.starsi ? "Tahle zpráva v rozhovoru není." : v.spojeno ? "Zpráva je starší. Dej nahoře Načíst starší." : "Bez spojení ji nejde dohledat."
                return
            }
            if !ukazane.contains(where: { $0.id == r }), let i = chat.radky.firstIndex(where: { $0.id == r }) { odRadku = chat.radky[max(0, i - 5)].id }
            try? await Task.sleep(nanoseconds: 150_000_000)
            withAnimation { p.scrollTo(r, anchor: .center) }
        }
    }

    @ViewBuilder private func radek(_ z: Zprava) -> some View {
        if z.moje {
            VStack(alignment: .trailing, spacing: 4) {
                if !z.text.isEmpty || z.prilohyInfo.isEmpty { bublina(z.text, z.prilohyInfo.isEmpty ? z.prilohy : []) }
                if !z.prilohyInfo.isEmpty { prilohyNahledy(z.prilohyInfo) }
                switch z.stav {
                case .ceka:
                    HStack(spacing: 14) {
                        stitek(v.pcSpi && chat.kontext != "jarvis" ? "čeká na PC" : "čeká, až si ji \(komu) přečte", "clock")
                        if v.umi.contains("klic") { Button("Zrušit") { Task { await v.zrus(z, chat) } }.buttonStyle(Textove()).font(.footnote) }
                    }
                case .nejiste, .selhalo:
                    HStack(spacing: 14) {
                        Label(z.stav == .nejiste ? "Nevím, jestli došla" : "Nedošla", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Barva.pozor)
                        if !chat.fronta.contains(where: { $0.nahrazuje == z.klic }) { Button("Poslat znovu") { v.znovu(z, kontext: chat.kontext) }.buttonStyle(Textove()).fontWeight(.semibold) }
                    }.font(.footnote)
                case .odeslano: EmptyView()
                }
                if let n = Chat.poznamka(chat.konce[z.id] ?? z.zpravaId.flatMap { chat.konce[$0] }, agent: chat.kontext.hasPrefix("agent:") ? Cesky.jmeno(String(chat.kontext.dropFirst(6))) : nil) { stitek(n, "exclamationmark.triangle") }
            }
            .frame(maxWidth: .infinity, alignment: .trailing).contextMenu { kopirovat(z.text) }
        } else { odpovedi(z.text, z).contextMenu { kopirovat(z.text); Button("Přečíst nahlas", systemImage: "speaker.wave.2") { diktat.precti(z.text) } } }
    }
    private var komu: String {
        if chat.kontext.hasPrefix("agent:") { return Cesky.jmeno(String(chat.kontext.dropFirst(6))) }
        return chat.kontext == "jarvis" ? "Porrez" : "agent"
    }
    private func jmeno(_ id: String) -> String { id.lowercased() == "jarvis" ? "Porrez" : Cesky.jmeno(id) }
    private func bublina(_ t: String, _ p: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !t.isEmpty { Text(Cesky.nelamat(t)) }
            ForEach(p, id: \.self) { Label($0, systemImage: "paperclip").font(.footnote) }
        }
        .foregroundStyle(.white).tint(.white).padding(.horizontal, 17).padding(.vertical, 12)
        .background(Barva.bublina, in: UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 24, bottomTrailingRadius: 7, topTrailingRadius: 24, style: .continuous)).padding(.leading, 48)
    }
    private func odpovedi(_ t: String, _ z: Zprava?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if chat.kontext != "jarvis", let k = z?.ode, !k.isEmpty { HStack(spacing: 8) { Autor(jmeno: k); Text(jmeno(k)).font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi) } }
            TextOdpovedi(text: t, karty: true)
            if z != nil { ForEach(KartaVystupu.cisla(t).filter { c in !chat.vystupy.contains { $0.id == c } }, id: \.self) { id in KartaVystupu(id: id) { vystup = $0 } } }
            HStack(spacing: 8) {
                if let c = z?.cas { Text(Cas.stari(c, v.ted())) }
                if z?.odpovedel == "server" { Label("omezený režim, PC spí", systemImage: "moon.zzz") }
            }.font(.footnote).foregroundStyle(Barva.slabsi)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }
    private func ukazano(_ x: [Vystup]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let k = x.first?.agent, !k.isEmpty, chat.kontext != "jarvis" || k.lowercased() != "jarvis" { HStack(spacing: 8) { Autor(jmeno: k); Text(jmeno(k)).font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi) } }
            HStack(alignment: .top, spacing: 10) {
                ForEach(x) { i in
                    VStack(alignment: .leading, spacing: 8) {
                        MalyNahled(cesta: i.nahled, druh: i.druh, pomer: Nahledy.pomer(i.sirka, i.vyska, i.druh), stopaz: i.stopaz, popis: i.popis, vedle: x.count > 1) { vystup = i }
                        if !i.popis.isEmpty { Text(Cesky.nelamat(i.popis)).font(.subheadline).foregroundStyle(Barva.text).lineLimit(3) }
                        if i.cekaNaTebe, let o = i.otazkaId, v.vyrizeno[o] == nil {
                            Button { v.cil = .otazka(o); v.zalozka = .schvalit } label: { Label("Rozhodnout", systemImage: "checkmark.circle") }.buttonStyle(Textove()).font(.subheadline.weight(.semibold)).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        else if let r = i.rozhodnuti { Label(Cesky.nelamat(r), systemImage: "checkmark").font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2) }
                        else if let s = i.souborPryc { Text(s).font(.footnote).foregroundStyle(Barva.slabsi) }
                    }.frame(maxWidth: x.count > 1 ? .infinity : nil, alignment: .leading)
                }
            }
            if let c = x.last?.chatCas { Text(Cas.stari(c, v.ted())).font(.footnote).foregroundStyle(Barva.slabsi) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }
    private func prilohyNahledy(_ p: [PrilohaZpravy]) -> some View {
        let videt = p.filter { $0.nahled != nil || $0.druh == "obrazek" }, jine = p.filter { $0.nahled == nil && $0.druh != "obrazek" }
        return VStack(alignment: .trailing, spacing: 8) {
            ForEach(Array(stride(from: 0, to: videt.count, by: 2)), id: \.self) { i in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(videt[i..<min(i + 2, videt.count)]) { x in MalyNahled(cesta: x.nahled, druh: x.druh, pomer: Nahledy.pomer(x.sirka, x.vyska, x.druh), stopaz: nil, popis: x.nazev, vedle: i + 1 < videt.count) { priloha = x } }
                }
            }
            ForEach(jine) { x in
                Button { priloha = x } label: { Label(x.nazev, systemImage: "paperclip").font(.subheadline).foregroundStyle(Barva.text).lineLimit(1).padding(.horizontal, 14).frame(minHeight: 44).sklo(18) }.buttonStyle(Stisk())
            }
        }.padding(.leading, 48)
    }
    private func stitek(_ t: String, _ i: String) -> some View { Label(t, systemImage: i).font(.footnote).foregroundStyle(Barva.slabsi) }
    private func kopirovat(_ t: String) -> some View { Button("Kopírovat", systemImage: "doc.on.doc") { UIPasteboard.general.string = t } }

    private func cekajici(_ f: KOdeslani) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            bublina(f.text, f.prilohy.isEmpty ? [] : [Cesky.pocet(f.prilohy.count, "příloha", "přílohy", "příloh")]).opacity(f.stav == .odeslano ? 1 : 0.92)
            switch f.stav {
            case .ceka: stitek(v.spojeno ? "odesílá se" : "odejde, až se server ozve", "clock")
            case .odeslano: stitek("odesláno", "checkmark")
            case .nejiste: vyreseni("Nevím, jestli došla", f)
            case .selhalo: vyreseni("Neodeslalo se", f)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .contextMenu { kopirovat(f.text); if f.stav == .ceka, v.posilaSe != f.klic { Button("Zrušit", systemImage: "trash", role: .destructive) { v.zahod(f.klic) } } }
    }
    private func vyreseni(_ t: String, _ f: KOdeslani) -> some View {
        let r = pismo.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return r {
            Label(t, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Barva.pozor)
            Button("Poslat znovu") { v.znovu(f.klic) }.buttonStyle(Textove()).fontWeight(.semibold)
            Button("Smazat") { v.zahod(f.klic) }.buttonStyle(Textove())
        }.font(.footnote)
    }

    private var vstup: some View {
        VStack(spacing: 6) {
            if !prilohy.isEmpty || nahrava {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(prilohy) { p in
                            Button { prilohy.removeAll { $0 == p } } label: { Label(p.nazev, systemImage: "xmark.circle.fill").font(.footnote).lineLimit(1) }
                                .padding(.horizontal, 12).padding(.vertical, 8).background(Barva.plocha, in: Capsule()).accessibilityLabel("Odebrat \(p.nazev)")
                        }
                        if nahrava { ProgressView().padding(.horizontal, 8) }
                    }
                }
            }
            HStack(alignment: .bottom, spacing: 2) {
                if !v.umi.contains("prilohy") {
                    Button { v.hlaska = v.spojeno ? "Posílat přílohy server zatím neumí." : "Přílohy jdou poslat, až se server ozve." } label: { plus }.accessibilityLabel("Přidat přílohu")
                } else {
                    Menu {
                        Button("Fotka", systemImage: "photo") { fotky = true }
                        Button("Soubor", systemImage: "doc") { soubory = true }
                    } label: { plus }.accessibilityLabel("Přidat přílohu")
                }
                TextField("Zpráva", text: $chat.koncept, prompt: Text(diktat.bezi ? "Poslouchám…" : pismo.isAccessibilitySize ? "Zpráva" : (chat.kontext == "jarvis" ? "Napiš Porrezovi" : "Napiš: " + Cesky.jmeno(nazev))).foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...6).focused($pise).padding(.vertical, 10).frame(minHeight: 44)
                let zastavit = chat.pracuje && !v.zastaveno && prazdny && v.umi.contains("zastav") && !chat.kontext.hasPrefix("oblast:")
                if diktat.bezi || !prazdny || zastavit {
                    Button { mikrofon() } label: { Image(systemName: diktat.bezi ? "stop.circle.fill" : "mic").font(.system(size: 20, weight: .medium)).frame(width: 40, height: 44).foregroundStyle(diktat.bezi ? Barva.chyba : Barva.slabsi) }.accessibilityLabel(diktat.bezi ? "Ukončit diktování" : "Diktovat")
                    if zastavit { kolecko("stop.fill", "Zastavit tuhle odpověď", Barva.hlavni) { Task { await v.zastavOdpoved(chat) } } }
                    else { kolecko("arrow.up", "Odeslat", Barva.kolecko, odesli).disabled(prazdny || nahrava) }
                } else { kolecko("mic", "Diktovat", Barva.kolecko, mikrofon) }
            }
            .padding(6).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay { if diktat.bezi { RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Barva.akcent, lineWidth: 2) } }
            .shadow(color: Barva.stin, radius: 12, y: 6).animation(.snappy(duration: 0.22), value: prazdny)
            if !diktat.chyba.isEmpty { Text(diktat.chyba).font(.footnote).foregroundStyle(Barva.pozor) }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }
    private var prazdny: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && prilohy.isEmpty }
    private var plus: some View { Image(systemName: "plus").font(.system(size: 21, weight: .medium)).foregroundStyle(Barva.slabsi).frame(width: 44, height: 44).contentShape(Rectangle()) }
    private func mikrofon() { diktat.prepni(text) { text = $0 } }
    private func kolecko(_ i: String, _ popis: String, _ barva: Color, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Kolecko(znak: i, barva: barva) }.buttonStyle(Stisk()).frame(width: 44, height: 44).accessibilityLabel(popis)
    }
    private func odesli() {
        guard !prazdny else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        diktat.konec(); drziDo = .distantPast
        _ = v.zarad(text.trimmingCharacters(in: .whitespacesAndNewlines), kontext: chat.kontext, prilohy: prilohy.map(\.id))
        text = ""; prilohy = []
    }

    private func nahrajFotku(_ f: PhotosPickerItem) async {
        guard let d = try? await f.loadTransferable(type: Data.self), let o = UIImage(data: d) else { v.hlaska = "Fotku se nepodařilo načíst."; return }
        let nej = max(o.size.width, o.size.height), m = min(1, 3000 / max(nej, 1)), s = CGSize(width: o.size.width * m, height: o.size.height * m)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        let j = UIGraphicsImageRenderer(size: s, format: fmt).jpegData(withCompressionQuality: 0.88) { _ in o.draw(in: CGRect(origin: .zero, size: s)) }
        await nahraj(j, "fotka-\(Cas.hodiny(Date()).replacingOccurrences(of: ":", with: "")).jpg", "image/jpeg")
    }
    private func nahrajSoubor(_ u: URL) async {
        let pristup = u.startAccessingSecurityScopedResource(); defer { if pristup { u.stopAccessingSecurityScopedResource() } }
        let n = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard n <= 20 * 1024 * 1024 else { v.hlaska = "Soubor je větší než 20 MB."; return }
        guard let d = try? Data(contentsOf: u) else { v.hlaska = "Soubor se nepodařilo přečíst."; return }
        await nahraj(d, u.lastPathComponent, UTType(filenameExtension: u.pathExtension)?.preferredMIMEType ?? "application/octet-stream")
    }
    private func nahraj(_ d: Data, _ nazev: String, _ mime: String) async {
        guard d.count <= 20 * 1024 * 1024 else { v.hlaska = "Soubor je větší než 20 MB."; return }
        nahrava = true; defer { nahrava = false }
        await v.akce {
            guard let s = v.spojeni else { throw Chyba.odhlaseno }
            guard let id = J(data: try await s.nahraj("api/prilohy?nazev=" + v.cast(nazev), d, mime: mime)).s("id") else { throw Chyba.text("Server přílohu nepřijal.") }
            prilohy.append(Priloha(id: id, nazev: nazev))
        }
    }
}

struct Kolecko: View {
    let znak: String, barva: Color
    @Environment(\.isEnabled) private var jde
    var body: some View {
        Image(systemName: znak).font(.system(size: 19, weight: .semibold)).foregroundStyle(jde ? Barva.naBarve : Barva.slabsi).contentTransition(.symbolEffect(.replace))
            .frame(width: 42, height: 42).background(jde ? barva : Barva.plocha2, in: Circle())
    }
}

struct Autor: View {
    let jmeno: String
    var body: some View { if jmeno.isEmpty || jmeno.lowercased() == "jarvis" { Znacka() } else { LogoVeci(vec: .agent(jmeno), strana: 24) } }
}

private struct KartaVystupu: View {
    let id: String
    let otevri: (Vystup) -> Void
    @Environment(Velin.self) var v
    @State private var x: Vystup?
    @State private var obraz: UIImage?
    private static var nactene: [String: (Vystup, UIImage?)] = [:]
    private static var neni: Set<String> = []
    static func cisla(_ t: String) -> [String] {
        var r: [String] = [], kde = t.startIndex..<t.endIndex
        while r.count < 2, let m = t.range(of: #"(?i)(?<!\p{L})výstup(u|em)?\s+(č\.\s*)?\d+(?!\d)(?!\s*(hod|minut|min\b|dn[íyů]|sek|kr\b|%))"#, options: .regularExpression, range: kde) { let c = String(t[m].split(whereSeparator: { !$0.isNumber }).last ?? ""); if !r.contains(c) { r.append(c) }; kde = m.upperBound..<t.endIndex }
        return r
    }
    var body: some View {
        VStack(spacing: 0) {
            if let x {
                Button { otevri(x) } label: {
                    HStack(spacing: 14) {
                        Group { if let obraz { Image(uiImage: obraz).resizable().scaledToFill() } else { Ikona(znak: x.druh == "video" ? "play.rectangle" : x.druh == "pdf" ? "doc.richtext" : "photo", strana: 62) } }
                            .frame(width: 62, height: 82).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(Cesky.nelamat(x.popis)).font(.body.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(2).multilineTextAlignment(.leading)
                            Text(x.cekaNaTebe ? "čeká na tebe" : x.rozhodnuti.map(Cesky.nelamat) ?? x.agent.map(Cesky.jmeno) ?? "").font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Label(x.druh == "video" ? "Pustit" : "Otevřít", systemImage: x.druh == "video" ? "play.fill" : "arrow.up.right").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.naBarve).lineLimit(1).fixedSize().padding(.horizontal, 15).frame(minHeight: 42).background(Barva.hlavni, in: Capsule()).dynamicTypeSize(...DynamicTypeSize.xLarge)
                    }.padding(11).sklo(24).contentShape(Rectangle())
                }.buttonStyle(Stisk()).accessibilityElement(children: .combine).transition(.opacity)
            }
        }.frame(maxWidth: .infinity)
        .task(id: v.spojeno) {
            if let n = Self.nactene[id] { x = n.0; obraz = n.1 }
            guard !Self.neni.contains(id), let j = try? await v.nacti("api/vystupy?id=\(v.cast(id))", uloz: false) else { return }
            guard let n = j.pole("vystupy").compactMap(Vystup.init).first(where: { $0.id == id }) else { Self.neni.insert(id); return }
            if obraz == nil, let u = n.nahled, let d = try? await v.spojeni?.volej("GET", u, nil), let i = UIImage(data: d) { obraz = await i.byPreparingThumbnail(ofSize: CGSize(width: 246 * i.size.width / max(i.size.height, 1) + 60, height: 246 + 60 * i.size.height / max(i.size.width, 1))) }
            Self.nactene[id] = (n, obraz)
            withAnimation(.easeOut(duration: 0.2)) { x = n }
        }
    }
}
private struct Tep<Obsah: View>: UIViewRepresentable {
    let klic: String
    let strana: CGFloat
    let obsah: Obsah
    func makeUIView(context: Context) -> Schranka { let s = Schranka(); s.klic = klic; s.nastav(nastaveni(context)); return s }
    func updateUIView(_ v: Schranka, context: Context) { guard v.klic != klic else { return }; v.klic = klic; v.nastav(nastaveni(context)) }
    func sizeThatFits(_ p: ProposedViewSize, uiView: Schranka, context: Context) -> CGSize? { CGSize(width: strana, height: strana) }
    private func nastaveni(_ c: Context) -> UIContentConfiguration {
        UIHostingConfiguration { obsah.environment(\.self, c.environment) }.margins(.all, 0).minSize(width: 0, height: 0)
    }
    final class Schranka: UIView {
        var klic = ""
        private var v: (UIView & UIContentView)?
        func nastav(_ c: UIContentConfiguration) {
            if let v { v.configuration = c; return }
            let n = c.makeContentView(); n.backgroundColor = .clear; isUserInteractionEnabled = false
            addSubview(n); v = n; tep()
        }
        override func layoutSubviews() { super.layoutSubviews(); v?.frame = bounds }
        override func didMoveToWindow() { super.didMoveToWindow(); tep() }
        private func tep() {
            layer.removeAnimation(forKey: "tep")
            guard window != nil else { return }
            let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 1; a.toValue = 0.35; a.duration = 0.9
            a.autoreverses = true; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); a.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            layer.add(a, forKey: "tep")
        }
    }
}

struct Pracuje: View {
    var kdo = "Porrez"
    var pise = false
    var body: some View {
        HStack(spacing: 10) {
            Tep(klic: kdo, strana: 24, obsah: Autor(jmeno: kdo)).frame(width: 24, height: 24).accessibilityHidden(true)
            Text(pise ? "\(kdo) píše…" : "\(kdo) pracuje…").foregroundStyle(Barva.slabsi)
        }
    }
}

@MainActor
final class Diktat: ObservableObject {
    @Published var bezi = false { didSet { Poslech.spolecny.jede = bezi } }
    @Published var chyba = ""
    private let hlas = Hlas()
    func prepni(_ zaklad: String, _ zmena: @escaping (String) -> Void) {
        if bezi { hlas.skonci(); return }
        chyba = ""
        hlas.naHlasitost = { h in MainActor.assumeIsolated { Poslech.spolecny.sila.ted = h } }
        let pred = zaklad.isEmpty || zaklad.hasSuffix(" ") ? zaklad : zaklad + " "
        hlas.naPrepis = { [weak self] t in if self?.bezi == true { zmena(pred + t) } }
        hlas.naKonecPoslechu = { [weak self] t in if self?.bezi == true, !t.isEmpty { zmena(pred + t) }; self?.bezi = false }
        Task {
            guard await Hlas.povoleni() else { chyba = "Povol mikrofon a rozpoznávání řeči v Nastavení iPhonu."; return }
            do { try hlas.poslouchej(); bezi = true } catch { chyba = error.localizedDescription }
        }
    }
    func konec() { if bezi { bezi = false; hlas.skonci() }; hlas.zastavMluveni() }
    func precti(_ t: String) { hlas.zastavMluveni(); hlas.rekni(t) }
}

struct ChatZalozka: View {
    @Environment(Velin.self) var v
    @State private var stop = false
    var body: some View {
        VStack(spacing: 0) {
            hlavicka
            ChatView(chat: v.jarvis, nazev: "Porrez", hlavni: true).environment(\.bezPozadi, true)
        }
        .background(Pozadi())
        .alert("Zastavit všechno?", isPresented: $stop) {
            Button("STOP VŠE", role: .destructive) { Task { await v.stop(true) } }
            Button("Zpět", role: .cancel) {}
        } message: { Text("Všichni agenti Kanceláře se hned zastaví a zůstanou stát, dokud je zase nespustíš. Samostatné automaty mimo Kancelář poběží dál.") }
    }
    private var hlavicka: some View {
        HStack(spacing: 10) {
            HStack(spacing: 11) {
                ZiveM(velikost: 42)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Porrez").font(.title3.weight(.bold)).foregroundStyle(Barva.text)
                    Text(stav).font(.footnote).foregroundStyle(v.zastaveno ? Barva.chyba : Barva.slabsi).lineLimit(1)
                }
            }.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            tlacitkoStop
            Button { v.hlasOtevren = true } label: { Image(systemName: "waveform").font(.system(size: 18, weight: .semibold)).foregroundStyle(Barva.text).frame(width: 42, height: 42).background(Barva.pruh, in: Circle()).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityLabel("Mluvit s Porrezem")
        }.padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 4).dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
    @ViewBuilder private var tlacitkoStop: some View {
        if v.umi.contains("stop"), v.zastaveno {
            Button { Task { await v.stop(false) } } label: { Label("Spustit", systemImage: "play.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.naBarve).padding(.horizontal, 15).frame(height: 42).background(Barva.hlavni, in: Capsule()) }.buttonStyle(Stisk()).accessibilityLabel("Spustit všechny agenty")
        } else {
            let jde = v.umi.contains("stop")
            Button { if jde { stop = true } else { v.hlaska = v.spojeno ? "Zastavit všechno zatím jde jen v okně na PC." : "Bez spojení to nejde." } } label: {
                Label("Stop vše", systemImage: "stop.fill").font(.subheadline.weight(.semibold)).foregroundStyle(jde ? Barva.chyba : Barva.slabsi).fixedSize().padding(.horizontal, 15).frame(height: 42).background(Barva.pruh, in: Capsule())
            }.buttonStyle(Stisk()).accessibilityLabel("Zastavit všechny agenty")
        }
    }
    private var stav: String {
        if !v.spojeno { return v.zkuseno ? "bez spojení" : "připojuji…" }
        if v.zastaveno { return "zastavené" + (v.zastavenoOd.map { " \(Cas.stari($0, v.ted()))" } ?? "") }
        if v.zdravi.data?.pcSpi == true { return "omezený režim, PC spí" }
        if v.staryPrehled { return v.prehledKdy.map { "nevím, stav \(Cas.stari($0, v.ted()))" } ?? "připojuji…" }
        switch v.jarvisStav { case "pracuje": return dela ?? "pracuje"; case "potrebuje_te": return "čeká na tebe"; case "stoji": return "stojí"; case "zastaven": return "zastavený"; default: return v.jarvisPracuje ? dela ?? "pracuje" : "připravený" }
    }
    private var dela: String? { v.agenti.first { $0.jmeno.lowercased() == "jarvis" }.flatMap { $0.dela.isEmpty ? nil : Cesky.nelamat($0.dela) } }
}
