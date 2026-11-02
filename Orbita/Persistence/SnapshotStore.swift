import Foundation
import OrbitaEngine

/// Persists the whole `FinancialSnapshot` as one JSON file in Application Support.
///
/// Deliberately simple for the prototype: the engine's value types are already
/// `Codable`, there is no migration story to maintain, and a corrupt or old
/// file is simply ignored (the app falls back to demo data).
struct SnapshotStore {
    /// v2: shared groups (F05). Older files are ignored and demo data is loaded.
    static let currentVersion = 2

    private struct Envelope: Codable {
        var version: Int
        var snapshot: FinancialSnapshot
    }

    let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let directory = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Orbita", isDirectory: true)
            self.fileURL = directory.appendingPathComponent("snapshot.json")
        }
    }

    func load() -> FinancialSnapshot? {
        guard let data = try? Data(contentsOf: fileURL),
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              envelope.version == Self.currentVersion
        else { return nil }
        return envelope.snapshot
    }

    func save(_ snapshot: FinancialSnapshot) {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(Envelope(version: Self.currentVersion, snapshot: snapshot))
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            assertionFailure("Failed to save snapshot: \(error)")
        }
    }

    func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
