import SwiftUI

struct ProximityPill: View {
    let proximity: ObstacleDetector.Proximity
    let label: String?
    let distance: Float?

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .shadow(color: color.opacity(0.8), radius: 6)

            if let label, !label.isEmpty {
                Text(label.uppercased())
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(.white)
            } else {
                Text(proximity.rawValue)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(.white)
            }

            if let d = distance, d.isFinite {
                Text(String(format: "%.2f m", d))
                    .font(.system(size: 14, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(.black.opacity(0.55))
                .overlay(Capsule().stroke(color.opacity(0.6), lineWidth: 1))
        )
        .animation(.easeOut(duration: 0.2), value: proximity)
        .animation(.easeOut(duration: 0.2), value: label)
    }

    private var color: Color {
        switch proximity {
        case .near: return .red
        case .mid:  return .orange
        case .far:  return .yellow
        case .none: return .green
        }
    }
}
