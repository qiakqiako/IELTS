import AppKit
import Combine
import Foundation
import ImageIO

enum TaskKind: Int, Codable, CaseIterable, Identifiable {
    case task1 = 1
    case task2 = 2

    var id: Int { rawValue }
    var name: String { "Task \(rawValue)" }
    var chineseName: String { self == .task1 ? "小作文" : "大作文" }
    var symbol: String { self == .task1 ? "chart.bar.xaxis" : "doc.plaintext" }
    var minutes: Int { self == .task1 ? 20 : 40 }
    var minimumWords: Int { self == .task1 ? 150 : 250 }
}

struct Picture: Codable, Identifiable, Equatable {
    var id = UUID()
    let name: String

    var filename: String { id.uuidString }
}

struct NewPicture: Identifiable {
    let picture: Picture
    let bytes: Data
    let thumbnail: NSImage

    var id: UUID { picture.id }

    init(name: String, bytes: Data) throws {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let thumbnail = DeskImages.thumbnail(source: source, pixels: 190) else {
            throw DeskError.invalidImage(name)
        }
        self.picture = Picture(name: name)
        self.bytes = bytes
        self.thumbnail = thumbnail
    }

    init(url: URL) throws {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        try self.init(name: url.lastPathComponent, bytes: Data(contentsOf: url))
    }
}

enum DeskImages {
    static func thumbnail(source: CGImageSource, pixels: Int) -> NSImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}

struct Question: Codable, Identifiable {
    var id = UUID()
    var kind: TaskKind
    var title: String
    var prompt: String
    var pictures: [Picture]
    var updatedAt = Date()

    var displayTitle: String {
        if !title.isEmpty { return title }
        if let firstLine = prompt.split(whereSeparator: \.isNewline).first {
            let line = firstLine.trimmingCharacters(in: .whitespaces)
            return line.count > 55 ? String(line.prefix(55)) + "…" : line
        }
        if let picture = pictures.first, !picture.name.isEmpty {
            return (picture.name as NSString).deletingPathExtension
        }
        return "\(kind.chineseName) \(kind.name)"
    }
}

enum WordCount {
    private static let pattern = try! NSRegularExpression(
        pattern: #"[\p{N}]+(?:[.,][\p{N}]+)+|[\p{L}\p{N}][\p{L}\p{M}\p{N}]*(?:['’‐‑-][\p{L}\p{N}][\p{L}\p{M}\p{N}]*)*"#
    )

    static func count(_ text: String) -> Int {
        pattern.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
    }
}

struct Response: Codable {
    let question: Question
    var text = ""

    var wordCount: Int { WordCount.count(text) }
}

enum Submission: String, Codable {
    case manual
    case expired

    var chineseName: String { self == .manual ? "已交卷" : "时间到" }
    var englishName: String { self == .manual ? "Submitted" : "Time is up" }
}

struct Practice: Codable, Identifiable {
    var id = UUID()
    let startedAt: Date
    let deadline: Date
    var responses: [Response]
    var selectedTask = 0
    var submission: Submission?
    var submittedAt: Date?

    var isMock: Bool { responses.count == 2 }
    var isFinished: Bool { submission != nil }
    var chineseName: String { isMock ? "双题模考" : responses[0].question.kind.chineseName + "练习" }
    var englishName: String { isMock ? "60-minute mock test" : responses[0].question.kind.name + " practice" }

    func secondsRemaining(at date: Date) -> Int {
        let remaining = deadline.timeIntervalSince(max(startedAt, date))
        return max(0, Int(ceil(remaining)))
    }

    mutating func finish(at date: Date) {
        submission = date >= deadline ? .expired : .manual
        submittedAt = max(startedAt, min(deadline, date))
    }
}

struct DeskData: Codable {
    var questions: [Question] = []
    var practices: [Practice] = []
}

enum DeskError: LocalizedError {
    case invalidImage(String)
    case missingPrompt
    case invalidSelection
    case activePractice
    case unavailableLibrary

    var errorDescription: String? {
        switch self {
        case .invalidImage(let name): return "无法读取图片「\(name)」。"
        case .missingPrompt: return "请输入题干，或为小作文添加图片。"
        case .invalidSelection: return "请选择要练习的题目。"
        case .activePractice: return "还有一场练习正在计时。"
        case .unavailableLibrary: return "无法读取本地题库。"
        }
    }
}

@MainActor
final class DeskStore: ObservableObject {
    @Published private(set) var data = DeskData()
    @Published private(set) var readError: String?
    @Published private(set) var saveError: String?

    let directory: URL
    private let files = FileManager.default
    private let imageCache = NSCache<NSString, NSImage>()

    private var indexURL: URL { directory.appendingPathComponent("library.json") }
    private var picturesURL: URL { directory.appendingPathComponent("Pictures", isDirectory: true) }

    var activePractice: Practice? { data.practices.first { !$0.isFinished } }

    init(directory: URL? = nil) {
        let defaultDirectory = URL.applicationSupportDirectory.appendingPathComponent("WritingDesk", isDirectory: true)
        let override = ProcessInfo.processInfo.environment["WRITING_DESK_DATA_DIR"]
        self.directory = directory ?? override.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? defaultDirectory
        imageCache.totalCostLimit = 48 * 1_024 * 1_024
        load()
    }

