import SwiftUI

struct ScaleTrainerView: View {
    @EnvironmentObject private var pitch: PitchTracker
    @EnvironmentObject private var piano: PianoSynth

    @State private var lowMIDI = 55
    @State private var highMIDI = 72
    @State private var currentIndex = 0

    private var notes: [VocalNote] {
        NoteMath.majorScaleNotes(lowMIDI: lowMIDI, highMIDI: highMIDI)
    }

    private var currentNote: VocalNote? {
        guard notes.indices.contains(currentIndex) else {
            return notes.first
        }
        return notes[currentIndex]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    feedbackPanel
                    rangePanel
                    controlPanel
                    noteStrip
                }
                .padding()
            }
            .navigationTitle("音阶训练")
            .onAppear {
                setTarget()
            }
            .onDisappear {
                pitch.stop()
            }
            .onChange(of: currentIndex) { _, _ in
                setTarget()
            }
            .onChange(of: lowMIDI) { _, _ in
                clampIndex()
                setTarget()
            }
            .onChange(of: highMIDI) { _, _ in
                clampIndex()
                setTarget()
            }
        }
    }

    private var feedbackPanel: some View {
        VStack(spacing: 12) {
            Text(currentNote?.symbol ?? "-")
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .foregroundStyle(pitch.direction.color)
                .frame(maxWidth: .infinity)

            Text(currentNote.map { NoteMath.label(forMIDI: $0.midi) } ?? "无目标音")
                .font(.headline)

            Gauge(value: gaugeValue, in: -50...50) {
                Text("音准")
            } currentValueLabel: {
                Text(centsText)
            }
            .tint(pitch.direction.color)

            HStack(spacing: 16) {
                Label(pitch.direction.title, systemImage: directionIcon)
                    .foregroundStyle(pitch.direction.color)
                    .font(.title3.weight(.semibold))

                Text(detectedText)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var rangePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("我的音域")
                .font(.headline)

            Stepper("最低 \(NoteMath.name(forMIDI: lowMIDI))", value: $lowMIDI, in: 36...84)
            Stepper("最高 \(NoteMath.name(forMIDI: highMIDI))", value: $highMIDI, in: 36...84)

            HStack {
                Button {
                    setDetectedAsLow()
                } label: {
                    Label("设为最低", systemImage: "arrow.down.to.line")
                }
                .buttonStyle(.bordered)

                Button {
                    setDetectedAsHigh()
                } label: {
                    Label("设为最高", systemImage: "arrow.up.to.line")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var controlPanel: some View {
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
                Label("播放", systemImage: "pianokeys")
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
    }

    private var noteStrip: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 8)], spacing: 8) {
            ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                Button {
                    currentIndex = index
                } label: {
                    VStack(spacing: 4) {
                        Text(note.symbol)
                            .font(.title3.weight(.bold))
                        Text(note.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(.bordered)
                .tint(index == currentIndex ? .accentColor : .secondary)
            }
        }
    }

    private var gaugeValue: Double {
        max(-50, min(50, pitch.centsOffset ?? 0))
    }

    private var centsText: String {
        guard let cents = pitch.centsOffset else {
            return "--"
        }
        return "\(Int(round(cents))) cents"
    }

    private var detectedText: String {
        guard let frequency = pitch.detectedFrequency else {
            return "--"
        }
        return "\(String(format: "%.1f", frequency))Hz"
    }

    private var directionIcon: String {
        switch pitch.direction {
        case .silent:
            return "waveform"
        case .flat:
            return "arrow.down"
        case .inTune:
            return "checkmark.circle.fill"
        case .sharp:
            return "arrow.up"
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
        currentIndex = max(0, currentIndex - 1)
    }

    private func next() {
        currentIndex = min(max(0, notes.count - 1), currentIndex + 1)
    }

    private func clampIndex() {
        currentIndex = min(max(0, currentIndex), max(0, notes.count - 1))
    }

    private func setDetectedAsLow() {
        guard let frequency = pitch.detectedFrequency else {
            return
        }
        lowMIDI = min(NoteMath.midi(forFrequency: frequency), highMIDI)
    }

    private func setDetectedAsHigh() {
        guard let frequency = pitch.detectedFrequency else {
            return
        }
        highMIDI = max(NoteMath.midi(forFrequency: frequency), lowMIDI)
    }
}
