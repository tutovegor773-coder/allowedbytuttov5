import SwiftUI
import WidgetKit
import UserNotifications

@main
struct SchoolPlannerApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(model.data.theme.colorScheme)
                .tint(model.data.background.accent)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Notifier.reschedule(model.data)
                        WidgetCenter.shared.reloadAllTimelines()
                    }
                }
        }
    }
}

/// Результат разбора расписания на один день — показывается пользователю на подтверждение.
struct DayDraft: Identifiable {
    let id = UUID()
    var lessons: [Lesson]
    var weekday: Int          // 1 = понедельник … 7 = воскресенье
    var date: Date
    var detected: Bool        // день недели / дата найдены в документе автоматически
}

enum DayScope: Int, CaseIterable, Identifiable {
    case everyWeek = 0        // повторять на всех неделях
    case singleDate = 1       // только на выбранную дату
    var id: Int { rawValue }
}

/// Группа уроков одного дня, найденная в документе. День недели можно поправить вручную.
struct WeekGroup: Identifiable {
    let id = UUID()
    var weekday: Int
    var lessons: [Lesson]
    var include = true
}

/// Результат разбора расписания на неделю — показывается на подтверждение.
struct WeekDraft: Identifiable {
    let id = UUID()
    var groups: [WeekGroup]
    var staged: URL
    var displayName: String
}

@MainActor
final class AppModel: ObservableObject {
    @Published var data: PlannerData { didSet { scheduleSave() } }
    @Published var importing = false
    @Published var importMessage: String?
    @Published var dayDraft: DayDraft?
    @Published var weekDraft: WeekDraft?
    private var saveTask: Task<Void, Never>?

    init() { data = Store.load() }

