// The archival collections an update to the app's data gave up, each with the one that has its place (PLAN's S42b).

/// The ids that have left the bundled collection authority with a record to go to, so that an address kept from an earlier
/// release still leads somewhere.
///
/// A record's id is made from its lot or its name by rules that a release can change, and the kit's rules, applied again,
/// lead most old ids on (`ServerResources.collectionAuthoritySuccessor(of:)`). They can't lead on one whose name was typed
/// another way than its notes print it, or whose records joined a lot's, and the app keeps no list of them. This is the list
/// that its index version 81 published with FRUS-Explorer#2330: 92 of the 159 ids it gave up. The other 67 stand for
/// nothing now, since they were published works, headings, or collections whose documents are filed elsewhere.
///
/// `RetiredCollectionsTests` holds each pair to the authority bundled now. When a pin move gives up more ids, add its pairs
/// here, and change any pair whose second id has gone too.
enum RetiredCollections {
    static let successors: [String: String] = [
        "lot:428LOTS428AND55D323": "lot:55D323",
        "lot:53D255FILESOFTHESOUTHEASTASIAAIDPOLICYCOMMITTEE": "lot:53D255",
        "lot:54D190CONSOLIDATEDFILESOFTHEOFFICEOFPHILIPPINEANDSOUTHEASTASIANAFFAIRS": "lot:54D190",
        "lot:54D190FILESOFTHEOFFICEOFPHILIPPINEANDSOUTHEASTASIANAFFAIRS": "lot:54D190",
        "lot:54D5FILESOFTHEFOREIGNASSISTANCECORRELATIONCOMMITTEEANDITSSUCCESSOR": "lot:54D5",
        "lot:55D323TWOLOTFILESCONTAININGRECORDSOFTHEOFFICEOFSPECIALPOLITICALAFFAIRSANDITSSUCCESSORORGANIZATION":
            "lot:55D323",
        "lot:55F124312SC/350SCSPAIN": "lot:55F124",
        "lot:55F139BOX2": "lot:55F139",
        "lot:58D207CERTAINFILESOFTHEOFFICEOFPHILIPPINEANDSOUTHEASTASIANAFFAIRS": "lot:58D207",
        "lot:59D518;ALPHAANDERSONTALKSW/BG&NASSER": "lot:59D518",
        "lot:59D518;ALPHAMEMOS": "lot:59D518",
        "lot:59D518;OMEGAEGYPTDAM": "lot:59D518",
        "lot:59F59FILE850MARSHALLPLAN": "lot:59F59",
        "lot:60D641LOT60D641ISACOLLECTIONOFMEMORANDAOFTHEPRESSCONFERENCESOFTHESECRETARYOFSTATE": "lot:60D641",
        "lot:63D351NSC65SERIES": "lot:63D351",
        "lot:64D358;UNITEDNATIONSGENERALUNIONOFSOUTHAFRICA": "lot:64D358",
        "lot:64D563FILEOFTHEPOLICYPLANNINGSTAFFOFTHEDEPARTMENTOFSTATE": "lot:64D563",
        "lot:64D563FILESOFTHEPOLICYPLANNINGSTAFF": "lot:64D563",
        "lot:64D563FILESOFTHEPOLICYPLANNINGSTAFFOFTHEDEPARTMENTOFSTATE": "lot:64D563",
        "lot:66A3542VIETNAM1962": "lot:66A3542",
        "lot:66D298/19": "lot:66D298",
        "lot:73D288FOREIGNECONOMICPOLICYCOUNCIL": "lot:73D288",
        "lot:75D88L": "lot:75D88",
        "lot:80D212S": "lot:80D212",
        "lot:92D52NOVEMBER191984ESSENSITIVEDOCUMENTS": "lot:92D52",
        "lot:FILE66D329": "lot:66D329",
        "lot:FILE81D109": "lot:81D109",
        "lot:FILE84D241": "lot:84D241",
        "lot:FILE92D52": "lot:92D52",
        "lot:FILES80D212": "lot:80D212",
        "lot:LOT92D52": "lot:92D52",
        "lot:NO": "lot:64D563",
        "txt:central intelligence agency|dci 's executive registry files: jobs 80-b01086a":
            "txt:central intelligence agency|dci's executive registry files: jobs 80-b01086a",
        "txt:central intelligence agency|dci 's executive registry files: jobs 80-r01284a and 80-b01086a":
            "txt:central intelligence agency|dci's executive registry files: jobs 80-r01284a and 80-b01086a",
        "txt:central intelligence agency|dci ( dulles ) files: job 80-b0176r":
            "txt:central intelligence agency|dci (dulles) files: job 80-b0176r",
        "txt:central intelligence agency|dci ( helms ) file": "txt:central intelligence agency|dci (helms) file",
        "txt:central intelligence agency|dci ( helms ) files: job 80-b01285a":
            "txt:central intelligence agency|dci (helms) files: job 80-b01285a",
        "txt:central intelligence agency|dci ( helms ) files: job 80-b1285a":
            "txt:central intelligence agency|dci (helms) files: job 80-b1285a",
        "txt:central intelligence agency|dci ( helms ) files: job 80-bo1285a":
            "txt:central intelligence agency|dci (helms) files: job 80-bo1285a",
        "txt:central intelligence agency|dci ( mccone": "txt:central intelligence agency|dci (mccone",
        "txt:central intelligence agency|dci ( mccone ) file": "txt:central intelligence agency|dci (mccone) file",
        "txt:central intelligence agency|dci ( mccone ) files: job 80-01285a":
            "txt:central intelligence agency|dci (mccone) files: job 80-01285a",
        "txt:central intelligence agency|dci ( mccone ) files: job 80-b01285a":
            "txt:central intelligence agency|dci (mccone) files: job 80-b01285a",
        "txt:central intelligence agency|director of central intelligence ( helms ) file":
            "txt:central intelligence agency|director of central intelligence (helms) file",
        "txt:central intelligence agency|files of the national intelligence council ( nic )":
            "txt:central intelligence agency|files of the national intelligence council (nic)",
        "txt:central intelligence agency|oddi registry of nie s and snie s":
            "txt:central intelligence agency|oddi registry of nies and snie",
        "txt:central intelligence agency|oddi registry of nie s and snie s: job 79-r01012a":
            "txt:central intelligence agency|oddi registry of nies and snies: job 79-r01012a",
        "txt:central intelligence agency|office of support services ( di )":
            "txt:central intelligence agency|office of support services (di)",
        "txt:central intelligence agency|sava ( carver ) file": "txt:central intelligence agency|sava (carver) file",
        "txt:department of defense|records of the office of foreign military rights affairs ( fmra )":
            "txt:department of defense|records of the office of foreign military rights affairs (fmra)",
        "txt:department of state|aid ( ida )": "txt:department of state|aid (ida)",
        "txt:department of state|aid ( us ) viet s": "txt:department of state|aid (us) viet s",
        "txt:department of state|central files1970-73": "txt:department of state|central files 1970-73",
        "txt:department of state|def ( mlf )": "txt:department of state|def (mlf)",
        "txt:department of state|inco-fish us : united states fishing industry":
            "txt:department of state|inco-fish us: united states fishing industry",
        "txt:department of state|nato : nato meetings and organizational question":
            "txt:department of state|nato: nato meetings and organizational question",
        "txt:department of state|transcripts of secretary of state kissinger 's staff meeting":
            "txt:department of state|transcripts of secretary of state kissinger's staff meeting",
        "txt:eisenhower library|c. d. jackson paper": "txt:eisenhower library|c.d. jackson paper",
        "txt:eisenhower library|c. d. jackson record": "txt:eisenhower library|c.d. jackson record",
        "txt:eisenhower library|council on foreign economic policy ( cfep ) record":
            "txt:eisenhower library|council on foreign economic policy (cfep) record",
        "txt:eisenhower library|project cleanup": "txt:eisenhower library|project clean up",
        "txt:eisenhower library|records of the office of the staff secretary ( paul t. carroll":
            "txt:eisenhower library|records of the office of the staff secretary (paul t. carroll",
        "txt:johnson library|rusk 's appointment book": "txt:johnson library|rusk's appointment book",
        "txt:national archives|general records relating to the joint u.s. public affairs office ( juspao )":
            "txt:national archives|general records relating to the joint u.s. public affairs office (juspao)",
        "txt:national archives|national security council ( nsc ) file":
            "txt:national archives|national security council (nsc) file",
        "txt:national archives|secretary of state kissinger 's staff meeting":
            "txt:national archives|secretary of state kissinger's staff meeting",
        "txt:nixon|briefing books for hak 's sea and prc trip": "txt:nixon|briefing books for hak's sea and prc trip",
        "txt:nixon|henry kissinger telephone conversation transcripts ( kissinger telcon s)":
            "txt:nixon|henry kissinger telephone conversation transcripts (kissinger telcons)",
        "txt:nixon|national security council institutional files ( h-files)":
            "txt:nixon|national security council institutional files (h-files)",
        "txt:princeton university|dulles ' appointment book": "txt:princeton university|dulles' appointment book",
        "txt:washington national records center|minutes of secretary of defense melvin laird 's morning staff meeting":
            "txt:washington national records center|minutes of secretary of defense melvin laird's morning staff meeting",
        "txt:washington national records center|office of the secretary of defense ( osd ) file":
            "txt:washington national records center|office of the secretary of defense (osd) file",
        "txt:washington national records center|secretary laird 's staff meetings: frc 330 76 0028":
            "txt:washington national records center|secretary laird's staff meetings: frc 330 76 0028",
        "txt:|agency for international development ( files of predecessor agencie":
            "txt:|agency for international development (files of predecessor agencie",
        "txt:|aid ( us ) chinat": "txt:|aid (us) chinat",
        "txt:|cfm file": "lot:M88",
        "txt:|current economic developments : frc 72 a 6248": "txt:|current economic developments: frc 72 a 6248",
        "txt:|dci ( dulles ) files: job 80-b0176r": "txt:|dci (dulles) files: job 80-b0176r",
        "txt:|dci ( mccone ) files: job 80-b1285a": "txt:|dci (mccone) files: job 80-b1285a",
        "txt:|department of state atomic energy file": "lot:57D688",
        "txt:|department of state disarmament file": "lot:58D133",
        "txt:|handwritten journals and diaries of h. r. haldeman": "txt:|handwritten journals and diaries of h.r. haldeman",
        "txt:|j. c. s. file": "txt:|jcs file",
        "txt:|j.c.s. file": "txt:|jcs file",
        "txt:|national security decision memoranda ( nsdm s)": "txt:|national security decision memoranda (nsdms)",
        "txt:|national security study memoranda ( nssm s) and related paper":
            "txt:|national security study memoranda (nssms) and related paper",
        "txt:|oddi registry nies and snies : job 79-r01012a": "txt:|oddi registry nies and snies: job 79-r01012a",
        "txt:|osd : frc 330-76-0067": "txt:|osd: frc 330-76-0067",
        "txt:|records of the under secretary for international affairs ( mulford )":
            "txt:|records of the under secretary for international affairs (mulford)",
        "txt:|secretary william p. rogers ' official and personal paper":
            "txt:|secretary william p. rogers' official and personal paper",
        "txt:|tom johnson 's notes of meeting": "txt:|tom johnson's notes of meeting",
        "txt:|under secretary irwin 's meetings with kissinger": "txt:|under secretary irwin's meetings with kissinger",
    ]
}
