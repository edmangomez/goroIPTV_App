import SwiftUI

struct WatchHistoryRow: View {
    @Environment(AppState.self) private var appState

    let entry: WatchLogEntry
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottom) {
                    CachedAsyncImage(
                        urlString: entry.posterURL,
                        contentMode: entry.kind == .live ? .fit : .fill
                    ) {
                        Image(systemName: entry.kind == .live ? "tv" : "film")
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .frame(width: 52, height: 64)
                    .background(Theme.surfaceElevated)
                    .clipped()

                    if entry.progressRatio > 0 {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.black.opacity(0.6))
                                Rectangle()
                                    .fill(Theme.accent)
                                    .frame(width: geo.size.width * entry.progressRatio)
                            }
                        }
                        .frame(height: 3)
                    }
                }
                .frame(width: 52, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(kindLabel)
                            .font(.caption2.bold())
                            .foregroundStyle(entry.kind == .live ? .white : .black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(entry.kind == .live ? Theme.danger : Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 4))

                        Text(entry.watchedAt, style: .relative)
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)

                        if entry.kind != .live, entry.positionSeconds >= 5 {
                            Text("• \(formatTimestamp(entry.positionSeconds))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(Theme.accent)
                        }
                    }

                    Text(entry.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if !entry.subtitle.isEmpty && entry.kind != .live {
                        Text(entry.subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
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
            Button(role: .destructive) {
                appState.removeWatchLogEntry(id: entry.id)
            } label: {
                Label(appState.t(.delete), systemImage: "trash")
            }
        }
    }

    private var kindLabel: String {
        switch entry.kind {
        case .live: appState.t(.liveBadge)
        case .movie: appState.t(.movieBadge)
        case .episode: appState.t(.seriesBadge)
        }
    }

    private func formatTimestamp(_ seconds: Double) -> String {
        let secs = max(0, Int(seconds))
        let h = secs / 3600
        let m = (secs % 3600) / 60
        let s = secs % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

struct WatchHistorySheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    enum FilterKind: CaseIterable {
        case all, movie, episode
    }

    @State private var filter: FilterKind = .all

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            filterChip(.all, title: appState.t(.allFilter))
                            filterChip(.movie, title: appState.t(.moviesFilter))
                            filterChip(.episode, title: appState.t(.seriesFilter))
                        }
                        .padding(.horizontal, 16)
                    }

                    if filteredEntries.isEmpty {
                        Spacer()
                        Text(appState.t(.emptyWatchHistory))
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 10) {
                                ForEach(filteredEntries) { entry in
                                    WatchHistoryRow(entry: entry) {
                                        appState.replayLogEntry(entry)
                                        dismiss()
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 24)
                        }
                    }
                }
                .padding(.top, 8)
            }
            .navigationTitle(appState.t(.watchHistoryLog))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !nonLiveEntries.isEmpty {
                        Button(appState.t(.clearLog)) {
                            appState.clearMovieHistory()
                            appState.clearSeriesHistory()
                        }
                        .foregroundStyle(Theme.danger)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(appState.t(.close)) {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accent)
                }
            }
        }
    }

    private var nonLiveEntries: [WatchLogEntry] {
        appState.currentProfileData.watchHistoryLog.filter {
            $0.kind != .live && !appState.isBlockedByParentalControl(logEntry: $0)
        }
    }

    private var filteredEntries: [WatchLogEntry] {
        switch filter {
        case .all: return nonLiveEntries
        case .movie: return nonLiveEntries.filter { $0.kind == .movie }
        case .episode: return nonLiveEntries.filter { $0.kind == .episode }
        }
    }

    private func filterChip(_ kind: FilterKind, title: String) -> some View {
        let active = filter == kind
        return Button {
            filter = kind
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(active ? .black : Theme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(active ? Theme.accent : Theme.surfaceElevated)
                .clipShape(Capsule())
        }
    }
}
