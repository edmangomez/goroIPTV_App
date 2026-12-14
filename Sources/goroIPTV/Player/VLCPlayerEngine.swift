import AVFoundation
import Foundation
import Observation
import SwiftUI
import UIKit

#if canImport(MobileVLCKit)
import MobileVLCKit
#endif

private final class UncheckedSendableBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) {
        self.value = value
    }
}

@MainActor
@Observable
final class VLCPlayerEngine: PlaybackEngineProtocol {
    var isPlaying = false
    var isBuffering = true
    var currentTime: Double = 0
    var duration: Double = 0
    var isMuted = false
    var playbackRate: Float = 1.0
    var aspectMode: VideoAspectMode = .fit {
        didSet {
            applyAspectMode()
        }
    }
    var errorMessage: String?
    var diagnosticDetail: String?
    var audioTracks: [MediaTrackOption] = []
    var subtitleTracks: [MediaTrackOption] = []

    var hardwareAcceleration = true

    private var currentItem: PlaybackItem?
    private var preferredSubtitleLanguage = "es"
    private var didTryFallback = false
    private var didSeekToStart = false
    private var didApplyPreferredSubtitle = false
    private var didReceivePlaybackStart = false
    private var resumeSeekAttempts = 0
    private var lastSeekAttemptAt: Date = .distantPast

    var isAwaitingInitialSeek: Bool {
        !didSeekToStart && !(currentItem?.isLive ?? true) && (currentItem?.startPositionSeconds ?? 0) > 3
    }

    private var watchdogTask: Task<Void, Never>?
    private var foregroundRecoveryTask: Task<Void, Never>?
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var savedVideoTrackIndex: Int32?
    private var wasInBackground = false
    private var wasPlayingBeforeBackground = false
    private var backgroundResumeTime: Double = 0

    #if canImport(MobileVLCKit)
    private var mediaPlayer: VLCMediaPlayer?
    private let delegateProxy = VLCDelegateProxy()
    private let memoryLogger = VLCMemoryLogger()
    private weak var drawableView: UIView?
    private var pendingURL: URL?
    #endif

