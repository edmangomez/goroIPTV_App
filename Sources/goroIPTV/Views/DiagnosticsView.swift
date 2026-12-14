import SwiftUI

struct DiagnosticsView: View {
    @Environment(AppState.self) private var appState

    struct DiagnosticResult: Identifiable {
        let id = UUID()
        let title: String
        let detail: String
        let passed: Bool
    }

    @State private var isRunningServerTest = false
    @State private var results: [DiagnosticResult] = []

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Public Engine Test Streams
                    VStack(alignment: .leading, spacing: 10) {
                        Text(appState.t(.diagnosticsPublicTests))
                            .font(.headline)
                            .foregroundStyle(.white)

                        Text(appState.t(.diagnosticsPublicDesc))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)

                        publicTestButton(
                            title: "HLS (.m3u8) • Apple BipBop",
                            subtitle: "AVPlayer / VLCKit",
                            urlString: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8",
                            ext: "m3u8",
                            isLive: true
                        )

                        publicTestButton(
                            title: "MP4 • Big Buck Bunny",
                            subtitle: "VLCKit / AVPlayer",
                            urlString: "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4",
                            ext: "mp4",
                            isLive: false
                        )

                        publicTestButton(
                            title: "MKV • Big Buck Bunny 720p",
                            subtitle: "VLCKit (Matroska)",
                            urlString: "https://test-videos.co.uk/vids/bigbuckbunny/mkv/720/Big_Buck_Bunny_720_10s_1MB.mkv",
                            ext: "mkv",
                            isLive: false
                        )
                    }

                    // Active Xtream Server Self-Test
                    VStack(alignment: .leading, spacing: 12) {
                        Text(appState.t(.diagnosticsServerTest))
                            .font(.headline)
                            .foregroundStyle(.white)

                        Text(appState.t(.diagnosticsServerDesc))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)

                        Button {
                            Task {
                                await runServerDiagnostics()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isRunningServerTest {
                                    ProgressView().tint(.black)
                                } else {
                                    Image(systemName: "stethoscope")
                                }
                                Text(isRunningServerTest ? appState.t(.checkingStreams) : appState.t(.runServerTest))
                            }
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(isRunningServerTest || appState.activeServer == nil)

                        if appState.activeServer == nil {
                            Text(appState.t(.noServerTitle))
                                .font(.caption)
                                .foregroundStyle(Theme.textTertiary)
                        }

                        ForEach(results) { res in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: res.passed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                    .foregroundStyle(res.passed ? Theme.success : Theme.danger)
                                    .font(.title3)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(res.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text(res.detail)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .litCard(cornerRadius: 12)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(appState.t(.diagnosticsTitle))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func publicTestButton(
        title: String,
        subtitle: String,
        urlString: String,
        ext: String,
        isLive: Bool
    ) -> some View {
        Button {
            guard let url = URL(string: urlString) else { return }
            appState.activePlayback = PlaybackItem(
                id: "diag_\(ext)",
                title: title,
                subtitle: subtitle,
                url: url,
                fallbackURL: nil,
                isLive: isLive,
                posterURL: "",
                startPositionSeconds: 0,
                contentType: nil,
                streamId: 0,
                seriesId: nil,
                episodeId: nil,
                containerExtension: ext
            )
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(12)
            .litCard(cornerRadius: 12)
        }
    }

    private func runServerDiagnostics() async {
        guard let server = appState.activeServer else { return }
        isRunningServerTest = true
        results = []
        defer { isRunningServerTest = false }

        let api = XtreamAPIClient.shared

        // 1. Auth & Connection Slots
        do {
            let auth = try await api.authenticate(server: server)
            let status = auth.userInfo?.status ?? "?"
            let active = auth.userInfo?.activeCons ?? "?"
            let maxCons = auth.userInfo?.maxConnections ?? "?"
            let formats = auth.userInfo?.allowedOutputFormats.joined(separator: ", ") ?? "-"
            let ok = status.lowercased() == "active"
            results.append(DiagnosticResult(
                title: "Xtream Auth & Slots",
                detail: "Status: \(status) | Connections: \(active)/\(maxCons) | Formats: \(formats)",
                passed: ok
            ))
        } catch {
            results.append(DiagnosticResult(
                title: "Xtream Auth & Slots",
                detail: error.localizedDescription,
                passed: false
            ))
            return
        }

        // 2. Sample Live Channel Probe
        if let channel = appState.visibleLiveStreams.first,
           let url = XtreamAPIClient.liveStreamURL(server: server, streamId: channel.streamId, extensionName: "m3u8") {
            let fallback = XtreamAPIClient.liveStreamURL(server: server, streamId: channel.streamId, extensionName: "ts")
            let res = await api.resolveStreamURL(url, alternateURL: fallback)
            let code = res.httpStatus.map { "HTTP \($0)" } ?? (res.errorDescription ?? "No response")
            let ok = res.httpStatus.map { (200..<400).contains($0) || $0 == 416 } ?? false
            results.append(DiagnosticResult(
                title: "Live TV: \(channel.name)",
                detail: "\(code) | Host: \(res.finalURL.host ?? "-") | Type: \(res.contentType ?? "-")",
                passed: ok
            ))
        }

        // 3. Sample Movie Probe
        if let movie = appState.visibleVODStreams.first,
           let url = XtreamAPIClient.vodStreamURL(server: server, streamId: movie.streamId, containerExtension: movie.containerExtension) {
            let alt = XtreamAPIClient.alternateContainerURL(for: url, isLive: false, currentExtension: movie.containerExtension)
            let res = await api.resolveStreamURL(url, alternateURL: alt)
            let code = res.httpStatus.map { "HTTP \($0)" } ?? (res.errorDescription ?? "No response")
            let ok = res.httpStatus.map { (200..<400).contains($0) || $0 == 416 } ?? false
            results.append(DiagnosticResult(
                title: "Movie: \(movie.name)",
                detail: "\(code) | Ext: .\(res.finalURL.pathExtension) | Host: \(res.finalURL.host ?? "-")",
                passed: ok
            ))
        }

        // 4. Sample Series Episode Probe
        if let series = appState.visibleSeriesItems.first {
            do {
                let info = try await api.fetchSeriesInfo(server: server, seriesId: series.seriesId)
                if let firstEp = info.episodes.values.flatMap({ $0 }).first,
                   let url = XtreamAPIClient.episodeStreamURL(server: server, episodeId: firstEp.id, containerExtension: firstEp.containerExtension) {
                    let alt = XtreamAPIClient.alternateContainerURL(for: url, isLive: false, currentExtension: firstEp.containerExtension)
                    let res = await api.resolveStreamURL(url, alternateURL: alt)
                    let code = res.httpStatus.map { "HTTP \($0)" } ?? (res.errorDescription ?? "No response")
                    let ok = res.httpStatus.map { (200..<400).contains($0) || $0 == 416 } ?? false
                    results.append(DiagnosticResult(
                        title: "Series: \(series.name) (E\(firstEp.episodeNum))",
                        detail: "\(code) | Ext: .\(res.finalURL.pathExtension) | Host: \(res.finalURL.host ?? "-")",
                        passed: ok
                    ))
                } else {
                    results.append(DiagnosticResult(
                        title: "Series: \(series.name)",
                        detail: "No episodes returned in get_series_info",
                        passed: false
                    ))
                }
            } catch {
                results.append(DiagnosticResult(
                    title: "Series: \(series.name)",
                    detail: error.localizedDescription,
                    passed: false
                ))
            }
        }
    }
}
