import Foundation
import SwiftUI

enum PitchDirection: String {
    case silent
    case flat
    case inTune
    case sharp

    var title: String {
        switch self {
        case .silent:
            return "等待声音"
        case .flat:
            return "偏低"
        case .inTune:
            return "准确"
        case .sharp:
            return "偏高"
        }
    }

    var color: Color {
        switch self {
        case .silent:
            return .secondary
        case .flat:
            return .blue
        case .inTune:
            return .green
        case .sharp:
            return .red
        }
    }
}

struct VocalNote: Identifiable, Hashable {
    let id = UUID()
    let symbol: String
    let midi: Int
    let phraseIndex: Int

    var frequency: Double {
        NoteMath.frequency(forMIDI: midi)
    }

    var name: String {
        NoteMath.name(forMIDI: midi)
    }
}

struct NoteMath {
    static let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    static let solfege = ["1", "2", "3", "4", "5", "6", "7"]
    static let majorOffsets = [0, 2, 4, 5, 7, 9, 11]

    static func frequency(forMIDI midi: Int) -> Double {
        440.0 * pow(2.0, Double(midi - 69) / 12.0)
    }

    static func midi(forFrequency frequency: Double) -> Int {
        Int(round(69.0 + 12.0 * log2(frequency / 440.0)))
    }

    static func cents(from frequency: Double, to target: Double) -> Double {
        1200.0 * log2(frequency / target)
    }

    static func name(forMIDI midi: Int) -> String {
        let octave = midi / 12 - 1
        let index = ((midi % 12) + 12) % 12
        return "\(names[index])\(octave)"
    }

    static func label(forMIDI midi: Int) -> String {
        "\(name(forMIDI: midi)) · \(String(format: "%.1f", frequency(forMIDI: midi)))Hz"
    }

    static func majorScaleNotes(lowMIDI: Int, highMIDI: Int, tonicMIDI: Int = 60) -> [VocalNote] {
        guard lowMIDI <= highMIDI else {
            return []
        }

        var notes: [VocalNote] = []
        for midi in lowMIDI...highMIDI {
            let offset = ((midi - tonicMIDI) % 12 + 12) % 12
            guard let degree = majorOffsets.firstIndex(of: offset) else {
                continue
            }
            notes.append(VocalNote(symbol: solfege[degree], midi: midi, phraseIndex: 0))
        }
        return notes
    }

    static func direction(for cents: Double?, threshold: Double = 25.0) -> PitchDirection {
        guard let cents else {
            return .silent
        }
        if abs(cents) <= threshold {
            return .inTune
        }
        return cents > 0 ? .sharp : .flat
    }
}
