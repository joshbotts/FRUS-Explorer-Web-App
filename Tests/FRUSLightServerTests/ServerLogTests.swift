// The server's own log handler (PLAN's S38h): each line is the time, the level, the label, the metadata and the words, as
// swift-log's default handler writes them, and no line names the code module that logged it, which the default named on
// every line. The executable's own setup of it is held by the Compose smoke test, over the image's log.

import Foundation
import Logging
import Synchronization
import Testing

@testable import FRUSLightServer

@Suite struct ServerLogTests {
    /// The lines a handler writes, kept in order.
    final class Lines: TextOutputStream, Sendable {
        private let lines = Mutex<[String]>([])
        var all: [String] { lines.withLock { $0 } }
        func write(_ string: String) { lines.withLock { $0.append(string) } }
    }

    /// A refusal of the tests' own, whose type the default names with its module.
    struct Refusal: Error, CustomStringConvertible {
        var description: String { "the key file is missing" }
    }

    /// What the server logs, through `logger`: its first line, a line from the API's code and one from the store's, each as
    /// the module that logs it gives its source, a line with metadata and an error, and one below the level.
    static func logLines(_ logger: Logger) {
        logger.info("frus-teams 0.1.0-dev: import mode, data in /data, 553 volumes in the manifest from /usr/share/frus-teams")
        logger.info("Serving the browser app from /usr/share/frus-teams/web", source: "FRUSLightAPI")
        logger.warning("app.db holds no research yet, so no backup was taken", metadata: ["store": "app.db", "attempt": .stringConvertible(2)],
                       source: "FRUSLightCore")
        logger.error("A send to the remote failed", error: Refusal(), metadata: ["remote": "offsite:frus-backups"], source: "FRUSLightCore")
        logger.debug("Below the level, and not written", source: "FRUSLightAPI")
    }

