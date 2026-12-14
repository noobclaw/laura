import SwiftUI

@main
@MainActor
struct MeadowHexApp: App {
    var body: some Scene {
        WindowGroup { GameRoot().ignoresSafeArea() }
    }
}

@MainActor
struct GameRoot: View {
    @State private var loading = true
    var body: some View {
        ZStack {
            WebGameView(loading: $loading)
            if loading {
                Color(red: 0.97, green: 0.92, blue: 0.79)
                VStack {
                    Text("MeadowHex").font(.largeTitle.bold()).foregroundStyle(.brown)
                    ProgressView()
                }
            }
        }
    }
}
