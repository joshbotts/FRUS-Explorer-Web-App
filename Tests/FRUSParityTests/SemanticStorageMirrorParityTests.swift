// Administration ▸ Semantic's Match Files (PLAN's S26c), read from the app's source and from web/src at once: the app's
// section of that name (`SemanticStorageSection`) and its report's sentences (`SemanticStorageReport`), in a server's
// words, the match files "in the image" where the app's are downloaded "on this device", and nothing to download or
// remove. The server checks every one in its image before it says what it found, so where the app's Problems say that
// its list is partial, the server's say what it checked. A pin move that changes one fails here until the web follows
// it.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct SemanticStorageMirrorParityTests {
    /// copy.ts's `admin.semantic.vectors` block, flattened.
    static func vectorsBlock() throws -> String {
        let semantic = try SemanticMirrorParityTests.semanticBlock()
        let start = try #require(semantic.range(of: "vectors: {"), "copy.ts has admin.semantic.vectors")
        return String(semantic[start.lowerBound...])
    }

    @Test func theSectionsRowsAreTheAppsInAServersWords() throws {
        let sources = NoteViewParityTests.Sources()
        let section = try sources.app("Settings/SemanticStorageSection.swift")
        let block = try Self.vectorsBlock()
        #expect(NoteViewParityTests.writes(section, "settings.vectors.header", SemanticStorageWords.header))
        #expect(block.contains("header: '\(SemanticStorageWords.header)'"))
        // Downloaded on this device, in the image on this server.
        #expect(NoteViewParityTests.writes(section, "settings.vectors.downloaded.label", "Downloaded"))
        #expect(SemanticStorageWords.heldLabel == "In the Image" && block.contains("held: 'In the Image'"))
        #expect(NoteViewParityTests.writes(section, "settings.vectors.downloaded.value %lld %lld", "%lld of %lld"))
        #expect(SemanticStorageWords.heldValue(3, of: 553) == "3 of 553")
        #expect(NoteViewParityTests.writes(section, "settings.vectors.downloaded.detail %@ %@", "%@ of %@ on this device."))
        #expect(SemanticStorageWords.heldDetail(199_368, of: 162_377_248) == "199 KB of 162.4 MB on this server.")
        #expect(block.contains("of ${published.toLocaleString('en-US')} — ${bytes} of ${publishedBytes} on this server.`"))
        // The section's sizes are ByteCountFormatter's, which both of the server's writers follow.
        #expect(section.contains("ByteCountFormatter.string(fromByteCount: Int64(count), countStyle: .file)"))
        #expect(NoteViewParityTests.writes(section, "settings.vectors.problems.label", SemanticStorageWords.problemsLabel))
        #expect(block.contains("problems: '\(SemanticStorageWords.problemsLabel)'"))
        // A build that can't match by subject: the app's version, the server.
        #expect(NoteViewParityTests.writes(section, "settings.vectors.unavailable.label", SemanticStorageWords.unavailableLabel))
        let unavailable = "This version of the app can’t match documents by subject, so Meaning searches and the semantic matches in Related Documents aren’t available. Nothing is wrong with your library."
        #expect(NoteViewParityTests.writes(section, "settings.vectors.unavailable.detail.v2", unavailable))
        let server = unavailable.replacingOccurrences(of: "This version of the app", with: "This server")
            .replacingOccurrences(of: "your library", with: "its library")
        #expect(SemanticStorageWords.unavailable == server && block.contains("unavailable: '\(server)'"))
        // The footer: the app's, the server's, each volume's match file in the image where the app's downloads with it.
        let footer = "The app can find documents on the same subject even when they use none of the same words. Each volume needs a small extra file for this, its match file, which downloads with the volume and is removed with it (unless you disabled this). Meaning searches need these files, and so do the semantic matches in Related Documents. The feature is experimental, and how well it works on nineteenth-century material is not yet established."
        #expect(NoteViewParityTests.writes(section, "settings.vectors.footer.v4", footer))
        let serverFooter = footer.replacingOccurrences(of: "The app can", with: "The server can")
            .replacingOccurrences(of: "which downloads with the volume and is removed with it (unless you disabled this)", with: "which the image holds for every volume")
        #expect(block.contains("footer: '\(serverFooter)'"))
        // Nothing to download or remove: the app's controls have no words on the server.
        for (key, label) in [("settings.vectors.download.label", "Download Missing Match Files"),
                             ("settings.vectors.downloadAll.label", "Download Match Files for Every Volume"),
                             ("settings.vectors.remove.label", "Remove Downloaded Match Files"),
                             ("settings.vectors.auto.label", "Download With Volumes"),
                             ("settings.vectors.retry.label", "Try Failed Downloads Again")] {
            #expect(NoteViewParityTests.writes(section, key, label), "the app's section has \(label)")
            #expect(!block.contains(label), "the pane has no \(label)")
        }
    }

    @Test func theRefusalsAreTheAppsSentencesInAServersWords() throws {
        let report = try NoteViewParityTests.Sources().app("Semantic/SemanticStorageReport.swift")
        // The app's remedies download a file again, which nothing in an image can be: the server's sentences end before
        // them.
        let provenance = "This file was made for a different version of the app, so this one can’t use it. Download it again."
        #expect(NoteViewParityTests.writes(report, "settings.vectors.refused.provenance.v2", provenance))
        #expect(SemanticStorageWords.otherVersion == provenance.replacingOccurrences(of: " Download it again.", with: ""))
        let malformed = "The file is damaged, so the app doesn’t use it. Download it again."
        #expect(NoteViewParityTests.writes(report, "settings.vectors.refused.malformed", malformed))
        #expect(SemanticStorageWords.damaged == malformed.replacingOccurrences(of: " Download it again.", with: "")
            .replacingOccurrences(of: "the app", with: "the server"))
        // The app discards a file that didn't arrive intact; nothing in the image can be, so the server leaves it unused.
        let intact = "The file didn’t arrive intact, so the app discarded it. Downloading it again usually fixes this."
        #expect(NoteViewParityTests.writes(report, "settings.vectors.error.integrity.v2", intact))
        #expect(SemanticStorageWords.notIntact == intact.replacingOccurrences(of: " Downloading it again usually fixes this.", with: "")
            .replacingOccurrences(of: "the app discarded it", with: "the server doesn’t use it"))
        // What the app never records has no sentence there. A published file that is gone is one the server finds, since
        // it checks every one, and its sentence is the server's own; a volume with no file published is no fault to
        // either, and the parity harness alone prints the server's sentence for one.
        #expect(report.contains("case .noArtifact, .documentNotVectorised, .pending, .shardMissing: return nil"))
        #expect(report.contains("case .notInManifest: return nil"))
        #expect(SemanticShardRefusal.missing.isFault && SemanticShardRefusal.missing.sentence == "The file isn’t in the image.")
        #expect(!SemanticShardRefusal.notPublished.isFault && SemanticShardRefusal.notPublished.sentence == "This volume has no match file.")
        #expect(SemanticShardRefusal.unusable(.pending).sentence == SemanticStorageWords.damaged)
    }

    @Test func theProblemsCaptionSaysWhatTheServerChecked() throws {
        let report = try NoteViewParityTests.Sources().app("Semantic/SemanticStorageReport.swift")
        // The app's caption says its list is partial, and why: it finds a problem only when it downloads or uses a file.
        #expect(NoteViewParityTests.writes(report, "settings.vectors.problems.none.v2",
                                           "The app has no problems on record. It finds one only when it downloads or uses a match file, so a file it hasn’t used yet may still have one."))
        #expect(NoteViewParityTests.writes(report, "settings.vectors.problems.some.one",
                                           "The app has a problem on record for %@ match file. It finds one only when it downloads or uses a file, so others may have one too."))
        #expect(NoteViewParityTests.writes(report, "settings.vectors.problems.some.many",
                                           "The app has problems on record for %@ match files. It finds one only when it downloads or uses a file, so others may have one too."))
        // The server checks every match file first, so its caption says what it found and what it checked, with the
        // app's count of match files, and the browser's says the same.
        let block = try Self.vectorsBlock()
        for (count, checked, words) in [
            (0, 553, "The server found no problems. It checked all 553 match files in its image against the bundled manifest."),
            (1, 1, "The server found a problem with 1 match file. It checked the one match file in its image against the bundled manifest."),
            (2, 1_553, "The server found problems with 2 match files. It checked all 1,553 match files in its image against the bundled manifest."),
            (553, 0, "The server found problems with 553 match files. The image holds none of the match files the bundled manifest names."),
        ] {
            #expect(SemanticStorageWords.problemsCaption(count, checked: checked) == words)
        }
        for line in ["'The server found no problems.'", "'The server found a problem with 1 match file.'",
                     "`The server found problems with ${count.toLocaleString('en-US')} match files.`",
                     "'The image holds none of the match files the bundled manifest names.'",
                     "`It checked ${checked === 1 ? 'the one match file' : `all ${checked.toLocaleString('en-US')} match files`} in its image against the bundled manifest.`",
                     "return `${found} ${scope}`;"] {
            #expect(block.contains(line), "the pane's caption holds \(line)")
        }
        #expect(block.contains(". The file isn’t in the image.`"), "the pane says of a missing file what the server does")
    }
}
