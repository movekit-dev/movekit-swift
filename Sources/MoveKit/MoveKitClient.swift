import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Keyless async/await client for fetching and searching the public MoveKit exercise catalogue.
public final class MoveKitClient: @unchecked Sendable {
    /// Default public catalogue endpoint serving the MoveKit exercise catalog with no API key.
    public static let defaultCatalogURL = URL(string: "https://movekit.com/catalog.json")!

    /// CDN mirror of the public exercise catalogue via jsDelivr.
    public static let jsDelivrCatalogURL = URL(
        string: "https://cdn.jsdelivr.net/gh/movekit-dev/exercise-database@main/data/exercises.json"
    )!

    public let catalogURL: URL
    private let session: URLSession
    private let cache = CatalogCache()

    /// Creates a keyless MoveKit client.
    ///
    /// - Parameters:
    ///   - catalogURL: Source JSON URL. Defaults to `https://movekit.com/catalog.json`.
    ///   - session: `URLSession` used for network requests. Defaults to `.shared`.
    public init(
        catalogURL: URL = MoveKitClient.defaultCatalogURL,
        session: URLSession = .shared
    ) {
        self.catalogURL = catalogURL
        self.session = session
    }

    /// Decodes a `MoveKitCatalog` from raw JSON data.
    public static func decodeCatalog(from data: Data) throws -> MoveKitCatalog {
        try JSONDecoder().decode(MoveKitCatalog.self, from: data)
    }

    /// Fetches the public MoveKit catalogue and caches it in memory for subsequent calls.
    ///
    /// - Parameter forceRefresh: Pass `true` to bypass the in-memory cache and refetch from `catalogURL`.
    /// - Returns: Decoded `MoveKitCatalog`.
    public func fetchCatalog(forceRefresh: Bool = false) async throws -> MoveKitCatalog {
        if !forceRefresh, let cached = await cache.get() {
            return cached
        }

        let (data, response) = try await fetchData(from: catalogURL)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw MoveKitError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw MoveKitError.httpStatus(httpResponse.statusCode)
        }

