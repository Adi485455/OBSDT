import ARKit
import RealityKit
import UIKit
import simd

/// Attaches per-object distance to YOLO detections using ARKit raycasts.
///
/// On LiDAR-less devices (iPhone 15 base) we don't have a dense depth map,
/// so for each detection's bounding-box centre we shoot a raycast and take
/// the first hit against an estimated plane or feature point. Result is a
/// metres-from-camera Float, or `nil` if no geometry is near that ray.
enum DepthFuser {

    /// Convert a Vision-normalised detection into screen space and raycast
    /// to estimate its distance from the camera.
    ///
    /// - Parameters:
    ///   - detections: raw YOLO detections (bbox still in Vision coords).
    ///   - frame: current ARFrame — needed for the display transform and camera pose.
    ///   - view: ARView — we raycast through it so it respects the actual on-screen layout.
    ///   - orientation: UI interface orientation the ARView is laid out in.
    static func fuse(detections: [ObjectLabeler.Raw],
                     frame: ARFrame,
                     view: ARView,
                     orientation: UIInterfaceOrientation) -> [LabeledDetection] {

        let viewportSize = view.bounds.size
        guard viewportSize.width > 0, viewportSize.height > 0 else { return [] }

        // Transforms Vision normalized image coords (origin bottom-left) →
        // normalized viewport coords (origin top-left). Apple's own call.
        let displayT = frame.displayTransform(for: orientation, viewportSize: viewportSize)

        let cameraPos = simd_float3(frame.camera.transform.columns.3.x,
                                    frame.camera.transform.columns.3.y,
                                    frame.camera.transform.columns.3.z)

        return detections.map { raw in
            let screen = screenRect(for: raw.normalizedBoundingBox,
                                    displayT: displayT,
                                    viewportSize: viewportSize)
            let centre = CGPoint(x: screen.midX, y: screen.midY)
            let distance = raycastDistance(from: centre,
                                           view: view,
                                           frame: frame,
                                           cameraPos: cameraPos)
            return LabeledDetection(
                label: raw.label,
                confidence: raw.confidence,
                normalizedBoundingBox: raw.normalizedBoundingBox,
                screenRect: screen,
                distance: distance
            )
        }
    }

    /// Map a Vision bbox → screen rect on the ARView.
    static func screenRect(for visionBBox: CGRect,
                           displayT: CGAffineTransform,
                           viewportSize: CGSize) -> CGRect {
        // Vision: origin bottom-left. displayTransform expects top-left → flip Y first.
        let imageSpace = CGRect(
            x: visionBBox.origin.x,
            y: 1 - visionBBox.origin.y - visionBBox.height,
            width: visionBBox.width,
            height: visionBBox.height
        )
        // Apply Apple's display transform (handles orientation + aspect crop).
        let viewportNorm = imageSpace.applying(displayT)
        // Scale to viewport pixels.
        return CGRect(
            x: viewportNorm.origin.x * viewportSize.width,
            y: viewportNorm.origin.y * viewportSize.height,
            width: viewportNorm.width * viewportSize.width,
            height: viewportNorm.height * viewportSize.height
        )
    }

    // MARK: - Private

    private static func raycastDistance(from screenPoint: CGPoint,
                                        view: ARView,
                                        frame: ARFrame,
                                        cameraPos: simd_float3) -> Float? {

        // First try an estimated plane — covers floors, walls, tabletops, most
        // things that block your path.
        if let query = view.makeRaycastQuery(from: screenPoint,
                                              allowing: .estimatedPlane,
                                              alignment: .any),
           let hit = view.session.raycast(query).first {
            return distance(hitWorld: hit.worldTransform, cameraPos: cameraPos)
        }

        // Fallback to feature points — less precise but works for small
        // objects that aren't part of a plane (bottle, cup, small chair leg).
        let featureHits = frame.hitTest(screenPoint, types: [.featurePoint])
        if let first = featureHits.first {
            return Float(first.distance)
        }
        return nil
    }

    private static func distance(hitWorld: simd_float4x4, cameraPos: simd_float3) -> Float {
        let hitPos = simd_float3(hitWorld.columns.3.x,
                                 hitWorld.columns.3.y,
                                 hitWorld.columns.3.z)
        return simd_distance(hitPos, cameraPos)
    }
}
