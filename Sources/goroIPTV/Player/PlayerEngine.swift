import Foundation

struct PlaybackItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let url: URL
    let fallbackURL: URL?
    let isLive: Bool
    let posterURL: String
    let startPositionSeconds: Double
    let contentType: WatchContentType?
    let streamId: Int
    let seriesId: Int?
    let episodeId: String?
    let containerExtension: String
}

struct MediaTrackOption: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
    let languageCode: String?
    let isSelected: Bool
}

enum VideoAspectMode: String, CaseIterable, Sendable {
    case fit
    case fill
}

@MainActor
protocol PlaybackEngineProtocol: AnyObject {
    var isPlaying: Bool { get }
    var isBuffering: Bool { get }
    var isAwaitingInitialSeek: Bool { get }
    var currentTime: Double { get }
    var duration: Double { get }
    var isMuted: Bool { get }
    var playbackRate: Float { get }
    var aspectMode: VideoAspectMode { get set }
    var errorMessage: String? { get }
    var diagnosticDetail: String? { get }
    var audioTracks: [MediaTrackOption] { get }
    var subtitleTracks: [MediaTrackOption] { get }

    func load(item: PlaybackItem, preferredSubtitleLanguage: String)
    func togglePlayPause()
    func play()
    func pause()
    func seek(to seconds: Double)
    func skip(by seconds: Double)
    func toggleMute()
    func setRate(_ rate: Float)
    func selectAudioTrack(id: String)
    func selectSubtitleTrack(id: String?)
    func refreshTracksNow()
    func retry()
    func stop()
}
