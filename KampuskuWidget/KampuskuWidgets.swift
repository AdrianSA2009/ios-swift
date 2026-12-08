import AppIntents
import SwiftUI
import WidgetKit

struct TurnPageIntent: AppIntent {
    static var title: LocalizedStringResource = "Ganti halaman widget"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Arah")
    var delta: Int

    init() {}

    init(delta: Int) {
        self.delta = delta
    }

    func perform() async throws -> some IntentResult {
        PageStore.turn(delta)
        return .result()
    }
}

struct KampuskuEntry: TimelineEntry {
    let date: Date
    let data: WidgetData?
    let page: Int
}

struct KampuskuProvider: TimelineProvider {
    func placeholder(in context: Context) -> KampuskuEntry {
        KampuskuEntry(date: Date(), data: nil, page: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (KampuskuEntry) -> Void) {
        completion(entry(Date(), WidgetStore.load()))
    }

    /// Satu entri tiap kali isi berubah: awal dan akhir kuliah atau ujian, tenggat tugas, tiap jam, dan
    /// pergantian hari, untuk 24 jam ke depan.
    func getTimeline(in context: Context, completion: @escaping (Timeline<KampuskuEntry>) -> Void) {
        let now = Date()
        let data = WidgetStore.load()
        let end = now.addingTimeInterval(86400)
        var moments: Set<Date> = [now]

        for hour in 1...24 {
            moments.insert(now.addingTimeInterval(TimeInterval(hour) * 3600))
        }
        let clock = WidgetClock(now: now)
        for offset in 0...1 {
            let day = Fmt.addDays(clock.today, offset)
            let midnight = day.addingTimeInterval(-Fmt.wibOffset)
            moments.insert(midnight)
            guard let data else { continue }
            let name = Fmt.hariPenuh(Fmt.weekday(day))
            var times = (data.week[name] ?? []).flatMap { [$0.start, $0.end] }
            times += data.exams.filter { $0.date == clock.iso(day) }.flatMap { $0.time.components(separatedBy: "-") }
            for t in times {
                if let m = Fmt.menitDari(t) {
                    moments.insert(midnight.addingTimeInterval(TimeInterval(m * 60)))
                }
            }
        }
        for task in data?.tasks ?? [] {
            moments.insert(task.due)
        }

        let entries = moments
            .filter { $0 >= now && $0 <= end }
            .sorted()
            .map { entry($0, data) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(_ date: Date, _ data: WidgetData?) -> KampuskuEntry {
        KampuskuEntry(date: date, data: data, page: PageStore.current(WidgetClock(now: date), data))
    }
}

/// Mengikuti pilihan tema di aplikasi; "system" mengikuti iPhone.
private struct WidgetTheme: ViewModifier {
    @Environment(\.colorScheme) private var system
    let theme: String

    func body(content: Content) -> some View {
        let scheme: ColorScheme = theme == "dark" ? .dark : theme == "light" ? .light : system
        content
            .environment(\.colorScheme, scheme)
            .containerBackground(for: .widget) {
                Color(light: 0xFFFFFF, dark: 0x17211C).environment(\.colorScheme, scheme)
            }
    }
}

private enum Warna {
    static let teks = Color(light: 0x0F1D17, dark: 0xEAF2ED)
    static let redup = Color(light: 0x5B6B63, dark: 0x92A39A)
    static let hijau = Color(light: 0x0B7A3E, dark: 0x22B05F)
    static let kuning = Color(light: 0x8A5300, dark: 0xF0B04A)
    static let lembut = Color(light: 0xE3F4E9, dark: 0x1B3A2A)
    static let kuningLembut = Color(light: 0xFFF4E0, dark: 0x3A2E12)
}

private struct EmptyContent: View {
    let empty: WidgetEmpty

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: empty.icon)
                .font(.system(size: 18))
                .foregroundStyle(empty.amber ? Warna.kuning : Warna.hijau)
                .frame(width: 36, height: 36)
                .background(empty.amber ? Warna.kuningLembut : Warna.lembut, in: Circle())
            Text(empty.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Warna.teks)
            if !empty.sub.isEmpty {
                Text(empty.sub).font(.system(size: 11)).foregroundStyle(Warna.redup)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SmallWidgetView: View {
    let entry: KampuskuEntry

    var body: some View {
        content.modifier(WidgetTheme(theme: entry.data?.theme ?? "system"))
    }

    @ViewBuilder private var content: some View {
        switch WidgetClock(now: entry.date).small(entry.data) {
        case .empty(let empty, let tab):
            EmptyContent(empty: empty).widgetURL(URL(string: "kampusku://tab/\(tab)"))
        case .next(let item, let tab):
            VStack(alignment: .leading, spacing: 3) {
                Text(item.label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(item.ongoing ? Warna.hijau : Warna.redup)
                    .lineLimit(1)
                Text(item.big)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Warna.hijau)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text(item.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Warna.teks)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Text(item.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(Warna.redup)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(URL(string: "kampusku://tab/\(tab)"))
        }
    }
}

struct WideWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: KampuskuEntry

    var body: some View {
        let content = WidgetClock(now: entry.date).page(entry.data, entry.page)
        let limit = family == .systemLarge ? 8 : 3
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(content.header)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Warna.teks)
                    .lineLimit(1)
                Spacer(minLength: 0)
                arrow("chevron.left", "Halaman sebelumnya", -1)
                arrow("chevron.right", "Halaman berikutnya", 1)
            }
            if content.rows.isEmpty {
                EmptyContent(empty: content.empty)
            } else {
                ForEach(content.rows.prefix(limit)) { row in rowView(row) }
                Spacer(minLength: 0)
            }
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(i == content.page ? Warna.hijau : Warna.redup.opacity(0.35))
                        .frame(width: i == content.page ? 14 : 6, height: 4)
                }
            }
            .accessibilityHidden(true)
        }
        .widgetURL(URL(string: "kampusku://tab/\(content.page + 1)"))
        .modifier(WidgetTheme(theme: entry.data?.theme ?? "system"))
    }

    private func arrow(_ icon: String, _ label: String, _ delta: Int) -> some View {
        Button(intent: TurnPageIntent(delta: delta)) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Warna.teks)
                .frame(width: 28, height: 22)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func rowView(_ row: WidgetRow) -> some View {
        HStack(spacing: 8) {
            Text(row.lead)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(row.urgent ? Warna.kuning : Warna.hijau)
                .frame(width: 48, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.name).font(.system(size: 12, weight: .medium)).foregroundStyle(Warna.teks).lineLimit(1)
                if !row.sub.isEmpty {
                    Text(row.sub).font(.system(size: 10)).foregroundStyle(Warna.redup).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(row.trailing)
                .font(.system(size: 10))
                .foregroundStyle(Warna.redup)
                .lineLimit(1)
                .frame(maxWidth: 96, alignment: .trailing)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(row.highlighted ? Warna.lembut : .clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

struct NextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KampuskuNext", provider: KampuskuProvider()) { entry in
            SmallWidgetView(entry: entry)
        }
        .configurationDisplayName("Berikutnya")
        .description("Kuliah atau ujian berikutnya.")
        .supportedFamilies([.systemSmall])
    }
}

struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KampuskuOverview", provider: KampuskuProvider()) { entry in
            WideWidgetView(entry: entry)
        }
        .configurationDisplayName("Jadwal, ujian, tugas")
        .description("Geser halaman dengan tombol panah.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@main
struct KampuskuWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextWidget()
        OverviewWidget()
    }
}
