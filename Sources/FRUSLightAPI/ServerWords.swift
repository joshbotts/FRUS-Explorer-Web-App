// What the server says in its own words where the app's would send a reader to their device, and the marks it sets
// around a name the reader gave, as the app sets them (PLAN's S38a). The app's own words stay the server's (`appWords`);
// `ServerWordsParityTests` holds each sentence here beside the app's it stands for, so that a change to the app's is read.

import Foundation

/// What a page says when the server couldn't read a bundled file of its data.
///
/// The app's sentence goes on, "Quit the app and open it again. If this page still doesn't load, check for an update to
/// the app." A reader can do neither to a server, and asking again changes nothing, since a file is read once and what it
/// gave is kept (`DecodedFile`). So this says who can help.
///
/// - Parameters:
///   - data: What was not read, in the app's words: "its data on volumes".
///   - consequence: What the page then can't do, where the app says it: "Collocates has nothing to compare your results with".
/// - Returns: The sentences.
func serverCouldNotRead(_ data: String, so consequence: String? = nil) -> String {
    let unread = "This server couldn’t read \(data)" + (consequence.map { ", so \($0)" } ?? "") + "."
    return unread + " Ask the person who runs it to restart or update it."
}

/// A sentence with a period or a comma that follows a name's closing quotation mark set inside it, as the app sets them:
/// the kit's `SemanticMapPlateScope.insideQuotes(_:)`, which the kit keeps to itself, mirrored and held to it by
/// `ServerWordsParityTests`. After a name that ends in a question mark or an exclamation point neither is added, and after
/// one that ends in a period no second period.
func insideQuotes(_ sentence: String) -> String {
    guard let close = sentence.range(of: "”", options: .backwards), close.upperBound < sentence.endIndex else { return sentence }
    let mark = sentence[close.upperBound]
    guard mark == "." || mark == "," else { return sentence }
    let name = String(sentence[..<close.lowerBound])
    let rest = String(sentence[sentence.index(after: close.upperBound)...])
    switch name.last {
    case "?", "!":
        return name + "”" + rest
    case "." where mark == ".":
        return name + "”" + rest
    default:
        return name + String(mark) + "”" + rest
    }
}
