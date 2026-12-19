import SwiftUI
import WidgetKit

struct ShortcutItem: Identifiable {
    let id = UUID()
    let title: String
    let symbol: String
    let url: URL
}

/// 快捷入口占位：想换应用就改这里的 URL Scheme 后重新构建。
let shortcuts: [ShortcutItem] = [
    ShortcutItem(title: "微信", symbol: "message.fill", url: URL(string: "weixin://")!),
    ShortcutItem(title: "支付宝", symbol: "yensign.circle.fill", url: URL(string: "alipay://")!),
    ShortcutItem(title: "电话", symbol: "phone.fill", url: URL(string: "tel://")!),
    ShortcutItem(title: "快捷指令", symbol: "bolt.fill", url: URL(string: "shortcuts://")!)
]

struct HaoWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    let entry: HaoEntry

    /// 是否在用图片背景（照片/名画且取图成功）；取图失败回退渐变。
    private var hasImageBackground: Bool { entry.backgroundImage != nil }

    private var primaryColor: Color { hasImageBackground ? .white : .primary }
    private var secondaryColor: Color {
        hasImageBackground ? Color.white.opacity(0.85) : .secondary
    }

    var body: some View {
        content
            .foregroundStyle(primaryColor)
            .shadow(color: hasImageBackground ? Color.black.opacity(0.45) : .clear,
                    radius: hasImageBackground ? 3 : 0, x: 0, y: 1)
            .containerBackground(for: .widget) {
                background
            }
    }

    @ViewBuilder
    private var background: some View {
        if let image = entry.backgroundImage {
            // 照片/名画背景 + 半透明深色遮罩，保证文字可读。
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .overlay {
                    LinearGradient(
                        colors: [Color.black.opacity(0.25), Color.black.opacity(0.55)],
                        startPoint: .top, endPoint: .bottom)
                }
        } else {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.10, green: 0.12, blue: 0.22), Color(red: 0.16, green: 0.10, blue: 0.20)]
                    : [Color(red: 0.85, green: 0.92, blue: 1.00), Color(red: 1.00, green: 0.93, blue: 0.85)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemLarge:
            largeView
        default:
            mediumView
        }
    }

    /// 名画模式下的画名+作者小字。
    @ViewBuilder
    private var paintingCaption: some View {
        if entry.backgroundMode == .painting, hasImageBackground {
            Text("《\(entry.painting.title)》· \(entry.painting.artist)")
                .font(.caption2)
                .foregroundStyle(secondaryColor)
                .lineLimit(1)
        }
    }

    /// 每日提醒行（开启且有文字时显示）。
    @ViewBuilder
    private var reminderLine: some View {
        if let reminder = entry.reminder {
            HStack(spacing: 4) {
                Image(systemName: "bell.fill")
                    .foregroundStyle(.yellow)
                Text(reminder)
                    .lineLimit(1)
            }
            .font(.caption.bold())
        }
    }

    // MARK: - 小尺寸：日期 + 天气 + 步数（+提醒/画名）
    private var smallView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(dateText)
                    .font(.caption.bold())
                Spacer()
                Image(systemName: "pawprint.fill")
                    .foregroundStyle(.orange)
            }
            Text(weekdayText)
                .font(.caption)
                .foregroundStyle(secondaryColor)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: entry.weather?.symbolName ?? "cloud.fill")
                    .foregroundStyle(.orange)
                Text(temperatureText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
            }
            Text("\(entry.city.name) · \(entry.weather?.conditionText ?? "天气加载中")")
                .font(.caption)
                .foregroundStyle(secondaryColor)
            if entry.reminder != nil {
                reminderLine
            } else {
                Text(stepsText)
                    .font(.caption2)
                    .foregroundStyle(secondaryColor)
            }
            paintingCaption
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - 中尺寸：天气 + 每日语录 + 快捷入口
    private var mediumView: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text("\(dateText) \(weekdayText)")
                    .font(.caption.bold())
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: entry.weather?.symbolName ?? "cloud.fill")
                        .foregroundStyle(.orange)
                    Text(temperatureText)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                }
                Text("\(entry.city.name) · \(entry.weather?.conditionText ?? "天气加载中") · \(rangeText)")
                    .font(.caption)
                    .foregroundStyle(secondaryColor)
                Text(stepsText)
                    .font(.caption2)
                    .foregroundStyle(secondaryColor)
                paintingCaption
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: "pawprint.fill")
                        .foregroundStyle(.orange)
                    Text("每日语录")
                        .font(.caption.bold())
                }
                Text(entry.quote)
                    .font(.footnote)
                    .lineLimit(3)
                reminderLine
                Spacer()
                shortcutRow(Array(shortcuts.prefix(3)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - 大尺寸：全部信息 + 快捷入口宫格
    private var largeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dateText)
                        .font(.headline)
                    Text(weekdayText)
                        .font(.caption)
                        .foregroundStyle(secondaryColor)
                }
                Spacer()
                Image(systemName: "pawprint.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
            }

            HStack(spacing: 12) {
                Image(systemName: entry.weather?.symbolName ?? "cloud.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(temperatureText)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                    Text("\(entry.city.name) · \(entry.weather?.conditionText ?? "天气加载中") · \(rangeText)")
                        .font(.caption)
                        .foregroundStyle(secondaryColor)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Image(systemName: "figure.walk")
                        .foregroundStyle(.green)
                    Text(entry.steps.map { "\($0)" } ?? "--")
                        .font(.title3.bold())
                    Text("今日步数")
                        .font(.caption2)
                        .foregroundStyle(secondaryColor)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("每日语录")
                    .font(.caption.bold())
                    .foregroundStyle(secondaryColor)
                Text(entry.quote)
                    .font(.subheadline)
                    .lineLimit(2)
                reminderLine
            }

            Spacer()
            HStack {
                paintingCaption
                Spacer()
            }
            shortcutRow(shortcuts)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func shortcutRow(_ items: [ShortcutItem]) -> some View {
        HStack(spacing: 10) {
            ForEach(items) { item in
                Link(destination: item.url) {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol)
                            .font(.body)
                        Text(item.title)
                            .font(.caption2)
                    }
                    .foregroundStyle(primaryColor)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    // MARK: - 文案
    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: entry.date)
    }

    private var weekdayText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: entry.date)
    }

    private var temperatureText: String {
        guard let weather = entry.weather else { return "--°" }
        return "\(Int(weather.temperature.rounded()))°"
    }

    private var rangeText: String {
        guard let weather = entry.weather else { return "" }
        return "\(Int(weather.low.rounded()))° ~ \(Int(weather.high.rounded()))°"
    }

    private var stepsText: String {
        if let steps = entry.steps {
            return "今日步数 \(steps)"
        }
        return "打开 App 授权健康后显示步数"
    }
}
