import ARKit
import Combine
import CoreVideo

/// Central state for the HUD.
///
/// Pipeline: ARFrame → ObjectLabeler (YOLO) → DepthFuser (raycast) →
/// `ingest(detections:…)`. We pick a **sticky** nearest object (so the label
/// doesn't flip frame-to-frame), EMA-smooth its distance, and publish the
/// single result the HUD needs.
@MainActor
final class ObstacleDetector: ObservableObject {

    enum Proximity: String {
        case none = "CLEAR"
        case far  = "FAR"
        case mid  = "MID"
        case near = "NEAR"
    }

    // ── Published HUD state ──────────────────────────────────────────────────
    @Published private(set) var nearest: LabeledDetection? = nil
    @Published private(set) var smoothedNearestDistance: Float? = nil
    @Published private(set) var proximity: Proximity = .none
    @Published private(set) var detectionCount: Int = 0
    @Published private(set) var fps: Double = 0
    @Published private(set) var isTracking: Bool = false
    @Published private(set) var trackingReason: String = "initialising"

    // ── Distance smoothing (asymmetric EMA: fast release, slow engage) ──────
    private let alphaEngage: Float = 0.35
    private let alphaRelease: Float = 0.85
    private var smoothedDistance: Float = .infinity

    // ── Proximity bands (metres) ────────────────────────────────────────────
    private let nearThreshold: Float = 1.0
    private let midThreshold:  Float = 2.5
    private let farThreshold:  Float = 5.0

    // ── Sticky-nearest state: keeps the label stable against per-frame jitter.
    //
    // Without LiDAR, YOLO confidences and raycast distances both jitter by
    // small amounts, which caused the HUD to flip between similarly-placed
    // objects every frame. We hold onto the current label until:
    //   (a) it disappears entirely from YOLO's output for `missingGrace`
    //       consecutive frames, OR
    //   (b) a DIFFERENT label is `switchMargin` metres closer for
    //       `switchFrameThreshold` consecutive frames.
    //
    private let switchMargin: Float = 0.40
    private let switchFrameThreshold: Int = 3
    private let missingGrace: Int = 3

    private var stickyLabel: String?
    private var challengerLabel: String?
    private var challengerFrames: Int = 0
    private var missingFrames: Int = 0

    private var frameTimestamps: [TimeInterval] = []

    // MARK: - Ingest

    func ingest(detections: [LabeledDetection],
                genericDistance: Float?,
                tracking: ARCamera.TrackingState,
                timestamp: TimeInterval) {

        updateFPS(timestamp)
        updateTracking(tracking)
        detectionCount = detections.count

        // Valid (has a raycast distance) candidates only.
        let candidates = detections.compactMap { det -> (LabeledDetection, Float)? in
            guard let d = det.distance, d.isFinite, d > 0 else { return nil }
            return (det, d)
        }

        if !candidates.isEmpty {
            // YOLO is classifying something — prefer labels over generic.
            let rawNearest = candidates.min(by: { $0.1 < $1.1 })!
            let stickyMatch = stickyLabel.flatMap { label in
                candidates
                    .filter { $0.0.label == label }
                    .min(by: { $0.1 < $1.1 })
            }
            let (picked, pickedDistance) = pickStickyOrChallenger(
                rawNearest: rawNearest,
                stickyMatch: stickyMatch
            )
            applySmoothedAndPublish(detection: picked, rawDistance: pickedDistance)
            return
        }

        // No YOLO classifications — fall back to the generic probe so we
        // still alert to "something in front of you" (walls, doors, edges).
        if let d = genericDistance, d.isFinite, d > 0 {
            // Release any YOLO sticky that was held over, then surface the
            // generic obstacle. The label "obstacle" flows through all the
            // HUD + haptic pipeline unchanged.
            stickyLabel = nil
            challengerLabel = nil
            challengerFrames = 0
            missingFrames = 0

            let generic = LabeledDetection(
                label: "obstacle",
                confidence: 1.0,
                normalizedBoundingBox: .zero,
                screenRect: .zero,
                distance: d,
                isGeneric: true
            )
            applySmoothedAndPublish(detection: generic, rawDistance: d)
            return
        }

        // Nothing classifiable and no generic hit either.
        handleEmpty()
    }

