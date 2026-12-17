import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum LibrarySection: CaseIterable {
    case all, task1, task2, history

    var title: String {
        switch self {
        case .all: "题库"
        case .task1: "小作文"
        case .task2: "大作文"
        case .history: "练习记录"
        }
    }

    var icon: String {
        switch self {
        case .all: "books.vertical"
        case .task1: TaskKind.task1.symbol
        case .task2: TaskKind.task2.symbol
        case .history: "clock.arrow.circlepath"
        }
    }

    var task: TaskKind? {
        switch self {
        case .task1: .task1
        case .task2: .task2
        case .all, .history: nil
        }
    }
}

struct LibraryScreen: View {
    @ObservedObject var store: DeskStore
    @Binding var section: LibrarySection
    @Binding var search: String
    let add: (TaskKind) -> Void
    let edit: (Question) -> Void
    let mock: () -> Void
    let start: (Question) -> Void
    let open: (UUID) -> Void

    private var questions: [Question] {
        store.data.questions.filter { section.task == nil || $0.kind == section.task }
    }

    private var results: [Question] {
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return questions }
        return questions.filter { question in
            question.displayTitle.localizedStandardContains(term)
                || question.prompt.localizedStandardContains(term)
                || question.pictures.contains { $0.name.localizedStandardContains(term) }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(alignment: .leading, spacing: 22) {
                heading
                    .padding(.top, 34)
                    .padding(.horizontal, 34)

                if section != .history, let active = store.activePractice {
                    resumeBanner(active)
                        .padding(.horizontal, 34)
                }

                if section == .history {
                    history
                } else if questions.isEmpty {
                    emptyLibrary
                } else {
                    questionList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(DeskColor.canvas)
        }
        .foregroundStyle(DeskColor.ink)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.split.2x1")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 39, height: 39)
                    .foregroundStyle(DeskColor.onAccent)
                    .background(DeskColor.accent, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Writing Desk")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("雅思学术类写作")
                        .font(.system(size: 11))
                        .foregroundStyle(DeskColor.sidebarText)
                }
            }
            .padding(.horizontal, 6)

            VStack(spacing: 5) {
                ForEach(LibrarySection.allCases, id: \.self) { item in
                    Button {
                        section = item
                        search = ""
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: item.icon)
                                .frame(width: 20)
                                .accessibilityHidden(true)
                            Text(item.title)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 39)
                        .contentShape(Rectangle())
                        .background(section == item ? Color.white.opacity(0.13) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .overlay(alignment: .leading) {
                            if section == item {
                                Capsule()
                                    .fill(DeskColor.sidebarAccent)
                                    .frame(width: 3, height: 17)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                    .font(.system(size: 13, weight: section == item ? .semibold : .medium))
                    .foregroundStyle(section == item ? .white : DeskColor.sidebarText)
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(section == item ? .isSelected : [])
                    .accessibilityRemoveTraits(section == item ? [] : .isSelected)
                }
            }

            Spacer()

            Label("仅保存在这台 Mac", systemImage: "lock")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DeskColor.sidebarText)
                .padding(.horizontal, 8)
        }
        .padding(.horizontal, 15)
        .padding(.top, 26)
        .padding(.bottom, 23)
        .frame(width: 209)
        .frame(maxHeight: .infinity)
        .background(DeskColor.sidebar)
    }

