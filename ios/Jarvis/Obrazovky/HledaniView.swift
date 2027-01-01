import SwiftUI

struct Hledat: Hashable {}

struct HledaniView: View {
    @EnvironmentObject var v: Velin
    @State private var dotaz = ""
    @State private var druh: Nalez.Druh?
    @State private var n: Nalezy?
    @State private var chyba: String?
    @State private var hleda = false
    @State private var dalsiBezi = false
    @State private var pokus = 0
    @State private var misto: Nalez?
    @FocusState private var pise: Bool
    private var cisty: String { dotaz.trimmingCharacters(in: .whitespacesAndNewlines) }
    private struct Klic: Equatable { var q: String, d: Nalez.Druh?, p: Int }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Barva.slabsi).accessibilityHidden(true)
                TextField("Hledat ve všem", text: $dotaz, prompt: Text("Hledat ve všem").foregroundStyle(Barva.slabsi)).focused($pise).submitLabel(.search).autocorrectionDisabled().textInputAutocapitalization(.never).foregroundStyle(Barva.text)
                if !dotaz.isEmpty { Button { dotaz = ""; pise = true } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Barva.slabsi).frame(width: 44, height: 44) }.accessibilityLabel("Smazat hledání") }
            }.padding(.leading, 16).padding(.trailing, dotaz.isEmpty ? 16 : 4).frame(minHeight: 50).sklo(25).padding(.horizontal, 16).padding(.top, 6)
            ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { stitek("Vše", nil); ForEach(Nalez.Druh.allCases) { stitek($0.nazev, $0) } }.padding(.horizontal, 16) }.padding(.vertical, 10)
            ScrollView { LazyVStack(alignment: .leading, spacing: 10) { obsah }.padding(.horizontal, 16).padding(.bottom, 24) }.scrollDismissesKeyboard(.immediately).mekkyDole()
        }
        .background(Pozadi()).navigationTitle("Hledání").navigationBarTitleDisplayMode(.inline)
        .onAppear { if n == nil { pise = true } }
        .task(id: Klic(q: cisty, d: druh, p: pokus)) { await hledej() }
        .sheet(item: $misto) { x in MistoView(nalez: x).zakryt(list: true) }
        .onChange(of: v.zavriListy) { misto = nil }
    }
    private func stitek(_ t: String, _ d: Nalez.Druh?) -> some View {
        let je = druh == d
        return Button { druh = d } label: { Text(t).font(.subheadline.weight(.medium)).foregroundStyle(je ? Barva.naBarve : Barva.text).padding(.horizontal, 14).frame(minHeight: 36).background(je ? Barva.hlavni : Barva.pruh, in: Capsule()).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Stisk()).accessibilityAddTraits(je ? .isSelected : [])
    }
    @ViewBuilder private var obsah: some View {
        if let chyba {
            Prazdno(znak: "wifi.slash", text: chyba)
            Button("Zkusit znovu") { pokus += 1 }.buttonStyle(Tlacitko(hlavni: true)).frame(maxWidth: .infinity)
        } else if cisty.count < 2 { Prazdno(znak: "magnifyingglass", text: "Co hledáš?", pod: "Stačí pár slov, klidně bez háčků. Třeba „co říkal na kočku“.") }
        else if let n {
            ForEach(n.neprohledano, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(Barva.pozor) }
            if n.nalezy.isEmpty, !hleda { Prazdno(znak: "magnifyingglass", text: n.neprohledano.isEmpty ? "Nic takového tu není" : "V tom, co šlo prohledat, nic není", pod: "Zkus méně slov nebo jiné.") }
            ForEach(n.nalezy) { x in Button { pise = false; misto = x } label: { radek(x) }.buttonStyle(Stisk()).opacity(hleda ? 0.5 : 1) }
            if n.dalsi != nil { ProgressView().frame(maxWidth: .infinity).padding().task(id: n.dalsi) { await dalsi() } }
        } else if hleda { Kostra() }
    }
    private func radek(_ x: Nalez) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Ikona(znak: x.druh.znak, strana: 36)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(x.kdo.map(Cesky.jmeno) ?? "Kdo, nevím").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1); Spacer(minLength: 8)
                    Text(x.kdy.map { Cas.stari($0, v.ted()) } ?? "kdy, nevím").font(.footnote).foregroundStyle(Barva.slabsi).fixedSize()
                }
                if let t = x.nadpis { Text(t).font(.subheadline.weight(.medium)).foregroundStyle(Barva.text).lineLimit(2) }
                zvyraznene(x).font(.subheadline).lineLimit(4).multilineTextAlignment(.leading)
                if !x.kde.isEmpty { Text(x.kde).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(1) }
            }
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).sklo(22).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
    private func zvyraznene(_ x: Nalez) -> Text {
        Nalez.useky(x.uryvek, x.shody).reduce(Text("")) { $0 + ($1.shoda ? Text($1.text).fontWeight(.bold).foregroundColor(Barva.text) : Text($1.text).foregroundColor(Barva.slabsi)) }
    }
    private func adresa(_ strana: String?) -> String { "api/hledani?q=" + v.cast(String(cisty.prefix(200))) + (druh.map { "&druh=" + $0.klic } ?? "") + (strana.map { "&strana=" + v.cast($0) } ?? "") }
    private func hledej() async {
        chyba = nil
        guard cisty.count >= 2 else { n = nil; hleda = false; return }
        hleda = true
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        do { let j = try await v.nejdele(8) { try await v.nacti(adresa(nil), uloz: false) }; guard !Task.isCancelled else { return }; n = Nalezy(j) }
        catch is CancellationError { return }
        catch { guard !Task.isCancelled else { return }; n = nil; chyba = (error as? Chyba) == .pcSpi ? "PC je vypnuté, hledat teď nejde." : error.localizedDescription }
        hleda = false
    }
    private func dalsi() async {
        guard !dalsiBezi, let s = n?.dalsi else { return }
        dalsiBezi = true; defer { dalsiBezi = false }
        let q = cisty, d = druh
        guard let j = try? await v.nejdele(8, { try await v.nacti(adresa(s), uloz: false) }) else { if !Task.isCancelled { n?.dalsi = nil; v.hlaska = "Další výsledky se nepodařilo načíst." }; return }
        guard q == cisty, d == druh, n?.dalsi == s else { return }
        let x = Nalezy(j), mame = Set(n?.nalezy.map(\.id) ?? [])
        n?.nalezy += x.nalezy.filter { !mame.contains($0.id) }; n?.dalsi = x.dalsi == s ? nil : x.dalsi
    }
}

