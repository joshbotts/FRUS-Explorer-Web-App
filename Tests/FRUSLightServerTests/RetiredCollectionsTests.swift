// The archival collections that a release of the app's data gave up, held to the authority bundled now (PLAN's S42b): each id
// the list names has left it, and each leads to a record that is there. So a pin move that takes a successor away, or gives an
// id back, fails here.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Testing

@testable import FRUSLightAPI

@Suite struct RetiredCollectionsTests {
    @Test func eachLeadsToTheRecordNamedForIt() throws {
        let resources = try TestResources.value()
        let authority = try #require(resources.collectionAuthority)
        #expect(RetiredCollections.successors.count == 92)
        for (retired, named) in RetiredCollections.successors.sorted(by: { $0.key < $1.key }) {
            #expect(authority.record(id: retired) == nil, "\(retired) is in the authority again")
            #expect(authority.record(id: named) != nil, "\(retired) leads to \(named), which has gone too")
            #expect(resources.collectionAuthoritySuccessor(of: retired)?.id == named, "\(retired)")
        }
    }
}
