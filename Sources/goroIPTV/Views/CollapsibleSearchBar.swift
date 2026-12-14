import SwiftUI
import UIKit

struct CollapsibleSearchBar: View {
    @Environment(AppState.self) private var appState

    let placeholder: String
    @Binding var text: String
    @Binding var isSearching: Bool
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            if isSearching {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Theme.accent)
                    TextField(placeholder, text: $text)
                        .foregroundStyle(.white)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .focused($isFocused)
                        .onSubmit {
                            closeSearchIfEmpty()
                        }
                    if !text.isEmpty {
                        Button {
                            text = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Theme.surfaceElevated)
                .clipShape(Capsule())
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        isFocused = true
                    }
                }

                Button {
                    text = ""
                    isFocused = false
                    isSearching = false
                    dismissKeyboard()
                } label: {
                    Text(appState.t(.cancel))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 4)
                }
            } else {
                Button {
                    isSearching = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Theme.textSecondary)
                        Text(text.isEmpty ? placeholder : text)
                            .foregroundStyle(text.isEmpty ? Theme.textSecondary : .white)
                            .lineLimit(1)
                        Spacer()
                        if !text.isEmpty {
                            Button {
                                text = ""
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
                }
                .buttonStyle(.plain)
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused && text.isEmpty {
                isSearching = false
            }
        }
        .onDisappear {
            isFocused = false
            if text.isEmpty {
                isSearching = false
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    closeSearchIfEmpty()
                } label: {
                    Label(appState.t(.done), systemImage: "keyboard.chevron.compact.down")
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }

    private func closeSearchIfEmpty() {
        isFocused = false
        if text.isEmpty {
            isSearching = false
        }
        dismissKeyboard()
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
