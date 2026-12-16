import Foundation
import Observation

private struct CatalogAdultIndex: Sendable {
    let liveCategoryIds: Set<String>
    let vodCategoryIds: Set<String>
    let seriesCategoryIds: Set<String>
    let liveStreamIds: Set<Int>
    let vodStreamIds: Set<Int>
    let seriesIds: Set<Int>

    nonisolated static func build(
        liveCategories: [XtreamCategory],
        liveStreams: [LiveStream],
        vodCategories: [XtreamCategory],
        vodStreams: [VODStream],
        seriesCategories: [XtreamCategory],
        seriesItems: [SeriesItem]
    ) -> CatalogAdultIndex {
        let liveCatIds = Set(
            liveCategories.filter { ParentalControlFilter.isAdultText($0.categoryName) }.map(\.categoryId)
        )
        let vodCatIds = Set(
            vodCategories.filter { ParentalControlFilter.isAdultText($0.categoryName) }.map(\.categoryId)
        )
        let seriesCatIds = Set(
            seriesCategories.filter { ParentalControlFilter.isAdultText($0.categoryName) }.map(\.categoryId)
        )

        var adultLiveIds = Set<Int>()
        for item in liveStreams {
            if item.isAdult || liveCatIds.contains(item.categoryId) || ParentalControlFilter.isAdultText(item.name) {
                adultLiveIds.insert(item.streamId)
            }
        }

        var adultVodIds = Set<Int>()
        for item in vodStreams {
            if item.isAdult || vodCatIds.contains(item.categoryId) || ParentalControlFilter.isAdultText(item.name) {
                adultVodIds.insert(item.streamId)
            }
        }

        var adultSeriesIds = Set<Int>()
        for item in seriesItems {
            if item.isAdult
                || seriesCatIds.contains(item.categoryId)
                || ParentalControlFilter.isAdultText(item.name)
                || ParentalControlFilter.isAdultText(item.genre) {
                adultSeriesIds.insert(item.seriesId)
            }
        }

        return CatalogAdultIndex(
            liveCategoryIds: liveCatIds,
            vodCategoryIds: vodCatIds,
            seriesCategoryIds: seriesCatIds,
            liveStreamIds: adultLiveIds,
            vodStreamIds: adultVodIds,
            seriesIds: adultSeriesIds
        )
    }
}

@MainActor
@Observable
final class AppState {
    var hasLoadedStore = false
    var hasCompletedOnboarding = false

    var profiles: [UserProfile] = []
    var activeProfileId: UUID?

    var servers: [XtreamServer] = []
    var activeServerId: UUID?

    var settings = AppSettings()
    var profileDataById: [String: ProfileData] = [:]

    // Catalog for active server
    var liveCategories: [XtreamCategory] = []
    var liveStreams: [LiveStream] = []
    var vodCategories: [XtreamCategory] = []
    var vodStreams: [VODStream] = []
    var seriesCategories: [XtreamCategory] = []
    var seriesItems: [SeriesItem] = []

    // Pre-computed visibility & parental control caches (avoid O(N) string scans during SwiftUI body passes)
    private(set) var catalogVersion: Int = 0
    private(set) var adultLiveCategoryIds: Set<String> = []
    private(set) var adultVODCategoryIds: Set<String> = []
    private(set) var adultSeriesCategoryIds: Set<String> = []
    private(set) var adultLiveStreamIds: Set<Int> = []
    private(set) var adultVODStreamIds: Set<Int> = []
    private(set) var adultSeriesIds: Set<Int> = []
    private(set) var hiddenAdultContentCount: Int = 0

    private(set) var visibleLiveCategories: [XtreamCategory] = []
    private(set) var visibleVODCategories: [XtreamCategory] = []
    private(set) var visibleSeriesCategories: [XtreamCategory] = []
    private(set) var visibleLiveStreams: [LiveStream] = []
    private(set) var visibleVODStreams: [VODStream] = []
    private(set) var visibleSeriesItems: [SeriesItem] = []
    private(set) var favouriteChannels: [LiveStream] = []
    private(set) var cachedRecentMovies: [VODStream] = []
    private(set) var cachedRecentSeries: [SeriesItem] = []
    private(set) var cachedTopRatedSeries: [SeriesItem] = []

    // Sync & UI status
    var isSyncing = false
    var syncError: String?
    var isCheckingStreams = false
    var checkedStreamStatus: [Int: Bool] = [:]
    var activePlayback: PlaybackItem?
    var activeLiveChannelQueue: [LiveStream] = []
    var activeLiveCategoryTitle: String = ""
    var isIPadSidebarVisible: Bool = true

    private let api = XtreamAPIClient.shared
    private let store = PersistenceStore.shared

    var language: AppLanguage {
        settings.language
    }

    func t(_ key: L10nKey) -> String {
        L10n.string(key, lang: settings.language)
    }

