import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Binding var selectedTab: AppTab

    @State private var showSearch = false
    @State private var showAddServer = false
    @State private var showFullHistory = false
    @State private var heroIndex = 0

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }
    private var posterWidth: CGFloat { isRegularWidth ? 156 : 122 }
    private var posterHeight: CGFloat { isRegularWidth ? 224 : 176 }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            headerBar

                            if appState.activeServer == nil {
                                emptyServerCard
                            } else {
                                if !heroItems.isEmpty {
                                    heroCarousel
                                }

                                if !visibleContinueWatching.isEmpty {
                                    continueWatchingSection
                                }

                                watchHistoryLogSection

                                if !appState.favouriteChannels.isEmpty {
                                    favouriteChannelsSection
                                }

                                if appState.settings.showRecentChannels && !visibleRecentChannels.isEmpty {
                                    recentChannelsSection
                                }

                                if !recentMovies.isEmpty {
                                    recentMoviesSection
                                }

                                if !recentSeries.isEmpty {
                                    recentSeriesSection
                                }
                            }
                        }
                        .padding(.bottom, 28)
                    }
                    .clipped()
                    .refreshable {
                        await appState.syncActiveServer()
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showSearch) {
                GlobalSearchView()
            }
            .sheet(isPresented: $showAddServer) {
                ServerEditorSheet(existingServer: nil)
            }
            .sheet(isPresented: $showFullHistory) {
                WatchHistorySheet()
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 12) {
            IPadSidebarToggleButton()

            Text(appState.t(.tabHome))
                .font(.largeTitle.bold())
                .foregroundStyle(.white)

            Spacer()

            if appState.settings.showClock {
                ClockBadgeView(format: appState.settings.timeFormat)
            }

            Button {
                Task {
                    await appState.syncActiveServer()
                }
            } label: {
                Group {
                    if appState.isSyncing {
                        ProgressView()
                            .tint(Theme.accent)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 38, height: 38)
                .background(Theme.surfaceElevated)
                .clipShape(Circle())
            }
            .disabled(appState.isSyncing || appState.activeServer == nil)

            Button {
                showSearch = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Theme.surfaceElevated)
                    .clipShape(Circle())
            }

            Button {
                selectedTab = .me
            } label: {
                Text(appState.activeProfile.initial)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color(hex: appState.activeProfile.avatarColorHex))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    // MARK: - Empty Server

    private var emptyServerCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "tv.and.mediabox")
                .font(.system(size: 44))
                .foregroundStyle(Theme.accent)
            Text(appState.t(.noServerTitle))
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text(appState.t(.noServerMessage))
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Button {
                showAddServer = true
            } label: {
                Text(appState.t(.addXtreamServer))
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(Theme.accent)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .litCard(cornerRadius: 18)
        .padding(.horizontal, 16)
    }

    // MARK: - Hero Carousel

    private enum HeroMedia: Identifiable {
        case movie(VODStream)
        case series(SeriesItem)

        var id: String {
            switch self {
            case .movie(let m): "m_\(m.streamId)"
            case .series(let s): "s_\(s.seriesId)"
            }
        }

        var title: String {
            switch self {
            case .movie(let m): m.name
            case .series(let s): s.name
            }
        }

        var imageURL: String {
            switch self {
            case .movie(let m): m.streamIcon
            case .series(let s): s.backdropPath.first ?? s.cover
            }
        }

        var rating: String? {
            switch self {
            case .movie(let m): m.displayRating
            case .series(let s): s.displayRating
            }
        }

        var isSeries: Bool {
            if case .series = self { return true }
            return false
        }
    }

    private var heroItems: [HeroMedia] {
        let topSeries = appState.cachedTopRatedSeries
            .prefix(3)
            .map { HeroMedia.series($0) }
        let topMovies = appState.cachedRecentMovies
            .prefix(3)
            .map { HeroMedia.movie($0) }
        return Array((topSeries + topMovies).prefix(5))
    }

    private var heroCarousel: some View {
        VStack(spacing: 10) {
            TabView(selection: $heroIndex) {
                ForEach(Array(heroItems.enumerated()), id: \.element.id) { idx, item in
                    NavigationLink {
                        switch item {
                        case .movie(let m): MovieDetailView(movie: m)
                        case .series(let s): SeriesDetailView(series: s)
                        }
                    } label: {
                        ZStack(alignment: .bottomLeading) {
                            CachedAsyncImage(urlString: item.imageURL, maxPixelSize: 1080) {
                                Rectangle().fill(Theme.surfaceElevated)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .clipped()

                            LinearGradient(
                                colors: [.clear, .black.opacity(0.45), .black.opacity(0.92)],
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 8) {
                                    Text(item.isSeries ? "SERIES" : "MOVIE")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Theme.accent)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))

                                    if let rating = item.rating {
                                        HStack(spacing: 4) {
                                            Text("TMDB")
                                                .foregroundStyle(Color.cyan)
                                            Text(rating)
                                                .foregroundStyle(.white)
                                        }
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.black.opacity(0.6))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(Color.cyan.opacity(0.45), lineWidth: 1)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                    }
                                }

                                Text(item.title)
                                    .font(.title3.bold())
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            .padding(16)
                        }
                        .frame(height: isRegularWidth ? 330 : 220)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 16)
                    }
                    .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: isRegularWidth ? 334 : 224)

            HStack(spacing: 6) {
                ForEach(0..<heroItems.count, id: \.self) { idx in
                    Capsule()
                        .fill(idx == heroIndex ? Theme.accent : Theme.textTertiary.opacity(0.6))
                        .frame(width: idx == heroIndex ? 18 : 6, height: 6)
                        .animation(.easeInOut(duration: 0.2), value: heroIndex)
                }
            }
        }
    }

    // MARK: - Continue Watching

    private var visibleContinueWatching: [WatchProgress] {
        appState.currentProfileData.continueWatching.filter { !appState.isBlockedByParentalControl(progress: $0) }
    }

    private var continueWatchingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.t(.continueWatching))
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(visibleContinueWatching) { entry in
                        Button {
                            appState.resumeWatchProgress(entry)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .bottom) {
                                    CachedAsyncImage(urlString: entry.posterURL) {
                                        Rectangle().fill(Theme.surfaceElevated)
                                    }
                                    .frame(width: posterWidth, height: posterHeight)
                                    .clipped()

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Rectangle()
                                                .fill(Color.black.opacity(0.65))
                                            Rectangle()
                                                .fill(Theme.accent)
                                                .frame(width: geo.size.width * entry.progressRatio)
                                        }
                                    }
                                    .frame(height: 4)
                                }
                                .frame(width: posterWidth, height: posterHeight)
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                                Text(entry.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: posterWidth, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Watch History Log

    private var nonLiveWatchHistory: [WatchLogEntry] {
        appState.currentProfileData.watchHistoryLog.filter {
            $0.kind != .live && !appState.isBlockedByParentalControl(logEntry: $0)
        }
    }

    private var watchHistoryLogSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(appState.t(.watchHistoryLog))
                    .font(.title3.bold())
                    .foregroundStyle(.white)

                Spacer()

                if !nonLiveWatchHistory.isEmpty {
                    Button {
                        showFullHistory = true
                    } label: {
                        Text(appState.t(.viewAll))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .padding(.horizontal, 16)

            if nonLiveWatchHistory.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                    Text(appState.t(.emptyWatchHistory))
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .litCard(cornerRadius: 12)
                .padding(.horizontal, 16)
            } else if isRegularWidth {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                    ],
                    spacing: 10
                ) {
                    ForEach(nonLiveWatchHistory.prefix(6)) { entry in
                        WatchHistoryRow(entry: entry) {
                            appState.replayLogEntry(entry)
                        }
                    }
                }
                .padding(.horizontal, 16)
            } else {
                VStack(spacing: 8) {
                    ForEach(nonLiveWatchHistory.prefix(6)) { entry in
                        WatchHistoryRow(entry: entry) {
                            appState.replayLogEntry(entry)
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Favourite Channels

    private var favouriteChannelsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.t(.favouriteChannels))
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(appState.favouriteChannels) { channel in
                        Button {
                            appState.playLiveChannel(channel)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CachedAsyncImage(urlString: channel.streamIcon, contentMode: .fit) {
                                    Image(systemName: "tv")
                                        .font(.title2)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                .padding(12)
                                .frame(width: 112, height: 112)
                                .background(Theme.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 14))

                                HStack(spacing: 4) {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 8))
                                        .foregroundStyle(.white)
                                    Text(channel.name)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                }
                                .frame(width: 112, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Recent Channels

    private var visibleRecentChannels: [RecentChannel] {
        appState.currentProfileData.recentChannels.filter { !appState.isBlockedByParentalControl(recent: $0) }
    }

    private var recentChannelsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.t(.recentChannels))
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(visibleRecentChannels) { recent in
                        Button {
                            if let live = appState.visibleLiveStreams.first(where: { $0.streamId == recent.streamId }) {
                                appState.playLiveChannel(live)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                CachedAsyncImage(urlString: recent.iconURL, contentMode: .fit) {
                                    Image(systemName: "tv")
                                        .font(.title2)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                .padding(12)
                                .frame(width: 112, height: 112)
                                .background(Theme.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 14))

                                Text(recent.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: 112, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: - Recent Movies & Series

    private var recentMovies: [VODStream] {
        appState.cachedRecentMovies
    }

    private var recentSeries: [SeriesItem] {
        appState.cachedRecentSeries
    }

    private var recentMoviesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.t(.recentlyAddedMovies))
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(recentMovies) { movie in
                        NavigationLink {
                            MovieDetailView(movie: movie)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    Color.clear
                                        .frame(width: posterWidth, height: posterHeight)
                                        .overlay {
                                            CachedAsyncImage(urlString: movie.streamIcon) {
                                                Rectangle().fill(Theme.surfaceElevated)
                                            }
                                        }
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 12))

                                    if let rating = movie.displayRating {
                                        RatingBadge(text: rating)
                                            .padding(6)
                                    }
                                }
                                Text(movie.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: posterWidth, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var recentSeriesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(appState.t(.recentlyAddedSeries))
                .font(.title3.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(recentSeries) { series in
                        NavigationLink {
                            SeriesDetailView(series: series)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    Color.clear
                                        .frame(width: posterWidth, height: posterHeight)
                                        .overlay {
                                            CachedAsyncImage(urlString: series.cover) {
                                                Rectangle().fill(Theme.surfaceElevated)
                                            }
                                        }
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 12))

                                    if let rating = series.displayRating {
                                        RatingBadge(text: rating)
                                            .padding(6)
                                    }
                                }
                                Text(series.name)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: posterWidth, alignment: .leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
}

struct RatingBadge: View {
    let text: String

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: 9))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.caption2.bold())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
