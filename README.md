# MoveKit Swift

Zero-dependency SwiftPM package for [MoveKit](https://movekit.com/?utm_source=github&utm_medium=readme&utm_campaign=movekit-swift), a library of <!-- movekit:count -->708<!-- /movekit:count --> loopable 3D exercise animations across <!-- movekit:muscles -->16<!-- /movekit:muscles --> muscles and <!-- movekit:equipment -->29<!-- /movekit:equipment --> equipment types.

Built for SwiftUI and Apple platforms (iOS 15+, macOS 13+, watchOS 8+, tvOS 15+) with typed `Codable` + `Sendable` models for `movekit.com/catalog.json`, a keyless async/await catalogue loader and search engine, a one-line media resolver (`.preview`, `.local`, `.hosted`), and a muted `AVQueuePlayer` + `AVPlayerLooper` SwiftUI player.

<p align="center">
  <a href="https://movekit.com/library?utm_source=github&utm_medium=readme&utm_campaign=movekit-swift">
    <img src="https://raw.githubusercontent.com/movekit-dev/movekit/main/assets/movekit-preview.gif?v=2" alt="MoveKit 3D exercise animations: Barbell Bench Press, Dumbbell Goblet Squat, Cable Row, and Kettlebell Swing" width="100%" />
  </a>
</p>

<p align="center">
  <em><!-- movekit:count -->708<!-- /movekit:count --> exercises, <!-- movekit:muscles -->16<!-- /movekit:muscles --> muscles, <!-- movekit:equipment -->29<!-- /movekit:equipment --> equipment types, <!-- movekit:patterns -->14<!-- /movekit:patterns --> movement patterns. Watermarked previews on <code>previews.movekit.com</code> are for development, staging, and evaluation only; clean unwatermarked H.264 MP4 clips and exact first-frame posters ship via MoveKit.</em>
</p>

[Docs](https://movekit.com/docs?utm_source=github&utm_medium=readme&utm_campaign=movekit-swift) | [Browse all exercises](https://movekit.com/library?utm_source=github&utm_medium=readme&utm_campaign=movekit-swift) | [Live JSON catalogue](https://movekit.com/catalog.json) | [Open exercise database](https://github.com/movekit-dev/exercise-database) | [TypeScript SDK & CLI](https://github.com/movekit-dev/movekit)

## Installation

### Swift Package Manager (`Package.swift`)

```swift
dependencies: [
    .package(url: "https://github.com/movekit-dev/movekit-swift.git", from: "1.0.0")
]
```

Then add `"MoveKit"` to your target dependencies:

```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "MoveKit", package: "movekit-swift")
    ]
)
```

### Xcode

In Xcode, choose **File > Add Package Dependencies...** and enter:

```text
https://github.com/movekit-dev/movekit-swift.git
```

## Quick Start

### 1. Load and search all <!-- movekit:count -->708<!-- /movekit:count --> exercises (no API key)

```swift
import MoveKit

let client = MoveKitClient()
let catalog = try await client.fetchCatalog()

// Search by name, alias, slug, muscle, equipment, movement pattern, or difficulty
let rows = catalog.search(
    query: "One-Arm DB Row",
    muscle: "Back",
    equipment: "Dumbbell",
    difficulty: .beginner
)

let benchPress = catalog.exercise(slug: "barbell-bench-press")
```

### 2. Play loopable 3D exercise clips in SwiftUI

`MoveKitLoopingPlayer` wraps `AVQueuePlayer` + `AVPlayerLooper` on both iOS (`UIViewRepresentable`) and macOS (`NSViewRepresentable`). It stays muted by default, mixes with background workout music via `.ambient` audio session on iOS/tvOS/visionOS, disables display sleep prevention, and falls back to the poster image when Reduce Motion is enabled.

```swift
import SwiftUI
import MoveKit

struct ExerciseCardView: View {
    let exercise: MoveKitExercise
    let resolver: ExerciseMediaResolver

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MoveKitLoopingPlayer(exercise: exercise, resolver: resolver)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(exercise.name)
                .font(.headline)

            Text(exercise.primaryMuscles.joined(separator: ", "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}
```

### 3. Switch from dev previews to paid assets in one line

Build against free watermarked previews during local development and staging, then flip `MoveKitMediaMode` to `.local(directory:)` (for bundled paid pack assets) or `.hosted(baseURL:)` (for your own CDN or object storage) with zero changes to your SwiftUI views:

```swift
// Local development, staging, and evaluation only (watermarked previews)
let devResolver = ExerciseMediaResolver(mode: .preview, catalog: catalog)

// Self-hosted paid pack clips bundled or downloaded to a local directory
let localResolver = ExerciseMediaResolver(
    mode: .local(directory: Bundle.main.resourceURL!.appendingPathComponent("MoveKitAssets")),
    catalog: catalog
)

// Clean H.264 MP4s and posters hosted on your own CDN or object storage
let hostedResolver = ExerciseMediaResolver(
    mode: .hosted(baseURL: URL(string: "https://cdn.yourapp.com/movekit")!),
    catalog: catalog
)

let media = hostedResolver.resolve(exercise)
// media.videoURL -> https://cdn.yourapp.com/movekit/barbell-bench-press.mp4
// media.posterURL -> https://cdn.yourapp.com/movekit/barbell-bench-press.png
```

## Pairing with `MuscleMap`

Building an interactive body-part picker or workout summary screen? Pair `MoveKit` with [`melihcolpan/MuscleMap`](https://github.com/melihcolpan/MuscleMap) on Swift Package Index. `MuscleMap` renders interactive SVG front/back anatomy diagrams in SwiftUI, while `MoveKit` supplies the <!-- movekit:count -->708<!-- /movekit:count -->-exercise database, muscle taxonomy, and looping 3D MP4 player:

```swift
import SwiftUI
import MoveKit
import MuscleMap

struct MuscleExercisePickerView: View {
    let catalog: MoveKitCatalog
    let resolver: ExerciseMediaResolver
    @State private var selectedMuscle = "Chest"

    var body: some View {
        VStack(spacing: 16) {
            BodyView(gender: .male, side: .front)
                .onMuscleSelected { muscle, _ in
                    selectedMuscle = moveKitMuscleName(for: muscle.displayName)
                }
                .frame(height: 260)

            List(catalog.search(muscle: selectedMuscle)) { exercise in
                HStack(spacing: 12) {
                    MoveKitLoopingPlayer(exercise: exercise, resolver: resolver)
                        .frame(width: 96, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text(exercise.name)
                }
            }
        }
    }

    private func moveKitMuscleName(for label: String) -> String {
        switch label.lowercased() {
        case "abs", "obliques": return "Core"
        case "lats", "upper back": return "Back"
        case "deltoids", "front delts", "side delts", "rear delts": return "Shoulders"
        case "traps": return "Trapezius"
        default: return label
        }
    }
}
```

## Free vs Paid

| | Free (`catalog.json` + `MoveKit` SwiftPM) | Paid Packs (one-time) |
| --- | --- | --- |
| **Exercise metadata** | All <!-- movekit:count -->708<!-- /movekit:count --> exercises (CC BY 4.0 data, free for commercial apps) | All owned exercises + audited coaching cues (JSON & CSV) |
| **3D MP4 videos & posters** | Watermarked previews on `previews.movekit.com` (dev, staging, and evaluation only) | Clean unwatermarked high-resolution H.264 MP4s + exact first-frame PNG posters + print posters (self-host offline or on your own CDN) |
| **Pricing** | US$0 | Individual clips US$<!-- movekit:price-clip -->4.99<!-- /movekit:price-clip -->; Starter Pack (<!-- movekit:pack-starter -->176<!-- /movekit:pack-starter -->) US$<!-- movekit:price-starter -->199<!-- /movekit:price-starter -->, Home Pack (<!-- movekit:pack-home -->389<!-- /movekit:pack-home -->) US$<!-- movekit:price-home -->269<!-- /movekit:price-home -->, Gym Pack (<!-- movekit:pack-gym -->482<!-- /movekit:pack-gym -->) US$<!-- movekit:price-gym -->329<!-- /movekit:price-gym -->, Complete Pack (<!-- movekit:pack-complete -->708<!-- /movekit:pack-complete -->) US$<!-- movekit:price-complete -->399<!-- /movekit:price-complete --> (localized by country; API included; 12 months of qualifying new releases) |
| **Media mode** | `.preview` | `.local(directory:)` or `.hosted(baseURL:)` (your own CDN) |

## Requirements

- Swift 5.9+
- iOS 15.0+, macOS 13.0+, watchOS 8.0+, tvOS 15.0+
- Zero external dependencies (`Foundation`, plus `AVFoundation` and `SwiftUI` for `MoveKitLoopingPlayer` on iOS, macOS, tvOS, and visionOS)

## License

- **Swift package source code:** [MIT License](./LICENSE).
- **Public catalogue metadata (`https://movekit.com/catalog.json`):** CC BY 4.0 data only (`MoveKit, https://movekit.com`).
- **MoveKit 3D videos, posters, and licensed exercise copy:** Governed by the [MoveKit License Agreement](https://movekit.com/license), not MIT or CC BY. No attribution is required for paid licensed clips; raw media may not be redistributed or used to train AI models. Watermarked previews on `previews.movekit.com` are for local development, staging, and evaluation only.
