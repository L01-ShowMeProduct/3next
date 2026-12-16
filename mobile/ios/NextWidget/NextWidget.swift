import AppIntents
import SwiftUI
import WidgetKit

// Widget Top 3 cho iOS 17+, tương đương widget Android (WidgetCore.kt / Top3Widget.kt).
// Widget tự gọi API; địa chỉ API do app Flutter ghi vào App Group (xem AppDelegate.swift).

enum Shared {
    static let group = "group.com.showmeproduct.mobile"
    static let baseURLKey = "base_url"
    static let cacheKey = "cached_top"
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
    static var baseURL: String? {
        let v = defaults.string(forKey: baseURLKey)?.trimmingCharacters(in: .whitespaces) ?? ""
        return v.isEmpty ? nil : v
    }
}

struct TopTask: Codable, Identifiable {
    let id: String
    let title: String
    let due: String?
    let priority: String
    let hasTime: Bool
}

private struct TasksResponse: Decodable {
    struct Item: Decodable {
        let id: String
        let title: String
        let due: String?
        let priority: String?
        let hasTime: Bool?
    }
    let tasks: [Item]
}

enum WidgetAPI {
    struct Failure: Error {}

    private static var session: URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.timeoutIntervalForResource = 30
        return URLSession(configuration: c)
    }

    private static func send(_ method: String, _ path: String, body: Data? = nil) async throws -> Data {
        guard let base = Shared.baseURL, let url = URL(string: base + path) else { throw Failure() }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw Failure() }
        return data
    }

    /// `GET /tasks?status=open&ranked=true`: server đã xếp hạng, lấy 3 việc đầu.
    static func top(limit: Int = 3) async throws -> [TopTask] {
        let data = try await send("GET", "/tasks?status=open&ranked=true")
        return try JSONDecoder().decode(TasksResponse.self, from: data).tasks.prefix(limit).map {
            TopTask(id: $0.id, title: $0.title, due: $0.due, priority: $0.priority ?? "medium", hasTime: $0.hasTime ?? false)
        }
    }

    static func complete(id: String) async throws {
        _ = try await send("PATCH", "/tasks/\(id)/status", body: Data(#"{"status":"done"}"#.utf8))
    }

    static func cached() -> [TopTask] {
        guard let data = Shared.defaults.data(forKey: Shared.cacheKey) else { return [] }
        return (try? JSONDecoder().decode([TopTask].self, from: data)) ?? []
    }

    static func save(_ tasks: [TopTask]) {
        Shared.defaults.set(try? JSONEncoder().encode(tasks), forKey: Shared.cacheKey)
    }
}

/// "Hôm nay 17:00", "Ngày mai", "Thứ Sáu", "Quá hạn 03/12", "Chưa có hạn".
enum DeadlineFormatter {
    private static let dayNames = ["Chủ nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"]

    private static func parse(_ iso: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: iso) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: iso)
    }

    static func format(_ iso: String?, hasTime: Bool, now: Date = Date()) -> String {
        guard let iso, !iso.isEmpty, let deadline = parse(iso) else { return "Chưa có hạn" }
        let cal = Calendar.current
        let out = DateFormatter()
        let overdue = hasTime ? deadline < now : cal.startOfDay(for: deadline) < cal.startOfDay(for: now)
        if overdue {
            out.dateFormat = "dd/MM"
            return "Quá hạn \(out.string(from: deadline))"
        }
        out.dateFormat = "HH:mm"
        let suffix = hasTime ? " \(out.string(from: deadline))" : ""
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: deadline)).day ?? 0
        switch days {
        case 0: return "Hôm nay\(suffix)"
        case 1: return "Ngày mai\(suffix)"
        case 2...6: return dayNames[cal.component(.weekday, from: deadline) - 1] + suffix
        default:
            out.dateFormat = "dd/MM"
            return out.string(from: deadline) + suffix
        }
    }
}

