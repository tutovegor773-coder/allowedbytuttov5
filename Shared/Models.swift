import Foundation
import SwiftUI
import WidgetKit

enum AppGroup {
    /// Должен совпадать с App Group в обоих таргетах (см. project.yml).
    static let id = "group.com.tutovegor773-coder.schoolplanner"

    /// Группа, которая реально доступна в этой сборке.
    /// При установке через Sideloadly / AltStore подписывающий инструмент переписывает
    /// идентификатор группы, поэтому «жёсткий» id может не работать, и виджет не видит
    /// данные приложения. Здесь перебираем все варианты и берём первый рабочий.
    static let resolved: String? = {
        var candidates: [String] = [id]
        candidates += fromProvisioningProfile()
        if let alt = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] {
            candidates += alt
        }
        var seen = Set<String>()
        for c in candidates where !c.isEmpty && !seen.contains(c) {
            seen.insert(c)
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: c) != nil {
                return c
            }
        }
        return nil
    }()

    /// Список App Groups из профиля, которым подписано приложение (embedded.mobileprovision).
    private static func fromProvisioningProfile() -> [String] {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return [] }
        let startMarker = Data("<?xml".utf8)
        let endMarker = Data("</plist>".utf8)
        guard let s = data.range(of: startMarker),
              let e = data.range(of: endMarker, options: [], in: s.lowerBound..<data.endIndex) else { return [] }
        let plistData = data.subdata(in: s.lowerBound..<e.upperBound)
        guard let obj = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil),
              let dict = obj as? [String: Any],
              let ent = dict["Entitlements"] as? [String: Any],
              let groups = ent["com.apple.security.application-groups"] as? [String] else { return [] }
        return groups
    }
}

enum WeekParity: Int, Codable, CaseIterable, Hashable {
    case both = 0, odd = 1, even = 2
    var title: String {
        switch self {
        case .both: return "Каждую неделю"
        case .odd: return "Нечётная"
        case .even: return "Чётная"
        }
    }
}

enum AppTheme: Int, Codable, CaseIterable, Hashable {
    case system = 0, light = 1, dark = 2

