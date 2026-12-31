import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ChatView: View {
    @EnvironmentObject var v: Velin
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

    struct Priloha: Identifiable, Equatable { let id: String, nazev: String }

    var body: some View {
        VStack(spacing: 0) {
            if chat.kontext == "jarvis", let p = v.pokyny, !p.isEmpty { PruhPokynu(pokyny: p) { pokynyOtevrene = true } }
            seznam
            if let c = chat.chyba { Label(c, systemImage: "wifi.slash").font(.footnote).foregroundStyle(Barva.pozor).padding(.horizontal, 16).padding(.vertical, 6) }
            PruhPrubehu(prubehy: v.prubehy(chat.kontext), nejvys: pise ? 1 : 4)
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
        .sheet(isPresented: $pokynyOtevrene) { PokynyList { skok = $0 }.zakryt(list: true) }
        .onChange(of: v.zavriListy) { pokynyOtevrene = false }
    }

    private var seznam: some View {
        ScrollViewReader { p in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if chat.starsi { Button("Načíst starší") { Task { await chat.nactiStarsi() } }.font(.footnote).frame(maxWidth: .infinity) }
                    if chat.zpravy.isEmpty && chat.fronta.isEmpty {
                        if chat.nacteno || chat.chyba != nil { Prazdno(znak: "bubble.left.and.bubble.right", text: "Zatím žádné zprávy") } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 60) }
                    }
                    ForEach(chat.zpravy) { z in radek(z).id(z.id) }
                    ForEach(chat.fronta) { f in cekajici(f).id(f.klic) }
                    if !chat.rozepsane.isEmpty { odpovedi(chat.rozepsane, nil) }
                    if chat.pracuje && !v.spojeno && v.zkuseno { stitek("Spojení spadlo, odpověď možná není celá.", "wifi.slash") }
                    else if chat.pracuje && !v.zastaveno { Pracuje(kdo: komu, pise: !chat.rozepsane.isEmpty) }
                    Color.clear.frame(height: 1).id("konec")
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(.bottom)
            .onChange(of: chat.zpravy.last?.id) { if drziDo < Date() { withAnimation { p.scrollTo("konec", anchor: .bottom) } } }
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
            try? await Task.sleep(nanoseconds: 100_000_000)
            withAnimation { p.scrollTo(r, anchor: .center) }
        }
    }

    @ViewBuilder private func radek(_ z: Zprava) -> some View {
        if z.moje {
            VStack(alignment: .trailing, spacing: 4) {
                bublina(z.text, z.prilohy)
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
        return chat.kontext == "jarvis" ? "Jarvis" : "agent"
    }
    private func jmeno(_ id: String) -> String { id.lowercased() == "jarvis" ? "Jarvis" : Cesky.jmeno(id) }
    private func bublina(_ t: String, _ p: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !t.isEmpty { Text(Cesky.nelamat(t)) }
            ForEach(p, id: \.self) { Label($0, systemImage: "paperclip").font(.footnote) }
        }
        .foregroundStyle(.white).tint(.white).padding(.horizontal, 16).padding(.vertical, 11)
        .background(Barva.akcent, in: UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 22, bottomTrailingRadius: 7, topTrailingRadius: 22, style: .continuous)).padding(.leading, 48)
    }
    private func odpovedi(_ t: String, _ z: Zprava?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Autor(jmeno: z?.ode ?? "jarvis").padding(.top, 1)
            VStack(alignment: .leading, spacing: 6) {
                if chat.kontext != "jarvis", let k = z?.ode, !k.isEmpty { Text(jmeno(k)).font(.footnote.weight(.semibold)).foregroundStyle(Barva.slabsi) }
                TextOdpovedi(text: t)
                HStack(spacing: 8) {
                    if let c = z?.cas { Text(Cas.stari(c, v.ted())) }
                    if z?.odpovedel == "server" { Label("omezený režim, PC spí", systemImage: "moon.zzz") }
                }.font(.caption).foregroundStyle(Barva.slabsi)
            }
            .padding(.horizontal, 15).padding(.vertical, 11)
            .background { UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous).fill(.white.opacity(0.92)).shadow(color: Color(red: 0.16, green: 0.2, blue: 0.4).opacity(0.07), radius: 8, y: 3) }
            Spacer(minLength: 0)
        }
    }
    private func stitek(_ t: String, _ i: String) -> some View { Label(t, systemImage: i).font(.caption).foregroundStyle(Barva.slabsi) }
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
            HStack(alignment: .bottom, spacing: 8) {
                if !v.umi.contains("prilohy") {
                    Button { v.hlaska = v.spojeno ? "Posílat přílohy server zatím neumí." : "Přílohy jdou poslat, až se server ozve." } label: { Image(systemName: "plus").font(.system(size: 20)).foregroundStyle(Barva.slabsi).frame(width: 40, height: 44) }.accessibilityLabel("Přidat přílohu")
                } else {
                    Menu {
                        Button("Fotka", systemImage: "photo") { fotky = true }
                        Button("Soubor", systemImage: "doc") { soubory = true }
                    } label: { Image(systemName: "plus").font(.system(size: 20)).frame(width: 40, height: 44) }.accessibilityLabel("Přidat přílohu")
                }
                HStack(alignment: .bottom, spacing: 4) {
                    TextField("Zpráva", text: $chat.koncept, prompt: Text(diktat.bezi ? "Poslouchám…" : pismo.isAccessibilitySize ? "Zpráva" : (chat.kontext == "jarvis" ? "Napiš Jarvisovi" : "Napiš: " + Cesky.jmeno(nazev))).foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...6).focused($pise).padding(.vertical, 11)
                    Button { diktat.prepni(text) { text = $0 } } label: { Image(systemName: diktat.bezi ? "stop.circle.fill" : "mic").font(.system(size: 20)).frame(width: 40, height: 44).foregroundStyle(diktat.bezi ? Barva.chyba : Barva.slabsi) }
                        .accessibilityLabel(diktat.bezi ? "Ukončit diktování" : "Diktovat")
                }
                .padding(.leading, 16).padding(.trailing, 4)
                .background(Barva.plocha, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay { if diktat.bezi { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Barva.akcent, lineWidth: 2) } }
                if chat.pracuje && !v.zastaveno && prazdny && v.umi.contains("zastav") && !chat.kontext.hasPrefix("oblast:") {
                    kolecko("stop.fill", "Zastavit tuhle odpověď") { Task { await v.zastavOdpoved(chat) } }
                } else {
                    kolecko("arrow.up", "Odeslat", odesli).disabled(prazdny || nahrava)
                }
            }
            if !diktat.chyba.isEmpty { Text(diktat.chyba).font(.footnote).foregroundStyle(Barva.pozor) }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }
    private var prazdny: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && prilohy.isEmpty }
    private func kolecko(_ i: String, _ popis: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Kolecko(znak: i) }.frame(width: 44, height: 44).accessibilityLabel(popis)
    }
    private func odesli() {
        guard !prazdny else { return }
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

private struct Kolecko: View {
    let znak: String
    @Environment(\.isEnabled) private var jde
    var body: some View {
        Image(systemName: znak).font(.system(size: 17, weight: .bold)).foregroundStyle(jde ? Barva.naBarve : Barva.slabsi)
            .frame(width: 36, height: 36).background(jde ? Barva.akcent : Barva.plocha2, in: Circle())
    }
}

struct Autor: View {
    let jmeno: String
    var body: some View {
        if jmeno.isEmpty || jmeno.lowercased() == "jarvis" { Znacka() }
        else { Text(jmeno.prefix(1).uppercased()).font(.system(size: 12, weight: .bold)).foregroundStyle(Barva.text).frame(width: 24, height: 24).background(Barva.plocha2, in: Circle()).accessibilityHidden(true) }
    }
}
struct Pracuje: View {
    var kdo = "Jarvis"
    var pise = false
    var body: some View {
        HStack(spacing: 10) {
            TimelineView(.animation(minimumInterval: 1 / 20)) { c in
                Autor(jmeno: kdo).opacity(0.675 + 0.325 * cos(c.date.timeIntervalSinceReferenceDate * .pi / 0.9))
            }
            Text(pise ? "\(kdo) píše…" : "\(kdo) pracuje…").foregroundStyle(Barva.slabsi)
        }
    }
}

@MainActor
final class Diktat: ObservableObject {
    @Published var bezi = false
    @Published var chyba = ""
    private let hlas = Hlas()
    func prepni(_ zaklad: String, _ zmena: @escaping (String) -> Void) {
        if bezi { hlas.skonci(); return }
        chyba = ""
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
    @EnvironmentObject var v: Velin
    @State private var stop = false
    var body: some View {
        NavigationStack {
            ChatView(chat: v.jarvis, nazev: "Jarvis", hlavni: true)
                .navigationTitle("Jarvis").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 0) {
                            Text("Jarvis").font(.headline)
                            Text(stav).font(.caption).foregroundStyle(v.zastaveno || !v.spojeno ? Barva.pozor : Barva.slabsi)
                        }
                    }
                    ToolbarItem(placement: .topBarLeading) {
                        if !v.umi.contains("stop") {
                            Button("STOP VŠE") { v.hlaska = v.spojeno ? "Zastavit všechno zatím jde jen v okně na PC." : "Bez spojení to nejde." }.tint(Barva.slabsi)
                        } else {
                            if v.zastaveno { Button("START") { Task { await v.stop(false) } }.fontWeight(.bold).tint(Barva.ok) }
                            else { Button("STOP VŠE", role: .destructive) { stop = true }.fontWeight(.bold).tint(Barva.chyba).accessibilityLabel("Zastavit všechny agenty")
                                .alert("Zastavit všechno?", isPresented: $stop) {
                                    Button("STOP VŠE", role: .destructive) { Task { await v.stop(true) } }
                                    Button("Zpět", role: .cancel) {}
                                } message: { Text("Všichni agenti Kanceláře se hned zastaví a zůstanou stát, dokud nedáš START. Samostatné automaty mimo Kancelář poběží dál.") } }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) { Button { v.hlasOtevren = true } label: { Image(systemName: "waveform.circle.fill").font(.title2) }.accessibilityLabel("Mluvit s Jarvisem") }
                }
        }
    }
    private var stav: String {
        if !v.spojeno { return v.zkuseno ? "bez spojení" : "připojuji…" }
        if v.zastaveno { return "zastavené" + (v.zastavenoOd.map { " \(Cas.stari($0, v.ted()))" } ?? "") }
        if v.zdravi.data?.pcSpi == true { return "omezený režim, PC spí" }
        switch v.jarvisStav { case "pracuje": return "pracuje"; case "potrebuje_te": return "čeká na tebe"; case "stoji": return "stojí"; case "zastaven": return "zastavený"; default: return v.jarvisPracuje ? "pracuje" : "připravený" }
    }
}
