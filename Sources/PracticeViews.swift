import AppKit
import SwiftUI

struct PracticeScreen: View {
    @ObservedObject var store: DeskStore
    let practice: Practice
    let leave: () -> Void
    @State private var confirmFinish = false
    @State private var openPicture: Picture?

    private var response: Response { practice.responses[practice.selectedTask] }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(DeskColor.accent).frame(height: 2)
            GeometryReader { geometry in
                HSplitView {
                    questionPane
                        .id(response.question.id)
                        .frame(minWidth: 290, idealWidth: geometry.size.width * 0.43)
                    answerPane
                        .id(response.question.id)
                        .frame(minWidth: 390, idealWidth: geometry.size.width * 0.57)
                }
            }
            Rectangle().fill(DeskColor.line).frame(height: 1)
            taskBar
        }
        .foregroundStyle(DeskColor.ink)
        .background(DeskColor.surface)
        .alert("Finish this practice?", isPresented: $confirmFinish) {
            Button("Keep writing", role: .cancel) {}
            Button("Submit answers") { store.finish(practice.id) }
        } message: {
            Text("Your answers will be saved in your practice history.")
        }
        .sheet(item: $openPicture) { picture in
            PictureViewer(picture: picture, image: store.preview(picture, pixels: 5000))
        }
    }

    private var header: some View {
        HStack(spacing: 15) {
            Button(action: leave) {
                Label(practice.isFinished ? "History" : "Library", systemImage: "chevron.left")
            }
            .buttonStyle(DeskButton())
            .help(practice.isFinished ? "Return to practice history" : "Return to the library. The timer keeps running.")

            Rectangle().fill(DeskColor.line).frame(width: 1, height: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(practice.isFinished ? "Answer review" : "Academic Writing")
                    .font(.system(size: 19, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(practice.englishName)
                    .font(.system(size: 12))
                    .foregroundStyle(DeskColor.muted)
            }
            Spacer()
            if let submission = practice.submission {
                Label(submission.englishName, systemImage: submission == .manual ? "checkmark.circle" : "clock")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DeskColor.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(DeskColor.tinted, in: RoundedRectangle(cornerRadius: 8))
            } else {
                ClockDisplay(practice: practice, large: true)
                Button("Finish practice") { confirmFinish = true }
                    .buttonStyle(DeskButton(appearance: .primary))
            }
            Button {
                NSApp.keyWindow?.toggleFullScreen(nil)
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
            }
            .buttonStyle(DeskButton())
            .accessibilityLabel("Toggle full screen")
            .help("Toggle full screen")
        }
        .padding(.horizontal, 20)
        .frame(height: 69)
        .background(DeskColor.surface)
    }

    private var questionPane: some View {
        VStack(spacing: 0) {
            paneHeader("Question", icon: "doc.text")
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(response.question.kind.name)
                            .font(.system(size: 29, weight: .semibold))
                            .accessibilityAddTraits(.isHeader)
                        HStack(spacing: 11) {
                            Label("\(response.question.kind.minutes) min suggested", systemImage: "clock")
                            Label("\(response.question.kind.minimumWords) words minimum", systemImage: "text.alignleft")
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DeskColor.muted)
                    }
                    if !response.question.prompt.isEmpty {
                        Text(verbatim: response.question.prompt)
                            .font(.system(size: 17))
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }
                    ForEach(response.question.pictures) { picture in
                        if let image = store.preview(picture, pixels: 1000) {
                            Button {
                                openPicture = picture
                            } label: {
                                VStack(spacing: 0) {
                                    Image(nsImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 430)
                                        .frame(maxWidth: .infinity)
                                        .padding(9)
                                        .background(.white)
                                        .accessibilityHidden(true)
                                    Rectangle().fill(DeskColor.line).frame(height: 1)
                                    Label("Enlarge image", systemImage: "magnifyingglass")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(DeskColor.accent)
                                        .padding(.vertical, 8)
                                        .frame(maxWidth: .infinity)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .modifier(SurfaceBorder(radius: 8))
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Enlarge image, \(picture.name)")
                        } else {
                            Label("Image unavailable", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(DeskColor.warning)
                                .help(picture.name)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 23)
                .padding(.vertical, 22)
            }
        }
        .background(DeskColor.canvas)
    }

    private var answerPane: some View {
        let index = practice.selectedTask
        let practiceID = practice.id
        let words = response.wordCount
        let minimum = response.question.kind.minimumWords
        return VStack(spacing: 0) {
            paneHeader("Your answer", icon: "square.and.pencil")
            ZStack(alignment: .topLeading) {
                if response.text.isEmpty {
                    Text(practice.isFinished ? "No answer was submitted." : "Type your answer here…")
                        .font(.system(size: 16))
                        .foregroundStyle(DeskColor.muted)
                        .padding(.horizontal, 23)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                }
                PlainEditor(
                    text: Binding(
                        get: { store.practice(id: practiceID)?.responses[index].text ?? "" },
                        set: { store.record($0, practiceID: practiceID, task: index) }
                    ),
                    editable: !practice.isFinished,
                    fontSize: 17,
                    inset: NSSize(width: 23, height: 19),
                    label: "Answer editor"
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle().fill(DeskColor.line).frame(height: 1)
            HStack(spacing: 8) {
                Spacer()
                if words >= minimum {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DeskColor.accent)
                        .accessibilityLabel("Word minimum reached")
                }
                Text("\(words) \(words == 1 ? "word" : "words")")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                Text("·  \(minimum) minimum")
                    .font(.system(size: 12))
                    .foregroundStyle(DeskColor.muted)
            }
            .padding(.horizontal, 19)
            .frame(height: 39)
        }
        .background(DeskColor.surface)
    }

    private func paneHeader(_ title: String, icon: String) -> some View {
        VStack(spacing: 0) {
            Label(title, systemImage: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(DeskColor.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 21)
                .frame(height: 43)
                .accessibilityAddTraits(.isHeader)
            Rectangle().fill(DeskColor.line).frame(height: 1)
        }
        .background(DeskColor.surface)
    }

    private var taskBar: some View {
        HStack(spacing: 8) {
            ForEach(practice.responses.indices, id: \.self) { index in
                let current = index == practice.selectedTask
                let part = practice.responses[index]
                Button {
                    store.choose(task: index, practiceID: practice.id)
                } label: {
                    HStack(spacing: 7) {
                        Text(part.question.kind.name)
                        if part.wordCount > 0 {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .semibold))
                                .accessibilityLabel("Answer entered")
                        }
                    }
                    .padding(.horizontal, 13)
                    .frame(minHeight: 34)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(current ? DeskColor.onAccent : DeskColor.ink)
                .background(current ? DeskColor.accent : DeskColor.surface, in: RoundedRectangle(cornerRadius: 7))
                .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(DeskColor.line.opacity(current ? 0 : 1)) }
                .accessibilityAddTraits(current ? .isSelected : [])
                .accessibilityRemoveTraits(current ? [] : .isSelected)
            }
            Spacer()
            if store.saveError == nil {
                Label("Saved on this Mac", systemImage: "checkmark.circle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(DeskColor.muted)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 55)
        .background(DeskColor.canvas)
    }
}

struct PictureViewer: View {
    @Environment(\.dismiss) private var dismiss
    let picture: Picture
    let image: NSImage?
    @State private var zoom = 100

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Text(verbatim: picture.name)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Picker("Zoom", selection: $zoom) {
                    Text("Fit").tag(100)
                    Text("150%").tag(150)
                    Text("200%").tag(200)
                    Text("300%").tag(300)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 200)
                Button("Done") { dismiss() }
                    .buttonStyle(DeskButton(appearance: .primary))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 17)
            .frame(height: 55)
            Divider()
            if let image {
                GeometryReader { geometry in
                    let width = max(1, geometry.size.width - 32)
                    let height = max(1, geometry.size.height - 32)
                    let fit = min(width / image.size.width, height / image.size.height)
                    let scale = fit * CGFloat(zoom) / 100
                    ScrollView([.horizontal, .vertical]) {
                        Image(nsImage: image)
                            .resizable()
                            .frame(width: image.size.width * scale, height: image.size.height * scale)
                            .background(.white)
                            .padding(16)
                            .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                    }
                }
            } else {
                Text("Image unavailable")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 780, height: 560)
        .foregroundStyle(DeskColor.ink)
        .background(DeskColor.canvas)
    }
}
