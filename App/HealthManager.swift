import Foundation
import HealthKit
import WidgetKit

/// 步数读取（可选功能）：主 App 授权后把今日步数写入 App Group，小组件只读共享数据。
@MainActor
final class HealthManager: ObservableObject {
    @Published var steps: Int? = SharedStore.todaySteps
    @Published var statusText: String = "未授权时小组件步数显示占位，不影响其他功能。"

    private let store = HKHealthStore()

    func requestAndRefresh() {
        guard HKHealthStore.isHealthDataAvailable(),
              let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            statusText = "这台设备不支持健康数据。"
            return
        }
        store.requestAuthorization(toShare: [], read: [stepType]) { [weak self] success, _ in
            guard let self else { return }
            Task { @MainActor in
                if success {
                    self.refreshSteps()
                } else {
                    self.statusText = "健康授权未通过，可在系统设置里重新开启。"
                }
            }
        }
    }

    func refreshSteps() {
        guard let stepType = HKObjectType.quantityType(forIdentifier: .stepCount) else { return }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: stepType,
                                      quantitySamplePredicate: predicate,
                                      options: .cumulativeSum) { [weak self] _, result, _ in
            let value = result?.sumQuantity()?.doubleValue(for: .count())
            Task { @MainActor in
                guard let self else { return }
                if let value {
                    let intValue = Int(value)
                    self.steps = intValue
                    SharedStore.todaySteps = intValue
                    self.statusText = "步数已更新到小组件。"
                    WidgetCenter.shared.reloadAllTimelines()
                } else {
                    self.statusText = "暂时读不到步数，请确认已授权。"
                }
            }
        }
        store.execute(query)
    }
}
