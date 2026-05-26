import SwiftUI

struct StatusPanel: View {
    let fps: Double
    let detectionCount: Int
    let trackingReason: String
    let isTracking: Bool

    var body: some View {
        HStack(spacing: 12) {
            statCard(title: "FPS", value: String(format: "%.0f", fps))
            statCard(title: "OBJECTS", value: "\(detectionCount)")
            statCard(title: "TRACK", value: trackingReason.uppercased(),
                     accent: isTracking ? .green : .orange)
        }
    }

    private func statCard(title: String, value: String, accent: Color = .white) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(.white.opacity(0.55))
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(.black.opacity(0.55))
                .overlay(RoundedRectangle(cornerRadius: 14)
                    .stroke(.white.opacity(0.08), lineWidth: 1))
        )
    }
}
