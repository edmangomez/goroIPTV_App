import Foundation

// MARK: - Defensive Decoding Helpers

struct FlexibleString: Codable, Hashable, Sendable {
    let value: String

    init(_ value: String) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = ""
        } else if let str = try? container.decode(String.self) {
            value = str
        } else if let intVal = try? container.decode(Int.self) {
            value = String(intVal)
        } else if let doubleVal = try? container.decode(Double.self) {
            value = String(doubleVal)
        } else if let boolVal = try? container.decode(Bool.self) {
            value = boolVal ? "1" : "0"
        } else {
            value = ""
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

struct FlexibleInt: Codable, Hashable, Sendable {
    let value: Int

    init(_ value: Int) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = 0
        } else if let intVal = try? container.decode(Int.self) {
            value = intVal
        } else if let str = try? container.decode(String.self) {
            value = Int(str.trimmingCharacters(in: .whitespacesAndNewlines)) ?? Int(Double(str) ?? 0)
        } else if let doubleVal = try? container.decode(Double.self) {
            value = Int(doubleVal)
        } else if let boolVal = try? container.decode(Bool.self) {
            value = boolVal ? 1 : 0
        } else {
            value = 0
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

struct FlexibleDouble: Codable, Hashable, Sendable {
    let value: Double

    init(_ value: Double) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = 0
        } else if let d = try? container.decode(Double.self) {
            value = d
        } else if let i = try? container.decode(Int.self) {
            value = Double(i)
        } else if let s = try? container.decode(String.self) {
            value = Double(s.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        } else {
            value = 0
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }
}

struct FlexibleStringArray: Codable, Hashable, Sendable {
    let values: [String]

    init(_ values: [String] = []) {
        self.values = values
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            values = []
        } else if let arr = try? container.decode([String].self) {
            values = arr.filter { !$0.isEmpty }
        } else if let str = try? container.decode(String.self), !str.isEmpty {
            values = [str]
        } else {
            values = []
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(values)
    }
}

// MARK: - Xtream Server & Auth

struct XtreamServer: Identifiable, Codable, Hashable, Sendable {
    var id: UUID
    var name: String
    var serverURL: String
    var username: String
    var password: String
    var lastSyncedAt: Date?
    var userInfo: XtreamUserInfo?

    init(
        id: UUID = UUID(),
        name: String,
        serverURL: String,
        username: String,
        password: String,
        lastSyncedAt: Date? = nil,
        userInfo: XtreamUserInfo? = nil
    ) {
        self.id = id
        self.name = name
        self.serverURL = serverURL
        self.username = username
        self.password = password
        self.lastSyncedAt = lastSyncedAt
        self.userInfo = userInfo
    }

    var normalizedBaseURL: String {
        var trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        if !trimmed.lowercased().hasPrefix("http://") && !trimmed.lowercased().hasPrefix("https://") {
            trimmed = "http://" + trimmed
        }
        return trimmed
    }

    var isActiveStatus: Bool {
        userInfo?.status.lowercased() == "active"
    }
}

struct XtreamAuthResponse: Codable, Sendable {
    let userInfo: XtreamUserInfo?
    let serverInfo: XtreamServerInfo?

    enum CodingKeys: String, CodingKey {
        case userInfo = "user_info"
        case serverInfo = "server_info"
    }
}

struct XtreamUserInfo: Codable, Hashable, Sendable {
    let username: String
    let status: String
    let expDate: String?
    let isTrial: String?
    let activeCons: String?
    let maxConnections: String?
    let allowedOutputFormats: [String]

    enum CodingKeys: String, CodingKey {
        case username
        case status
        case expDate = "exp_date"
        case isTrial = "is_trial"
        case activeCons = "active_cons"
        case maxConnections = "max_connections"
        case allowedOutputFormats = "allowed_output_formats"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        username = (try? c.decode(FlexibleString.self, forKey: .username))?.value ?? ""
        status = (try? c.decode(FlexibleString.self, forKey: .status))?.value ?? ""
        expDate = (try? c.decode(FlexibleString.self, forKey: .expDate))?.value
        isTrial = (try? c.decode(FlexibleString.self, forKey: .isTrial))?.value
        activeCons = (try? c.decode(FlexibleString.self, forKey: .activeCons))?.value
        maxConnections = (try? c.decode(FlexibleString.self, forKey: .maxConnections))?.value
        allowedOutputFormats = (try? c.decode([String].self, forKey: .allowedOutputFormats)) ?? ["m3u8", "ts"]
    }

    var expirationDate: Date? {
        guard let expDate, let ts = Double(expDate), ts > 0 else { return nil }
        return Date(timeIntervalSince1970: ts)
    }
}

struct XtreamServerInfo: Codable, Hashable, Sendable {
    let url: String?
    let port: String?
    let httpsPort: String?
    let serverProtocol: String?
    let timezone: String?

    enum CodingKeys: String, CodingKey {
        case url
        case port
        case httpsPort = "https_port"
        case serverProtocol = "server_protocol"
        case timezone
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        url = (try? c.decode(FlexibleString.self, forKey: .url))?.value
        port = (try? c.decode(FlexibleString.self, forKey: .port))?.value
        httpsPort = (try? c.decode(FlexibleString.self, forKey: .httpsPort))?.value
        serverProtocol = (try? c.decode(FlexibleString.self, forKey: .serverProtocol))?.value
        timezone = (try? c.decode(FlexibleString.self, forKey: .timezone))?.value
    }
}

// MARK: - Categories

struct XtreamCategory: Identifiable, Codable, Hashable, Sendable {
    var id: String { categoryId }
    let categoryId: String
    let categoryName: String

    enum CodingKeys: String, CodingKey {
        case categoryId = "category_id"
        case categoryName = "category_name"
    }

    init(categoryId: String, categoryName: String) {
        self.categoryId = categoryId
        self.categoryName = categoryName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        categoryId = (try? c.decode(FlexibleString.self, forKey: .categoryId))?.value ?? UUID().uuidString
        categoryName = (try? c.decode(FlexibleString.self, forKey: .categoryName))?.value ?? "Other"
    }
}

// MARK: - Live TV

struct LiveStream: Identifiable, Codable, Hashable, Sendable {
    var id: Int { streamId }
    let streamId: Int
    let num: Int
    let name: String
    let streamIcon: String
    let epgChannelId: String
    let categoryId: String
    let tvArchive: Int
    let tvArchiveDuration: Int
    let isAdult: Bool

    enum CodingKeys: String, CodingKey {
        case streamId = "stream_id"
        case num
        case name
        case streamIcon = "stream_icon"
        case epgChannelId = "epg_channel_id"
        case categoryId = "category_id"
        case tvArchive = "tv_archive"
        case tvArchiveDuration = "tv_archive_duration"
        case isAdult = "is_adult"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        streamId = (try? c.decode(FlexibleInt.self, forKey: .streamId))?.value ?? 0
        num = (try? c.decode(FlexibleInt.self, forKey: .num))?.value ?? 0
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? "Channel"
        streamIcon = (try? c.decode(FlexibleString.self, forKey: .streamIcon))?.value ?? ""
        epgChannelId = (try? c.decode(FlexibleString.self, forKey: .epgChannelId))?.value ?? ""
        categoryId = (try? c.decode(FlexibleString.self, forKey: .categoryId))?.value ?? ""
        tvArchive = (try? c.decode(FlexibleInt.self, forKey: .tvArchive))?.value ?? 0
        tvArchiveDuration = (try? c.decode(FlexibleInt.self, forKey: .tvArchiveDuration))?.value ?? 0
        let rawAdult = (try? c.decode(FlexibleString.self, forKey: .isAdult))?.value
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        isAdult = (rawAdult == "1" || rawAdult == "true" || rawAdult == "yes")
    }
}

// MARK: - Movies (VOD)

struct VODStream: Identifiable, Codable, Hashable, Sendable {
    var id: Int { streamId }
    let streamId: Int
    let num: Int
    let name: String
    let streamIcon: String
    let rating: Double
    let rating5Based: Double
    let added: Int
    let categoryId: String
    let containerExtension: String
    let isAdult: Bool

    enum CodingKeys: String, CodingKey {
        case streamId = "stream_id"
        case num
        case name
        case streamIcon = "stream_icon"
        case rating
        case rating5Based = "rating_5based"
        case added
        case categoryId = "category_id"
        case containerExtension = "container_extension"
        case isAdult = "is_adult"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        streamId = (try? c.decode(FlexibleInt.self, forKey: .streamId))?.value ?? 0
        num = (try? c.decode(FlexibleInt.self, forKey: .num))?.value ?? 0
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? "Movie"
        streamIcon = (try? c.decode(FlexibleString.self, forKey: .streamIcon))?.value ?? ""
        rating = (try? c.decode(FlexibleDouble.self, forKey: .rating))?.value ?? 0
        rating5Based = (try? c.decode(FlexibleDouble.self, forKey: .rating5Based))?.value ?? 0
        added = (try? c.decode(FlexibleInt.self, forKey: .added))?.value ?? 0
        categoryId = (try? c.decode(FlexibleString.self, forKey: .categoryId))?.value ?? ""
        let ext = (try? c.decode(FlexibleString.self, forKey: .containerExtension))?.value ?? "mp4"
        containerExtension = ext.isEmpty ? "mp4" : ext
        let rawAdult = (try? c.decode(FlexibleString.self, forKey: .isAdult))?.value
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        isAdult = (rawAdult == "1" || rawAdult == "true" || rawAdult == "yes")
    }

    var displayRating: String? {
        if rating > 0 {
            return String(format: "%.1f", rating)
        }
        if rating5Based > 0 {
            return String(format: "%.1f", rating5Based * 2.0)
        }
        return nil
    }
}

struct VODInfoResponse: Codable, Sendable {
    let info: VODDetailInfo?
    let movieData: VODMovieData?

    enum CodingKeys: String, CodingKey {
        case info
        case movieData = "movie_data"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        info = try? c.decode(VODDetailInfo.self, forKey: .info)
        movieData = try? c.decode(VODMovieData.self, forKey: .movieData)
    }
}

struct VODMovieData: Codable, Sendable {
    let streamId: Int
    let name: String
    let containerExtension: String

    enum CodingKeys: String, CodingKey {
        case streamId = "stream_id"
        case name
        case containerExtension = "container_extension"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        streamId = (try? c.decode(FlexibleInt.self, forKey: .streamId))?.value ?? 0
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? ""
        containerExtension = (try? c.decode(FlexibleString.self, forKey: .containerExtension))?.value ?? "mp4"
    }
}

struct VODDetailInfo: Codable, Sendable {
    let movieImage: String
    let plot: String
    let cast: String
    let director: String
    let genre: String
    let releaseDate: String
    let duration: String
    let rating: String
    let backdropPath: [String]

    enum CodingKeys: String, CodingKey {
        case movieImage = "movie_image"
        case plot
        case cast
        case director
        case genre
        case releaseDate = "releasedate"
        case duration
        case rating
        case backdropPath = "backdrop_path"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        movieImage = (try? c.decode(FlexibleString.self, forKey: .movieImage))?.value ?? ""
        plot = (try? c.decode(FlexibleString.self, forKey: .plot))?.value ?? ""
        cast = (try? c.decode(FlexibleString.self, forKey: .cast))?.value ?? ""
        director = (try? c.decode(FlexibleString.self, forKey: .director))?.value ?? ""
        genre = (try? c.decode(FlexibleString.self, forKey: .genre))?.value ?? ""
        releaseDate = (try? c.decode(FlexibleString.self, forKey: .releaseDate))?.value ?? ""
        duration = (try? c.decode(FlexibleString.self, forKey: .duration))?.value ?? ""
        rating = (try? c.decode(FlexibleString.self, forKey: .rating))?.value ?? ""
        backdropPath = (try? c.decode(FlexibleStringArray.self, forKey: .backdropPath))?.values ?? []
    }
}

// MARK: - Series (TV Shows)

struct SeriesItem: Identifiable, Codable, Hashable, Sendable {
    var id: Int { seriesId }
    let seriesId: Int
    let num: Int
    let name: String
    let cover: String
    let plot: String
    let cast: String
    let director: String
    let genre: String
    let releaseDate: String
    let lastModified: Int
    let rating: Double
    let rating5Based: Double
    let categoryId: String
    let backdropPath: [String]
    let isAdult: Bool

    enum CodingKeys: String, CodingKey {
        case seriesId = "series_id"
        case num
        case name
        case cover
        case plot
        case cast
        case director
        case genre
        case releaseDate
        case releaseDateAlt = "release_date"
        case lastModified = "last_modified"
        case rating
        case rating5Based = "rating_5based"
        case categoryId = "category_id"
        case backdropPath = "backdrop_path"
        case isAdult = "is_adult"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seriesId = (try? c.decode(FlexibleInt.self, forKey: .seriesId))?.value ?? 0
        num = (try? c.decode(FlexibleInt.self, forKey: .num))?.value ?? 0
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? "Series"
        cover = (try? c.decode(FlexibleString.self, forKey: .cover))?.value ?? ""
        plot = (try? c.decode(FlexibleString.self, forKey: .plot))?.value ?? ""
        cast = (try? c.decode(FlexibleString.self, forKey: .cast))?.value ?? ""
        director = (try? c.decode(FlexibleString.self, forKey: .director))?.value ?? ""
        genre = (try? c.decode(FlexibleString.self, forKey: .genre))?.value ?? ""
        let rel1 = (try? c.decode(FlexibleString.self, forKey: .releaseDate))?.value ?? ""
        let rel2 = (try? c.decode(FlexibleString.self, forKey: .releaseDateAlt))?.value ?? ""
        releaseDate = rel1.isEmpty ? rel2 : rel1
        lastModified = (try? c.decode(FlexibleInt.self, forKey: .lastModified))?.value ?? 0
        rating = (try? c.decode(FlexibleDouble.self, forKey: .rating))?.value ?? 0
        rating5Based = (try? c.decode(FlexibleDouble.self, forKey: .rating5Based))?.value ?? 0
        categoryId = (try? c.decode(FlexibleString.self, forKey: .categoryId))?.value ?? ""
        backdropPath = (try? c.decode(FlexibleStringArray.self, forKey: .backdropPath))?.values ?? []
        let rawAdult = (try? c.decode(FlexibleString.self, forKey: .isAdult))?.value
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        isAdult = (rawAdult == "1" || rawAdult == "true" || rawAdult == "yes")
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(seriesId, forKey: .seriesId)
        try c.encode(num, forKey: .num)
        try c.encode(name, forKey: .name)
        try c.encode(cover, forKey: .cover)
        try c.encode(plot, forKey: .plot)
        try c.encode(cast, forKey: .cast)
        try c.encode(director, forKey: .director)
        try c.encode(genre, forKey: .genre)
        try c.encode(releaseDate, forKey: .releaseDate)
        try c.encode(lastModified, forKey: .lastModified)
        try c.encode(rating, forKey: .rating)
        try c.encode(rating5Based, forKey: .rating5Based)
        try c.encode(categoryId, forKey: .categoryId)
        try c.encode(backdropPath, forKey: .backdropPath)
        try c.encode(isAdult ? "1" : "0", forKey: .isAdult)
    }

    var displayRating: String? {
        if rating > 0 {
            return String(format: "%.1f", rating)
        }
        if rating5Based > 0 {
            return String(format: "%.1f", rating5Based * 2.0)
        }
        return nil
    }
}

struct SeriesInfoResponse: Codable, Sendable {
    let seasons: [SeriesSeason]
    let info: SeriesDetailInfo?
    let episodes: [String: [SeriesEpisode]]

    enum CodingKeys: String, CodingKey {
        case seasons
        case info
        case episodes
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seasons = (try? c.decode([SeriesSeason].self, forKey: .seasons)) ?? []
        info = try? c.decode(SeriesDetailInfo.self, forKey: .info)
        if let dict = try? c.decode([String: [SeriesEpisode]].self, forKey: .episodes) {
            episodes = dict
        } else {
            episodes = [:]
        }
    }
}

struct SeriesSeason: Identifiable, Codable, Hashable, Sendable {
    var id: Int { seasonNumber }
    let seasonNumber: Int
    let name: String
    let cover: String

    enum CodingKeys: String, CodingKey {
        case seasonNumber = "season_number"
        case name
        case cover
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seasonNumber = (try? c.decode(FlexibleInt.self, forKey: .seasonNumber))?.value ?? 1
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? ""
        cover = (try? c.decode(FlexibleString.self, forKey: .cover))?.value ?? ""
    }
}

struct SeriesDetailInfo: Codable, Sendable {
    let name: String
    let cover: String
    let plot: String
    let cast: String
    let director: String
    let genre: String
    let releaseDate: String
    let rating: String
    let backdropPath: [String]

    enum CodingKeys: String, CodingKey {
        case name
        case cover
        case plot
        case cast
        case director
        case genre
        case releaseDate
        case releaseDateAlt = "release_date"
        case rating
        case backdropPath = "backdrop_path"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? c.decode(FlexibleString.self, forKey: .name))?.value ?? ""
        cover = (try? c.decode(FlexibleString.self, forKey: .cover))?.value ?? ""
        plot = (try? c.decode(FlexibleString.self, forKey: .plot))?.value ?? ""
        cast = (try? c.decode(FlexibleString.self, forKey: .cast))?.value ?? ""
        director = (try? c.decode(FlexibleString.self, forKey: .director))?.value ?? ""
        genre = (try? c.decode(FlexibleString.self, forKey: .genre))?.value ?? ""
        let rel1 = (try? c.decode(FlexibleString.self, forKey: .releaseDate))?.value ?? ""
        let rel2 = (try? c.decode(FlexibleString.self, forKey: .releaseDateAlt))?.value ?? ""
        releaseDate = rel1.isEmpty ? rel2 : rel1
        rating = (try? c.decode(FlexibleString.self, forKey: .rating))?.value ?? ""
        backdropPath = (try? c.decode(FlexibleStringArray.self, forKey: .backdropPath))?.values ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(cover, forKey: .cover)
        try c.encode(plot, forKey: .plot)
        try c.encode(cast, forKey: .cast)
        try c.encode(director, forKey: .director)
        try c.encode(genre, forKey: .genre)
        try c.encode(releaseDate, forKey: .releaseDate)
        try c.encode(rating, forKey: .rating)
        try c.encode(backdropPath, forKey: .backdropPath)
    }
}

struct SeriesEpisode: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let episodeNum: Int
    let title: String
    let containerExtension: String
    let season: Int
    let info: EpisodeInfo?

    enum CodingKeys: String, CodingKey {
        case id
        case episodeNum = "episode_num"
        case title
        case containerExtension = "container_extension"
        case season
        case info
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(FlexibleString.self, forKey: .id))?.value ?? UUID().uuidString
        episodeNum = (try? c.decode(FlexibleInt.self, forKey: .episodeNum))?.value ?? 0
        title = (try? c.decode(FlexibleString.self, forKey: .title))?.value ?? "Episode"
        let ext = (try? c.decode(FlexibleString.self, forKey: .containerExtension))?.value ?? "mp4"
        containerExtension = ext.isEmpty ? "mp4" : ext
        season = (try? c.decode(FlexibleInt.self, forKey: .season))?.value ?? 1
        info = try? c.decode(EpisodeInfo.self, forKey: .info)
    }
}