    var activeProfile: UserProfile {
        if let activeProfileId, let found = profiles.first(where: { $0.id == activeProfileId }) {
            return found
        }
        return profiles.first ?? UserProfile(name: "Main", avatarColorHex: "E5484D")
    }

    var activeServer: XtreamServer? {
        if let activeServerId, let found = servers.first(where: { $0.id == activeServerId }) {
            return found
        }
        return servers.first
    }

    var currentProfileData: ProfileData {
        let key = activeProfile.id.uuidString
        return profileDataById[key] ?? ProfileData()
    }

    private func updateCurrentProfileData(_ mutate: (inout ProfileData) -> Void) {
        let key = activeProfile.id.uuidString
        var data = profileDataById[key] ?? ProfileData()
        mutate(&data)
        profileDataById[key] = data
        persistState()
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        guard !hasLoadedStore else { return }
        let loaded = await store.loadState()
        hasCompletedOnboarding = loaded.hasCompletedOnboarding
        profiles = loaded.profiles
        activeProfileId = loaded.activeProfileId ?? loaded.profiles.first?.id
        servers = loaded.servers
        activeServerId = loaded.activeServerId ?? loaded.servers.first?.id
        settings = loaded.settings
        profileDataById = loaded.profileDataById
        for key in profileDataById.keys {
            profileDataById[key]?.watchHistoryLog.removeAll { $0.kind == .live }
        }
        hasLoadedStore = true

        if let server = activeServer {
            if let cached = await store.loadCatalog(serverId: server.id) {
                await applyCatalog(cached)
            }
            if liveStreams.isEmpty && vodStreams.isEmpty && seriesItems.isEmpty {
                await syncActiveServer()
            }
        }
    }

    func persistState() {
        let snapshot = PersistedState(
            hasCompletedOnboarding: hasCompletedOnboarding,
            profiles: profiles,
            activeProfileId: activeProfileId,
            servers: servers,
            activeServerId: activeServerId,
            settings: settings,
            profileDataById: profileDataById
        )
        Task {
            await store.saveState(snapshot)
        }
    }

    // MARK: - Onboarding & Profiles

    func completeOnboarding(profileName: String, avatarColorHex: String, server: XtreamServer?) async {
        let trimmed = profileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "Main" : trimmed
        let profile = UserProfile(name: finalName, avatarColorHex: avatarColorHex)
        profiles = [profile]
        activeProfileId = profile.id
        profileDataById[profile.id.uuidString] = ProfileData()

        if let server {
            servers = [server]
            activeServerId = server.id
        }
        hasCompletedOnboarding = true
        persistState()

        if activeServer != nil {
            await syncActiveServer()
        }
    }

    func createProfile(name: String, avatarColorHex: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let profile = UserProfile(name: trimmed, avatarColorHex: avatarColorHex)
        profiles.append(profile)
        activeProfileId = profile.id
        profileDataById[profile.id.uuidString] = ProfileData()
        rebuildVisibleCollections()
        persistState()
    }

    func switchProfile(to profile: UserProfile) {
        activeProfileId = profile.id
        rebuildVisibleCollections()
        persistState()
    }

    func deleteProfile(_ profile: UserProfile) {
        guard profiles.count > 1 else { return }
        profiles.removeAll { $0.id == profile.id }
        profileDataById.removeValue(forKey: profile.id.uuidString)
        if activeProfileId == profile.id {
            activeProfileId = profiles.first?.id
        }
        rebuildVisibleCollections()
        persistState()
    }

    func setParentalControlEnabled(_ enabled: Bool) {
        settings.parentalControlEnabled = enabled
        rebuildVisibleCollections()
        persistState()
    }

    // MARK: - Servers & Sync