    func load() {
        do {
            let saved = try JSONDecoder().decode(DeskData.self, from: Data(contentsOf: indexURL))
            guard saved.practices.allSatisfy({ validSelection($0.responses.map(\.question)) &&
                $0.responses.indices.contains($0.selectedTask) && $0.startedAt < $0.deadline }) else {
                throw DeskError.unavailableLibrary
            }
            data = saved
            readError = nil
            expireIfNeeded()
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            data = DeskData()
            readError = nil
        } catch {
            readError = error.localizedDescription
        }
    }

    func practice(id: UUID) -> Practice? {
        data.practices.first { $0.id == id }
    }

    func preview(_ picture: Picture, pixels: Int) -> NSImage? {
        let key = "\(picture.id)-\(pixels)" as NSString
        if let image = imageCache.object(forKey: key) { return image }
        let url = picturesURL.appendingPathComponent(picture.filename)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = DeskImages.thumbnail(source: source, pixels: pixels) else { return nil }
        imageCache.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height) * 4)
        return image
    }

    func save(_ draft: Question, additions: [NewPicture]) throws {
        var question = draft
        question.title = question.title.trimmingCharacters(in: .whitespacesAndNewlines)
        question.prompt = question.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.prompt.isEmpty || (question.kind == .task1 && !question.pictures.isEmpty) else {
            throw DeskError.missingPrompt
        }
        question.updatedAt = Date()

        var next = data
        let previous = next.questions.first { $0.id == question.id }
        next.questions.removeAll { $0.id == question.id }
        next.questions.insert(question, at: 0)

        var copied: [URL] = []
        do {
            if !additions.isEmpty {
                try files.createDirectory(at: picturesURL, withIntermediateDirectories: true)
            }
            for image in additions {
                let destination = picturesURL.appendingPathComponent(image.picture.filename)
                try image.bytes.write(to: destination, options: .atomic)
                copied.append(destination)
            }
            try commit(next)
        } catch {
            for url in copied { try? files.removeItem(at: url) }
            throw error
        }

        if let previous {
            let used = Set(next.questions.flatMap(\.pictures).map(\.id))
                .union(next.practices.flatMap(\.responses).flatMap { $0.question.pictures }.map(\.id))
            for image in previous.pictures where !used.contains(image.id) {
                try? files.removeItem(at: picturesURL.appendingPathComponent(image.filename))
            }
        }
    }

    func begin(_ questions: [Question], replacing: Bool = false, now: Date = Date()) throws -> UUID {
        let ordered = questions.sorted { $0.kind.rawValue < $1.kind.rawValue }
        guard validSelection(ordered) else { throw DeskError.invalidSelection }
        var next = data
        if let existing = next.practices.firstIndex(where: { !$0.isFinished }) {
            guard next.practices[existing].deadline <= now || replacing else {
                throw DeskError.activePractice
            }
            next.practices[existing].finish(at: now)
        }
        let duration = ordered.reduce(0) { $0 + $1.kind.minutes * 60 }
        let practice = Practice(
            startedAt: now,
            deadline: now.addingTimeInterval(TimeInterval(duration)),
            responses: ordered.map { Response(question: $0) }
        )
        next.practices.insert(practice, at: 0)
        try commit(next)
        return practice.id
    }

    func record(_ text: String, practiceID: UUID, task: Int, now: Date = Date()) {
        guard let index = data.practices.firstIndex(where: { $0.id == practiceID }),
              !data.practices[index].isFinished,
              data.practices[index].responses.indices.contains(task) else { return }
        expireIfNeeded(at: now)
        guard !data.practices[index].isFinished, data.practices[index].responses[task].text != text else { return }
        var next = data
        next.practices[index].responses[task].text = text
        saveKeepingWork(next)
    }

    func choose(task: Int, practiceID: UUID) {
        guard let index = data.practices.firstIndex(where: { $0.id == practiceID }),
              data.practices[index].responses.indices.contains(task),
              data.practices[index].selectedTask != task else { return }
        var next = data
        next.practices[index].selectedTask = task
        saveKeepingWork(next)
    }

    func finish(_ id: UUID, at date: Date = Date()) {
        guard let index = data.practices.firstIndex(where: { $0.id == id && !$0.isFinished }) else { return }
        var next = data
        next.practices[index].finish(at: date)
        saveKeepingWork(next)
    }

    func expireIfNeeded(at date: Date = Date()) {
        if let active = activePractice, active.deadline <= date {
            finish(active.id, at: date)
        }
    }

    func retrySave() {
        saveKeepingWork(data)
    }

    private func validSelection(_ questions: [Question]) -> Bool {
        questions.count == 1 || questions.map(\.kind) == [.task1, .task2]
    }

    private func write(_ next: DeskData) throws {
        guard readError == nil else { throw DeskError.unavailableLibrary }
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(next).write(to: indexURL, options: .atomic)
    }

    private func commit(_ next: DeskData) throws {
        try write(next)
        data = next
        if saveError != nil { saveError = nil }
    }

    private func saveKeepingWork(_ next: DeskData) {
        data = next
        do {
            try write(next)
            if saveError != nil { saveError = nil }
        } catch {
            saveError = error.localizedDescription
        }
    }
}
