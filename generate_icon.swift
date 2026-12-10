import AppKit

// 生成默认应用图标：蓝色渐变圆角矩形 + 白色「P」，输出 icon.png
// 遵循 macOS 图标规范：图形占画布约 80%，四周留内边距，避免在启动台/程序坞显得过大
let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)
image.lockFocus()

let inset: CGFloat = 100
let iconRect = NSRect(x: inset, y: inset,
                      width: size.width - inset * 2,
                      height: size.height - inset * 2)
let cornerRadius: CGFloat = 185
let path = NSBezierPath(roundedRect: iconRect, xRadius: cornerRadius, yRadius: cornerRadius)

// 蓝色渐变背景
if let gradient = NSGradient(colors: [
    NSColor(calibratedRed: 0.35, green: 0.62, blue: 1.0, alpha: 1),
    NSColor(calibratedRed: 0.10, green: 0.35, blue: 0.92, alpha: 1)
]) {
    gradient.draw(in: path, angle: -90)
}

// 白色粗体「P」，居中于圆角矩形
let font = NSFont.systemFont(ofSize: 460, weight: .bold)
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: NSColor.white
]
let str = NSAttributedString(string: "P", attributes: attrs)
let strSize = str.size()
str.draw(at: NSPoint(x: iconRect.midX - strSize.width / 2,
                     y: iconRect.midY - strSize.height / 2))

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("无法生成图标")
}
try! png.write(to: URL(fileURLWithPath: "icon.png"))
print("已生成 icon.png")