struct EpisodeInfo: Codable, Hashable, Sendable {
    let movieImage: String
    let plot: String
    let duration: String

    enum CodingKeys: String, CodingKey {
        case movieImage = "movie_image"
        case plot
        case duration
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        movieImage = (try? c.decode(FlexibleString.self, forKey: .movieImage))?.value ?? ""
        plot = (try? c.decode(FlexibleString.self, forKey: .plot))?.value ?? ""
        duration = (try? c.decode(FlexibleString.self, forKey: .duration))?.value ?? ""
    }
}

// MARK: - EPG

struct EPGResponse: Codable, Sendable {
    let epgListings: [EPGListing]

    enum CodingKeys: String, CodingKey {
        case epgListings = "epg_listings"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        epgListings = (try? c.decode([EPGListing].self, forKey: .epgListings)) ?? []
    }
}

struct EPGListing: Identifiable, Codable, Hashable, Sendable {
    var id: String { "\(rawStartTimestamp)-\(decodedTitle)" }
    let title: String
    let description: String
    let start: String
    let end: String
    let rawStartTimestamp: Int
    let rawStopTimestamp: Int

    enum CodingKeys: String, CodingKey {
        case title
        case description
        case start
        case end
        case startTimestamp = "start_timestamp"
        case stopTimestamp = "stop_timestamp"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = (try? c.decode(FlexibleString.self, forKey: .title))?.value ?? ""
        description = (try? c.decode(FlexibleString.self, forKey: .description))?.value ?? ""
        start = (try? c.decode(FlexibleString.self, forKey: .start))?.value ?? ""
        end = (try? c.decode(FlexibleString.self, forKey: .end))?.value ?? ""
        rawStartTimestamp = (try? c.decode(FlexibleInt.self, forKey: .startTimestamp))?.value ?? 0
        rawStopTimestamp = (try? c.decode(FlexibleInt.self, forKey: .stopTimestamp))?.value ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(title, forKey: .title)
        try c.encode(description, forKey: .description)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
        try c.encode(rawStartTimestamp, forKey: .startTimestamp)
        try c.encode(rawStopTimestamp, forKey: .stopTimestamp)
    }