    /// Each line is the default's but for the module: the same time, level, label, metadata and words, with no module in
    /// brackets and no error's module, so that none names a FRUSLight module, as every line of the default's here does.
    @Test func aLineIsTheDefaultsWithoutTheModule() throws {
        let (ours, theirs) = (Lines(), Lines())
        Self.logLines(Logger(label: "frus-teams") { ServerLogHandler(label: $0, metadataProvider: nil, output: ours.write) })
        Self.logLines(Logger(label: "frus-teams") { StreamLogHandler(label: $0, stream: theirs, metadataProvider: nil) })
        #expect(ours.all.count == 4 && theirs.all.count == 4, "the debug line is below the level, in both")
        #expect(theirs.all.allSatisfy { $0.contains("FRUSLight") }, "the default names the module on every line: \(theirs.all)")
        #expect(!ours.all.contains { $0.contains("FRUSLight") }, "\(ours.all)")

        let form = #/^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{4}) (.*)\n$/#
        let modules = ["[FRUSLightServerTests] ", "[FRUSLightAPI] ", "[FRUSLightCore] ", "[FRUSLightCore] "]
        for (index, (line, theirLine)) in zip(ours.all, theirs.all).enumerated() {
            let mine = try #require(line.wholeMatch(of: form), "\(line)")
            let default_ = try #require(theirLine.wholeMatch(of: form), "\(theirLine)")
            // The default's line less its module, and its error's type less the module that declares it.
            let expected = String(default_.output.2).replacingOccurrences(of: modules[index], with: "")
                .replacingOccurrences(of: "error.type=FRUSLightServerTests.ServerLogTests.Refusal", with: "error.type=Refusal")
            #expect(String(mine.output.2) == expected, "\(line)")
            // A second may have passed between the two.
            let (a, b) = (Self.seconds(mine.output.1), Self.seconds(default_.output.1))
            #expect(a != nil && b != nil && b! - a! >= 0 && b! - a! <= 2, "\(mine.output.1) and \(default_.output.1)")
        }
        #expect(ours.all.map { String($0.drop { $0 != " " }) } == [
            " info frus-teams: frus-teams 0.1.0-dev: import mode, data in /data, 553 volumes in the manifest from /usr/share/frus-teams\n",
            " info frus-teams: Serving the browser app from /usr/share/frus-teams/web\n",
            " warning frus-teams: attempt=2 store=app.db app.db holds no research yet, so no backup was taken\n",
            " error frus-teams: error.message=the key file is missing error.type=Refusal remote=offsite:frus-backups A send to the remote failed\n",
        ])
    }

    /// The handler's own metadata, set on a logger, comes first among a line's, under the event's; and the label is the
    /// logger's, as the user store's connections give theirs.
    @Test func theHandlersOwnMetadataAndTheLabel() {
        let lines = Lines()
        var logger = Logger(label: "frus-teams.postgresql") { ServerLogHandler(label: $0, metadataProvider: nil, output: lines.write) }
        logger[metadataKey: "connection"] = "1"
        logger.notice("Connected to the user store")
        logger.notice("Reconnected", metadata: ["connection": "2"])
        logger.logLevel = .debug
        logger.debug("Now at the debug level")
        #expect(lines.all.map { String($0.drop { $0 != " " }) } == [
            " notice frus-teams.postgresql: connection=1 Connected to the user store\n",
            " notice frus-teams.postgresql: connection=2 Reconnected\n",
            " debug frus-teams.postgresql: connection=1 Now at the debug level\n",
        ])
    }

    /// A metadata provider's, as the default merges it: over the handler's own, and under the event's.
    @Test func theProvidersMetadataIsMergedAsTheDefaultMergesIt() {
        let (ours, theirs) = (Lines(), Lines())
        let provider = Logger.MetadataProvider { ["connection": "0", "request": "7"] }
        func logLines(_ factory: (String) -> any LogHandler) {
            var logger = Logger(label: "frus-teams.postgresql", factory: factory)
            logger[metadataKey: "connection"] = "1"
            logger[metadataKey: "store"] = "app.db"
            logger.notice("Connected to the user store")
            logger.notice("Reconnected", metadata: ["connection": "2"])
        }
        logLines { ServerLogHandler(label: $0, metadataProvider: provider, output: ours.write) }
        logLines { StreamLogHandler(label: $0, stream: theirs, metadataProvider: provider) }
        let lines = ours.all.map { String($0.drop { $0 != " " }) }
        #expect(lines == theirs.all.map { $0.drop { $0 != " " }.replacingOccurrences(of: " [FRUSLightServerTests]", with: "") })
        #expect(lines == [
            " notice frus-teams.postgresql: connection=0 request=7 store=app.db Connected to the user store\n",
            " notice frus-teams.postgresql: connection=2 request=7 store=app.db Reconnected\n",
        ])
    }

    /// The time as the default writes it: the local time to the second, with the zone's offset.
    @Test func theTimeIsTheDefaults() throws {
        let line = ServerLogHandler(label: "frus-teams", metadataProvider: nil, output: { _ in })
            .line(LogEvent(level: .info, message: "Ready", metadata: nil, source: "FRUSLightAPI", file: #fileID, function: #function, line: #line),
                  at: 1_797_984_000)
        let stamp = try #require(line.wholeMatch(of: #/(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})([+-])(\d{2})(\d{2}) info frus-teams: Ready\n/#), "\(line)")
        var time = time_t(1_797_984_000)
        var local = tm()
        _ = localtime_r(&time, &local)
        let offset = Int(stamp.output.3)! * 3_600 + Int(stamp.output.4)! * 60
        #expect((stamp.output.2 == "-" ? -offset : offset) == Int(local.tm_gmtoff), "\(line)")
        #expect(ServerLogHandler.timestamp(1_797_984_000) == String(stamp.output.1) + stamp.output.2 + stamp.output.3 + stamp.output.4)
    }

    /// The seconds of a stamp as the handler writes it, its offset left out, for comparing two near each other.
    static func seconds(_ stamp: Substring) -> Int? {
        let digits = stamp.prefix(19).split { !$0.isNumber }.compactMap { Int32($0) }
        guard digits.count == 6 else { return nil }
        var fields = tm()
        (fields.tm_year, fields.tm_mon, fields.tm_mday) = (digits[0] - 1_900, digits[1] - 1, digits[2])
        (fields.tm_hour, fields.tm_min, fields.tm_sec) = (digits[3], digits[4], digits[5])
        return Int(timegm(&fields))
    }
}