struct MistoView: View {
    let nalez: Nalez
    @EnvironmentObject var v: Velin
    @EnvironmentObject var cesty: Cesty
    @Environment(\.dismiss) private var zavri
    @State private var m: MistoNalezu?
    @State private var chyba: String?
    @State private var vystup: Vystup?
    @State private var pokus = 0
    var body: some View {
        NavigationStack {
            ScrollViewReader { p in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if let m {
                            if let t = m.nadpis, t != m.kde { Text(t).font(.title3.weight(.bold)).foregroundStyle(Barva.text) }
                            ForEach(m.polozky) { x in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text((x.kdo.map(Cesky.jmeno) ?? "Kdo, nevím") + ", " + (x.kdy.map { Cas.stari($0, v.ted()) } ?? "kdy, nevím")).font(.footnote.weight(.medium)).foregroundStyle(Barva.slabsi)
                                    Text(x.text).font(.body).foregroundStyle(x.hledana ? Barva.text : Barva.slabsi).textSelection(.enabled)
                                }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background { if x.hledana { Color.clear.sklo(20) } }.id(x.id).accessibilityElement(children: .combine).accessibilityAddTraits(x.hledana ? .isSelected : [])
                            }
                        } else if let chyba { Prazdno(znak: "wifi.slash", text: chyba); Button("Zkusit znovu") { pokus += 1 }.buttonStyle(Tlacitko(hlavni: true)).frame(maxWidth: .infinity) }
                        else { Kostra() }
                    }.padding(16)
                }
                .onChange(of: m) { _, n in if let i = n?.polozky.first(where: \.hledana)?.id { DispatchQueue.main.async { p.scrollTo(i, anchor: .center) } } }
            }
            .safeAreaInset(edge: .bottom) { if let m, m.agent != nil || m.vystup != nil || m.ukol != nil { tlacitka(m).padding(.horizontal, 16).padding(.vertical, 10) } }
            .background(Pozadi()).navigationTitle(m?.kde ?? nalez.kde).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Hotovo") { zavri() } }
            .task(id: pokus) { await nacti() }
            .sheet(item: $vystup) { Prohlizec(vystup: $0).zakryt(list: true) }
        }.presentationBackground { Pozadi() }.presentationCornerRadius(34)
    }
    private func tlacitka(_ m: MistoNalezu) -> some View {
        HStack(spacing: 10) {
            if let i = m.vystup { Button("Otevřít výstup") { Task { vystup = await v.vystup(i) } }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
            if let a = m.agent { Button("Otevřít rozhovor") { zavri(); if a.lowercased() == "jarvis" { v.zalozka = .jarvis } else { cesty.pridej(Mistnost(jmeno: a), v.zalozka) } }.buttonStyle(Tlacitko(hlavni: m.vystup == nil, siroke: true)) }
            if let u = m.ukol { Button("Otevřít úkol") { zavri(); v.zalozka = .vic; v.cil = .ukol(u) }.buttonStyle(Tlacitko(hlavni: m.vystup == nil && m.agent == nil, siroke: true)) }
        }
    }
    private func nacti() async {
        chyba = nil
        do { m = MistoNalezu(try await v.nejdele(8) { try await v.nacti("api/hledani/misto?druh=\(nalez.druh.klic)&id=\(v.cast(nalez.cislo))", uloz: false) }) }
        catch is CancellationError {} catch { chyba = (error as? Chyba) == .pcSpi ? "PC je vypnuté, tohle teď nejde ukázat." : error.localizedDescription }
    }
}
extension Velin {
    func nejdele<T>(_ s: Double, _ co: @escaping () async throws -> T) async throws -> T {
        let t = Task { try await co() }
        var vyprselo = false
        let h = Task { try? await Task.sleep(for: .seconds(s)); if !Task.isCancelled { vyprselo = true; t.cancel() } }
        defer { h.cancel() }
        do { return try await withTaskCancellationHandler { try await t.value } onCancel: { t.cancel() } }
        catch { if vyprselo { throw Chyba.text("Trvá to moc dlouho, zkus to znovu.") }; throw error }
    }
}
