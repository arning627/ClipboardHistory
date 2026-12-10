import SwiftUI

/// 底部悬浮的横向卡片面板
struct ContentView: View {
    @ObservedObject private var store = ClipboardStore.shared

    @State private var newCategory = ""
    @State private var cardsVisible = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .onReceive(NotificationCenter.default.publisher(for: .historyPanelWillShow)) { _ in
            cardsVisible = true
            store.isSearching = false
            store.searchText = ""
            store.selectedCardID = store.filteredItems.first?.id // 默认选中最新一条
        }
        .onReceive(NotificationCenter.default.publisher(for: .historyPanelWillHide)) { _ in
            cardsVisible = false
            searchFocused = false
            store.isSearching = false
            store.searchText = ""
        }
        .onReceive(NotificationCenter.default.publisher(for: .searchFieldActivate)) { _ in
            DispatchQueue.main.async {
                searchFocused = true
            }
        }
        .alert("新建分类", isPresented: $store.showNewCategoryAlert) {
            TextField("分类名称", text: $newCategory)
            Button("添加") {
                store.addCategory(newCategory)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("输入分类名称")
        }
    }

    // MARK: - 顶部栏（居中：搜索 + 剪贴板/钉板/分类标签）

    private var toolbar: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            if store.isSearching {
                searchField
            } else {
                searchIcon
            }
            boardAndCategoryTabs
            Spacer(minLength: 0)
            settingsButton
            clearButton
            exitButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 8)
    }

    private var searchIcon: some View {
        Button {
            store.isSearching = true
            DispatchQueue.main.async { searchFocused = true }
        } label: {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
        }
        .buttonStyle(.borderless)
        .help("搜索")
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("搜索", text: $store.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($searchFocused)
            if !store.searchText.isEmpty {
                Button {
                    store.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor).opacity(0.7)))
        .frame(width: 180)
    }

    private var boardAndCategoryTabs: some View {
        HStack(spacing: 6) {
            tabChip(title: BoardType.clipboard.title,
                    icon: BoardType.clipboard.icon,
                    selected: store.board == .clipboard && store.selectedCategory == nil) {
                store.board = .clipboard
                store.selectedCategory = nil
            }
            tabChip(title: BoardType.pinboard.title,
                    icon: BoardType.pinboard.icon,
                    selected: store.board == .pinboard && store.selectedCategory == nil) {
                store.board = .pinboard
                store.selectedCategory = nil
            }
            ForEach(store.categories, id: \.self) { cat in
                CategoryChipView(category: cat)
            }
            Button {
                newCategory = ""
                store.showNewCategoryAlert = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white.opacity(0.06)))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
            .help("新建分类")
        }
    }

    private func tabChip(title: String, icon: String, selected: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 14))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(selected ? Color.accentColor : Color.white.opacity(0.06))
            .foregroundColor(selected ? .white : .primary)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var settingsButton: some View {
        Button {
            NotificationCenter.default.post(name: .openPreferencesWindow, object: nil)
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 14))
        }
        .buttonStyle(.borderless)
        .help("偏好设置")
    }

    private var clearButton: some View {
        Button {
            store.clearAll()
        } label: {
            Label("清空", systemImage: "trash")
                .font(.system(size: 14))
        }
        .buttonStyle(.borderless)
        .disabled(store.items.isEmpty)
    }

    private var exitButton: some View {
        Button {
            NSApp.terminate(nil)
        } label: {
            Image(systemName: "power")
                .font(.system(size: 14))
        }
        .buttonStyle(.borderless)
        .help("退出")
    }

    // MARK: - 卡片区

    @ViewBuilder
    private var content: some View {
        if store.filteredItems.isEmpty {
            emptyState
        } else {
            GeometryReader { geo in
                let compact = geo.size.height < 140
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: compact ? 10 : 12) {
                        ForEach(Array(store.filteredItems.enumerated()), id: \.element.id) { index, item in
                            HistoryCardView(item: item, compact: compact)
                                .opacity(cardsVisible ? 1 : 0)
                                .scaleEffect(cardsVisible ? 1 : 0.96)
                                .animation(cardAnimation(index), value: cardsVisible)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, compact ? 8 : 10)
                }
            }
        }
    }

    private func cardAnimation(_ index: Int) -> Animation {
        if cardsVisible {
            return .spring(response: 0.32, dampingFraction: 0.8)
                .delay(min(Double(index) * 0.02, 0.12))
        }
        return .easeIn(duration: 0.12)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 28))
                .foregroundColor(.secondary.opacity(0.6))
            Text(store.searchText.isEmpty ? "暂无剪贴板记录" : "没有匹配的记录")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 分类标签：点击筛选、悬停显示删除按钮、右键删除
struct CategoryChipView: View {
    @ObservedObject private var store = ClipboardStore.shared
    let category: String

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "folder")
            Text(category)
            if hovering {
                Button {
                    delete()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("删除分类")
            }
        }
        .font(.system(size: 14))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(store.selectedCategory == category ? Color.accentColor : Color.white.opacity(0.06))
        .foregroundColor(store.selectedCategory == category ? .white : .primary)
        .clipShape(Capsule())
        .contentShape(Capsule())
        .onHover { hovering = $0 }
        .onTapGesture {
            store.board = .clipboard
            store.selectedCategory = category
        }
        .contextMenu {
            Button("删除分类", role: .destructive) { delete() }
        }
    }

    private func delete() {
        if store.selectedCategory == category {
            store.selectedCategory = nil
        }
        store.removeCategory(category)
    }
}
