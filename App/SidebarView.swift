import SwiftUI

struct SidebarView: View {
    @Binding var selection: NavigationItem
    var onAboutTapped: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(NavigationGroup.allCases, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.rawValue)
                                .font(FCFont.label)
                                .foregroundColor(FCColor.textSecondary)
                                .padding(.horizontal, 14)
                                .padding(.bottom, 4)

                            ForEach(items(in: group)) { item in
                                SidebarRow(
                                    item: item,
                                    isSelected: selection == item,
                                    action: { selection = item }
                                )
                            }
                        }
                    }
                }
                .padding(.top, 18)
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 0)

            Button(action: onAboutTapped) {
                HStack(spacing: 10) {
                    Image("LeFauconLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 9))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(AppInfo.publisherName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(FCColor.text)
                        Text("À propos")
                            .font(FCFont.detail)
                            .foregroundColor(FCColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(10)
            }
            .buttonStyle(.plain)
            .padding(10)
        }
        .frame(minWidth: 230, idealWidth: 260, maxWidth: 300)
        .background(FCColor.menuBackground)
    }

    private func items(in group: NavigationGroup) -> [NavigationItem] {
        NavigationItem.allCases.filter { $0.group == group }
    }
}

private struct SidebarRow: View {
    let item: NavigationItem
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: item.symbolName)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 18)
                Text(item.title)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                Spacer(minLength: 0)
            }
            .foregroundColor(isSelected ? .white : FCColor.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: FCRadius.button)
                    .fill(isSelected ? FCColor.blue : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }
}
