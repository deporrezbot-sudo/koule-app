import SwiftUI

struct UpravaUdalosti: View {
    enum Co: Identifiable {
        case nova(DruhKalendare, Date), udalost(Udalost), zapis(ZapisKalendare)
        var id: String { switch self { case .nova: return "nova"; case .udalost(let u): return u.id; case .zapis(let z): return z.klic } }
    }
    let co: Co
    var hotovo: () -> Void = {}
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var p: PoleUdalosti
    @State private var konec: Bool
    @State private var opakovatDo: Bool
    @State private var rozsah = false
    @State private var zahodit = false
    private let puvodni: PoleUdalosti

    init(_ co: Co, hotovo: @escaping () -> Void = {}) {
        self.co = co; self.hotovo = hotovo
        let x: PoleUdalosti
        switch co { case .nova(let d, let od): x = PoleUdalosti(d, od: od); case .udalost(let u): x = PoleUdalosti(u); case .zapis(let z): x = z.pole ?? PoleUdalosti(.osobni, od: z.puvodniOd ?? Date()) }
        puvodni = x; _p = State(initialValue: x); _konec = State(initialValue: x.do != nil); _opakovatDo = State(initialValue: x.opakovani?.konec != nil)
    }
    private var nova: Bool { switch co { case .nova: return true; case .zapis(let z): return z.akce == .pridat; case .udalost: return false } }
    private func napoveda(_ t: String) -> Text { Text(t).foregroundStyle(Barva.slabsi) }
    private var rada: Bool { if case .udalost(let u) = co { return u.opakovani != nil }; return false }

    var body: some View {
        NavigationStack {
            Form { Group {
                Section {
                    TextField("Název", text: $p.nazev, prompt: napoveda("Název"), axis: .vertical).lineLimit(1...3)
                    TextField("Místo", text: $p.misto, prompt: napoveda("Místo"))
                    if nova { Picker("Kalendář", selection: $p.kalendar) { Text("Osobní").tag("osobni"); Text("Hokej").tag("hokej") } }
                }
                Section {
                    Toggle("Celý den", isOn: $p.celyDen)
                    DatePicker("Začátek", selection: zacatek, displayedComponents: p.celyDen ? .date : [.date, .hourAndMinute])
                    Toggle(p.celyDen ? "Víc dní" : "Má konec", isOn: Binding(get: { konec }, set: { konec = $0; p.do = $0 ? (p.celyDen ? p.od : p.od.addingTimeInterval(3600)) : nil }))
                    if konec { DatePicker("Konec", selection: Binding(get: { p.do ?? p.od }, set: { p.do = $0 }), in: p.od..., displayedComponents: p.celyDen ? .date : [.date, .hourAndMinute]) }
                }
                Section {
                    Picker("Opakování", selection: Binding(get: { p.opakovani?.kazdy }, set: { k in p.opakovani = k.map { Opakovani($0, konec: p.opakovani?.konec) }; if k == nil { opakovatDo = false } })) {
                        Text("Neopakovat").tag(Opakovani.Kazdy?.none)
                        ForEach(Opakovani.Kazdy.allCases) { Text($0.nazev).tag(Opakovani.Kazdy?.some($0)) }
                    }
                    if p.opakovani != nil {
                        Toggle("Skončit k datu", isOn: Binding(get: { opakovatDo }, set: { opakovatDo = $0; p.opakovani?.konec = $0 ? den(p.od.addingTimeInterval(90 * 86400)) : nil }))
                        if opakovatDo { DatePicker("Naposledy", selection: Binding(get: { p.opakovani?.konec.flatMap(Cas.cti) ?? p.od }, set: { p.opakovani?.konec = den($0) }), in: Cas.kalendar.startOfDay(for: p.od)..., displayedComponents: .date) }
                    }
                    Picker("Připomenout", selection: $p.pripomenuti) {
                        Text("Ne").tag(Int?.none)
                        ForEach(volby, id: \.self) { Text(Self.predem($0)).tag(Int?.some($0)) }
                    }
                } footer: { if p.opakovani?.kazdy == .mesic, Cas.kalendar.component(.day, from: p.od) > 28 { Text("Měsíce, které tenhle den nemají, se vynechají.") } }
                Section { TextField("Poznámka", text: $p.poznamka, prompt: napoveda("Poznámka"), axis: .vertical).lineLimit(2...8) }
                if !v.spojeno { Section { Label("Bez spojení. Uloží se do telefonu a odejde, až to půjde.", systemImage: "clock.arrow.circlepath").font(.footnote).foregroundStyle(Barva.pozor) } }
            }.listRowBackground(Barva.plocha) }
            .environment(\.timeZone, Cas.praha).environment(\.calendar, Cas.kalendar)
            .scrollContentBackground(.hidden).background(Pozadi())
            .navigationTitle(nova ? "Nová událost" : "Upravit událost").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zrušit") { if p == puvodni { zavri() } else { zahodit = true } }
                    .confirmationDialog("Zahodit rozepsané změny?", isPresented: $zahodit, titleVisibility: .visible) { Button("Zahodit změny", role: .destructive) { zavri() }; Button("Pokračovat v úpravách", role: .cancel) {} } }
                ToolbarItem(placement: .confirmationAction) { Button("Uložit") { if p == puvodni, !odmitnuty { zavri() } else if rada, p.opakovani == puvodni.opakovani { rozsah = true } else { uloz(vse: true) } }.disabled(p.chyba != nil)
                    .confirmationDialog("Událost se opakuje", isPresented: $rozsah, titleVisibility: .visible) {
                        Button("Změnit jen tuhle") { uloz(vse: false) }
                        Button("Změnit všechny") { uloz(vse: true) }
                        Button("Zpět", role: .cancel) {}
                    } message: { Text("„Všechny“ změní i ty, které už byly.") } }
            }
        }
        .interactiveDismissDisabled(p != puvodni).presentationBackground { Pozadi() }.presentationCornerRadius(34)
        .onChange(of: v.zavriListy) { zavri() }
    }
    private var odmitnuty: Bool { if case .zapis(let z) = co { return z.chyba != nil }; return false }
    private var zacatek: Binding<Date> { Binding(get: { p.od }, set: { n in let r = n.timeIntervalSince(p.od); p.od = n; if let d = p.do { p.do = d.addingTimeInterval(r) } }) }
    private func den(_ d: Date) -> String { String(Cas.iso(d).prefix(10)) }
    private var volby: [Int] { let z = [0, 10, 30, 60, 120, 1440]; return p.pripomenuti.map { z.contains($0) ? z : (z + [$0]).sorted() } ?? z }
    static func predem(_ m: Int) -> String {
        m == 0 ? "Na začátku" : m % 1440 == 0 ? Cesky.pocet(m / 1440, "den", "dny", "dní") + " předem" : m % 60 == 0 ? Cesky.pocet(m / 60, "hodinu", "hodiny", "hodin") + " předem" : "\(m) min předem"
    }
    private func uloz(vse: Bool) {
        switch co {
        case .nova: v.zapis(.pridat(p))
        case .udalost(let u): v.zapis(.zmenit(u, p, vse: vse))
        case .zapis(let z):
            if z.akce == .pridat { v.zapis(.pridat(p), misto: z.klic) }
            else { var n = z; n.klic = UUID().uuidString.lowercased(); n.pole = p; n.stav = .ceka; n.pokusu = 0; if let u = v.platna(z) { n.verze = u.verze; n.puvodniOd = u.od }; v.zapis(n, misto: z.klic) }
        }
        zavri(); hotovo()
    }
}

