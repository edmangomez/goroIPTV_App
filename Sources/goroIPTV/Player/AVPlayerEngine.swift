import AVFoundation
import AVKit
import Foundation
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class AVPlayerEngine: PlaybackEngineProtocol {
    var isPlaying = false
    var isBuffering = true
    var currentTime: Double = 0
    var duration: Double = 0
    var isMuted = false
    var playbackRate: Float = 1.0
    var aspectMode: VideoAspectMode = .fit
    var errorMessage: String?
    var diagnosticDetail: String?
    var audioTracks: [MediaTrackOption] = []
    var subtitleTracks: [MediaTrackOption] = []
    var isPiPPossible = false
    var isPiPActive = false
    var pendingAutoPiP = false
    var pipErrorMessage: String?

    var isAwaitingInitialSeek: Bool {
        !didSeekToStart && !(currentItem?.isLive ?? true) && (currentItem?.startPositionSeconds ?? 0) > 3
    }

    let player = AVPlayer()

    private var currentItem: PlaybackItem?
    private var preferredSubtitleLanguage = "es"
    private var didTryFallback = false
    private var didSeekToStart = false
    private var loadTask: Task<Void, Never>?

    private var timeObserverToken: Any?
    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var pipController: AVPictureInPictureController?
    private var pipPossibleObservation: NSKeyValueObservation?
    private let pipDelegateProxy = PiPDelegateProxy()
    private weak var attachedLayer: AVPlayerLayer?
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var wasInBackground = false
    private var wasPlayingBeforeBackground = false
    private var backgroundResumeTime: Double = 0

    init() {
        configureAudioSession()
        player.automaticallyWaitsToMinimizeStalling = true
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
        pipDelegateProxy.onWillStart = { [weak self] in
            Task { @MainActor [weak self] in
                self?.isPiPActive = true
                self?.pendingAutoPiP = false
            }
        }
        pipDelegateProxy.onDidStop = { [weak self] in
            Task { @MainActor [weak self] in
                self?.isPiPActive = false
            }
        }
        pipDelegateProxy.onFailedToStart = { [weak self] errText in
            Task { @MainActor [weak self] in
                self?.isPiPActive = false
                self?.pendingAutoPiP = false
                self?.pipErrorMessage = errText
            }
        }
        attachPlayerObservers()
        attachLifecycleObservers()
    }

    func load(item: PlaybackItem, preferredSubtitleLanguage: String) {
        loadTask?.cancel()
        loadTask = nil
        configureAudioSession()
        if timeObserverToken == nil || timeControlObservation == nil {
            attachPlayerObservers()
        }
        if lifecycleObservers.isEmpty {
            attachLifecycleObservers()
        }
        self.currentItem = item
        self.preferredSubtitleLanguage = preferredSubtitleLanguage
        self.didTryFallback = false
        self.didSeekToStart = false
        self.errorMessage = nil
        self.pipErrorMessage = nil
        self.isBuffering = true
        self.isPlaying = false

        let ext = item.containerExtension.isEmpty ? item.url.pathExtension : item.containerExtension
        let host = item.url.host ?? "server"
        self.diagnosticDetail = "AV • \(ext.uppercased()) • \(host)"

        // Load directly without pre-probing so single-connection Xtream slots are never consumed.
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
        configureAudioSession()
        player.play()
        if playbackRate != 1.0 && !(currentItem?.isLive ?? false) {
            player.rate = playbackRate
        }
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func seek(to seconds: Double) {
        guard !(currentItem?.isLive ?? false) else { return }
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        let cmTime = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
    }

    func skip(by seconds: Double) {
        guard !(currentItem?.isLive ?? false) else { return }
        seek(to: currentTime + seconds)
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }

    func setRate(_ rate: Float) {
        playbackRate = rate
        if isPlaying && !(currentItem?.isLive ?? false) {
            player.rate = rate
        }
    }

    func selectAudioTrack(id: String) {
        guard let item = player.currentItem else { return }
        Task { @MainActor [weak self] in
            guard let self,
                  let group = try? await item.asset.loadMediaSelectionGroup(for: .audible) else { return }
            if id == "auto" {
                item.selectMediaOptionAutomatically(in: group)
            } else if let idx = Int(id), group.options.indices.contains(idx) {
                item.select(group.options[idx], in: group)
            }
            await refreshMediaTracks()
        }
    }

    func selectSubtitleTrack(id: String?) {
        guard let item = player.currentItem else { return }
        Task { @MainActor [weak self] in
            guard let self,
                  let group = try? await item.asset.loadMediaSelectionGroup(for: .legible) else { return }
            if let id, let idx = Int(id), group.options.indices.contains(idx) {
                item.select(group.options[idx], in: group)
            } else {
                item.select(nil, in: group)
            }
            await refreshMediaTracks()
        }
    }

    func refreshTracksNow() {
        Task { @MainActor [weak self] in
            await self?.refreshMediaTracks(applyPreferredSubtitle: false)
        }
    }

    func retry() {
        guard let currentItem else { return }
        load(item: currentItem, preferredSubtitleLanguage: preferredSubtitleLanguage)
    }

    func togglePictureInPicture() {
        configureAudioSession()
        pipErrorMessage = nil
        if pipController == nil, let layer = attachedLayer {
            attachPlayerLayer(layer)
        }
        guard let pipController else { return }
        if pipController.isPictureInPictureActive {
            pipController.stopPictureInPicture()
        } else if pipController.isPictureInPicturePossible {
            pipController.startPictureInPicture()
        } else {
            pendingAutoPiP = true
            player.play()
        }
    }

    func attachPlayerLayer(_ layer: AVPlayerLayer) {
        if layer.player !== player {
            layer.player = player
        }
        guard attachedLayer !== layer || pipController == nil else { return }

        pipPossibleObservation?.invalidate()
        pipPossibleObservation = nil
        attachedLayer = layer

        configureAudioSession()
        if AVPictureInPictureController.isPictureInPictureSupported() {
            let controller = AVPictureInPictureController(playerLayer: layer)
            controller?.delegate = pipDelegateProxy
            controller?.canStartPictureInPictureAutomaticallyFromInline = true
            pipController = controller
            pipPossibleObservation = controller?.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] ctrl, _ in
                let possible = ctrl.isPictureInPicturePossible
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isPiPPossible = possible
                    if possible && self.pendingAutoPiP {
                        self.pendingAutoPiP = false
                        try? await Task.sleep(for: .milliseconds(250))
                        guard !Task.isCancelled,
                              self.pipController?.isPictureInPicturePossible == true,
                              self.pipController?.isPictureInPictureActive == false else { return }
                        self.pipController?.startPictureInPicture()
                    }
                }
            }
            isPiPPossible = controller?.isPictureInPicturePossible ?? false
        }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        for observer in lifecycleObservers {
            NotificationCenter.default.removeObserver(observer)
        }
        lifecycleObservers.removeAll()
        if pipController?.isPictureInPictureActive == true {
            pipController?.stopPictureInPicture()
        }
        attachedLayer?.player = nil
        attachedLayer = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        statusObservation?.invalidate()
        statusObservation = nil
        pipPossibleObservation?.invalidate()
        pipPossibleObservation = nil
        pipController = nil
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
        timeControlObservation?.invalidate()
        timeControlObservation = nil
    }

    // MARK: - Private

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
                self.wasPlayingBeforeBackground = self.isPlaying || (self.player.timeControlStatus == .playing)
                self.backgroundResumeTime = self.currentTime
                let pipSupportedWithController = AVPictureInPictureController.isPictureInPictureSupported() && self.pipController != nil
                if !pipSupportedWithController {
                    self.attachedLayer?.player = nil
                }
            }
        }
        let fg = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.configureAudioSession()
                if let layer = self.attachedLayer, layer.player !== self.player {
                    layer.player = self.player
                }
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
                if let layer = self.attachedLayer, layer.player !== self.player {
                    layer.player = self.player
                }
                if self.player.currentItem?.status == .failed || (self.wasPlayingBeforeBackground && self.player.currentItem == nil) {
                    if let currentItem = self.currentItem {
                        let resumePos = currentItem.isLive ? 0 : (self.currentTime > 3 ? self.currentTime : self.backgroundResumeTime)
                        let reloadItem = PlaybackItem(
                            id: currentItem.id,
                            title: currentItem.title,
                            subtitle: currentItem.subtitle,
                            url: currentItem.url,
                            fallbackURL: currentItem.fallbackURL,
                            isLive: currentItem.isLive,
                            posterURL: currentItem.posterURL,
                            startPositionSeconds: resumePos,
                            contentType: currentItem.contentType,
                            streamId: currentItem.streamId,
                            seriesId: currentItem.seriesId,
                            episodeId: currentItem.episodeId,
                            containerExtension: currentItem.containerExtension
                        )
                        self.load(item: reloadItem, preferredSubtitleLanguage: self.preferredSubtitleLanguage)
                    }
                } else if self.wasPlayingBeforeBackground && !self.isPiPActive && self.player.timeControlStatus != .playing {
                    self.play()
                }
            }
        }
        lifecycleObservers = [bg, fg, active]
    }

    private func loadURL(_ url: URL) {
        errorMessage = nil
        isBuffering = true
        audioTracks = []
        subtitleTracks = []

        let asset = AVURLAsset(url: url, options: [
            "AVURLAssetHTTPHeaderFieldsKey": ["User-Agent": "VLC/3.0.18 LibVLC/3.0.18"]
        ])
        let playerItem = AVPlayerItem(asset: asset)
        playerItem.preferredForwardBufferDuration = 5

        statusObservation?.invalidate()
        statusObservation = playerItem.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            let status = item.status
            let errText = item.error?.localizedDescription
            Task { @MainActor [weak self] in
                self?.handleItemStatusChange(status: status, errorText: errText)
            }
        }

        player.replaceCurrentItem(with: playerItem)
        player.play()
    }

    private func handleItemStatusChange(status: AVPlayerItem.Status, errorText: String?) {
        switch status {
        case .readyToPlay:
            isBuffering = false
            errorMessage = nil
            if pendingAutoPiP, pipController?.isPictureInPicturePossible == true {
                pendingAutoPiP = false
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(250))
                    guard let self, !Task.isCancelled,
                          self.pipController?.isPictureInPicturePossible == true,
                          self.pipController?.isPictureInPictureActive == false else { return }
                    self.pipController?.startPictureInPicture()
                }
            }
            if let currentItem, !didSeekToStart, !currentItem.isLive, currentItem.startPositionSeconds > 3 {
                let target = currentItem.startPositionSeconds
                let cmTime = CMTime(seconds: target, preferredTimescale: 600)
                player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
                    Task { @MainActor [weak self] in
                        if finished {
                            self?.didSeekToStart = true
                            self?.currentTime = target
                        }
                    }
                }
            }
            Task { @MainActor [weak self] in
                await self?.refreshMediaTracks(applyPreferredSubtitle: true)
            }
        case .failed:
            if !didTryFallback, let fallback = currentItem?.fallbackURL {
                didTryFallback = true
                loadURL(fallback)
                return
            }
            isBuffering = false
            isPlaying = false
            errorMessage = errorText ?? "Failed to load stream"
        case .unknown:
            isBuffering = true
        @unknown default:
            break
        }
    }

    private func attachPlayerObservers() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            Task { @MainActor [weak self] in
                guard let self else { return }
                if seconds.isFinite && seconds >= 0 {
                    self.currentTime = seconds
                }
                if let dur = self.player.currentItem?.duration.seconds, dur.isFinite && dur > 0 {
                    self.duration = dur
                }
                if let currentItem = self.currentItem,
                   !self.didSeekToStart,
                   !currentItem.isLive,
                   currentItem.startPositionSeconds > 3,
                   self.duration > 5 {
                    self.didSeekToStart = true
                    if abs(self.currentTime - currentItem.startPositionSeconds) > 4 {
                        self.seek(to: currentItem.startPositionSeconds)
                    }
                }
            }
        }

        timeControlObservation = player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] avPlayer, _ in
            let status = avPlayer.timeControlStatus
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isBuffering = (status == .waitingToPlayAtSpecifiedRate)
                self.isPlaying = (status == .playing)
            }
        }
    }

    private func refreshMediaTracks(applyPreferredSubtitle: Bool = false) async {
        guard let item = player.currentItem else { return }

        if let audibleGroup = try? await item.asset.loadMediaSelectionGroup(for: .audible) {
            let selection = item.currentMediaSelection.selectedMediaOption(in: audibleGroup)
            var options: [MediaTrackOption] = [
                MediaTrackOption(
                    id: "auto",
                    displayName: "Auto",
                    languageCode: nil,
                    isSelected: selection == nil
                )
            ]
            for (idx, opt) in audibleGroup.options.enumerated() {
                let code = opt.locale?.language.languageCode?.identifier
                let label = opt.displayName + (code.map { " (\($0))" } ?? "")
                options.append(MediaTrackOption(
                    id: String(idx),
                    displayName: label,
                    languageCode: code,
                    isSelected: selection == opt
                ))
            }
            audioTracks = options
        }

        if let legibleGroup = try? await item.asset.loadMediaSelectionGroup(for: .legible) {
            if applyPreferredSubtitle,
               !preferredSubtitleLanguage.isEmpty,
               preferredSubtitleLanguage != "off" {
                if let match = legibleGroup.options.first(where: {
                    $0.locale?.language.languageCode?.identifier.lowercased() == preferredSubtitleLanguage.lowercased()
                }) {
                    item.select(match, in: legibleGroup)
                }
            }
            let selection = item.currentMediaSelection.selectedMediaOption(in: legibleGroup)
            var options: [MediaTrackOption] = []
            for (idx, opt) in legibleGroup.options.enumerated() {
                let code = opt.locale?.language.languageCode?.identifier
                let label = opt.displayName + (code.map { " (\($0))" } ?? "")
                options.append(MediaTrackOption(
                    id: String(idx),
                    displayName: label,
                    languageCode: code,
                    isSelected: selection == opt
                ))
            }
            subtitleTracks = options
        }
    }
}