    var engine: ScheduleEngine { ScheduleEngine(data: data) }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, let self else { return }
            Store.save(self.data)
            Notifier.reschedule(self.data)
        }
    }

    func setClass(_ name: String) {
        let changed = name != data.className
        data.className = name
        guard changed, let src = Store.sourceURL else { return }
        Task {
            importing = true
            defer { importing = false }
            do {
                let found = try await ScheduleImporter.lessons(from: src, className: name)
                data.lessons = found
                data.manualMode = false
            } catch {
                importMessage = error.localizedDescription
            }
        }
    }

    // MARK: Расписание на всю неделю

    func importDocument(from url: URL) async {
        importing = true
        defer { importing = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let staged = try Store.stageSource(from: url)
            try await finishImport(staged, displayName: url.lastPathComponent)
        } catch {
            importMessage = error.localizedDescription
        }
    }

    func importPhoto(_ photo: Data) async {
        importing = true
        defer { importing = false }
        do {
            let staged = try Store.stageSource(data: photo, ext: "jpg")
            try await finishImport(staged, displayName: "Фото расписания")
        } catch {
            importMessage = error.localizedDescription
        }
    }

    private func finishImport(_ staged: URL, displayName: String) async throws {
        do {
            let found = try await ScheduleImporter.lessons(from: staged, className: data.className)
            // Группируем по дням недели в порядке появления — пользователь проверит и поправит день.
            var order: [Int] = []
            for l in found where !order.contains(l.weekday) { order.append(l.weekday) }
            let groups = order.map { wd in
                WeekGroup(weekday: wd, lessons: found.filter { $0.weekday == wd }.sorted { $0.number < $1.number })
            }
            weekDraft = WeekDraft(groups: groups, staged: staged, displayName: displayName)
        } catch {
            Store.discardStaged(staged)
            throw error
        }
    }

    /// Применяет проверенное расписание недели.
    func applyWeek(_ draft: WeekDraft) {
        var all: [Lesson] = []
        for g in draft.groups where g.include {
            for var l in g.lessons {
                l.weekday = g.weekday
                l.week = .both
                all.append(l)
            }
        }
        Store.promoteSource(draft.staged)
        var d = data
        d.lessons = all
        d.manualMode = all.isEmpty
        d.sourceFileName = draft.displayName
        data = d
    }

    func cancelWeek(_ draft: WeekDraft) {
        Store.discardStaged(draft.staged)
    }

    // MARK: Расписание на один день

    func importDay(from url: URL) async {
        importing = true
        defer { importing = false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let staged = try Store.stageSource(from: url)
            try await finishDayImport(staged, displayName: url.lastPathComponent)
        } catch {
            importMessage = error.localizedDescription
        }
    }

    func importDayPhoto(_ photo: Data) async {
        importing = true
        defer { importing = false }
        do {
            let staged = try Store.stageSource(data: photo, ext: "jpg")
            try await finishDayImport(staged, displayName: "")
        } catch {
            importMessage = error.localizedDescription
        }
    }

    private func finishDayImport(_ staged: URL, displayName: String) async throws {
        defer { Store.discardStaged(staged) }
        let parsed = try await ScheduleImporter.dayLessons(from: staged, displayName: displayName)
        let e = engine
        let date = parsed.date ?? nextDate(forWeekday: parsed.weekday ?? e.weekday(of: Date()))
        let weekday = parsed.weekday ?? e.weekday(of: date)
        dayDraft = DayDraft(lessons: parsed.lessons, weekday: weekday, date: date,
                            detected: parsed.weekday != nil || parsed.date != nil)
    }

    /// Ближайшая (включая сегодня) дата с нужным днём недели.
    func nextDate(forWeekday wd: Int, from ref: Date = Date()) -> Date {
        let e = engine
        let start = e.cal.startOfDay(for: ref)
        for i in 0..<7 {
            if let d = e.cal.date(byAdding: .day, value: i, to: start), e.weekday(of: d) == wd { return d }
        }
        return start
    }

    /// Сохраняет расписание дня: на все недели или только на одну дату.
    func applyDay(_ draft: DayDraft, scope: DayScope) {
        var items: [Lesson] = []
        for l in draft.lessons {
            var x = l
            x.subject = x.subject.trimmingCharacters(in: .whitespacesAndNewlines)
            if !x.subject.isEmpty { items.append(x) }
        }
        var d = data
        switch scope {
        case .everyWeek:
            d.lessons.removeAll { $0.weekday == draft.weekday }
            for var l in items {
                l.weekday = draft.weekday
                l.week = .both
                d.lessons.append(l)
            }
        case .singleDate:
            let cal = engine.cal
            let day = cal.startOfDay(for: draft.date)
            d.replacements.removeAll { cal.isDate($0.date, inSameDayAs: day) }
            let base = ScheduleEngine(data: d).lessons(on: day)
            var seen = Set<Int>()
            for l in items where !seen.contains(l.number) {
                seen.insert(l.number)
                if let b = base.first(where: { $0.number == l.number }),
                   b.subject == l.subject,
                   l.teacher.isEmpty || b.teacher == l.teacher,
                   l.room.isEmpty || b.room == l.room {
                    continue      // совпадает с обычным расписанием — замена не нужна
                }
                d.replacements.append(Replacement(date: day, number: l.number, cancelled: false,
                                                  subject: l.subject,
                                                  teacher: l.teacher.isEmpty ? nil : l.teacher,
                                                  room: l.room.isEmpty ? nil : l.room))
            }
            for b in base where !seen.contains(b.number) {
                d.replacements.append(Replacement(date: day, number: b.number, cancelled: true))
            }
        }
        d.manualMode = true
        data = d
    }

    // MARK: Заметки

    /// Предметы из расписания (для выбора в заметке).
    var subjects: [String] {
        Array(Set(data.lessons.map { $0.subject })).sorted()
    }

    func saveNote(_ n: Note) {
        var d = data
        if let i = d.notes.firstIndex(where: { $0.id == n.id }) {
            d.notes[i] = n
        } else {
            d.notes.insert(n, at: 0)
        }
        data = d
    }

    func deleteNote(_ n: Note) {
        for a in n.attachments { Store.removeAttachment(a) }
        data.notes.removeAll { $0.id == n.id }
    }

    func toggleDone(_ n: Note) {
        guard let i = data.notes.firstIndex(where: { $0.id == n.id }) else { return }
        data.notes[i].done.toggle()
    }

    /// Незавершённые заметки, относящиеся к этому дню: с датой на этот день или привязанные к предмету, который сегодня есть.
    func notes(on day: Date, lessons: [ResolvedLesson]) -> [Note] {
        let cal = engine.cal
        let subjects = Set(lessons.map { $0.subject.lowercased() })
        return data.notes.filter { n in
            guard !n.done else { return false }
            if let d = n.date { return cal.isDate(d, inSameDayAs: day) }
            return !n.subject.isEmpty && subjects.contains(n.subject.lowercased())
        }
    }

    func openNotesCount(subject: String) -> Int {
        data.notes.filter { !$0.done && $0.subject.lowercased() == subject.lowercased() }.count
    }

    func restore(from url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url),
              let v = try? JSONDecoder().decode(PlannerData.self, from: d) else {
            importMessage = "Не удалось прочитать файл резервной копии."
            return
        }
        data = v
    }
}

// MARK: - Уведомления «скоро урок»

enum Notifier {
    static func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    /// iOS хранит не более 64 запланированных уведомлений — планируем ближайшие 60.
    static func reschedule(_ data: PlannerData) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard data.notificationsEnabled, !data.lessons.isEmpty else { return }

        let engine = ScheduleEngine(data: data)
        let cal = engine.cal
        let now = Date()
        var count = 0
        for offset in 0..<21 {
            guard let day = cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)) else { continue }
            for l in engine.lessons(on: day) {
                let fire = l.start.addingTimeInterval(-Double(data.notifyMinutes) * 60)
                if fire <= now { continue }
                let content = UNMutableNotificationContent()
                content.title = "\(l.number) урок: " + titled(l.subject, emoji: data.showEmoji)
                let parts = [l.room.isEmpty ? "" : "каб. \(l.room)", l.teacher].filter { !$0.isEmpty }
                content.body = "Начало в \(l.start.hm)" + (parts.isEmpty ? "" : " · " + parts.joined(separator: " · "))
                content.sound = .default
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "lesson-\(Int(l.start.timeIntervalSince1970))",
                                                 content: content, trigger: trigger))
                count += 1
                if count >= 60 { return }
            }
        }
    }
}
