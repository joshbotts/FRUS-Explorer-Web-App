// swift-tools-version: 6.0
// FRUS Explorer for Teams: the server, plus Linux builds of the Mac app's shared kits.
//
// The shared kits are compiled from the pinned FRUS-Explorer submodule, never copied
// (CLAUDE.md, rule 4). Each kit keeps the settings upstream's Package.swift gives it. Eight kits so
// far, each with upstream's tests: SourceNoteKit, CrossRefKit and GeneratorKit since session 0;
// TEIHeaderKit, SemanticVectorsKit and FTS5Store since session 1's Linux guards, with
// ManifestGeneratorCore, whose tests hold TEIHeaderKit's; FRUSCoreKit, part 1 since session 3
// and part 2 since session 6's pin move; and WordCloudKit since S24e's pin move, whose suites that
// tag compile on Apple platforms alone. The server links FRUSCoreKit and FTS5Store since session 8,
// through FRUSLightAPI, and WordCloudKit since S24i, for the bundled clouds.
// Build and test through scripts/swift, which runs this package in swift:6.4-noble.

import PackageDescription

let upstream = "upstream/FRUS-Explorer"
let swift6: [SwiftSetting] = [.swiftLanguageMode(.v6)]

let package = Package(
    name: "FRUSLight",
    platforms: [.macOS(.v15)],
    products: [
        // The golden-file formats, for tools/mac-golden, the Mac-only tool that writes them.
        .library(name: "ParityFormat", targets: ["ParityFormat"]),
        // The rich-text codec (S15d), for tools/mac-golden, which has the app read what it writes.
        .library(name: "FRUSRichText", targets: ["FRUSRichText"]),
        // The parity harness's command line: swift run frus-parity summarize | compare-summary | compare-results | parse | render | index | check-golden.
        .executable(name: "frus-parity", targets: ["FRUSParityTool"]),
        // The tagger's tool (S29c): swift run frus-language wordnet | train | evaluate | tag | selftest.
        .executable(name: "frus-language", targets: ["FRUSLanguageTool"]),
    ],
    dependencies: [
        .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.0.0"),
        .package(url: "https://github.com/swift-server/swift-service-lifecycle.git", from: "2.0.0"),
        // NIOCore for the channel handler that notices a client closing its connection; Hummingbird
        // already resolves it.
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.81.0"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0"),
        // SHA-256 for the parity harness. Hummingbird already resolves 5.x; on macOS it wraps CryptoKit.
        .package(url: "https://github.com/apple/swift-crypto.git", "3.12.3"..<"6.0.0"),
        // The PostgreSQL user store (S14d), SPEC's option B: PostgresNIO speaks PostgreSQL's protocol in
        // Swift, so the image gains no client tools. 1.33.2 is 1.33.1 with swift-crypto 5 allowed. NIOSSL,
        // which it already resolves, makes the TLS context a connection asks for.
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.33.2"),
        .package(url: "https://github.com/apple/swift-nio-ssl.git", from: "2.25.0"),
    ],
    targets: [
        // SQLite with FTS5: the system library. On Linux its header comes from libsqlite3-dev,
        // which scripts/swift and ci.yml install; on macOS, from the SDK. Neither needs pkg-config.
        .systemLibrary(name: "CSQLite", path: "Sources/CSQLite"),
        // Argon2id, for local accounts' passwords (PLAN's S20b): the reference implementation Ubuntu
        // packages, its header and library from libargon2-dev, which scripts/swift, ci.yml and the
        // image's build stage install, and its library from libargon2-1 in the image. No Swift package
        // in the tree has Argon2, and the server alone links it, never a Mac build.
        .systemLibrary(name: "CArgon2", path: "Sources/CArgon2"),

        // Shared kits, from the submodule's own directories.
        .target(
            name: "SourceNoteKit",
            path: "\(upstream)/SourceNoteKit",
            exclude: ["eval-baseline.txt", "eval-report.txt"],
            swiftSettings: swift6
        ),
        .testTarget(
            name: "SourceNoteKitTests",
            dependencies: ["SourceNoteKit"],
            path: "\(upstream)/SourceNoteKitTests",
            swiftSettings: swift6
        ),
        .target(
            name: "CrossRefKit",
            path: "\(upstream)/CrossRefKit",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "CrossRefKitTests",
            dependencies: ["CrossRefKit"],
            path: "\(upstream)/CrossRefKitTests",
            swiftSettings: swift6
        ),
        .target(
            name: "GeneratorKit",
            path: "\(upstream)/GeneratorKit",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "GeneratorKitTests",
            dependencies: ["GeneratorKit"],
            path: "\(upstream)/GeneratorKitTests",
            swiftSettings: swift6
        ),

        // The session 1 kits. Upstream's Package.swift declares no dependencies for them, so the two
        // their Linux guards need are declared here, for Linux only: CSQLite where the SDK's SQLite3
        // module is missing, and swift-crypto's Crypto where CryptoKit is.
        .target(
            name: "TEIHeaderKit",
            path: "\(upstream)/TEIHeaderKit",
            swiftSettings: swift6
        ),
        // TEIHeaderKit has no test target upstream: its tests live in ManifestGeneratorTests,
        // which needs ManifestGeneratorCore.
        .target(
            name: "ManifestGeneratorCore",
            dependencies: ["TEIHeaderKit"],
            path: "\(upstream)/ManifestGeneratorCore",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "ManifestGeneratorTests",
            dependencies: ["ManifestGeneratorCore", "TEIHeaderKit"],
            path: "\(upstream)/ManifestGeneratorTests",
            swiftSettings: swift6
        ),
        .target(
            name: "SemanticVectorsKit",
            dependencies: [.product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux]))],
            path: "\(upstream)/SemanticVectorsKit",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "SemanticVectorsKitTests",
            dependencies: ["SemanticVectorsKit"],
            path: "\(upstream)/SemanticVectorsKitTests",
            swiftSettings: swift6
        ),
        // WordCloudKit, since S24e's pin move (S24d, FRUS-Explorer#1900): the bundled clouds' and keyness
        // references' formats, the keyness measure, the cloud's measures and the tuning's reading of the
        // settings. Upstream's Package.swift declares no dependency for it, so the one its Linux guard
        // needs, swift-crypto's Crypto where CryptoKit is missing, is declared here for Linux only, as for
        // SemanticVectorsKit. Its tokenizers' counting and its readiness gate need NaturalLanguage and are
        // unavailable here, each saying why; its suites that tag are behind the same guard, so the rest run.
        .target(
            name: "WordCloudKit",
            dependencies: [.product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux]))],
            path: "\(upstream)/WordCloudKit",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "WordCloudKitTests",
            dependencies: ["WordCloudKit"],
            path: "\(upstream)/WordCloudKitTests",
            swiftSettings: swift6
        ),
        // The cloud-vector generator's core, since S26b's pin move (S29a, FRUS-Explorer#1979), with upstream's
        // dependencies: `CloudVectorsRunner.run(tagger:cloudLenses:environment:)` counts with the tagger its host
        // gives, which S29d's run gives the web's, and `run()`, NaturalLanguage's, is unavailable here, saying why.
        // Its suites build whole since S27c's pin move (FRUS-Explorer#1983, which made the core shared code): the
        // one test that calls NaturalLanguage's own `accumulate`s is behind `canImport(NaturalLanguage)`, as the
        // kit's tagging suites are, so CloudVectorsGeneratorTests.swift's other tests run here too.
        .target(
            name: "CloudVectorsGeneratorCore",
            dependencies: ["WordCloudKit", "GeneratorKit"],
            path: "\(upstream)/CloudVectorsGeneratorCore",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "CloudVectorsGeneratorTests",
            dependencies: ["CloudVectorsGeneratorCore", "WordCloudKit"],
            path: "\(upstream)/CloudVectorsGeneratorTests",
            swiftSettings: swift6
        ),
        // The whole of FTS5Store. It replaces session 0's FTS5Schema target, which compiled only its
        // pure-Swift files: two targets cannot compile the same files, and upstream's tests import
        // the module as FTS5Store. sqlite3 is linked from one place on each platform: on Linux by
        // CSQLite's module map, and on macOS, whose SDK SQLite3 module links nothing, by the linker
        // setting upstream gives the kit, here for macOS only.
        .target(
            name: "FTS5Store",
            dependencies: [.target(name: "CSQLite", condition: .when(platforms: [.linux]))],
            path: "\(upstream)/FTS5Store",
            swiftSettings: swift6,
            linkerSettings: [.linkedLibrary("sqlite3", .when(platforms: [.macOS]))]
        ),
        // On Linux one test is skipped by name: swift-corelibs-foundation keeps no backup attribute.
        // ci.yml allows that skip alone (SPEC, check 1).
        .testTarget(
            name: "FTS5StoreTests",
            dependencies: ["FTS5Store", .target(name: "CSQLite", condition: .when(platforms: [.linux]))],
            path: "\(upstream)/FTS5StoreTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "FTS5CheckTests",
            dependencies: ["CSQLite", "FTS5Store"],
            path: "Tests/FTS5CheckTests",
            swiftSettings: swift6
        ),

        // FRUSCoreKit, part 1 (session 3, upstream #1569): the TEI parser, the AST, the render
        // conversion and HTML serializer, and the citation formatter, parser and models; part 2
        // (session 6, upstream #1573 and #1574): the indexing pipeline, the search service and
        // Citation Lookup's matcher; and since session 8b's pin move (upstream #1575), the read-only
        // open of an index, a host's figure addresses and the reader's page. Upstream's Package.swift
        // gives it SourceNoteKit and FTS5Store,
        // and links sqlite3, here for macOS only as for FTS5Store; its CryptoKit and SQLite3 guards
        // need swift-crypto's Crypto and CSQLite, declared here for Linux only. Since S21b's pin move
        // (upstream #1870) it has TEIHeaderKit too, as upstream's has: `LocalVolumeCatalog` reads a
        // side-loaded volume's header with it, behind `canImport`. Since S26b's pin move (upstream #1980)
        // it has SemanticVectorsKit, as upstream's has, behind `canImport` the same way: Related Documents'
        // semantic axis and Project Home's reach, which moved in, read the bundled tiers and a host's shards.
        // Since S27c's pin move (upstream #1987) it has WordCloudKit, as upstream's has, behind `canImport`
        // too: the word cloud's count, its keyness ranking, Collocates and the shared-word chips, which moved
        // in, count with the tagger their host gives.
        .target(
            name: "FRUSCoreKit",
            dependencies: [
                "SourceNoteKit", "FTS5Store", "TEIHeaderKit", "SemanticVectorsKit", "WordCloudKit",
                .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
                .target(name: "CSQLite", condition: .when(platforms: [.linux])),
            ],
            path: "\(upstream)/FRUSCoreKit",
            swiftSettings: swift6,
            linkerSettings: [.linkedLibrary("sqlite3", .when(platforms: [.macOS]))]
        ),
        // The app's own suites for the kit, which live in its test folder: under SwiftPM they import
        // FRUSCoreKit, and FTS5Store, SourceNoteKit and SQLite behind `canImport`, never the app;
        // whatever needs the app is inside `#if !SWIFT_PACKAGE`. Since upstream #1575 two of them hash
        // with CryptoKit, swift-crypto's Crypto on Linux. They read the app's data files and manifest
        // from the submodule's FRUSExplorer/Resources by #filePath. Since S26b's pin move the semantic
        // axis's suites import SemanticVectorsKit, behind `canImport`, as upstream's target gives them, and
        // since S27c's the word cloud's, keyness's and Collocates' suites import WordCloudKit the same way.
        .testTarget(
            name: "FRUSCoreKitTests",
            dependencies: [
                "FRUSCoreKit", "FTS5Store", "SourceNoteKit", "SemanticVectorsKit", "WordCloudKit",
                .target(name: "CSQLite", condition: .when(platforms: [.linux])),
                .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
            ],
            path: "\(upstream)/FRUSExplorerTests/FRUSCoreKit",
            swiftSettings: swift6
        ),

        // Web-only logic: configuration, Import mode, readiness, and the five v1 interfaces. It
        // links SQLite; swift-crypto, for SHA-1 in the name-based ids of what an import takes from a
        // research database (S16e), whose strip the kit gives it, and SHA-256 for the user store's
        // backups (S14b); since S14d PostgresNIO, for the user store's PostgreSQL implementation, with
        // NIO's event loops and TLS beneath it; and since the pin move to `fe9325b2` the kit, whose
        // `StructuredSummaryDisplay` gives the text a summary is searched by, as the app's index holds
        // it (FRUS-Explorer#1824); and since S20b Argon2, which hashes local accounts' passwords. Since
        // S27b SemanticVectorsKit, for the query's prompt and the bundled index's reading, which search by
        // meaning's encoder embeds under and holds the model to.
        .target(
            name: "FRUSLightCore",
            dependencies: [
                "CSQLite", "CArgon2", "FRUSCoreKit", "SemanticVectorsKit",
                .product(name: "Crypto", package: "swift-crypto"),
                .product(name: "PostgresNIO", package: "postgres-nio"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Sources/FRUSLightCore",
            swiftSettings: swift6
        ),
        // The rich-text codec (S15d): RTF to the runs the app reads from it, and runs to RTF, held to
        // the app's reading by the golden spans. Foundation and the kit's span rules only (since S17c's
        // pin move, FRUS-Explorer#1807's `CollectionProse.hex`), so tools/mac-golden links it too.
        .target(
            name: "FRUSRichText",
            dependencies: ["FRUSCoreKit"],
            path: "Sources/FRUSRichText",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "FRUSRichTextTests",
            dependencies: ["FRUSRichText"],
            path: "Tests/FRUSRichTextTests",
            swiftSettings: swift6
        ),
        // The web's tagger (PLAN's S29c): a word splitter, an averaged perceptron's lexical classes and
        // WordNet's lemmas, the web's own as the rich-text codec is, since Linux has no NaturalLanguage.
        // Foundation, and SHA-256 for the family's digests, CryptoKit's on Apple platforms and
        // swift-crypto's on Linux. Its model and WordNet's lists are compiled into it, generated by
        // frus-language, so the server's binary carries them. Since S29d WordCloudKit, whose WordCloudTagger
        // it conforms to (FamilyTagger.swift), so that the kit's tokenizers count with it.
        .target(
            name: "FRUSLanguage",
            dependencies: ["WordCloudKit", .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux]))],
            path: "Sources/FRUSLanguage",
            swiftSettings: swift6
        ),
        // Since S29d with the app's cloud-vector generator, which a test runs with the web's tagger over the
        // fixture volumes.
        .testTarget(
            name: "FRUSLanguageTests",
            dependencies: ["FRUSLanguage", "WordCloudKit", "CloudVectorsGeneratorCore"],
            path: "Tests/FRUSLanguageTests",
            swiftSettings: swift6
        ),
        // The tagger's tool (S29c): trains the model from a tagged text, reads WordNet's lists, writes the
        // two generated files, and evaluates the model on held-out text. Neither text is committed. Since S29d
        // it runs the app's cloud-vector generator with the web's tagger over the corpus (`clouds`), for
        // scripts/make-language: the family's clouds and references, under resources/language.
        .executableTarget(
            name: "FRUSLanguageTool",
            dependencies: ["FRUSLanguage", "CloudVectorsGeneratorCore", "WordCloudKit"],
            path: "Tests/FRUSLanguageTool",
            swiftSettings: swift6
        ),
        // The HTTP application (session 8): the routes, problem details, the app's data files, the
        // catalogue, the reader and the search request, over FRUSLightCore and the shared kits. Since
        // S12c it watches each connection for its client closing it, through HummingbirdCore and NIOCore.
        // Since S24i it reads the bundled clouds and filters them by a reader's settings with WordCloudKit, and
        // since S27b the semantic kit, which search by meaning's routes read the bundled vectors through. Since
        // S29d the web's tagger, whose identity the language family's clouds and references are held to.
        .target(
            name: "FRUSLightAPI",
            dependencies: [
                "FRUSLightCore", "FRUSCoreKit", "FTS5Store", "FRUSRichText", "WordCloudKit", "SemanticVectorsKit", "FRUSLanguage",
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "HummingbirdCore", package: "hummingbird"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Sources/FRUSLightAPI",
            swiftSettings: swift6
        ),
        // The process: its command line, configuration from the environment, and the health check; since
        // S29c the web tagger, whose self-test it runs.
        .executableTarget(
            name: "FRUSLightServer",
            dependencies: [
                "FRUSLightAPI", "FRUSLightCore", "FRUSLanguage",
                .product(name: "Hummingbird", package: "hummingbird"),
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Sources/FRUSLightServer",
            swiftSettings: swift6
        ),

        // Check 8's comparator (S23c's pin move, for FRUS-Explorer#1894): the Source Explorer export
        // generator's core, whose `SourceExplorerExportRunner.exportRecord` builds the record the
        // export gives a source note by the generator's own reading, apart from the kit's
        // `SourceExplorerResolution`, and the five cores it reads, each with upstream's dependencies
        // and settings, with the generator's own tests, and since S27c's pin move each core's own
        // tests, with upstream's dependencies, the six being shared code since FRUS-Explorer#1983. The
        // parity harness alone links them, and no image a release ships holds it: the server needs none
        // of them. A file that imports both FRUSCoreKit and these cores sees two each of
        // CentralFilesIndex, CollectionAuthorityIndex, CountryRoll, LotFileEntry, NumericalFileIndex,
        // NumericalFileRoll, SourceProvenanceIndex (public in the kit since FRUS-Explorer#1899) and
        // VolumeSourcesIndex, and names them by module; and CountrySeriesIndex and GeoKeyNormalizer,
        // internal to the kit, are the cores' alone there, but twice over where the file imports the
        // kit `@testable`.
        .target(
            name: "LotClaimantsIndexGeneratorCore",
            dependencies: ["GeneratorKit", "SourceNoteKit"],
            path: "\(upstream)/LotClaimantsIndexGeneratorCore",
            swiftSettings: swift6
        ),
        // Its NARA Catalog harvest client imports FoundationNetworking, behind `canImport`.
        .target(
            name: "CentralFilesIndexGeneratorCore",
            dependencies: ["GeneratorKit", "SourceNoteKit", "LotClaimantsIndexGeneratorCore"],
            path: "\(upstream)/CentralFilesIndexGeneratorCore",
            swiftSettings: swift6
        ),
        .target(
            name: "VolumeSourcesIndexGeneratorCore",
            dependencies: ["CentralFilesIndexGeneratorCore", "SourceNoteKit", "GeneratorKit"],
            path: "\(upstream)/VolumeSourcesIndexGeneratorCore",
            swiftSettings: swift6
        ),
        .target(
            name: "CollectionAuthorityGeneratorCore",
            dependencies: ["SourceNoteKit", "VolumeSourcesIndexGeneratorCore"],
            path: "\(upstream)/CollectionAuthorityGeneratorCore",
            swiftSettings: swift6
        ),
        .target(
            name: "SourceProvenanceIndexGeneratorCore",
            dependencies: ["SourceNoteKit", "GeneratorKit", "TEIHeaderKit"],
            path: "\(upstream)/SourceProvenanceIndexGeneratorCore",
            swiftSettings: swift6
        ),
        // Since S32a's pin move (upstream #2025) it reads each document's year from FRUSCoreKit's parse of
        // its volume, as Source Explorer reads it (#1976), so it has the kit, as upstream's target has; only
        // its `DocumentYearExtractor.swift` imports it.
        .target(
            name: "SourceExplorerExportGeneratorCore",
            dependencies: [
                "SourceNoteKit", "GeneratorKit", "SourceProvenanceIndexGeneratorCore", "CollectionAuthorityGeneratorCore",
                "VolumeSourcesIndexGeneratorCore", "CentralFilesIndexGeneratorCore", "FRUSCoreKit",
            ],
            path: "\(upstream)/SourceExplorerExportGeneratorCore",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "SourceExplorerExportGeneratorTests",
            dependencies: ["SourceExplorerExportGeneratorCore"],
            path: "\(upstream)/SourceExplorerExportGeneratorTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "LotClaimantsIndexGeneratorTests",
            dependencies: ["LotClaimantsIndexGeneratorCore"],
            path: "\(upstream)/LotClaimantsIndexGeneratorTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "CentralFilesIndexGeneratorTests",
            dependencies: ["CentralFilesIndexGeneratorCore", "SourceNoteKit"],
            path: "\(upstream)/CentralFilesIndexGeneratorTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "VolumeSourcesIndexGeneratorTests",
            dependencies: ["VolumeSourcesIndexGeneratorCore", "SourceNoteKit"],
            path: "\(upstream)/VolumeSourcesIndexGeneratorTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "CollectionAuthorityGeneratorTests",
            dependencies: ["CollectionAuthorityGeneratorCore"],
            path: "\(upstream)/CollectionAuthorityGeneratorTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "SourceProvenanceIndexGeneratorTests",
            dependencies: ["SourceProvenanceIndexGeneratorCore"],
            path: "\(upstream)/SourceProvenanceIndexGeneratorTests",
            swiftSettings: swift6
        ),

        // The parity harness (checks 2-4): golden-file formats, shared with tools/mac-golden. Since
        // S17c's pin move it splits prose into paragraphs with the kit's `CollectionProse.append`.
        // Its SHA-256 is CryptoKit's on Apple platforms and swift-crypto's on Linux, as the kit's is:
        // SwiftPM's Mac build plan keeps only the Linux condition of a product a target also reaches
        // through FRUSCoreKit, so tools/mac-golden never built Crypto for it (S18c's pin move).
        .target(
            name: "ParityFormat",
            dependencies: [
                "FRUSCoreKit",
                .product(name: "Crypto", package: "swift-crypto", condition: .when(platforms: [.linux])),
            ],
            path: "Tests/ParityFormat",
            swiftSettings: swift6
        ),
        // The harness itself: the index summary (check 2), the parse and results comparisons
        // (check 3), the render comparison (check 4), the golden files' validation, and the
        // indexing metrics; since S16c, the import of a Mac JSON export it is given, through the
        // server's own mapping, read back from the store; and since S23c's pin move check 8's
        // comparator, the export generator's core, for S22d's check; and since S29c the web tagger, whose
        // agreement with the Mac's it reports, with WordCloudKit's plural fold.
        .target(
            name: "FRUSParity",
            dependencies: [
                "ParityFormat", "FTS5Store", "FRUSCoreKit", "CSQLite", "FRUSLightCore", "FRUSRichText", "FRUSLightAPI",
                "FRUSLanguage", "WordCloudKit",
                "SourceExplorerExportGeneratorCore", "CentralFilesIndexGeneratorCore", "VolumeSourcesIndexGeneratorCore",
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            path: "Tests/FRUSParity",
            swiftSettings: swift6
        ),
        .executableTarget(
            name: "FRUSParityTool",
            dependencies: ["FRUSParity", "ParityFormat", "FRUSLightAPI", "FRUSLanguage"],
            path: "Tests/FRUSParityTool",
            swiftSettings: swift6
        ),

        // A stand-in for llama.cpp's llama-server (PLAN's S27b), which the swift job's tests start as the
        // server's encoder, since the job has neither CMake nor the model: it takes the command line the
        // server gives the real one, binds 127.0.0.1 alone, asks for the start's key and answers /health,
        // /tokenize and /embedding as llama-server does, with vectors of its own. Its "model" is a file of
        // settings, which a test writes. The tests that start it depend on it, so that it is built for them.
        .executableTarget(
            name: "EncoderStandIn",
            dependencies: [.product(name: "Hummingbird", package: "hummingbird"), .product(name: "NIOCore", package: "swift-nio")],
            path: "Tests/EncoderStandIn",
            swiftSettings: swift6
        ),

        // Builds synthetic Mac exports from the schema of a real one, for the tests below.
        .target(
            name: "FRUSLightTestSupport",
            dependencies: ["FRUSLightCore", "FRUSCoreKit", "CSQLite"],
            path: "Tests/FRUSLightTestSupport",
            resources: [.copy("Fixtures")],
            swiftSettings: swift6
        ),
        .testTarget(
            name: "FRUSLightCoreTests",
            dependencies: ["FRUSLightCore", "FRUSLightTestSupport", "FTS5Store", "EncoderStandIn"],
            path: "Tests/FRUSLightCoreTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "FRUSLightServerTests",
            dependencies: [
                "FRUSLightServer",
                "FRUSLightAPI",
                "FRUSLightCore",
                "FRUSLightTestSupport",
                // For the search statements' test hook (upstream #1698), which a test holds a search at.
                "FRUSCoreKit",
                // For a note's runs and RTF (S15d), which the note routes' tests write and read.
                "FRUSRichText",
                // The encoder's stand-in (S27b), which the semantic routes' tests start.
                "EncoderStandIn",
                .product(name: "HummingbirdTesting", package: "hummingbird"),
                .product(name: "ServiceLifecycle", package: "swift-service-lifecycle"),
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Tests/FRUSLightServerTests",
            swiftSettings: swift6
        ),
        .testTarget(
            name: "FRUSParityTests",
            dependencies: [
                "FRUSParity", "ParityFormat", "FTS5Store", "FRUSCoreKit", "FRUSLightTestSupport", "FRUSLightCore", "CSQLite",
                "FRUSLightAPI", "FRUSRichText", .product(name: "HummingbirdTesting", package: "hummingbird"),
                "SourceNoteKit", "SourceExplorerExportGeneratorCore", "CentralFilesIndexGeneratorCore", "VolumeSourcesIndexGeneratorCore",
                // The bundled clouds, decoded and filtered by the kit apart from the server (S24i).
                "WordCloudKit",
                // The encoder's stand-in (S27b), which check 9's encoder half's test starts.
                "EncoderStandIn",
                // The web tagger (S29c), whose report over the Mac's tags a test runs.
                "FRUSLanguage",
            ],
            path: "Tests/FRUSParityTests",
            swiftSettings: swift6
        ),
    ]
)
