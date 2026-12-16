import SwiftUI

struct MoviesView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var searchText = ""
    @State private var isSearching = false
    @State private var selection: CategoryFilterSelection = .all
    @State private var sortOption: MediaSortOption = .newest
    @State private var showDrawer = false
    @State private var showIPadSidebar = false
    @State private var displayLimit = 120

    @State private var cachedFilteredMovies: [VODStream] = []
    @State private var cachedCategoryCounts: [String: Int] = [:]
    @State private var cachedAllCount: Int = 0

    private var columns: [GridItem] {
        if horizontalSizeClass == .compact {
            return [
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14),
            ]
        }
        return [GridItem(.adaptive(minimum: 155, maximum: 210), spacing: 14)]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                HStack(spacing: 0) {
                    if horizontalSizeClass == .regular && showIPadSidebar {
                        CategorySidebarPanel(
                            selection: $selection,
                            allTitle: appState.t(.allMovies),
                            allCount: cachedAllCount,
                            includeContinueWatching: true,
                            includeRecentlyWatched: true,
                            includeCatchUp: false,
                            categories: appState.visibleVODCategories.deduplicatedById(),
                            countsByCategoryId: cachedCategoryCounts,
                            onClose: {
                                withAnimation(.easeOut(duration: 0.22)) {
                                    showIPadSidebar = false
                                }
                            }
                        )
                        .frame(width: 260)
                    }

                    VStack(spacing: 10) {
                        topControls

                        if cachedFilteredMovies.isEmpty {
                            VStack(spacing: 10) {
                                Spacer()
                                Image(systemName: "film")
                                    .font(.system(size: 40))
                                    .foregroundStyle(Theme.textTertiary)
                                Text(appState.t(.noResults))
                                    .foregroundStyle(Theme.textSecondary)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                dismissSearchKeyboard()
                            }
                        } else {
                            ScrollView {
                                VStack(spacing: 0) {
                                    LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                                        ForEach(visibleSlice) { movie in
                                            NavigationLink(value: movie) {
                                                movieCard(movie)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.top, 4)

                                    if displayLimit < cachedFilteredMovies.count {
                                        ProgressView()
                                            .tint(Theme.accent)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 16)
                                            .onAppear {
                                                displayLimit = min(displayLimit + 120, cachedFilteredMovies.count)
                                            }
                                    }
                                }
                                .padding(.bottom, 24)
                            }
                            .clipped()
                            .scrollDismissesKeyboard(.immediately)
                            .refreshable {
                                await appState.syncActiveServer()
                            }
                        }
                    }
                }

                if horizontalSizeClass != .regular {
                    CategoryDrawerOverlay(
                        isPresented: $showDrawer,
                        selection: $selection,
                        allTitle: appState.t(.allMovies),
                        allCount: cachedAllCount,
                        includeContinueWatching: true,
                        includeRecentlyWatched: true,
                        includeCatchUp: false,
                        categories: appState.visibleVODCategories.deduplicatedById(),
                        countsByCategoryId: cachedCategoryCounts
                    )
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: VODStream.self) { movie in
                MovieDetailView(movie: movie)
            }
            .onAppear {
                recomputeCategoryCounts()
                recomputeFiltered()
            }
            .onChange(of: catalogRevisionKey) { _, _ in
                recomputeCategoryCounts()
            }
            .onChange(of: filterRevisionKey) { _, _ in
                recomputeFiltered()
            }
            .onChange(of: selection) { _, _ in
                displayLimit = 120
            }
            .onChange(of: sortOption) { _, _ in
                displayLimit = 120
            }
            .onChange(of: searchText) { _, _ in
                displayLimit = 120
            }
            .onChange(of: appState.settings.parentalControlEnabled) { _, enabled in
                if enabled, case .category(let catId, _) = selection,
                   !appState.visibleVODCategories.contains(where: { $0.categoryId == catId }) {
                    selection = .all
                }
            }
        }
    }

    private var topControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IPadSidebarToggleButton()

                CollapsibleSearchBar(
                    placeholder: appState.t(.searchMovies),
                    text: $searchText,
                    isSearching: $isSearching
                )

                Button {
                    Task {
                        await appState.syncActiveServer()
                    }
                } label: {
                    Group {
                        if appState.isSyncing {
                            ProgressView().tint(Theme.accent)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 38, height: 38)
                    .background(Theme.surfaceElevated)
                    .clipShape(Circle())
                }

                Menu {
                    sortButton(.newest, label: appState.t(.sortNewest))
                    sortButton(.rating, label: appState.t(.sortRating))
                    sortButton(.alphabetical, label: appState.t(.sortAZ))
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Theme.surfaceElevated)
                        .clipShape(Circle())
                }
            }

            Button {
                withAnimation(.easeOut(duration: 0.22)) {
                    if horizontalSizeClass == .regular {
                        showIPadSidebar.toggle()
                    } else {
                        showDrawer = true
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(Theme.accent)
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                    Text(currentSelectionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(cachedFilteredMovies.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Theme.surfaceElevated)
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private func sortButton(_ option: MediaSortOption, label: String) -> some View {
        Button {
            sortOption = option
        } label: {
            HStack {
                Text(label)
                if sortOption == option {
                    Image(systemName: "checkmark")
                }
            }
        }
    }

    private func movieCard(_ movie: VODStream) -> some View {
        let progress = appState.watchProgress(forMovie: movie.streamId)
        return VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.surfaceElevated)
                    .aspectRatio(2 / 3, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: movie.streamIcon) {
                            Color.clear
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(alignment: .bottom) {
                        if let progress {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Rectangle().fill(Color.black.opacity(0.6))
                                    Rectangle()
                                        .fill(Theme.accent)
                                        .frame(width: geo.size.width * progress.progressRatio)
                                }
                            }
                            .frame(height: 4)
                            .clipShape(RoundedRectangle(cornerRadius: 2))
                        }
                    }

                if let rating = movie.displayRating {
                    RatingBadge(text: rating)
                        .padding(6)
                }
            }

            Text(movie.name)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
        }
    }

    // MARK: - Filtering

    private func dismissSearchKeyboard() {
        if searchText.isEmpty {
            isSearching = false
        }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var catalogRevisionKey: String {
        let serverId = appState.activeServerId?.uuidString ?? "none"
        let profileId = appState.activeProfileId?.uuidString ?? "none"
        let hiddenCount = appState.currentProfileData.hiddenMovieCategoryIds.count
        return "\(serverId)|\(profileId)|\(appState.catalogVersion)|\(appState.vodStreams.count)|\(hiddenCount)|\(appState.settings.parentalControlEnabled)"
    }

    private var filterRevisionKey: String {
        let profileData = appState.currentProfileData
        return "\(catalogRevisionKey)|\(profileData.favoriteMovieIds.count)|\(profileData.watchedMovieIds.count)|\(profileData.continueWatching.count)|\(selection)|\(sortOption)|\(searchText)"
    }

    private var currentSelectionTitle: String {
        switch selection {
        case .all: appState.t(.allMovies)
        case .continueWatching: appState.t(.continueWatching)
        case .recentlyWatched: appState.t(.recentlyWatched)
        case .favourites: appState.t(.favourites)
        case .catchUp: appState.t(.catchUpOnly)
        case .category(_, let name): name
        }
    }

    private func recomputeCategoryCounts() {
        let visible = appState.visibleVODStreams
        var seenAll = Set<Int>()
        var seenPerCategory: [String: Set<Int>] = [:]
        seenAll.reserveCapacity(visible.count)

        for item in visible {
            seenAll.insert(item.streamId)
            seenPerCategory[item.categoryId, default: []].insert(item.streamId)
        }

        cachedAllCount = seenAll.count
        cachedCategoryCounts = seenPerCategory.mapValues(\.count)
    }

    private func recomputeFiltered() {
        var base: [VODStream]
        switch selection {
        case .all, .catchUp:
            base = appState.visibleVODStreams
        case .continueWatching:
            let ids = Set(appState.currentProfileData.continueWatching.filter { $0.contentType == .movie }.map(\.streamId))
            base = appState.visibleVODStreams.filter { ids.contains($0.streamId) }
        case .recentlyWatched:
            let ids = appState.currentProfileData.watchedMovieIds
            base = appState.visibleVODStreams.filter { ids.contains($0.streamId) }
        case .favourites:
            let favs = appState.currentProfileData.favoriteMovieIds
            base = appState.visibleVODStreams.filter { favs.contains($0.streamId) }
        case .category(let id, _):
            base = appState.visibleVODStreams.filter { $0.categoryId == id }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            base = base.filter { $0.name.localizedCaseInsensitiveContains(q) }
        }

        let sorted: [VODStream]
        switch sortOption {
        case .newest:
            sorted = base.sorted(by: VODStream.compareNewest)
        case .rating:
            sorted = base.sorted(by: VODStream.compareRating)
        case .alphabetical:
            sorted = base.sorted(by: VODStream.compareAlphabetical)
        }

        cachedFilteredMovies = sorted.deduplicatedById()
    }

    private var visibleSlice: [VODStream] {
        Array(cachedFilteredMovies.prefix(displayLimit))
    }
}
