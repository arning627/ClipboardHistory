import AppKit
import Combine
import CryptoKit
import Foundation
import Vision

/// 面板视图：剪贴板 / 钉板
enum BoardType: String, CaseIterable, Identifiable {
    case clipboard, pinboard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clipboard: return "剪贴板"
        case .pinboard: return "钉板"
        }
    }

    var icon: String {
        switch self {
        case .clipboard: return "doc.on.clipboard"
        case .pinboard: return "pin"
        }
    }
}

/// 剪贴板历史核心存储：负责采集、去重、持久化与检索
final class ClipboardStore: ObservableObject {

    static let shared = ClipboardStore()

    // MARK: - 发布的状态

    @Published private(set) var items: [ClipboardItem] = []
    @Published var searchText: String = ""
    @Published var board: BoardType = .clipboard
    @Published var selectedCategory: String?
    @Published var categories: [String] = [] {
        didSet { UserDefaults.standard.set(categories, forKey: Keys.categories) }
    }

    @Published var maxCount: Int {
        didSet {
            UserDefaults.standard.set(maxCount, forKey: Keys.maxCount)
            enforceLimits()
        }
    }
    @Published var autoCleanupEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoCleanupEnabled, forKey: Keys.autoCleanup)
            enforceLimits()
        }
    }
    @Published var retentionDays: Int {
        didSet {
            UserDefaults.standard.set(retentionDays, forKey: Keys.retentionDays)
            enforceLimits()
        }
    }
    @Published var pasteOnClick: Bool {
        didSet { UserDefaults.standard.set(pasteOnClick, forKey: Keys.pasteOnClick) }
    }
    @Published var showMenuBarIcon: Bool {
        didSet { UserDefaults.standard.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon) }
    }
    /// 搜索是否激活（面板中搜索框的显隐状态，运行时用，不持久化）
    @Published var isSearching = false
    /// 新建分类弹窗是否显示（运行时状态）
    @Published var showNewCategoryAlert = false
    /// 当前选中的卡片 ID（键盘导航用）
    @Published var selectedCardID: UUID?

    // MARK: - 私有状态

    private enum Keys {
        static let maxCount = "maxCount"
        static let autoCleanup = "autoCleanup"
        static let retentionDays = "retentionDays"
        static let pasteOnClick = "pasteOnClick"
        static let showMenuBarIcon = "showMenuBarIcon"
        static let categories = "categories"
    }

    private var lastChangeCount: Int
    private var pendingSkip = false
    private var timer: Timer?
    private let imageCache = NSCache<NSString, NSImage>()
    private var sourceIconCache: [String: String] = [:]

    // MARK: - 初始化

    private init() {
        let d = UserDefaults.standard
        maxCount = d.object(forKey: Keys.maxCount) == nil ? 500 : d.integer(forKey: Keys.maxCount)
        autoCleanupEnabled = d.object(forKey: Keys.autoCleanup) == nil ? true : d.bool(forKey: Keys.autoCleanup)
        retentionDays = d.object(forKey: Keys.retentionDays) == nil ? 30 : d.integer(forKey: Keys.retentionDays)
        pasteOnClick = d.object(forKey: Keys.pasteOnClick) == nil ? true : d.bool(forKey: Keys.pasteOnClick)
        showMenuBarIcon = d.object(forKey: Keys.showMenuBarIcon) == nil ? true : d.bool(forKey: Keys.showMenuBarIcon)
        categories = d.stringArray(forKey: Keys.categories) ?? []
        lastChangeCount = NSPasteboard.general.changeCount

        load()
        startMonitoring()
        enforceLimits()
    }

    // MARK: - 路径

    private var baseDirectory: URL {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("ClipboardHistory", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var dataFileURL: URL {
        baseDirectory.appendingPathComponent("history.json")
    }

    private var imagesDirectory: URL {
        let dir = baseDirectory.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: - 筛选后的列表

    var filteredItems: [ClipboardItem] {
        var result = items
        switch board {
        case .clipboard: break
        case .pinboard: result = result.filter { $0.isPinned }
        }
        if let cat = selectedCategory {
            result = result.filter { $0.category == cat }
        }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            result = result.filter {
                $0.searchText.localizedCaseInsensitiveContains(q)
                || ($0.category ?? "").localizedCaseInsensitiveContains(q)
            }
        }
        return result.sorted { $0.timestamp > $1.timestamp }
    }

    /// 当前选中的卡片（键盘导航用）
    var selectedCard: ClipboardItem? {
        guard let id = selectedCardID else { return nil }
        return filteredItems.first(where: { $0.id == id })
    }

    /// 键盘左右方向键：在过滤后的卡片间移动选中
    func moveSelection(_ delta: Int) {
        let list = filteredItems
        guard !list.isEmpty else {
            selectedCardID = nil
            return
        }
        if let currentID = selectedCardID,
           let idx = list.firstIndex(where: { $0.id == currentID }) {
            let newIdx = max(0, min(list.count - 1, idx + delta))
            selectedCardID = list[newIdx].id
        } else {
            selectedCardID = delta >= 0 ? list.first?.id : list.last?.id
        }
    }

    /// 删除选中卡片，并把选中移到下一个
    func deleteSelected() {
        guard let card = selectedCard else { return }
        let list = filteredItems
        guard let idx = list.firstIndex(where: { $0.id == card.id }) else { return }
        delete(card)
        let remaining = filteredItems
        if remaining.isEmpty {
            selectedCardID = nil
        } else {
            selectedCardID = remaining[min(idx, remaining.count - 1)].id
        }
    }

    /// 菜单栏用：仅按搜索词过滤，返回最近若干条
    func recentItems(limit: Int) -> [ClipboardItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = q.isEmpty ? items : items.filter { $0.searchText.localizedCaseInsensitiveContains(q) }
        return Array(list.prefix(limit))
    }

    // MARK: - 采集

    private func startMonitoring() {
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func poll() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount
        if pendingSkip {
            pendingSkip = false
            return
        }
        if let item = makeItem(from: pb) {
            var item = item
            let app = NSWorkspace.shared.frontmostApplication
            item.sourceApp = app?.localizedName
            item.sourceAppIconFileName = sourceIconFileName(for: app)
            let isNew = !items.contains(where: { $0.dedupeKey == item.dedupeKey })
            add(item)
            if item.type == .image && isNew {
                recognizeTextAsync(for: item)
            }
        }
    }

    private func makeItem(from pb: NSPasteboard) -> ClipboardItem? {
        // 1. 文件
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let objects = pb.readObjects(forClasses: [NSURL.self], options: options) {
            let urls = objects.compactMap { $0 as? URL }
            if !urls.isEmpty {
                let paths = urls.map { $0.path }
                let key = "file:" + paths.sorted().joined(separator: "|")
                return ClipboardItem(type: .file, fileURLs: paths, dedupeKey: key)
            }
        }

        // 2. 图片
        if let data = pb.data(forType: .png) ?? pb.data(forType: .tiff),
           let image = NSImage(data: data),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            let name = saveImage(png)
            let digest = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
            return ClipboardItem(type: .image, imageFileName: name, dedupeKey: "image:" + digest)
        }

        // 3. 文本
        if let str = pb.string(forType: .string) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let isURL = trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") || trimmed.hasPrefix("www.")
            return ClipboardItem(type: isURL ? .url : .text, stringValue: str, dedupeKey: "text:" + str)
        }

        return nil
    }

    // MARK: - 增删改

    func add(_ item: ClipboardItem) {
        if let idx = items.firstIndex(where: { $0.dedupeKey == item.dedupeKey }) {
            var existing = items.remove(at: idx)
            existing.timestamp = Date()
            items.insert(existing, at: 0)
        } else {
            items.insert(item, at: 0)
        }
        enforceLimits()
    }

    func delete(_ item: ClipboardItem) {
        items.removeAll { $0.id == item.id }
        if let name = item.imageFileName {
            try? FileManager.default.removeItem(at: imagesDirectory.appendingPathComponent(name))
            imageCache.removeObject(forKey: name as NSString)
        }
        save()
    }

    func clearAll() {
        // 固定条目不受「清空全部」影响
        items.removeAll { !$0.isPinned }
        save()
    }

    func togglePin(_ item: ClipboardItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].isPinned.toggle()
        save()
    }

    func setCategory(_ category: String?, for item: ClipboardItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[idx].category = category
        save()
    }

    func addCategory(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, !categories.contains(n) else { return }
        categories.append(n)
    }

    func removeCategory(_ name: String) {
        categories.removeAll { $0 == name }
        for i in items.indices where items[i].category == name {
            items[i].category = nil
        }
        save()
    }

    /// 复制 / 粘贴到剪贴板
    func copyToPasteboard(_ item: ClipboardItem) {
        PasteManager.write(item, store: self)
        bump(item)
    }

    func paste(_ item: ClipboardItem) {
        PasteManager.paste(item, store: self)
        bump(item)
    }

    /// 供 PasteManager 标记本次剪贴板写入为内部写入，避免被重新采集
    func markInternalWrite() {
        pendingSkip = true
    }

    private func bump(_ item: ClipboardItem) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        var it = items.remove(at: idx)
        it.timestamp = Date()
        items.insert(it, at: 0)
        save()
    }

    // MARK: - 图片

    func image(for item: ClipboardItem) -> NSImage? {
        image(forFileName: item.imageFileName)
    }

    func image(forFileName name: String?) -> NSImage? {
        guard let name else { return nil }
        if let cached = imageCache.object(forKey: name as NSString) {
            return cached
        }
        let url = imagesDirectory.appendingPathComponent(name)
        if let img = NSImage(contentsOf: url) {
            imageCache.setObject(img, forKey: name as NSString)
            return img
        }
        return nil
    }

    /// 获取（并按 App 去重缓存）来源 App 图标文件，返回文件名
    private func sourceIconFileName(for app: NSRunningApplication?) -> String? {
        guard let app, let icon = app.icon else { return nil }
        let key = app.bundleIdentifier ?? app.localizedName ?? "unknown"
        if let cached = sourceIconCache[key] { return cached }

        let size = NSSize(width: 24, height: 24)
        let resized = NSImage(size: size)
        resized.lockFocus()
        icon.draw(in: NSRect(origin: .zero, size: size),
                  from: NSRect(origin: .zero, size: icon.size),
                  operation: .copy, fraction: 1.0)
        resized.unlockFocus()

        guard let tiff = resized.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            return nil
        }
        let name = saveImage(png)
        sourceIconCache[key] = name
        return name
    }

    private func saveImage(_ data: Data) -> String {
        let name = UUID().uuidString + ".png"
        try? data.write(to: imagesDirectory.appendingPathComponent(name))
        return name
    }

    // MARK: - 图片 OCR

    private func recognizeTextAsync(for item: ClipboardItem) {
        guard let name = item.imageFileName else { return }
        let url = imagesDirectory.appendingPathComponent(name)
        DispatchQueue.global(qos: .utility).async {
            guard let image = NSImage(contentsOf: url),
                  let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return
            }
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "en-US"]
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
                let texts = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                let ocr = texts.joined(separator: " ")
                guard !ocr.isEmpty else { return }
                DispatchQueue.main.async { [weak self] in
                    self?.setOCRText(ocr, for: item.id)
                }
            } catch {
                // OCR 失败时静默忽略
            }
        }
    }

    private func setOCRText(_ text: String, for id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].ocrText = text
        save()
    }

    // MARK: - 清理规则

    private func enforceLimits() {
        var changed = false
        let before = items.count

        if autoCleanupEnabled && retentionDays > 0 {
            let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 86400)
            let kept = items.filter { $0.isPinned || $0.timestamp >= cutoff }
            if kept.count != items.count {
                items = kept
                changed = true
            }
        }

        if items.count > maxCount {
            let pinned = items.filter { $0.isPinned }
            let nonPinned = items.filter { !$0.isPinned }.sorted { $0.timestamp > $1.timestamp }
            let allowedNonPinned = max(0, maxCount - pinned.count)
            let kept = Array(nonPinned.prefix(allowedNonPinned)) + pinned
            items = kept.sorted { $0.timestamp > $1.timestamp }
            changed = true
        }

        if changed || before != items.count {
            save()
        }
    }

    // MARK: - 持久化

    private func load() {
        guard let data = try? Data(contentsOf: dataFileURL),
              let decoded = try? JSONDecoder().decode([ClipboardItem].self, from: data) else {
            return
        }
        items = decoded
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: dataFileURL, options: .atomic)
        } catch {
            // 持久化失败时静默忽略，避免影响正常使用
        }
        pruneOrphanImages()
    }

    private func pruneOrphanImages() {
        var names = Set(items.compactMap { $0.imageFileName })
        for n in items.compactMap({ $0.sourceAppIconFileName }) { names.insert(n) }
        let files = (try? FileManager.default.contentsOfDirectory(atPath: imagesDirectory.path)) ?? []
        for f in files where !names.contains(f) {
            try? FileManager.default.removeItem(at: imagesDirectory.appendingPathComponent(f))
        }
    }
}
