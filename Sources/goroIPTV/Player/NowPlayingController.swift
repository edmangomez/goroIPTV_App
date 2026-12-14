import Foundation
import MediaPlayer

@MainActor
final class NowPlayingController {
    private weak var engine: (any PlaybackEngineProtocol)?
    private var currentItem: PlaybackItem?
    private var skipSeconds: Double = 10
    private var isConfigured = false

    func configure(item: PlaybackItem, engine: any PlaybackEngineProtocol, skipSeconds: Int) {
        self.currentItem = item
        self.engine = engine
        self.skipSeconds = Double(max(5, skipSeconds))

        if !isConfigured {
            isConfigured = true
            registerRemoteCommands()
        }

        let center = MPRemoteCommandCenter.shared()
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: self.skipSeconds)]
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: self.skipSeconds)]
        center.skipBackwardCommand.isEnabled = !item.isLive
        center.skipForwardCommand.isEnabled = !item.isLive
        center.changePlaybackPositionCommand.isEnabled = !item.isLive

        update(currentTime: engine.currentTime, duration: engine.duration, isPlaying: engine.isPlaying, rate: engine.playbackRate)
    }

    func update(currentTime: Double, duration: Double, isPlaying: Bool, rate: Float) {
        guard let item = currentItem else { return }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: item.title,
            MPNowPlayingInfoPropertyIsLiveStream: item.isLive,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0.0,
        ]
        if !item.subtitle.isEmpty {
            info[MPMediaItemPropertyArtist] = item.subtitle
        }
        if !item.isLive {
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentTime
            if duration > 0 {
                info[MPMediaItemPropertyPlaybackDuration] = duration
            }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func clear() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
        center.skipBackwardCommand.removeTarget(nil)
        center.skipForwardCommand.removeTarget(nil)
        center.changePlaybackPositionCommand.removeTarget(nil)
        isConfigured = false
        engine = nil
        currentItem = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func registerRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.engine?.play()
            }
            return .success
        }

        center.pauseCommand.isEnabled = true
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.engine?.pause()
            }
            return .success
        }

        center.togglePlayPauseCommand.isEnabled = true
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.engine?.togglePlayPause()
            }
            return .success
        }

        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.engine?.skip(by: -self.skipSeconds)
            }
            return .success
        }

        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.engine?.skip(by: self.skipSeconds)
            }
            return .success
        }

        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let targetSeconds = posEvent.positionTime
            Task { @MainActor [weak self] in
                self?.engine?.seek(to: targetSeconds)
            }
            return .success
        }
    }
}
