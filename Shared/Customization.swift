import Foundation
import UIKit
import ImageIO

/// 一年中的第几天换算成的稳定序号：同一天不变，午夜后自动 +1。
/// 语录与「每日一画」都用它做确定性轮换，不依赖随机数。
enum DayIndex {
    static func value(for date: Date = Date()) -> Int {
        let start = Calendar.current.startOfDay(for: date)
        return Int(start.timeIntervalSince1970 / 86_400)
    }
}

// MARK: - 背景模式

enum BackgroundMode: String, Codable, CaseIterable, Identifiable {
    case gradient   // 默认渐变
    case photo      // 我的照片
    case painting   // 名画

    var id: String { rawValue }

    var label: String {
        switch self {
        case .gradient: return "默认渐变"
        case .photo: return "我的照片"
        case .painting: return "名画"
        }
    }
}

// MARK: - 语录模式

enum QuoteMode: String, Codable, CaseIterable, Identifiable {
    case builtin    // 只用内置每日一句
    case custom     // 只用我的语录
    case mixed      // 我的语录 + 内置混排轮换

    var id: String { rawValue }

    var label: String {
        switch self {
        case .builtin: return "内置每日一句"
        case .custom: return "只用我的语录"
        case .mixed: return "我的语录与内置混排"
        }
    }
}

// MARK: - 名画库（公有领域，来源 Wikimedia Commons，见 README）

struct Painting: Identifiable, Equatable {
    let slug: String    // 对应 Shared/Paintings/<slug>.jpg
    let title: String
    let artist: String
    var id: String { slug }

    static let all: [Painting] = [
        Painting(slug: "starry-night", title: "星空", artist: "梵高"),
        Painting(slug: "mona-lisa", title: "蒙娜丽莎", artist: "达芬奇"),
        Painting(slug: "water-lilies", title: "睡莲", artist: "莫奈"),
        Painting(slug: "great-wave", title: "神奈川冲浪里", artist: "葛饰北斋"),
        Painting(slug: "pearl-earring", title: "戴珍珠耳环的少女", artist: "维米尔"),
        Painting(slug: "night-watch", title: "夜巡", artist: "伦勃朗"),
        Painting(slug: "fighting-temeraire", title: "被拖去解体的战舰无畏号", artist: "透纳"),
        Painting(slug: "sunflowers", title: "向日葵", artist: "梵高"),
        Painting(slug: "impression-sunrise", title: "印象·日出", artist: "莫奈"),
        Painting(slug: "the-kiss", title: "吻", artist: "克里姆特"),
        Painting(slug: "the-scream", title: "呐喊", artist: "蒙克"),
        Painting(slug: "milkmaid", title: "倒牛奶的女仆", artist: "维米尔"),
        Painting(slug: "birth-of-venus", title: "维纳斯的诞生", artist: "波提切利"),
        Painting(slug: "creation-of-adam", title: "创造亚当", artist: "米开朗基罗"),
        Painting(slug: "school-of-athens", title: "雅典学院", artist: "拉斐尔"),
        Painting(slug: "liberty-leading", title: "自由引导人民", artist: "德拉克洛瓦"),
        Painting(slug: "grande-jatte", title: "大碗岛的星期天下午", artist: "修拉"),
        Painting(slug: "moulin-galette", title: "煎饼磨坊的舞会", artist: "雷诺阿"),
        Painting(slug: "wanderer-fog", title: "雾海之上的漫游者", artist: "弗里德里希"),
        Painting(slug: "gleaners", title: "拾穗者", artist: "米勒"),
        Painting(slug: "rain-steam-speed", title: "雨、蒸汽和速度", artist: "透纳"),
        Painting(slug: "mont-sainte-victoire", title: "圣维克多山", artist: "塞尚"),
        Painting(slug: "third-of-may", title: "1808年5月3日", artist: "戈雅"),
        Painting(slug: "plum-estate", title: "龟户梅屋铺", artist: "歌川广重")
    ]

    /// 每日一画：按日期确定性选取，午夜后自动换下一幅。
    static func daily(for date: Date = Date()) -> Painting {
        let index = ((DayIndex.value(for: date) % all.count) + all.count) % all.count
        return all[index]
    }

    static func bySlug(_ slug: String) -> Painting {
        all.first { $0.slug == slug } ?? all[0]
    }
}

// MARK: - 自定义设置（App Group UserDefaults）

extension SharedStore {
    private enum CustomKey {
        static let backgroundMode = "backgroundMode"
        static let paintingDaily = "paintingDaily"
        static let paintingSlug = "paintingSlug"
        static let quoteMode = "quoteMode"
        static let customQuotes = "customQuotes"
        static let reminderEnabled = "reminderEnabled"
        static let reminderText = "reminderText"
    }

