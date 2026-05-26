import SwiftUI
import ARKit
import RealityKit
import Vision

struct ARViewContainer: UIViewRepresentable {
    let detector: ObstacleDetector

    func makeCoordinator() -> Coordinator {
        Coordinator(detector: detector)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero,
                            cameraMode: .ar,
                            automaticallyConfigureSession: false)

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]   // feeds raycasts
        config.environmentTexturing = .none
        // iPhone 15 base: no LiDAR, so no `sceneDepth` / `smoothedSceneDepth`
        // / scene-mesh. Per-object raycasts give us distance instead.

        arView.debugOptions = []
        arView.renderOptions = [
            .disableMotionBlur,
            .disableDepthOfField,
            .disableHDR,
            .disableCameraGrain,
            .disableGroundingShadows,
            .disablePersonOcclusion,
        ]
        arView.environment.sceneUnderstanding.options = []

        context.coordinator.arView = arView
        arView.session.delegate = context.coordinator
        arView.session.run(config)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    // MARK: - ARSession delegate

    /// ARKit calls the delegate on its `delegateQueue`. We leave that nil
    /// which defaults to the main queue, so everything here runs on main —
    /// safe to touch ARView, and lets us hand data straight to the
    /// main-actor-isolated detector without a hop.
    final class Coordinator: NSObject, ARSessionDelegate {
        let detector: ObstacleDetector
        private let labeler = ObjectLabeler()
        weak var arView: ARView?

        init(detector: ObstacleDetector) {
            self.detector = detector
        }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            let tracking  = frame.camera.trackingState
            let timestamp = frame.timestamp
            let uiOrientation = currentInterfaceOrientation()
            let cgOrient = cgOrientation(for: uiOrientation)

            // Pull whatever the labeler finished for the previous frame; the
            // call also kicks off a fresh inference in the background.
            let raw = labeler.latestResults(for: frame.capturedImage,
                                            orientation: cgOrient)

            guard let view = arView else { return }
            let fused = DepthFuser.fuse(detections: raw,
                                        frame: frame,
                                        view: view,
                                        orientation: uiOrientation)

            // Always probe for a generic obstacle too — the detector will
            // use it as a fallback when YOLO didn't classify anything (e.g.
            // a blank wall in front of the camera).
            let genericDistance = GenericObstacleProbe.probe(frame: frame,
                                                              view: view)

            // Hop to main-actor explicitly (delegate queue is main; this just
            // satisfies Swift concurrency and releases the ARFrame first).
            let payload = (fused, genericDistance, tracking, timestamp)
            DispatchQueue.main.async { [weak detector] in
                detector?.ingest(detections: payload.0,
                                 genericDistance: payload.1,
                                 tracking: payload.2,
                                 timestamp: payload.3)
            }
        }

        // MARK: - Orientation helpers

        private func currentInterfaceOrientation() -> UIInterfaceOrientation {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first?.interfaceOrientation ?? .portrait
        }

        private func cgOrientation(for ui: UIInterfaceOrientation) -> CGImagePropertyOrientation {
            switch ui {
            case .portrait:           return .right
            case .portraitUpsideDown: return .left
            case .landscapeLeft:      return .down
            case .landscapeRight:     return .up
            default:                  return .right
            }
        }
    }
}
