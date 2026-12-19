import Foundation

/// 全局配置：改 Bundle ID / App Group 时，这里和两个 .entitlements 文件要一起改。
enum AppConfig {
    static let appGroupID = "group.com.hao.widget"
    static let bundleID = "com.hao.widget"
}

struct City: Codable, Equatable, Identifiable {
    var name: String
    var latitude: Double
    var longitude: Double
    var id: String { name }

    static let presets: [City] = [
        City(name: "上海", latitude: 31.23, longitude: 121.47),
        City(name: "北京", latitude: 39.90, longitude: 116.40),
        City(name: "广州", latitude: 23.13, longitude: 113.26),
        City(name: "深圳", latitude: 22.55, longitude: 114.06),
        City(name: "杭州", latitude: 30.27, longitude: 120.15),
        City(name: "成都", latitude: 30.57, longitude: 104.07),
        City(name: "武汉", latitude: 30.59, longitude: 114.31),
        City(name: "西安", latitude: 34.34, longitude: 108.94),
        City(name: "南京", latitude: 32.06, longitude: 118.80),
        City(name: "重庆", latitude: 29.56, longitude: 106.55)
    ]
}

struct WeatherSnapshot: Codable {
    var temperature: Double
    var weatherCode: Int
    var high: Double
    var low: Double
    var fetchedAt: Date

    var conditionText: String {
        switch weatherCode {
        case 0: return "晴"
        case 1, 2: return "多云"
        case 3: return "阴"
        case 45, 48: return "雾"
        case 51, 53, 55, 56, 57: return "毛毛雨"
        case 61, 63, 65, 66, 67, 80, 81, 82: return "雨"
        case 71, 73, 75, 77, 85, 86: return "雪"
        case 95, 96, 99: return "雷阵雨"
        default: return "天气"
        }
    }

    var symbolName: String {
        switch weatherCode {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }
}

/// 主 App 与小组件共享的数据（经 App Group 的 UserDefaults 传递）。
enum SharedStore {
    static var defaults: UserDefaults {
        UserDefaults(suiteName: AppConfig.appGroupID) ?? .standard
    }

    private enum Key {
        static let city = "city"
        static let weather = "weatherCache"
        static let steps = "todaySteps"
        static let stepsDate = "todayStepsDate"
    }

    static var city: City {
        get {
            if let data = defaults.data(forKey: Key.city),
               let city = try? JSONDecoder().decode(City.self, from: data) {
                return city
            }
            return City.presets[0]
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.city)
            }
        }
    }

    static var cachedWeather: WeatherSnapshot? {
        get {
            guard let data = defaults.data(forKey: Key.weather) else { return nil }
            return try? JSONDecoder().decode(WeatherSnapshot.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Key.weather)
            }
        }
    }

    /// 今日步数（主 App 授权健康后写入；没授权时为 nil，小组件显示占位）。
    static var todaySteps: Int? {
        get {
            guard let date = defaults.object(forKey: Key.stepsDate) as? Date,
                  Calendar.current.isDateInToday(date) else { return nil }
            return defaults.object(forKey: Key.steps) as? Int
        }
        set {
            if let newValue {
                defaults.set(newValue, forKey: Key.steps)
                defaults.set(Date(), forKey: Key.stepsDate)
            }
        }
    }
}

enum DailyQuote {
    static let all: [String] = [
        "派派说：今天也要慢慢来，稳稳地赢。",
        "山高路远，步履不停。",
        "把日子过成自己喜欢的样子。",
        "心有山海，静而无边。",
        "今日宜：好好吃饭，好好睡觉。",
        "星光不负赶路人。",
        "生活明朗，万物可爱。",
        "派派在窗边等你回家。",
        "不慌不忙，来日方长。",
        "愿你眼里有光，心中有爱。",
        "小步快跑，也是一种浪漫。",
        "今天的风，适合想念，也适合出发。",
        "把烦恼留在昨天，把期待交给明天。",
        "圆周率无穷无尽，好运也是。"
    ]

    static func today(_ date: Date = Date()) -> String {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return all[day % all.count]
    }
}
