import AppKit
import Combine
import SwiftUI

@main
struct WritingDeskApp: App {
    @StateObject private var store = DeskStore()

    var body: some Scene {
        Window("Writing Desk", id: "writing-desk") {
            DeskWindow(store: store)
                .frame(minWidth: 905, minHeight: 605)
                .tint(DeskColor.accent)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 1120, height: 720)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

private enum DeskSheet: Identifiable {
    case add(TaskKind)
    case edit(Question)
    case mock

    var id: String {
        switch self {
        case .add(let kind): "add-\(kind.rawValue)"
        case .edit(let question): question.id.uuidString
        case .mock: "mock"
        }
    }
}

private struct DeskWindow: View {
    @ObservedObject var store: DeskStore
    @State private var section: LibrarySection = .all
    @State private var search = ""
    @State private var practiceID: UUID?
    @State private var sheet: DeskSheet?
    @State private var selectedMock: [Question]?
    @State private var pendingPractice: [Question]?
    @State private var confirmReplacement = false
    @State private var startError: String?
    @State private var showStartError = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            if let error = store.saveError {
                HStack(spacing: 10) {
                    Label("写入失败。\(error)", systemImage: "exclamationmark.triangle.fill")
                        .lineLimit(2)
                    Spacer()
                    Button("重试保存") { store.retrySave() }
                        .buttonStyle(DeskButton())
                }
                .font(.system(size: 12))
                .foregroundStyle(DeskColor.warning)
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
                .background(DeskColor.warningBackground)
            }

            if let error = store.readError {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 28))
                        .foregroundStyle(DeskColor.warning)
                    Text("无法读取本地题库")
                        .font(.system(size: 24, weight: .semibold))
                    Text(error)
                        .foregroundStyle(DeskColor.muted)
                    HStack {
                        Button("在 Finder 中显示") { NSWorkspace.shared.activateFileViewerSelecting([store.directory]) }
                            .buttonStyle(DeskButton())
                        Button("重新读取") { store.load() }
                            .buttonStyle(DeskButton(appearance: .primary))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(DeskColor.canvas)
            } else if let practiceID, let practice = store.practice(id: practiceID) {
                PracticeScreen(store: store, practice: practice) {
                    if practice.isFinished { section = .history }
                    self.practiceID = nil
                }
            } else {
                LibraryScreen(
                    store: store,
                    section: $section,
                    search: $search,
                    add: { sheet = .add($0) },
                    edit: { sheet = .edit($0) },
                    mock: { sheet = .mock },
                    start: { requestStart([$0]) },
                    open: { practiceID = $0 }
                )
            }
        }
        .onReceive(ticker) { store.expireIfNeeded(at: $0) }
        .sheet(item: $sheet, onDismiss: startSelectedMock) { item in
            switch item {
            case .add(let kind):
                QuestionEditor(store: store, question: nil, defaultKind: kind, didSave: revealSaved)
            case .edit(let question):
                QuestionEditor(store: store, question: question, defaultKind: question.kind, didSave: revealSaved)
            case .mock:
                MockSetup(questions: store.data.questions) { selected in
                    selectedMock = selected
                    sheet = nil
                }
            }
        }
        .alert("已有练习正在计时", isPresented: $confirmReplacement) {
            Button("取消", role: .cancel) { pendingPractice = nil }
            Button("继续当前练习") {
                store.expireIfNeeded()
                practiceID = store.data.practices.first?.id
                pendingPractice = nil
            }
            Button("交卷并开始新练习") {
                if let pendingPractice { begin(pendingPractice, replacing: true) }
                pendingPractice = nil
            }
        } message: {
            Text("开始新练习前，可以交卷保存当前答案。")
        }
        .alert("无法开始练习", isPresented: $showStartError) {
            Button("好", role: .cancel) {}
        } message: {
            Text(startError ?? "")
        }
    }

    private func revealSaved(_ kind: TaskKind) {
        search = ""
        if section.task != nil { section = kind == .task1 ? .task1 : .task2 }
    }

    private func startSelectedMock() {
        guard let selectedMock else { return }
        self.selectedMock = nil
        requestStart(selectedMock)
    }

    private func requestStart(_ questions: [Question]) {
        store.expireIfNeeded()
        if let active = store.activePractice {
            if Set(active.responses.map(\.question.id)) == Set(questions.map(\.id)) {
                practiceID = active.id
            } else {
                pendingPractice = questions
                confirmReplacement = true
            }
        } else {
            begin(questions)
        }
    }

    private func begin(_ questions: [Question], replacing: Bool = false) {
        do {
            practiceID = try store.begin(questions, replacing: replacing)
        } catch {
            startError = error.localizedDescription
            showStartError = true
        }
    }
}
