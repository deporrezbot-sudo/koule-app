import AVFoundation
import ImageIO
import UIKit
import UniformTypeIdentifiers

@MainActor
enum Nacteni {
    private static let slozka = FileManager.default.temporaryDirectory.appendingPathComponent("sdileni", isDirectory: true)
    static func uklid(_ m: SdileniModel) { if let u = m.slozka { try? FileManager.default.removeItem(at: u) } }
    private static func uklidStare() {
        for f in (try? FileManager.default.contentsOfDirectory(at: slozka, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            if let d = try? f.resourceValues(forKeys: [.creationDateKey]).creationDate, d < Date().addingTimeInterval(-86400) { try? FileManager.default.removeItem(at: f) }
        }
    }

    static func nacti(_ veci: [NSExtensionItem], do m: SdileniModel) async {
        uklidStare()
        let moje = slozka.appendingPathComponent(UUID().uuidString, isDirectory: true); m.slozka = moje
        defer { if m.zavreno { uklid(m) } }
        try? FileManager.default.createDirectory(at: moje, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        var texty: [String] = []
        for v in veci where !m.zavreno {
            var mameText = false
            for p in v.attachments ?? [] {
                if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) { m.prilohy.append(await obrazek(p, moje, m.prilohy.count + 1)) }
                else if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) || p.hasItemConformingToTypeIdentifier(UTType.movie.identifier) { m.prilohy.append(await soubor(p, moje)) }
                else if p.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    if let u = await odkaz(p) { if !m.odkazy.contains(u) { m.odkazy.append(u) } } else { m.prilohy.append(vadna("Odkaz", "Odkaz se nepodařilo načíst.")) }
                } else if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    if let t = await text(p) { texty.append(t); mameText = true } else { m.prilohy.append(vadna("Text", "Text se nepodařilo načíst.")) }
                } else { m.prilohy.append(await soubor(p, moje)) }
            }
            if !mameText, let t = v.attributedContentText?.string { texty.append(t) }
        }
        m.texty = Sdileni.bezOpakovani(texty, odkazy: m.odkazy)
        m.nacita = false
        if m.prazdne { m.hlaska = "Tohle Jarvis přečíst neumí. Můžeš mu ale napsat." }
    }

    private static func vadna(_ nazev: String, _ proc: String) -> SdileniModel.Priloha { .init(nazev: nazev, znak: "exclamationmark.triangle.fill", chyba: proc) }

    private static func obrazek(_ p: NSItemProvider, _ kam: URL, _ poradi: Int) async -> SdileniModel.Priloha {
        if p.hasItemConformingToTypeIdentifier(UTType.gif.identifier) { return await soubor(p, kam) }
        let nazev = "fotka-\(Cas.hodiny(Date()).replacingOccurrences(of: ":", with: ""))-\(poradi).jpg", cil = kam.appendingPathComponent(UUID().uuidString + ".jpg")
        var ok = false
        if case .success(let u) = await vytahni(p, UTType.image.identifier, kam, nejvys: .max) {
            ok = await Task.detached(priority: .userInitiated) { zmensi(u, cil) }.value
            if !ok { var x = hotova(u, p.suggestedName ?? u.lastPathComponent); x.pozn = "Jde v původní podobě, může v ní být i místo pořízení."; return x }
            try? FileManager.default.removeItem(at: u)
        } else if let o = await uiImage(p) {
            let nej = max(o.size.width, o.size.height) * o.scale, k = min(1, 3000 / max(nej, 1)), s = CGSize(width: o.size.width * o.scale * k, height: o.size.height * o.scale * k)
            let f = UIGraphicsImageRendererFormat(); f.scale = 1
            ok = (try? UIGraphicsImageRenderer(size: s, format: f).jpegData(withCompressionQuality: 0.88) { _ in o.draw(in: CGRect(origin: .zero, size: s)) }.write(to: cil)) != nil
        }
        guard ok else { return vadna("Fotka", "Fotku se nepodařilo načíst.") }
        var x = hotova(cil, nazev); x.mime = "image/jpeg"; x.nahled = nahled(cil)
        return x
    }
    nonisolated private static func zmensi(_ u: URL, _ cil: URL) -> Bool {
        guard let o = zmenseny(u, 3000), let d = CGImageDestinationCreateWithURL(cil as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(d, o, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        return CGImageDestinationFinalize(d)
    }
    nonisolated private static func zmenseny(_ u: URL, _ nejvys: Int) -> CGImage? {
        guard let z = CGImageSourceCreateWithURL(u as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(z, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: nejvys] as CFDictionary)
    }
    private static func nahled(_ u: URL) -> UIImage? { zmenseny(u, 160).map { UIImage(cgImage: $0) } }

    private static func soubor(_ p: NSItemProvider, _ kam: URL) async -> SdileniModel.Priloha {
        let jmeno = p.suggestedName ?? "soubor"
        guard let typ = p.registeredTypeIdentifiers.first(where: { t in UTType(t).map { !$0.conforms(to: .url) } ?? true }) else {
            guard let u = await odkaz(p).flatMap(URL.init(string:)), u.isFileURL else { return vadna(jmeno, "Soubor se nepodařilo načíst.") }
            let pristup = u.startAccessingSecurityScopedResource(); defer { if pristup { u.stopAccessingSecurityScopedResource() } }
            return prevzaty(prenes(u, kam, nejvys: Sdileni.nejvysBajtu), p.suggestedName ?? u.lastPathComponent, nahled: nil)
        }
        let x = await vytahni(p, typ, kam, nejvys: Sdileni.nejvysBajtu)
        var film: UIImage?
        if case .success(let u) = x, UTType(filenameExtension: u.pathExtension)?.conforms(to: .movie) == true {
            let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: 160, height: 160)
            film = (try? await g.image(at: .zero).image).map { UIImage(cgImage: $0) }
        }
        return prevzaty(x, jmeno, nahled: film)
    }
    private static func prevzaty(_ v: Result<URL, Error>, _ jmeno: String, nahled: UIImage?) -> SdileniModel.Priloha {
        switch v {
        case .failure(let e): return vadna(jmeno, (e as? Chyba ?? .text("Soubor se nepodařilo načíst.")).localizedDescription)
        case .success(let u):
            let pr = u.pathExtension
            var x = hotova(u, pr.isEmpty || jmeno.lowercased().hasSuffix("." + pr.lowercased()) ? jmeno : jmeno + "." + pr)
            if UTType(filenameExtension: pr)?.conforms(to: .movie) == true { x.znak = "play.rectangle.fill" }
            x.nahled = nahled
            return x
        }
    }
    private static func hotova(_ u: URL, _ nazev: String) -> SdileniModel.Priloha {
        let n = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return .init(nazev: nazev, mime: UTType(filenameExtension: u.pathExtension)?.preferredMIMEType ?? "application/octet-stream", soubor: u,
                     chyba: n == 0 ? "Soubor je prázdný." : n > Sdileni.nejvysBajtu ? "Je větší než 20 MB, server ho nevezme." : nil)
    }

    nonisolated private static func vytahni(_ p: NSItemProvider, _ typ: String, _ kam: URL, nejvys: Int) async -> Result<URL, Error> {
        await withCheckedContinuation { c in
            _ = p.loadFileRepresentation(forTypeIdentifier: typ) { u, _ in
                guard let u else { c.resume(returning: .failure(Chyba.text("Soubor se nepodařilo načíst."))); return }
                c.resume(returning: prenes(u, kam, nejvys: nejvys))
            }
        }
    }
    nonisolated private static func prenes(_ u: URL, _ kam: URL, nejvys: Int) -> Result<URL, Error> {
        let h = try? u.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
        if h?.isDirectory == true { return .failure(Chyba.text("Složku poslat nejde.")) }
        if (h?.fileSize ?? 0) > nejvys { return .failure(Chyba.text("Je větší než 20 MB, server ho nevezme.")) }
        let cil = kam.appendingPathComponent(UUID().uuidString + (u.pathExtension.isEmpty ? "" : "." + u.pathExtension))
        do { try FileManager.default.copyItem(at: u, to: cil); return .success(cil) } catch { return .failure(Chyba.text("Soubor se nepodařilo načíst.")) }
    }
    nonisolated private static func uiImage(_ p: NSItemProvider) async -> UIImage? {
        guard p.canLoadObject(ofClass: UIImage.self) else { return nil }
        return await withCheckedContinuation { c in _ = p.loadObject(ofClass: UIImage.self) { o, _ in c.resume(returning: o as? UIImage) } }
    }
    nonisolated private static func odkaz(_ p: NSItemProvider) async -> String? {
        await withCheckedContinuation { c in _ = p.loadObject(ofClass: NSURL.self) { o, _ in c.resume(returning: (o as? NSURL)?.absoluteString) } }
    }
    nonisolated private static func text(_ p: NSItemProvider) async -> String? {
        await withCheckedContinuation { c in _ = p.loadObject(ofClass: NSString.self) { o, _ in c.resume(returning: (o as? NSString).map { $0 as String }) } }
    }
}
