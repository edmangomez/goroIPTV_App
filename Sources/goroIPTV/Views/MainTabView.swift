import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case home
    case movies
    case series
    case liveTV
    case me
}

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedTab: AppTab = .home
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Theme.surface)
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                iPadLayout
            } else {
                iPhoneLayout
            }
        }
        .onChange(of: selectedTab) { _, _ in
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { appState.activePlayback != nil },
                set: { presented in
                    if !presented {
                        appState.activePlayback = nil
                    }
                }
            )
        ) {
            if let item = appState.activePlayback {
                CustomPlayerView(item: item)
                    .environment(appState)
            }
        }
    }

    // MARK: - iPhone Bottom Tab Layout

    private var iPhoneLayout: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                HomeView(selectedTab: $selectedTab)
                    .tabItem {
                        Label(appState.t(.tabHome), systemImage: "house.fill")
                    }
                    .tag(AppTab.home)

                MoviesView()
                    .tabItem {
                        Label(appState.t(.tabMovies), systemImage: "film.stack")
                    }
                    .tag(AppTab.movies)

                SeriesView()
                    .tabItem {
                        Label(appState.t(.tabSeries), systemImage: "play.square.stack")
                    }
                    .tag(AppTab.series)

                LiveTVView()
                    .tabItem {
                        Label(appState.t(.tabLiveTV), systemImage: "tv")
                    }
                    .tag(AppTab.liveTV)

                SettingsView()
                    .tabItem {
                        Label(appState.t(.tabMe), systemImage: "person")
                    }
                    .tag(AppTab.me)
            }
            .tint(Theme.accent)
        }
    }

    // MARK: - iPad Split Sidebar Layout

    private var iPadLayout: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            VStack(alignment: .leading, spacing: 14) {
                // Brand + Profile header
                HStack(spacing: 10) {
                    HStack(alignment: .lastTextBaseline, spacing: 1) {
                        Text("goro")
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                        Text("IPTV")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(Theme.accent)
                    }
                    Spacer()
                    Text(appState.activeProfile.initial)
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color(hex: appState.activeProfile.avatarColorHex))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                VStack(spacing: 6) {
                    sidebarRow(.home, title: appState.t(.tabHome), icon: "house.fill")
                    sidebarRow(.movies, title: appState.t(.tabMovies), icon: "film.stack")
                    sidebarRow(.series, title: appState.t(.tabSeries), icon: "play.square.stack")
                    sidebarRow(.liveTV, title: appState.t(.tabLiveTV), icon: "tv")
                    sidebarRow(.me, title: appState.t(.tabMe), icon: "person")
                }
                .padding(.horizontal, 12)

                Spacer()

                if let server = appState.activeServer {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(server.isActiveStatus ? Theme.success : Theme.accent)
                                .frame(width: 7, height: 7)
                            Text(server.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        Text("\(appState.visibleLiveStreams.count) Live • \(appState.visibleVODStreams.count) VOD")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .litCard(cornerRadius: 12)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
                }
            }
            .frame(maxHeight: .infinity)
            .background(Theme.surface)
            .navigationBarHidden(true)
        } detail: {
            Group {
                switch selectedTab {
                case .home:
                    HomeView(selectedTab: $selectedTab)
                case .movies:
                    MoviesView()
                case .series:
                    SeriesView()
                case .liveTV:
                    LiveTVView()
                case .me:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
        }
        .navigationSplitViewStyle(.balanced)
        .tint(Theme.accent)
    }

    private func sidebarRow(_ tab: AppTab, title: String, icon: String) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isSelected ? .black : Theme.textSecondary)
                    .frame(width: 22)
                Text(title)
                    .font(.subheadline.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? .black : .white)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(isSelected ? Theme.accent : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }
}