struct OdmitnuteZapisy: View {
    @EnvironmentObject var v: Velin
    @State private var uprava: UpravaUdalosti.Co?
    var body: some View {
        ForEach(v.zapisy.filter { $0.chyba != nil }) { z in
            Karta {
                VStack(alignment: .leading, spacing: 10) {
                    Label((z.akce == .smazat ? "Smazání se neuložilo" : "Neuloženo: \(z.pole?.nazev ?? "")"), systemImage: "exclamationmark.triangle.fill").font(.headline).foregroundStyle(Barva.pozor)
                    Text(Cesky.porrez(z.chyba ?? "")).font(.subheadline).foregroundStyle(Barva.slabsi)
                    if z.akce != .pridat, let u = v.platna(z) { Text("Teď je v kalendáři: \(Cesky.porrez(u.nazev)), \(Cas.den(u.od, v.ted()).lowercased())\(u.celyDen ? "" : " " + Cas.hodiny(u.od))").font(.subheadline).foregroundStyle(Barva.text) }
                    HStack(spacing: 8) {
                        if z.akce != .smazat { Button("Otevřít") { uprava = .zapis(z) }.buttonStyle(Tlacitko(hlavni: true, siroke: true)) }
                        Button("Zahodit") { v.zapisy.removeAll { $0.klic == z.klic } }.buttonStyle(Tlacitko(siroke: true))
                    }
                }
            }
        }
        .sheet(item: $uprava) { UpravaUdalosti($0).zakryt(list: true) }
    }
}

struct SmazaneUdalosti: View {
    @EnvironmentObject var v: Velin
    @Environment(\.dismiss) private var zavri
    @State private var u: [Udalost]?
    @State private var chyba: String?
    @State private var vraci: String?
    @State private var klice: [String: String] = [:]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let u {
                        if u.isEmpty { Prazdno(znak: "trash", text: "Nic smazaného") }
                        ForEach(u) { x in
                            Karta { HStack { VStack(alignment: .leading, spacing: 2) { Text(Cesky.nelamat(x.nazev)).font(.headline); Text("\(Cas.datum(x.od)) \(x.celyDen ? "celý den" : Cas.hodiny(x.od))").font(.footnote).foregroundStyle(Barva.slabsi) }; Spacer()
                                Button("Vrátit") { vrat(x) }.buttonStyle(Tlacitko()).disabled(vraci != nil) } }
                        }
                        Poznamka("Smazané jde vrátit 30 dní.")
                    } else if let chyba { Prazdno(znak: "wifi.slash", text: chyba) } else { ProgressView().padding(.top, 60) }
                }.padding(16)
            }
            .background(Pozadi()).navigationTitle("Smazané události").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { zavri() } } }
        }
        .task { await nacti() }.onChange(of: v.zavriListy) { zavri() }
    }
    private func nacti() async { do { u = try await v.smazaneUdalosti(); chyba = nil } catch is CancellationError {} catch { chyba = error.localizedDescription } }
    private func vrat(_ x: Udalost) {
        let k = klice[x.id] ?? UUID().uuidString.lowercased(); klice[x.id] = k; vraci = x.id
        Task { if await v.vratUdalost(x.id, klic: k) { v.hlaska = "Vráceno." ; await nacti() }; vraci = nil }
    }
}
