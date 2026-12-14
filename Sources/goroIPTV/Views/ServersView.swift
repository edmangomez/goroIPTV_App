import SwiftUI

struct ServersView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var editingServer: XtreamServer?
    @State private var showAddSheet = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 14) {
                    if appState.servers.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "server.rack")
                                .font(.system(size: 38))
                                .foregroundStyle(Theme.accent)
                            Text(appState.t(.noServerTitle))
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text(appState.t(.noServerMessage))
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(28)
                        .frame(maxWidth: .infinity)
                        .litCard(cornerRadius: 16)
                    } else {
                        ForEach(appState.servers) { server in
                            serverRow(server)
                        }
                    }

                    Button {
                        showAddSheet = true
                    } label: {
                        Label(appState.t(.addServer), systemImage: "plus.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.top, 6)
                }
                .padding(16)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(appState.t(.serversAndPlaylists))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddSheet) {
            ServerEditorSheet(existingServer: nil)
        }
        .sheet(item: $editingServer) { server in
            ServerEditorSheet(existingServer: server)
        }
    }

    private func serverRow(_ server: XtreamServer) -> some View {
        let isActive = appState.activeServer?.id == server.id
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(server.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                        if isActive {
                            Text(appState.t(.activeBadge))
                                .font(.caption2.bold())
                                .foregroundStyle(.black)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Theme.accent)
                                .clipShape(Capsule())
                        }
                    }
                    Text(server.normalizedBaseURL)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                    Text("\(appState.t(.username)): \(server.username)")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }

                Spacer()

                if let info = server.userInfo {
                    Text(server.isActiveStatus ? appState.t(.statusActive) : info.status.uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(server.isActiveStatus ? Theme.accent : Theme.danger)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Theme.accentTint)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }

            if let exp = server.userInfo?.expirationDate {
                Text("\(appState.t(.expiresLabel)): \(exp.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }

            HStack(spacing: 10) {
                if !isActive {
                    Button {
                        Task {
                            await appState.selectServer(server)
                        }
                    } label: {
                        Text(appState.t(.switchServer))
                            .font(.caption.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Theme.accent)
                            .clipShape(Capsule())
                    }
                }

                Button {
                    editingServer = server
                } label: {
                    Text(appState.t(.editServer))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Theme.surfaceElevated)
                        .clipShape(Capsule())
                }

                Spacer()

                Button(role: .destructive) {
                    appState.removeServer(server)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                        .padding(8)
                        .background(Theme.danger.opacity(0.12))
                        .clipShape(Circle())
                }
            }
        }
        .padding(14)
        .litCard(cornerRadius: 14)
    }
}

struct ServerEditorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let existingServer: XtreamServer?

    @State private var name = ""
    @State private var serverURL = ""
    @State private var username = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isTesting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        field(appState.t(.serverName), placeholder: appState.t(.serverNamePlaceholder), text: $name)
                        field(appState.t(.serverURL), placeholder: appState.t(.serverURLPlaceholder), text: $serverURL, keyboard: .URL)
                        field(appState.t(.username), placeholder: appState.t(.usernamePlaceholder), text: $username)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(appState.t(.password))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                            HStack {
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
                                await save()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isTesting {
                                    ProgressView().tint(.black)
                                }
                                Text(isTesting ? appState.t(.connecting) : appState.t(.saveServer))
                            }
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(isTesting)
                        .padding(.top, 8)
                    }
                    .padding(18)
                }
            }
            .navigationTitle(existingServer == nil ? appState.t(.addServer) : appState.t(.editServer))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(appState.t(.cancel)) {
                        dismiss()
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
            .onAppear {
                if let existingServer {
                    name = existingServer.name
                    serverURL = existingServer.serverURL
                    username = existingServer.username
                    password = existingServer.password
                }
            }
        }
    }

    private func field(
        _ title: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
            TextField(placeholder, text: text)
                .foregroundStyle(.white)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(13)
                .background(Theme.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 11))
        }
    }

    private func save() async {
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
            var tested = try await appState.testServerConnection(
                name: name,
                url: cleanURL,
                username: cleanUser,
                password: cleanPass
            )
            if let existingServer {
                tested.id = existingServer.id
            }
            await appState.addOrUpdateServer(tested, makeActive: true)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
