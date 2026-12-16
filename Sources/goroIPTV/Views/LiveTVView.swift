import SwiftUI

struct LiveTVView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var searchText = ""
    @State private var isSearching = false
    @State private var selection: CategoryFilterSelection = .all
    @State private var sortAlphabetical = false
    @State private var hideBroken = false
    @State private var showDrawer = false
    @State private var showIPadSidebar = false
    @State private var epgChannel: LiveStream?
    @State private var displayLimit = 120

    @State private var cachedFilteredChannels: [LiveStream] = []
    @State private var cachedCategoryCounts: [String: Int] = [:]
    @State private var cachedAllCount: Int = 0

    private var columns: [GridItem] {
        if horizontalSizeClass == .compact {
            return [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12),
            ]
        }
        return [GridItem(.adaptive(minimum: 160, maximum: 220), spacing: 12)]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                HStack(spacing: 0) {
                    if horizontalSizeClass == .regular && showIPadSidebar {
                        CategorySidebarPanel(
                            selection: $selection,
                            allTitle: appState.t(.allChannels),
                            allCount: cachedAllCount,
                            includeContinueWatching: false,
                            includeRecentlyWatched: true,
                            includeCatchUp: true,
                            categories: appState.visibleLiveCategories.deduplicatedById(),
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

                        if cachedFilteredChannels.isEmpty {
                            VStack(spacing: 10) {
                                Spacer()
                                Image(systemName: "tv")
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
                                    if appState.settings.liveViewMode == .grid {
                                        LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                                            ForEach(visibleSlice) { channel in
                                                channelGridCard(channel)
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                    } else {
                                        LazyVStack(spacing: 8) {
                                            ForEach(visibleSlice) { channel in
                                                channelListRow(channel)
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                    }

                                    if displayLimit < cachedFilteredChannels.count {
                                        ProgressView()
                                            .tint(Theme.accent)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 16)
                                            .onAppear {
                                                displayLimit = min(displayLimit + 120, cachedFilteredChannels.count)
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
                        allTitle: appState.t(.allChannels),
                        allCount: cachedAllCount,
                        includeContinueWatching: false,
                        includeRecentlyWatched: true,
                        includeCatchUp: true,
                        categories: appState.visibleLiveCategories.deduplicatedById(),
                        countsByCategoryId: cachedCategoryCounts
                    )
                }
            }
            .navigationBarHidden(true)
            .sheet(item: $epgChannel) { channel in
                EPGView(channel: channel)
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
            .onChange(of: sortAlphabetical) { _, _ in
                displayLimit = 120
            }
            .onChange(of: hideBroken) { _, _ in
                displayLimit = 120
            }
            .onChange(of: searchText) { _, _ in
                displayLimit = 120
            }
            .onChange(of: appState.settings.parentalControlEnabled) { _, enabled in
                if enabled, case .category(let catId, _) = selection,
                   !appState.visibleLiveCategories.contains(where: { $0.categoryId == catId }) {
                    selection = .all
                }
            }
        }
    }

    private var topControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                IPadSidebarToggleButton()

                CollapsibleSearchBar(
                    placeholder: appState.t(.searchChannels),
                    text: $searchText,
                    isSearching: $isSearching
                )

                iconCircleButton(systemName: "arrow.clockwise", isSpinning: appState.isSyncing) {
                    Task {
                        await appState.syncActiveServer()
                    }
                }

                iconCircleButton(
                    systemName: sortAlphabetical ? "textformat.abc" : "line.3.horizontal.decrease",
                    isActive: sortAlphabetical
                ) {
                    sortAlphabetical.toggle()
                }

                iconCircleButton(
                    systemName: appState.settings.liveViewMode == .grid ? "square.grid.2x2" : "list.bullet"
                ) {
                    appState.settings.liveViewMode = appState.settings.liveViewMode == .grid ? .list : .grid
                    appState.persistState()
                }

                iconCircleButton(systemName: "calendar") {
                    if let first = cachedFilteredChannels.first {
                        epgChannel = first
                    }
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
                    Text("\(cachedFilteredChannels.count)")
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

            HStack(spacing: 10) {
                Button {
                    Task {
                        await appState.checkStreams(cachedFilteredChannels)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if appState.isCheckingStreams {
                            ProgressView().tint(Theme.accent)
                                .scaleEffect(0.75)
                        } else {
                            Image(systemName: "viewfinder")
                        }
                        Text(appState.isCheckingStreams ? appState.t(.checkingStreams) : appState.t(.checkStreams))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.surfaceElevated)
                    .clipShape(Capsule())
                }
                .disabled(appState.isCheckingStreams || cachedFilteredChannels.isEmpty)

                Button {
                    hideBroken.toggle()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: hideBroken ? "eye" : "eye.slash")
                        Text(hideBroken ? appState.t(.showBroken) : appState.t(.hideBroken))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(hideBroken ? Theme.accent : Theme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(hideBroken ? Theme.accentTint : Theme.surfaceElevated)
                    .clipShape(Capsule())
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

    private func iconCircleButton(
        systemName: String,
        isActive: Bool = false,
        isSpinning: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if isSpinning {
                    ProgressView().tint(Theme.accent)
                } else {
                    Image(systemName: systemName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(isActive ? Theme.accent : .white)
                }
            }
            .frame(width: 36, height: 36)
            .background(isActive ? Theme.accentTint : Theme.surfaceElevated)
            .clipShape(Circle())
        }
    }

    private func channelGridCard(_ channel: LiveStream) -> some View {
        let isFav = appState.isFavoriteLive(channel.streamId)
        let health = appState.checkedStreamStatus[channel.streamId]

        return Button {
            appState.playLiveChannel(channel, inQueue: cachedFilteredChannels, categoryTitle: currentSelectionTitle)
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    Rectangle()
                        .fill(Theme.surface)
                        .frame(maxWidth: .infinity)
                        .frame(height: 102)
                        .overlay {
                            CachedAsyncImage(urlString: channel.streamIcon, contentMode: .fit) {
                                Image(systemName: "tv")
                                    .font(.title)
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            .padding(14)
                        }
                        .clipped()

                    HStack(spacing: 5) {
                        if let health {
                            Circle()
                                .fill(health ? Theme.success : Theme.danger)
                                .frame(width: 8, height: 8)
                        }
                        if isFav {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(8)
                }

                HStack {
                    Text(channel.name)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(Theme.surfaceElevated)
            }
            .litCard(cornerRadius: 12, background: Theme.surface)
        }
        .buttonStyle(.plain)
        .contextMenu {
            channelContextMenu(channel, isFav: isFav)
        }
    }

    private func channelListRow(_ channel: LiveStream) -> some View {
        let isFav = appState.isFavoriteLive(channel.streamId)
        let health = appState.checkedStreamStatus[channel.streamId]

        return HStack(spacing: 12) {
            Button {
                appState.playLiveChannel(channel, inQueue: cachedFilteredChannels, categoryTitle: currentSelectionTitle)
            } label: {
                HStack(spacing: 12) {
                    CachedAsyncImage(urlString: channel.streamIcon, contentMode: .fit) {
                        Image(systemName: "tv")
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(6)
                    .frame(width: 54, height: 40)
                    .background(Theme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(channel.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if channel.tvArchive > 0 {
                            Text("Catch-up")
                                .font(.caption2)
                                .foregroundStyle(Theme.accent)
                        }
                    }

                    Spacer()

                    if let health {
                        Circle()
                            .fill(health ? Theme.success : Theme.danger)
                            .frame(width: 8, height: 8)
                    }

                    if isFav {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                epgChannel = channel
            } label: {
                Image(systemName: "calendar")
                    .foregroundStyle(Theme.textSecondary)
                    .padding(8)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .litCard(cornerRadius: 12)
        .contextMenu {
            channelContextMenu(channel, isFav: isFav)
        }
    }

    @ViewBuilder
    private func channelContextMenu(_ channel: LiveStream, isFav: Bool) -> some View {
        Button {
            appState.toggleFavoriteLive(channel.streamId)
        } label: {
            Label(
                isFav ? appState.t(.removeFromFavourites) : appState.t(.addToFavourites),
                systemImage: isFav ? "heart.slash" : "heart"
            )
        }

        Button {
            epgChannel = channel
        } label: {
            Label(appState.t(.viewEPG), systemImage: "calendar")
        }

        Button(role: .destructive) {
            appState.hideChannel(channel.streamId)
        } label: {
            Label(appState.t(.hideChannel), systemImage: "eye.slash")
        }
    }

    private func dismissSearchKeyboard() {
        if searchText.isEmpty {
            isSearching = false
        }
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: - Filtering

    private var catalogRevisionKey: String {
        let serverId = appState.activeServerId?.uuidString ?? "none"
        let profileId = appState.activeProfileId?.uuidString ?? "none"
        let profileData = appState.currentProfileData
        return "\(serverId)|\(profileId)|\(appState.catalogVersion)|\(appState.liveStreams.count)|\(profileData.hiddenLiveCategoryIds.count)|\(profileData.hiddenChannelIds.count)|\(appState.settings.parentalControlEnabled)"
    }

    private var filterRevisionKey: String {
        let profileData = appState.currentProfileData
        return "\(catalogRevisionKey)|\(profileData.favoriteLiveIds.count)|\(profileData.recentChannels.count)|\(appState.checkedStreamStatus.count)|\(selection)|\(sortAlphabetical)|\(hideBroken)|\(searchText)"
    }

    private var currentSelectionTitle: String {
        switch selection {
        case .all: appState.t(.allChannels)
        case .continueWatching: appState.t(.continueWatching)
        case .recentlyWatched: appState.t(.recentlyWatched)
        case .favourites: appState.t(.favourites)
        case .catchUp: appState.t(.catchUpOnly)
        case .category(_, let name): name
        }
    }

    private func recomputeCategoryCounts() {
        let visible = appState.visibleLiveStreams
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
        var base: [LiveStream]
        switch selection {
        case .all, .continueWatching:
            base = appState.visibleLiveStreams
        case .recentlyWatched:
            let recentIds = appState.currentProfileData.recentChannels.map(\.streamId)
            let lookup = Dictionary(
                appState.visibleLiveStreams.map { ($0.streamId, $0) },
                uniquingKeysWith: { first, _ in first }
            )
            base = recentIds.compactMap { lookup[$0] }
        case .favourites:
            base = appState.favouriteChannels
        case .catchUp:
            base = appState.visibleLiveStreams.filter { $0.tvArchive > 0 }
        case .category(let id, _):
            base = appState.visibleLiveStreams.filter { $0.categoryId == id }
        }

        if hideBroken {
            base = base.filter { appState.checkedStreamStatus[$0.streamId] != false }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            base = base.filter { $0.name.localizedCaseInsensitiveContains(q) }
        }

        let ordered = sortAlphabetical ? base.sorted(by: LiveStream.compareAlphabetical) : base
        cachedFilteredChannels = ordered.deduplicatedById()
    }

    private var visibleSlice: [LiveStream] {
        Array(cachedFilteredChannels.prefix(displayLimit))
    }
}