    private var heading: some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 5) {
                Text(section.title)
                    .font(.system(size: 34, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(section == .history ? "\(store.data.practices.count) 场练习" : "\(questions.count) 道已保存题目")
                    .font(.system(size: 13))
                    .foregroundStyle(DeskColor.muted)
            }
            Spacer()
            if section != .history {
                Button(action: mock) { Label("60 分钟模考", systemImage: "timer") }
                    .buttonStyle(DeskButton())
                Button {
                    add(section.task ?? .task1)
                } label: {
                    Label("新建题目", systemImage: "plus")
                }
                .buttonStyle(DeskButton(appearance: .primary))
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    private func resumeBanner(_ practice: Practice) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(DeskColor.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("正在计时")
                    .font(.system(size: 13, weight: .semibold))
                Text(practice.isMock ? practice.chineseName : practice.responses[0].question.displayTitle)
                    .font(.system(size: 12))
                    .foregroundStyle(DeskColor.muted)
                    .lineLimit(1)
            }
            Spacer()
            ClockDisplay(practice: practice)
            Button("继续练习") { open(practice.id) }
                .buttonStyle(DeskButton(appearance: .primary))
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(DeskColor.tinted, in: RoundedRectangle(cornerRadius: 10))
    }

    private var emptyLibrary: some View {
        VStack(alignment: .leading, spacing: 17) {
            VStack(alignment: .leading, spacing: 6) {
                Text("添加你的第一道\(section.task?.chineseName ?? "")题")
                    .font(.system(size: 22, weight: .semibold))
                Text("保存后，从题库选题即可开始计时练习。")
                    .font(.system(size: 14))
                    .foregroundStyle(DeskColor.muted)
            }
            HStack(alignment: .top, spacing: 14) {
                ForEach(section.task.map { [$0] } ?? TaskKind.allCases) { kind in
                    Button {
                        add(kind)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            TaskIcon(kind: kind, size: 45)
                            Text("添加\(kind.chineseName)")
                                .font(.system(size: 16, weight: .semibold))
                            Text(kind == .task1 ? "输入题干，或导入图表截图" : "输入或粘贴大作文题干")
                                .font(.system(size: 12))
                                .foregroundStyle(DeskColor.muted)
                            HStack {
                                Text("\(kind.name)  ·  \(kind.minutes) 分钟")
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(DeskColor.accent)
                            .padding(.top, 8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .modifier(SurfaceBorder())
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("添加\(kind.chineseName)")
                }
            }
        }
        .frame(maxWidth: 760, alignment: .leading)
        .padding(.top, 16)
        .padding(.horizontal, 34)
    }

    private var questionList: some View {
        VStack(spacing: 13) {
            HStack(spacing: 10) {
                HStack(spacing: 9) {
                    Image(systemName: "magnifyingglass")
                        .accessibilityHidden(true)
                    TextField("搜索题干、标题或图片名", text: $search)
                        .textFieldStyle(.plain)
                        .foregroundStyle(DeskColor.ink)
                    if !search.isEmpty {
                        Button {
                            search = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }
                }
                .font(.system(size: 13))
                .foregroundStyle(DeskColor.muted)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .frame(maxWidth: 330)
                .modifier(SurfaceBorder(radius: 8))
                Spacer()
                if !search.isEmpty {
                    Text("\(results.count) 个结果")
                        .font(.system(size: 12))
                        .foregroundStyle(DeskColor.muted)
                }
            }
            .padding(.horizontal, 34)

            if results.isEmpty {
                Text("没有符合条件的题目")
                    .font(.system(size: 14))
                    .foregroundStyle(DeskColor.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(results) { question in
                            questionRow(question)
                        }
                    }
                    .padding(.horizontal, 34)
                    .padding(.bottom, 30)
                }
            }
        }
    }

    private func questionRow(_ question: Question) -> some View {
        HStack(spacing: 13) {
            if let picture = question.pictures.first, let image = store.preview(picture, pixels: 160) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(5)
                    .frame(width: 52, height: 51)
                    .background(.white, in: RoundedRectangle(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(DeskColor.line) }
                    .accessibilityHidden(true)
            } else {
                TaskIcon(kind: question.kind, size: 51)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("\(question.kind.name)  ·  \(question.kind.chineseName)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DeskColor.accent)
                Text(verbatim: question.displayTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if !question.prompt.isEmpty {
                    Text(verbatim: question.prompt)
                        .font(.system(size: 12))
                        .foregroundStyle(DeskColor.muted)
                        .lineLimit(1)
                } else {
                    Label("\(question.pictures.count) 张图片", systemImage: "photo")
                        .font(.system(size: 12))
                        .foregroundStyle(DeskColor.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("编辑") { edit(question) }
                .buttonStyle(DeskButton(appearance: .quiet))
                .help("编辑 \(question.displayTitle)")
            Button { start(question) } label: {
                Label("开始练习", systemImage: "arrow.right")
            }
            .buttonStyle(DeskButton())
            .help("练习 \(question.displayTitle)")
        }
        .padding(15)
        .modifier(SurfaceBorder())
    }

    private var history: some View {
        Group {
            if store.data.practices.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 26))
                        .foregroundStyle(DeskColor.accent)
                    Text("暂无练习记录")
                        .font(.system(size: 20, weight: .semibold))
                    Text("开始练习后，可在这里继续作答或回看已交卷的答案。")
                        .font(.system(size: 13))
                        .foregroundStyle(DeskColor.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 9) {
                        ForEach(store.data.practices) { practice in
                            historyRow(practice)
                        }
                    }
                    .padding(.horizontal, 34)
                    .padding(.bottom, 30)
                }
            }
        }
    }

    private func historyRow(_ practice: Practice) -> some View {
        HStack(spacing: 13) {
            Image(systemName: practice.isMock ? "rectangle.split.2x1" : practice.responses[0].question.kind.symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(DeskColor.accent)
                .frame(width: 48, height: 48)
                .background(DeskColor.tinted, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text("\(practice.chineseName)  ·  \(practice.submission?.chineseName ?? "正在计时")")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(DeskColor.accent)
                Text(verbatim: practice.responses.map { $0.question.displayTitle }.joined(separator: "  /  "))
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 12) {
                    Text(practice.startedAt.formatted(date: .abbreviated, time: .shortened))
                    ForEach(practice.responses, id: \.question.id) { response in
                        Text("\(response.question.kind.name) · \(response.wordCount) 词")
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(DeskColor.muted)
            }
            Spacer()
            if !practice.isFinished { ClockDisplay(practice: practice) }
            Button(practice.isFinished ? "查看答案" : "继续练习") { open(practice.id) }
                .buttonStyle(DeskButton())
        }
        .padding(15)
        .modifier(SurfaceBorder())
    }
}

struct QuestionEditor: View {
    @Environment(\.dismiss) private var dismiss
    let store: DeskStore
    let original: Question?
    let didSave: (TaskKind) -> Void
    @State private var kind: TaskKind
    @State private var title: String
    @State private var prompt: String
    @State private var existing: [Picture]
    @State private var additions: [NewPicture] = []
    @State private var importing = false
    @State private var error: String?

    init(store: DeskStore, question: Question?, defaultKind: TaskKind, didSave: @escaping (TaskKind) -> Void) {
        self.store = store
        original = question
        self.didSave = didSave
        _kind = State(initialValue: question?.kind ?? defaultKind)
        _title = State(initialValue: question?.title ?? "")
        _prompt = State(initialValue: question?.prompt ?? "")
        _existing = State(initialValue: question?.pictures ?? [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(original == nil ? "新建题目" : "编辑题目")
                    .font(.system(size: 24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if original == nil {
                    Picker("题型", selection: $kind) {
                        ForEach(TaskKind.allCases) { task in
                            Text("\(task.name) · \(task.chineseName)").tag(task)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 245)
                } else {
                    Text("\(kind.name) · \(kind.chineseName)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DeskColor.accent)
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 20)
            Divider()
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("标题（可选）")
                        .font(.system(size: 13, weight: .semibold))
                    TextField("方便在题库里找到这道题", text: $title)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .modifier(SurfaceBorder(radius: 8))
                        .accessibilityLabel("标题")
                }
                VStack(alignment: .leading, spacing: 7) {
                    Text("题干")
                        .font(.system(size: 13, weight: .semibold))
                    ZStack(alignment: .topLeading) {
                        if prompt.isEmpty {
                            Text(kind == .task1 ? "输入或粘贴题干，也可以只保存图片。" : "输入或粘贴大作文英文题干。")
                                .foregroundStyle(DeskColor.muted)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 11)
                                .accessibilityHidden(true)
                                .allowsHitTesting(false)
                        }
                        PlainEditor(text: $prompt, fontSize: 14, inset: NSSize(width: 12, height: 11), label: "题干")
                    }
                    .frame(minHeight: 145)
                    .modifier(SurfaceBorder(radius: 8))
                }
                if kind == .task1 {
                    pictureControls
                }
                if let error {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundStyle(DeskColor.warning)
                        .lineLimit(3)
                }
            }
            .padding(26)
            Divider()
            HStack(spacing: 9) {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(DeskButton())
                    .keyboardShortcut(.cancelAction)
                Button("保存题目", action: save)
                    .buttonStyle(DeskButton(appearance: .primary))
                    .keyboardShortcut(.defaultAction)
                    .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                              && (kind == .task2 || (existing.isEmpty && additions.isEmpty)))
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
        }
        .frame(width: 650, height: kind == .task1 ? 568 : 455)
        .foregroundStyle(DeskColor.ink)
        .background(DeskColor.canvas)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
            do { appendFiles(try result.get()) }
            catch { self.error = error.localizedDescription }
        }
    }

    private var pictureControls: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text("题目图片")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button { importing = true } label: { Label("选择图片…", systemImage: "photo") }
                    .buttonStyle(DeskButton())
                Button { pastePictures() } label: { Label("粘贴图片", systemImage: "clipboard") }
                    .buttonStyle(DeskButton())
            }
            if existing.isEmpty && additions.isEmpty {
                Text("可以添加多张图表、地图或流程图。")
                    .font(.system(size: 12))
                    .foregroundStyle(DeskColor.muted)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 9) {
                        ForEach(existing) { picture in
                            pictureTile(picture, image: store.preview(picture, pixels: 190)) {
                                existing.removeAll { $0.id == picture.id }
                            }
                        }
                        ForEach(additions) { addition in
                            pictureTile(addition.picture, image: addition.thumbnail) {
                                additions.removeAll { $0.id == addition.id }
                            }
                        }
                    }
                }
                .frame(height: 77)
            }
        }
    }

    private func pictureTile(_ picture: Picture, image: NSImage?, remove: @escaping () -> Void) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if let image {
                    Image(nsImage: image).resizable().scaledToFit()
                } else {
                    Image(systemName: "photo")
                }
            }
            .padding(6)
            .frame(width: 112, height: 75)
            .modifier(SurfaceBorder(radius: 7))
            .accessibilityLabel(picture.name)
            Button(action: remove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, DeskColor.sidebar)
                    .padding(5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("移除 \(picture.name)")
        }
    }

    private func appendFiles(_ urls: [URL]) {
        error = nil
        var failed: [String] = []
        for url in urls {
            do { additions.append(try NewPicture(url: url)) }
            catch { failed.append(url.lastPathComponent) }
        }
        if !failed.isEmpty {
            error = "无法导入 \(failed.joined(separator: "、"))。"
        }
    }

    private func pastePictures() {
        let board = NSPasteboard.general
        if let bytes = board.data(forType: .png) ?? board.data(forType: .tiff) {
            do {
                additions.append(try NewPicture(name: "剪贴板图片", bytes: bytes))
                error = nil
            } catch {
                self.error = error.localizedDescription
            }
        } else if let urls = board.readObjects(forClasses: [NSURL.self],
                                               options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            appendFiles(urls)
        } else {
            error = "剪贴板里没有可用的图片。"
        }
    }

    private func save() {
        let pictures = kind == .task1 ? existing + additions.map(\.picture) : []
        var question = Question(kind: kind, title: title, prompt: prompt, pictures: pictures)
        if let original { question.id = original.id }
        do {
            try store.save(question, additions: kind == .task1 ? additions : [])
            didSave(kind)
            dismiss()
        } catch {
            self.error = "保存失败。\(error.localizedDescription)"
        }
    }
}

struct MockSetup: View {
    @Environment(\.dismiss) private var dismiss
    let questions: [Question]
    let start: ([Question]) -> Void
    @State private var first: UUID?
    @State private var second: UUID?

    init(questions: [Question], start: @escaping ([Question]) -> Void) {
        self.questions = questions
        self.start = start
        _first = State(initialValue: questions.first { $0.kind == .task1 }?.id)
        _second = State(initialValue: questions.first { $0.kind == .task2 }?.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("60 分钟模考")
                    .font(.system(size: 24, weight: .semibold))
                Text("从题库各选一道题。两题共用倒计时，期间可来回切换。")
                    .font(.system(size: 13))
                    .foregroundStyle(DeskColor.muted)
            }
            choice(.task1, selection: $first)
            choice(.task2, selection: $second)
            if first == nil || second == nil {
                Text("请先在题库中保存至少一道小作文和一道大作文。")
                    .font(.system(size: 12))
                    .foregroundStyle(DeskColor.muted)
            }
            HStack(spacing: 9) {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(DeskButton())
                    .keyboardShortcut(.cancelAction)
                Button("开始模考") {
                    let pair = questions.filter { $0.id == first || $0.id == second }
                    if pair.count == 2 { start(pair) }
                }
                .buttonStyle(DeskButton(appearance: .primary))
                .keyboardShortcut(.defaultAction)
                .disabled(first == nil || second == nil)
            }
            .padding(.top, 5)
        }
        .padding(25)
        .frame(width: 520)
        .foregroundStyle(DeskColor.ink)
        .background(DeskColor.canvas)
    }

    private func choice(_ kind: TaskKind, selection: Binding<UUID?>) -> some View {
        let options = questions.filter { $0.kind == kind }
        return HStack(spacing: 12) {
            TaskIcon(kind: kind)
            VStack(alignment: .leading, spacing: 4) {
                Text("\(kind.name) · \(kind.chineseName)")
                    .font(.system(size: 13, weight: .semibold))
                Picker(kind.chineseName, selection: selection) {
                    if options.isEmpty {
                        Text("题库里还没有\(kind.chineseName)").tag(nil as UUID?)
                    }
                    ForEach(options) { question in
                        Text(verbatim: question.displayTitle).tag(Optional(question.id))
                    }
                }
                .labelsHidden()
                .disabled(options.isEmpty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .modifier(SurfaceBorder())
    }
}
