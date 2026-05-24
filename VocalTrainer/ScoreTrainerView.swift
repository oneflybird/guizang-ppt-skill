import PhotosUI
import SwiftUI

enum PracticeMode: String, CaseIterable, Identifiable {
    case phrase = "分句"
    case full = "整谱"

    var id: String {
        rawValue
    }
}

struct ScoreTrainerView: View {
    @EnvironmentObject private var pitch: PitchTracker
    @EnvironmentObject private var piano: PianoSynth

    @StateObject private var recognizer = ScoreRecognizer()
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showCamera = false
    @State private var mode: PracticeMode = .phrase
    @State private var phraseIndex = 0
    @State private var noteIndex = 0
    @State private var autoAdvance = true
    @State private var noteResults: [UUID: PitchDirection] = [:]
    @State private var coachText = "选择音符后开始练唱"

    private var activeNotes: [VocalNote] {
        switch mode {
        case .phrase:
            guard recognizer.phrases.indices.contains(phraseIndex) else {
                return recognizer.phrases.first ?? []
            }
            return recognizer.phrases[phraseIndex]
        case .full:
            return recognizer.phrases.flatMap { $0 }
        }
    }

    private var currentNote: VocalNote? {
        guard activeNotes.indices.contains(noteIndex) else {
            return activeNotes.first
        }
        return activeNotes[noteIndex]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    importPanel
                    editorPanel
                    practicePanel
                    scoreGrid
                    coachPanel
                }
                .padding()
            }
            .navigationTitle("简谱练唱")
            .sheet(isPresented: $showCamera) {
                CameraPicker { image in
                    recognizer.recognize(image: image)
                }
            }
            .onAppear {
                setTarget()
            }
            .onDisappear {
                pitch.stop()
            }
            .onChange(of: selectedPhoto) { _, item in
                loadPhoto(item)
            }
            .onChange(of: recognizer.recognizedText) { _, text in
                recognizer.setManualText(text)
                resetPractice()
            }
            .onChange(of: mode) { _, _ in
                resetPractice()
            }
            .onChange(of: phraseIndex) { _, _ in
                resetPractice()
            }
            .onChange(of: noteIndex) { _, _ in
                setTarget()
            }
            .onChange(of: pitch.direction) { _, direction in
                record(direction)
            }
        }
    }

    private var importPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    showCamera = true
                } label: {
                    Label("拍照", systemImage: "camera")
                }
                .buttonStyle(.borderedProminent)

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("相册", systemImage: "photo")
                }
                .buttonStyle(.bordered)
            }

            if recognizer.isRecognizing {
                ProgressView("识别中")
            }

            if let errorMessage = recognizer.errorMessage {
                Text(errorMessage)
                    .foregroundStyle(.red)
                    .font(.footnote)
            }

            if let image = recognizer.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var editorPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("识别结果")
                .font(.headline)

            TextEditor(text: $recognizer.recognizedText)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 120)
                .padding(8)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Text("已解析 \(recognizer.phrases.count) 句，\(recognizer.phrases.flatMap { $0 }.count) 个音")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var practicePanel: some View {
        VStack(spacing: 14) {
            Picker("练习模式", selection: $mode) {
                ForEach(PracticeMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if mode == .phrase {
                Picker("分句", selection: $phraseIndex) {
                    ForEach(0..<max(recognizer.phrases.count, 1), id: \.self) { index in
                        Text("第 \(index + 1) 句").tag(index)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(spacing: 8) {
                Text(currentNote?.symbol ?? "-")
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .foregroundStyle(pitch.direction.color)

                Text(currentNote.map { "\($0.name) · \(String(format: "%.1f", $0.frequency))Hz" } ?? "无目标音")
                    .font(.headline)

                Text(feedbackText)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(pitch.direction.color)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack {
                Button {
                    previous()
                } label: {
                    Image(systemName: "backward.fill")
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.bordered)

                Button {
                    playCurrent()
                } label: {
                    Label("弹奏", systemImage: "pianokeys")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    toggleListening()
                } label: {
                    Image(systemName: pitch.isListening ? "mic.fill" : "mic")
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.bordered)

                Button {
                    next()
                } label: {
                    Image(systemName: "forward.fill")
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.bordered)
            }

            Toggle("自动下一音", isOn: $autoAdvance)
        }
    }

    private var scoreGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("练习记录")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 8)], spacing: 8) {
                ForEach(Array(activeNotes.enumerated()), id: \.element.id) { index, note in
                    Button {
                        noteIndex = index
                        playCurrent()
                    } label: {
                        VStack(spacing: 3) {
                            Text(note.symbol)
                                .font(.headline)
                            Text(note.name)
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered)
                    .tint(tint(for: note, index: index))
                }
            }
        }
    }

    private var coachPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AI 老师")
                .font(.headline)
            Text(coachText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var feedbackText: String {
        guard let cents = pitch.centsOffset else {
            return "等待声音"
        }
        return "\(pitch.direction.title) \(Int(round(cents))) cents"
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else {
            return
        }

        Task {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                await MainActor.run {
                    recognizer.errorMessage = "图片加载失败"
                }
                return
            }

            await MainActor.run {
                recognizer.recognize(image: image)
            }
        }
    }

    private func setTarget() {
        pitch.targetFrequency = currentNote?.frequency
    }

    private func playCurrent() {
        guard let currentNote else {
            return
        }
        pitch.targetFrequency = currentNote.frequency
        piano.play(frequency: currentNote.frequency)
    }

    private func toggleListening() {
        if pitch.isListening {
            pitch.stop()
        } else {
            pitch.start()
        }
    }

    private func previous() {
        noteIndex = max(0, noteIndex - 1)
        playCurrent()
    }

    private func next() {
        noteIndex = min(max(0, activeNotes.count - 1), noteIndex + 1)
        playCurrent()
    }

    private func resetPractice() {
        phraseIndex = min(phraseIndex, max(0, recognizer.phrases.count - 1))
        noteIndex = 0
        noteResults = [:]
        setTarget()
    }

    private func record(_ direction: PitchDirection) {
        guard let currentNote, direction != .silent else {
            return
        }

        noteResults[currentNote.id] = direction
        coachText = coaching(for: currentNote, direction: direction, cents: pitch.centsOffset)

        guard autoAdvance, direction == .inTune else {
            return
        }

        let expectedID = currentNote.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard currentNote.id == expectedID, pitch.direction == .inTune else {
                return
            }
            next()
        }
    }

    private func tint(for note: VocalNote, index: Int) -> Color {
        if index == noteIndex {
            return .accentColor
        }
        return noteResults[note.id]?.color ?? .secondary
    }

    private func coaching(for note: VocalNote, direction: PitchDirection, cents: Double?) -> String {
        let centsText = cents.map { "\(abs(Int(round($0)))) cents" } ?? "一些"

        switch direction {
        case .silent:
            return "选择音符后开始练唱"
        case .flat:
            return "\(note.symbol) 偏低 \(centsText)。先保持气息，再把声音位置向目标音靠近。"
        case .sharp:
            return "\(note.symbol) 偏高 \(centsText)。先放松喉部，再从目标音下方重新进入。"
        case .inTune:
            return "\(note.symbol) 已唱准。保持同样口型和气息进入下一个音。"
        }
    }
}