    var decodedTitle: String {
        Self.decodeBase64IfValid(title)
    }

    var decodedDescription: String {
        Self.decodeBase64IfValid(description)
    }

    var startDate: Date? {
        if rawStartTimestamp > 0 {
            return Date(timeIntervalSince1970: TimeInterval(rawStartTimestamp))
        }
        return nil
    }

    var endDate: Date? {
        if rawStopTimestamp > 0 {
            return Date(timeIntervalSince1970: TimeInterval(rawStopTimestamp))
        }
        return nil
    }

    private static func decodeBase64IfValid(_ raw: String) -> String {
        guard !raw.isEmpty,
              let data = Data(base64Encoded: raw, options: .ignoreUnknownCharacters),
              let decoded = String(data: data, encoding: .utf8),
              !decoded.isEmpty else {
            return raw
        }
        return decoded
    }
}

// MARK: - Deduplication & Deterministic Sorting

extension Sequence where Element: Identifiable {
    func deduplicatedById() -> [Element] {
        var seen = Set<Element.ID>()
        var result: [Element] = []
        for item in self {
            if seen.insert(item.id).inserted {
                result.append(item)
            }
        }
        return result
    }
}

extension LiveStream {
    static func compareAlphabetical(_ a: LiveStream, _ b: LiveStream) -> Bool {
        let cmp = a.name.localizedCaseInsensitiveCompare(b.name)
        if cmp != .orderedSame {
            return cmp == .orderedAscending
        }
        return a.streamId < b.streamId
    }
}

