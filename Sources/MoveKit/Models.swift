import Foundation

/// Difficulty tier for a MoveKit exercise.
public enum MoveKitDifficulty: String, Codable, Sendable, Hashable, CaseIterable {
    case beginner
    case intermediate
    case advanced

    /// Human-readable display label for UI badges and filters.
    public var displayName: String {
        switch self {
        case .beginner:
            return "Beginner"
        case .intermediate:
            return "Intermediate"
        case .advanced:
            return "Advanced"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard let value = MoveKitDifficulty(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported MoveKitDifficulty value: \(raw)"
            )
        }
        self = value
    }
}

/// License metadata attached to the public MoveKit catalogue JSON.
public struct MoveKitCatalogLicense: Codable, Sendable, Hashable {
    public let name: String
    public let url: URL
    public let attribution: String
    public let note: String

    public init(
        name: String,
        url: URL,
        attribution: String,
        note: String
    ) {
        self.name = name
        self.url = url
        self.attribution = attribution
        self.note = note
    }
}

/// Top-level catalogue payload returned by `https://movekit.com/catalog.json`
/// and `movekit-dev/exercise-database`.
public struct MoveKitCatalog: Codable, Sendable, Hashable {
    public let count: Int
    public let exercises: [MoveKitExercise]
    public let license: MoveKitCatalogLicense?
    public let about: String?
    public let source: URL?

    public init(
        count: Int? = nil,
        exercises: [MoveKitExercise],
        license: MoveKitCatalogLicense? = nil,
        about: String? = nil,
        source: URL? = nil
    ) {
        self.count = count ?? exercises.count
        self.exercises = exercises
        self.license = license
        self.about = about
        self.source = source
    }

    /// Sorted list of all unique muscles (primary and secondary) present in this catalogue.
    public var allMuscles: [String] {
        var muscles = Set<String>()
        for exercise in exercises {
            muscles.formUnion(exercise.primaryMuscles)
            muscles.formUnion(exercise.secondaryMuscles)
        }
        return muscles.sorted()
    }

    /// Sorted list of all unique equipment types present in this catalogue.
    public var allEquipment: [String] {
        var items = Set<String>()
        for exercise in exercises {
            items.formUnion(exercise.equipment)
        }
        return items.sorted()
    }

    /// Sorted list of all unique movement patterns present in this catalogue.
    public var allMovementPatterns: [String] {
        var patterns = Set<String>()
        for exercise in exercises {
            patterns.formUnion(exercise.movementPattern)
        }
        return patterns.sorted()
    }

    /// Returns the first exercise matching `slug` (case-insensitive).
    public func exercise(slug: String) -> MoveKitExercise? {
        let normalized = slug.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return nil }
        return exercises.first { $0.slug.lowercased() == normalized }
    }

    /// Returns the first exercise matching `id`.
    public func exercise(id: String) -> MoveKitExercise? {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return exercises.first { $0.id == trimmed }
    }

    /// Searches and filters exercises inside this catalogue.
    public func search(
        query: String? = nil,
        muscle: String? = nil,
        equipment: String? = nil,
        pattern: String? = nil,
        difficulty: MoveKitDifficulty? = nil,
        includeSecondaryMuscles: Bool = true
    ) -> [MoveKitExercise] {
        MoveKitClient.filterExercises(
            exercises,
            query: query,
            muscle: muscle,
            equipment: equipment,
            pattern: pattern,
            difficulty: difficulty,
            includeSecondaryMuscles: includeSecondaryMuscles
        )
    }
}

/// Single exercise record matching the schema of `https://movekit.com/catalog.json`.
public struct MoveKitExercise: Codable, Sendable, Identifiable, Hashable {
    public let id: String
    public let slug: String
    public let name: String
    public let aliases: [String]
    public let primaryMuscles: [String]
    public let secondaryMuscles: [String]
    public let equipment: [String]
    public let implementsNeeded: Int?
    public let movementPattern: [String]
    public let difficulty: MoveKitDifficulty
    public let durationSeconds: Double
    public let packs: [String]
    public let url: URL
    public let poster: URL
    public let preview: URL

    /// Optional relative video path when loading records from a paid pack or local import.
    public let videoFile: String?

    /// Optional relative poster path when loading records from a paid pack or local import.
    public let posterFile: String?

    public init(
        id: String,
        slug: String,
        name: String,
        aliases: [String] = [],
        primaryMuscles: [String],
        secondaryMuscles: [String] = [],
        equipment: [String],
        implementsNeeded: Int? = nil,
        movementPattern: [String],
        difficulty: MoveKitDifficulty,
        durationSeconds: Double,
        packs: [String] = [],
        url: URL,
        poster: URL,
        preview: URL,
        videoFile: String? = nil,
        posterFile: String? = nil
    ) {
        self.id = id
        self.slug = slug
        self.name = name
        self.aliases = aliases
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.implementsNeeded = implementsNeeded
        self.movementPattern = movementPattern
        self.difficulty = difficulty
        self.durationSeconds = durationSeconds
        self.packs = packs
        self.url = url
        self.poster = poster
        self.preview = preview
        self.videoFile = videoFile
        self.posterFile = posterFile
    }

    /// Combined primary and secondary muscle groups targeted by this exercise.
    public var allMuscles: [String] {
        primaryMuscles + secondaryMuscles
    }
}

/// Controls where exercise video and poster URLs resolve from.
///
/// Use `.preview` during local development, staging, and evaluation.
/// Switch to `.local(directory:)` for self-hosted paid pack assets or
/// `.hosted(baseURL:)` for MoveKit Hosted or your own CDN before shipping.
public enum MoveKitMediaMode: Codable, Sendable, Hashable {
    /// Watermarked previews on `previews.movekit.com` for local development, staging, and evaluation only.
    case preview
    /// Clean unwatermarked H.264 MP4 clips and posters stored in a local directory or app bundle folder.
    case local(directory: URL)
    /// Clean unwatermarked H.264 MP4 clips and posters served from a hosted base URL or CDN.
    case hosted(baseURL: URL)
}

/// Errors thrown by `MoveKitClient`.
public enum MoveKitError: Error, LocalizedError, Sendable, Equatable {
    case invalidResponse
    case httpStatus(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "MoveKit received a non-HTTP response."
        case .httpStatus(let code):
            return "MoveKit catalogue request failed with HTTP status \(code)."
        }
    }
}
