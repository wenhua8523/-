import SwiftUI
import WidgetKit
import PhotosUI
import UIKit

/// 语录编辑行（带稳定 id，避免增删时 SwiftUI 绑定错位）。
struct QuoteItem: Identifiable {
    let id = UUID()
    var text: String
}

struct ContentView: View {
    @State private var selectedCityName: String = SharedStore.city.name
    @State private var customName: String = ""
    @State private var customLatitude: String = ""
    @State private var customLongitude: String = ""
    @State private var weather: WeatherSnapshot? = SharedStore.cachedWeather
    @StateObject private var health = HealthManager()

    // 自定义：背景 / 名画 / 照片
    @State private var backgroundMode: BackgroundMode = SharedStore.backgroundMode
    @State private var paintingDaily: Bool = SharedStore.paintingDaily
    @State private var paintingSlug: String = SharedStore.paintingSlug
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var photoImage: UIImage? = BackgroundImageLoader.photoImage()
    @State private var photoStatus: String = ""

    // 自定义：语录 / 提醒
    @State private var quoteMode: QuoteMode = SharedStore.quoteMode
    @State private var quoteItems: [QuoteItem] =
        SharedStore.customQuotes.map { QuoteItem(text: $0) }
    @State private var newQuote: String = ""
    @State private var reminderEnabled: Bool = SharedStore.reminderEnabled
    @State private var reminderText: String = SharedStore.reminderText

    private var city: City { SharedStore.city }
    private var todayPainting: Painting { Painting.daily() }

    var body: some View {
        NavigationStack {
            List {
                currentSection
                backgroundSection
                quoteSection
                reminderSection
                citySection
                stepsSection
                helpSection
            }
            .navigationTitle("浩的小组件")
            .task {
                weather = await WeatherService.fetch(city: city)
                health.refreshSteps()
            }
        }
    }

    // MARK: - 当前小组件