struct CompleteTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Đánh dấu hoàn thành"
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Task ID") var taskId: String

    init() {}
    init(taskId: String) { self.taskId = taskId }

    func perform() async throws -> some IntentResult {
        // Ẩn ngay việc vừa bấm, rồi mới gọi mạng; nếu lỗi, lần làm mới sau sẽ hiện lại.
        WidgetAPI.save(WidgetAPI.cached().filter { $0.id != taskId })
        WidgetCenter.shared.reloadAllTimelines()
        try? await WidgetAPI.complete(id: taskId)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct Entry: TimelineEntry {
    enum State { case ok, offlineCached, offlineEmpty, noConfig, empty }
    let date: Date
    let tasks: [TopTask]
    let state: State
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), tasks: [
            TopTask(id: "1", title: "Gửi slide cho nhóm", due: nil, priority: "high", hasTime: false),
            TopTask(id: "2", title: "Họp nhóm", due: nil, priority: "medium", hasTime: false),
            TopTask(id: "3", title: "Nộp báo cáo", due: nil, priority: "low", hasTime: false),
        ], state: .ok)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : Entry(date: Date(), tasks: WidgetAPI.cached(), state: .ok))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let entry: Entry
            if Shared.baseURL == nil {
                entry = Entry(date: Date(), tasks: WidgetAPI.cached(), state: .noConfig)
            } else {
                do {
                    let tasks = try await WidgetAPI.top()
                    WidgetAPI.save(tasks)
                    entry = Entry(date: Date(), tasks: tasks, state: tasks.isEmpty ? .empty : .ok)
                } catch {
                    let cached = WidgetAPI.cached()
                    entry = Entry(date: Date(), tasks: cached, state: cached.isEmpty ? .offlineEmpty : .offlineCached)
                }
            }
            // iOS tự quyết thời điểm làm mới; 15 phút là gợi ý.
            completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
        }
    }
}

struct Top3View: View {
    let entry: Entry

    private func color(_ p: String) -> Color {
        switch p {
        case "high": return Color(red: 0.94, green: 0.27, blue: 0.27)
        case "low": return Color(red: 0.06, green: 0.73, blue: 0.51)
        default: return Color(red: 0.96, green: 0.62, blue: 0.04)
        }
    }

    private var message: String? {
        switch entry.state {
        case .noConfig: return "Chưa có dữ liệu. Hãy mở 3Next một lần."
        case .offlineEmpty: return "Không kết nối được tới máy chủ"
        case .empty: return "Không còn việc nào. Hãy ghi việc mới trong app."
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Việc nên làm tiếp").font(.subheadline.weight(.semibold))
                Spacer()
                Button(intent: RefreshIntent()) {
                    Image(systemName: "arrow.clockwise").foregroundStyle(.secondary)
                }.buttonStyle(.plain)
            }
            if let message, entry.tasks.isEmpty {
                Text(message).font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(entry.tasks) { task in
                HStack(spacing: 8) {
                    Circle().fill(color(task.priority)).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(task.title).font(.subheadline).lineLimit(1)
                        Text(DeadlineFormatter.format(task.due, hasTime: task.hasTime))
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(intent: CompleteTaskIntent(taskId: task.id)) {
                        Image(systemName: "checkmark.circle").font(.title3).foregroundStyle(.secondary).frame(minWidth: 28, minHeight: 28)
                    }.buttonStyle(.plain)
                }
            }
            if entry.state == .offlineCached {
                Text("Không kết nối được, đang hiện dữ liệu cũ").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .widgetURL(URL(string: "next3://open"))
    }
}

/// Nút làm mới: chỉ cần yêu cầu tải lại timeline.
struct RefreshIntent: AppIntent {
    static let title: LocalizedStringResource = "Làm mới"
    static var isDiscoverable: Bool { false }
    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct Top3Widget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Top3Widget", provider: Provider()) { entry in
            Top3View(entry: entry).containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Việc nên làm tiếp")
        .description("Xem 3 việc nên làm tiếp theo và bấm để hoàn thành.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@main
struct NextWidgetBundle: WidgetBundle {
    var body: some Widget { Top3Widget() }
}
