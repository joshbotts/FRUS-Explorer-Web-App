// The live preview's links (PLAN's S33g): the one script the server adds to the kit's page, at the end of its head,
// which the preview's policy runs alone; the HTML export and a problem's page hold none; and the page's links the script
// follows, a contents row and a cross-reference into the collection, each an anchor on the page, and a cross-reference
// outside it, the cited document's page on history.state.gov. That the rest of the page is the kit's to the byte, the
// script taken out, and that the script mirrors the app's navigation policy, are CollectionExportParityTests'; what it
// does in a browser is web/e2e/collection-preview-links.spec.ts'.

import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionPreviewLinksTests {
    /// The served preview holds the script once, as the last thing in its head, before any link, with these bytes, under
    /// a policy that runs it alone; the export of the same page and a problem's page hold no script; and the page's links
    /// are the kit's addresses for the collection: a place on the page where it holds the cited document, and the
    /// document's page on history.state.gov where it does not (L68, L112).
    @Test func thePreviewAddsTheLinksScriptAtTheEndOfItsHead() async throws {
        let fixture = try await UserDataFixture(volumes: [CollectionTests.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            // Khrushchev's letter of November 10, 1961, d24, cites his letter of November 9, d23, which the collection holds,
            // and the President's of October 16, d22, which it does not.
            let letters = try await CollectionTests.made(owner, "Letters on Berlin")
            let path = "\(CollectionTests.base)/\(letters.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d23", "d24", "d25"]))

            let preview = try await owner.get("\(path)/preview")
            #expect(preview.status == .ok && preview.headers[.contentSecurityPolicy] == CollectionExportRoutes.previewPolicy)
            let page = String(buffer: preview.body)
            let head = try #require(page.components(separatedBy: "</head>").first)
            #expect(head.hasSuffix("\n\(CollectionPreviewLinks.element)") && page.hasPrefix("<!DOCTYPE html>"), "the script, the last thing in the head")
            #expect(Self.count("<script", in: page) == 1 && Self.count("<a ", in: head) == 0, "the page's one script, before any link")
            #expect(CollectionPreviewLinks.element.hasPrefix("<script>\n// FRUS Explorer for Teams: the preview's links")
                && CollectionPreviewLinks.element.hasSuffix("})();\n</script>\n"))
            let scripts = CollectionExportRoutes.previewPolicy.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { $0.hasPrefix("script-src") }
            #expect(scripts == ["script-src \(CollectionPreviewLinks.policySource)"])
            #expect(CollectionPreviewLinks.policySource.hasPrefix("'sha256-") && CollectionPreviewLinks.policySource.count == 53,
                    "a SHA-256's 44 characters of base64 in quotes")

            // The links the script follows: a contents row and a reference to a document the collection holds, each an anchor
            // on the page, and a reference to one it does not hold, the document's page on history.state.gov.
            #expect(page.contains("<li class=\"toc-document\"><a href=\"#doc-frus1961-63v06-d24\">"))
            #expect(page.contains("<a class=\"cross-ref\" href=\"#doc-frus1961-63v06-d23\">Document 23</a>"))
            #expect(page.contains("<a class=\"cross-ref\" href=\"https://history.state.gov/historicaldocuments/frus1961-63v06/d22\">Document 22</a>"))
            #expect(page.contains("id=\"doc-frus1961-63v06-d23\"") && page.contains("id=\"doc-frus1961-63v06-d24\""))

            // The HTML export writes the kit's page alone, and a problem's page runs nothing.
            let exported = String(buffer: try await CollectionExportTests.export(owner, letters.id, "html").body)
            #expect(exported.hasPrefix("<!DOCTYPE html>") && Self.count("<script", in: exported) == 0)
            let refused = try await owner.get("\(path)/preview?zoom=2")
            #expect(refused.status == .badRequest && Self.count("<script", in: String(buffer: refused.body)) == 0)
        }
    }

    /// The script goes before the page's `</head>`, the first, and at the end of a page without one.
    @Test func theScriptGoesAtTheEndOfThePagesHead() {
        let script = CollectionPreviewLinks.element
        #expect(CollectionPreviewLinks.page("<head>\n<title>A</title>\n</head>\n<body>\n<p>A</p>\n</body>")
            == "<head>\n<title>A</title>\n\(script)</head>\n<body>\n<p>A</p>\n</body>")
        #expect(CollectionPreviewLinks.page("<head></head><body><p>&lt;/head&gt;</p><p></head></p></body>")
            == "<head>\(script)</head><body><p>&lt;/head&gt;</p><p></head></p></body>")
        #expect(CollectionPreviewLinks.page("<p>No head's end</p>") == "<p>No head's end</p>\(script)")
    }

    static func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }
}
