import SwiftUI
import UIKit

struct CategoryDrawerItem: Identifiable, Hashable {
    let id: String
    let selection: CategoryFilterSelection
    let title: String
    let icon: String
    let iconColor: Color
    let count: Int?
}

struct CategoryDrawerOverlay: View {
    @Binding var isPresented: Bool
    @Binding var selection: CategoryFilterSelection

    let allTitle: String
    let allCount: Int
    let includeContinueWatching: Bool
    let includeRecentlyWatched: Bool
    let includeCatchUp: Bool
    let categories: [XtreamCategory]
    let countsByCategoryId: [String: Int]

    var body: some View {
        if isPresented {
            ZStack(alignment: .leading) {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                        withAnimation(.easeOut(duration: 0.22)) {
                            isPresented = false
                        }
                    }

                CategorySidebarPanel(
                    selection: $selection,
                    allTitle: allTitle,
                    allCount: allCount,
                    includeContinueWatching: includeContinueWatching,
                    includeRecentlyWatched: includeRecentlyWatched,
                    includeCatchUp: includeCatchUp,
                    categories: categories,
                    countsByCategoryId: countsByCategoryId,
                    onSelect: {
                        withAnimation(.easeOut(duration: 0.2)) {
                            isPresented = false
                        }
                    }
                )
                .frame(maxWidth: 330)
                .transition(.move(edge: .leading))
            }
            .zIndex(20)
        }
    }
}

struct CategorySidebarPanel: View {
    @Environment(AppState.self) private var appState
    @Binding var selection: CategoryFilterSelection

    let allTitle: String
    let allCount: Int
    let includeContinueWatching: Bool
    let includeRecentlyWatched: Bool
    let includeCatchUp: Bool
    let categories: [XtreamCategory]
    let countsByCategoryId: [String: Int]
    var onSelect: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil

    @State private var filterText = ""

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease")
                        .foregroundStyle(Theme.textSecondary)
                    TextField(appState.t(.filterCategories), text: $filterText)
                        .foregroundStyle(.white)
                        .autocorrectionDisabled()
                    if !filterText.isEmpty {
                        Button {
                            filterText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Theme.surfaceElevated)
                .clipShape(Capsule())

                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(Theme.surfaceElevated)
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            ScrollView {
                LazyVStack(spacing: 4) {
                    drawerRow(
                        title: allTitle,
                        icon: "square.grid.2x2",
                        iconColor: Theme.textSecondary,
                        count: allCount,
                        target: .all
                    )

                    if includeContinueWatching {
                        drawerRow(
                            title: appState.t(.continueWatching),
                            icon: "play.circle",
                            iconColor: Theme.accent,
                            count: nil,
                            target: .continueWatching
                        )
                    }

                    if includeRecentlyWatched {
                        drawerRow(
                            title: appState.t(.recentlyWatched),
                            icon: "clock",
                            iconColor: Theme.accent,
                            count: nil,
                            target: .recentlyWatched
                        )
                    }

                    drawerRow(
                        title: appState.t(.favourites),
                        icon: "heart",
                        iconColor: Theme.accent,
                        count: nil,
                        target: .favourites
                    )

                    if includeCatchUp {
                        drawerRow(
                            title: appState.t(.catchUpOnly),
                            icon: "backward.end",
                            iconColor: Theme.accent,
                            count: nil,
                            target: .catchUp
                        )
                    }

                    Divider()
                        .background(Theme.border)
                        .padding(.vertical, 6)

                    ForEach(filteredCategories) { cat in
                        drawerRow(
                            title: cat.categoryName,
                            icon: "play.circle",
                            iconColor: Theme.textSecondary,
                            count: countsByCategoryId[cat.categoryId] ?? 0,
                            target: .category(id: cat.categoryId, name: cat.categoryName)
                        )
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .frame(maxHeight: .infinity)
        .background(Theme.background)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Theme.border)
                .frame(width: 1)
        }
    }

    private var filteredCategories: [XtreamCategory] {
        let query = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return categories }
        return categories.filter { $0.categoryName.localizedCaseInsensitiveContains(query) }
    }

    private func drawerRow(
        title: String,
        icon: String,
        iconColor: Color,
        count: Int?,
        target: CategoryFilterSelection
    ) -> some View {
        let isSelected = selection == target
        return Button {
            selection = target
            onSelect?()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundStyle(isSelected ? Theme.accent : iconColor)
                    .frame(width: 22)

                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Theme.accent : .white)
                    .lineLimit(1)

                Spacer()

                if let count {
                    Text("\(count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isSelected ? Theme.accent : Theme.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(isSelected ? Theme.accentTint : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}
