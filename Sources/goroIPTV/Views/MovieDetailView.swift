import SwiftUI

struct MovieDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    let movie: VODStream

    @State private var detailInfo: VODDetailInfo?
    @State private var resolvedExtension: String?
    @State private var isLoadingInfo = false

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header with Poster & Title matching IMG_8449
                    HStack(alignment: .top, spacing: isRegularWidth ? 24 : 16) {
                        CachedAsyncImage(urlString: posterURL, maxPixelSize: 1080) {
                            Rectangle().fill(Theme.surfaceElevated)
                        }
                        .frame(width: isRegularWidth ? 170 : 118, height: isRegularWidth ? 250 : 174)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 10) {
                            Text(movie.name)
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 8) {
                                if let rating = effectiveRating {
                                    RatingBadge(text: rating)
                                }
                                if let year = releaseYear, !year.isEmpty {
                                    Text("•  \(year)")
                                        .font(.subheadline)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }

                            if let duration = detailInfo?.duration, !duration.isEmpty {
                                Label(duration, systemImage: "clock")
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                    }

                    // Action Buttons matching IMG_8449
                    HStack(spacing: 10) {
                        Button {
                            appState.playMovie(movie, resume: true, overrideExtension: resolvedExtension)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "play.fill")
                                Text(hasProgress ? appState.t(.resume) : appState.t(.play))
                            }
                            .font(.subheadline.bold())
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Theme.accent)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        Button {
                            appState.toggleFavoriteMovie(movie.streamId)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isFav ? "heart.fill" : "heart")
                                    .foregroundStyle(isFav ? Theme.accent : Theme.textSecondary)
                                Text(isFav ? appState.t(.favourited) : appState.t(.favourite))
                                    .foregroundStyle(.white)
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .background(Theme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }

                        Button {
                            appState.toggleWatchedMovie(movie.streamId)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: isWatched ? "checkmark.circle.fill" : "checkmark.circle")
                                    .foregroundStyle(isWatched ? Theme.success : Theme.textSecondary)
                                Text(isWatched ? appState.t(.watched) : appState.t(.markWatched))
                                    .foregroundStyle(.white)
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 13)
                            .background(Theme.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }

                    // Versions section
                    VStack(alignment: .leading, spacing: 10) {
                        Text(appState.t(.versions))
                            .font(.headline)
                            .foregroundStyle(.white)

                        Button {
                            appState.playMovie(movie, resume: false, overrideExtension: resolvedExtension)
                        } label: {
                            HStack {
                                let ext = (resolvedExtension?.isEmpty == false ? resolvedExtension : nil) ?? movie.containerExtension
                                Text("\(movie.name) (\(ext.uppercased()))")
                                    .font(.subheadline)
                                    .foregroundStyle(Theme.textSecondary)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "play.circle")
                                    .font(.title3)
                                    .foregroundStyle(Theme.accent)
                            }
                            .padding(14)
                            .litCard(cornerRadius: 12)
                        }
                    }

                    // Synopsis
                    VStack(alignment: .leading, spacing: 8) {
                        Text(appState.t(.synopsis))
                            .font(.headline)
                            .foregroundStyle(.white)

                        if isLoadingInfo && detailInfo == nil {
                            ProgressView().tint(Theme.accent)
                        } else {
                            let plot = detailInfo?.plot ?? ""
                            Text(plot.isEmpty ? appState.t(.noSynopsis) : plot)
                                .font(.body)
                                .foregroundStyle(Theme.textSecondary)
                                .lineSpacing(4)
                        }
                    }

                    // Cast / Director / Genre card matching IMG_8449
                    if let info = detailInfo,
                       (!info.cast.isEmpty || !info.director.isEmpty || !info.genre.isEmpty) {
                        VStack(alignment: .leading, spacing: 12) {
                            if !info.cast.isEmpty {
                                metadataRow(label: appState.t(.cast), value: info.cast)
                            }
                            if !info.director.isEmpty {
                                Divider().background(Theme.border)
                                metadataRow(label: appState.t(.director), value: info.director)
                            }
                            if !info.genre.isEmpty {
                                Divider().background(Theme.border)
                                metadataRow(label: appState.t(.genre), value: info.genre)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .litCard(cornerRadius: 14)
                    }
                }
                .padding(isRegularWidth ? 24 : 16)
                .padding(.bottom, 32)
                .frame(maxWidth: 960)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Theme.surfaceElevated)
                        .clipShape(Circle())
                }
            }
        }
        .task {
            await loadVODInfo()
        }
    }

    private var posterURL: String {
        if let img = detailInfo?.movieImage, !img.isEmpty {
            return img
        }
        return movie.streamIcon
    }

    private var effectiveRating: String? {
        if let r = detailInfo?.rating, !r.isEmpty, r != "0" {
            return r
        }
        return movie.displayRating
    }

    private var releaseYear: String? {
        guard let rel = detailInfo?.releaseDate, rel.count >= 4 else { return nil }
        return String(rel.prefix(4))
    }

    private var hasProgress: Bool {
        appState.watchProgress(forMovie: movie.streamId) != nil
    }

    private var isFav: Bool {
        appState.isFavoriteMovie(movie.streamId)
    }

    private var isWatched: Bool {
        appState.isWatchedMovie(movie.streamId)
    }

    private func metadataRow(label: String, value: String) -> some View {
        Text("\(label): ")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
        + Text(value)
            .font(.subheadline)
            .foregroundStyle(Theme.textSecondary)
    }

    private func loadVODInfo() async {
        guard let server = appState.activeServer else { return }
        isLoadingInfo = true
        defer { isLoadingInfo = false }
        if let response = try? await XtreamAPIClient.shared.fetchVODInfo(server: server, vodId: movie.streamId) {
            detailInfo = response.info
            if let ext = response.movieData?.containerExtension, !ext.isEmpty {
                resolvedExtension = ext
            }
        }
    }
}
