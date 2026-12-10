import Foundation

/// 将时间格式化为相对时间描述：
/// 刚刚 / N 分钟前 / N 小时前 / 昨天 / 前天 / 具体日期
func relativeTimeString(from date: Date) -> String {
    let now = Date()
    let seconds = now.timeIntervalSince(date)

    if seconds < 60 { return "刚刚" }

    let minutes = Int(seconds / 60)
    if minutes < 60 { return "\(minutes) 分钟前" }

    let hours = Int(seconds / 3600)
    if hours < 24 { return "\(hours) 小时前" }

    // 按自然日判断昨天 / 前天
    let calendar = Calendar.current
    if calendar.isDateInYesterday(date) { return "昨天" }
    if let dayBeforeYesterday = calendar.date(byAdding: .day, value: -2, to: now),
       calendar.isDate(date, inSameDayAs: dayBeforeYesterday) {
        return "前天"
    }

    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter.string(from: date)
}
