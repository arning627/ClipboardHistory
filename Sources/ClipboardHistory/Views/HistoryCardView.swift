import SwiftUI

/// 横向卡片式历史条目
struct HistoryCardView: View {
    @ObservedObject private var store = ClipboardStore.shared
    let item: ClipboardItem
    var compact: Bool = false

    @State private var hovering = false

    private var isSelected: Bool {
        store.selectedCardID == item.id
    }

    var body: some View {
        VStack(spacing: 0) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            footer
        }
        .frame(width: compact ? 122 : 176, height: compact ? 128 : 170)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isSelected ? Color.blue : (hovering ? Color.white.opacity(0.3) : Color.white.opacity(0.08)),
                        lineWidth: isSelected ? 2 : 1)
        )
        .shadow(color: .black.opacity(0.15), radius: hovering ? 7 : 4, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(alignment: .topTrailing) { cornerActions }
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { activate() }
        .contextMenu { contextMenu }
    }

    // MARK: - 预览

    @ViewBuilder
    private var preview: some View {
        switch item.type {
        case .image:
            if let img = store.image(for: item) {
                GeometryReader { geo in
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            } else {
                placeholder("photo")
            }
        case .text, .url:
            Text(item.preview)
                .font(.system(size: compact ? 10 : 12))
                .lineLimit(compact ? 4 : 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(compact ? 8 : 10)
        case .file:
            VStack(spacing: compact ? 4 : 6) {
                Image(systemName: "doc.fill")
                    .font(.system(size: compact ? 18 : 24))
                Text(item.preview)
                    .font(.caption)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(compact ? 8 : 10)
        }
    }

    private func placeholder(_ icon: String) -> some View {
        Rectangle()
            .fill(Color.accentColor.opacity(0.08))
            .overlay(Image(systemName: icon).font(.title2).foregroundColor(.secondary))
    }

    // MARK: - 底栏（来源 App 图标 + 名称 + 类型 + 时间）

    private var footer: some View {
        HStack(spacing: 5) {
            if let iconName = item.sourceAppIconFileName, let icon = store.image(forFileName: iconName) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: compact ? 11 : 13, height: compact ? 11 : 13)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            } else {
                Image(systemName: "app.dashed")
                    .font(.system(size: compact ? 9 : 11))
                    .foregroundColor(.secondary)
            }
            Text(item.sourceApp ?? "未知来源")
                .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: item.type.icon)
            Text(relativeTimeString(from: item.timestamp))
                .lineLimit(1)
        }
        .font(.system(size: compact ? 9 : 10))
        .foregroundColor(.secondary)
        .padding(.horizontal, compact ? 7 : 9)
        .padding(.vertical, compact ? 5 : 6)
        .background(Color.black.opacity(0.04))
    }

    // MARK: - 悬停角标操作

    @ViewBuilder
    private var cornerActions: some View {
        if hovering {
            HStack(spacing: 6) {
                Button {
                    store.togglePin(item)
                } label: {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .foregroundColor(item.isPinned ? .orange : .white)
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .help(item.isPinned ? "取消固定" : "固定")

                Button {
                    store.delete(item)
                } label: {
                    Image(systemName: "trash")
                        .foregroundColor(.white)
                        .font(.caption)
                }
                .buttonStyle(.plain)
                .help("删除")
            }
            .padding(6)
            .background(Capsule().fill(Color.black.opacity(0.5)))
            .padding(6)
        } else if item.isPinned {
            Image(systemName: "pin.fill")
                .font(.caption)
                .foregroundColor(.orange)
                .padding(6)
                .background(Capsule().fill(Color.black.opacity(0.3)))
                .padding(8)
        }
    }

    // MARK: - 交互

    private func activate() {
        if store.pasteOnClick {
            NotificationCenter.default.post(name: .pasteToFrontmostApp, object: item)
        } else {
            store.copyToPasteboard(item)
        }
    }

    @ViewBuilder
    private var contextMenu: some View {
        Button("粘贴到当前应用") { store.paste(item) }
        Button("复制") { store.copyToPasteboard(item) }
        Divider()
        Button(item.isPinned ? "取消固定" : "固定") { store.togglePin(item) }
        Menu("移动到分类") {
            Button("无分类") { store.setCategory(nil, for: item) }
            ForEach(store.categories, id: \.self) { c in
                Button(c) { store.setCategory(c, for: item) }
            }
        }
        Divider()
        Button("删除", role: .destructive) { store.delete(item) }
    }
}
