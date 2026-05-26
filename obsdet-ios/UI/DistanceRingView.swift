import SwiftUI

struct DistanceRingView: View {
    let proximity: ObstacleDetector.Proximity
    let label: String?
    let distance: Float?

    @State private var pulse: CGFloat = 1.0

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: 1)

            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                .scaleEffect(0.7)

            Circle()
                .trim(from: 0, to: fillFraction)
                .stroke(ringColor,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: ringColor.opacity(0.7), radius: 8)
                .animation(.easeOut(duration: 0.25), value: fillFraction)

            if proximity == .near {
                Circle()
                    .stroke(Color.red.opacity(0.4), lineWidth: 2)
                    .scaleEffect(pulse)
                    .opacity(Double(2.0 - pulse))
                    .onAppear {
                        withAnimation(.easeOut(duration: 0.9).repeatForever(autoreverses: false)) {
                            pulse = 1.6
                        }
                    }
                    .onDisappear { pulse = 1.0 }
            }

            VStack(spacing: 4) {
                if let d = distance, d.isFinite {
                    Text(String(format: "%.2f", d))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("metres")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.6))
                    if let label, !label.isEmpty {
                        Text(label.uppercased())
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .tracking(1.8)
                            .foregroundStyle(ringColor)
                            .padding(.top, 2)
                    }
                } else {
                    Text("—")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                    Text("scanning")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
        }
    }

    private var fillFraction: CGFloat {
        guard let d = distance, d.isFinite else { return 0 }
        let clamped = max(0, min(5, d))
        return CGFloat(1.0 - clamped / 5.0)
    }

    private var ringColor: Color {
        switch proximity {
        case .near: return .red
        case .mid:  return .orange
        case .far:  return .yellow
        case .none: return .green
        }
    }
}
