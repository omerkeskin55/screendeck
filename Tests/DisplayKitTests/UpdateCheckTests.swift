import XCTest
@testable import DisplayKit

final class UpdateCheckTests: XCTestCase {
    func testNewerComparesNumbersNotText() {
        XCTAssertTrue(isNewerVersion("v0.2", than: "0.1"))
        XCTAssertTrue(isNewerVersion("0.10", than: "0.9"))
        XCTAssertTrue(isNewerVersion("v1.0.1", than: "1.0"))
    }

    func testSameOrOlderIsNotNewer() {
        XCTAssertFalse(isNewerVersion("v0.1", than: "0.1"))
        XCTAssertFalse(isNewerVersion("v0.1.0", than: "0.1"))
        XCTAssertFalse(isNewerVersion("v0.1", than: "0.2"))
    }

    func testUnreadableTagIsNotNewer() {
        XCTAssertFalse(isNewerVersion("latest", than: "0.1"))
        XCTAssertFalse(isNewerVersion("", than: "0.1"))
    }

    func testReadsTagFromReleaseJSON() {
        XCTAssertEqual(releaseTag(from: Data(#"{"tag_name":"v0.2","name":"x"}"#.utf8)), "v0.2")
        XCTAssertNil(releaseTag(from: Data(#"{"message":"Not Found"}"#.utf8)))
    }
}

final class UpdatePackageTests: XCTestCase {
    private func release(_ assets: String) -> Data { Data(#"{"tag_name":"v0.2","assets":[\#(assets)]}"#.utf8) }

    func testPicksTheAppZipFromThisRepository() {
        let data = release(#"{"name":"notes.txt","browser_download_url":"https://github.com/omerkeskin55/screendeck/releases/download/v0.2/notes.txt"},{"name":"ScreenDeck-0.2.zip","browser_download_url":"https://github.com/omerkeskin55/screendeck/releases/download/v0.2/ScreenDeck-0.2.zip"}"#)
        XCTAssertEqual(releaseZip(from: data)?.lastPathComponent, "ScreenDeck-0.2.zip")
    }

    func testRejectsAZipFromElsewhere() {
        for url in ["https://example.com/ScreenDeck-0.2.zip",
                    "http://github.com/omerkeskin55/screendeck/releases/download/v0.2/ScreenDeck-0.2.zip",
                    "https://github.com/someone/else/releases/download/v0.2/ScreenDeck-0.2.zip"] {
            XCTAssertNil(releaseZip(from: release(#"{"name":"ScreenDeck-0.2.zip","browser_download_url":"\#(url)"}"#)), url)
        }
    }

    func testRefusesAppsNotSignedByUs() throws {
        XCTAssertFalse(isTrustedUpdate(at: URL(fileURLWithPath: "/System/Applications/Calculator.app")))
        let fake = FileManager.default.temporaryDirectory.appendingPathComponent("screendeck-\(UUID().uuidString).app")
        defer { try? FileManager.default.removeItem(at: fake) }
        try FileManager.default.createDirectory(at: fake.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        XCTAssertFalse(isTrustedUpdate(at: fake))
    }

    /// `SCREENDECK_NOTARIZED=<yol>` ile: gerçekten yayınlanabilir bir derleme kabul edilmeli.
    func testAcceptsOurNotarizedBuild() throws {
        let path = ProcessInfo.processInfo.environment["SCREENDECK_NOTARIZED"]
        try XCTSkipUnless(path != nil, "onaylı bir derleme yolu gerekir")
        XCTAssertTrue(isTrustedUpdate(at: URL(fileURLWithPath: path!)))
    }
}

/// İndirilen zip'in açılıp kurulmaya hazır hale gelmesi. `SCREENDECK_NOTARIZED` gerekir.
final class UpdateStagingTests: XCTestCase {
    func testStagesOnlyATrustedNewerBuildAndReplacesTheOldOne() throws {
        let path = ProcessInfo.processInfo.environment["SCREENDECK_NOTARIZED"]
        try XCTSkipUnless(path != nil, "onaylı bir derleme yolu gerekir")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("screendeck-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let zip = dir.appendingPathComponent("ScreenDeck-0.1.zip")
        let ditto = try Process.run(URL(fileURLWithPath: "/usr/bin/ditto"), arguments: ["-c", "-k", "--keepParent", path!, zip.path])
        ditto.waitUntilExit()

        let info = NSDictionary(contentsOf: URL(fileURLWithPath: path!).appendingPathComponent("Contents/Info.plist"))
        let built = try XCTUnwrap(info?["CFBundleShortVersionString"] as? String)
        XCTAssertNil(stageUpdate(zip: zip, into: dir.appendingPathComponent("same"), currentVersion: built), "aynı sürüm kurulmaz")
        let staged = try XCTUnwrap(stageUpdate(zip: zip, into: dir.appendingPathComponent("new"), currentVersion: "0.0"))

        let installed = dir.appendingPathComponent("ScreenDeck.app")
        try FileManager.default.createDirectory(at: installed.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        try installUpdate(staged, over: installed)
        XCTAssertTrue(isTrustedUpdate(at: installed))
    }
}
