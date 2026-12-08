import Foundation
import XCTest
@testable import MoveKit

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class MoveKitTests: XCTestCase {
    private static let catalogFixtureJSON = """
    {
      "count": 4,
      "license": {
        "name": "CC BY 4.0",
        "url": "https://creativecommons.org/licenses/by/4.0/",
        "attribution": "MoveKit, https://movekit.com",
        "note": "Data only. This licence grants no rights to MoveKit media or posters. Watermarked previews on previews.movekit.com are for local development, staging and evaluation only."
      },
      "about": "MoveKit is a library of 3D exercise animations. This catalogue contains CC BY 4.0 public data and watermarked evaluation preview links on previews.movekit.com.",
      "exercises": [
        {
          "id": "19",
          "slug": "barbell-bench-press",
          "name": "Barbell Bench Press",
          "aliases": [
            "Bench Press",
            "BB Bench Press",
            "Flat Barbell Bench Press",
            "Flat Bench Press"
          ],
          "primaryMuscles": ["Chest"],
          "secondaryMuscles": ["Triceps", "Shoulders"],
          "equipment": ["Barbell", "Bench"],
          "implementsNeeded": null,
          "movementPattern": ["Push"],
          "difficulty": "intermediate",
          "durationSeconds": 6.67,
          "packs": ["Complete Pack", "Gym Pack"],
          "url": "https://movekit.com/exercises/barbell-bench-press",
          "poster": "https://previews.movekit.com/exercises/barbell-bench-press/poster-thumb.webp",
          "preview": "https://previews.movekit.com/exercises/barbell-bench-press/video.mp4"
        },
        {
          "id": "38",
          "slug": "barbell-squat",
          "name": "Barbell Squat",
          "aliases": [
            "Back Squat",
            "BB Squat",
            "Barbell Back Squat"
          ],
          "primaryMuscles": ["Quadriceps"],
          "secondaryMuscles": ["Glutes", "Hamstrings"],
          "equipment": ["Barbell"],
          "implementsNeeded": null,
          "movementPattern": ["Squat"],
          "difficulty": "intermediate",
          "durationSeconds": 7.73,
          "packs": ["Complete Pack", "Gym Pack"],
          "url": "https://movekit.com/exercises/barbell-squat",
          "poster": "https://previews.movekit.com/exercises/barbell-squat/poster-thumb.webp",
          "preview": "https://previews.movekit.com/exercises/barbell-squat/video.mp4"
        },
        {
          "id": "130",
          "slug": "dumbbell-single-arm-row",
          "name": "Dumbbell Single Arm Row",
          "aliases": [
            "One-Arm Dumbbell Row",
            "Single-Arm Dumbbell Row",
            "One-Arm DB Row",
            "DB Single-Arm Row"
          ],
          "primaryMuscles": ["Back"],
          "secondaryMuscles": ["Biceps"],
          "equipment": ["Dumbbell", "Bench"],
          "implementsNeeded": 1,
          "movementPattern": ["Pull"],
          "difficulty": "beginner",
          "durationSeconds": 4,
          "packs": ["Complete Pack", "Gym Pack", "Home Pack", "Starter Pack"],
          "url": "https://movekit.com/exercises/dumbbell-single-arm-row",
          "poster": "https://previews.movekit.com/exercises/dumbbell-single-arm-row/poster-thumb.webp",
          "preview": "https://previews.movekit.com/exercises/dumbbell-single-arm-row/video.mp4"
        },
        {
          "id": "244",
          "slug": "back-extension-bodyweight",
          "name": "Bodyweight Back Extension",
          "aliases": [
            "Hyperextension",
            "Superman Back Extension"
          ],
          "primaryMuscles": ["Lower Back"],
          "secondaryMuscles": ["Glutes", "Hamstrings"],
          "equipment": ["Bodyweight"],
          "implementsNeeded": null,
          "movementPattern": ["Hinge"],
          "difficulty": "advanced",
          "durationSeconds": 5.5,
          "packs": ["Complete Pack", "Home Pack"],
          "url": "https://movekit.com/exercises/back-extension-bodyweight",
          "poster": "https://previews.movekit.com/exercises/back-extension-bodyweight/poster-thumb.webp",
          "preview": "https://previews.movekit.com/exercises/back-extension-bodyweight/video.mp4"
        }
      ]
    }
    """

    private func decodeFixtureCatalog() throws -> MoveKitCatalog {
        let data = Data(Self.catalogFixtureJSON.utf8)
        return try MoveKitClient.decodeCatalog(from: data)
    }

    func testDecodeCatalogFixtureMatchesSchema() throws {
        let catalog = try decodeFixtureCatalog()

        XCTAssertEqual(catalog.count, 4)
        XCTAssertEqual(catalog.exercises.count, 4)
        XCTAssertEqual(catalog.license?.name, "CC BY 4.0")
        XCTAssertEqual(catalog.license?.attribution, "MoveKit, https://movekit.com")
        XCTAssertNotNil(catalog.about)

        let bench = try XCTUnwrap(catalog.exercise(slug: "barbell-bench-press"))
        XCTAssertEqual(bench.id, "19")
        XCTAssertEqual(bench.name, "Barbell Bench Press")
        XCTAssertEqual(bench.aliases, [
            "Bench Press",
            "BB Bench Press",
            "Flat Barbell Bench Press",
            "Flat Bench Press"
        ])
        XCTAssertEqual(bench.primaryMuscles, ["Chest"])
        XCTAssertEqual(bench.secondaryMuscles, ["Triceps", "Shoulders"])
        XCTAssertEqual(bench.allMuscles, ["Chest", "Triceps", "Shoulders"])
        XCTAssertEqual(bench.equipment, ["Barbell", "Bench"])
        XCTAssertNil(bench.implementsNeeded)
        XCTAssertEqual(bench.movementPattern, ["Push"])
        XCTAssertEqual(bench.difficulty, .intermediate)
        XCTAssertEqual(bench.durationSeconds, 6.67, accuracy: 0.001)
        XCTAssertEqual(
            bench.preview.absoluteString,
            "https://previews.movekit.com/exercises/barbell-bench-press/video.mp4"
        )
        XCTAssertEqual(
            bench.poster.absoluteString,
            "https://previews.movekit.com/exercises/barbell-bench-press/poster-thumb.webp"
        )

        let row = try XCTUnwrap(catalog.exercise(id: "130"))
        XCTAssertEqual(row.implementsNeeded, 1)
        XCTAssertEqual(row.difficulty, .beginner)
        XCTAssertEqual(row.difficulty.displayName, "Beginner")
        XCTAssertEqual(row.durationSeconds, 4.0, accuracy: 0.001)
    }

    func testCodableRoundTrip() throws {
        let catalog = try decodeFixtureCatalog()
        let encoded = try JSONEncoder().encode(catalog)
        let decoded = try JSONDecoder().decode(MoveKitCatalog.self, from: encoded)
        XCTAssertEqual(decoded, catalog)

        let modes: [MoveKitMediaMode] = [
            .preview,
            .local(directory: URL(fileURLWithPath: "/tmp/movekit-assets")),
            .hosted(baseURL: URL(string: "https://media.movekit.com/v1/demo")!)
        ]
        for mode in modes {
            let modeData = try JSONEncoder().encode(mode)
            let decodedMode = try JSONDecoder().decode(MoveKitMediaMode.self, from: modeData)
            XCTAssertEqual(decodedMode, mode)
        }
    }

    func testSearchByNameAliasSlugAndTokens() throws {
        let catalog = try decodeFixtureCatalog()
        let client = MoveKitClient()

        let byAlias = client.search(in: catalog.exercises, query: "One-Arm DB Row")
        XCTAssertEqual(byAlias.map(\.slug), ["dumbbell-single-arm-row"])

        let byBackSquatAlias = catalog.search(query: "back squat")
        XCTAssertEqual(byBackSquatAlias.map(\.slug), ["barbell-squat"])

        let bySlug = catalog.search(query: "barbell-bench-press")
        XCTAssertEqual(bySlug.map(\.slug), ["barbell-bench-press"])

        let byTokens = catalog.search(query: "dumbbell row")
        XCTAssertEqual(byTokens.map(\.slug), ["dumbbell-single-arm-row"])
    }

    func testFilterByMuscleEquipmentPatternAndDifficulty() throws {
        let catalog = try decodeFixtureCatalog()

        // Exact muscle matching avoids "Back" falsely matching "Lower Back".
        let backOnly = catalog.search(muscle: "Back")
        XCTAssertEqual(backOnly.map(\.slug), ["dumbbell-single-arm-row"])

        let lowerBackOnly = catalog.search(muscle: "lower back")
        XCTAssertEqual(lowerBackOnly.map(\.slug), ["back-extension-bodyweight"])

        // Secondary muscles included by default, excluded when opted out.
        let tricepsWithSecondary = catalog.search(muscle: "Triceps", includeSecondaryMuscles: true)
        XCTAssertEqual(tricepsWithSecondary.map(\.slug), ["barbell-bench-press"])
        let tricepsPrimaryOnly = catalog.search(muscle: "Triceps", includeSecondaryMuscles: false)
        XCTAssertTrue(tricepsPrimaryOnly.isEmpty)

        // Equipment and pattern filters.
        let benchEquipment = catalog.search(equipment: "Bench")
        XCTAssertEqual(
            Set(benchEquipment.map(\.slug)),
            Set(["barbell-bench-press", "dumbbell-single-arm-row"])
        )

        let combined = catalog.search(
            muscle: "Back",
            equipment: "Dumbbell",
            pattern: "Pull",
            difficulty: .beginner
        )
        XCTAssertEqual(combined.map(\.slug), ["dumbbell-single-arm-row"])

        let advanced = catalog.search(difficulty: .advanced)
        XCTAssertEqual(advanced.map(\.slug), ["back-extension-bodyweight"])
    }

    func testCatalogTaxonomyHelpers() throws {
        let catalog = try decodeFixtureCatalog()

        XCTAssertTrue(catalog.allMuscles.contains("Chest"))
        XCTAssertTrue(catalog.allMuscles.contains("Triceps"))
        XCTAssertTrue(catalog.allMuscles.contains("Lower Back"))
        XCTAssertEqual(catalog.allEquipment, ["Barbell", "Bench", "Bodyweight", "Dumbbell"])
        XCTAssertEqual(catalog.allMovementPatterns, ["Hinge", "Pull", "Push", "Squat"])
    }

    func testExerciseMediaResolverPreviewLocalAndHostedModes() throws {
        let catalog = try decodeFixtureCatalog()
        let bench = try XCTUnwrap(catalog.exercise(slug: "barbell-bench-press"))

        // Preview mode uses previews.movekit.com URLs from the catalogue.
        let previewResolver = ExerciseMediaResolver(mode: .preview, catalog: catalog)
        let previewMedia = previewResolver.resolve(bench)
        XCTAssertEqual(
            previewMedia.videoURL.absoluteString,
            "https://previews.movekit.com/exercises/barbell-bench-press/video.mp4"
        )
        XCTAssertEqual(
            previewMedia.posterURL?.absoluteString,
            "https://previews.movekit.com/exercises/barbell-bench-press/poster-thumb.webp"
        )

        // Slug fallback in preview mode without a catalogue entry.
        let slugFallback = previewResolver.resolve(slug: "pull-ups")
        XCTAssertEqual(
            slugFallback.videoURL.absoluteString,
            "https://previews.movekit.com/exercises/pull-ups/video.mp4"
        )
        XCTAssertEqual(
            slugFallback.posterURL?.absoluteString,
            "https://previews.movekit.com/exercises/pull-ups/poster-thumb.webp"
        )

        // Local mode resolves files inside the provided local directory.
        let localDir = URL(fileURLWithPath: "/var/mobile/MoveKitAssets", isDirectory: true)
        let localResolver = ExerciseMediaResolver(mode: .local(directory: localDir), catalog: catalog)
        let localMedia = localResolver.resolve(bench)
        XCTAssertEqual(localMedia.videoURL.path, "/var/mobile/MoveKitAssets/barbell-bench-press.mp4")
        XCTAssertEqual(localMedia.posterURL?.path, "/var/mobile/MoveKitAssets/barbell-bench-press.png")

        // Local mode honors explicit videoFile and posterFile relative paths when provided.
        let packExercise = MoveKitExercise(
            id: bench.id,
            slug: bench.slug,
            name: bench.name,
            aliases: bench.aliases,
            primaryMuscles: bench.primaryMuscles,
            secondaryMuscles: bench.secondaryMuscles,
            equipment: bench.equipment,
            implementsNeeded: bench.implementsNeeded,
            movementPattern: bench.movementPattern,
            difficulty: bench.difficulty,
            durationSeconds: bench.durationSeconds,
            packs: bench.packs,
            url: bench.url,
            poster: bench.poster,
            preview: bench.preview,
            videoFile: "videos/barbell-bench-press.mp4",
            posterFile: "posters/barbell-bench-press.png"
        )
        let packLocalMedia = localResolver.resolve(packExercise)
        XCTAssertEqual(
            packLocalMedia.videoURL.path,
            "/var/mobile/MoveKitAssets/videos/barbell-bench-press.mp4"
        )
        XCTAssertEqual(
            packLocalMedia.posterURL?.path,
            "/var/mobile/MoveKitAssets/posters/barbell-bench-press.png"
        )

        // Hosted mode resolves against the configured CDN or MoveKit Hosted base URL.
        let hostedBase = URL(string: "https://cdn.example.com/movekit")!
        let hostedResolver = ExerciseMediaResolver(mode: .hosted(baseURL: hostedBase), catalog: catalog)
        let hostedMedia = hostedResolver.resolve(bench)
        XCTAssertEqual(
            hostedMedia.videoURL.absoluteString,
            "https://cdn.example.com/movekit/barbell-bench-press.mp4"
        )
        XCTAssertEqual(
            hostedMedia.posterURL?.absoluteString,
            "https://cdn.example.com/movekit/barbell-bench-press.png"
        )

        // ID lookup through the indexed resolver.
        let byID = try XCTUnwrap(hostedResolver.resolve(id: "38"))
        XCTAssertEqual(
            byID.videoURL.absoluteString,
            "https://cdn.example.com/movekit/barbell-squat.mp4"
        )
        XCTAssertNil(hostedResolver.resolve(id: "999999"))
    }

    func testClientFetchCatalogCachingAndErrorHandling() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockMoveKitURLProtocol.self]
        let session = URLSession(configuration: config)
        let testURL = URL(string: "https://movekit.test/catalog.json")!
        let fixtureData = Data(Self.catalogFixtureJSON.utf8)

        let counter = RequestCounter()
        MockMoveKitURLProtocol.setHandler { request in
            counter.increment()
            let response = HTTPURLResponse(
                url: request.url ?? testURL,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, fixtureData)
        }
        defer { MockMoveKitURLProtocol.setHandler(nil) }

        let client = MoveKitClient(catalogURL: testURL, session: session)

        let first = try await client.fetchCatalog()
        XCTAssertEqual(first.exercises.count, 4)
        XCTAssertEqual(counter.value, 1)

        // Second call hits in-memory cache.
        let results = try await client.search(query: "Flat Bench Press", equipment: "Barbell")
        XCTAssertEqual(results.map(\.slug), ["barbell-bench-press"])
        XCTAssertEqual(counter.value, 1)

        // Force refresh triggers another network request.
        _ = try await client.fetchCatalog(forceRefresh: true)
        XCTAssertEqual(counter.value, 2)

        // Non-2xx status throws MoveKitError.httpStatus.
        await client.clearCache()
        MockMoveKitURLProtocol.setHandler { request in
            let response = HTTPURLResponse(
                url: request.url ?? testURL,
                statusCode: 503,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data())
        }

        do {
            _ = try await client.fetchCatalog()
            XCTFail("Expected MoveKitError.httpStatus(503)")
        } catch let error as MoveKitError {
            XCTAssertEqual(error, .httpStatus(503))
        }
    }

    #if canImport(AVFoundation) && canImport(SwiftUI) && (os(iOS) || os(macOS) || os(tvOS) || os(visionOS))
    func testLoopingPlayerInitializersCompile() throws {
        let catalog = try decodeFixtureCatalog()
        let bench = try XCTUnwrap(catalog.exercise(slug: "barbell-bench-press"))
        let resolver = ExerciseMediaResolver(mode: .preview, catalog: catalog)

        let playerFromExercise = MoveKitLoopingPlayer(exercise: bench, resolver: resolver)
        XCTAssertEqual(playerFromExercise.videoURL, bench.preview)
        XCTAssertEqual(playerFromExercise.posterURL, bench.poster)
        XCTAssertTrue(playerFromExercise.isPlaying)
        XCTAssertTrue(playerFromExercise.isMuted)

        let playerFromURL = MoveKitLoopingPlayer(
            videoURL: bench.preview,
            posterURL: bench.poster,
            isPlaying: false,
            isMuted: true
        )
        XCTAssertFalse(playerFromURL.isPlaying)
    }
    #endif
}

private final class RequestCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }
}

private final class MockMoveKitURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    private static func currentHandler() -> (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))? {
        lock.lock()
        defer { lock.unlock() }
        return handler
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.currentHandler() else {
            client?.urlProtocol(self, didFailWithError: MoveKitError.invalidResponse)
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