    private var currentSection: some View {
        Section("当前小组件") {
            HStack(spacing: 14) {
                Image(systemName: "pawprint.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 4) {
                    Text("浩的小组件")
                        .font(.headline)
                    Text("\(city.name) · \(weatherText)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(SharedStore.quoteForToday())
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if backgroundMode == .painting {
                        Text(paintingDaily
                             ? "今日名画：《\(todayPainting.title)》· \(todayPainting.artist)（每日自动换）"
                             : "名画：《\(Painting.bySlug(paintingSlug).title)》· \(Painting.bySlug(paintingSlug).artist)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 4)
            Button("立即刷新小组件") {
                Task {
                    weather = await WeatherService.fetch(city: city)
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
        }
    }

    // MARK: - 背景（渐变 / 我的照片 / 名画）

    private var backgroundSection: some View {
        Section("小组件背景") {
            Picker("背景模式", selection: $backgroundMode) {
                ForEach(BackgroundMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: backgroundMode) { _, newValue in
                SharedStore.backgroundMode = newValue
                WidgetCenter.shared.reloadAllTimelines()
            }

            if backgroundMode == .painting {
                Toggle("每日自动换一幅名画", isOn: $paintingDaily)
                    .onChange(of: paintingDaily) { _, newValue in
                        SharedStore.paintingDaily = newValue
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                if paintingDaily {
                    paintingRow(todayPainting, caption: "今日这幅，午夜后自动换下一幅")
                } else {
                    Picker("选一幅名画", selection: $paintingSlug) {
                        ForEach(Painting.all) { painting in
                            Text("《\(painting.title)》· \(painting.artist)").tag(painting.slug)
                        }
                    }
                    .onChange(of: paintingSlug) { _, newValue in
                        SharedStore.paintingSlug = newValue
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                    paintingRow(Painting.bySlug(paintingSlug), caption: "当前选定")
                }
                Text("画库共 \(Painting.all.count) 幅，均为公有领域作品（梵高、达芬奇、莫奈、北斋等）。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if backgroundMode == .photo {
                if let photoImage {
                    Image(uiImage: photoImage)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                PhotosPicker(selection: $photoPickerItem, matching: .images) {
                    Label(photoImage == nil ? "从相册选一张照片" : "换一张照片",
                          systemImage: "photo.on.rectangle")
                }
                .onChange(of: photoPickerItem) { _, newItem in
                    guard let newItem else { return }
                    Task { await loadPickedPhoto(newItem) }
                }
                if photoImage != nil {
                    Button("清除照片", role: .destructive) {
                        SharedStore.clearPhoto()
                        photoImage = nil
                        photoStatus = "已清除，小组件恢复默认渐变。"
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
                if !photoStatus.isEmpty {
                    Text(photoStatus)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Text("照片会压缩后存进共享容器，小组件上带半透明遮罩，文字照样看得清。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func paintingRow(_ painting: Painting, caption: String) -> some View {
        HStack(spacing: 12) {
            if let image = BackgroundImageLoader.paintingImage(painting) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 54)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("《\(painting.title)》")
                    .font(.subheadline.bold())
                Text("\(painting.artist) · \(caption)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// 选图后压缩到长边 ≤800px 再存入 App Group，避免小组件内存超限。
    private func loadPickedPhoto(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let original = UIImage(data: data) else {
            photoStatus = "这张照片读不出来，换一张试试。"
            return
        }
        let maxSide: CGFloat = 800
        let longest = max(original.size.width, original.size.height)
        let scale = longest > maxSide ? maxSide / longest : 1
        let targetSize = CGSize(width: original.size.width * scale,
                                height: original.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            original.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        guard let jpeg = resized.jpegData(compressionQuality: 0.8),
              SharedStore.savePhoto(data: jpeg) else {
            photoStatus = "保存失败：共享容器不可用（签名时请保留 App Groups 权限）。"
            return
        }
        photoImage = resized
        photoStatus = "已设为小组件背景。"
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - 自定义语录

    private var quoteSection: some View {
        Section("每日语录") {
            Picker("语录来源", selection: $quoteMode) {
                ForEach(QuoteMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .onChange(of: quoteMode) { _, newValue in
                SharedStore.quoteMode = newValue
                WidgetCenter.shared.reloadAllTimelines()
            }

            ForEach($quoteItems) { $item in
                HStack {
                    TextField("语录内容", text: $item.text)
                        .onSubmit { saveQuotes() }
                    Button {
                        quoteItems.removeAll { $0.id == item.id }
                        saveQuotes()
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.borderless)
                }
            }

            HStack {
                TextField("写一条新语录，如：雨露均沾，心宽体胖", text: $newQuote)
                Button("添加") {
                    let text = newQuote.trimmingCharacters(in: .whitespaces)
                    guard !text.isEmpty else { return }
                    quoteItems.append(QuoteItem(text: text))
                    newQuote = ""
                    saveQuotes()
                }
                .disabled(newQuote.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Text("语录按日期轮换显示，午夜后自动换下一条；改完点键盘完成或添加即保存。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func saveQuotes() {
        SharedStore.customQuotes = quoteItems
            .map { $0.text.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - 每日提醒

    private var reminderSection: some View {
        Section("每日提醒") {
            Toggle("在小组件上显示提醒", isOn: $reminderEnabled)
                .onChange(of: reminderEnabled) { _, newValue in
                    SharedStore.reminderEnabled = newValue
                    WidgetCenter.shared.reloadAllTimelines()
                }
            TextField("提醒文字，如：记得喝水 / 晚上吃药", text: $reminderText)
                .onSubmit { saveReminder() }
                .onChange(of: reminderText) { _, _ in saveReminder() }
            Text("提醒会显示在小组件语录下方（小尺寸显示在天气下方）。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func saveReminder() {
        SharedStore.reminderText = reminderText
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - 天气城市

    private var citySection: some View {
        Section("天气城市") {
            Picker("预设城市", selection: $selectedCityName) {
                ForEach(City.presets) { preset in
                    Text(preset.name).tag(preset.name)
                }
            }
            .onChange(of: selectedCityName) { _, newValue in
                if let preset = City.presets.first(where: { $0.name == newValue }) {
                    applyCity(preset)
                }
            }
            TextField("自定义城市名", text: $customName)
            TextField("纬度，如 31.23", text: $customLatitude)
                .keyboardType(.decimalPad)
            TextField("经度，如 121.47", text: $customLongitude)
                .keyboardType(.decimalPad)
            Button("使用自定义城市") {
                guard let lat = Double(customLatitude),
                      let lon = Double(customLongitude),
                      !customName.isEmpty else { return }
                applyCity(City(name: customName, latitude: lat, longitude: lon))
            }
        }
    }

    // MARK: - 步数

    private var stepsSection: some View {
        Section("步数（可选）") {
            HStack {
                Text("今日步数")
                Spacer()
                Text(health.steps.map { "\($0) 步" } ?? "未授权")
                    .foregroundStyle(.secondary)
            }
            Button("授权健康并更新步数") {
                health.requestAndRefresh()
            }
            Text(health.statusText)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 帮助

    private var helpSection: some View {
        Section("怎么添加小组件") {
            Text("长按桌面空白处 → 点左上角 + → 搜索「浩的小组件」→ 选小 / 中 / 大尺寸添加。")
                .font(.subheadline)
            Text("背景、语录、提醒都在这个 App 里改，改完小组件自动刷新；名画与语录午夜后自动轮换。快捷入口（微信 / 支付宝 / 电话 / 快捷指令）在中、大尺寸小组件里，点一下直达。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var weatherText: String {
        guard let weather else { return "天气加载中" }
        return "\(Int(weather.temperature.rounded()))° \(weather.conditionText)"
    }

    private func applyCity(_ newCity: City) {
        SharedStore.city = newCity
        selectedCityName = newCity.name
        Task {
            weather = await WeatherService.fetch(city: newCity)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