        let catalog = try Self.decodeCatalog(from: data)
        await cache.set(catalog)
        return catalog
    }

    /// Clears the in-memory cached catalogue.
    public func clearCache() async {
        await cache.set(nil)
    }

    /// Searches and filters the fetched catalogue asynchronously (loading and caching it if needed).
    public func search(
        query: String? = nil,
        muscle: String? = nil,
        equipment: String? = nil,
        pattern: String? = nil,
        difficulty: MoveKitDifficulty? = nil,
        includeSecondaryMuscles: Bool = true
    ) async throws -> [MoveKitExercise] {
        let catalog = try await fetchCatalog()
        return search(
            in: catalog.exercises,
            query: query,
            muscle: muscle,
            equipment: equipment,
            pattern: pattern,
            difficulty: difficulty,
            includeSecondaryMuscles: includeSecondaryMuscles
        )
    }

    /// Finds a single exercise by slug from the fetched catalogue.
    public func exercise(slug: String) async throws -> MoveKitExercise? {
        let catalog = try await fetchCatalog()
        return catalog.exercise(slug: slug)
    }

    /// Finds a single exercise by id from the fetched catalogue.
    public func exercise(id: String) async throws -> MoveKitExercise? {
        let catalog = try await fetchCatalog()
        return catalog.exercise(id: id)
    }

    /// Synchronously searches and filters an array of exercises by query, muscle, equipment,
    /// movement pattern, and difficulty.
    public func search(
        in exercises: [MoveKitExercise],
        query: String? = nil,
        muscle: String? = nil,
        equipment: String? = nil,
        pattern: String? = nil,
        difficulty: MoveKitDifficulty? = nil,
        includeSecondaryMuscles: Bool = true
    ) -> [MoveKitExercise] {
        Self.filterExercises(
            exercises,
            query: query,
            muscle: muscle,
            equipment: equipment,
            pattern: pattern,
            difficulty: difficulty,
            includeSecondaryMuscles: includeSecondaryMuscles
        )
    }

    internal static func filterExercises(
        _ exercises: [MoveKitExercise],
        query: String? = nil,
        muscle: String? = nil,
        equipment: String? = nil,
        pattern: String? = nil,
        difficulty: MoveKitDifficulty? = nil,
        includeSecondaryMuscles: Bool = true
    ) -> [MoveKitExercise] {
        let normalizedQuery = normalizeText(query)
        let queryTokens = normalizedQuery
            .map { $0.split(whereSeparator: { $0.isWhitespace }).map(String.init) } ?? []
        let normalizedMuscle = normalizeText(muscle)
        let normalizedEquipment = normalizeText(equipment)
        let normalizedPattern = normalizeText(pattern)

        var scoredMatches: [(exercise: MoveKitExercise, queryRank: Int, muscleRank: Int)] = []
        scoredMatches.reserveCapacity(exercises.count)

        for exercise in exercises {
            if let difficulty, exercise.difficulty != difficulty {
                continue
            }

            if let normalizedEquipment {
                let matchesEquipment = exercise.equipment.contains {
                    normalizeText($0) == normalizedEquipment
                }
                if !matchesEquipment {
                    continue
                }
            }

            if let normalizedPattern {
                let matchesPattern = exercise.movementPattern.contains {
                    normalizeText($0) == normalizedPattern
                }
                if !matchesPattern {
                    continue
                }
            }

            var muscleRank = 0
            if let normalizedMuscle {
                let matchesPrimary = exercise.primaryMuscles.contains {
                    normalizeText($0) == normalizedMuscle
                }
                let matchesSecondary = includeSecondaryMuscles && exercise.secondaryMuscles.contains {
                    normalizeText($0) == normalizedMuscle
                }
                if matchesPrimary {
                    muscleRank = 0
                } else if matchesSecondary {
                    muscleRank = 1
                } else {
                    continue
                }
            }

            let queryRank: Int
            if let normalizedQuery {
                guard let rank = matchRank(
                    for: exercise,
                    normalizedQuery: normalizedQuery,
                    tokens: queryTokens
                ) else {
                    continue
                }
                queryRank = rank
            } else {
                queryRank = 0
            }

            scoredMatches.append((exercise: exercise, queryRank: queryRank, muscleRank: muscleRank))
        }

        if normalizedQuery != nil || normalizedMuscle != nil {
            scoredMatches.sort { lhs, rhs in
                if lhs.queryRank != rhs.queryRank {
                    return lhs.queryRank < rhs.queryRank
                }
                if lhs.muscleRank != rhs.muscleRank {
                    return lhs.muscleRank < rhs.muscleRank
                }
                return lhs.exercise.name.localizedCaseInsensitiveCompare(rhs.exercise.name) == .orderedAscending
            }
        }

        return scoredMatches.map(\.exercise)
    }

    private static func matchRank(
        for exercise: MoveKitExercise,
        normalizedQuery: String,
        tokens: [String]
    ) -> Int? {
        let name = normalizeNonEmpty(exercise.name)
        let slug = normalizeNonEmpty(exercise.slug)
        let spacedSlug = slug.replacingOccurrences(of: "-", with: " ")
        let aliases = exercise.aliases.map(normalizeNonEmpty)

        if name == normalizedQuery || slug == normalizedQuery || spacedSlug == normalizedQuery || aliases.contains(normalizedQuery) {
            return 0
        }

        if name.hasPrefix(normalizedQuery)
            || slug.hasPrefix(normalizedQuery)
            || spacedSlug.hasPrefix(normalizedQuery)
            || aliases.contains(where: { $0.hasPrefix(normalizedQuery) }) {
            return 1
        }

        if name.contains(normalizedQuery)
            || slug.contains(normalizedQuery)
            || spacedSlug.contains(normalizedQuery)
            || aliases.contains(where: { $0.contains(normalizedQuery) }) {
            return 2
        }

        if tokens.count > 1 {
            let haystack = ([name, slug, spacedSlug] + aliases).joined(separator: " ")
            if tokens.allSatisfy({ haystack.contains($0) }) {
                return 3
            }
        }

        return nil
    }

    private static func normalizeText(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = normalizeNonEmpty(value)
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizeNonEmpty(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }

    private func fetchData(from url: URL) async throws -> (Data, URLResponse) {
        #if canImport(FoundationNetworking)
        return try await withCheckedThrowingContinuation { continuation in
            let task = session.dataTask(with: url) { data, response, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let data, let response {
                    continuation.resume(returning: (data, response))
                } else {
                    continuation.resume(throwing: MoveKitError.invalidResponse)
                }
            }
            task.resume()
        }
        #else
        return try await session.data(from: url)
        #endif
    }
}

private actor CatalogCache {
    private var catalog: MoveKitCatalog?

    func get() -> MoveKitCatalog? {
        catalog
    }

    func set(_ value: MoveKitCatalog?) {
        catalog = value
    }
}

/// Resolves exercise video and poster URLs for `.preview`, `.local`, or `.hosted` modes
/// so switching from development previews to paid assets is a one-line change.
public struct ExerciseMediaResolver: Sendable, Hashable {
    public static let defaultPreviewsOrigin = URL(string: "https://previews.movekit.com")!

    public let mode: MoveKitMediaMode
    public let previewsOrigin: URL

    private let exercisesBySlug: [String: MoveKitExercise]
    private let exercisesByID: [String: MoveKitExercise]

