import SwiftUI

struct AgentiAppka: Hashable {}
struct AgentKroky: Hashable { let jmeno: String }

struct AgentiView: View {
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    @Environment(\.scenePhase) private var faze
    private var sloupce: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: pismo.isAccessibilitySize ? 1 : 2) }
    private var zdroj: Zdroj<[Agent]> { Zdroj(data: v.agenti.isEmpty && !v.zkuseno ? nil : v.agenti, kdy: v.prehledKdy, pcSpi: v.pcSpi, chyba: v.agenti.isEmpty && v.zkuseno && !v.spojeno ? v.chybaServeru ?? "Teď nejsi připojený" : nil) }

    var body: some View {
        Obrazovka(nazev: "Agenti", zdroj: zdroj, prazdne: { $0.isEmpty }, znak: "person.3", nic: "Žádní agenti", obnov: { await v.obnovPrehled(); await v.obnovKroky() }) { a in
            let r = Agent.rozdel(a), prvni = r.aktivni.first { $0.jeHlavni }, dalsi = r.aktivni.filter { !$0.jeHlavni }
            if v.agentiZive { Text(Agent.souhrn(a)).font(.subheadline).foregroundStyle(Barva.slabsi).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4) }
            Nadpis("Aktivní")
            if let prvni { odkaz(prvni) { DlazdiceAgenta(agent: prvni, siroka: true) } }
            if !dalsi.isEmpty { LazyVGrid(columns: sloupce, spacing: 12) { ForEach(dalsi) { x in odkaz(x) { DlazdiceAgenta(agent: x) } } }.plynule(pri: dalsi.map(\.id)) }
            if !r.neaktivni.isEmpty {
                Nadpis("Neaktivní").padding(.top, 8)
                LazyVGrid(columns: sloupce, spacing: 12) { ForEach(r.neaktivni) { x in odkaz(x) { klidna(x) } } }
            }
        }
        .task(id: faze == .active && v.umiKroky) { if faze == .active, v.umiKroky { await v.sledujKroky() } }
    }
    private func odkaz<O: View>(_ a: Agent, @ViewBuilder _ o: () -> O) -> some View {
        NavigationLink(value: AgentKroky(jmeno: a.jmeno), label: o).buttonStyle(Stisk())
    }
    private func klidna(_ a: Agent) -> some View {
        HStack(spacing: 10) {
            LogoVeci(vec: .agent(a.jmeno), strana: 36).opacity(0.75)
            VStack(alignment: .leading, spacing: 2) {
                Text(Cesky.jmeno(a.jmeno)).font(.subheadline.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(2).minimumScaleFactor(0.85)
                Text(a.slovoDlazdice + (a.zmenen.map { ", " + Cas.stari($0, v.ted()) } ?? "")).font(.footnote).foregroundStyle(Barva.slabsi).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: 64, maxHeight: .infinity, alignment: .leading)
        .sklo(20).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

struct DlazdiceAgenta: View {
    let agent: Agent
    var siroka = false
    @Environment(Velin.self) var v
    @Environment(\.dynamicTypeSize) private var pismo
    private var velke: Bool { pismo.isAccessibilitySize }
    var body: some View {
        let p = v.pohyb(agent.jmeno), pruh = v.prubehy("agent:" + agent.jmeno).first { $0.bezi } ?? (agent.jeHlavni ? v.prubehy("jarvis").first { $0.bezi } : nil)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                LogoVeci(vec: .agent(agent.jmeno), strana: siroka ? 48 : 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Cesky.jmeno(agent.jmeno)).font(siroka ? .headline : .subheadline.weight(.semibold)).foregroundStyle(Barva.text).lineLimit(2).minimumScaleFactor(0.8)
                    StavAgenta(agent: agent, zive: v.agentiZive).lineLimit(velke ? 4 : 2)
                }
                Spacer(minLength: 0)
            }
            if !agent.dela.isEmpty {
                Text(Cesky.nelamat(agent.dela)).font(.subheadline).foregroundStyle(Barva.text).lineLimit(velke ? 6 : siroka ? 3 : 4).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if agent.maka, let k = p?.krok { OknoKroku(krok: k) }
            if let b = agent.bezPohybu(p, v.ted()) { Label(b, systemImage: "exclamationmark.triangle.fill").font(.footnote.weight(.semibold)).foregroundStyle(Barva.pozor) }
            if let pruh {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(Cesky.nelamat(pruh.popis)).lineLimit(velke ? 3 : 1)
                        Spacer(minLength: 0)
                        Text(pruh.slovo).monospacedDigit().fontWeight(.semibold).fixedSize()
                    }.font(.footnote).foregroundStyle(pruh.stav == "stoji" ? Barva.pozor : Barva.slabsi)
                    if let h = pruh.pruh { CaraPrace(podil: h, zive: pruh.stav != "stoji").accessibilityHidden(true) }
                }
            }
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sklo(24).contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

struct StavAgenta: View {
    let agent: Agent
    var zive = true
    var body: some View {
        let barva = zive ? (agent.maka && agent.stav != "potrebuje_te" ? Barva.akcent : Barva.agenta(agent.stav)) : Barva.nevim
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle().fill(barva).frame(width: 8, height: 8)
            Text(Cesky.nelamat(agent.slovoDlazdice)).font(.footnote.weight(.medium)).foregroundStyle(zive && ["potrebuje_te", "stoji"].contains(agent.stav) ? barva : Barva.slabsi).multilineTextAlignment(.leading)
        }
    }
}

struct OknoKroku: View {
    let krok: KrokAgenta
    @Environment(Velin.self) var v
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Cesky.nelamat(krok.text)).font(.footnote.weight(.medium)).foregroundStyle(krok.bezi ? Barva.text : Barva.slabsi).lineLimit(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity).plynule(pri: krok.id)
            if krok.bezi { DobaKroku(krok: krok, pred: "běží ").foregroundStyle(Barva.akcent) }
            else { Text((krok.stav == "chyba" ? "nevyšlo" : "hotovo") + (krok.konec.map { " " + Cas.stari($0, v.ted()) } ?? "")).font(.footnote).foregroundStyle(Barva.slabsi) }
        }
        .padding(.horizontal, 10).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
        .background(Barva.plocha2, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(krok.bezi ? Barva.akcent.opacity(0.45) : Barva.okraj, lineWidth: 1) }
    }
}

