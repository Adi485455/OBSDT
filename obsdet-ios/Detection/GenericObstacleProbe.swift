import ARKit
import RealityKit
import simd

/// "Something is there, don't know what" fallback used when YOLO gives us no
/// classifiable detection. Raycasts a 3×3 grid around the viewport centre
/// and returns the nearest hit distance.
///
/// Without LiDAR we rely on estimated planes + feature points, so a single
/// ray can miss; a grid makes the probe robust enough for blank walls,
/// corridors, and untextured surfaces the moment ARKit has seen a few
/// feature points from device motion.
enum GenericObstacleProbe {

    /// Fraction of viewport width/height covered by the sampling grid.
    /// 0.20 → samples fill the central 40% of the screen.
    private static let gridSpread: CGFloat = 0.20

    static func probe(frame: ARFrame, view: ARView) -> Float? {
        let w = view.bounds.width
        let h = view.bounds.height
        guard w > 0, h > 0 else { return nil }

        let cameraPos = simd_float3(frame.camera.transform.columns.3.x,
                                    frame.camera.transform.columns.3.y,
                                    frame.camera.transform.columns.3.z)

        let offsets: [CGFloat] = [-gridSpread, 0, gridSpread]
        var minD: Float = .infinity

        for dx in offsets {
            for dy in offsets {
                let point = CGPoint(x: w * (0.5 + dx),
                                    y: h * (0.5 + dy))
                if let d = sample(at: point,
                                  view: view,
                                  frame: frame,
                                  cameraPos: cameraPos),
                   d < minD {
                    minD = d
                }
            }
        }
        return minD.isFinite ? minD : nil
    }

    private static func sample(at point: CGPoint,
                               view: ARView,
                               frame: ARFrame,
                               cameraPos: simd_float3) -> Float? {
        // Estimated plane first.
        if let query = view.makeRaycastQuery(from: point,
                                              allowing: .estimatedPlane,
                                              alignment: .any),
           let hit = view.session.raycast(query).first {
            let p = simd_float3(hit.worldTransform.columns.3.x,
                                hit.worldTransform.columns.3.y,
                                hit.worldTransform.columns.3.z)
            let d = simd_distance(p, cameraPos)
            if d > 0.1 { return d }
        }
        // Fallback to feature points — small / textureless objects.
        if let first = frame.hitTest(point, types: [.featurePoint]).first {
            let d = Float(first.distance)
            if d > 0.1 { return d }
        }
        return nil
    }
}