    /// 背景模式，默认名画（每日自动轮换）。
    static var backgroundMode: BackgroundMode {
        get {
            guard let raw = defaults.string(forKey: CustomKey.backgroundMode),
                  let mode = BackgroundMode(rawValue: raw) else { return .painting }
            return mode
        }
        set { defaults.set(newValue.rawValue, forKey: CustomKey.backgroundMode) }
    }

    /// 名画是否每日自动轮换，默认开。
    static var paintingDaily: Bool {
        get {
            if defaults.object(forKey: CustomKey.paintingDaily) == nil { return true }
            return defaults.bool(forKey: CustomKey.paintingDaily)
        }
        set { defaults.set(newValue, forKey: CustomKey.paintingDaily) }
    }

    /// 手动选定的单幅名画 slug。
    static var paintingSlug: String {
        get { defaults.string(forKey: CustomKey.paintingSlug) ?? Painting.all[0].slug }
        set { defaults.set(newValue, forKey: CustomKey.paintingSlug) }
    }

    /// 当前应显示的名画（每日轮换或手动单幅）。
    static func currentPainting(for date: Date = Date()) -> Painting {
        paintingDaily ? Painting.daily(for: date) : Painting.bySlug(paintingSlug)
    }

    static var quoteMode: QuoteMode {
        get {
            guard let raw = defaults.string(forKey: CustomKey.quoteMode),
                  let mode = QuoteMode(rawValue: raw) else { return .mixed }
            return mode
        }
        set { defaults.set(newValue.rawValue, forKey: CustomKey.quoteMode) }
    }

    static var customQuotes: [String] {
        get {
            guard let data = defaults.data(forKey: CustomKey.customQuotes),
                  let quotes = try? JSONDecoder().decode([String].self, from: data) else { return [] }
            return quotes
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: CustomKey.customQuotes)
            }
        }
    }

    /// 按模式与日期选出今天的语录；自定义为空时回退内置。
    static func quoteForToday(_ date: Date = Date()) -> String {
        let custom = customQuotes.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let pool: [String]
        switch quoteMode {
        case .builtin:
            pool = DailyQuote.all
        case .custom:
            pool = custom.isEmpty ? DailyQuote.all : custom
        case .mixed:
            pool = custom + DailyQuote.all
        }
        let index = ((DayIndex.value(for: date) % pool.count) + pool.count) % pool.count
        return pool[index]
    }

    static var reminderEnabled: Bool {
        get { defaults.bool(forKey: CustomKey.reminderEnabled) }
        set { defaults.set(newValue, forKey: CustomKey.reminderEnabled) }
    }

    static var reminderText: String {
        get { defaults.string(forKey: CustomKey.reminderText) ?? "" }
        set { defaults.set(newValue, forKey: CustomKey.reminderText) }
    }

    /// 小组件要显示的提醒（未开启或为空时为 nil）。
    static var activeReminder: String? {
        let text = reminderText.trimmingCharacters(in: .whitespacesAndNewlines)
        return (reminderEnabled && !text.isEmpty) ? text : nil
    }
}

// MARK: - 背景图片存取（App Group 共享容器）

extension SharedStore {
    static var groupContainerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupID)
    }

    static var photoFileURL: URL? {
        groupContainerURL?.appendingPathComponent("background-photo.jpg")
    }

    static var hasPhoto: Bool {
        guard let url = photoFileURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    /// 保存已压缩的照片数据（主 App 选图后调用，数据应已压到长边 ≤800px）。
    @discardableResult
    static func savePhoto(data: Data) -> Bool {
        guard let url = photoFileURL else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    static func clearPhoto() {
        guard let url = photoFileURL else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// 背景图片加载：统一用 ImageIO 下采样到长边 ≤800px，避免小组件内存超限被系统杀掉。
enum BackgroundImageLoader {
    static let maxPixelSize = 800

    static func downsampledImage(from url: URL) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    /// 我的照片（App Group 共享容器）。
    static func photoImage() -> UIImage? {
        guard let url = SharedStore.photoFileURL else { return nil }
        return downsampledImage(from: url)
    }

    /// 内置名画（打包在 App / 扩展的 Bundle 里）。
    static func paintingImage(_ painting: Painting) -> UIImage? {
        guard let url = Bundle.main.url(forResource: painting.slug, withExtension: "jpg") else {
            return nil
        }
        return downsampledImage(from: url)
    }

    /// 按当前背景模式取图；渐变模式或取图失败返回 nil（回退渐变）。
    static func image(mode: BackgroundMode, painting: Painting) -> UIImage? {
        switch mode {
        case .gradient: return nil
        case .photo: return photoImage()
        case .painting: return paintingImage(painting)
        }
    }
}
