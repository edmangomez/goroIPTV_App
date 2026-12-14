import SwiftUI

struct CustomPlayerView: View {
    @Environment(AppState.self) private var appState

    let item: PlaybackItem

    @State private var avEngine = AVPlayerEngine()
    @State private var vlcEngine = VLCPlayerEngine()
    @State private var nowPlaying = NowPlayingController()
    @State private var usingVLC = false
    @State private var didAutoFallback = false
    @State private var didClose = false

    @State private var showControls = true
    @State private var isLocked = false
    @State private var showAudioSheet = false
    @State private var showSubtitleSheet = false
    @State private var showChannelListSheet = false
    @State private var pipNoticeMessage: String?
    @State private var pipNoticeTask: Task<Void, Never>?
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    @State private var hideControlsTask: Task<Void, Never>?
    @State private var lastSavedAt: Date = .distantPast

    private var activeEngine: any PlaybackEngineProtocol {
        usingVLC ? vlcEngine : avEngine
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                Color.black.ignoresSafeArea()

                if usingVLC {
                    VLCPlayerSurfaceView(engine: vlcEngine)
                        .ignoresSafeArea()
                } else {
                    PlayerLayerView(engine: avEngine, aspectMode: avEngine.aspectMode)
                        .ignoresSafeArea()
                }

                // Single instant hit-testable tap layer
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        toggleControlsVisibility()
                    }
                    .zIndex(2)

                // Buffering Spinner
                if activeEngine.isBuffering && activeEngine.errorMessage == nil {
                    ProgressView()
                        .tint(Theme.accent)
                        .scaleEffect(1.3)
                        .allowsHitTesting(false)
                        .zIndex(5)
                }

