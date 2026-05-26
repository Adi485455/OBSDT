import CoreGraphics
import Foundation

/// One YOLO detection after depth fusion.
///
/// - `normalizedBoundingBox` is in Vision's coordinate space (origin
///   bottom-left, values 0...1) — kept for debugging and for code that
///   needs to re-project against a different viewport.
/// - `screenRect` is pre-mapped to the ARView's UIKit screen space (origin
///   top-left, pixels), so the HUD overlay can draw it directly.
struct LabeledDetection: Identifiable, Equatable, Sendable {
    let id = UUID()
    let label: String
    let confidence: Float
    let normalizedBoundingBox: CGRect
    let screenRect: CGRect
    let distance: Float?
    /// `true` for the "something is there but YOLO didn't classify it"
    /// fallback — detected by GenericObstacleProbe, no bbox to draw.
    let isGeneric: Bool

    init(label: String,
         confidence: Float,
         normalizedBoundingBox: CGRect,
         screenRect: CGRect,
         distance: Float?,
         isGeneric: Bool = false) {
        self.label = label
        self.confidence = confidence
        self.normalizedBoundingBox = normalizedBoundingBox
        self.screenRect = screenRect
        self.distance = distance
        self.isGeneric = isGeneric
    }

    var isPerson: Bool { !isGeneric && label.lowercased() == "person" }

    static func == (lhs: LabeledDetection, rhs: LabeledDetection) -> Bool {
        lhs.id == rhs.id
    }
}
