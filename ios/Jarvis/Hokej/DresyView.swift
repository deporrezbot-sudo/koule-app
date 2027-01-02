import SwiftUI

struct DresyView: View {
    let trenink: Trenink?
    let prepinac: PrepinacTreninku
    @EnvironmentObject var k: KadrStav
    @Environment(Velin.self) var v
    @AppStorage("hokejBarvy") private var ulozeneBarvy = BarvaDresu.vychozi.joined(separator: ",")
    typealias Navrh = NavrhDresu
    private var navrh: Navrh? { get { trenink.flatMap { k.navrh($0) } } nonmutating set { if let trenink { k.odloz(newValue, trenink) } } }
    private enum Dotaz { case prepocitat(Rozdeleni.Zpusob), zahodit }
    @State private var dotaz: Dotaz?
    @State private var vybrany: String?
    @State private var pocitam = false
    @State private var pravidlo = false

    private var barvy: [String] { let b = ulozeneBarvy.split(separator: ",").map(String.init).filter { !$0.isEmpty }; return b.count >= 2 ? b : BarvaDresu.vychozi }


    var body: some View {
        ScrollViewReader { posun in
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let t = trenink {
                    prepinac
                    if k.kadr.neumi { Prazdno(znak: "hourglass", text: "Server dresy zatím neumí") }
                    else if k.kadr.data == nil { if let c = k.kadr.chyba { ChybaZnovu(text: c) { await k.obnovKadr() } } else { Kostra(kolik: 4) } }
                    else { obsah(t) }
                } else if v.treninky.data != nil { Prazdno(znak: "tshirt", text: "Žádný trénink v plánu", pod: "Dresy se rozdělují k nejbližšímu tréninku.") }
                else if let c = v.treninky.chyba { ChybaZnovu(text: c) { await v.obnovTreninky() } }
                else { Kostra(kolik: 4) }
            }.padding(.horizontal, 16).padding(.vertical, 12)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle("Dresy a pětky")
        .onChange(of: trenink?.klic) { vybrany = nil }
        .confirmationDialog("Pětky máš ručně upravené", isPresented: Binding(get: { dotaz != nil }, set: { if !$0 { dotaz = nil } }), titleVisibility: .visible) {
            if let t = trenink, case .prepocitat(let z)? = dotaz { Button("Rozdělit znovu", role: .destructive) { Task { await rozdel(z, t) } } }
            else { Button("Zahodit úpravy", role: .destructive) { navrh = nil; vybrany = nil } }
            Button("Nechat, jak jsou", role: .cancel) {}
        } message: { Text("Tvoje prohození by se ztratila.") }
        .toolbar { if navrh != nil, trenink != nil { ToolbarItem(placement: .topBarTrailing) { Button("Uložit") { ulozNavrh() }.fontWeight(.semibold) } } }
        .sheet(isPresented: $pravidlo) { PravidloDresuView().zakryt(list: true) }
        .refreshable { await nacti() }
        .task(id: (trenink?.id ?? "") + (v.spojeno ? "1" : "0")) { await nacti() }
        }
    }
    private func nacti() async {
        await k.obnovKadr(); await k.obnovPravidla()
        if let trenink { await k.nactiDochazku(trenink) }
    }

    @ViewBuilder private func obsah(_ t: Trenink) -> some View {
        let d = k.dochazka(t), pritomni = d.pritomni(k.hraci)
        let dresy = navrh?.dresy ?? d.dresy, petky = navrh?.petky ?? d.petky
        kartaPravidla
        Karta {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(Cesky.pocet(pritomni.count, "přítomný", "přítomní", "přítomných")).font(.headline).foregroundStyle(Barva.text)
                    Spacer()
                    vyberBarev
                }
                Moznosti {
                    Button { zkusRozdelit(.jakoVzdy, t) } label: { Label("Jako vždy", systemImage: "person.2.badge.gearshape") }.buttonStyle(Tlacitko(hlavni: true, siroke: true))
                    Button { zkusRozdelit(.nahodne, t) } label: { Label("Náhodně", systemImage: "shuffle") }.buttonStyle(Tlacitko(siroke: true))
                }.disabled(pritomni.isEmpty || pocitam)
                if pocitam { HStack { ProgressView(); Text("Rozděluju…").font(.footnote).foregroundStyle(Barva.slabsi) } }
                if pritomni.isEmpty { Text("Nikdo zatím nemá „přijde“. Docházku zadáš v záložce Dnes.").font(.footnote).foregroundStyle(Barva.slabsi) }
            }
        }
        if let n = navrh {
            HStack(spacing: 8) {
                Label(n.zTelefonu ? "Návrh spočítaný v telefonu, neuložený" : "Návrh, zatím neuložený", systemImage: "pencil.circle").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.pozor)
                Spacer(minLength: 0)
                Button("Zahodit") { if n.rucne { dotaz = .zahodit } else { navrh = nil; vybrany = nil } }.font(.subheadline.weight(.medium))
            }
            Upozorneni(t: n.upozorneni)
            Button("Uložit rozdělení") { ulozNavrh() }.buttonStyle(Tlacitko(hlavni: true, siroke: true))
        } else { StavOdeslani(t: t) }
        if !dresy.isEmpty {
            let zmena = zmenaDochazky(pritomni, dresy)
            if zmena.prisli > 0 || zmena.odesli > 0 {
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Docházka se od rozdělení změnila").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text)
                        Text([zmena.prisli > 0 ? "+\(zmena.prisli) bez dresu" : nil, zmena.odesli > 0 ? "−\(zmena.odesli) už nepřijde" : nil].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(Barva.slabsi)
                        Button("Doplnit a odebrat") {
                            let x = Rozdeleni.doplnit(pritomni, barvy: barvy, dresy: dresy, petky: petky)
                            navrh = Navrh(dresy: x.dresy, petky: x.petky, upozorneni: Rozdeleni.upozorneni(x.dresy, pritomni, barvy), zTelefonu: false, rucne: navrh?.rucne ?? false)
                        }.buttonStyle(Tlacitko(siroke: true))
                    }
                }
            }
            if navrh == nil { Upozorneni(t: Rozdeleni.upozorneni(dresy, pritomni, barvy)) }
        }
        if dresy.isEmpty, navrh == nil {
            if !pritomni.isEmpty { Prazdno(znak: "tshirt", text: "Dresy zatím nerozdělené", pod: "Klepni na „Jako vždy“ nebo „Náhodně“.") }
        } else {
            if vybrany != nil { Text("Klepni na hráče, se kterým se má prohodit, nebo na barvu, kam ho přesunout.").font(.footnote.weight(.medium)).foregroundStyle(Barva.pozor) }
            Color.clear.frame(height: 0).id("rozdeleni")
            ForEach(Array(Set(barvy + dresy.values)).sorted { (barvy.firstIndex(of: $0) ?? 99, $0) < (barvy.firstIndex(of: $1) ?? 99, $1) }, id: \.self) { b in
                sloupec(b, dresy: dresy, petky: petky.filter { $0.barva == b }, pritomni: pritomni, t: t)
            }
            let bez = pritomni.filter { dresy[$0.id] == nil }
            if !bez.isEmpty {
                Nadpis("Bez dresu · \(bez.count)")
                Zalomeni { ForEach(bez) { h in cip(h, misto: nil, t: t, dresy: dresy, petky: petky) } }
            }
        }
    }

    private var kartaPravidla: some View {
        Button { pravidlo = true } label: {
            HStack(spacing: 12) {
                Ikona(znak: "text.quote")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pravidlo dresů").font(.body.weight(.semibold)).foregroundStyle(Barva.text)
                    let text = k.pravidla.data?.text ?? ""
                    Text(text.isEmpty ? "Zatím žádné. Napiš jednou větou, kdo k sobě patří a v jaké barvě." : "„\(text)“").font(.subheadline).foregroundStyle(Barva.slabsi).lineLimit(2).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Sipka()
            }.padding(14).sklo().contentShape(Rectangle())
        }.buttonStyle(Stisk())
    }
    private var vyberBarev: some View {
        Menu {
            ForEach(Array(barvy.enumerated()), id: \.offset) { i, b in
                Menu("\(i + 1). barva: " + BarvaDresu.jednotne(b)) {
                    ForEach(BarvaDresu.nabidka.filter { !barvy.contains($0) }, id: \.self) { n in Button(BarvaDresu.jednotne(n)) { var x = barvy; x[i] = n; ulozeneBarvy = x.joined(separator: ",") } }
                }
            }
            if barvy.count < 4 { Button("Přidat barvu", systemImage: "plus") { if let n = BarvaDresu.nabidka.first(where: { !barvy.contains($0) }) { ulozeneBarvy = (barvy + [n]).joined(separator: ",") } } }
            if barvy.count > 2 { Button("Jen dvě barvy", systemImage: "minus") { ulozeneBarvy = barvy.prefix(2).joined(separator: ",") } }
        } label: {
            HStack(spacing: -6) { ForEach(barvy, id: \.self) { b in Circle().fill(KadrBarvy.dres(b)).frame(width: 24, height: 24).overlay(Circle().strokeBorder(Barva.pozadi, lineWidth: 2)) } }
                .padding(.horizontal, 8).frame(minHeight: 44).contentShape(Rectangle())
        }.accessibilityLabel("Barvy dresů: " + barvy.map(BarvaDresu.jednotne).joined(separator: ", "))
    }

    private func sloupec(_ b: String, dresy: [String: String], petky: [Petka], pritomni: [Hrac], t: Trenink) -> some View {
        let v = pritomni.filter { dresy[$0.id] == b }
        let podle = Dictionary(uniqueKeysWithValues: k.hraci.map { ($0.id, $0) })
        let vPetkach = Set(petky.flatMap(\.hraci).map(\.id))
        let mimo = v.filter { !vPetkach.contains($0.id) }
        return VStack(alignment: .leading, spacing: 10) {
            Button { if let x = vybrany { presun(x, b, t) } } label: {
                HStack(spacing: 10) {
                    Circle().fill(KadrBarvy.dres(b)).frame(width: 22, height: 22)
                    Text(BarvaDresu.nazev(b)).font(.title3.weight(.bold)).foregroundStyle(Barva.text)
                    Text("\(v.count)").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Barva.text)
                    Spacer(minLength: 0)
                    Text(Post.allCases.map { p in "\(v.filter { $0.post == p }.count)\(p.zkratka)" }.joined(separator: " ")).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text)
                    let s = [Skupina.A, .mezi, .B].map { x in (x.zkratka, v.filter { $0.skupina == x }.count) }.filter { $0.1 > 0 }
                    if !s.isEmpty { Text(s.map { "\($0.0)\($0.1)" }.joined(separator: " ")).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Barva.text) }
                }.padding(.top, 10).contentShape(Rectangle())
            }.buttonStyle(.plain)
            .dropDestination(for: String.self) { ids, _ in guard let x = ids.first else { return false }; presun(x, b, t); return true }
            ForEach(petky) { p in
                VStack(alignment: .leading, spacing: 8) {
                    Text(p.nazev).font(.footnote.weight(.bold)).foregroundStyle(Barva.slabsi).textCase(.uppercase)
                    Zalomeni(mezera: 6) {
                        ForEach(p.hraci, id: \.self) { m in if let h = podle[m.id] { cip(h, misto: m, t: t, dresy: dresy, petky: petky) } }
                    }
                }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(KadrBarvy.dres(b).opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(KadrBarvy.dres(b).opacity(0.35), lineWidth: 1))
            }
            if !mimo.isEmpty {
                Zalomeni(mezera: 6) { ForEach(mimo) { h in cip(h, misto: nil, t: t, dresy: dresy, petky: petky) } }
            }
        }
    }

    private func cip(_ h: Hrac, misto m: MistoVPetce?, t: Trenink, dresy: [String: String], petky: [Petka]) -> some View {
        let je = vybrany == h.id, b = dresy[h.id]
        let mimoPost = m.flatMap { Rozdeleni.mimoPost($0, h) }
        return Button { klep(h.id, t) } label: {
            HStack(spacing: 6) {
                HracKolecko(h: h, strana: 28, dres: b)
                VStack(alignment: .leading, spacing: 0) {
                    Text(h.kratce).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(1)
                    HStack(spacing: 3) {
                        if let x = m?.misto { Text(x == "G" ? "brankář" : x).font(.footnote.weight(.bold)).foregroundStyle(Barva.slabsi) }
                        else if m != nil || h.post != .brankar { Text(m == nil ? (h.post?.zkratka ?? "?") : "6. hráč").font(.footnote.weight(.bold)).foregroundStyle(Barva.slabsi) }
                        if let p = mimoPost { Text("hraje \(p.zkratka)").font(.footnote.weight(.heavy)).foregroundStyle(Barva.pozor) }
                    }
                }
            }
            .padding(.leading, 4).padding(.trailing, 10).frame(minHeight: 40)
            .background(je ? Barva.hlavni.opacity(0.25) : Barva.plocha2, in: Capsule())
            .overlay(Capsule().strokeBorder(je ? Barva.akcent : Barva.hrana, lineWidth: je ? 2 : 1))
        }
        .buttonStyle(Stisk())
        .draggable(h.id) { HracKolecko(h: h, strana: 44, dres: b) }
        .dropDestination(for: String.self) { ids, _ in guard let x = ids.first, x != h.id else { return false }; prohod(x, h.id, t); return true }
        .accessibilityLabel(h.kratce + (m?.misto.map { ", \($0)" } ?? "") + (mimoPost.map { ", hraje \($0.nazev.lowercased())" } ?? ""))
        .accessibilityHint(je ? "Vybraný. Klepni na jiného hráče pro prohození." : "Klepnutím vybereš k prohození")
    }

    private func zkusRozdelit(_ z: Rozdeleni.Zpusob, _ t: Trenink) { if navrh?.rucne == true { dotaz = .prepocitat(z) } else { Task { await rozdel(z, t) } } }
    private func rozdel(_ z: Rozdeleni.Zpusob, _ t: Trenink) async {
        pocitam = true; vybrany = nil
        let r = await k.rozdel(z, t, barvy: barvy)
        navrh = Navrh(dresy: r.vysledek.dresy, petky: r.vysledek.petky, upozorneni: r.vysledek.upozorneni, zTelefonu: r.zTelefonu)
        pocitam = false
    }
    private func aktualni(_ t: Trenink) -> Navrh {
        if let navrh { return navrh }
        let d = k.dochazka(t)
        return Navrh(dresy: d.dresy, petky: d.petky, upozorneni: [], zTelefonu: false)
    }
    private func klep(_ id: String, _ t: Trenink) {
        guard let x = vybrany else { vybrany = id; return }
        if x == id { vybrany = nil; return }
        prohod(x, id, t)
    }
    private func prohod(_ a: String, _ b: String, _ t: Trenink) {
        var n = aktualni(t)
        Rozdeleni.prohod(a, b, dresy: &n.dresy, petky: &n.petky)
        n.upozorneni = Rozdeleni.upozorneni(n.dresy, k.dochazka(t).pritomni(k.hraci), barvy)
        n.rucne = true; navrh = n; vybrany = nil
    }
    private func presun(_ id: String, _ b: String, _ t: Trenink) {
        var n = aktualni(t)
        guard n.dresy[id] != b else { vybrany = nil; return }
        Rozdeleni.presun(id, do: b, dresy: &n.dresy, petky: &n.petky)
        n.upozorneni = Rozdeleni.upozorneni(n.dresy, k.dochazka(t).pritomni(k.hraci), barvy)
        n.rucne = true; navrh = n; vybrany = nil
    }
    private func ulozNavrh() {
        guard let t = trenink, let n = navrh else { return }
        k.ulozSestavu(n.dresy, n.petky, t)
        navrh = nil; vybrany = nil
    }
    private func zmenaDochazky(_ pritomni: [Hrac], _ dresy: [String: String]) -> (prisli: Int, odesli: Int) {
        let ids = Set(pritomni.map(\.id))
        return (pritomni.filter { dresy[$0.id] == nil }.count, dresy.keys.filter { !ids.contains($0) }.count)
    }
}

