import SwiftUI

struct TreninkVetaView: View {
    let t: Trenink
    let puvodni: PlanTreninku
    let hotovo: (PlanTreninku) -> Void
    @Environment(Velin.self) var v
    @Environment(\.dismiss) private var zavri
    @State private var text = ""
    @State private var neodkladat = false
    @State private var vysledek = TreninkVeta.Vysledek(delka: 60)
    @State private var rucniDelka: Int?
    @State private var rozlozenaVeta: String?
    @State private var pise: UUID?
    @State private var upresneni = ""
    @State private var jarvis: Task<Void, Never>?
    @State private var chyba: String?
    @FocusState private var veta: Bool
    @FocusState private var upresnuje: Bool

    private var zKalendare: Int? { t.minut.flatMap { (5...240).contains($0) ? $0 : nil } }
    private var klicVety: String { "hokej-veta-" + t.klic }
    private var klicStavu: String { "hokej-veta-stav-" + t.klic }
    private var sucha: Bool { t.druh == .sucha }
    private var prazdne: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    hlavicka
                    pole
                    if prazdne { priklady }
                    else if vysledek.cviky.isEmpty { Prazdno(znak: "text.magnifyingglass", text: "Nenašel jsem žádné cvičení", pod: "Napiš, co se bude dělat, třeba „rozbruslení, 2 na 1, hra na malý“.") }
                    else { rozlozeno }
                    if let chyba { Label(chyba, systemImage: "exclamationmark.circle").font(.subheadline).foregroundStyle(Barva.pozor) }
                }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
            }
            .background(Pozadi()).foregroundStyle(Barva.text).scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { if !vysledek.cviky.isEmpty, !veta, !upresnuje { dole } }
            .navigationTitle("Trénink z věty").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(jarvis == nil ? "Zavřít" : "Zrušit") { if let j = jarvis { j.cancel(); jarvis = nil } else { zavri() } } }
                ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Hotovo") { veta = false; upresnuje = false } }
            }
        }
        .interactiveDismissDisabled(jarvis != nil)
        .onAppear {
            if prazdne { text = Uloziste.nacti(klicVety).flatMap { String(data: $0.data, encoding: .utf8) } ?? "" }
            if rozlozenaVeta == nil, let r = Uloziste.nacti(klicStavu).flatMap({ TreninkVeta.Rozepsane.nacti($0.data, text: text) }) { rucniDelka = r.rucniDelka; vysledek = r.vysledek; rozlozenaVeta = text; if r.rucniDelka == nil, !r.vysledek.delkaZVety, let k = zKalendare, k != r.vysledek.delka { vysledek.delka(k) } }
            rozloz(); if prazdne { veta = true }
        }
        .task(id: text) { try? await Task.sleep(for: .milliseconds(250)); if !Task.isCancelled { rozloz(); odloz() } }
        .onChange(of: vysledek) { odloz() }
        .onChange(of: v.zavriListy) { neodkladat = true; zavri() }
        .onDisappear { jarvis?.cancel(); odloz() }
    }


    private var hlavicka: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text([Cas.datum(t.kdy), t.od.map { Cas.hodiny($0) }].compactMap { $0 }.joined(separator: ", ")).font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi)
                Text("\(vysledek.delka) minut \(sucha ? "suchá" : "na ledě")").font(.title3.weight(.semibold)).monospacedDigit()
                Text(puvodDelky).font(.footnote).foregroundStyle(Barva.slabsi)
            }
            Spacer()
            HStack(spacing: 6) {
                krok("minus") { zmenDelku(-5) }.accessibilityLabel("Kratší trénink o 5 minut")
                krok("plus") { zmenDelku(5) }.accessibilityLabel("Delší trénink o 5 minut")
            }
        }
    }
    private var puvodDelky: String {
        if rucniDelka != nil { return "změněno ručně" }
        if vysledek.delkaZVety { return "podle věty" }
        return zKalendare != nil ? "z kalendáře" : "předpoklad, kalendář délku nemá – změň"
    }
    private var pole: some View {
        TextField("Co se bude dělat", text: $text, prompt: Text("Třeba: začnem bruslením přes kužely, pak 2 na 1, na konec hra na malý").foregroundStyle(Barva.slabsi), axis: .vertical)
            .lineLimit(3...10).focused($veta).padding(16).sklo(20).disabled(jarvis != nil)
            .accessibilityLabel("Co se bude dělat").accessibilityHint("Piš nebo diktuj mikrofonem na klávesnici. Pod textem se hned ukáže rozložený trénink.")
    }
    private static let ukazky = ["Začnem bruslením přes kužely, pak 2 na 1, na konec hra na malý", "Rozbruslení, přihrávky ve dvojicích, střelba z první, na konec zápas", "Rozbruslení dokola, pak stanoviště: přihrávky, střelba, slalom s pukem, na konec hra 3 na 3"]
    private var priklady: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Piš, jak mluvíš: cvičení za sebou, čárkou nebo „pak“. Minuty říct nemusíš, rozdělí se podle délky tréninku. Čemu nerozumím, na to se zeptám.").font(.subheadline).foregroundStyle(Barva.slabsi)
            ForEach(Self.ukazky, id: \.self) { u in
                Button { text = u } label: { HStack(alignment: .top, spacing: 10) { Image(systemName: "text.quote").foregroundStyle(Barva.slabsi); Text(u).multilineTextAlignment(.leading); Spacer(minLength: 0) }.font(.subheadline).padding(14).frame(minHeight: 44).sklo(18) }.buttonStyle(Stisk())
            }
        }
    }
    private var rozlozeno: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(CastTreninku.allCases) { c in
                let x = vysledek.cviky.filter { $0.cast == c }
                if !x.isEmpty {
                    HStack(alignment: .firstTextBaseline) { Text(c.nazev).font(.headline); Spacer(); Text("\(x.map(\.minuty).reduce(0, +)) min").font(.subheadline.weight(.medium)).foregroundStyle(Barva.slabsi).monospacedDigit() }
                        .padding(.top, 8).accessibilityAddTraits(.isHeader)
                    ForEach(x) { cvik in radek(cvik) }
                }
            }
            if !vysledek.pomucky.isEmpty { Label("Pomůcky: " + vysledek.pomucky.joined(separator: ", "), systemImage: "shippingbox").font(.subheadline).foregroundStyle(Barva.slabsi).padding(.top, 4) }
        }
    }
    private func radek(_ c: TreninkVeta.Cvik) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.popis).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    if c.nazev != nil, c.druh != .organizace, TreninkVeta.holy(c.popis) != TreninkVeta.holy(c.puvodni) { Text("„\(c.puvodni)“").font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2) }
                    let pod = [c.opakovani.isEmpty ? nil : c.opakovani, c.druh == .brankar ? "souběžně, bez minut" : nil, c.pevneMinuty ? "minuty pevně" : nil].compactMap { $0 }
                    if !pod.isEmpty { Text(pod.joined(separator: " · ")).font(.footnote).foregroundStyle(Barva.slabsi) }
                }
                Spacer(minLength: 4)
                if c.druh != .organizace, c.druh != .brankar { minuty(c) }
            }
            if let o = c.otazka { otazka(c, o) }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading).sklo(20)
        .overlay { if c.otazka != nil { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Barva.pozor.opacity(0.7), lineWidth: 1.5) } }
        .contextMenu {
            ForEach(CastTreninku.allCases.filter { $0 != c.cast }) { k in Button("Přesunout do: \(k.nazev)") { withAnimation { vysledek.presun(c.id, do: k) } } }
            Button("Smazat", systemImage: "trash", role: .destructive) { withAnimation { vysledek.smaz(c.id) } }
        }
        .accessibilityElement(children: .contain)
    }
    private func minuty(_ c: TreninkVeta.Cvik) -> some View {
        HStack(spacing: 4) {
            krok("minus") { withAnimation { vysledek.minuty(c.id, c.minuty - 1) } }.disabled(c.minuty <= 1).accessibilityLabel("O minutu méně")
            Text("\(c.minuty)").font(.title3.weight(.semibold)).monospacedDigit().frame(minWidth: 30).accessibilityLabel("\(c.minuty) minut")
            krok("plus") { withAnimation { vysledek.minuty(c.id, c.minuty + 1) } }.accessibilityLabel("O minutu víc")
        }
    }
    private func otazka(_ c: TreninkVeta.Cvik, _ o: TreninkVeta.Otazka) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(o.text, systemImage: "questionmark.circle").font(.subheadline.weight(.medium)).foregroundStyle(Barva.pozor).fixedSize(horizontal: false, vertical: true)
            if pise == c.id {
                TextField("Jak to myslíš", text: $upresneni, prompt: Text("Napiš to jinak").foregroundStyle(Barva.slabsi), axis: .vertical).lineLimit(1...4).focused($upresnuje).padding(12).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .onSubmit { potvrdUpresneni(c) }
                HStack { Button("Použít") { potvrdUpresneni(c) }.buttonStyle(Tlacitko(hlavni: true)).disabled(upresneni.trimmingCharacters(in: .whitespaces).isEmpty); Button("Zpět") { pise = nil; upresneni = "" }.buttonStyle(Tlacitko()) }
            } else {
                Moznosti {
                    ForEach(o.moznosti) { m in Button(m.text) { withAnimation { vysledek.odpovez(c.id, m) } }.buttonStyle(Tlacitko(siroke: true)) }
                    if o.druh != "dlouhe" {
                        Button("Napsat jinak") { upresneni = ""; pise = c.id; upresnuje = true }.buttonStyle(Tlacitko(siroke: true))
                        Button("Nechat, jak jsem napsal") { withAnimation { vysledek.nechej(c.id) } }.buttonStyle(Tlacitko(siroke: true))
                    }
                }
            }
        }
    }
    private var dole: some View {
        VStack(spacing: 8) {
            if let u = vysledek.upozorneni { Text(u).font(.footnote.weight(.medium)).foregroundStyle(Barva.pozor) }
            let o = vysledek.otazek
            Text(o == 0 ? "\(vysledek.cviky.count) cvičení, \(vysledek.soucet) min" : "\(Cesky.pocet(o, "otázka", "otázky", "otázek")) – co nevyřešíš, zůstane tvými slovy").font(.footnote).foregroundStyle(Barva.slabsi).multilineTextAlignment(.center)
            Button(puvodni.radky.isEmpty ? "Dát do přípravy" : "Nahradit přípravu") { pouzij() }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(jarvis != nil)
            if v.umi.contains("hokej-navrh"), v.spojeno {
                if jarvis != nil { HStack(spacing: 10) { ProgressView(); Text("Porrez zpřesňuje, obvykle do 10 s").font(.footnote).foregroundStyle(Barva.slabsi) } }
                else { Button { zpresni() } label: { Label("Zpřesnit od Porreze", systemImage: "sparkles") }.font(.subheadline.weight(.medium)).frame(minHeight: 44) }
            }
            if !puvodni.radky.isEmpty { Text("Stávající řádky jdou v přípravě vrátit.").font(.footnote).foregroundStyle(Barva.slabsi) }
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 6).frame(maxWidth: .infinity).pasDole()
    }
    private func krok(_ znak: String, _ co: @escaping () -> Void) -> some View {
        Button(action: co) { Image(systemName: znak).font(.system(size: 15, weight: .bold)).frame(width: 44, height: 44).background(Barva.plocha2, in: Circle()) }.buttonStyle(Stisk())
    }


    private func odloz() {
        guard !neodkladat, v.spojeni != nil else { return }
        Uloziste.uloz(klicVety, Data(text.utf8))
        let r = prazdne || rozlozenaVeta != text ? nil : TreninkVeta.Rozepsane(text: text, rucniDelka: rucniDelka, vysledek: vysledek)
        Uloziste.uloz(klicStavu, r.flatMap { try? JSONEncoder().encode($0) } ?? Data())
    }

    private func rozloz() {
        guard rozlozenaVeta != text else { return }
        var n = TreninkVeta.rozloz(text, delka: zKalendare)
        if let r = rucniDelka { n.delka = r }
        n.prevezmi(vysledek)
        vysledek = n; rozlozenaVeta = text
    }
    private func zmenDelku(_ o: Int) { let d = max(10, min(240, vysledek.delka + o)); rucniDelka = d; withAnimation { vysledek.delka(d) } }
    private func potvrdUpresneni(_ c: TreninkVeta.Cvik) {
        let u = upresneni.trimmingCharacters(in: .whitespacesAndNewlines); guard !u.isEmpty else { return }
        withAnimation { vysledek.upresni(c.id, u) }; pise = nil; upresneni = ""; upresnuje = false
    }
    private func pouzij() {
        veta = false
        hotovo(vysledek.plan(k: puvodni)); text = ""; zavri()
    }
    private func zpresni() {
        veta = false; chyba = nil
        let p = vysledek.plan(k: puvodni)
        jarvis = Task {
            do {
                let n = try await v.navrhniTrenink(t, text, p)
                guard !Task.isCancelled else { return }
                jarvis = nil
                if n.radky.isEmpty { chyba = "Porrez nic nenavrhl, nech to z telefonu." } else { hotovo(n); text = ""; zavri() }
            } catch { guard !Task.isCancelled else { return }; jarvis = nil; chyba = (error is CancellationError ? nil : error.localizedDescription).map { $0 + " Rozklad z telefonu tu zůstal." } }
        }
    }
}
