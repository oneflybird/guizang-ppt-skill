import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ScaleTrainerView()
                .tabItem {
                    Label("音阶", systemImage: "music.note.list")
                }

            ScoreTrainerView()
                .tabItem {
                    Label("简谱", systemImage: "camera.viewfinder")
                }
        }
    }
}