struct PravidloDresuView: View {
    @EnvironmentObject var k: KadrStav
    @Environment(\.dismiss) private var zavri
    @State private var text = ""
    @State private var rozbor: RozborPravidel?
    @State private var pracuju = false
    @State private var chyba: String?
    @State private var nacteno = false
    @State private var zahodit = false
    @State private var puvodni = ""
    private var zmeneno: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines) != puvodni }
    @FocusState private var psani: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Napiš jednou větou, kdo k sobě patří a v jaké barvě. Třeba: „Áčko modří, béčko žlutí, Mezi doplní, kde chybí. Brankáři vždy proti sobě.“").font(.subheadline).foregroundStyle(Barva.slabsi)
                    TextEditor(text: $text).focused($psani).frame(minHeight: 110).scrollContentBackground(.hidden).padding(10).background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).foregroundStyle(Barva.text)
                    Button { Task { await rozeber() } } label: { if pracuju { ProgressView() } else { Text(rozbor == nil ? "Rozebrat větu" : "Rozebrat znovu") } }
                        .buttonStyle(Tlacitko(hlavni: rozbor == nil, siroke: true)).disabled(pracuju || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if let chyba { Label(chyba, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(Barva.chyba) }
                    if let r = rozbor { vysledek(r) }
                    else if let p = k.pravidla.data?.pravidla, !p.prazdna { Nadpis("Platí teď"); popis(p) }
                }.padding(16)
            }
            .background(Pozadi())
            .navigationTitle("Pravidlo dresů").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zavřít") { if zmeneno { zahodit = true } else { zavri() } } }
                ToolbarItem(placement: .confirmationAction) { if let r = rozbor, r.nejasne.isEmpty { Button("Uložit") { Task { await uloz(r) } }.disabled(pracuju) } }
            }
            .onAppear { guard !nacteno else { return }; nacteno = true; text = k.pravidla.data?.text ?? ""; puvodni = text.trimmingCharacters(in: .whitespacesAndNewlines) }
        }.interactiveDismissDisabled(pracuju || zmeneno)
        .confirmationDialog("Pravidlo není uložené", isPresented: $zahodit, titleVisibility: .visible) { Button("Zahodit změny", role: .destructive) { zavri() }; Button("Pokračovat v úpravách", role: .cancel) {} }
    }
    @ViewBuilder private func vysledek(_ r: RozborPravidel) -> some View {
        if !r.nejasne.isEmpty {
            Nadpis("Koho myslíš?")
            ForEach(Array(r.nejasne.enumerated()), id: \.offset) { _, n in
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(n.moznosti.isEmpty ? "„\(n.slovo)“ v kádru nikdo není. Oprav větu." : "„\(n.slovo)“ – vyber hráče:").font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text)
                        Zalomeni {
                            ForEach(n.moznosti, id: \.self) { id in
                                Button(k.hrac(id)?.jmeno ?? "Hráč") { if let j = k.hrac(id)?.jmeno { text = nahrad(n.slovo, j, v: text); Task { await rozeber() } } }.buttonStyle(Tlacitko())
                            }
                        }
                    }
                }
            }
        }
        if !r.otazky.isEmpty {
            Nadpis("Nejasné")
            ForEach(r.otazky, id: \.self) { o in Label(o, systemImage: "questionmark.bubble").font(.subheadline).foregroundStyle(Barva.pozor) }
            Poznamka("Doplň to do věty a rozeber znovu.")
        }
        Nadpis("Takhle tomu rozumím")
        if r.pravidla.prazdna { Text("Ve větě jsem nenašel žádné pravidlo.").foregroundStyle(Barva.slabsi) } else { popis(r.pravidla) }
        if r.nejasne.isEmpty { Button("Uložit pravidlo") { Task { await uloz(r) } }.buttonStyle(Tlacitko(hlavni: true, siroke: true)).disabled(pracuju) }
    }
    private func popis(_ p: PravidlaDresu) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(p.skupiny.enumerated()), id: \.offset) { _, s in
                Karta {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) { Circle().fill(KadrBarvy.dres(BarvaDresu.normalni(s.barva))).frame(width: 18, height: 18); Text("Vždy " + BarvaDresu.jednotne(BarvaDresu.normalni(s.barva))).font(.body.weight(.semibold)).foregroundStyle(Barva.text); Text("\(s.hraci.count)").foregroundStyle(Barva.slabsi) }
                        Text(s.hraci.map(k.jmeno).joined(separator: ", ")).font(.subheadline).foregroundStyle(Barva.slabsi)
                    }
                }
            }
            ForEach(Array(p.spolu.enumerated()), id: \.offset) { _, s in Label("Spolu: " + s.map(k.jmeno).joined(separator: " + "), systemImage: "link").font(.subheadline).foregroundStyle(Barva.text) }
            ForEach(Array(p.neSpolu.enumerated()), id: \.offset) { _, s in Label("Proti sobě: " + s.map(k.jmeno).joined(separator: " × "), systemImage: "arrow.left.arrow.right").font(.subheadline).foregroundStyle(Barva.text) }
        }
    }
    private func nahrad(_ slovo: String, _ jmeno: String, v t: String) -> String {
        guard let r = t.range(of: slovo, options: [.caseInsensitive, .diacriticInsensitive]) else { return t }
        return t.replacingCharacters(in: r, with: jmeno)
    }
    private func rozeber() async {
        psani = false; pracuju = true; chyba = nil
        do { rozbor = try await k.rozeber(text) } catch { chyba = error.localizedDescription }
        pracuju = false
    }
    private func uloz(_ r: RozborPravidel) async {
        pracuju = true; chyba = nil
        do { try await k.ulozPravidla(r.pravidla, text: text.trimmingCharacters(in: .whitespacesAndNewlines)); zavri() } catch { chyba = error.localizedDescription }
        pracuju = false
    }
}