    var title: String {
        switch self {
        case .system: return "Как в системе"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// Фон большого виджета.
    var widgetBackground: Color {
        switch self {
        case .system: return Color(uiColor: .systemBackground)
        case .light: return Color.white
        case .dark: return Color(white: 0.11)
        }
    }
}

/// Фоны приложения (и большого виджета), которые можно выбрать в настройках.
enum AppBackground: Int, Codable, CaseIterable, Hashable {
    case plain = 0, aurora, sunset, ocean, forest, candy, lavender, midnight, graphite

    var title: String {
        switch self {
        case .plain: return "Простой"
        case .aurora: return "Аврора"
        case .sunset: return "Закат"
        case .ocean: return "Океан"
        case .forest: return "Лес"
        case .candy: return "Конфетти"
        case .lavender: return "Лаванда"
        case .midnight: return "Полночь"
        case .graphite: return "Графит"
        }
    }

    /// Три цвета градиента.
    var colors: [Color] {
        switch self {
        case .plain: return [Color(white: 0.96), Color(white: 0.92), Color(white: 0.96)]
        case .aurora: return [Color(red: 0.07, green: 0.76, blue: 0.91), Color(red: 0.77, green: 0.44, blue: 0.93), Color(red: 0.96, green: 0.31, blue: 0.35)]
        case .sunset: return [Color(red: 1.00, green: 0.60, blue: 0.40), Color(red: 1.00, green: 0.37, blue: 0.38), Color(red: 0.56, green: 0.18, blue: 0.89)]
        case .ocean: return [Color(red: 0.13, green: 0.58, blue: 0.69), Color(red: 0.43, green: 0.84, blue: 0.93), Color(red: 0.12, green: 0.24, blue: 0.45)]
        case .forest: return [Color(red: 0.07, green: 0.31, blue: 0.37), Color(red: 0.44, green: 0.70, blue: 0.50), Color(red: 0.06, green: 0.13, blue: 0.15)]
        case .candy: return [Color(red: 0.97, green: 0.80, blue: 0.85), Color(red: 1.00, green: 0.44, blue: 0.85), Color(red: 0.22, green: 0.07, blue: 0.76)]
        case .lavender: return [Color(red: 0.63, green: 0.55, blue: 0.82), Color(red: 0.98, green: 0.76, blue: 0.92), Color(red: 0.42, green: 0.51, blue: 0.98)]
        case .midnight: return [Color(red: 0.06, green: 0.13, blue: 0.15), Color(red: 0.13, green: 0.23, blue: 0.26), Color(red: 0.17, green: 0.36, blue: 0.40)]
        case .graphite: return [Color(red: 0.14, green: 0.15, blue: 0.15), Color(red: 0.25, green: 0.26, blue: 0.27), Color(red: 0.12, green: 0.11, blue: 0.09)]
        }
    }

    /// Акцентный цвет интерфейса под выбранный фон.
    var accent: Color {
        switch self {
        case .plain: return Color.blue
        case .aurora: return Color(red: 0.55, green: 0.30, blue: 0.90)
        case .sunset: return Color(red: 0.95, green: 0.35, blue: 0.35)
        case .ocean: return Color(red: 0.10, green: 0.50, blue: 0.75)
        case .forest: return Color(red: 0.20, green: 0.60, blue: 0.40)
        case .candy: return Color(red: 0.90, green: 0.25, blue: 0.70)
        case .lavender: return Color(red: 0.45, green: 0.40, blue: 0.85)
        case .midnight: return Color(red: 0.25, green: 0.65, blue: 0.75)
        case .graphite: return Color(red: 0.55, green: 0.60, blue: 0.70)
        }
    }
}

struct Lesson: Codable, Identifiable, Hashable {
    var id = UUID()
    var weekday: Int          // 1 = понедельник … 7 = воскресенье
    var number: Int           // номер урока
    var subject: String
    var teacher: String = ""
    var room: String = ""
    var week: WeekParity = .both
}

struct Bell: Codable, Identifiable, Hashable {
    var number: Int
    var startMinutes: Int     // минут от полуночи
    var endMinutes: Int
    var id: Int { number }

    static var defaults: [Bell] {
        (0..<8).map { Bell(number: $0 + 1, startMinutes: 510 + $0 * 55, endMinutes: 555 + $0 * 55) }
    }
}

/// Замена или отмена конкретного урока в конкретный день.
struct Replacement: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var number: Int
    var cancelled = false
    var subject: String?
    var teacher: String?
    var room: String?
}

/// Каникулы, праздники, выходные (диапазон дат включительно).
struct DayOff: Codable, Identifiable, Hashable {
    var id = UUID()
    var start: Date
    var end: Date
    var title: String
}

/// Вложение к заметке: фото или файл, лежит в папке вложений.
struct NoteAttachment: Codable, Identifiable, Hashable {
    var id = UUID()
    var fileName: String      // имя файла во внутренней папке
    var title: String         // исходное имя файла
    var isImage: Bool
}

/// Заметка, привязанная к расписанию: к предмету и/или к дате.
struct Note: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String = ""
    var text: String = ""
    var subject: String = ""        // пусто — общая заметка
    var date: Date?                 // к какому дню относится (например, срок ДЗ)
    var done = false
    var created = Date()
    var attachments: [NoteAttachment] = []
}

struct PlannerData: Codable, Equatable {
    var className = ""
    var lessons: [Lesson] = []
    var bells: [Bell] = Bell.defaults
    var replacements: [Replacement] = []
    var daysOff: [DayOff] = []
    var alternatingWeeks = false
    var swapParity = false
    var notificationsEnabled = true
    var notifyMinutes = 5
    var manualMode = false
    var theme: AppTheme = .system
    var showEmoji = true
    var background: AppBackground = .aurora
    var notes: [Note] = []
    var sourceFileName: String?

    init() {}

