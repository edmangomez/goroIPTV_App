import Foundation

struct UserProfile: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var avatarColorHex: String

    init(id: UUID = UUID(), name: String, avatarColorHex: String = "E5484D") {
        self.id = id
        self.name = name
        self.avatarColorHex = avatarColorHex
    }

    var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.first.map { String($0).uppercased() } ?? "U"
    }
}

enum WatchContentType: String, Codable, Sendable {
    case movie
    case episode
}

struct WatchProgress: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var contentType: WatchContentType
    var streamId: Int
    var seriesId: Int?
    var episodeId: String?
    var title: String
    var subtitle: String
    var posterURL: String
    var containerExtension: String
    var positionSeconds: Double
    var durationSeconds: Double
    var updatedAt: Date

    var progressRatio: Double {
        guard durationSeconds > 1 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

enum WatchLogKind: String, Codable, Hashable, Sendable {
    case live
    case movie
    case episode
}

struct WatchLogEntry: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var kind: WatchLogKind
    var streamId: Int
    var seriesId: Int?
    var episodeId: String?
    var title: String
    var subtitle: String
    var posterURL: String
    var containerExtension: String
    var watchedAt: Date
    var positionSeconds: Double
    var durationSeconds: Double

    var progressRatio: Double {
        guard kind != .live, durationSeconds > 1 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

struct RecentChannel: Identifiable, Codable, Hashable, Sendable {
    var id: Int { streamId }
    var streamId: Int
    var name: String
    var iconURL: String
    var categoryId: String
    var watchedAt: Date
}

enum TimeFormatOption: String, Codable, CaseIterable, Sendable {
    case automatic
    case h12
    case h24
}

enum LiveViewMode: String, Codable, CaseIterable, Sendable {
    case grid
    case list
}

enum PlayerBackendPreference: String, Codable, CaseIterable, Sendable {
    case auto
    case vlc
    case avplayer
}

struct AppSettings: Codable, Sendable {
    var language: AppLanguage = .es
    var skipDurationSeconds: Int = 10
    var hardwareAcceleration: Bool = true
    var showClock: Bool = false
    var timeFormat: TimeFormatOption = .automatic
    var preferredSubtitleLanguage: String = "es"
    var epgUpdateIntervalHours: Int = 12
    var showRecentChannels: Bool = true
    var liveViewMode: LiveViewMode = .grid
    var playerBackend: PlayerBackendPreference = .auto
    var parentalControlEnabled: Bool = true
    var parentalPin: String = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .es
        skipDurationSeconds = try c.decodeIfPresent(Int.self, forKey: .skipDurationSeconds) ?? 10
        hardwareAcceleration = try c.decodeIfPresent(Bool.self, forKey: .hardwareAcceleration) ?? true
        showClock = try c.decodeIfPresent(Bool.self, forKey: .showClock) ?? false
        timeFormat = try c.decodeIfPresent(TimeFormatOption.self, forKey: .timeFormat) ?? .automatic
        preferredSubtitleLanguage = try c.decodeIfPresent(String.self, forKey: .preferredSubtitleLanguage) ?? "es"
        epgUpdateIntervalHours = try c.decodeIfPresent(Int.self, forKey: .epgUpdateIntervalHours) ?? 12
        showRecentChannels = try c.decodeIfPresent(Bool.self, forKey: .showRecentChannels) ?? true
        liveViewMode = try c.decodeIfPresent(LiveViewMode.self, forKey: .liveViewMode) ?? .grid
        playerBackend = try c.decodeIfPresent(PlayerBackendPreference.self, forKey: .playerBackend) ?? .auto
        parentalControlEnabled = try c.decodeIfPresent(Bool.self, forKey: .parentalControlEnabled) ?? true
        parentalPin = try c.decodeIfPresent(String.self, forKey: .parentalPin) ?? ""
    }
}

enum ParentalControlFilter: Sendable {
    private static let adultSubstrings: [String] = [
        "+18", "18+", "+21", "21+",
        "solo adultos", "para adultos", "for adults",
        "porno", "porn", "xxx", "xvideos", "xnxx", "pornhub",
        "redtube", "youporn", "brazzers", "bangbros", "naughty america",
        "reality kings", "dorcel", "hustler", "playboy", "penthouse",
        "sextreme", "sexprive", "sexysat", "redlight", "hentai",
        "onlyfans", "chaturbate", "stripchat", "gangbang", "shemale",
    ]

    private static let adultTokens: Set<Substring> = [
        "xxx", "porn", "porno", "adult", "adults", "adulto", "adultos",
        "sex", "sexo", "sexy", "erotic", "erotico", "erotica", "eroticas",
        "hentai", "nsfw", "nude", "nudes", "naked", "desnudo", "desnudos",
        "playboy", "hustler", "brazzers", "dorcel", "penthouse", "vivid",
        "milf", "bdsm", "fetish", "jav", "18plus", "hot18", "onlyfans",
    ]

    static func isAdultText(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let folded: String
        if trimmed.utf8.allSatisfy({ $0 < 128 }) {
            folded = trimmed.lowercased()
        } else {
            folded = trimmed
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                .lowercased()
        }

        for marker in adultSubstrings where folded.contains(marker) {
            return true
        }

        let tokens = folded.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        for token in tokens where adultTokens.contains(token) {
            return true
        }

        return false
    }
}

struct ProfileData: Codable, Sendable {
    var favoriteLiveIds: Set<Int> = []
    var favoriteMovieIds: Set<Int> = []
    var favoriteSeriesIds: Set<Int> = []
    var watchedMovieIds: Set<Int> = []
    var watchedEpisodeIds: Set<String> = []
    var continueWatching: [WatchProgress] = []
    var recentChannels: [RecentChannel] = []
    var watchHistoryLog: [WatchLogEntry] = []
    var hiddenLiveCategoryIds: Set<String> = []
    var hiddenMovieCategoryIds: Set<String> = []
    var hiddenSeriesCategoryIds: Set<String> = []
    var hiddenChannelIds: Set<Int> = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        favoriteLiveIds = try c.decodeIfPresent(Set<Int>.self, forKey: .favoriteLiveIds) ?? []
        favoriteMovieIds = try c.decodeIfPresent(Set<Int>.self, forKey: .favoriteMovieIds) ?? []
        favoriteSeriesIds = try c.decodeIfPresent(Set<Int>.self, forKey: .favoriteSeriesIds) ?? []
        watchedMovieIds = try c.decodeIfPresent(Set<Int>.self, forKey: .watchedMovieIds) ?? []
        watchedEpisodeIds = try c.decodeIfPresent(Set<String>.self, forKey: .watchedEpisodeIds) ?? []
        continueWatching = try c.decodeIfPresent([WatchProgress].self, forKey: .continueWatching) ?? []
        recentChannels = try c.decodeIfPresent([RecentChannel].self, forKey: .recentChannels) ?? []
        watchHistoryLog = try c.decodeIfPresent([WatchLogEntry].self, forKey: .watchHistoryLog) ?? []
        hiddenLiveCategoryIds = try c.decodeIfPresent(Set<String>.self, forKey: .hiddenLiveCategoryIds) ?? []
        hiddenMovieCategoryIds = try c.decodeIfPresent(Set<String>.self, forKey: .hiddenMovieCategoryIds) ?? []
        hiddenSeriesCategoryIds = try c.decodeIfPresent(Set<String>.self, forKey: .hiddenSeriesCategoryIds) ?? []
        hiddenChannelIds = try c.decodeIfPresent(Set<Int>.self, forKey: .hiddenChannelIds) ?? []
    }
}