struct DobaKroku: View {
    let krok: KrokAgenta
    var pred = ""
    @Environment(Velin.self) var v
    var body: some View {
        if krok.bezi { TimelineView(.periodic(from: .now, by: 1)) { _ in text } } else { text }
    }
    @ViewBuilder private var text: some View { if let d = krok.doba(v.ted()) { Text(pred + d).font(.footnote.weight(.semibold)).monospacedDigit() } }
}

struct AgentKrokyView: View {
    let jmeno: String
    @Environment(Velin.self) var v
    @Environment(\.scenePhase) private var faze
    @State private var kroky = Zdroj<[KrokAgenta]>()
    private var agent: Agent? { v.agenti.first { $0.jmeno == jmeno } }
    private var zive: Bool { v.agentiZive && kroky.chyba == nil && !kroky.pcSpi }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let k = v.prehledKdy, !v.agentiZive, v.zkuseno { StaraData(kdy: k, pcSpi: v.pcSpi) }
                if let agent { DlazdiceAgenta(agent: agent, siroka: true) }
                NavigationLink(value: Mistnost(jmeno: jmeno)) {
                    HStack(spacing: 12) {
                        Image(systemName: "bubble.left.and.text.bubble.right.fill").foregroundStyle(Barva.akcent)
                        Text("Otevřít místnost").font(.body.weight(.medium)).foregroundStyle(Barva.text)
                        Spacer(minLength: 0); Sipka()
                    }.padding(16).frame(maxWidth: .infinity, minHeight: 52).sklo(20).contentShape(Rectangle())
                }.buttonStyle(Stisk())
                Nadpis("Poslední kroky").padding(.top, 8)
                seznam
            }.padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
        }
        .mekkyDole().background(Pozadi())
        .navigationTitle(Cesky.jmeno(jmeno)).navigationBarTitleDisplayMode(.inline)
        .refreshable { await v.obnovPrehled(); await obnov() }
        .task(id: faze == .active && v.umiKroky) {
            guard faze == .active, v.umiKroky else { return }
            while !Task.isCancelled { await v.obnovKroky(); await obnov(); try? await Task.sleep(for: .seconds(5)) }
        }
    }
    @ViewBuilder private var seznam: some View {
        if !v.umiKroky || kroky.neumi { Prazdno(znak: "hourglass", text: "Kroky server zatím neposílá", pod: "Přibudou s novější verzí serveru.") }
        else if let d = kroky.data {
            if d.isEmpty { Prazdno(znak: "moon.zzz", text: "Zatím žádné kroky", pod: "Ukážou se, jakmile začne pracovat.") }
            else { VStack(spacing: 0) { ForEach(d) { k in radek(k).transition(.pribude); if k.id != d.last?.id { Cara(odsad: 44) } } }.plynule(pri: d.map(\.id)).padding(.vertical, 6).sklo(22) }
        } else if let c = kroky.chyba { Prazdno(znak: "wifi.slash", text: c) }
        else { Kostra() }
    }
    private func radek(_ k: KrokAgenta) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: k.stav == "chyba" ? "minus.circle" : k.bezi ? "circle.dotted" : "checkmark.circle.fill")
                .contentTransition(.symbolEffect(.replace)).plynule(pri: k.stav)
                .foregroundStyle(k.bezi ? (zive ? Barva.akcent : Barva.nevim) : Barva.slabsi).frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(Cesky.nelamat(k.text)).font(.subheadline.weight(k.bezi ? .semibold : .regular)).foregroundStyle(Barva.text).fixedSize(horizontal: false, vertical: true)
                if k.bezi { if zive { DobaKroku(krok: k, pred: "běží ").foregroundStyle(Barva.akcent) } }
                else { Text([k.stav == "chyba" ? "nevyšlo" : nil, k.konec.map { Cas.stari($0, v.ted()) }, k.doba(v.ted()).map { "trvalo " + $0 }].compactMap { $0 }.joined(separator: ", ")).font(.footnote).monospacedDigit().foregroundStyle(Barva.slabsi) }
            }
            Spacer(minLength: 0)
        }.padding(.horizontal, 14).padding(.vertical, 10).accessibilityElement(children: .combine)
    }
    private func obnov() async {
        guard v.umiKroky else { return }
        let n = jmeno.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? jmeno
        do {
            let j = try await v.nacti("api/agenti/\(n)/kroky?pocet=30", uloz: false)
            kroky = Zdroj(data: KrokAgenta.seznam(j), kdy: j.cas("data_z") ?? v.ted(), pcSpi: j.b("pc_spi") ?? false)
        } catch is CancellationError { return }
        catch Chyba.neumi { kroky = Zdroj(neumi: true) }
        catch { kroky.chyba = error.localizedDescription }
    }
}

