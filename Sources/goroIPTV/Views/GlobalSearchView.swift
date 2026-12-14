import SwiftUI

struct GlobalSearchView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    enum SearchScope: CaseIterable {
        case all, live, movies, series
    }

    @State private var query = ""
    @State private var scope: SearchScope = .all

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.textSecondary)
                        TextField(appState.t(.searchAllPlaceholder), text: $query)
                            .foregroundStyle(.white)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }
                    .padding(12)
                    .background(Theme.surfaceElevated)
                    .clipShape(Capsule())
                    .padding(.horizontal, 16)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            scopeChip(.all, title: appState.t(.allFilter))
                            scopeChip(.live, title: appState.t(.liveFilter))
                            scopeChip(.movies, title: appState.t(.moviesFilter))
                            scopeChip(.series, title: appState.t(.seriesFilter))
                        }
                        .padding(.horizontal, 16)
                    }

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            if trimmedQuery.isEmpty {
                                Text(appState.t(.searchAllPlaceholder))
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.top, 48)
                            } else {
                                if (scope == .all || scope == .live) && !matchedLive.isEmpty {
                                    sectionHeader(appState.t(.tabLiveTV), count: matchedLive.count)
                                    ForEach(matchedLive) { channel in
                                        Button {
                                            appState.playLiveChannel(channel)
                                            dismiss()
                                        } label: {
                                            HStack(spacing: 12) {
                                                CachedAsyncImage(urlString: channel.streamIcon, contentMode: .fit) {
                                                    Image(systemName: "tv")
                                                        .foregroundStyle(Theme.textSecondary)
                                                }
                                                .frame(width: 48, height: 34)
                                                .background(Theme.surfaceElevated)
                                                .clipShape(RoundedRectangle(cornerRadius: 6))

                                                Text(channel.name)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(1)
                                                Spacer()
                                                Image(systemName: "play.circle.fill")
                                                    .foregroundStyle(Theme.accent)
                                            }
                                            .padding(10)
                                            .litCard(cornerRadius: 12)
                                        }
                                    }
                                }

                                if (scope == .all || scope == .movies) && !matchedMovies.isEmpty {
                                    sectionHeader(appState.t(.tabMovies), count: matchedMovies.count)
                                    ForEach(matchedMovies) { movie in
                                        NavigationLink {
                                            MovieDetailView(movie: movie)
                                        } label: {
                                            HStack(spacing: 12) {
                                                CachedAsyncImage(urlString: movie.streamIcon) {
                                                    Color(Theme.surfaceElevated)
                                                }
                                                .frame(width: 46, height: 66)
                                                .clipShape(RoundedRectangle(cornerRadius: 8))

                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(movie.name)
                                                        .font(.subheadline.weight(.medium))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(2)
                                                    if let rating = movie.displayRating {
                                                        Label(rating, systemImage: "star.fill")
                                                            .font(.caption)
                                                            .foregroundStyle(Theme.accent)
                                                    }
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption)
                                                    .foregroundStyle(Theme.textTertiary)
                                            }
                                            .padding(10)
                                            .litCard(cornerRadius: 12)
                                        }
                                    }
                                }

                                if (scope == .all || scope == .series) && !matchedSeries.isEmpty {
                                    sectionHeader(appState.t(.tabSeries), count: matchedSeries.count)
                                    ForEach(matchedSeries) { series in
                                        NavigationLink {
                                            SeriesDetailView(series: series)
                                        } label: {
                                            HStack(spacing: 12) {
                                                CachedAsyncImage(urlString: series.cover) {
                                                    Color(Theme.surfaceElevated)
                                                }
                                                .frame(width: 46, height: 66)
                                                .clipShape(RoundedRectangle(cornerRadius: 8))

                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(series.name)
                                                        .font(.subheadline.weight(.medium))
                                                        .foregroundStyle(.white)
                                                        .lineLimit(2)
                                                    if let rating = series.displayRating {
                                                        Label(rating, systemImage: "star.fill")
                                                            .font(.caption)
                                                            .foregroundStyle(Theme.accent)
                                                    }
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption)
                                                    .foregroundStyle(Theme.textTertiary)
                                            }
                                            .padding(10)
                                            .litCard(cornerRadius: 12)
                                        }
                                    }
                                }

                                if matchedLive.isEmpty && matchedMovies.isEmpty && matchedSeries.isEmpty {
                                    Text(appState.t(.noResults))
                                        .font(.subheadline)
                                        .foregroundStyle(Theme.textSecondary)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .padding(.top, 40)
                                }
                            }
                        }
                        .padding(16)
                    }
                    .scrollDismissesKeyboard(.immediately)
                }
            }
            .navigationTitle(appState.t(.globalSearchTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(appState.t(.close)) {
                        dismiss()
                    }
                    .foregroundStyle(Theme.accent)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    } label: {
                        Label(appState.t(.done), systemImage: "keyboard.chevron.compact.down")
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchedLive: [LiveStream] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(appState.visibleLiveStreams.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(40))
    }

    private var matchedMovies: [VODStream] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(appState.visibleVODStreams.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(40))
    }

    private var matchedSeries: [SeriesItem] {
        guard !trimmedQuery.isEmpty else { return [] }
        return Array(appState.visibleSeriesItems.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery)
        }.prefix(40))
    }

    private func scopeChip(_ target: SearchScope, title: String) -> some View {
        let active = scope == target
        return Button {
            scope = target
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

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
            Text("\(count)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.accent)
        }
    }
}
