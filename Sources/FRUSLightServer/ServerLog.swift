// The server's own log handler (PLAN's S38h). Without one, swift-log's default, `StreamLogHandler`, wrote every line with
// the code module that logged it in brackets, such as `[FRUSLightAPI]`: the code's name, which S38e's rename left as it
// was, and which tells an operator nothing. This handler writes each line as the default did, to standard error, with the
// time in the container's zone, the level, the logger's label (`frus-teams`, or `frus-teams.postgresql` for the user
// store's connections) and the metadata, and leaves the module out:
//
//     2026-12-20T10:15:02-0500 info frus-teams: frus-teams 0.1.0-dev: import mode, data in /data, …
//
// The label says whose line it is, and the words what it is about, so a line carries no tag of its own in the module's
// place. The executable sets the handler up first of all: a logger keeps the handler it was made with.

import Foundation
import Logging
import Synchronization
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

enum ServerLog {
    /// Gives every logger the process makes the server's handler. Once, before anything logs: swift-log takes one bootstrap.
    static func bootstrap() {
        LoggingSystem.bootstrap { label in ServerLogHandler(label: label, metadataProvider: LoggingSystem.metadataProvider) }
    }
}

/// A line of the server's log for each event at the logger's level or above: `StreamLogHandler`'s line but for the module.
struct ServerLogHandler: LogHandler {
    var logLevel: Logger.Level = .info
    var metadataProvider: Logger.MetadataProvider?
    var metadata: Logger.Metadata = [:] {
        didSet { shownMetadata = Self.shown(metadata) }
    }
    /// The handler's own metadata, as a line shows it.
    private var shownMetadata: String?
    let label: String
    /// Where each line goes: standard error, or a test's list.
    private let output: @Sendable (String) -> Void

    init(label: String, metadataProvider: Logger.MetadataProvider?,
         output: @escaping @Sendable (String) -> Void = StandardError.write) {
        self.label = label
        self.metadataProvider = metadataProvider
        self.output = output
    }

    subscript(metadataKey key: String) -> Logger.Metadata.Value? {
        get { metadata[key] }
        set { metadata[key] = newValue }
    }

    func log(event: LogEvent) {
        output(line(event, at: time(nil)))
    }

    /// `event`'s line at `time`: the time, the level, the label, the metadata and the words.
    func line(_ event: LogEvent, at time: time_t) -> String {
        "\(Self.timestamp(time)) \(event.level)\(label.isEmpty ? "" : " ")\(label):\(shown(event).map { " \($0)" } ?? "") \(event.message)\n"
    }

    /// The metadata `event` is shown with, as the default merges it: the handler's own, the provider's over it, the event's
    /// over those, and an error's message and type, sorted by key.
    private func shown(_ event: LogEvent) -> String? {
        let provided = metadataProvider?.get() ?? [:]
        guard !provided.isEmpty || !(event.metadata ?? [:]).isEmpty || event.error != nil else { return shownMetadata }
        var merged = metadata
        merged.merge(provided) { _, provided in provided }
        if let explicit = event.metadata { merged.merge(explicit) { _, explicit in explicit } }
        if let error = event.error {
            merged["error.message"] = "\(error)"
            // The type by its own name: the default's gives the module that declares it too, the code's name again.
            merged["error.type"] = "\(type(of: error))"
        }
        return Self.shown(merged)
    }

    private static func shown(_ metadata: Logger.Metadata) -> String? {
        metadata.isEmpty ? nil : metadata.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
    }

    /// `time` as the default gives it: the local time to the second, in the zone `TZ` names, with its offset.
    static func timestamp(_ time: time_t) -> String {
        var time = time
        var local = tm()
        guard localtime_r(&time, &local) != nil else { return "<unknown>" }
        var buffer = [CChar](repeating: 0, count: 64)
        guard strftime(&buffer, buffer.count, "%Y-%m-%dT%H:%M:%S%z", &local) > 0 else { return "<unknown>" }
        return buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
    }
}

/// Standard error, a line at a time: each written whole, one writer at a time, as the default's lock on the stream has it. A
/// line that can't be written is lost, as the default loses it, and never stops the server.
enum StandardError {
    private static let lock = Mutex(())

    static func write(_ line: String) {
        let bytes = Data(line.utf8)
        lock.withLock { _ in try? FileHandle.standardError.write(contentsOf: bytes) }
    }
}