struct PraveDela: View {
    @Environment(Velin.self) var v
    @EnvironmentObject var cesty: Cesty
    @Environment(\.scenePhase) private var faze
    private var agent: Agent? { v.agenti.first { $0.jeHlavni } }
    private var maka: Bool { v.agentiZive && (v.jarvisPracuje || agent?.maka == true) }
    var body: some View {
        let p = v.pohyb(agent?.jmeno ?? ""), krok = p?.krok.flatMap { $0.bezi ? $0 : nil }, co = krok?.text ?? agent?.dela ?? ""
        Group {
            if maka, let agent, !co.isEmpty {
                Button {
                    var c = NavigationPath(); c.append(AgentiAppka()); c.append(AgentKroky(jmeno: agent.jmeno))
                    cesty.dnes = c; v.zalozka = .dnes
                } label: {
                    HStack(spacing: 8) {
                        Circle().fill(Barva.akcent).frame(width: 8, height: 8)
                        (Text("právě dělá: ").foregroundColor(Barva.slabsi) + Text(Cesky.nelamat(co)).foregroundColor(Barva.text)).font(.footnote).lineLimit(1).contentTransition(.opacity).plynule(pri: co)
                        Spacer(minLength: 0)
                        if let krok { DobaKroku(krok: krok).foregroundStyle(Barva.slabsi).fixedSize() }
                        Sipka()
                    }.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(Stisk()).background(Barva.plocha, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.horizontal, 12).padding(.top, 6)
                .accessibilityHint("Otevře jeho poslední kroky")
            }
        }
        .task(id: faze == .active && maka && v.umiKroky) { if faze == .active, maka, v.umiKroky { await v.sledujKroky() } }
    }
}
