import SwiftUI

struct MenuBarView: View {
    @ObservedObject private var store = ClipboardStore.shared

    var body: some View {
        VStack(spacing: 0) {
            searchHeader
            Divider()

            if recentItems.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 30))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text("暂无剪贴板记录")
                        .foregroundColor(.secondary)
                }
                .frame(width: 320, height: 140)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(recentItems) { item in
                            MenuBarItemRow(item: item)
                        }
                    }
                }
                .frame(maxHeight: 360)
            }

            Divider()
            footer
        }
        .frame(width: 320)
    }

    private var searchHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("搜索…", text: $store.searchText)
                .textFieldStyle(.plain)
        }
        .padding(10)
    }

    private var recentItems: [ClipboardItem] {
        store.recentItems(limit: 12)
    }

    private var footer: some View {
        HStack {
            Button {
                NotificationCenter.default.post(name: .openHistoryWindow, object: nil)
            } label: {
                Label("打开历史", systemImage: "rectangle.expand.vertical")
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                NotificationCenter.default.post(name: .openPreferencesWindow, object: nil)
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("偏好设置")

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.borderless)
            .help("退出")
        }
        .padding(10)
    }
}

struct MenuBarItemRow: View {
    @ObservedObject private var store = ClipboardStore.shared
    let item: ClipboardItem

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 10) {
            if item.type == .image, let img = store.image(for: item) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 26, height: 26)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                Image(systemName: item.type.icon)
                    .foregroundColor(.accentColor)
                    .frame(width: 26)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.preview)
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(relativeTimeString(from: item.timestamp))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 0)

            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .background(hovering ? Color.accentColor.opacity(0.07) : Color.clear)
        .onHover { hovering = $0 }
        .onTapGesture {
            NotificationCenter.default.post(name: .pasteToFrontmostApp, object: item)
        }
    }
}