struct PersistedState: Codable, Sendable {
    var hasCompletedOnboarding: Bool = false
    var profiles: [UserProfile] = []
    var activeProfileId: UUID?
    var servers: [XtreamServer] = []
    var activeServerId: UUID?
    var settings: AppSettings = AppSettings()
    var profileDataById: [String: ProfileData] = [:]

    init(
        hasCompletedOnboarding: Bool = false,
        profiles: [UserProfile] = [],
        activeProfileId: UUID? = nil,
        servers: [XtreamServer] = [],
        activeServerId: UUID? = nil,
        settings: AppSettings = AppSettings(),
        profileDataById: [String: ProfileData] = [:]
    ) {
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.profiles = profiles
        self.activeProfileId = activeProfileId
        self.servers = servers
        self.activeServerId = activeServerId
        self.settings = settings
        self.profileDataById = profileDataById
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        profiles = try c.decodeIfPresent([UserProfile].self, forKey: .profiles) ?? []
        activeProfileId = try c.decodeIfPresent(UUID.self, forKey: .activeProfileId)
        servers = try c.decodeIfPresent([XtreamServer].self, forKey: .servers) ?? []
        activeServerId = try c.decodeIfPresent(UUID.self, forKey: .activeServerId)
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        profileDataById = try c.decodeIfPresent([String: ProfileData].self, forKey: .profileDataById) ?? [:]
    }
}

struct CachedServerCatalog: Codable, Sendable {
    var serverId: UUID
    var syncedAt: Date
    var liveCategories: [XtreamCategory]
    var liveStreams: [LiveStream]
    var vodCategories: [XtreamCategory]
    var vodStreams: [VODStream]
    var seriesCategories: [XtreamCategory]
    var seriesItems: [SeriesItem]
}

enum MediaSortOption: String, CaseIterable, Sendable {
    case newest
    case rating
    case alphabetical
}

enum CategoryFilterSelection: Hashable, Sendable {
    case all
    case continueWatching
    case recentlyWatched
    case favourites
    case catchUp
    case category(id: String, name: String)
}