    init() {
        configureAudioSession()
        attachLifecycleObservers()
        #if canImport(MobileVLCKit)
        delegateProxy.onStateChanged = { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleStateChanged()
            }
        }
        delegateProxy.onTimeChanged = { [weak self] in
            Task { @MainActor [weak self] in
                self?.handleTimeChanged()
            }
        }
        #endif
    }

    func attachDrawable(_ view: UIView) {
        #if canImport(MobileVLCKit)
        guard drawableView !== view else { return }
        drawableView = view
        mediaPlayer?.drawable = view
        applyAspectMode()
        if let url = pendingURL {
            pendingURL = nil
            startMedia(url: url)
        }
        #endif
    }

    func load(item: PlaybackItem, preferredSubtitleLanguage: String) {
        stopInternal(clearDrawable: false)
        configureAudioSession()
        if lifecycleObservers.isEmpty {
            attachLifecycleObservers()
        }
        self.currentItem = item
        self.preferredSubtitleLanguage = preferredSubtitleLanguage
        self.didTryFallback = false
        self.didSeekToStart = false
        self.didApplyPreferredSubtitle = false
        self.didReceivePlaybackStart = false
        self.resumeSeekAttempts = 0
        self.lastSeekAttemptAt = .distantPast

        #if canImport(MobileVLCKit)
        memoryLogger.clear()
        #endif

        let host = item.url.host ?? "server"
        let ext = item.containerExtension.isEmpty ? item.url.pathExtension : item.containerExtension
        diagnosticDetail = "VLC • \(ext.uppercased()) • \(host)"

        // Connect directly with LibVLC without pre-probing so single-connection Xtream slots are never consumed.
        loadURL(item.url)
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        #if canImport(MobileVLCKit)
        guard let mediaPlayer else { return }
        mediaPlayer.play()
        if playbackRate != 1.0 && !(currentItem?.isLive ?? false) {
            mediaPlayer.rate = playbackRate
        }
        #endif
    }

    func pause() {
        #if canImport(MobileVLCKit)
        mediaPlayer?.pause()
        isPlaying = false
        #endif
    }

    func seek(to seconds: Double) {
        guard !(currentItem?.isLive ?? false) else { return }
        #if canImport(MobileVLCKit)
        guard let mediaPlayer else { return }
        let maxDur = duration > 0 ? duration : seconds
        let clamped = max(0, min(seconds, maxDur))
        let millis = Int32(min(clamped * 1000.0, Double(Int32.max - 1)))
        mediaPlayer.time = VLCTime(int: millis)
        if duration > 5 {
            let ratio = Float(min(max(clamped / duration, 0.0), 0.995))
            if abs(Double(mediaPlayer.time.intValue) / 1000.0 - clamped) > 5 {
                mediaPlayer.position = ratio
            }
        }
        currentTime = clamped
        #endif
    }

    func skip(by seconds: Double) {
        guard !(currentItem?.isLive ?? false) else { return }
        seek(to: currentTime + seconds)
    }

    func toggleMute() {
        isMuted.toggle()
        #if canImport(MobileVLCKit)
        mediaPlayer?.audio?.isMuted = isMuted
        #endif
    }

    func setRate(_ rate: Float) {
        playbackRate = rate
        #if canImport(MobileVLCKit)
        if isPlaying && !(currentItem?.isLive ?? false) {
            mediaPlayer?.rate = rate
        }
        #endif
    }

    func selectAudioTrack(id: String) {
        #if canImport(MobileVLCKit)
        guard let mediaPlayer else { return }
        if id == "auto" {
            if let firstValid = audioTracks.first(where: { $0.id != "auto" && $0.id != "-1" }),
               let idx = Int32(firstValid.id) {
                mediaPlayer.currentAudioTrackIndex = idx
            }
        } else if let idx = Int32(id) {
            mediaPlayer.currentAudioTrackIndex = idx
        }
        refreshTracks()
        #endif
    }

    func selectSubtitleTrack(id: String?) {
        #if canImport(MobileVLCKit)
        guard let mediaPlayer else { return }
        if let id, let idx = Int32(id) {
            mediaPlayer.currentVideoSubTitleIndex = idx
        } else {
            mediaPlayer.currentVideoSubTitleIndex = -1
        }
        refreshTracks()
        #endif
    }

    func refreshTracksNow() {
        #if canImport(MobileVLCKit)
        refreshTracks()
        #endif
    }

    func retry() {
        guard let currentItem else { return }
        load(item: currentItem, preferredSubtitleLanguage: preferredSubtitleLanguage)
    }

    func stop() {
        for observer in lifecycleObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        lifecycleObservers.removeAll()
        foregroundRecoveryTask?.cancel()
        foregroundRecoveryTask = nil
        savedVideoTrackIndex = nil
        wasInBackground = false
        wasPlayingBeforeBackground = false
        stopInternal(clearDrawable: true)
    }

    // MARK: - Private

    private func stopInternal(clearDrawable: Bool) {
        watchdogTask?.cancel()
        watchdogTask = nil
        foregroundRecoveryTask?.cancel()
        foregroundRecoveryTask = nil

        #if canImport(MobileVLCKit)
        pendingURL = nil
        if let playerToStop = mediaPlayer {
            playerToStop.delegate = nil
            playerToStop.drawable = nil
            mediaPlayer = nil
            let box = UncheckedSendableBox(playerToStop)
            DispatchQueue.global(qos: .userInitiated).async {
                box.value.stop()
                box.value.media = nil
            }
        }
        if clearDrawable {
            drawableView = nil
        }
        #endif
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setActive(true)
    }

    private func attachLifecycleObservers() {
        let bg = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.wasInBackground = true
                self.wasPlayingBeforeBackground = self.isPlaying
                self.backgroundResumeTime = self.currentTime
                #if canImport(MobileVLCKit)
                guard let mediaPlayer = self.mediaPlayer, self.isPlaying else { return }
                let currentIdx = mediaPlayer.currentVideoTrackIndex
                if currentIdx != -1 {
                    self.savedVideoTrackIndex = currentIdx
                    mediaPlayer.currentVideoTrackIndex = -1
                }
                #endif
            }
        }
        let active = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.wasInBackground else { return }
                self.wasInBackground = false
                self.configureAudioSession()
                #if canImport(MobileVLCKit)
                self.foregroundRecoveryTask?.cancel()
                self.foregroundRecoveryTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(150))
                    guard let self, !Task.isCancelled else { return }
                    let resumeTime = self.currentTime > 3 ? self.currentTime : self.backgroundResumeTime

                    if self.savedVideoTrackIndex != nil || self.wasPlayingBeforeBackground {
                        self.savedVideoTrackIndex = nil
                        self.reloadForForeground(resumeAt: resumeTime)
                        return
                    }

                    if let drawableView = self.drawableView {
                        self.mediaPlayer?.drawable = drawableView
                        self.applyAspectMode()
                    }
                    if let player = self.mediaPlayer {
                        let st = player.state
                        if st == .stopped || st == .ended || st == .error {
                            self.reloadForForeground(resumeAt: resumeTime)
                        }
                    } else if self.currentItem != nil {
                        self.reloadForForeground(resumeAt: resumeTime)
                    }
                }
                #endif
            }
        }
        lifecycleObservers = [bg, active]
    }

    private func reloadForForeground(resumeAt resumeTime: Double) {
        guard let item = currentItem else { return }
        let targetStart = item.isLive ? 0 : resumeTime
        let refreshedItem = PlaybackItem(
            id: item.id,
            title: item.title,
            subtitle: item.subtitle,
            url: item.url,
            fallbackURL: item.fallbackURL,
            isLive: item.isLive,
            posterURL: item.posterURL,
            startPositionSeconds: targetStart,
            contentType: item.contentType,
            streamId: item.streamId,
            seriesId: item.seriesId,
            episodeId: item.episodeId,
            containerExtension: item.containerExtension
        )
        load(item: refreshedItem, preferredSubtitleLanguage: preferredSubtitleLanguage)
    }

    private func loadURL(_ url: URL) {
        errorMessage = nil
        isBuffering = true
        isPlaying = false
        currentTime = 0
        duration = 0
        audioTracks = []
        subtitleTracks = []

        #if canImport(MobileVLCKit)
        if drawableView == nil {
            pendingURL = url
            return
        }
        startMedia(url: url)
        #else
        errorMessage = "MobileVLCKit is not available in this build."
        isBuffering = false
        #endif
    }

    #if canImport(MobileVLCKit)
    private func createFreshPlayer() -> VLCMediaPlayer {
        var options = [
            "--http-user-agent=VLC/3.0.18 LibVLC/3.0.18",
            "--network-caching=2500",
            "--live-caching=2000",
            "--file-caching=2500",
            "--http-reconnect",
            "--no-drop-late-frames",
            "--no-skip-frames",
        ]
        if !hardwareAcceleration {
            options.append("--avcodec-hw=none")
        }
        let player = VLCMediaPlayer(options: options)
        player.libraryInstance.loggers = [memoryLogger]
        player.delegate = delegateProxy
        if let drawableView {
            player.drawable = drawableView
        }
        player.audio?.isMuted = isMuted
        return player
    }

    private func startMedia(url: URL) {
        let player = createFreshPlayer()
        mediaPlayer = player

        let media = VLCMedia(url: url)
        var mediaOptions: [String: Any] = [
            "network-caching": 2500,
            "http-reconnect": true,
        ]
        if let start = currentItem?.startPositionSeconds, !(currentItem?.isLive ?? true), start > 3 {
            mediaOptions["start-time"] = Int(start)
        }
        media.addOptions(mediaOptions)
        player.media = media
        if let drawableView {
            player.drawable = drawableView
        }
        applyAspectMode()
        player.play()

        startWatchdog()
    }

    private func startWatchdog() {
        watchdogTask?.cancel()
        watchdogTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let self else { return }
            if !self.didReceivePlaybackStart && self.errorMessage == nil {
                if !self.didTryFallback, let alt = self.fallbackCandidateURL() {
                    self.didTryFallback = true
                    self.stopInternal(clearDrawable: false)
                    self.loadURL(alt)
                    return
                }
                self.stopInternal(clearDrawable: false)
                self.isBuffering = false
                self.isPlaying = false
                self.updateDiagnosticWithLogs()
                self.errorMessage = "Stream timed out while opening."
            }
        }
    }

    private func fallbackCandidateURL() -> URL? {
        guard let currentItem else { return nil }
        if let explicit = currentItem.fallbackURL {
            return explicit
        }
        let ext = currentItem.containerExtension.isEmpty ? currentItem.url.pathExtension : currentItem.containerExtension
        return XtreamAPIClient.alternateContainerURL(
            for: currentItem.url,
            isLive: currentItem.isLive,
            currentExtension: ext
        )
    }

    private func updateDiagnosticWithLogs() {
        let host = currentItem?.url.host ?? "server"
        let ext = (currentItem?.containerExtension.isEmpty == false ? currentItem?.containerExtension : currentItem?.url.pathExtension) ?? ""
        let header = "VLC • \(ext.uppercased()) • \(host)"
        let logTail = memoryLogger.recentSummary()
        diagnosticDetail = logTail.isEmpty ? header : "\(header)\n\(logTail)"
    }

    private func applyAspectMode() {
        guard let mediaPlayer else { return }
        switch aspectMode {
        case .fit:
            mediaPlayer.videoAspectRatio = nil
            mediaPlayer.videoCropGeometry = nil
            mediaPlayer.scaleFactor = 0
        case .fill:
            mediaPlayer.videoAspectRatio = nil
            if let view = drawableView, view.bounds.width > 0, view.bounds.height > 0 {
                let w = Int(view.bounds.width)
                let h = Int(view.bounds.height)
                let ratio = "\(w):\(h)"
                ratio.withCString { ptr in
                    mediaPlayer.videoCropGeometry = UnsafeMutablePointer(mutating: ptr)
                }
            }
            mediaPlayer.scaleFactor = 0
        }
    }

    private func handleStateChanged() {
        guard let mediaPlayer else { return }
        switch mediaPlayer.state {
        case .opening, .buffering:
            isBuffering = true
        case .playing:
            didReceivePlaybackStart = true
            watchdogTask?.cancel()
            isBuffering = false
            isPlaying = true
            errorMessage = nil
            updateDuration()
            performInitialSeekIfNeeded()
            refreshTracks(applyPreferredSubtitle: !didApplyPreferredSubtitle)
            didApplyPreferredSubtitle = true
        case .paused:
            isBuffering = false
            isPlaying = false
        case .stopped, .ended:
            isBuffering = false
            isPlaying = false
        case .error:
            watchdogTask?.cancel()
            if !didTryFallback, let fallback = fallbackCandidateURL() {
                didTryFallback = true
                stopInternal(clearDrawable: false)
                loadURL(fallback)
                return
            }
            isBuffering = false
            isPlaying = false
            updateDiagnosticWithLogs()
            errorMessage = "VLC could not open this stream."
        case .esAdded:
            refreshTracks(applyPreferredSubtitle: !didApplyPreferredSubtitle)
        @unknown default:
            break
        }
    }

    private func handleTimeChanged() {
        guard let mediaPlayer else { return }
        updateDuration()
        let ms = mediaPlayer.time.intValue
        if ms >= 0 {
            currentTime = Double(ms) / 1000.0
            if ms > 0 {
                didReceivePlaybackStart = true
                watchdogTask?.cancel()
                isPlaying = true
                isBuffering = false
            }
        }
        performInitialSeekIfNeeded()
        if audioTracks.isEmpty && currentTime >= 1.0 {
            refreshTracks(applyPreferredSubtitle: !didApplyPreferredSubtitle)
            didApplyPreferredSubtitle = true
        }
    }

    private func performInitialSeekIfNeeded() {
        guard let mediaPlayer,
              let currentItem,
              !didSeekToStart,
              !currentItem.isLive,
              currentItem.startPositionSeconds > 3 else { return }

        let target = currentItem.startPositionSeconds
        // If VLC already landed near target via start-time or a prior seek, mark complete.
        if abs(currentTime - target) <= 8 {
            didSeekToStart = true
            return
        }

        guard mediaPlayer.isPlaying, mediaPlayer.isSeekable, (duration > 5 || currentTime >= 0.5) else {
            return
        }

        let now = Date()
        guard now.timeIntervalSince(lastSeekAttemptAt) >= 1.2 else { return }
        lastSeekAttemptAt = now
        resumeSeekAttempts += 1

        let millis = Int32(min(target * 1000.0, Double(Int32.max - 1)))
        if duration > 5 {
            let ratio = Float(min(max(target / duration, 0.0), 0.995))
            mediaPlayer.position = ratio
        }
        mediaPlayer.time = VLCTime(int: millis)
        currentTime = target

        if resumeSeekAttempts >= 3 {
            didSeekToStart = true
        }
    }

    private func updateDuration() {
        if let length = mediaPlayer?.media?.length.intValue, length > 0 {
            duration = Double(length) / 1000.0
        }
    }

    private func refreshTracks(applyPreferredSubtitle: Bool = false) {
        guard let mediaPlayer else { return }

        let currentAudio = mediaPlayer.currentAudioTrackIndex
        if let names = mediaPlayer.audioTrackNames as? [String],
           let indexes = mediaPlayer.audioTrackIndexes as? [NSNumber] {
            var list: [MediaTrackOption] = []
            for (name, idxNum) in zip(names, indexes) {
                let idx = idxNum.int32Value
                if idx == -1 || isDisableTrackName(name) { continue }
                list.append(MediaTrackOption(
                    id: String(idx),
                    displayName: name,
                    languageCode: nil,
                    isSelected: idx == currentAudio
                ))
            }
            audioTracks = list
        }

        if let names = mediaPlayer.videoSubTitlesNames as? [String],
           let indexes = mediaPlayer.videoSubTitlesIndexes as? [NSNumber] {
            if applyPreferredSubtitle && !preferredSubtitleLanguage.isEmpty && preferredSubtitleLanguage != "off" {
                let target = preferredSubtitleLanguage.lowercased()
                let matchPair = zip(names, indexes).first { name, idxNum in
                    let idx = idxNum.int32Value
                    guard idx != -1 && !isDisableTrackName(name) else { return false }
                    let lower = name.lowercased()
                    if target == "es" {
                        return lower.contains("span") || lower.contains("espa") || lower.contains("lat") || lower.contains("[es")
                    }
                    if target == "en" {
                        return lower.contains("eng") || lower.contains("[en")
                    }
                    return lower.contains(target)
                }
                if let (_, idxNum) = matchPair {
                    mediaPlayer.currentVideoSubTitleIndex = idxNum.int32Value
                }
            }

            let currentSub = mediaPlayer.currentVideoSubTitleIndex
            var subs: [MediaTrackOption] = []
            for (name, idxNum) in zip(names, indexes) {
                let idx = idxNum.int32Value
                if idx == -1 || isDisableTrackName(name) { continue }
                subs.append(MediaTrackOption(
                    id: String(idx),
                    displayName: name,
                    languageCode: nil,
                    isSelected: idx == currentSub
                ))
            }
            subtitleTracks = subs
        }
    }

    private func isDisableTrackName(_ name: String) -> Bool {
        let lower = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower == "disable" || lower == "disabled" || lower == "desactivar"
    }
    #endif
}