    // Старые сохранения не содержат новых полей — читаем их «мягко», чтобы ничего не потерять.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        className = try c.decodeIfPresent(String.self, forKey: .className) ?? ""
        lessons = try c.decodeIfPresent([Lesson].self, forKey: .lessons) ?? []
        bells = try c.decodeIfPresent([Bell].self, forKey: .bells) ?? Bell.defaults
        replacements = try c.decodeIfPresent([Replacement].self, forKey: .replacements) ?? []
        daysOff = try c.decodeIfPresent([DayOff].self, forKey: .daysOff) ?? []
        alternatingWeeks = try c.decodeIfPresent(Bool.self, forKey: .alternatingWeeks) ?? false
        swapParity = try c.decodeIfPresent(Bool.self, forKey: .swapParity) ?? false
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        notifyMinutes = try c.decodeIfPresent(Int.self, forKey: .notifyMinutes) ?? 5
        manualMode = try c.decodeIfPresent(Bool.self, forKey: .manualMode) ?? false
        theme = try c.decodeIfPresent(AppTheme.self, forKey: .theme) ?? .system
        showEmoji = try c.decodeIfPresent(Bool.self, forKey: .showEmoji) ?? true
        background = try c.decodeIfPresent(AppBackground.self, forKey: .background) ?? .aurora
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        sourceFileName = try c.decodeIfPresent(String.self, forKey: .sourceFileName)
    }
}

// MARK: - Хранилище в App Group (общее для приложения и виджета)