                // Always-accessible subtle Back button when controls are hidden and unlocked
                if !showControls && !isLocked && activeEngine.errorMessage == nil {
                    VStack {
                        HStack {
                            Button {
                                closePlayer()
                            } label: {
                                Image(systemName: "arrow.left")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.85))
                                    .frame(width: 40, height: 40)
                                    .background(Color.black.opacity(0.45))
                                    .clipShape(Circle())
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 14)
                        Spacer()
                    }
                    .zIndex(9)
                }

                // Controls Overlay
                if showControls || activeEngine.errorMessage != nil {
                    if isLocked {
                        lockedOverlay
                            .zIndex(10)
                    } else {
                        controlsOverlay(isLandscape: isLandscape)
                            .zIndex(10)
                    }
                }

                // Error Overlay
                if let errorMessage = activeEngine.errorMessage {
                    errorOverlay(message: errorMessage)
                        .zIndex(15)
                }

                if let pipNoticeMessage {
                    VStack {
                        Text(pipNoticeMessage)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.84))
                            .overlay(
                                Capsule().stroke(Theme.accent.opacity(0.6), lineWidth: 1)
                            )
                            .clipShape(Capsule())
                            .padding(.top, 68)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .zIndex(12)
                }
            }
        }
        .statusBarHidden(true)
        .onAppear {
            didClose = false
            OrientationManager.shared.allowAllPlayerOrientations()
            startInitialPlayback()
        }
        .onDisappear {
            cleanupOnExit()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            saveCurrentProgress()
            updateNowPlayingInfo()
        }
        .onChange(of: avEngine.currentTime) { _, newValue in
            guard !usingVLC else { return }
            handleTimeUpdate(newValue)
        }
        .onChange(of: vlcEngine.currentTime) { _, newValue in
            guard usingVLC else { return }
            handleTimeUpdate(newValue)
        }
        .onChange(of: avEngine.isPlaying) { _, _ in
            guard !usingVLC else { return }
            updateNowPlayingInfo()
        }
        .onChange(of: vlcEngine.isPlaying) { _, _ in
            guard usingVLC else { return }
            updateNowPlayingInfo()
        }
        .onChange(of: avEngine.errorMessage) { _, err in
            guard !usingVLC, err != nil,
                  appState.settings.playerBackend == .auto,
                  !didAutoFallback else { return }
            didAutoFallback = true
            switchEngine(toVLC: true)
        }
        .onChange(of: vlcEngine.errorMessage) { _, err in
            guard usingVLC, err != nil,
                  appState.settings.playerBackend == .auto,
                  !didAutoFallback else { return }
            let ext = item.containerExtension.lowercased()
            if ["mp4", "m4v", "mov", "m3u8"].contains(ext) {
                didAutoFallback = true
                switchEngine(toVLC: false)
            }
        }
        .onChange(of: item.id) { _, _ in
            didAutoFallback = false
            pipNoticeMessage = nil
            lastSavedAt = .distantPast
            let desiredVLC = resolvedShouldUseVLC(for: item)
            if !usingVLC && !desiredVLC {
                avEngine.load(
                    item: item,
                    preferredSubtitleLanguage: appState.settings.preferredSubtitleLanguage
                )
                nowPlaying.configure(
                    item: item,
                    engine: avEngine,
                    skipSeconds: appState.settings.skipDurationSeconds
                )
                showControls = true
                scheduleAutoHide()
            } else {
                avEngine.stop()
                vlcEngine.stop()
                startInitialPlayback()
                showControls = true
            }
        }
        .onChange(of: avEngine.isPiPActive) { _, active in
            if active {
                showControls = false
            }
        }
        .onChange(of: avEngine.pipErrorMessage) { _, err in
            if let err, !err.isEmpty {
                showPiPNotice(err)
            }
        }
        .sheet(isPresented: $showChannelListSheet) {
            LiveChannelSwitcherSheet(
                categoryTitle: appState.activeLiveCategoryTitle.isEmpty
                    ? appState.t(.channelsInCategory)
                    : appState.activeLiveCategoryTitle,
                channels: appState.activeLiveChannelQueue,
                currentStreamId: item.streamId,
                onSelect: { channel in
                    showChannelListSheet = false
                    appState.switchLiveChannel(to: channel)
                }
            )
            .presentationDetents([.medium, .large])
            .presentationBackground(Theme.surface)
        }
        .sheet(isPresented: $showAudioSheet) {
            TrackPickerSheet(
                title: appState.t(.audioTrack),
                icon: "music.note",
                options: activeEngine.audioTracks,
                includeOffOption: false,
                offTitle: appState.t(.offOption),
                autoTitle: appState.t(.autoOption),
                emptyMessage: appState.t(.noTracksAvailable)
            ) { selectedId in
                activeEngine.selectAudioTrack(id: selectedId ?? "auto")
                showAudioSheet = false
            }
            .presentationDetents([.medium])
            .presentationBackground(Theme.surface)
        }
        .sheet(isPresented: $showSubtitleSheet) {
            TrackPickerSheet(
                title: appState.t(.subtitles),
                icon: "captions.bubble",
                options: activeEngine.subtitleTracks,
                includeOffOption: true,
                offTitle: appState.t(.offOption),
                autoTitle: appState.t(.autoOption),
                emptyMessage: appState.t(.noTracksAvailable)
            ) { selectedId in
                activeEngine.selectSubtitleTrack(id: selectedId)
                showSubtitleSheet = false
            }
            .presentationDetents([.medium])
            .presentationBackground(Theme.surface)
        }
    }

    // MARK: - Engine Selection & Lifecycle

    private func resolvedShouldUseVLC(for targetItem: PlaybackItem) -> Bool {
        switch appState.settings.playerBackend {
        case .vlc:
            return true
        case .avplayer:
            return false
        case .auto:
            let ext = (targetItem.containerExtension.isEmpty ? targetItem.url.pathExtension : targetItem.containerExtension).lowercased()
            let avNativeExts: Set<String> = ["m3u8", "m3u", "mp4", "m4v", "mov"]
            return !avNativeExts.contains(ext)
        }
    }

    private func startInitialPlayback() {
        let shouldUseVLC = resolvedShouldUseVLC(for: item)

        usingVLC = shouldUseVLC
        vlcEngine.hardwareAcceleration = appState.settings.hardwareAcceleration

        if shouldUseVLC {
            vlcEngine.load(
                item: item,
                preferredSubtitleLanguage: appState.settings.preferredSubtitleLanguage
            )
            nowPlaying.configure(item: item, engine: vlcEngine, skipSeconds: appState.settings.skipDurationSeconds)
        } else {
            avEngine.load(
                item: item,
                preferredSubtitleLanguage: appState.settings.preferredSubtitleLanguage
            )
            nowPlaying.configure(item: item, engine: avEngine, skipSeconds: appState.settings.skipDurationSeconds)
        }
        scheduleAutoHide()
    }

    private func switchEngine(toVLC: Bool, resumePosition: Double? = nil) {
        saveCurrentProgress()
        let preservedTime = resumePosition ?? (activeEngine.currentTime > 3 ? activeEngine.currentTime : item.startPositionSeconds)
        avEngine.stop()
        vlcEngine.stop()

        usingVLC = toVLC
        showControls = true
        vlcEngine.hardwareAcceleration = appState.settings.hardwareAcceleration

        let effectiveItem: PlaybackItem
        if !item.isLive && preservedTime > 3 {
            effectiveItem = PlaybackItem(
                id: item.id,
                title: item.title,
                subtitle: item.subtitle,
                url: item.url,
                fallbackURL: item.fallbackURL,
                isLive: item.isLive,
                posterURL: item.posterURL,
                startPositionSeconds: preservedTime,
                contentType: item.contentType,
                streamId: item.streamId,
                seriesId: item.seriesId,
                episodeId: item.episodeId,
                containerExtension: item.containerExtension
            )
        } else {
            effectiveItem = item
        }

        if toVLC {
            vlcEngine.load(
                item: effectiveItem,
                preferredSubtitleLanguage: appState.settings.preferredSubtitleLanguage
            )
            nowPlaying.configure(item: effectiveItem, engine: vlcEngine, skipSeconds: appState.settings.skipDurationSeconds)
        } else {
            avEngine.load(
                item: effectiveItem,
                preferredSubtitleLanguage: appState.settings.preferredSubtitleLanguage
            )
            nowPlaying.configure(item: effectiveItem, engine: avEngine, skipSeconds: appState.settings.skipDurationSeconds)
        }
        scheduleAutoHide()
    }

    private func cleanupOnExit() {
        guard !didClose else { return }
        didClose = true
        saveCurrentProgress()
        hideControlsTask?.cancel()
        hideControlsTask = nil
        pipNoticeTask?.cancel()
        pipNoticeTask = nil
        nowPlaying.clear()
        avEngine.stop()
        vlcEngine.stop()
        OrientationManager.shared.resetAfterPlayer()
    }

    private func closePlayer() {
        cleanupOnExit()
        appState.activePlayback = nil
    }

    private func handleTimeUpdate(_ newValue: Double) {
        if !isScrubbing {
            scrubValue = newValue
        }
        updateNowPlayingInfo()
        if Date().timeIntervalSince(lastSavedAt) >= 8 {
            lastSavedAt = Date()
            saveCurrentProgress()
        }
    }

    private func updateNowPlayingInfo() {
        nowPlaying.update(
            currentTime: activeEngine.currentTime,
            duration: activeEngine.duration,
            isPlaying: activeEngine.isPlaying,
            rate: activeEngine.playbackRate
        )
    }

    // MARK: - Controls Overlay

    private func controlsOverlay(isLandscape: Bool) -> some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 12) {
                Button {
                    closePlayer()
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 42, height: 42)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if !item.subtitle.isEmpty {
                        HStack(spacing: 6) {
                            if item.isLive {
                                Circle()
                                    .fill(Theme.danger)
                                    .frame(width: 7, height: 7)
                            }
                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                if appState.settings.showClock {
                    ClockBadgeView(format: appState.settings.timeFormat)
                }

                Button {
                    switchEngine(toVLC: !usingVLC)
                } label: {
                    Text(usingVLC ? "VLC" : "AV")
                        .font(.caption2.bold())
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.6))
                        .overlay(
                            Capsule().stroke(Theme.accent.opacity(0.5), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }

                if !usingVLC {
                    AirPlayRouteButton()
                        .frame(width: 36, height: 36)

                    Button {
                        avEngine.togglePictureInPicture()
                    } label: {
                        Image(systemName: avEngine.isPiPActive ? "pip.exit" : "pip.enter")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle((avEngine.isPiPPossible || avEngine.isPiPActive) ? Theme.accent : .white.opacity(0.65))
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel(appState.t(.pipButton))
                } else if isPiPCompatibleFormat || item.isLive {
                    Button {
                        switchEngine(toVLC: false, resumePosition: item.isLive ? 0 : vlcEngine.currentTime)
                        avEngine.pendingAutoPiP = true
                    } label: {
                        Image(systemName: "pip.enter")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel(appState.t(.pipButton))
                } else {
                    Button {
                        showPiPNotice(appState.t(.pipUnavailableHint))
                    } label: {
                        Image(systemName: "pip.enter")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white.opacity(0.4))
                            .frame(width: 36, height: 36)
                    }
                    .accessibilityLabel(appState.t(.pipButton))
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 20)
            .background(
                LinearGradient(
                    colors: [.black.opacity(0.75), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Spacer()

            // Center Playback Controls
            if activeEngine.errorMessage == nil {
                HStack(spacing: 36) {
                    if !item.isLive {
                        Button {
                            activeEngine.skip(by: -Double(appState.settings.skipDurationSeconds))
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: "gobackward.\(skipIconSuffix)")
                                .font(.system(size: 32, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    } else if appState.activeLiveChannelQueue.count > 1 {
                        Button {
                            appState.switchLiveChannel(offset: -1)
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: "backward.end.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(appState.t(.previousChannel))
                    }

                    Button {
                        activeEngine.togglePlayPause()
                        scheduleAutoHide()
                    } label: {
                        Image(systemName: activeEngine.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 46, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 68, height: 68)
                    }

                    if !item.isLive {
                        Button {
                            activeEngine.skip(by: Double(appState.settings.skipDurationSeconds))
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: "goforward.\(skipIconSuffix)")
                                .font(.system(size: 32, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    } else if appState.activeLiveChannelQueue.count > 1 {
                        Button {
                            appState.switchLiveChannel(offset: 1)
                            scheduleAutoHide()
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(Color.black.opacity(0.45))
                                .clipShape(Circle())
                        }
                        .accessibilityLabel(appState.t(.nextChannel))
                    }
                }
            }

            Spacer()

            // Bottom Progress + Toolbar
            VStack(spacing: 14) {
                if !item.isLive {
                    HStack(spacing: 10) {
                        Text(formatTime(isScrubbing ? scrubValue : activeEngine.currentTime))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(minWidth: 54, alignment: .leading)

                        Slider(
                            value: Binding(
                                get: { isScrubbing ? scrubValue : activeEngine.currentTime },
                                set: { newVal in
                                    scrubValue = newVal
                                    isScrubbing = true
                                }
                            ),
                            in: 0...max(activeEngine.duration, 1),
                            onEditingChanged: { editing in
                                isScrubbing = editing
                                if !editing {
                                    activeEngine.seek(to: scrubValue)
                                }
                                scheduleAutoHide()
                            }
                        )
                        .tint(Theme.accent)

                        Text(formatTime(activeEngine.duration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white)
                            .frame(minWidth: 54, alignment: .trailing)
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(appState.t(.liveBadge))
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.danger)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())

                        if appState.activeLiveChannelQueue.count > 1 {
                            Button {
                                showChannelListSheet = true
                                scheduleAutoHide()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "list.bullet")
                                        .font(.caption2.weight(.semibold))
                                    Text(liveCategoryBadgeText)
                                        .font(.caption.weight(.medium))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.16))
                                .clipShape(Capsule())
                            }

                            Spacer(minLength: 8)

                            Button {
                                appState.switchLiveChannel(offset: -1)
                                scheduleAutoHide()
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "chevron.left")
                                    Text("CH -")
                                }
                                .font(.caption2.bold())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.16))
                                .clipShape(Capsule())
                            }
                            .accessibilityLabel(appState.t(.previousChannel))

                            Button {
                                appState.switchLiveChannel(offset: 1)
                                scheduleAutoHide()
                            } label: {
                                HStack(spacing: 3) {
                                    Text("CH +")
                                    Image(systemName: "chevron.right")
                                }
                                .font(.caption2.bold())
                                .foregroundStyle(.black)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Theme.accent)
                                .clipShape(Capsule())
                            }
                            .accessibilityLabel(appState.t(.nextChannel))
                        } else {
                            Spacer()
                        }
                    }
                }

                // Bottom Action Strip
                HStack(spacing: 14) {
                    Button {
                        activeEngine.toggleMute()
                        scheduleAutoHide()
                    } label: {
                        Image(systemName: activeEngine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }

                    Button {
                        activeEngine.refreshTracksNow()
                        showAudioSheet = true
                    } label: {
                        Image(systemName: "music.note")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }

                    Button {
                        activeEngine.refreshTracksNow()
                        showSubtitleSheet = true
                    } label: {
                        Image(systemName: "captions.bubble")
                            .font(.system(size: 18))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }

                    Spacer()

                    Button {
                        isLocked = true
                        showControls = true
                    } label: {
                        Image(systemName: "lock")
                            .font(.system(size: 17))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }

                    if !item.isLive {
                        Menu {
                            ForEach([Float(0.75), 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                Button {
                                    activeEngine.setRate(rate)
                                } label: {
                                    HStack {
                                        Text("\(String(format: "%.2g", rate))x")
                                        if activeEngine.playbackRate == rate {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "gauge.with.dots.needle.67percent")
                                .font(.system(size: 18))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                        }
                    }

                    Button {
                        activeEngine.aspectMode = activeEngine.aspectMode == .fit ? .fill : .fit
                        scheduleAutoHide()
                    } label: {
                        Text(activeEngine.aspectMode == .fit ? appState.t(.fitMode) : appState.t(.fillMode))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.white.opacity(0.6), lineWidth: 1)
                            )
                    }

                    // Orientation / Fullscreen Toggle (Landscape <-> Portrait)
                    Button {
                        if isLandscape {
                            OrientationManager.shared.lockPortrait()
                        } else {
                            OrientationManager.shared.lockLandscape()
                        }
                        scheduleAutoHide()
                    } label: {
                        Image(systemName: isLandscape ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 26)
            .padding(.top, 20)
            .background(
                LinearGradient(
                    colors: [.clear, .black.opacity(0.82)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .transition(.opacity)
    }

    private var lockedOverlay: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    isLocked = false
                    scheduleAutoHide()
                } label: {
                    Label(appState.t(.unlockControls), systemImage: "lock.open.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                }
            }
            .padding(20)
            Spacer()
        }
    }

    private func errorOverlay(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 36))
                .foregroundStyle(Theme.accent)

            Text(appState.t(.playbackErrorTitle))
                .font(.title3.bold())
                .foregroundStyle(.white)

            Text(message)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)

            if let detail = activeEngine.diagnosticDetail, !detail.isEmpty {
                Text(detail)
                    .font(.caption2.monospaced())
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
            }

            HStack(spacing: 10) {
                Button {
                    activeEngine.retry()
                } label: {
                    Text(appState.t(.retry))
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Theme.accent)
                        .clipShape(Capsule())
                }

                Button {
                    switchEngine(toVLC: !usingVLC)
                } label: {
                    Text(usingVLC ? appState.t(.switchToAVPlayer) : appState.t(.switchToVLC))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.surfaceElevated)
                        .clipShape(Capsule())
                }
            }
            .padding(.top, 4)

            Button {
                closePlayer()
            } label: {
                Text(appState.t(.close))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 4)
            }
        }
        .padding(22)
        .frame(maxWidth: 380)
        .litCard(cornerRadius: 18, background: Theme.surface.opacity(0.96))
        .padding(20)
    }

    // MARK: - Helpers

    private var skipIconSuffix: Int {
        let d = appState.settings.skipDurationSeconds
        if [5, 10, 15, 30].contains(d) {
            return d
        }
        return 10
    }

    private func toggleControlsVisibility() {
        withAnimation(.easeInOut(duration: 0.2)) {
            showControls.toggle()
        }
        if showControls {
            scheduleAutoHide()
        }
    }

    private func scheduleAutoHide() {
        hideControlsTask?.cancel()
        hideControlsTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled,
               activeEngine.isPlaying,
               !activeEngine.isBuffering,
               activeEngine.errorMessage == nil,
               !isScrubbing,
               !isLocked {
                withAnimation(.easeInOut(duration: 0.25)) {
                    showControls = false
                }
            }
        }
    }

    private var isPiPCompatibleFormat: Bool {
        let ext = (item.containerExtension.isEmpty ? item.url.pathExtension : item.containerExtension).lowercased()
        return ["mp4", "m4v", "mov", "m3u8", "m3u"].contains(ext)
    }

    private var liveCategoryBadgeText: String {
        let title = appState.activeLiveCategoryTitle.isEmpty
            ? appState.t(.channelsInCategory)
            : appState.activeLiveCategoryTitle
        let total = appState.activeLiveChannelQueue.count
        if let idx = appState.currentLiveChannelIndex, total > 0 {
            return "\(title) • \(idx + 1)/\(total)"
        }
        return title
    }

    private func showPiPNotice(_ message: String) {
        pipNoticeTask?.cancel()
        pipNoticeMessage = message
        pipNoticeTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled {
                pipNoticeMessage = nil
            }
        }
    }

    private func saveCurrentProgress() {
        guard !activeEngine.isAwaitingInitialSeek else { return }
        appState.recordPlaybackProgress(
            item: item,
            position: activeEngine.currentTime,
            duration: activeEngine.duration
        )
    }

    private func formatTime(_ totalSeconds: Double) -> String {
        guard totalSeconds.isFinite && totalSeconds >= 0 else { return "00:00" }
        let secs = Int(totalSeconds)
        let h = secs / 3600
        let m = (secs % 3600) / 60
        let s = secs % 60
        if h > 0 {
            return String(format: "%02d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

private struct TrackPickerSheet: View {
    let title: String
    let icon: String
    let options: [MediaTrackOption]
    let includeOffOption: Bool
    let offTitle: String
    let autoTitle: String
    let emptyMessage: String
    let onSelect: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.top, 8)

            if options.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: icon)
                        .font(.largeTitle)
                        .foregroundStyle(Theme.textTertiary)
                    Text(emptyMessage)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        if includeOffOption {
                            let noneSelected = options.allSatisfy { !$0.isSelected }
                            trackRow(label: offTitle, isSelected: noneSelected) {
                                onSelect(nil)
                            }
                        }

                        ForEach(options) { opt in
                            let label = opt.id == "auto" ? autoTitle : opt.displayName
                            trackRow(label: label, isSelected: opt.isSelected) {
                                onSelect(opt.id)
                            }
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.surface)
    }

    private func trackRow(label: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.accent)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.textSecondary)
                }
                Text(label)
                    .font(.body)
                    .foregroundStyle(isSelected ? Theme.accent : .white)
                Spacer()
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 12)
            .background(isSelected ? Theme.accentTint : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}

