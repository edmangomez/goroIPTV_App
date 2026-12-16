import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState

    @State private var showNewProfileSheet = false
    @State private var newProfileName = ""
    @State private var newProfileColor = Theme.profileColors[1]
    @State private var showAddServerSheet = false

    @State private var confirmClearAction: ClearHistoryAction?
    @State private var parentalPinAction: ParentalPinAction?
    @State private var currentPinInput = ""
    @State private var newPinInput = ""
    @State private var pinErrorMessage: String?

    enum ClearHistoryAction: Identifiable {
        case movies, series, recentChannels, all
        var id: Int { hashValue }
    }

    enum ParentalPinAction: Identifiable {
        case unlockDisableFilter
        case configurePin
        case managePin
        var id: Int { hashValue }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            headerSection
                            unlockedBanner
                            profilesSection
                            languageSection
                            xtreamSection
                            playerSection
                            subtitlesSection
                            parentalControlSection
                            categoriesSection
                            epgSection
                            diagnosticsSection
                            privacySection

                            Text("goroIPTV v1.0")
                                .font(.caption)
                                .foregroundStyle(Theme.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 8)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 36)
                        .frame(maxWidth: 760)
                        .frame(maxWidth: .infinity)
                    }
                    .clipped()
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showNewProfileSheet) {
                newProfileSheet
            }
            .sheet(isPresented: $showAddServerSheet) {
                ServerEditorSheet(existingServer: nil)
            }
            .sheet(item: $parentalPinAction) { action in
                parentalPinSheet(action: action)
            }
            .alert(item: $confirmClearAction) { action in
                Alert(
                    title: Text(appState.t(.confirmClearTitle)),
                    primaryButton: .destructive(Text(appState.t(.confirm))) {
                        performClear(action)
                    },
                    secondaryButton: .cancel(Text(appState.t(.cancel)))
                )
            }
        }
    }

    // MARK: - Header & Banner

    private var headerSection: some View {
        HStack(spacing: 14) {
            IPadSidebarToggleButton()

            Text(appState.activeProfile.initial)
                .font(.title2.bold())
                .foregroundStyle(.black)
                .frame(width: 52, height: 52)
                .background(Theme.accent)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(appState.activeProfile.name)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                Text(appState.t(.configureExperience))
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer()
        }
        .padding(.top, 12)
    }

    private var unlockedBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "crown.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(appState.t(.fullUnlockedTitle))
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(appState.t(.fullUnlockedSubtitle))
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
            }
            Spacer()
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Theme.accent, Theme.accentDark],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Profiles

    private var profilesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader(icon: "person.2.fill", title: appState.t(.profilesSection))
                Spacer()
                Button {
                    newProfileName = ""
                    showNewProfileSheet = true
                } label: {
                    Label(appState.t(.newProfile), systemImage: "plus")
                        .font(.caption.bold())
                        .foregroundStyle(Theme.accent)
                }
            }

            VStack(spacing: 8) {
                ForEach(appState.profiles) { profile in
                    let isActive = profile.id == appState.activeProfile.id
                    Button {
                        appState.switchProfile(to: profile)
                    } label: {
                        HStack(spacing: 12) {
                            Text(profile.initial)
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color(hex: profile.avatarColorHex))
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                if isActive {
                                    Text(appState.t(.activeBadge))
                                        .font(.caption2.bold())
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                            Spacer()

                            if isActive {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .padding(12)
                        .litCard(cornerRadius: 12)
                    }
                    .contextMenu {
                        if appState.profiles.count > 1 {
                            Button(role: .destructive) {
                                appState.deleteProfile(profile)
                            } label: {
                                Label(appState.t(.delete), systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Language

    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(appState.t(.languageSection))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)

            HStack(spacing: 12) {
                settingsIcon("globe")
                Text(appState.settings.language.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Menu {
                    ForEach(AppLanguage.allCases, id: \.self) { lang in
                        menuOption(lang.displayName, selected: appState.settings.language == lang) {
                            appState.settings.language = lang
                            appState.persistState()
                        }
                    }
                } label: {
                    settingsMenuLabel(appState.settings.language.displayName)
                }
            }
            .padding(12)
            .litCard(cornerRadius: 14)
        }
    }

    // MARK: - Xtream Servers

    private var xtreamSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "network", title: appState.t(.xtreamLoginSection))

            VStack(spacing: 0) {
                NavigationLink {
                    ServersView()
                } label: {
                    HStack(spacing: 12) {
                        settingsIcon("server.rack")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.t(.serversAndPlaylists))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Text(appState.activeServer?.normalizedBaseURL ?? appState.t(.manageServersSubtitle))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(12)
                }

                if let server = appState.activeServer {
                    Divider().background(Theme.border)

                    HStack(spacing: 12) {
                        settingsIcon("person.crop.circle")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.t(.username))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                            Text(server.username)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                        }
                        Spacer()
                        if server.userInfo != nil {
                            Text(server.isActiveStatus ? appState.t(.statusActive) : appState.t(.statusInactive))
                                .font(.caption2.bold())
                                .foregroundStyle(server.isActiveStatus ? Theme.accent : Theme.danger)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Theme.accentTint)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    .padding(12)

                    if let exp = server.userInfo?.expirationDate {
                        Divider().background(Theme.border)
                        HStack(spacing: 12) {
                            settingsIcon("calendar")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(appState.t(.expiresLabel))
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSecondary)
                                Text(exp.formatted(date: .abbreviated, time: .omitted))
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                        }
                        .padding(12)
                    }

                    Divider().background(Theme.border)

                    Button {
                        appState.removeServer(server)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.subheadline)
                                .foregroundStyle(Theme.danger)
                                .frame(width: 34, height: 34)
                                .background(Theme.danger.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                            Text(appState.t(.disconnectServer))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.danger)
                            Spacer()
                        }
                        .padding(12)
                    }
                } else {
                    Divider().background(Theme.border)
                    Button {
                        showAddServerSheet = true
                    } label: {
                        HStack(spacing: 12) {
                            settingsIcon("plus")
                            Text(appState.t(.addXtreamServer))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Theme.accent)
                            Spacer()
                        }
                        .padding(12)
                    }
                }
            }
            .litCard(cornerRadius: 14)
        }
    }

    // MARK: - Player Settings

    private var playerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "play.circle", title: appState.t(.playerSection))

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    settingsIcon("film.stack")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.t(.playerEngine))
                            .font(.subheadline)
                            .foregroundStyle(.white)
                        Text(appState.t(.playerEngineDesc))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Menu {
                        menuOption(appState.t(.playerEngineAutoFull), selected: appState.settings.playerBackend == .auto) {
                            appState.settings.playerBackend = .auto
                            appState.persistState()
                        }
                        menuOption(appState.t(.playerEngineVLCFull), selected: appState.settings.playerBackend == .vlc) {
                            appState.settings.playerBackend = .vlc
                            appState.persistState()
                        }
                        menuOption(appState.t(.playerEngineAVPlayerFull), selected: appState.settings.playerBackend == .avplayer) {
                            appState.settings.playerBackend = .avplayer
                            appState.persistState()
                        }
                    } label: {
                        settingsMenuLabel(playerEngineShortLabel)
                    }
                }
                .padding(12)

                Divider().background(Theme.border)

                HStack(spacing: 12) {
                    settingsIcon("gobackward.10")
                    Text(appState.t(.skipDuration))
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Menu {
                        ForEach([5, 10, 15, 30], id: \.self) { seconds in
                            menuOption("\(seconds)s", selected: appState.settings.skipDurationSeconds == seconds) {
                                appState.settings.skipDurationSeconds = seconds
                                appState.persistState()
                            }
                        }
                    } label: {
                        settingsMenuLabel("\(appState.settings.skipDurationSeconds)s")
                    }
                }
                .padding(12)

                Divider().background(Theme.border)

                Toggle(isOn: Binding(
                    get: { appState.settings.hardwareAcceleration },
                    set: { val in
                        appState.settings.hardwareAcceleration = val
                        appState.persistState()
                    }
                )) {
                    HStack(spacing: 12) {
                        settingsIcon("cpu")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.t(.hardwareAcceleration))
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            Text(appState.t(.hardwareAccelerationDesc))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .tint(Theme.accent)
                .padding(12)

                Divider().background(Theme.border)

                Toggle(isOn: Binding(
                    get: { appState.settings.showClock },
                    set: { val in
                        appState.settings.showClock = val
                        appState.persistState()
                    }
                )) {
                    HStack(spacing: 12) {
                        settingsIcon("clock")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.t(.showClock))
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            Text(appState.t(.showClockDesc))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .tint(Theme.accent)
                .padding(12)

                Divider().background(Theme.border)

                HStack(spacing: 12) {
                    settingsIcon("timer")
                    Text(appState.t(.timeFormat))
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Menu {
                        menuOption(appState.t(.timeAuto), selected: appState.settings.timeFormat == .automatic) {
                            appState.settings.timeFormat = .automatic
                            appState.persistState()
                        }
                        menuOption(appState.t(.time12h), selected: appState.settings.timeFormat == .h12) {
                            appState.settings.timeFormat = .h12
                            appState.persistState()
                        }
                        menuOption(appState.t(.time24h), selected: appState.settings.timeFormat == .h24) {
                            appState.settings.timeFormat = .h24
                            appState.persistState()
                        }
                    } label: {
                        settingsMenuLabel(timeFormatLabel)
                    }
                }
                .padding(12)
            }
            .litCard(cornerRadius: 14)
        }
    }

    // MARK: - Subtitles

    private var subtitlesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "captions.bubble", title: appState.t(.subtitlesSection))

            HStack(spacing: 12) {
                settingsIcon("character.bubble")
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.t(.preferredLanguage))
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    Text(appState.t(.preferredLanguageDesc))
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Menu {
                    menuOption("Español", selected: appState.settings.preferredSubtitleLanguage == "es") {
                        appState.settings.preferredSubtitleLanguage = "es"
                        appState.persistState()
                    }
                    menuOption("English", selected: appState.settings.preferredSubtitleLanguage == "en") {
                        appState.settings.preferredSubtitleLanguage = "en"
                        appState.persistState()
                    }
                    menuOption("Français", selected: appState.settings.preferredSubtitleLanguage == "fr") {
                        appState.settings.preferredSubtitleLanguage = "fr"
                        appState.persistState()
                    }
                    menuOption("Português", selected: appState.settings.preferredSubtitleLanguage == "pt") {
                        appState.settings.preferredSubtitleLanguage = "pt"
                        appState.persistState()
                    }
                    menuOption(appState.t(.offOption), selected: appState.settings.preferredSubtitleLanguage == "off") {
                        appState.settings.preferredSubtitleLanguage = "off"
                        appState.persistState()
                    }
                } label: {
                    settingsMenuLabel(preferredSubtitleLabel)
                }
            }
            .padding(12)
            .litCard(cornerRadius: 14)
        }
    }

    // MARK: - Parental Control

    private var parentalControlSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "hand.raised.fill", title: appState.t(.parentalControlSection))

            VStack(spacing: 0) {
                Toggle(isOn: Binding(
                    get: { appState.settings.parentalControlEnabled },
                    set: { newValue in
                        if !newValue && !appState.settings.parentalPin.isEmpty {
                            currentPinInput = ""
                            newPinInput = ""
                            pinErrorMessage = nil
                            parentalPinAction = .unlockDisableFilter
                        } else {
                            appState.setParentalControlEnabled(newValue)
                        }
                    }
                )) {
                    HStack(spacing: 12) {
                        settingsIcon("eye.slash.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(appState.t(.blockAdultContent))
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                                if appState.settings.parentalControlEnabled && appState.hiddenAdultContentCount > 0 {
                                    Text("\(appState.hiddenAdultContentCount) \(appState.t(.hiddenAdultCountLabel))")
                                        .font(.caption2.bold())
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Theme.accent)
                                        .clipShape(Capsule())
                                }
                            }
                            Text(appState.t(.blockAdultContentDesc))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.leading)
                    }
                }
                .tint(Theme.accent)
                .padding(12)

                Divider().background(Theme.border)

                Button {
                    currentPinInput = ""
                    newPinInput = ""
                    pinErrorMessage = nil
                    parentalPinAction = appState.settings.parentalPin.isEmpty ? .configurePin : .managePin
                } label: {
                    HStack(spacing: 12) {
                        settingsIcon(appState.settings.parentalPin.isEmpty ? "lock.open" : "lock.fill")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.settings.parentalPin.isEmpty ? appState.t(.parentalPinSet) : appState.t(.parentalPinChange))
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            Text(appState.settings.parentalPin.isEmpty ? appState.t(.parentalPinOptional) : appState.t(.parentalPinActive))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(12)
                }
            }
            .litCard(cornerRadius: 14)
        }
    }

    // MARK: - Categories

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "square.grid.2x2", title: appState.t(.categoriesSection))

            VStack(spacing: 0) {
                categoryLink(kind: .live, icon: "tv", title: appState.t(.manageLiveCategories))
                Divider().background(Theme.border)
                categoryLink(kind: .movies, icon: "film", title: appState.t(.manageMovieCategories))
                Divider().background(Theme.border)
                categoryLink(kind: .series, icon: "play.tv", title: appState.t(.manageSeriesCategories))

                if !appState.currentProfileData.hiddenChannelIds.isEmpty {
                    Divider().background(Theme.border)
                    Button {
                        appState.restoreHiddenChannels()
                    } label: {
                        HStack(spacing: 12) {
                            settingsIcon("eye")
                            Text("\(appState.t(.restoreHiddenChannels)) (\(appState.currentProfileData.hiddenChannelIds.count))")
                                .font(.subheadline)
                                .foregroundStyle(Theme.accent)
                            Spacer()
                        }
                        .padding(12)
                    }
                }
            }
            .litCard(cornerRadius: 14)
        }
    }

    private func categoryLink(kind: CategoryManageKind, icon: String, title: String) -> some View {
        NavigationLink {
            CategoryManagementView(kind: kind)
        } label: {
            HStack(spacing: 12) {
                settingsIcon(icon)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(12)
        }
    }

    // MARK: - EPG & Privacy

    private var epgSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "calendar", title: appState.t(.epgSection))

            HStack(spacing: 12) {
                settingsIcon("arrow.triangle.2.circlepath")
                Text(appState.t(.updateInterval))
                    .font(.subheadline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Menu {
                    ForEach([6, 12, 24], id: \.self) { hours in
                        menuOption("\(hours) \(appState.t(.everyHours))", selected: appState.settings.epgUpdateIntervalHours == hours) {
                            appState.settings.epgUpdateIntervalHours = hours
                            appState.persistState()
                        }
                    }
                } label: {
                    settingsMenuLabel("\(appState.settings.epgUpdateIntervalHours) \(appState.t(.everyHours))")
                }
            }
            .padding(12)
            .litCard(cornerRadius: 14)
        }
    }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "stethoscope", title: appState.t(.diagnosticsTitle))

            NavigationLink {
                DiagnosticsView()
            } label: {
                HStack(spacing: 12) {
                    settingsIcon("waveform.path.ecg")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.t(.diagnosticsTitle))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                        Text(appState.t(.diagnosticsServerDesc))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(12)
            }
            .litCard(cornerRadius: 14)
        }
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(icon: "checkmark.shield", title: appState.t(.privacySection))

            VStack(spacing: 0) {
                Toggle(isOn: Binding(
                    get: { appState.settings.showRecentChannels },
                    set: { val in
                        appState.settings.showRecentChannels = val
                        appState.persistState()
                    }
                )) {
                    HStack(spacing: 12) {
                        settingsIcon("clock.arrow.circlepath")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(appState.t(.showRecentChannels))
                                .font(.subheadline)
                                .foregroundStyle(.white)
                            Text(appState.t(.showRecentChannelsDesc))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .tint(Theme.accent)
                .padding(12)

                Divider().background(Theme.border)
                clearRow(icon: "film", title: appState.t(.clearMovieHistory), danger: false) {
                    confirmClearAction = .movies
                }

                Divider().background(Theme.border)
                clearRow(icon: "tv", title: appState.t(.clearSeriesHistory), danger: false) {
                    confirmClearAction = .series
                }

                Divider().background(Theme.border)
                clearRow(icon: "play.circle", title: appState.t(.clearRecentChannels), danger: false) {
                    confirmClearAction = .recentChannels
                }

                Divider().background(Theme.border)
                clearRow(icon: "trash", title: appState.t(.clearAllHistory), danger: true) {
                    confirmClearAction = .all
                }
            }
            .litCard(cornerRadius: 14)
        }
    }

    private func clearRow(icon: String, title: String, danger: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                settingsIcon(icon, tint: danger ? Theme.danger : Theme.accent)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(danger ? Theme.danger : .white)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(12)
        }
    }

    // MARK: - New Profile Sheet

    private var newProfileSheet: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 18) {
                    TextField(appState.t(.profileNamePlaceholder), text: $newProfileName)
                        .foregroundStyle(.white)
                        .padding(14)
                        .background(Theme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    HStack(spacing: 12) {
                        ForEach(Theme.profileColors, id: \.self) { hex in
                            Button {
                                newProfileColor = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        if newProfileColor == hex {
                                            Image(systemName: "checkmark")
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                        }
                                    }
                            }
                        }
                    }

                    Button {
                        appState.createProfile(name: newProfileName, avatarColorHex: newProfileColor)
                        showNewProfileSheet = false
                    } label: {
                        Text(appState.t(.confirm))
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle(appState.t(.newProfile))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(appState.t(.cancel)) {
                        showNewProfileSheet = false
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func parentalPinSheet(action: ParentalPinAction) -> some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 16) {
                    if action == .unlockDisableFilter || action == .managePin {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(appState.t(.enterParentalPin))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.textSecondary)
                            SecureField("••••", text: $currentPinInput)
                                .keyboardType(.numberPad)
                                .foregroundStyle(.white)
                                .padding(14)
                                .background(Theme.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .onChange(of: currentPinInput) { _, val in
                                    currentPinInput = String(val.filter(\.isNumber).prefix(4))
                                }
                        }
                    }

                    if action == .configurePin || action == .managePin {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(appState.t(.createParentalPin))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.textSecondary)
                            SecureField("••••", text: $newPinInput)
                                .keyboardType(.numberPad)
                                .foregroundStyle(.white)
                                .padding(14)
                                .background(Theme.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .onChange(of: newPinInput) { _, val in
                                    newPinInput = String(val.filter(\.isNumber).prefix(4))
                                }
                        }
                    }

                    if let pinErrorMessage {
                        Text(pinErrorMessage)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Theme.danger)
                    }

                    Button {
                        handleParentalPinSubmit(action: action)
                    } label: {
                        Text(appState.t(.confirm))
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(isPinSubmitDisabled(action: action))

                    if action == .managePin {
                        Button(role: .destructive) {
                            if currentPinInput == appState.settings.parentalPin {
                                appState.settings.parentalPin = ""
                                appState.persistState()
                                parentalPinAction = nil
                            } else {
                                pinErrorMessage = appState.t(.wrongPinError)
                            }
                        } label: {
                            Text(appState.t(.removeParentalPin))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.danger)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Theme.danger.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle(appState.t(.parentalControlSection))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(appState.t(.cancel)) {
                        parentalPinAction = nil
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func isPinSubmitDisabled(action: ParentalPinAction) -> Bool {
        switch action {
        case .unlockDisableFilter:
            return currentPinInput.count != 4
        case .configurePin:
            return newPinInput.count != 4
        case .managePin:
            return currentPinInput.count != 4 || newPinInput.count != 4
        }
    }

    private func handleParentalPinSubmit(action: ParentalPinAction) {
        switch action {
        case .unlockDisableFilter:
            if currentPinInput == appState.settings.parentalPin {
                appState.setParentalControlEnabled(false)
                parentalPinAction = nil
            } else {
                pinErrorMessage = appState.t(.wrongPinError)
            }
        case .configurePin:
            guard newPinInput.count == 4 else { return }
            appState.settings.parentalPin = newPinInput
            appState.persistState()
            parentalPinAction = nil
        case .managePin:
            guard currentPinInput == appState.settings.parentalPin else {
                pinErrorMessage = appState.t(.wrongPinError)
                return
            }
            guard newPinInput.count == 4 else { return }
            appState.settings.parentalPin = newPinInput
            appState.persistState()
            parentalPinAction = nil
        }
    }

    // MARK: - Helpers

    private func sectionHeader(icon: String, title: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(Theme.accent)
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
        }
    }

    private func settingsIcon(_ systemName: String, tint: Color = Theme.accent) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 34, height: 34)
            .background(tint.opacity(0.16))
            .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func settingsMenuLabel(_ text: String) -> some View {
        HStack(spacing: 5) {
            Text(text)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .foregroundStyle(Theme.accent)
        .fixedSize(horizontal: true, vertical: false)
    }

    private func menuOption(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if selected {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    private var playerEngineShortLabel: String {
        switch appState.settings.playerBackend {
        case .auto: appState.t(.playerEngineAuto)
        case .vlc: appState.t(.playerEngineVLC)
        case .avplayer: appState.t(.playerEngineAVPlayer)
        }
    }

    private var timeFormatLabel: String {
        switch appState.settings.timeFormat {
        case .automatic: appState.t(.timeAuto)
        case .h12: appState.t(.time12h)
        case .h24: appState.t(.time24h)
        }
    }

    private var preferredSubtitleLabel: String {
        switch appState.settings.preferredSubtitleLanguage {
        case "es": "Español"
        case "en": "English"
        case "fr": "Français"
        case "pt": "Português"
        case "off": appState.t(.offOption)
        default: appState.settings.preferredSubtitleLanguage.uppercased()
        }
    }

    private func performClear(_ action: ClearHistoryAction) {
        switch action {
        case .movies: appState.clearMovieHistory()
        case .series: appState.clearSeriesHistory()
        case .recentChannels: appState.clearRecentChannels()
        case .all: appState.clearAllHistory()
        }
    }
}
