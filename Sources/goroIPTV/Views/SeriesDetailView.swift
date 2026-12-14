import SwiftUI

struct SeriesDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let series: SeriesItem

    @State private var response: SeriesInfoResponse?
    @State private var selectedSeason: String = ""
    @State private var isLoading = true

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    HStack(alignment: .top, spacing: isRegularWidth ? 24 : 16) {
                        CachedAsyncImage(urlString: effectiveCover, maxPixelSize: 1080) {
                            Rectangle().fill(Theme.surfaceElevated)
                        }
                        .frame(width: isRegularWidth ? 170 : 118, height: isRegularWidth ? 250 : 174)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 10) {
                            Text(series.name)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 8) {
                                if let rating = effectiveRating {
                                    RatingBadge(text: rating)
                                }
                                if let year = releaseYear, !year.isEmpty {
                                    Text("•  \(year)")
                                        .font(.subheadline)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }

                            HStack(spacing: 10) {
                                if let firstEp = currentSeasonEpisodes.first {
                                    Button {
                                        appState.playEpisode(firstEp, series: series, resume: true)
                                    } label: {
                                        Label(appState.t(.play), systemImage: "play.fill")
                                            .font(.subheadline.bold())
                                            .foregroundStyle(.black)
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 10)
                                            .background(Theme.accent)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                }

                                Button {
                                    appState.toggleFavoriteSeries(series.seriesId)
                                } label: {
                                    Image(systemName: isFav ? "heart.fill" : "heart")
                                        .font(.title3)
                                        .foregroundStyle(isFav ? Theme.accent : .white)
                                        .frame(width: 40, height: 40)
                                        .background(Theme.surfaceElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }

                    // Synopsis
                    if !effectivePlot.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(appState.t(.synopsis))
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(effectivePlot)
                                .font(.body)
                                .foregroundStyle(Theme.textSecondary)
                                .lineSpacing(4)
                        }
                    }

                    // Metadata card
                    if !effectiveCast.isEmpty || !effectiveGenre.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            if !effectiveCast.isEmpty {
                                metadataRow(label: appState.t(.cast), value: effectiveCast)
                            }
                            if !effectiveGenre.isEmpty {
                                if !effectiveCast.isEmpty { Divider().background(Theme.border) }
                                metadataRow(label: appState.t(.genre), value: effectiveGenre)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .litCard(cornerRadius: 12)
                    }

                    // Seasons & Episodes
                    if isLoading && response == nil {
                        HStack {
                            Spacer()
                            ProgressView().tint(Theme.accent)
                            Spacer()
                        }
                        .padding(.vertical, 24)
                    } else if !seasonKeys.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(appState.t(.seasons))
                                .font(.headline)
                                .foregroundStyle(.white)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(seasonKeys, id: \.self) { key in
                                        let active = selectedSeason == key
                                        Button {
                                            selectedSeason = key
                                        } label: {
                                            Text("\(appState.t(.seasonLabel)) \(key)")
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(active ? .black : .white)
                                                .padding(.horizontal, 14)
                                                .padding(.vertical, 8)
                                                .background(active ? Theme.accent : Theme.surfaceElevated)
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                            }

                            if isRegularWidth {
                                LazyVGrid(
                                    columns: [
                                        GridItem(.flexible(), spacing: 12),
                                        GridItem(.flexible(), spacing: 12),
                                    ],
                                    spacing: 10
                                ) {
                                    ForEach(currentSeasonEpisodes) { episode in
                                        episodeRow(episode)
                                    }
                                }
                            } else {
                                LazyVStack(spacing: 10) {
                                    ForEach(currentSeasonEpisodes) { episode in
                                        episodeRow(episode)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(isRegularWidth ? 24 : 16)
                .padding(.bottom, 32)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.surfaceElevated)
                        .clipShape(Circle())
                }
            }
        }
        .task {
            await loadSeriesInfo()
        }
    }

    private func episodeRow(_ episode: SeriesEpisode) -> some View {
        let watched = appState.isWatchedEpisode(episode.id)
        let progress = appState.watchProgress(forEpisode: episode.id)
        let thumb = episode.info?.movieImage.isEmpty == false ? episode.info?.movieImage : series.cover

        return Button {
            appState.playEpisode(episode, series: series, resume: true)
        } label: {
            HStack(spacing: 12) {
                ZStack(alignment: .bottom) {
                    CachedAsyncImage(urlString: thumb) {
                        Rectangle().fill(Theme.surfaceElevated)
                    }
                    .frame(width: 108, height: 64)
                    .clipped()

                    if let progress {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.black.opacity(0.6))
                                Rectangle()
                                    .fill(Theme.accent)
                                    .frame(width: geo.size.width * progress.progressRatio)
                            }
                        }
                        .frame(height: 3)
                    }
                }
                .frame(width: 108, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("E\(episode.episodeNum)")
                            .font(.caption.bold())
                            .foregroundStyle(Theme.accent)
                        if let dur = episode.info?.duration, !dur.isEmpty {
                            Text("• \(dur)")
                                .font(.caption2)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        if watched {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(Theme.success)
                        }
                    }

                    Text(episode.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if let plot = episode.info?.plot, !plot.isEmpty {
                        Text(plot)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer()

                Image(systemName: "play.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
            }
            .padding(10)
            .litCard(cornerRadius: 12)
        }
        .contextMenu {
            Button {
                appState.toggleWatchedEpisode(episode.id)
            } label: {
                Label(
                    watched ? appState.t(.watched) : appState.t(.markWatched),
                    systemImage: watched ? "checkmark.circle.fill" : "checkmark.circle"
                )
            }
        }
    }

    // MARK: - Helpers

    private var seasonKeys: [String] {
        guard let episodes = response?.episodes else { return [] }
        return episodes.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
    }

    private var currentSeasonEpisodes: [SeriesEpisode] {
        guard let episodes = response?.episodes[selectedSeason] else { return [] }
        return episodes.sorted { $0.episodeNum < $1.episodeNum }
    }

    private var effectiveCover: String {
        if let c = response?.info?.cover, !c.isEmpty { return c }
        return series.cover
    }

    private var effectivePlot: String {
        if let p = response?.info?.plot, !p.isEmpty { return p }
        return series.plot
    }

    private var effectiveCast: String {
        if let c = response?.info?.cast, !c.isEmpty { return c }
        return series.cast
    }

    private var effectiveGenre: String {
        if let g = response?.info?.genre, !g.isEmpty { return g }
        return series.genre
    }

    private var effectiveRating: String? {
        if let r = response?.info?.rating, !r.isEmpty, r != "0" { return r }
        return series.displayRating
    }

    private var releaseYear: String? {
        let raw = (response?.info?.releaseDate.isEmpty == false ? response?.info?.releaseDate : series.releaseDate) ?? ""
        guard raw.count >= 4 else { return nil }
        return String(raw.prefix(4))
    }

    private var isFav: Bool {
        appState.isFavoriteSeries(series.seriesId)
    }

    private func metadataRow(label: String, value: String) -> some View {
        Text("\(label): ")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
        + Text(value)
            .font(.subheadline)
            .foregroundStyle(Theme.textSecondary)
    }

    private func loadSeriesInfo() async {
        guard let server = appState.activeServer else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        if let res = try? await XtreamAPIClient.shared.fetchSeriesInfo(server: server, seriesId: series.seriesId) {
            response = res
            let sorted = res.episodes.keys.sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
            if selectedSeason.isEmpty, let first = sorted.first {
                selectedSeason = first
            }
        }
    }
}
