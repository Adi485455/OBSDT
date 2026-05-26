import SwiftUI

struct ContentView: View {
    @StateObject private var detector = ObstacleDetector()

    var body: some View {
        ZStack {
            ARViewContainer(detector: detector)
                .ignoresSafeArea()

            HUDOverlay(detector: detector)
                .allowsHitTesting(false)
        }
        .background(.black)
    }
}

#Preview {
    ContentView()
}
