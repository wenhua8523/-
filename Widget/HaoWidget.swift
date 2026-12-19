import WidgetKit
import SwiftUI
import UIKit

struct HaoEntry: TimelineEntry {
    let date: Date
    let city: City
    let weather: WeatherSnapshot?
    let steps: Int?
    let quote: String
    let reminder: String?
    let backgroundMode: BackgroundMode
    let painting: Painting
    let backgroundImage: UIImage?
}

struct HaoProvider: TimelineProvider {
    /// 按某个时刻组装一条 entry：语录与名画都按该时刻的日期确定，
    /// 所以跨午夜的 entry 会自动换语录、换画。
    private func makeEntry(date: Date, weather: WeatherSnapshot?,
                           imageCache: inout [String: UIImage?]) -> HaoEntry {
        let mode = SharedStore.backgroundMode
        let painting = SharedStore.currentPainting(for: date)
        let cacheKey = mode == .painting ? "painting-\(painting.slug)" : mode.rawValue
        let image: UIImage?
        if let cached = imageCache[cacheKey] {
            image = cached
        } else {
            image = BackgroundImageLoader.image(mode: mode, painting: painting)
            imageCache[cacheKey] = image
        }
        return HaoEntry(
            date: date,
            city: SharedStore.city,
            weather: weather,
            steps: SharedStore.todaySteps,
            quote: SharedStore.quoteForToday(date),
            reminder: SharedStore.activeReminder,
            backgroundMode: mode,
            painting: painting,
            backgroundImage: image
        )
    }

    func placeholder(in context: Context) -> HaoEntry {
        var cache: [String: UIImage?] = [:]
        return makeEntry(date: Date(), weather: SharedStore.cachedWeather, imageCache: &cache)
    }

    func getSnapshot(in context: Context, completion: @escaping (HaoEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HaoEntry>) -> Void) {
        Task {
            let city = SharedStore.city
            let weather = await WeatherService.fetch(city: city)
            // 未来 12 小时每小时一条 entry：保证午夜一过就自动换画/换语录，
            // 不必等系统下一次刷新；之后再请求新 timeline 更新天气。
            var cache: [String: UIImage?] = [:]
            let now = Date()
            var entries: [HaoEntry] = []
            for hourOffset in 0...12 {
                let date = Calendar.current.date(byAdding: .hour, value: hourOffset, to: now) ?? now
                entries.append(makeEntry(date: date, weather: weather, imageCache: &cache))
            }
            let next = Calendar.current.date(byAdding: .hour, value: 13, to: now)
                ?? now.addingTimeInterval(13 * 3600)
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }
}

struct HaoWidget: Widget {
    let kind: String = "HaoWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HaoProvider()) { entry in
            HaoWidgetView(entry: entry)
        }
        .configurationDisplayName("浩的小组件")
        .description("日期、天气、步数、每日语录、提醒、名画背景与快捷入口。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct HaoWidgetBundle: WidgetBundle {
    var body: some Widget {
        HaoWidget()
    }
}