    /// Creates a media resolver for the given mode and optional catalogue index.
    public init(
        mode: MoveKitMediaMode = .preview,
        catalog: MoveKitCatalog? = nil,
        previewsOrigin: URL = ExerciseMediaResolver.defaultPreviewsOrigin
    ) {
        self.init(
            mode: mode,
            exercises: catalog?.exercises ?? [],
            previewsOrigin: previewsOrigin
        )
    }

    /// Creates a media resolver indexed over an array of exercises.
    public init(
        mode: MoveKitMediaMode = .preview,
        exercises: [MoveKitExercise],
        previewsOrigin: URL = ExerciseMediaResolver.defaultPreviewsOrigin
    ) {
        self.mode = mode
        self.previewsOrigin = previewsOrigin

        var bySlug: [String: MoveKitExercise] = [:]
        var byID: [String: MoveKitExercise] = [:]
        bySlug.reserveCapacity(exercises.count)
        byID.reserveCapacity(exercises.count)

        for exercise in exercises {
            bySlug[exercise.slug.lowercased()] = exercise
            byID[exercise.id] = exercise
        }
        self.exercisesBySlug = bySlug
        self.exercisesByID = byID
    }

    /// Resolves `(videoURL, posterURL)` for a decoded `MoveKitExercise`.
    public func resolve(_ exercise: MoveKitExercise) -> (videoURL: URL, posterURL: URL?) {
        switch mode {
        case .preview:
            return (videoURL: exercise.preview, posterURL: exercise.poster)

        case .local(let directory):
            let videoURL: URL
            if let videoFile = exercise.videoFile, !videoFile.isEmpty {
                videoURL = Self.appendingRelativePath(videoFile, to: directory)
            } else {
                videoURL = directory.appendingPathComponent("\(exercise.slug).mp4")
            }

            let posterURL: URL
            if let posterFile = exercise.posterFile, !posterFile.isEmpty {
                posterURL = Self.appendingRelativePath(posterFile, to: directory)
            } else {
                posterURL = directory.appendingPathComponent("\(exercise.slug).png")
            }

            return (videoURL: videoURL, posterURL: posterURL)

        case .hosted(let baseURL):
            let videoURL: URL
            if let videoFile = exercise.videoFile, !videoFile.isEmpty {
                videoURL = Self.appendingRelativePath(videoFile, to: baseURL)
            } else {
                videoURL = baseURL.appendingPathComponent("\(exercise.slug).mp4")
            }

            let posterURL: URL
            if let posterFile = exercise.posterFile, !posterFile.isEmpty {
                posterURL = Self.appendingRelativePath(posterFile, to: baseURL)
            } else {
                posterURL = baseURL.appendingPathComponent("\(exercise.slug).png")
            }

            return (videoURL: videoURL, posterURL: posterURL)
        }
    }

    /// Resolves `(videoURL, posterURL)` by exercise slug.
    ///
    /// If the resolver was initialized with a catalogue containing `slug`, its record is used.
    /// Otherwise deterministic URLs are constructed for the configured `mode`.
    public func resolve(slug: String) -> (videoURL: URL, posterURL: URL?) {
        let cleanSlug = slug.trimmingCharacters(in: .whitespacesAndNewlines)
        if let exercise = exercisesBySlug[cleanSlug.lowercased()] {
            return resolve(exercise)
        }

        switch mode {
        case .preview:
            let base = previewsOrigin
                .appendingPathComponent("exercises")
                .appendingPathComponent(cleanSlug)
            return (
                videoURL: base.appendingPathComponent("video.mp4"),
                posterURL: base.appendingPathComponent("poster-thumb.webp")
            )

        case .local(let directory):
            return (
                videoURL: directory.appendingPathComponent("\(cleanSlug).mp4"),
                posterURL: directory.appendingPathComponent("\(cleanSlug).png")
            )

        case .hosted(let baseURL):
            return (
                videoURL: baseURL.appendingPathComponent("\(cleanSlug).mp4"),
                posterURL: baseURL.appendingPathComponent("\(cleanSlug).png")
            )
        }
    }

    /// Resolves `(videoURL, posterURL)` by exercise id when initialized with a catalogue.
    public func resolve(id: String) -> (videoURL: URL, posterURL: URL?)? {
        let cleanID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let exercise = exercisesByID[cleanID] else {
            return nil
        }
        return resolve(exercise)
    }

    private static func appendingRelativePath(_ relativePath: String, to baseURL: URL) -> URL {
        let normalized = relativePath.replacingOccurrences(of: "\\", with: "/")
        let components = normalized
            .split(separator: "/")
            .map(String.init)
            .filter { !$0.isEmpty && $0 != "." }

        return components.reduce(baseURL) { partial, segment in
            partial.appendingPathComponent(segment)
        }
    }
}
