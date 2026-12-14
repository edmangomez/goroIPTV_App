import Foundation

struct ResolvedStreamResult: Sendable {
    let finalURL: URL
    let httpStatus: Int?
    let contentType: String?
    let errorDescription: String?
}

enum XtreamAPIError: LocalizedError, Sendable {
    case invalidURL
    case httpError(Int)
    case authenticationFailed
    case decodingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "Invalid Xtream server URL."
        case .httpError(let code):
            "Server returned HTTP \(code)."
        case .authenticationFailed:
            "Authentication failed. Check username, password, or server URL."
        case .decodingFailed(let detail):
            "Unexpected server response (\(detail))."
        }
    }
}

actor XtreamAPIClient {
    static let shared = XtreamAPIClient()

    private let session: URLSession
    private let probeSession: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        session = URLSession(configuration: config)

        let probeConfig = URLSessionConfiguration.ephemeral
        probeConfig.timeoutIntervalForRequest = 8
        probeConfig.timeoutIntervalForResource = 10
        probeSession = URLSession(configuration: probeConfig)
    }

    // MARK: - API Calls

    func authenticate(server: XtreamServer) async throws -> XtreamAuthResponse {
        let url = try buildAPIURL(server: server, action: nil, extraQuery: [])
        let response: XtreamAuthResponse = try await fetchJSON(url: url)
        guard let userInfo = response.userInfo, !userInfo.username.isEmpty else {
            throw XtreamAPIError.authenticationFailed
        }
        return response
    }

    func fetchLiveCategories(server: XtreamServer) async throws -> [XtreamCategory] {
        let url = try buildAPIURL(server: server, action: "get_live_categories", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchLiveStreams(server: XtreamServer) async throws -> [LiveStream] {
        let url = try buildAPIURL(server: server, action: "get_live_streams", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchVODCategories(server: XtreamServer) async throws -> [XtreamCategory] {
        let url = try buildAPIURL(server: server, action: "get_vod_categories", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchVODStreams(server: XtreamServer) async throws -> [VODStream] {
        let url = try buildAPIURL(server: server, action: "get_vod_streams", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchVODInfo(server: XtreamServer, vodId: Int) async throws -> VODInfoResponse {
        let url = try buildAPIURL(
            server: server,
            action: "get_vod_info",
            extraQuery: [URLQueryItem(name: "vod_id", value: String(vodId))]
        )
        return try await fetchJSON(url: url)
    }

    func fetchSeriesCategories(server: XtreamServer) async throws -> [XtreamCategory] {
        let url = try buildAPIURL(server: server, action: "get_series_categories", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchSeries(server: XtreamServer) async throws -> [SeriesItem] {
        let url = try buildAPIURL(server: server, action: "get_series", extraQuery: [])
        return try await fetchArrayOrEmpty(url: url)
    }

    func fetchSeriesInfo(server: XtreamServer, seriesId: Int) async throws -> SeriesInfoResponse {
        let url = try buildAPIURL(
            server: server,
            action: "get_series_info",
            extraQuery: [URLQueryItem(name: "series_id", value: String(seriesId))]
        )
        return try await fetchJSON(url: url)
    }

    func fetchShortEPG(server: XtreamServer, streamId: Int, limit: Int = 12) async throws -> [EPGListing] {
        let url = try buildAPIURL(
            server: server,
            action: "get_short_epg",
            extraQuery: [
                URLQueryItem(name: "stream_id", value: String(streamId)),
                URLQueryItem(name: "limit", value: String(limit)),
            ]
        )
        let response: EPGResponse = try await fetchJSON(url: url)
        return response.epgListings
    }

    // MARK: - Stream URLs

    nonisolated static func liveStreamURL(server: XtreamServer, streamId: Int, extensionName: String = "m3u8") -> URL? {
        let ext = extensionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedUser = server.username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.username
        let encodedPass = server.password.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.password
        return URL(string: "\(server.normalizedBaseURL)/live/\(encodedUser)/\(encodedPass)/\(streamId).\(ext)")
    }

    nonisolated static func vodStreamURL(server: XtreamServer, streamId: Int, containerExtension: String) -> URL? {
        let ext = containerExtension.isEmpty ? "mp4" : containerExtension
        let encodedUser = server.username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.username
        let encodedPass = server.password.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.password
        return URL(string: "\(server.normalizedBaseURL)/movie/\(encodedUser)/\(encodedPass)/\(streamId).\(ext)")
    }

    nonisolated static func episodeStreamURL(server: XtreamServer, episodeId: String, containerExtension: String) -> URL? {
        let ext = containerExtension.isEmpty ? "mp4" : containerExtension
        let encodedUser = server.username.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.username
        let encodedPass = server.password.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? server.password
        return URL(string: "\(server.normalizedBaseURL)/series/\(encodedUser)/\(encodedPass)/\(episodeId).\(ext)")
    }

    // MARK: - Stream Redirect & Probe Resolver

    func resolveStreamURL(_ url: URL, alternateURL: URL? = nil) async -> ResolvedStreamResult {
        let primary = await probeStream(url: url)
        if let status = primary.httpStatus {
            if (200..<400).contains(status) || status == 416 || status == 405 {
                return primary
            }
            if (status == 403 || status == 404), let alternateURL {
                let alt = await probeStream(url: alternateURL)
                if let altStatus = alt.httpStatus, (200..<400).contains(altStatus) || altStatus == 416 {
                    return alt
                }
            }
            return primary
        }
        if let alternateURL {
            let alt = await probeStream(url: alternateURL)
            if let altStatus = alt.httpStatus, (200..<400).contains(altStatus) || altStatus == 416 {
                return alt
            }
        }
        return primary
    }

    nonisolated static func alternateContainerURL(for url: URL, isLive: Bool, currentExtension: String) -> URL? {
        let ext = currentExtension.lowercased()
        if isLive {
            if ext == "m3u8" {
                return url.deletingPathExtension().appendingPathExtension("ts")
            }
            if ext == "ts" {
                return url.deletingPathExtension().appendingPathExtension("m3u8")
            }
            return nil
        }
        if ext == "mkv" {
            return url.deletingPathExtension().appendingPathExtension("mp4")
        }
        if ext == "mp4" {
            return url.deletingPathExtension().appendingPathExtension("mkv")
        }
        return nil
    }

    private func probeStream(url: URL) async -> ResolvedStreamResult {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("bytes=0-1023", forHTTPHeaderField: "Range")
        request.setValue("VLC/3.0.18 LibVLC/3.0.18", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 8
        do {
            let (bytes, response) = try await probeSession.bytes(for: request)
            bytes.task.cancel()
            let finalURL = response.url ?? url
            let http = response as? HTTPURLResponse
            let contentType = http?.value(forHTTPHeaderField: "Content-Type")
            return ResolvedStreamResult(
                finalURL: finalURL,
                httpStatus: http?.statusCode,
                contentType: contentType,
                errorDescription: nil
            )
        } catch {
            return ResolvedStreamResult(
                finalURL: url,
                httpStatus: nil,
                contentType: nil,
                errorDescription: error.localizedDescription
            )
        }
    }

    // MARK: - Stream Health Check

    func checkStreamReachable(url: URL) async -> Bool {
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 4
        do {
            let (_, response) = try await probeSession.data(for: request)
            if let http = response as? HTTPURLResponse {
                if (200..<400).contains(http.statusCode) {
                    return true
                }
                if http.statusCode == 405 || http.statusCode == 501 {
                    return await checkWithRangeGet(url: url)
                }
            }
            return false
        } catch {
            return await checkWithRangeGet(url: url)
        }
    }

    private func checkWithRangeGet(url: URL) async -> Bool {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("bytes=0-1024", forHTTPHeaderField: "Range")
        request.timeoutInterval = 4
        do {
            let (bytes, response) = try await probeSession.bytes(for: request)
            bytes.task.cancel()
            if let http = response as? HTTPURLResponse {
                return (200..<400).contains(http.statusCode)
            }
            return false
        } catch {
            return false
        }
    }

    // MARK: - Helpers

    private func buildAPIURL(server: XtreamServer, action: String?, extraQuery: [URLQueryItem]) throws -> URL {
        guard var components = URLComponents(string: "\(server.normalizedBaseURL)/player_api.php") else {
            throw XtreamAPIError.invalidURL
        }
        var items = [
            URLQueryItem(name: "username", value: server.username),
            URLQueryItem(name: "password", value: server.password),
        ]
        if let action {
            items.append(URLQueryItem(name: "action", value: action))
        }
        items.append(contentsOf: extraQuery)
        components.queryItems = items
        guard let url = components.url else {
            throw XtreamAPIError.invalidURL
        }
        return url
    }

    private func fetchJSON<T: Decodable>(url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("goroIPTV/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw XtreamAPIError.httpError(http.statusCode)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw XtreamAPIError.decodingFailed(error.localizedDescription)
        }
    }

    private func fetchArrayOrEmpty<T: Decodable>(url: URL) async throws -> [T] {
        var request = URLRequest(url: url)
        request.setValue("goroIPTV/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw XtreamAPIError.httpError(http.statusCode)
        }
        if let array = try? JSONDecoder().decode([T].self, from: data) {
            return array
        }
        // Some Xtream servers return `{}` or `[]` when a section is empty.
        if let trimmed = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
           trimmed == "{}" || trimmed == "[]" || trimmed.isEmpty {
            return []
        }
        return try JSONDecoder().decode([T].self, from: data)
    }
}
