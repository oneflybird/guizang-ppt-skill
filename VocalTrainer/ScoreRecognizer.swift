import UIKit
import Vision

final class ScoreRecognizer: ObservableObject {
    @Published var image: UIImage?
    @Published var recognizedText = "1 2 3 4 5 6 7\n7 6 5 4 3 2 1"
    @Published var phrases: [[VocalNote]] = ScoreParser.parse(text: "1 2 3 4 5 6 7\n7 6 5 4 3 2 1")
    @Published var isRecognizing = false
    @Published var errorMessage: String?

    func setManualText(_ text: String) {
        recognizedText = text
        phrases = ScoreParser.parse(text: text)
    }

    func recognize(image: UIImage) {
        self.image = image
        guard let cgImage = image.cgImage else {
            errorMessage = "图片读取失败"
            return
        }

        isRecognizing = true
        errorMessage = nil

        let request = VNRecognizeTextRequest { [weak self] request, error in
            DispatchQueue.main.async {
                self?.isRecognizing = false

                if let error {
                    self?.errorMessage = "识谱失败：\(error.localizedDescription)"
                    return
                }

                let lines = request.results?
                    .compactMap { $0 as? VNRecognizedTextObservation }
                    .compactMap { $0.topCandidates(1).first?.string }
                    ?? []

                let text = lines.joined(separator: "\n")
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self?.errorMessage = "没有识别到简谱文字"
                    return
                }

                self?.recognizedText = text
                self?.phrases = ScoreParser.parse(text: text)
            }
        }

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["zh-Hans", "en-US"]

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try VNImageRequestHandler(cgImage: cgImage, options: [:]).perform([request])
            } catch {
                DispatchQueue.main.async {
                    self.isRecognizing = false
                    self.errorMessage = "识谱失败：\(error.localizedDescription)"
                }
            }
        }
    }
}

enum ScoreParser {
    static func parse(text: String, tonicMIDI: Int = 60) -> [[VocalNote]] {
        let normalized = normalize(text)
        let lines = normalized
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var phrases: [[VocalNote]] = []
        for (phraseIndex, line) in lines.enumerated() {
            let notes = parseLine(line, phraseIndex: phraseIndex, tonicMIDI: tonicMIDI)
            if !notes.isEmpty {
                phrases.append(notes)
            }
        }

        return phrases
    }

    private static func parseLine(_ line: String, phraseIndex: Int, tonicMIDI: Int) -> [VocalNote] {
        let characters = Array(line)
        var notes: [VocalNote] = []
        var index = 0
        var accidental = 0

        while index < characters.count {
            let character = characters[index]

            if character == "#" || character == "♯" {
                accidental = 1
                index += 1
                continue
            }

            if character == "b" || character == "♭" {
                accidental = -1
                index += 1
                continue
            }

            guard let degree = Int(String(character)), (1...7).contains(degree) else {
                accidental = character == " " ? accidental : 0
                index += 1
                continue
            }

            var octaveShift = 0
            var lookahead = index + 1
            while lookahead < characters.count {
                let marker = characters[lookahead]
                if marker == "'" || marker == "’" || marker == "^" {
                    octaveShift += 1
                    lookahead += 1
                } else if marker == "," || marker == "_" {
                    octaveShift -= 1
                    lookahead += 1
                } else {
                    break
                }
            }

            let midi = tonicMIDI + NoteMath.majorOffsets[degree - 1] + octaveShift * 12 + accidental
            let symbol = String(character) + String(repeating: "'", count: max(0, octaveShift)) + String(repeating: ",", count: max(0, -octaveShift))
            notes.append(VocalNote(symbol: symbol, midi: midi, phraseIndex: phraseIndex))

            accidental = 0
            index = lookahead
        }

        return notes
    }

    private static func normalize(_ text: String) -> String {
        var result = text
        let replacements = [
            "１": "1",
            "２": "2",
            "３": "3",
            "４": "4",
            "５": "5",
            "６": "6",
            "７": "7",
            "０": "0",
            "｜": "|",
            "–": "-",
            "—": "-",
            "♯": "#",
            "♭": "b"
        ]

        for replacement in replacements {
            result = result.replacingOccurrences(of: replacement.key, with: replacement.value)
        }
        return result
    }
}
