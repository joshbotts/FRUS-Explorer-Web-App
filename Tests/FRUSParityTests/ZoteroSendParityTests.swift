// The sends to Zotero that stop and finish (PLAN's S35b), held to the app's source since FRUS-Explorer#2056 (#1923): the
// server's mirror of the app's `StoppedZoteroSend`, its two rules for the export history and its store's rules; each
// send's progress given back to the kit and kept as it goes, dropped when the send finishes and kept with its
// sentence when it stops; Disconnect's dropping every one; and the browser's words for a stopped send, each where
// the app writes it, under its key, and in copy.ts's zotero block. The server's sends themselves are
// ZoteroSendTests', over the kit's stand-in of Zotero.

import FRUSParity
import Foundation
import Testing

@Suite struct ZoteroSendParityTests {
    static let store = "Zotero/ZoteroSendProgressStore.swift"
    static let sheet = "Collections/CollectionExportSheet.swift"
    static let popover = "App/SupportingViews.swift"

    /// The record and its rules: the app's, and the server's mirror of them in `UserZoteroSends.swift`.
    @Test func theStoppedSendsRulesAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let app = try sources.app(Self.store)
        let server = try ProjectHistoryParityTests.server("Sources/FRUSLightCore/UserZoteroSends.swift")
        // The record's three fields.
        NoteViewParityTests.expect(app, holds: [
            "var progress: ZoteroSendProgress", "var reason: String?", "var recordedItemCount: Int",
        ], file: "ZoteroSendProgressStore.swift")
        NoteViewParityTests.expect(server, holds: [
            "public var progress: ZoteroSendProgress", "public var reason: String?", "public var recordedItemCount: Int",
        ], file: "UserZoteroSends.swift")
        // `afterStop`: the documents the history has yet to count, and the record that counts them; the server's with
        // the stop's sentence in its words, which the app's takes from the error.
        NoteViewParityTests.expect(app, holds: [
            "let written = stopped.progress.writtenItemCount",
            "let record = StoppedZoteroSend(progress: stopped.progress, reason: stopped.errorDescription, recordedItemCount: written)",
            "return (max(0, written - (earlier?.recordedItemCount ?? 0)), record)",
        ], file: "ZoteroSendProgressStore.swift")
        NoteViewParityTests.expect(server, holds: [
            "let written = stopped.progress.writtenItemCount",
            "let record = StoppedZoteroSend(progress: stopped.progress, reason: reason, recordedItemCount: written)",
            "return (max(0, written - (earlier?.recordedItemCount ?? 0)), record)",
        ], file: "UserZoteroSends.swift")
        // `historyCount(finishing:with:)`: what a finish adds, with what the stopped send wrote that no row counts.
        NoteViewParityTests.expect(app, holds: [
            "let unrecorded = (earlier?.progress.writtenItemCount ?? 0) - (earlier?.recordedItemCount ?? 0)",
            "return max(0, unrecorded) + result.addedItems",
        ], file: "ZoteroSendProgressStore.swift")
        NoteViewParityTests.expect(server, holds: [
            "let unrecorded = (earlier?.progress.writtenItemCount ?? 0) - (earlier?.recordedItemCount ?? 0)",
            "return max(0, unrecorded) + addedItems",
        ], file: "UserZoteroSends.swift")
        // The store's rules: a record read only while it can be finished, and dropped when it cannot; one that holds
        // nothing to finish dropped rather than kept; one for each subject and account; every one dropped at once.
        NoteViewParityTests.expect(app, holds: [
            "record.progress.canFinish(for: userID, at: now) else { try? FileManager.default.removeItem(at: url) return nil }",
            "guard !record.progress.isEmpty else { try? FileManager.default.removeItem(at: url) return }",
            #"directory.appendingPathComponent("\(subject.fileStem)-\(userID).json")"#,
            "static func removeAll(in directory: URL = defaultDirectory) {",
        ], file: "ZoteroSendProgressStore.swift")
        NoteViewParityTests.expect(server, holds: [
            "if let record = Self.stoppedSend(row), record.progress.canFinish(for: Int(account), at: now) { return record }",
            "guard !record.progress.isEmpty else { try removeZoteroSend(of: subject, in: space, to: record.progress.userID, for: user) return false }",
            #"_ = try db.query("DELETE FROM zotero_sends WHERE user_id = ?", [.text(user)])"#,
        ], file: "UserZoteroSends.swift")
        let migrations = try ProjectHistoryParityTests.server("Sources/FRUSLightCore/UserStoreMigrations.swift")
        NoteViewParityTests.expect(migrations, holds: ["PRIMARY KEY (user_id, space_id, subject, zotero_user_id)"], file: "UserStoreMigrations.swift")
        // Disconnect drops every stopped send: the app's, and the server's when the Zotero key is removed.
        NoteViewParityTests.expect(try sources.app("Zotero/ZoteroAccountStore.swift"), holds: [
            "func disconnect(sendsIn sends: URL = ZoteroSendProgressStore.defaultDirectory) throws { try deleteKey()",
            "defaults.removeObject(forKey: usernameKey) ZoteroSendProgressStore.removeAll(in: sends) }",
        ], file: "ZoteroAccountStore.swift")
        NoteViewParityTests.expect(try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/Secrets.swift"), holds: [
            "if name == .zotero, case .user(let id) = owner { try store.removeZoteroSends(of: id) }",
        ], file: "Secrets.swift")
    }

    /// The sends: each reads its subject's stopped send, gives the kit its progress, keeps the progress the kit hands
    /// it as it goes, drops it when the send finishes and keeps it with its sentence when it stops; a document's
    /// counting nothing in the history.
    @Test func theSendsKeepAndFinishAsTheAppsDo() throws {
        let sources = NoteViewParityTests.Sources()
        let sheet = try sources.app(Self.sheet)
        NoteViewParityTests.expect(sheet, holds: [
            "let earlier = ZoteroSendProgressStore.load(subject, userID: userID)",
            "let recorded = earlier?.recordedItemCount ?? 0",
            "resuming: earlier?.progress,",
            "ZoteroSendProgressStore.save( StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: recorded), for: subject)",
            "ZoteroSendProgressStore.remove(subject, userID: userID)",
            "ZoteroSendProgressStore.save(record, for: subject)",
            // No RIS file after a stop: it would put the documents already sent in Zotero twice.
            "exportError = stopped.errorDescription // No RIS file is offered here: importing it would put the documents already sent in Zotero twice. zoteroFileRecoveryOffered = false",
        ], file: "CollectionExportSheet.swift")
        let popover = try sources.app(Self.popover)
        NoteViewParityTests.expect(popover, holds: [
            "let earlier = ZoteroSendProgressStore.load(subject, userID: userID)",
            "items: [zoteroItem(vol: vol)], collectionName: nil,",
            "resuming: earlier?.progress,",
            "StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: 0), for: subject)",
            "let record = StoppedZoteroSend(progress: stopped.progress, reason: stopped.errorDescription, recordedItemCount: 0)",
            "zoteroError = [stopped.errorDescription, record.documentStopSentence] .compactMap { $0 }.joined(separator: \" \")",
        ], file: "SupportingViews.swift")
        let server = try ProjectHistoryParityTests.server("Sources/FRUSLightAPI/ZoteroSend.swift")
        NoteViewParityTests.expect(server, holds: [
            "return try store.stoppedZoteroSend(of: work.subject, in: space, to: account.userID, for: person.id, at: now)",
            "let recorded = work.collection == nil ? 0 : earlier?.recordedItemCount ?? 0",
            "resuming: earlier?.progress,",
            "try? store.keepZoteroSend(StoppedZoteroSend(progress: progress, reason: nil, recordedItemCount: recorded),",
            "try? await Blocking.run { try store.removeZoteroSend(of: subject, in: space, to: account.userID, for: person.id) }",
            "record = StoppedZoteroSend(progress: stopped.progress, reason: reason, recordedItemCount: 0)",
            "try? await Blocking.run { try store.keepZoteroSend(record, of: subject, in: space, keyUpdatedAt: keyUpdatedAt, for: person.id) }",
        ], file: "ZoteroSend.swift")
        // The browser's: the file offered after a send that failed before Zotero took any of it, never after a stop; and
        // a document's alert, a stop's error and then its sentence.
        let row = try sources.web("cite/ZoteroSend.tsx")
        NoteViewParityTests.expect(row, holds: [
            "const recoverable = !!recovery && (failure ? failure.recoverable : failed?.job?.state === 'failed' && !failed.stopped);",
            "[failed.failure?.detail ?? failed.job?.error, failed.stopped && stopSentence ? stopSentence(failed.stopped) : null]",
            "stopSentence={documentStopSentence}",
        ], file: "ZoteroSend.tsx")
    }

    /// The app's words for a stopped send and a finish, each where the app writes it, under its key, and in copy.ts's
    /// zotero block: the words alone as they are, and a format as a function that writes what the format writes.
    @Test func theAppsWordsAreTheWebs() throws {
        let sources = NoteViewParityTests.Sources()
        let block = try NoteViewParityTests.block("zotero", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let words: [(file: String, key: String, value: String, web: String)] = [
            (Self.sheet, "export.zotero.finish", "Finish Sending to Zotero Library", "finish: 'Finish Sending to Zotero Library',"),
            (Self.popover, "document.share.finishZoteroLibrary.mac", "Finish Sending to Zotero Library",
             "finish: 'Finish Sending to Zotero Library',"),
            (Self.sheet, "export.zotero.finish.caption",
             "Finish Sending sends the rest into the same Zotero collection, and nothing twice.",
             "finishCaption: 'Finish Sending sends the rest into the same Zotero collection, and nothing twice.',"),
            (Self.store, "document.share.zotero.stopped.notes",
             "The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.",
             "stoppedAtNotes: 'The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',"),
            (Self.store, "document.share.zotero.stopped.item",
             "The document may not have reached your Zotero library. Finish Sending checks, and adds what did not arrive, nothing twice.",
             "stoppedAtDocument: 'The document may not have reached your Zotero library. Finish Sending checks, and adds what did not arrive, nothing twice.',"),
            (Self.sheet, "export.zotero.stopped.none %@", "A send on %@ stopped before Zotero confirmed any of its documents.",
             "stoppedNone: (when: string) => `A send on ${when} stopped before Zotero confirmed any of its documents.`,"),
            (Self.sheet, "export.zotero.stopped.one", "%1$@ document reached Zotero on %2$@, before the send stopped.",
             "stoppedOne: (count: string, when: string) => `${count} document reached Zotero on ${when}, before the send stopped.`,"),
            (Self.sheet, "export.zotero.stopped.many", "%1$@ documents reached Zotero on %2$@, before the send stopped.",
             "stoppedMany: (count: string, when: string) => `${count} documents reached Zotero on ${when}, before the send stopped.`,"),
            (Self.store, "document.share.zotero.result.notes.one", "Added %@ note to Zotero.",
             "notesOne: (count: string) => `Added ${count} note to Zotero.`,"),
            (Self.store, "document.share.zotero.result.notes.many", "Added %@ notes to Zotero.",
             "notesMany: (count: string) => `Added ${count} notes to Zotero.`,"),
            (Self.sheet, "export.zotero.result.leftInLibrary.one",
             "%@ document removed from this collection since the send stopped stays in your Zotero library.",
             "leftInLibraryOne: (count: string) => `${count} document removed from this collection since the send stopped stays in your Zotero library.`,"),
            (Self.sheet, "export.zotero.result.leftInLibrary.many",
             "%@ documents removed from this collection since the send stopped stay in your Zotero library.",
             "leftInLibraryMany: (count: string) => `${count} documents removed from this collection since the send stopped stay in your Zotero library.`,"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(try sources.app(word.file), word.key, word.value), "\(word.file) writes \(word.key)")
            #expect(block.contains(NoteViewParityTests.flattened(word.web)), "copy.zotero holds \(word.web)")
        }
        // The caption's order, which zoteroRules.ts follows: how far the send got and when, why it stopped where that is
        // known, then what Finish Sending does; the date abbreviated with its time shortened.
        NoteViewParityTests.expect(try sources.app(Self.sheet), holds: [
            "let when = progress.updatedAt.formatted(date: .abbreviated, time: .shortened)",
            "if progress.writtenItemCount == 0 {",
            "if let reason = stopped.reason, !reason.isEmpty { sentences.append(reason) }",
            #"return sentences.joined(separator: " ")"#,
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try sources.web("cite/zoteroRules.ts"), holds: [
            "const sentences = [ stopped.writtenItemCount === 0",
            "if (stopped.reason) sentences.push(stopped.reason);",
            "sentences.push(words.finishCaption); return sentences.join(' ');",
        ], file: "zoteroRules.ts")
        // A document's stop: at its notes once the document is in Zotero, else at the document.
        NoteViewParityTests.expect(try sources.app(Self.store), holds: [
            "if progress.writtenItemCount > 0 { return String(localized: \"document.share.zotero.stopped.notes\",",
        ], file: "ZoteroSendProgressStore.swift")
        NoteViewParityTests.expect(try sources.web("cite/zoteroRules.ts"), holds: [
            "return stopped.writtenItemCount > 0 ? words.stoppedAtNotes : words.stoppedAtDocument;",
        ], file: "zoteroRules.ts")
    }
}