#if canImport(MobileVLCKit)
private final class VLCDelegateProxy: NSObject, VLCMediaPlayerDelegate, @unchecked Sendable {
    var onStateChanged: (@Sendable () -> Void)?
    var onTimeChanged: (@Sendable () -> Void)?

    func mediaPlayerStateChanged(_ aNotification: Notification) {
        onStateChanged?()
    }

    func mediaPlayerTimeChanged(_ aNotification: Notification) {
        onTimeChanged?()
    }
}

private final class VLCMemoryLogger: NSObject, VLCLogging, @unchecked Sendable {
    var level: VLCLogLevel = .warning

    private let lock = NSLock()
    private var entries: [String] = []

    func clear() {
        lock.lock()
        entries.removeAll()
        lock.unlock()
    }

    func recentSummary() -> String {
        lock.lock()
        let copy = entries
        lock.unlock()
        return copy.joined(separator: " | ")
    }

    func handleMessage(_ message: String, logLevel level: VLCLogLevel, context: VLCLogContext?) {
        let trimmed = redactCredentials(in: message.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return }
        let prefix = context?.module ?? "vlc"
        let line = "[\(prefix)] \(trimmed)"
        lock.lock()
        entries.append(line)
        if entries.count > 3 {
            entries.removeFirst(entries.count - 3)
        }
        lock.unlock()
    }

    private func redactCredentials(in text: String) -> String {
        let pattern = #"/(live|movie|series)/[^/\s]+/[^/\s]+/"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: "/$1/***/***/")
    }
}
#endif

struct VLCPlayerSurfaceView: UIViewRepresentable {
    let engine: VLCPlayerEngine

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        view.clipsToBounds = true
        view.isUserInteractionEnabled = false
        engine.attachDrawable(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        engine.attachDrawable(uiView)
    }
}
