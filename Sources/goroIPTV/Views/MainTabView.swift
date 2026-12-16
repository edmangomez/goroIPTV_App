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

    // MARK: - iPad Collapsible Sidebar Layout

    private var iPadLayout: some View {
        HStack(spacing: 0) {
            if appState.isIPadSidebarVisible {
                iPadNavigationSidebar
                    .frame(width: 230)
                    .transition(.move(edge: .leading))
            }

            ZStack(alignment: .bottomLeading) {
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

                if !appState.isIPadSidebarVisible {
                    // Left-edge swipe-right strip to recall the menu from anywhere
                    Color.clear
                        .frame(width: 18)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 16)
                                .onEnded { value in
                                    if value.translation.width > 40 && abs(value.translation.height) < 80 {
                                        withAnimation(.easeInOut(duration: 0.24)) {
                                            appState.isIPadSidebarVisible = true
                                        }
                                    }
                                }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                    // Floating quick-recall "Menú" button pinned at bottom-left
                    Button {
                        withAnimation(.easeInOut(duration: 0.24)) {
                            appState.isIPadSidebarVisible = true
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "sidebar.left")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                            Text(appState.t(.menuButton))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.surfaceElevated.opacity(0.94))
                        .overlay(
                            Capsule().stroke(Theme.accent.opacity(0.6), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
                    }
                    .padding(.leading, 18)
                    .padding(.bottom, 22)
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.24), value: appState.isIPadSidebarVisible)
        .tint(Theme.accent)
    }

    private var iPadNavigationSidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Brand + Profile + Collapse header
            HStack(spacing: 8) {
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

                Button {
                    withAnimation(.easeInOut(duration: 0.24)) {
                        appState.isIPadSidebarVisible = false
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(Theme.surfaceElevated)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 14)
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
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)
        }
        .gesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    if value.translation.width < -45 {
                        withAnimation(.easeInOut(duration: 0.24)) {
                            appState.isIPadSidebarVisible = false
                        }
                    }
                }
        )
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

struct IPadSidebarToggleButton: View {
    @Environment(AppState.self) private var appState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        if horizontalSizeClass == .regular {
            Button {
                withAnimation(.easeInOut(duration: 0.24)) {
                    appState.isIPadSidebarVisible.toggle()
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(appState.isIPadSidebarVisible ? Theme.accent : .white)
                    .frame(width: 38, height: 38)
                    .background(appState.isIPadSidebarVisible ? Theme.accentTint : Theme.surfaceElevated)
                    .clipShape(Circle())
            }
        }
    }
}