// MARK: - UIKit Video Surface & AirPlay

final class PlayerUIView: UIView {
    var onWindowAttached: ((AVPlayerLayer) -> Void)?

    override class var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        // Safe because layerClass is AVPlayerLayer.
        layer as! AVPlayerLayer
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            onWindowAttached?(playerLayer)
        }
    }
}

struct PlayerLayerView: UIViewRepresentable {
    let engine: AVPlayerEngine
    let aspectMode: VideoAspectMode

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        view.playerLayer.player = engine.player
        view.playerLayer.videoGravity = aspectMode == .fill ? .resizeAspectFill : .resizeAspect
        view.onWindowAttached = { [weak engine] layer in
            Task { @MainActor in
                engine?.attachPlayerLayer(layer)
            }
        }
        if view.window != nil {
            engine.attachPlayerLayer(view.playerLayer)
        }
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        if uiView.playerLayer.player !== engine.player {
            uiView.playerLayer.player = engine.player
        }
        uiView.playerLayer.videoGravity = aspectMode == .fill ? .resizeAspectFill : .resizeAspect
        uiView.onWindowAttached = { [weak engine] layer in
            Task { @MainActor in
                engine?.attachPlayerLayer(layer)
            }
        }
        if uiView.window != nil {
            engine.attachPlayerLayer(uiView.playerLayer)
        }
    }
}

struct AirPlayRouteButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = UIColor(Theme.accent)
        view.prioritizesVideoDevices = true
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

private final class PiPDelegateProxy: NSObject, AVPictureInPictureControllerDelegate, @unchecked Sendable {
    var onWillStart: (@Sendable () -> Void)?
    var onDidStop: (@Sendable () -> Void)?
    var onFailedToStart: (@Sendable (String) -> Void)?

    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        onWillStart?()
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        onDidStop?()
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        onFailedToStart?(error.localizedDescription)
    }

    func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }
}
