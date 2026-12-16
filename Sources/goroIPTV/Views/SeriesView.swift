import SwiftUI

struct SeriesView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var searchText = ""
    @State private var isSearching = false
    @State private var selection: CategoryFilterSelection = .all
    @State private var sortOption: MediaSortOption = .newest
    @State private var showDrawer = false
    @State private var showIPadSidebar = false
    @State private var displayLimit = 120

    @State private var cachedFilteredSeries: [SeriesItem] = []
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
                            allTitle: appState.t(.allSeries),
                            allCount: cachedAllCount,
                            includeContinueWatching: true,
                            includeRecentlyWatched: true,
                            includeCatchUp: false,
                            categories: appState.visibleSeriesCategories.deduplicatedById(),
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

                        if cachedFilteredSeries.isEmpty {
                            VStack(spacing: 10) {
                                Spacer()
                                Image(systemName: "play.tv")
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
                                        ForEach(visibleSlice) { series in
                                            NavigationLink(value: series) {
                                                seriesCard(series)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.top, 4)

                                    if displayLimit < cachedFilteredSeries.count {
                                        ProgressView()
                                            .tint(Theme.accent)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 16)
                                            .onAppear {
                                                displayLimit = min(displayLimit + 120, cachedFilteredSeries.count)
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
                        allTitle: appState.t(.allSeries),
                        allCount: cachedAllCount,
                        includeContinueWatching: true,
                        includeRecentlyWatched: true,
                        includeCatchUp: false,
                        categories: appState.visibleSeriesCategories.deduplicatedById(),
                        countsByCategoryId: cachedCategoryCounts
                    )
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: SeriesItem.self) { series in
                SeriesDetailView(series: series)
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
                   !appState.visibleSeriesCategories.contains(where: { $0.categoryId == catId }) {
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
                    placeholder: appState.t(.searchSeries),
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
                    Text(currentSelectionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(cachedFilteredSeries.count)")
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

    private func seriesCard(_ series: SeriesItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.surfaceElevated)
                    .aspectRatio(2 / 3, contentMode: .fit)
                    .overlay {
                        CachedAsyncImage(urlString: series.cover) {
                            Color.clear
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                if let rating = series.displayRating {
                    RatingBadge(text: rating)
                        .padding(6)
                }
            }

            Text(series.name)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
        }
    }

    private func dismissSearchKeyboard() {
        if searchText.isEmpty {
            isSearching = false
        }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private var catalogRevisionKey: String {
        let serverId = appState.activeServerId?.uuidString ?? "none"
        let profileId = appState.activeProfileId?.uuidString ?? "none"
        let hiddenCount = appState.currentProfileData.hiddenSeriesCategoryIds.count
        return "\(serverId)|\(profileId)|\(appState.catalogVersion)|\(appState.seriesItems.count)|\(hiddenCount)|\(appState.settings.parentalControlEnabled)"
    }

    private var filterRevisionKey: String {
        let profileData = appState.currentProfileData
        return "\(catalogRevisionKey)|\(profileData.favoriteSeriesIds.count)|\(profileData.continueWatching.count)|\(selection)|\(sortOption)|\(searchText)"
    }

    private var currentSelectionTitle: String {
        switch selection {
        case .all: appState.t(.allSeries)
        case .continueWatching: appState.t(.continueWatching)
        case .recentlyWatched: appState.t(.recentlyWatched)
        case .favourites: appState.t(.favourites)
        case .catchUp: appState.t(.catchUpOnly)
        case .category(_, let name): name
        }
    }

    private func recomputeCategoryCounts() {
        let visible = appState.visibleSeriesItems
        var seenAll = Set<Int>()
        var seenPerCategory: [String: Set<Int>] = [:]
        seenAll.reserveCapacity(visible.count)

        for item in visible {
            seenAll.insert(item.seriesId)
            seenPerCategory[item.categoryId, default: []].insert(item.seriesId)
        }

        cachedAllCount = seenAll.count
        cachedCategoryCounts = seenPerCategory.mapValues(\.count)
    }

    private func recomputeFiltered() {
        var base: [SeriesItem]
        switch selection {
        case .all, .catchUp:
            base = appState.visibleSeriesItems
        case .continueWatching, .recentlyWatched:
            let ids = Set(appState.currentProfileData.continueWatching.compactMap(\.seriesId))
            base = appState.visibleSeriesItems.filter { ids.contains($0.seriesId) }
        case .favourites:
            let favs = appState.currentProfileData.favoriteSeriesIds
            base = appState.visibleSeriesItems.filter { favs.contains($0.seriesId) }
        case .category(let id, _):
            base = appState.visibleSeriesItems.filter { $0.categoryId == id }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            base = base.filter { $0.name.localizedCaseInsensitiveContains(q) }
        }

        let sorted: [SeriesItem]
        switch sortOption {
        case .newest:
            sorted = base.sorted(by: SeriesItem.compareNewest)
        case .rating:
            sorted = base.sorted(by: SeriesItem.compareRating)
        case .alphabetical:
            sorted = base.sorted(by: SeriesItem.compareAlphabetical)
        }

        cachedFilteredSeries = sorted.deduplicatedById()
    }

    private var visibleSlice: [SeriesItem] {
        Array(cachedFilteredSeries.prefix(displayLimit))
    }
}
