import SwiftUI

@main
struct VocalTrainerApp: App {
    @StateObject private var pitchTracker = PitchTracker()
    @StateObject private var piano = PianoSynth()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(pitchTracker)
                .environmentObject(piano)
        }
    }
}
