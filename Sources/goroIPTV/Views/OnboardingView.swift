import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var appState

    @State private var step = 1
    @State private var profileName = "Main"
    @State private var selectedColorHex = Theme.profileColors[0]

    @State private var serverName = "Mi IPTV"
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isTesting = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 24)

                    // Brand Badge matching IMG_8432
                    VStack(spacing: 12) {
                        HStack(alignment: .lastTextBaseline, spacing: 2) {
                            Text("goro")
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("IPTV")
                                .font(.system(size: 24, weight: .heavy, design: .rounded))
                                .foregroundStyle(Theme.accent)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Theme.accent, lineWidth: 1.8)
                        )
                        .shadow(color: Theme.accent.opacity(0.25), radius: 14)

                        Text(appState.t(.welcomeSubtitle))
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    // Language Quick Toggle
                    Picker("", selection: Binding(
                        get: { appState.settings.language },
                        set: { newLang in
                            appState.settings.language = newLang
                        }
                    )) {
                        ForEach(AppLanguage.allCases, id: \.self) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 240)

                    // Main Card
                    VStack(alignment: .leading, spacing: 18) {
                        if step == 1 {
                            profileStep
                        } else {
                            serverStep
                        }
                    }
                    .padding(22)
                    .litCard(cornerRadius: 20, background: Theme.surface)

                    // Bottom Info Note matching IMG_8432
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "info.circle")
                            .foregroundStyle(Theme.accent)
                            .font(.subheadline)
                        Text(appState.t(.localOnlyNote))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.accent.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Theme.accent.opacity(0.28), lineWidth: 1)
                    )

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 20)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var profileStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(appState.t(.createLocalProfile))
                .font(.title3.bold())
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 6) {
                Text(appState.t(.profileName))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                HStack(spacing: 10) {
                    Image(systemName: "person.fill")
                        .foregroundStyle(Theme.textSecondary)
                    TextField(appState.t(.profileNamePlaceholder), text: $profileName)
                        .foregroundStyle(.white)
                        .autocorrectionDisabled()
                }
                .padding(13)
                .background(Theme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(appState.t(.avatarColor))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                HStack(spacing: 12) {
                    ForEach(Theme.profileColors, id: \.self) { hex in
                        Button {
                            selectedColorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 36, height: 36)
                                .overlay {
                                    if selectedColorHex == hex {
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                    }
                                }
                                .overlay {
                                    if selectedColorHex == hex {
                                        Circle()
                                            .stroke(.white, lineWidth: 2)
                                            .padding(-3)
                                    }
                                }
                        }
                    }
                }
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    step = 2
                }
            } label: {
                HStack {
                    Text(appState.t(.continueAction))
                    Image(systemName: "arrow.right")
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.top, 6)
        }
    }

    private var serverStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        step = 1
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.headline)
                        .foregroundStyle(Theme.textSecondary)
                }
                Text(appState.t(.connectXtreamTitle))
                    .font(.title3.bold())
                    .foregroundStyle(.white)
            }

            Text(appState.t(.connectXtreamSubtitle))
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)

            fieldBlock(
                label: appState.t(.serverName),
                icon: "tag",
                placeholder: appState.t(.serverNamePlaceholder),
                text: $serverName
            )

            fieldBlock(
                label: appState.t(.serverURL),
                icon: "globe",
                placeholder: appState.t(.serverURLPlaceholder),
                text: $serverURL,
                keyboard: .URL
            )

            fieldBlock(
                label: appState.t(.username),
                icon: "person",
                placeholder: appState.t(.usernamePlaceholder),
                text: $username
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(appState.t(.password))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)

                HStack(spacing: 10) {
                    Image(systemName: "lock")
                        .foregroundStyle(Theme.textSecondary)
                    if showPassword {
                        TextField(appState.t(.passwordPlaceholder), text: $password)
                            .foregroundStyle(.white)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else {
                        SecureField(appState.t(.passwordPlaceholder), text: $password)
                            .foregroundStyle(.white)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye" : "eye.slash")
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .padding(13)
                .background(Theme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 11))
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }

            Button {
                Task {
                    await connectServer()
                }
            } label: {
                HStack(spacing: 8) {
                    if isTesting {
                        ProgressView().tint(.black)
                    }
                    Text(isTesting ? appState.t(.connecting) : appState.t(.testAndConnect))
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.accent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(isTesting)
            .padding(.top, 4)

            Button {
                Task {
                    await appState.completeOnboarding(
                        profileName: profileName,
                        avatarColorHex: selectedColorHex,
                        server: nil
                    )
                }
            } label: {
                Text(appState.t(.skipForNow))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
        }
    }

    private func fieldBlock(
        label: String,
        icon: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(Theme.textSecondary)
                TextField(placeholder, text: text)
                    .foregroundStyle(.white)
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            .padding(13)
            .background(Theme.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 11))
        }
    }

    private func connectServer() async {
        errorMessage = nil
        let cleanURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPass = password.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanURL.isEmpty, !cleanUser.isEmpty, !cleanPass.isEmpty else {
            errorMessage = appState.t(.missingFields)
            return
        }

        isTesting = true
        defer { isTesting = false }

        do {
            let server = try await appState.testServerConnection(
                name: serverName,
                url: cleanURL,
                username: cleanUser,
                password: cleanPass
            )
            await appState.completeOnboarding(
                profileName: profileName,
                avatarColorHex: selectedColorHex,
                server: server
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