struct ClockBadgeView: View {
    let format: TimeFormatOption
    @State private var now = Date()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            Text(formatted(context.date))
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.45))
                .clipShape(Capsule())
        }
    }

    private func formatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        switch format {
        case .automatic:
            formatter.timeStyle = .short
            formatter.dateStyle = .none
        case .h12:
            formatter.dateFormat = "h:mm a"
        case .h24:
            formatter.dateFormat = "HH:mm"
        }
        return formatter.string(from: date)
    }
}

private struct LiveChannelSwitcherSheet: View {
    let categoryTitle: String
    let channels: [LiveStream]
    let currentStreamId: Int
    let onSelect: (LiveStream) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(categoryTitle)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(channels.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
            }
            .padding(.top, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(channels) { channel in
                            let isCurrent = channel.streamId == currentStreamId
                            Button {
                                onSelect(channel)
                            } label: {
                                HStack(spacing: 12) {
                                    CachedAsyncImage(urlString: channel.streamIcon, contentMode: .fit, maxPixelSize: 200) {
                                        Image(systemName: "tv")
                                            .foregroundStyle(Theme.textTertiary)
                                    }
                                    .padding(4)
                                    .frame(width: 48, height: 34)
                                    .background(Theme.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 7))

                                    Text(channel.name)
                                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                                        .foregroundStyle(isCurrent ? Theme.accent : .white)
                                        .lineLimit(1)

                                    Spacer()

                                    if isCurrent {
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(isCurrent ? Theme.accentTint : Theme.surfaceElevated.opacity(0.6))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .id(channel.streamId)
                        }
                    }
                }
                .onAppear {
                    proxy.scrollTo(currentStreamId, anchor: .center)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.surface)
    }
}