enum Store {
    /// true, если общее хранилище доступно (иначе виджет не увидит данные приложения).
    static var sharedAvailable: Bool { AppGroup.resolved != nil }

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var folder: URL {
        if let g = AppGroup.resolved,
           let u = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) {
            return u
        }
        return documents
    }
    static var dataURL: URL { folder.appendingPathComponent("planner.json") }
    static var backupURL: URL { folder.appendingPathComponent("planner.backup.json") }

    /// Если раньше данные лежали в обычной папке приложения — переносим их в общую.
    private static func migrateIfNeeded() {
        let fm = FileManager.default
        guard folder != documents, !fm.fileExists(atPath: dataURL.path) else { return }
        let old = documents.appendingPathComponent("planner.json")
        if fm.fileExists(atPath: old.path) { try? fm.copyItem(at: old, to: dataURL) }
    }

    static func load() -> PlannerData {
        migrateIfNeeded()
        let dec = JSONDecoder()
        if let d = try? Data(contentsOf: dataURL), let v = try? dec.decode(PlannerData.self, from: d) { return v }
        if let d = try? Data(contentsOf: backupURL), let v = try? dec.decode(PlannerData.self, from: d) { return v }
        return PlannerData()
    }

    static func save(_ data: PlannerData) {
        let fm = FileManager.default
        if fm.fileExists(atPath: dataURL.path) {          // автоматическая копия предыдущей версии
            try? fm.removeItem(at: backupURL)
            try? fm.copyItem(at: dataURL, to: backupURL)
        }
        if let d = try? JSONEncoder().encode(data) { try? d.write(to: dataURL, options: .atomic) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Исходный документ хранится, чтобы можно было пересобрать расписание при смене класса.
    static var sourceURL: URL? {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil))?
            .first { $0.lastPathComponent.hasPrefix("source.") }
    }

    static func stageSource(from url: URL) throws -> URL {
        let ext = url.pathExtension.isEmpty ? "dat" : url.pathExtension.lowercased()
        let dest = folder.appendingPathComponent("incoming." + ext)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.copyItem(at: url, to: dest)
        return dest
    }

    static func stageSource(data: Data, ext: String) throws -> URL {
        let dest = folder.appendingPathComponent("incoming." + ext)
        try data.write(to: dest, options: .atomic)
        return dest
    }

    static func promoteSource(_ staged: URL) {
        let fm = FileManager.default
        if let old = sourceURL { try? fm.removeItem(at: old) }
        let dest = folder.appendingPathComponent("source." + staged.pathExtension)
        try? fm.moveItem(at: staged, to: dest)
    }

    static func discardStaged(_ staged: URL) { try? FileManager.default.removeItem(at: staged) }

    // MARK: Вложения к заметкам

    static var attachmentsFolder: URL {
        let u = folder.appendingPathComponent("attachments", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    static func attachmentURL(_ a: NoteAttachment) -> URL {
        attachmentsFolder.appendingPathComponent(a.fileName)
    }

    static func addAttachment(data: Data, title: String, isImage: Bool) -> NoteAttachment? {
        let ext = (title as NSString).pathExtension
        let name = UUID().uuidString + (ext.isEmpty ? "" : "." + ext)
        do {
            try data.write(to: attachmentsFolder.appendingPathComponent(name), options: .atomic)
        } catch {
            return nil
        }
        return NoteAttachment(fileName: name, title: title, isImage: isImage)
    }

    static func removeAttachment(_ a: NoteAttachment) {
        try? FileManager.default.removeItem(at: attachmentURL(a))
    }

    static func exportBackup(_ data: PlannerData) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("SchoolPlanner-backup.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted]
        guard let d = try? enc.encode(data) else { return nil }
        try? d.write(to: url, options: .atomic)
        return url
    }
}

// MARK: - Код расписания для виджета (работает без App Group)

/// Компактная копия расписания в виде текста. Если виджет не может прочитать данные приложения
/// (нет App Group), этот код вставляется в настройки виджета, и виджет считает всё сам.
enum PlannerCode {
    private struct Compact: Codable {
        var v = 1
        var c = ""                  // класс
        var l: [[String]] = []      // уроки: день, номер, предмет, преподаватель, кабинет, неделя
        var b: [[Int]] = []         // звонки: номер, начало, конец
        var r: [[String]] = []      // замены: дата, номер, отмена, предмет, преподаватель, кабинет
        var d: [[String]] = []      // каникулы: с, по, название
        var a = 0                   // чётные / нечётные недели
        var s = 0                   // поменять чётность
        var t = 0                   // тема
        var e = 1                   // смайлики
        var g = 1                   // фон
    }

    private static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }

    private static func key(_ d: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d%02d%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func date(_ s: String) -> Date? {
        guard s.count == 8, let n = Int(s) else { return nil }
        return cal.date(from: DateComponents(year: n / 10000, month: (n / 100) % 100, day: n % 100))
    }

    static func encode(_ data: PlannerData) -> String {
        var c = Compact()
        c.c = data.className
        c.l = data.lessons.map { ["\($0.weekday)", "\($0.number)", $0.subject, $0.teacher, $0.room, "\($0.week.rawValue)"] }
        c.b = data.bells.map { [$0.number, $0.startMinutes, $0.endMinutes] }
        let from = cal.startOfDay(for: Date()).addingTimeInterval(-86_400)
        c.r = data.replacements.filter { $0.date >= from }.map {
            [key($0.date), "\($0.number)", $0.cancelled ? "1" : "0", $0.subject ?? "", $0.teacher ?? "", $0.room ?? ""]
        }
        c.d = data.daysOff.filter { $0.end >= from }.map { [key($0.start), key($0.end), $0.title] }
        c.a = data.alternatingWeeks ? 1 : 0
        c.s = data.swapParity ? 1 : 0
        c.t = data.theme.rawValue
        c.e = data.showEmoji ? 1 : 0
        c.g = data.background.rawValue
        guard let json = try? JSONEncoder().encode(c),
              let packed = try? (json as NSData).compressed(using: .zlib) else { return "" }
        return "SP1:" + (packed as Data).base64EncodedString()
    }

    static func decode(_ code: String) -> PlannerData? {
        let t = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix("SP1:"),
              let raw = Data(base64Encoded: String(t.dropFirst(4)), options: [.ignoreUnknownCharacters]),
              let unpacked = try? (raw as NSData).decompressed(using: .zlib),
              let c = try? JSONDecoder().decode(Compact.self, from: unpacked as Data) else { return nil }
        var d = PlannerData()
        d.className = c.c
        d.lessons = c.l.compactMap { r in
            guard r.count >= 6, let wd = Int(r[0]), let n = Int(r[1]) else { return nil }
            return Lesson(weekday: wd, number: n, subject: r[2], teacher: r[3], room: r[4],
                          week: WeekParity(rawValue: Int(r[5]) ?? 0) ?? .both)
        }
        d.bells = c.b.compactMap { r in
            r.count >= 3 ? Bell(number: r[0], startMinutes: r[1], endMinutes: r[2]) : nil
        }
        if d.bells.isEmpty { d.bells = Bell.defaults }
        d.replacements = c.r.compactMap { r in
            guard r.count >= 6, let dt = date(r[0]), let n = Int(r[1]) else { return nil }
            return Replacement(date: dt, number: n, cancelled: r[2] == "1",
                               subject: r[3].isEmpty ? nil : r[3],
                               teacher: r[4].isEmpty ? nil : r[4],
                               room: r[5].isEmpty ? nil : r[5])
        }
        d.daysOff = c.d.compactMap { r in
            guard r.count >= 3, let s = date(r[0]), let e = date(r[1]) else { return nil }
            return DayOff(start: s, end: e, title: r[2])
        }
        d.alternatingWeeks = c.a == 1
        d.swapParity = c.s == 1
        d.theme = AppTheme(rawValue: c.t) ?? .system
        d.showEmoji = c.e == 1
        d.background = AppBackground(rawValue: c.g) ?? .aurora
        d.manualMode = true
        return d
    }
}

// MARK: - Цвета предметов (стабильные между запусками и между приложением и виджетом)

enum Palette {
    static let colors: [Color] = [
        Color(red: 0.20, green: 0.45, blue: 0.95), Color(red: 0.95, green: 0.55, blue: 0.15),
        Color(red: 0.20, green: 0.68, blue: 0.40), Color(red: 0.60, green: 0.35, blue: 0.85),
        Color(red: 0.92, green: 0.30, blue: 0.50), Color(red: 0.10, green: 0.62, blue: 0.68),
        Color(red: 0.38, green: 0.36, blue: 0.85), Color(red: 0.85, green: 0.28, blue: 0.25),
        Color(red: 0.45, green: 0.62, blue: 0.20), Color(red: 0.60, green: 0.45, blue: 0.30)
    ]
    static func color(for subject: String) -> Color {
        var h: UInt32 = 5381
        for u in subject.lowercased().unicodeScalars { h = h &* 33 &+ u.value }
        return colors[Int(h % UInt32(colors.count))]
    }
}

extension Phase {
    /// Цвет карточки статуса (в приложении и в виджете).
    var accentColor: Color {
        switch self {
        case .lesson(let cur, _):
            return Palette.color(for: cur.subject)
        case .breakTime(_, let beforeSchool):
            return beforeSchool ? Color(red: 0.35, green: 0.34, blue: 0.84) : Color(red: 0.10, green: 0.62, blue: 0.55)
        case .finished, .noLessons:
            return Color(red: 0.36, green: 0.40, blue: 0.48)
        }
    }
}

// MARK: - Смайлики предметов

enum SubjectIcon {
    // Порядок важен: более специфичные названия идут раньше («физкультура» раньше «физики»).
    private static let table: [(String, [String])] = [
        ("🏃", ["физкульт", "физ-ра", "физра", "физическая культура", "физ.культ", "физ. культ", "спорт"]),
        ("📐", ["геометр"]),
        ("➗", ["математ", "алгебр", "матан"]),
        ("📊", ["статист", "вероятн"]),
        ("📖", ["литератур", "чтени"]),
        ("✏️", ["русск", "родной яз", "родная лит"]),
        ("🇬🇧", ["англ", "english"]),
        ("🇩🇪", ["немец"]),
        ("🇫🇷", ["француз"]),
        ("🇪🇸", ["испанск"]),
        ("🇨🇳", ["китайск"]),
        ("🌍", ["иностр"]),
        ("⚛️", ["физик"]),
        ("🧪", ["хими"]),
        ("🧬", ["биолог"]),
        ("🗺️", ["географ"]),
        ("🏛️", ["истори"]),
        ("👥", ["обществ"]),
        ("⚖️", ["право", "правов"]),
        ("💰", ["экономик", "финанс"]),
        ("💻", ["информат", "икт", "программир"]),
        ("🎨", ["изо", "изобраз", "рисован", "искусств", "мхк"]),
        ("🎵", ["музык", "пение"]),
        ("🛠️", ["технолог", "труд"]),
        ("🛡️", ["обж", "обзр", "безопасност"]),
        ("🔭", ["астроном"]),
        ("♟️", ["шахмат"]),
        ("🏫", ["классный час", "кл. час", "кл.час", "разговоры о важном", "внеурочн"])
    ]

    static func emoji(for subject: String) -> String {
        let s = subject.lowercased()
        for (emoji, keys) in table {
            for k in keys where s.contains(k) { return emoji }
        }
        return "📘"
    }
}

/// Название предмета со смайликом (если включено).
func titled(_ subject: String, emoji: Bool) -> String {
    emoji ? SubjectIcon.emoji(for: subject) + " " + subject : subject
}

extension Date {
    private static let hmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
    var hm: String { Date.hmFormatter.string(from: self) }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
