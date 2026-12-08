// Stand-ins for the backups' remote in the tests (PLAN's S36a): a remote that keeps what it is sent in a folder of
// the test's own, and fails while it is told to; and a shell script that answers as rclone does, for RcloneRemote.

import FRUSLightCore
import Foundation
import Synchronization

/// A remote that keeps what it is sent in `folder`, as rclone's copy of a file does, and fails while it is told to.
public final class FolderRemote: BackupRemote {
    public let name: String
    public let folder: URL
    private let state = Mutex(State())

    private struct State {
        var failing: String?
        var sent: [String] = []
    }

    public init(folder: URL, name: String = "test:frus-backups") {
        self.folder = folder
        self.name = name
    }

    /// Fails every request with `reason` from now on, or none with nil.
    public func fail(_ reason: String?) {
        state.withLock { $0.failing = reason }
    }

    /// The name of each backup it took, in the order it took them.
    public var sent: [String] { state.withLock { $0.sent } }

    public func send(_ file: URL) async throws {
        try refuseIfFailing()
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let destination = folder.appendingPathComponent(file.lastPathComponent)
        // As `--immutable`: the same file again is no change, and another of its name is refused.
        if manager.fileExists(atPath: destination.path) {
            guard manager.contentsEqual(atPath: file.path, andPath: destination.path) else {
                throw BackupRemoteError.failed("rclone: \(file.lastPathComponent): Source and destination exist but do not match: immutable file modified")
            }
        } else {
            try manager.copyItem(at: file, to: destination)
        }
        state.withLock { $0.sent.append(file.lastPathComponent) }
    }

    public func backups() async throws -> [RemoteBackup] {
        try refuseIfFailing()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.compactMap { name in
            let bytes = (try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(name).path))?[.size] as? NSNumber
            return RemoteBackup(name: name, bytes: bytes?.int64Value ?? 0)
        }.sorted { $0.isNewer(than: $1) }
    }

    public func fetch(_ name: String, to destination: URL) async throws {
        try refuseIfFailing()
        let source = folder.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: source.path) else { throw BackupRemoteError.missing(name) }
        try FileManager.default.copyItem(at: source, to: destination)
    }

    private func refuseIfFailing() throws {
        if let reason = state.withLock({ $0.failing }) { throw BackupRemoteError.failed(reason) }
    }
}

/// A stand-in for rclone: a shell script that copies and lists files under a folder of the test's, which the remote
/// `standin:` names, as rclone's `copyto` and `lsjson` do, and logs each call's arguments, with the environment
/// of the last call beside them.
public struct StandInRclone: Sendable {
    /// The script, `rclone` in the test's folder.
    public let binary: URL
    /// The folder `standin:` names.
    public let root: URL
    /// Each call's arguments, a line a call; the last call's environment is in `<log>.env`.
    public let log: URL

    /// Writes the stand-in into `directory`.
    public init(in directory: URL) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        binary = directory.appendingPathComponent("rclone")
        root = directory.appendingPathComponent("remote-root", isDirectory: true)
        log = directory.appendingPathComponent("rclone-calls.log")
        try Data(Self.script.utf8).write(to: binary)
        try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binary.path)
    }

    /// The environment that points the stand-in at its folder and its log, beside `others`: `RCLONE_STANDIN_FAIL`
    /// makes every call fail with its words, and `RCLONE_STANDIN_SLEEP` makes it wait that many seconds first.
    public func environment(_ others: [String: String] = [:]) -> [String: String] {
        others.merging(["RCLONE_STANDIN_ROOT": root.path, "RCLONE_STANDIN_LOG": log.path]) { _, ours in ours }
    }

    /// Each call's arguments, in order.
    public func calls() -> [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    /// The environment of the last call, by name.
    public func lastEnvironment() -> [String: String] {
        let text = (try? String(contentsOfFile: log.path + ".env", encoding: .utf8)) ?? ""
        var environment: [String: String] = [:]
        for line in text.split(separator: "\n") {
            guard let equals = line.firstIndex(of: "=") else { continue }
            environment[String(line[..<equals])] = String(line[line.index(after: equals)...])
        }
        return environment
    }

    static let script = #"""
    #!/bin/sh
    # A stand-in for rclone in the tests (PLAN's S36a): copyto and lsjson over the folder RCLONE_STANDIN_ROOT, which
    # the remote standin: names.
    printf '%s\n' "$*" >> "$RCLONE_STANDIN_LOG"
    env > "$RCLONE_STANDIN_LOG.env"
    # exec, so that a stop's SIGTERM reaches the process that waits, as it reaches rclone.
    [ -n "$RCLONE_STANDIN_SLEEP" ] && exec sleep "$RCLONE_STANDIN_SLEEP"
    fail() { printf '{"time":"2026-12-08T03:00:00Z","level":"error","msg":"%s","source":"stand-in"}\n' "$1" >&2; exit "${2:-1}"; }
    [ -n "$RCLONE_STANDIN_FAIL" ] && fail "$RCLONE_STANDIN_FAIL"
    where() { case "$1" in standin:*) printf '%s/%s' "$RCLONE_STANDIN_ROOT" "${1#standin:}" ;; *) printf '%s' "$1" ;; esac; }
    command=$1; shift
    first=; second=; stat=; immutable=
    for argument in "$@"; do
      case "$argument" in
        --stat) stat=1 ;;
        --immutable) immutable=1 ;;
        --*) ;;
        *) if [ -z "$first" ]; then first=$argument; else second=$argument; fi ;;
      esac
    done
    size() { wc -c < "$1" | tr -d ' '; }
    case "$command" in
      copyto)
        source=$(where "$first"); destination=$(where "$second")
        # rclone takes a name the remote does not hold for a folder, and copies nothing from it.
        [ -f "$source" ] || exit 0
        if [ -e "$destination" ]; then
          cmp -s "$source" "$destination" && exit 0
          [ -n "$immutable" ] && fail "$(basename "$destination"): Source and destination exist but do not match: immutable file modified"
        fi
        mkdir -p "$(dirname "$destination")" && cp "$source" "$destination.partial" && mv "$destination.partial" "$destination" ;;
      lsjson)
        path=$(where "$first"); path=${path%/}
        if [ -n "$stat" ]; then
          [ -f "$path" ] || fail "object not found" 3
          printf '{"Path":"%s","Name":"%s","Size":%s,"IsDir":false}\n' "$(basename "$path")" "$(basename "$path")" "$(size "$path")"
          exit 0
        fi
        [ -d "$path" ] || fail "directory not found" 3
        separator=
        printf '['
        for file in "$path"/*; do
          [ -f "$file" ] || continue
          printf '%s{"Path":"%s","Name":"%s","Size":%s,"IsDir":false}' "$separator" "$(basename "$file")" "$(basename "$file")" "$(size "$file")"
          separator=,
        done
        printf ']\n' ;;
      *) fail "the stand-in has no $command" 2 ;;
    esac
    """#
}
