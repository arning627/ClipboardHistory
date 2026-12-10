import AppKit
import SwiftUI

struct PreferencesView: View {
    @ObservedObject private var store = ClipboardStore.shared

    @State private var launchAtLogin = LaunchAtLoginManager.isEnabled()
    @State private var newCategory = ""
    @State private var accessibilityGranted = false

    var body: some View {
        TabView {
            generalTab
                .tabItem { Label("通用", systemImage: "gearshape") }
            categoriesTab
                .tabItem { Label("分类", systemImage: "folder") }
            aboutTab
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .frame(width: 480, height: 380)
    }

    // MARK: - 通用

    private var generalTab: some View {
        Form {
            Section("历史记录") {
                Stepper(value: $store.maxCount, in: 50...5000, step: 50) {
                    HStack {
                        Text("最大记录数")
                        Spacer()
                        Text("\(store.maxCount)")
                            .foregroundColor(.secondary)
                    }
                }
                Toggle("自动清理过期记录", isOn: $store.autoCleanupEnabled)
                Stepper(value: $store.retentionDays, in: 1...365, step: 1) {
                    HStack {
                        Text("保留天数")
                        Spacer()
                        Text("\(store.retentionDays) 天")
                            .foregroundColor(.secondary)
                    }
                }
                .disabled(!store.autoCleanupEnabled)
            }

            Section("行为") {
                Toggle("点击条目后自动粘贴到当前应用", isOn: $store.pasteOnClick)
                Toggle("在菜单栏中显示图标", isOn: $store.showMenuBarIcon)
                Toggle("开机自动启动", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { newValue in
                        LaunchAtLoginManager.setEnabled(newValue)
                    }
            }

            Section("快捷键") {
                LabeledContent("打开 / 关闭历史窗口") {
                    Text("⌘ ⇧ V")
                        .foregroundColor(.secondary)
                }
            }

            Section("辅助功能权限") {
                HStack {
                    Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(accessibilityGranted ? .green : .orange)
                    Text(accessibilityGranted ? "已授权，可自动粘贴" : "未授权，自动粘贴不可用")
                    Spacer()
                    Button("打开系统设置") {
                        openAccessibilitySettings()
                    }
                }
                Text("自动粘贴需要「辅助功能」权限；未授权时点击条目仅复制到剪贴板，可手动 ⌘V。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(8)
        .onAppear {
            accessibilityGranted = PasteManager.hasAccessibilityPermission()
        }
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 分类

    private var categoriesTab: some View {
        Form {
            Section("分类列表") {
                if store.categories.isEmpty {
                    Text("暂无分类")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(store.categories, id: \.self) { cat in
                        HStack {
                            Image(systemName: "folder")
                                .foregroundColor(.secondary)
                            Text(cat)
                            Spacer()
                            Button {
                                store.removeCategory(cat)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundColor(.red)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }

            Section("新建分类") {
                HStack {
                    TextField("分类名称", text: $newCategory)
                    Button("添加") {
                        store.addCategory(newCategory)
                        newCategory = ""
                    }
                    .disabled(newCategory.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .formStyle(.grouped)
        .padding(8)
    }

    // MARK: - 关于

    private var aboutTab: some View {
        VStack(spacing: 12) {
            Image(systemName: "doc.on.clipboard")
                .font(.system(size: 52))
                .foregroundColor(.accentColor)
            Text("剪贴板历史")
                .font(.title2)
                .bold()
            Text("版本 1.0.0")
                .foregroundColor(.secondary)
            Text("轻量高效的 macOS 剪贴板历史工具")
                .foregroundColor(.secondary)
            Text("全局快捷键：⌘ ⇧ V")
                .foregroundColor(.secondary)
                .font(.caption)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
