import Foundation

actor PersistenceStore {
    static let shared = PersistenceStore()

    private let baseDirectory: URL
    private let stateFileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        baseDirectory = appSupport.appendingPathComponent("goroIPTV", isDirectory: true)
        stateFileURL = baseDirectory.appendingPathComponent("state.json")
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    func loadState() -> PersistedState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: stateFileURL),
              let decoded = try? decoder.decode(PersistedState.self, from: data) else {
            return PersistedState()
        }
        return decoded
    }

    func saveState(_ state: PersistedState) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: stateFileURL, options: .atomic)
    }

    func loadCatalog(serverId: UUID) -> CachedServerCatalog? {
        let url = catalogURL(serverId: serverId)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let catalog = try? decoder.decode(CachedServerCatalog.self, from: data) else {
            return nil
        }
        return catalog
    }

    func saveCatalog(_ catalog: CachedServerCatalog) {
        let url = catalogURL(serverId: catalog.serverId)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(catalog) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func deleteCatalog(serverId: UUID) {
        let url = catalogURL(serverId: serverId)
        try? FileManager.default.removeItem(at: url)
    }

    private func catalogURL(serverId: UUID) -> URL {
        baseDirectory.appendingPathComponent("catalog_\(serverId.uuidString).json")
    }
}
