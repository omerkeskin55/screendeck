import Foundation
import Security

/// "v0.10" gibi bir etiket, kurulu sürümden yeni mi? Sayı sayı karşılaştırır; okunamayan etiket yeni sayılmaz.
public func isNewerVersion(_ tag: String, than current: String) -> Bool {
    func numbers(_ s: String) -> [Int]? {
        let parts = (s.hasPrefix("v") ? String(s.dropFirst()) : s).split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.compactMap { Int($0) }
        return values.count == parts.count && !values.isEmpty ? values : nil
    }
    guard var new = numbers(tag), var old = numbers(current) else { return false }
    let count = max(new.count, old.count)
    new += Array(repeating: 0, count: count - new.count)
    old += Array(repeating: 0, count: count - old.count)
    return old.lexicographicallyPrecedes(new)
}

/// GitHub "latest release" yanıtındaki sürüm etiketi.
public func releaseTag(from json: Data) -> String? {
    struct Release: Decodable { let tag_name: String }
    return (try? JSONDecoder().decode(Release.self, from: json))?.tag_name
}

/// Yayındaki uygulama zip'i. Yalnızca bu deponun https adresi kabul edilir.
public func releaseZip(from json: Data) -> URL? {
    struct Asset: Decodable { let name: String; let browser_download_url: URL }
    struct Release: Decodable { let assets: [Asset] }
    let assets = (try? JSONDecoder().decode(Release.self, from: json))?.assets ?? []
    return assets.first {
        let url = $0.browser_download_url
        return $0.name.hasPrefix("ScreenDeck-") && $0.name.hasSuffix(".zip") && url.scheme == "https"
            && url.host == "github.com" && url.path.hasPrefix("/omerkeskin55/screendeck/releases/download/")
    }?.browser_download_url
}

/// İndirilen uygulama kurulmadan önce: bizim paket kimliğimiz, bizim takımımızın Developer ID imzası,
/// Apple onayı ve bozulmamış içerik. Biri eksikse kurulmaz.
public func isTrustedUpdate(at app: URL) -> Bool {
    let requirement = "anchor apple generic and identifier \"com.okeskin.ScreenDeck\""
        + " and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
        + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
        + " and certificate leaf[subject.OU] = \"328SDU7DYN\" and notarized"
    var code: SecStaticCode?
    var rule: SecRequirement?
    guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
          SecRequirementCreateWithString(requirement as CFString, [], &rule) == errSecSuccess, let rule else { return false }
    let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
    return SecStaticCodeCheckValidity(code, flags, rule) == errSecSuccess
}

/// Zip'i açar; yalnızca güvenilir ve kurulu olandan yeni bir uygulama çıkarsa yolunu döndürür.
public func stageUpdate(zip: URL, into directory: URL, currentVersion: String) -> URL? {
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    guard let ditto = try? Process.run(URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-x", "-k", zip.path, directory.path]) else { return nil }
    ditto.waitUntilExit()
    let app = directory.appendingPathComponent("ScreenDeck.app")
    guard ditto.terminationStatus == 0, isTrustedUpdate(at: app),
          let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
          let version = info["CFBundleShortVersionString"] as? String,
          isNewerVersion(version, than: currentVersion) else { return nil }
    return app
}

public struct UntrustedUpdate: Error {}

/// Kurulu uygulamanın yerine koyar. Arada dosya değişmiş olabileceği için imza bir kez daha denetlenir.
public func installUpdate(_ staged: URL, over installed: URL) throws {
    guard isTrustedUpdate(at: staged) else { throw UntrustedUpdate() }
    _ = try FileManager.default.replaceItemAt(installed, withItemAt: staged)
}
