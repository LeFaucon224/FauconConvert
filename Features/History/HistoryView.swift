import SwiftUI

struct HistoryView: View {
    @StateObject private var viewModel = HistoryViewModel()

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Historique",
                subtitle: subtitleText,
                trailing: viewModel.entries.isEmpty ? nil : AnyView(clearButton)
            )

            if viewModel.entries.isEmpty {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        ForEach(viewModel.groupedEntries, id: \.title) { group in
                            dayGroup(title: group.title, entries: group.entries)
                        }
                    }
                    .padding(28)
                }
            }
        }
    }

    private var subtitleText: String {
        let count = viewModel.entries.count
        return count == 0 ? "Aucune opération pour le moment" : "\(count) opération\(count > 1 ? "s" : "")"
    }

    private var clearButton: some View {
        Button(action: viewModel.clearAll) {
            Text("Effacer l'historique")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Les fichiers déjà créés ne sont pas supprimés.")
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "clock")
                .font(.system(size: 36))
                .foregroundColor(FCColor.textSecondary)
            Text("Rien à montrer pour le moment.")
                .font(FCFont.body)
                .foregroundColor(FCColor.textSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func dayGroup(title: String, entries: [HistoryEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(FCColor.text)

            VStack(spacing: 0) {
                columnHeader
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    if index > 0 { Divider() }
                    HistoryRow(
                        entry: entry,
                        isRetrying: viewModel.retryingIDs.contains(entry.id),
                        retryError: viewModel.retryErrors[entry.id],
                        canRetry: viewModel.canRetry(entry),
                        onReveal: { viewModel.revealInFinder($0) },
                        onRetry: { viewModel.retry(entry) },
                        onRemove: { viewModel.removeEntry(entry.id) }
                    )
                }
            }
            .background(
                RoundedRectangle(cornerRadius: FCRadius.card)
                    .fill(FCColor.centerBackground)
                    .overlay(RoundedRectangle(cornerRadius: FCRadius.card).strokeBorder(FCColor.border))
            )
        }
    }

    private var columnHeader: some View {
        HStack {
            Text("Fichier").frame(width: 220, alignment: .leading)
            Text("Opération").frame(width: 160, alignment: .leading)
            Text("Taille").frame(width: 170, alignment: .leading)
            Text("État").frame(width: 90, alignment: .leading)
            Spacer()
            Text("Action")
        }
        .font(FCFont.label)
        .foregroundColor(FCColor.textSecondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry
    let isRetrying: Bool
    let retryError: String?
    let canRetry: Bool
    let onReveal: (URL) -> Void
    let onRetry: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.fileName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .lineLimit(1)
                    .frame(width: 220, alignment: .leading)

                Text(entry.operationLabel)
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
                    .frame(width: 160, alignment: .leading)

                Text(sizeText)
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
                    .frame(width: 170, alignment: .leading)

                Text(entry.state.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(stateColor)
                    .frame(width: 90, alignment: .leading)

                Spacer()

                actionButton

                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(FCColor.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Retirer \(entry.fileName) de l'historique")
            }

            if let retryError {
                Text(retryError)
                    .font(FCFont.detail)
                    .foregroundColor(FCColor.error)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 220 + 16)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var actionButton: some View {
        switch entry.state {
        case .completed:
            if let url = entry.outputURL {
                secondaryButton("Voir") { onReveal(url) }
            }
        case .failed:
            if isRetrying {
                ProgressView().scaleEffect(0.6).frame(width: 60)
            } else if canRetry {
                secondaryButton("Réessayer", action: onRetry)
            }
        case .cancelled:
            EmptyView()
        }
    }

    private var sizeText: String {
        let before = ByteCountFormatter.string(fromByteCount: entry.sizeBefore, countStyle: .file)
        guard let after = entry.sizeAfter else { return before }
        return "\(before) → \(ByteCountFormatter.string(fromByteCount: after, countStyle: .file))"
    }

    private var stateColor: Color {
        switch entry.state {
        case .completed: return FCColor.success
        case .failed: return FCColor.error
        case .cancelled: return FCColor.textSecondary
        }
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
        }
        .buttonStyle(.plain)
    }
}