extension VODStream {
    static func compareNewest(_ a: VODStream, _ b: VODStream) -> Bool {
        if a.added != b.added {
            return a.added > b.added
        }
        if a.num != b.num {
            return a.num > b.num
        }
        return a.streamId > b.streamId
    }

    static func compareRating(_ a: VODStream, _ b: VODStream) -> Bool {
        if a.rating != b.rating {
            return a.rating > b.rating
        }
        return a.streamId < b.streamId
    }

    static func compareAlphabetical(_ a: VODStream, _ b: VODStream) -> Bool {
        let cmp = a.name.localizedCaseInsensitiveCompare(b.name)
        if cmp != .orderedSame {
            return cmp == .orderedAscending
        }
        return a.streamId < b.streamId
    }
}

extension SeriesItem {
    static func compareNewest(_ a: SeriesItem, _ b: SeriesItem) -> Bool {
        if a.lastModified != b.lastModified {
            return a.lastModified > b.lastModified
        }
        if a.num != b.num {
            return a.num > b.num
        }
        return a.seriesId > b.seriesId
    }

    static func compareRating(_ a: SeriesItem, _ b: SeriesItem) -> Bool {
        if a.rating != b.rating {
            return a.rating > b.rating
        }
        return a.seriesId < b.seriesId
    }

    static func compareAlphabetical(_ a: SeriesItem, _ b: SeriesItem) -> Bool {
        let cmp = a.name.localizedCaseInsensitiveCompare(b.name)
        if cmp != .orderedSame {
            return cmp == .orderedAscending
        }
        return a.seriesId < b.seriesId
    }
}