    func testServerConnection(name: String, url: String, username: String, password: String) async throws -> XtreamServer {
        var server = XtreamServer(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Xtream Server" : name.trimmingCharacters(in: .whitespacesAndNewlines),
            serverURL: url.trimmingCharacters(in: .whitespacesAndNewlines),
            username: username.trimmingCharacters(in: .whitespacesAndNewlines),
            password: password.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let auth = try await api.authenticate(server: server)
        server.userInfo = auth.userInfo
        return server
    }

    func addOrUpdateServer(_ server: XtreamServer, makeActive: Bool = true) async {
        if let idx = servers.firstIndex(where: { $0.id == server.id }) {
            servers[idx] = server
        } else {
            servers.append(server)
        }
        if makeActive || activeServerId == nil {
            activeServerId = server.id
            clearInMemoryCatalog()
        }
        persistState()
        if activeServerId == server.id {
            await syncActiveServer()
        }
    }

    func selectServer(_ server: XtreamServer) async {
        activeServerId = server.id
        checkedStreamStatus = [:]
        clearInMemoryCatalog()
        persistState()

        if let cached = await store.loadCatalog(serverId: server.id) {
            await applyCatalog(cached)
        } else {
            await syncActiveServer()
        }
    }

    func removeServer(_ server: XtreamServer) {
        servers.removeAll { $0.id == server.id }
        if activeServerId == server.id {
            activeServerId = servers.first?.id
            clearInMemoryCatalog()
        }
        persistState()
        Task {
            await store.deleteCatalog(serverId: server.id)
            if let next = activeServer {
                if let cached = await store.loadCatalog(serverId: next.id) {
                    await applyCatalog(cached)
                }
            }
        }
    }

    func syncActiveServer() async {
        guard let server = activeServer else { return }
        guard !isSyncing else { return }

        isSyncing = true
        syncError = nil
        defer { isSyncing = false }

        do {
            async let authReq = api.authenticate(server: server)
            async let liveCatReq = api.fetchLiveCategories(server: server)
            async let liveReq = api.fetchLiveStreams(server: server)
            async let vodCatReq = api.fetchVODCategories(server: server)
            async let vodReq = api.fetchVODStreams(server: server)
            async let seriesCatReq = api.fetchSeriesCategories(server: server)
            async let seriesReq = api.fetchSeries(server: server)

            let (auth, lCat, lStreams, vCat, vStreams, sCat, sItems) = try await (
                authReq, liveCatReq, liveReq, vodCatReq, vodReq, seriesCatReq, seriesReq
            )

            await applyCatalogAndRebuild(
                liveCategories: lCat,
                liveStreams: lStreams,
                vodCategories: vCat,
                vodStreams: vStreams,
                seriesCategories: sCat,
                seriesItems: sItems
            )

            if let idx = servers.firstIndex(where: { $0.id == server.id }) {
                servers[idx].userInfo = auth.userInfo
                servers[idx].lastSyncedAt = Date()
            }
            persistState()

            let catalog = CachedServerCatalog(
                serverId: server.id,
                syncedAt: Date(),
                liveCategories: lCat,
                liveStreams: lStreams,
                vodCategories: vCat,
                vodStreams: vStreams,
                seriesCategories: sCat,
                seriesItems: sItems
            )
            await store.saveCatalog(catalog)
        } catch {
            syncError = error.localizedDescription
        }
    }

    private func applyCatalog(_ catalog: CachedServerCatalog) async {
        await applyCatalogAndRebuild(
            liveCategories: catalog.liveCategories,
            liveStreams: catalog.liveStreams,
            vodCategories: catalog.vodCategories,
            vodStreams: catalog.vodStreams,
            seriesCategories: catalog.seriesCategories,
            seriesItems: catalog.seriesItems
        )
    }

    private func applyCatalogAndRebuild(
        liveCategories lCat: [XtreamCategory],
        liveStreams lStreams: [LiveStream],
        vodCategories vCat: [XtreamCategory],
        vodStreams vStreams: [VODStream],
        seriesCategories sCat: [XtreamCategory],
        seriesItems sItems: [SeriesItem]
    ) async {
        liveCategories = lCat
        liveStreams = lStreams
        vodCategories = vCat
        vodStreams = vStreams
        seriesCategories = sCat
        seriesItems = sItems

        let index = await Task.detached(priority: .userInitiated) {
            CatalogAdultIndex.build(
                liveCategories: lCat,
                liveStreams: lStreams,
                vodCategories: vCat,
                vodStreams: vStreams,
                seriesCategories: sCat,
                seriesItems: sItems
            )
        }.value

        adultLiveCategoryIds = index.liveCategoryIds
        adultVODCategoryIds = index.vodCategoryIds
        adultSeriesCategoryIds = index.seriesCategoryIds
        adultLiveStreamIds = index.liveStreamIds
        adultVODStreamIds = index.vodStreamIds
        adultSeriesIds = index.seriesIds

        rebuildVisibleCollections()
    }

    private func clearInMemoryCatalog() {
        liveCategories = []
        liveStreams = []
        vodCategories = []
        vodStreams = []
        seriesCategories = []
        seriesItems = []

        adultLiveCategoryIds = []
        adultVODCategoryIds = []
        adultSeriesCategoryIds = []
        adultLiveStreamIds = []
        adultVODStreamIds = []
        adultSeriesIds = []
        hiddenAdultContentCount = 0

        visibleLiveCategories = []
        visibleVODCategories = []
        visibleSeriesCategories = []
        visibleLiveStreams = []
        visibleVODStreams = []
        visibleSeriesItems = []
        favouriteChannels = []
        cachedRecentMovies = []
        cachedRecentSeries = []
        cachedTopRatedSeries = []
        catalogVersion += 1
    }

    // MARK: - Parental Control & Cached Collections

    func isBlockedByParentalControl(recent: RecentChannel) -> Bool {
        guard settings.parentalControlEnabled else { return false }
        return adultLiveCategoryIds.contains(recent.categoryId)
            || adultLiveStreamIds.contains(recent.streamId)
            || ParentalControlFilter.isAdultText(recent.name)
    }

    func isBlockedByParentalControl(progress: WatchProgress) -> Bool {
        guard settings.parentalControlEnabled else { return false }
        if ParentalControlFilter.isAdultText(progress.title) || ParentalControlFilter.isAdultText(progress.subtitle) {
            return true
        }
        switch progress.contentType {
        case .movie:
            return adultVODStreamIds.contains(progress.streamId)
        case .episode:
            if let sId = progress.seriesId {
                return adultSeriesIds.contains(sId)
            }
            return false
        }
    }

    func isBlockedByParentalControl(logEntry: WatchLogEntry) -> Bool {
        guard settings.parentalControlEnabled else { return false }
        if ParentalControlFilter.isAdultText(logEntry.title) || ParentalControlFilter.isAdultText(logEntry.subtitle) {
            return true
        }
        switch logEntry.kind {
        case .live:
            return adultLiveStreamIds.contains(logEntry.streamId)
        case .movie:
            return adultVODStreamIds.contains(logEntry.streamId)
        case .episode:
            if let sId = logEntry.seriesId {
                return adultSeriesIds.contains(sId)
            }
            return false
        }
    }

    func rebuildVisibleCollections() {
        let profileData = currentProfileData
        let hiddenLiveCats = profileData.hiddenLiveCategoryIds
        let hiddenMovieCats = profileData.hiddenMovieCategoryIds
        let hiddenSeriesCats = profileData.hiddenSeriesCategoryIds
        let hiddenChannels = profileData.hiddenChannelIds
        let favLiveIds = profileData.favoriteLiveIds
        let blockAdult = settings.parentalControlEnabled

        if blockAdult {
            hiddenAdultContentCount = adultLiveStreamIds.count + adultVODStreamIds.count + adultSeriesIds.count
            visibleLiveCategories = liveCategories.filter {
                !hiddenLiveCats.contains($0.categoryId) && !adultLiveCategoryIds.contains($0.categoryId)
            }
            visibleVODCategories = vodCategories.filter {
                !hiddenMovieCats.contains($0.categoryId) && !adultVODCategoryIds.contains($0.categoryId)
            }
            visibleSeriesCategories = seriesCategories.filter {
                !hiddenSeriesCats.contains($0.categoryId) && !adultSeriesCategoryIds.contains($0.categoryId)
            }
            visibleLiveStreams = liveStreams.filter {
                !hiddenLiveCats.contains($0.categoryId)
                    && !hiddenChannels.contains($0.streamId)
                    && !adultLiveStreamIds.contains($0.streamId)
            }
            visibleVODStreams = vodStreams.filter {
                !hiddenMovieCats.contains($0.categoryId) && !adultVODStreamIds.contains($0.streamId)
            }
            visibleSeriesItems = seriesItems.filter {
                !hiddenSeriesCats.contains($0.categoryId) && !adultSeriesIds.contains($0.seriesId)
            }
        } else {
            hiddenAdultContentCount = 0
            visibleLiveCategories = liveCategories.filter { !hiddenLiveCats.contains($0.categoryId) }
            visibleVODCategories = vodCategories.filter { !hiddenMovieCats.contains($0.categoryId) }
            visibleSeriesCategories = seriesCategories.filter { !hiddenSeriesCats.contains($0.categoryId) }
            visibleLiveStreams = liveStreams.filter {
                !hiddenLiveCats.contains($0.categoryId) && !hiddenChannels.contains($0.streamId)
            }
            visibleVODStreams = vodStreams.filter { !hiddenMovieCats.contains($0.categoryId) }
            visibleSeriesItems = seriesItems.filter { !hiddenSeriesCats.contains($0.categoryId) }
        }

        favouriteChannels = visibleLiveStreams.filter { favLiveIds.contains($0.streamId) }
        cachedRecentMovies = Array(visibleVODStreams.sorted(by: VODStream.compareNewest).deduplicatedById().prefix(15))
        cachedRecentSeries = Array(visibleSeriesItems.sorted(by: SeriesItem.compareNewest).deduplicatedById().prefix(15))
        cachedTopRatedSeries = Array(visibleSeriesItems.sorted(by: SeriesItem.compareRating).deduplicatedById().prefix(5))
        catalogVersion += 1
    }

    // MARK: - Favorites, Watched, Hidden, Progress

    func isFavoriteLive(_ streamId: Int) -> Bool {
        currentProfileData.favoriteLiveIds.contains(streamId)
    }

    func toggleFavoriteLive(_ streamId: Int) {
        updateCurrentProfileData { data in
            if data.favoriteLiveIds.contains(streamId) {
                data.favoriteLiveIds.remove(streamId)
            } else {
                data.favoriteLiveIds.insert(streamId)
            }
        }
        rebuildVisibleCollections()
    }

    func isFavoriteMovie(_ streamId: Int) -> Bool {
        currentProfileData.favoriteMovieIds.contains(streamId)
    }

    func toggleFavoriteMovie(_ streamId: Int) {
        updateCurrentProfileData { data in
            if data.favoriteMovieIds.contains(streamId) {
                data.favoriteMovieIds.remove(streamId)
            } else {
                data.favoriteMovieIds.insert(streamId)
            }
        }
    }

    func isWatchedMovie(_ streamId: Int) -> Bool {
        currentProfileData.watchedMovieIds.contains(streamId)
    }

    func toggleWatchedMovie(_ streamId: Int) {
        updateCurrentProfileData { data in
            if data.watchedMovieIds.contains(streamId) {
                data.watchedMovieIds.remove(streamId)
            } else {
                data.watchedMovieIds.insert(streamId)
            }
        }
    }

    func isFavoriteSeries(_ seriesId: Int) -> Bool {
        currentProfileData.favoriteSeriesIds.contains(seriesId)
    }

    func toggleFavoriteSeries(_ seriesId: Int) {
        updateCurrentProfileData { data in
            if data.favoriteSeriesIds.contains(seriesId) {
                data.favoriteSeriesIds.remove(seriesId)
            } else {
                data.favoriteSeriesIds.insert(seriesId)
            }
        }
    }

    func isWatchedEpisode(_ episodeId: String) -> Bool {
        currentProfileData.watchedEpisodeIds.contains(episodeId)
    }

    func toggleWatchedEpisode(_ episodeId: String) {
        updateCurrentProfileData { data in
            if data.watchedEpisodeIds.contains(episodeId) {
                data.watchedEpisodeIds.remove(episodeId)
            } else {
                data.watchedEpisodeIds.insert(episodeId)
            }
        }
    }

    func hideChannel(_ streamId: Int) {
        updateCurrentProfileData { data in
            data.hiddenChannelIds.insert(streamId)
        }
        rebuildVisibleCollections()
    }

    func restoreHiddenChannels() {
        updateCurrentProfileData { data in
            data.hiddenChannelIds.removeAll()
        }
        rebuildVisibleCollections()
    }

    func toggleCategoryHidden(kind: CategoryManageKind, categoryId: String) {
        updateCurrentProfileData { data in
            switch kind {
            case .live:
                if data.hiddenLiveCategoryIds.contains(categoryId) {
                    data.hiddenLiveCategoryIds.remove(categoryId)
                } else {
                    data.hiddenLiveCategoryIds.insert(categoryId)
                }
            case .movies:
                if data.hiddenMovieCategoryIds.contains(categoryId) {
                    data.hiddenMovieCategoryIds.remove(categoryId)
                } else {
                    data.hiddenMovieCategoryIds.insert(categoryId)
                }
            case .series:
                if data.hiddenSeriesCategoryIds.contains(categoryId) {
                    data.hiddenSeriesCategoryIds.remove(categoryId)
                } else {
                    data.hiddenSeriesCategoryIds.insert(categoryId)
                }
            }
        }
        rebuildVisibleCollections()
    }

    func setHiddenCategories(kind: CategoryManageKind, ids: Set<String>) {
        updateCurrentProfileData { data in
            switch kind {
            case .live: data.hiddenLiveCategoryIds = ids
            case .movies: data.hiddenMovieCategoryIds = ids
            case .series: data.hiddenSeriesCategoryIds = ids
            }
        }
        rebuildVisibleCollections()
    }

    func watchProgress(forMovie streamId: Int) -> WatchProgress? {
        currentProfileData.continueWatching.first { $0.id == "movie_\(streamId)" }
    }

    func watchProgress(forEpisode episodeId: String) -> WatchProgress? {
        currentProfileData.continueWatching.first { $0.id == "episode_\(episodeId)" }
    }

    func savedResumePosition(forId id: String) -> Double {
        if let cw = currentProfileData.continueWatching.first(where: { $0.id == id }), cw.positionSeconds >= 5 {
            return cw.positionSeconds
        }
        if let log = currentProfileData.watchHistoryLog.first(where: { $0.id == id }) {
            if log.durationSeconds > 10 && (log.positionSeconds / log.durationSeconds) >= 0.93 {
                return 0
            }
            return log.positionSeconds >= 5 ? log.positionSeconds : 0
        }
        return 0
    }

    func recordPlaybackProgress(item: PlaybackItem, position: Double, duration: Double) {
        guard !item.isLive, let contentType = item.contentType else { return }
        // Guard against overwriting an existing resume timestamp before initial seek/buffering finishes.
        if position < 3 && item.startPositionSeconds >= 5 {
            return
        }

        let existingLogDuration = currentProfileData.watchHistoryLog.first(where: { $0.id == item.id })?.durationSeconds ?? 0
        let existingCWDuration = currentProfileData.continueWatching.first(where: { $0.id == item.id })?.durationSeconds ?? 0
        let effectiveDuration = max(duration, max(existingLogDuration, existingCWDuration))

        // Require either meaningful duration (>10s) or at least 5s of playback so MKV streams still persist progress.
        guard effectiveDuration > 10 || position >= 5 else { return }

        let ratio = effectiveDuration > 10 ? (position / effectiveDuration) : 0

        updateCurrentProfileData { data in
            if let logIdx = data.watchHistoryLog.firstIndex(where: { $0.id == item.id }) {
                data.watchHistoryLog[logIdx].positionSeconds = position
                if effectiveDuration > 0 {
                    data.watchHistoryLog[logIdx].durationSeconds = effectiveDuration
                }
                data.watchHistoryLog[logIdx].watchedAt = Date()
            }

            data.continueWatching.removeAll { $0.id == item.id }
            if effectiveDuration > 10 && ratio >= 0.93 {
                if contentType == .movie {
                    data.watchedMovieIds.insert(item.streamId)
                } else if let epId = item.episodeId {
                    data.watchedEpisodeIds.insert(epId)
                }
            } else if position >= 5 {
                let entry = WatchProgress(
                    id: item.id,
                    contentType: contentType,
                    streamId: item.streamId,
                    seriesId: item.seriesId,
                    episodeId: item.episodeId,
                    title: item.title,
                    subtitle: item.subtitle,
                    posterURL: item.posterURL,
                    containerExtension: item.containerExtension,
                    positionSeconds: position,
                    durationSeconds: effectiveDuration,
                    updatedAt: Date()
                )
                data.continueWatching.insert(entry, at: 0)
                if data.continueWatching.count > 40 {
                    data.continueWatching = Array(data.continueWatching.prefix(40))
                }
            }
        }
    }

    func recordWatchLogStart(item: PlaybackItem) {
        guard !item.isLive else { return }
        let kind: WatchLogKind = (item.contentType == .episode) ? .episode : .movie

        updateCurrentProfileData { data in
            let existingDuration = data.watchHistoryLog.first(where: { $0.id == item.id })?.durationSeconds ?? 0
            data.watchHistoryLog.removeAll { $0.id == item.id }
            let entry = WatchLogEntry(
                id: item.id,
                kind: kind,
                streamId: item.streamId,
                seriesId: item.seriesId,
                episodeId: item.episodeId,
                title: item.title,
                subtitle: item.subtitle,
                posterURL: item.posterURL,
                containerExtension: item.containerExtension,
                watchedAt: Date(),
                positionSeconds: item.startPositionSeconds,
                durationSeconds: existingDuration
            )
            data.watchHistoryLog.insert(entry, at: 0)
            if data.watchHistoryLog.count > 100 {
                data.watchHistoryLog = Array(data.watchHistoryLog.prefix(100))
            }
        }
    }

    func removeWatchLogEntry(id: String) {
        updateCurrentProfileData { data in
            data.watchHistoryLog.removeAll { $0.id == id }
        }
    }

    func clearMovieHistory() {
        updateCurrentProfileData { data in
            data.watchedMovieIds.removeAll()
            data.continueWatching.removeAll { $0.contentType == .movie }
            data.watchHistoryLog.removeAll { $0.kind == .movie }
        }
    }

    func clearSeriesHistory() {
        updateCurrentProfileData { data in
            data.watchedEpisodeIds.removeAll()
            data.continueWatching.removeAll { $0.contentType == .episode }
            data.watchHistoryLog.removeAll { $0.kind == .episode }
        }
    }

    func clearRecentChannels() {
        updateCurrentProfileData { data in
            data.recentChannels.removeAll()
            data.watchHistoryLog.removeAll { $0.kind == .live }
        }
    }

    func clearAllHistory() {
        updateCurrentProfileData { data in
            data.watchedMovieIds.removeAll()
            data.watchedEpisodeIds.removeAll()
            data.continueWatching.removeAll()
            data.recentChannels.removeAll()
            data.watchHistoryLog.removeAll()
        }
    }

    // MARK: - Playback Launchers

    var currentLiveChannelIndex: Int? {
        guard let active = activePlayback, active.isLive else { return nil }
        return activeLiveChannelQueue.firstIndex(where: { $0.streamId == active.streamId })
    }

    func playLiveChannel(_ channel: LiveStream, inQueue queue: [LiveStream]? = nil, categoryTitle: String? = nil) {
        var resolvedQueue: [LiveStream]
        if let queue, !queue.isEmpty {
            resolvedQueue = queue.deduplicatedById()
        } else {
            let categoryChannels = visibleLiveStreams.filter { $0.categoryId == channel.categoryId }.deduplicatedById()
            resolvedQueue = categoryChannels.isEmpty ? visibleLiveStreams.deduplicatedById() : categoryChannels
        }
        if !resolvedQueue.contains(where: { $0.streamId == channel.streamId }) {
            resolvedQueue.insert(channel, at: 0)
        }
        activeLiveChannelQueue = resolvedQueue

        if let categoryTitle, !categoryTitle.isEmpty {
            activeLiveCategoryTitle = categoryTitle
        } else {
            activeLiveCategoryTitle = liveCategories.first(where: { $0.categoryId == channel.categoryId })?.categoryName
                ?? t(.allChannels)
        }

        switchLiveChannel(to: channel)
    }

    func switchLiveChannel(offset: Int) {
        let count = activeLiveChannelQueue.count
        guard count > 1 else { return }
        let currentIdx = currentLiveChannelIndex ?? 0
        let targetIdx = ((currentIdx + offset) % count + count) % count
        switchLiveChannel(to: activeLiveChannelQueue[targetIdx])
    }

    func switchLiveChannel(to channel: LiveStream) {
        guard let server = activeServer,
              let primaryURL = XtreamAPIClient.liveStreamURL(server: server, streamId: channel.streamId, extensionName: "m3u8") else {
            return
        }
        let fallbackURL = XtreamAPIClient.liveStreamURL(server: server, streamId: channel.streamId, extensionName: "ts")

        if settings.showRecentChannels {
            updateCurrentProfileData { data in
                data.recentChannels.removeAll { $0.streamId == channel.streamId }
                let recent = RecentChannel(
                    streamId: channel.streamId,
                    name: channel.name,
                    iconURL: channel.streamIcon,
                    categoryId: channel.categoryId,
                    watchedAt: Date()
                )
                data.recentChannels.insert(recent, at: 0)
                if data.recentChannels.count > 30 {
                    data.recentChannels = Array(data.recentChannels.prefix(30))
                }
            }
        }

        let item = PlaybackItem(
            id: "live_\(channel.streamId)",
            title: channel.name,
            subtitle: t(.liveBadge),
            url: primaryURL,
            fallbackURL: fallbackURL,
            isLive: true,
            posterURL: channel.streamIcon,
            startPositionSeconds: 0,
            contentType: nil,
            streamId: channel.streamId,
            seriesId: nil,
            episodeId: nil,
            containerExtension: "m3u8"
        )
        recordWatchLogStart(item: item)
        activePlayback = item
    }

    func playMovie(_ movie: VODStream, resume: Bool = true, overrideExtension: String? = nil) {
        let resolvedExt = (overrideExtension?.isEmpty == false ? overrideExtension : nil) ?? movie.containerExtension
        guard let server = activeServer,
              let url = XtreamAPIClient.vodStreamURL(
                server: server,
                streamId: movie.streamId,
                containerExtension: resolvedExt
              ) else {
            return
        }
        activeLiveChannelQueue = []
        activeLiveCategoryTitle = ""
        let start = resume ? savedResumePosition(forId: "movie_\(movie.streamId)") : 0
        let item = PlaybackItem(
            id: "movie_\(movie.streamId)",
            title: movie.name,
            subtitle: "",
            url: url,
            fallbackURL: nil,
            isLive: false,
            posterURL: movie.streamIcon,
            startPositionSeconds: start,
            contentType: .movie,
            streamId: movie.streamId,
            seriesId: nil,
            episodeId: nil,
            containerExtension: resolvedExt
        )
        recordWatchLogStart(item: item)
        activePlayback = item
    }

    func playEpisode(_ episode: SeriesEpisode, series: SeriesItem, resume: Bool = true) {
        guard let server = activeServer,
              let url = XtreamAPIClient.episodeStreamURL(
                server: server,
                episodeId: episode.id,
                containerExtension: episode.containerExtension
              ) else {
            return
        }
        activeLiveChannelQueue = []
        activeLiveCategoryTitle = ""
        let start = resume ? savedResumePosition(forId: "episode_\(episode.id)") : 0
        let subtitle = "S\(episode.season) E\(episode.episodeNum) • \(episode.title)"
        let item = PlaybackItem(
            id: "episode_\(episode.id)",
            title: series.name,
            subtitle: subtitle,
            url: url,
            fallbackURL: nil,
            isLive: false,
            posterURL: series.cover,
            startPositionSeconds: start,
            contentType: .episode,
            streamId: Int(episode.id) ?? 0,
            seriesId: series.seriesId,
            episodeId: episode.id,
            containerExtension: episode.containerExtension
        )
        recordWatchLogStart(item: item)
        activePlayback = item
    }

    func resumeWatchProgress(_ entry: WatchProgress) {
        guard let server = activeServer else { return }
        activeLiveChannelQueue = []
        activeLiveCategoryTitle = ""
        switch entry.contentType {
        case .movie:
            guard let url = XtreamAPIClient.vodStreamURL(
                server: server,
                streamId: entry.streamId,
                containerExtension: entry.containerExtension
            ) else { return }
            let item = PlaybackItem(
                id: entry.id,
                title: entry.title,
                subtitle: entry.subtitle,
                url: url,
                fallbackURL: nil,
                isLive: false,
                posterURL: entry.posterURL,
                startPositionSeconds: entry.positionSeconds,
                contentType: .movie,
                streamId: entry.streamId,
                seriesId: nil,
                episodeId: nil,
                containerExtension: entry.containerExtension
            )
            recordWatchLogStart(item: item)
            activePlayback = item
        case .episode:
            guard let epId = entry.episodeId,
                  let url = XtreamAPIClient.episodeStreamURL(
                    server: server,
                    episodeId: epId,
                    containerExtension: entry.containerExtension
                  ) else { return }
            activeLiveChannelQueue = []
            activeLiveCategoryTitle = ""
            let item = PlaybackItem(
                id: entry.id,
                title: entry.title,
                subtitle: entry.subtitle,
                url: url,
                fallbackURL: nil,
                isLive: false,
                posterURL: entry.posterURL,
                startPositionSeconds: entry.positionSeconds,
                contentType: .episode,
                streamId: entry.streamId,
                seriesId: entry.seriesId,
                episodeId: epId,
                containerExtension: entry.containerExtension
            )
            recordWatchLogStart(item: item)
            activePlayback = item
        }
    }

    func replayLogEntry(_ entry: WatchLogEntry) {
        guard let server = activeServer else { return }
        switch entry.kind {
        case .live:
            if let live = liveStreams.first(where: { $0.streamId == entry.streamId }) {
                playLiveChannel(live)
                return
            }
            guard let primaryURL = XtreamAPIClient.liveStreamURL(server: server, streamId: entry.streamId, extensionName: "m3u8") else {
                return
            }
            let fallbackURL = XtreamAPIClient.liveStreamURL(server: server, streamId: entry.streamId, extensionName: "ts")
            let item = PlaybackItem(
                id: entry.id,
                title: entry.title,
                subtitle: t(.liveBadge),
                url: primaryURL,
                fallbackURL: fallbackURL,
                isLive: true,
                posterURL: entry.posterURL,
                startPositionSeconds: 0,
                contentType: nil,
                streamId: entry.streamId,
                seriesId: nil,
                episodeId: nil,
                containerExtension: "m3u8"
            )
            activeLiveChannelQueue = []
            activeLiveCategoryTitle = ""
            recordWatchLogStart(item: item)
            activePlayback = item
        case .movie:
            guard let url = XtreamAPIClient.vodStreamURL(
                server: server,
                streamId: entry.streamId,
                containerExtension: entry.containerExtension
            ) else { return }
            activeLiveChannelQueue = []
            activeLiveCategoryTitle = ""
            let resumePos = savedResumePosition(forId: entry.id)
            let item = PlaybackItem(
                id: entry.id,
                title: entry.title,
                subtitle: entry.subtitle,
                url: url,
                fallbackURL: nil,
                isLive: false,
                posterURL: entry.posterURL,
                startPositionSeconds: resumePos,
                contentType: .movie,
                streamId: entry.streamId,
                seriesId: nil,
                episodeId: nil,
                containerExtension: entry.containerExtension
            )
            recordWatchLogStart(item: item)
            activePlayback = item
        case .episode:
            guard let epId = entry.episodeId,
                  let url = XtreamAPIClient.episodeStreamURL(
                    server: server,
                    episodeId: epId,
                    containerExtension: entry.containerExtension
                  ) else { return }
            activeLiveChannelQueue = []
            activeLiveCategoryTitle = ""
            let resumePos = savedResumePosition(forId: entry.id)
            let item = PlaybackItem(
                id: entry.id,
                title: entry.title,
                subtitle: entry.subtitle,
                url: url,
                fallbackURL: nil,
                isLive: false,
                posterURL: entry.posterURL,
                startPositionSeconds: resumePos,
                contentType: .episode,
                streamId: entry.streamId,
                seriesId: entry.seriesId,
                episodeId: epId,
                containerExtension: entry.containerExtension
            )
            recordWatchLogStart(item: item)
            activePlayback = item
        }
    }

    // MARK: - Live Stream Health Check

    func checkStreams(_ channels: [LiveStream]) async {
        guard let server = activeServer, !isCheckingStreams else { return }
        isCheckingStreams = true
        defer { isCheckingStreams = false }

        let targets = Array(channels.prefix(40))
        await withTaskGroup(of: (Int, Bool).self) { group in
            for channel in targets {
                group.addTask { [api] in
                    guard let url = XtreamAPIClient.liveStreamURL(server: server, streamId: channel.streamId, extensionName: "m3u8") else {
                        return (channel.streamId, false)
                    }
                    let ok = await api.checkStreamReachable(url: url)
                    return (channel.streamId, ok)
                }
            }
            for await (id, ok) in group {
                checkedStreamStatus[id] = ok
            }
        }
    }
}

enum CategoryManageKind: String, Identifiable, Sendable {
    case live
    case movies
    case series

    var id: String { rawValue }
}
