import Foundation

/// 剪贴板内容类型
enum ClipboardContentType: String, Codable, CaseIterable {
    case text
    case url
    case image
    case file

    var icon: String {
        switch self {
        case .text: return "text.alignleft"
        case .url: return "link"
        case .image: return "photo"
        case .file: return "doc"
        }
    }

    var displayName: String {
        switch self {
        case .text: return "文本"
        case .url: return "链接"
        case .image: return "图片"
        case .file: return "文件"
        }
    }
}

/// 一条剪贴板历史记录
struct ClipboardItem: Identifiable, Codable, Equatable {
    let id: UUID
    let type: ClipboardContentType

    /// 文本 / 链接的字符串内容
    var stringValue: String?
    /// 文件路径列表
    var fileURLs: [String]?
    /// 图片在磁盘上的文件名（位于 Images 目录下）
    var imageFileName: String?
    /// 用于去重的稳定键
    let dedupeKey: String

    var timestamp: Date
    var isPinned: Bool
    var category: String?
    /// 复制来源 App 名称
    var sourceApp: String?
    /// 来源 App 图标文件名（位于 Images 目录下）
    var sourceAppIconFileName: String?
    /// 图片 OCR 识别出的文字（用于搜索）
    var ocrText: String?

    init(type: ClipboardContentType,
         stringValue: String? = nil,
         fileURLs: [String]? = nil,
         imageFileName: String? = nil,
         dedupeKey: String,
         timestamp: Date = Date(),
         isPinned: Bool = false,
         category: String? = nil,
         sourceApp: String? = nil,
         sourceAppIconFileName: String? = nil,
         ocrText: String? = nil) {
        self.id = UUID()
        self.type = type
        self.stringValue = stringValue
        self.fileURLs = fileURLs
        self.imageFileName = imageFileName
        self.dedupeKey = dedupeKey
        self.timestamp = timestamp
        self.isPinned = isPinned
        self.category = category
        self.sourceApp = sourceApp
        self.sourceAppIconFileName = sourceAppIconFileName
        self.ocrText = ocrText
    }

    /// 列表预览文本
    var preview: String {
        switch type {
        case .text, .url:
            let s = stringValue ?? ""
            return s.replacingOccurrences(of: "\n", with: " ")
        case .image:
            return "图片"
        case .file:
            let urls = fileURLs ?? []
            if urls.count == 1 {
                return (urls[0] as NSString).lastPathComponent
            }
            return "\(urls.count) 个文件"
        }
    }

    /// 用于搜索的文本
    var searchText: String {
        switch type {
        case .text, .url:
            return stringValue ?? ""
        case .file:
            return (fileURLs ?? []).map { ($0 as NSString).lastPathComponent + " " + $0 }.joined(separator: " ")
        case .image:
            return [ocrText, category].compactMap { $0 }.joined(separator: " ")
        }
    }
}
