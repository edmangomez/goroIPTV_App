import SwiftUI

struct EPGView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let channel: LiveStream

    @State private var listings: [EPGListing] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if isLoading {
                    ProgressView()
                        .tint(Theme.accent)
                } else if listings.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .font(.largeTitle)
                            .foregroundStyle(Theme.textSecondary)
                        Text(errorMessage ?? appState.t(.noEPGAvailable))
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(listings) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(timeRange(for: item))
                                            .font(.caption.monospacedDigit().weight(.semibold))
                                            .foregroundStyle(Theme.accent)
                                        Spacer()
                                        if isCurrentlyAiring(item) {
                                            Text(appState.t(.liveBadge))
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Theme.danger)
                                                .foregroundStyle(.white)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Text(item.decodedTitle)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)

                                    if !item.decodedDescription.isEmpty {
                                        Text(item.decodedDescription)
                                            .font(.caption)
                                            .foregroundStyle(Theme.textSecondary)
                                            .lineLimit(3)
                                    }
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .litCard(cornerRadius: 12)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .navigationTitle("\(channel.name) • \(appState.t(.epgTitle))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        appState.playLiveChannel(channel)
                        dismiss()
                    } label: {
                        Label(appState.t(.play), systemImage: "play.fill")
                            .foregroundStyle(Theme.accent)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(appState.t(.close)) {
                        dismiss()
                    }
                    .foregroundStyle(Theme.textSecondary)
                }
            }
            .task {
                await loadEPG()
            }
        }
    }

    private func loadEPG() async {
        guard let server = appState.activeServer else {
            isLoading = false
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            listings = try await XtreamAPIClient.shared.fetchShortEPG(
                server: server,
                streamId: channel.streamId,
                limit: 20
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func isCurrentlyAiring(_ item: EPGListing) -> Bool {
        guard let start = item.startDate, let end = item.endDate else { return false }
        let now = Date()
        return now >= start && now <= end
    }

    private func timeRange(for item: EPGListing) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        if let start = item.startDate, let end = item.endDate {
            return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
        }
        return "\(item.start) – \(item.end)"
    }
}
