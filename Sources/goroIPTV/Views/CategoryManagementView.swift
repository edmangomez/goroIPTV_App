import SwiftUI

struct CategoryManagementView: View {
    @Environment(AppState.self) private var appState

    let kind: CategoryManageKind

    @State private var searchText = ""

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Theme.textSecondary)
                    TextField(appState.t(.filterCategories), text: $searchText)
                        .foregroundStyle(.white)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Theme.surfaceElevated)
                .clipShape(Capsule())
                .padding(.horizontal, 16)

                HStack(spacing: 10) {
                    actionChip(appState.t(.showAll)) {
                        appState.setHiddenCategories(kind: kind, ids: [])
                    }
                    actionChip(appState.t(.hideAll)) {
                        appState.setHiddenCategories(kind: kind, ids: Set(allCategories.map(\.categoryId)))
                    }
                    actionChip(appState.t(.invertSelection)) {
                        let allIds = Set(allCategories.map(\.categoryId))
                        let inverted = allIds.subtracting(hiddenIds)
                        appState.setHiddenCategories(kind: kind, ids: inverted)
                    }
                }
                .padding(.horizontal, 16)

                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredCategories) { cat in
                            let isVisible = !hiddenIds.contains(cat.categoryId)
                            Button {
                                appState.toggleCategoryHidden(kind: kind, categoryId: cat.categoryId)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isVisible ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(isVisible ? Theme.accent : Theme.textTertiary)
                                    Text(cat.categoryName)
                                        .font(.subheadline)
                                        .foregroundStyle(isVisible ? .white : Theme.textTertiary)
                                        .lineLimit(1)
                                    Spacer()
                                }
                                .padding(13)
                                .litCard(cornerRadius: 12)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .padding(.top, 10)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var title: String {
        switch kind {
        case .live: appState.t(.manageLiveCategories)
        case .movies: appState.t(.manageMovieCategories)
        case .series: appState.t(.manageSeriesCategories)
        }
    }

    private var allCategories: [XtreamCategory] {
        let raw: [XtreamCategory]
        switch kind {
        case .live: raw = appState.liveCategories
        case .movies: raw = appState.vodCategories
        case .series: raw = appState.seriesCategories
        }
        let deduped = raw.deduplicatedById()
        guard appState.settings.parentalControlEnabled else { return deduped }
        return deduped.filter { !ParentalControlFilter.isAdultText($0.categoryName) }
    }

    private var hiddenIds: Set<String> {
        switch kind {
        case .live: appState.currentProfileData.hiddenLiveCategoryIds
        case .movies: appState.currentProfileData.hiddenMovieCategoryIds
        case .series: appState.currentProfileData.hiddenSeriesCategoryIds
        }
    }

    private var filteredCategories: [XtreamCategory] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return allCategories }
        return allCategories.filter { $0.categoryName.localizedCaseInsensitiveContains(q) }
    }

    private func actionChip(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Theme.surfaceElevated)
                .clipShape(Capsule())
        }
    }
}
