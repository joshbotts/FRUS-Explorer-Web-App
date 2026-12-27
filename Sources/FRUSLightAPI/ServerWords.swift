// What the server says in its own words where the app's would send a reader to their device (PLAN's S38a). The app's own
// words stay the server's (`appWords`); `ServerWordsParityTests` holds each sentence here beside the app's it stands for,
// so that a change to the app's is read.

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
