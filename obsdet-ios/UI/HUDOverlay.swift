import SwiftUI

struct HUDOverlay: View {
    @ObservedObject var detector: ObstacleDetector

    private var bboxToDraw: [LabeledDetection] {
        guard let n = detector.nearest, !n.isGeneric else { return [] }
        return [n]
    }

    var body: some View {
        ZStack {
            // Only the sticky-nearest labelled object gets a bounding box.
            // Generic obstacle fallbacks have no real bbox, so skip drawing.
            DetectionOverlay(detections: bboxToDraw)

            VStack {
                ProximityPill(proximity: detector.proximity,
                              label: detector.nearest?.label,
                              distance: detector.smoothedNearestDistance)
                    .padding(.top, 56)

                Spacer()

                DistanceRingView(proximity: detector.proximity,
                                 label: detector.nearest?.label,
                                 distance: detector.smoothedNearestDistance)
                    .frame(width: 220, height: 220)

                Spacer()

                StatusPanel(fps: detector.fps,
                            detectionCount: detector.detectionCount,
                            trackingReason: detector.trackingReason,
                            isTracking: detector.isTracking)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