    // MARK: - Sticky logic

    private func pickStickyOrChallenger(
        rawNearest: (LabeledDetection, Float),
        stickyMatch: (LabeledDetection, Float)?
    ) -> (LabeledDetection, Float) {

        // No sticky yet, or sticky vanished long enough → accept raw nearest.
        guard let stickyMatch else {
            missingFrames += 1
            if stickyLabel == nil || missingFrames >= missingGrace {
                adopt(rawNearest.0)
            }
            return rawNearest
        }

        missingFrames = 0

        // Sticky is still visible. Does the raw nearest threaten it?
        let (rawDet, rawDist) = rawNearest
        let stickyDist = stickyMatch.1

        if rawDet.label == stickyLabel {
            // Same thing is still nearest — keep it.
            challengerLabel = nil
            challengerFrames = 0
            return stickyMatch
        }

        if rawDist + switchMargin >= stickyDist {
            // A different label is nominally nearest, but not by a meaningful
            // margin. Noise — stay put.
            challengerLabel = nil
            challengerFrames = 0
            return stickyMatch
        }

        // Persistent challenger vote.
        if challengerLabel == rawDet.label {
            challengerFrames += 1
        } else {
            challengerLabel = rawDet.label
            challengerFrames = 1
        }

        if challengerFrames >= switchFrameThreshold {
            adopt(rawDet)
            return rawNearest
        }
        return stickyMatch
    }

    private func adopt(_ det: LabeledDetection) {
        stickyLabel = det.label
        challengerLabel = nil
        challengerFrames = 0
        missingFrames = 0
    }

    private func handleEmpty() {
        missingFrames += 1
        if missingFrames >= missingGrace {
            stickyLabel = nil
            challengerLabel = nil
            challengerFrames = 0
            smoothedDistance = .infinity
            nearest = nil
            smoothedNearestDistance = nil
            proximity = .none
            HapticManager.shared.update(distance: nil, isPerson: false)
        }
    }

    // MARK: - Smoothing + publish

    private func applySmoothedAndPublish(detection: LabeledDetection,
                                         rawDistance: Float) {
        let alpha = rawDistance > smoothedDistance ? alphaRelease : alphaEngage
        if smoothedDistance.isFinite {
            smoothedDistance = alpha * rawDistance + (1 - alpha) * smoothedDistance
        } else {
            smoothedDistance = rawDistance
        }

        nearest = detection
        smoothedNearestDistance = smoothedDistance
        proximity = classify(smoothedDistance)
        HapticManager.shared.update(distance: smoothedDistance,
                                    isPerson: detection.isPerson)
    }

    // MARK: - Helpers

    private func classify(_ d: Float) -> Proximity {
        if !d.isFinite { return .none }
        if d < nearThreshold { return .near }
        if d < midThreshold  { return .mid }
        if d < farThreshold  { return .far }
        return .none
    }

    private func updateFPS(_ ts: TimeInterval) {
        frameTimestamps.append(ts)
        frameTimestamps = frameTimestamps.filter { ts - $0 < 1.0 }
        fps = Double(frameTimestamps.count)
    }

    private func updateTracking(_ tracking: ARCamera.TrackingState) {
        switch tracking {
        case .normal:
            isTracking = true
            trackingReason = "tracking"
        case .notAvailable:
            isTracking = false
            trackingReason = "no tracking"
        case .limited(let reason):
            isTracking = false
            switch reason {
            case .initializing:         trackingReason = "initialising"
            case .excessiveMotion:      trackingReason = "hold steady"
            case .insufficientFeatures: trackingReason = "need more features"
            case .relocalizing:         trackingReason = "relocalising"
            @unknown default:           trackingReason = "limited"
            }
        }
    }
}
