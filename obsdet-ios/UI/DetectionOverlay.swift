import SwiftUI

/// Draws one bounding box per YOLO detection over the AR camera feed,
/// with the label and distance above it. Colour is bucketed by distance
/// so a sighted companion can also read the scene at a glance.
struct DetectionOverlay: View {
    let detections: [LabeledDetection]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(detections) { det in
                DetectionBox(detection: det)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct DetectionBox: View {
    let detection: LabeledDetection

    var body: some View {
        let rect = detection.screenRect
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 4)
                .stroke(color, lineWidth: 2)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)

            label
                .position(x: rect.minX + estimatedLabelWidth / 2,
                          y: max(rect.minY - 10, 10))
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            Text(detection.label.uppercased())
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(0.8)
            if let d = detection.distance, d.isFinite {
                Text(String(format: "%.1f m", d))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 4).fill(color.opacity(0.85)))
        .fixedSize()
    }

    private var estimatedLabelWidth: CGFloat {
        let base = CGFloat(detection.label.count) * 7 + 20
        return base + (detection.distance != nil ? 50 : 0)
    }

    private var color: Color {
        guard let d = detection.distance, d.isFinite else { return .cyan }
        if d < 1.0  { return .red }
        if d < 2.5  { return .orange }
        if d < 5.0  { return .yellow }
        return .green
    }
}
