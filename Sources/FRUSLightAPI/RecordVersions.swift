// Stale changes refused (PLAN's S38d), the API's half. A change names the version of the record it was made from in
// `X-FRUS-Record-Version`, the number its answer gave (`RecordStamp.number`). The store refuses one the record has
// moved past, and the answer is 409 `RECORD_CHANGED`, with the record as it is now: who changed it last and when, so
// that the page can keep what was written and show what is there now. A change that names no version is made whatever
// the record's version, as every change was before. Each answer that gives a record carries its version beside it,
// with who made it and who changed it last.

import FRUSLightCore
import Foundation
import Hummingbird

enum RecordVersions {
    /// The header a change names the version it was made from in.
    static let header = HTTPFields.Element.Name("X-FRUS-Record-Version")!

    /// The version `request` names, or nil for none; 400 `INVALID_HEADER` for one that is no whole number from 0.
    static func read(_ request: Request) throws -> Int? {
        guard let value = request.headers[header] else { return nil }
        guard let number = Int(value.trimmingCharacters(in: .whitespaces)), number >= 0 else {
            throw APIProblem(.badRequest, code: "INVALID_HEADER",
                             detail: "X-FRUS-Record-Version: the version of the record the change was made from, a whole number from 0.")
        }
        return number
    }

    /// The refusal of a stale change: who changed the record last and when, in a sentence, with the record as it is.
    static func problem(_ changed: RecordChanged) -> APIProblem {
        let noun = changed.kind.noun
        let who = changed.current.changedBy?.name ?? "Someone"
        let when = changed.current.changedAt.map { " on \(sentenceDate.string(from: $0)) UTC" } ?? ""
        var problem = APIProblem(.conflict, code: "RECORD_CHANGED",
                                 detail: "\(who) changed this \(noun)\(when), after the version your change was made from, so it wasn't made.")
        problem.record = ChangedRecord(kind: changed.kind.rawValue, id: changed.id, version: RecordStamp(changed.current))
        return problem
    }

    /// "December 20, 2026, at 15:04", in UTC.
    private static let sentenceDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "MMMM d, yyyy, 'at' HH:mm"
        return formatter
    }()
}

/// A record's version in an answer, beside the record (S38d): the number a change names, and who made the record and
/// changed it last, with when, each as the store keeps dates. A record made before versions were kept is at 0, made
/// by no one known.
public struct RecordStamp: Codable, Equatable, Sendable {
    /// What a change made from this record names in `X-FRUS-Record-Version`.
    public var number: Int
    public var madeBy: RecordAuthor?
    public var madeAt: String?
    public var changedBy: RecordAuthor?
    public var changedAt: String?

    public init(_ version: RecordVersion) {
        number = version.number
        madeBy = version.madeBy
        madeAt = version.madeAt.map(UserStoreDate.text)
        changedBy = version.changedBy
        changedAt = version.changedAt.map(UserStoreDate.text)
    }

    /// Each field, one not known as null.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(number, forKey: .number)
        try container.encode(madeBy, forKey: .madeBy)
        try container.encode(madeAt, forKey: .madeAt)
        try container.encode(changedBy, forKey: .changedBy)
        try container.encode(changedAt, forKey: .changedAt)
    }
}

/// The record a stale change was refused for, as it is now: the 409's `record`.
public struct ChangedRecord: Codable, Equatable, Sendable {
    /// `RecordKind`'s raw value, such as `note` or `collection`.
    public var kind: String
    public var id: String
    public var version: RecordStamp
}

extension SpaceAccess {
    /// A change this person asks with `request` at `time`, made from the version the request names, if it names one.
    func edit(_ request: Request, at time: Date) throws -> RecordEdit {
        RecordEdit(by: person.id, at: time, read: try RecordVersions.read(request))
    }

    /// A record this person makes at `time`.
    func making(at time: Date) -> RecordEdit {
        RecordEdit(by: person.id, at: time)
    }
}
