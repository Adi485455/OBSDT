import Vision
import CoreML
import CoreVideo
import UIKit

/// Runs YOLOv8n (bundled Core ML model) against each AR frame's captured image
/// via the Vision framework. Output is a list of bounding-box observations
/// (no distance yet — DepthFuser adds that).
///
/// The model is loaded lazily once; if `yolov8n.mlpackage` isn't in the bundle
/// the labeler degrades gracefully to returning empty results so the rest of
/// the app keeps working.
final class ObjectLabeler {

    struct Raw {
        let label: String
        let confidence: Float
        let normalizedBoundingBox: CGRect  // Vision coords
    }

    // Raised from 0.35 → 0.5 to suppress low-confidence flicker: at 0.35
    // YOLO was surfacing marginal detections that shuffled every frame.
    private let minConfidence: Float = 0.5
    private let maxResults: Int = 10

    private let queue = DispatchQueue(label: "obsdet.labeler", qos: .userInitiated)
    private let request: VNCoreMLRequest?
    private var inFlight = false
    private var lastResults: [Raw] = []
    private let resultsLock = NSLock()

    init() {
        self.request = Self.makeRequest()
        if request == nil {
            print("⚠️  obsdet: yolov8n.mlpackage not found in bundle — object labelling disabled.")
        }
    }

    private static func makeRequest() -> VNCoreMLRequest? {
        // Look for either the compiled .mlmodelc (what Xcode produces) or the
        // raw .mlpackage bundled as-is.
        let url = Bundle.main.url(forResource: "yolov8n", withExtension: "mlmodelc")
              ?? Bundle.main.url(forResource: "yolov8n", withExtension: "mlpackage")
        guard let url else { return nil }

        do {
            let config = MLModelConfiguration()
            config.computeUnits = .all           // let the Neural Engine handle it
            let model = try MLModel(contentsOf: url, configuration: config)
            let vnModel = try VNCoreMLModel(for: model)
            let req = VNCoreMLRequest(model: vnModel)
            req.imageCropAndScaleOption = .scaleFill
            return req
        } catch {
            print("⚠️  obsdet: failed to load YOLO model: \(error)")
            return nil
        }
    }

    /// Fire-and-forget detection. Returns the most recent completed results
    /// immediately (zero latency for the caller); the fresh inference runs on
    /// a background queue and updates `lastResults` when ready.
    @discardableResult
    func latestResults(for pixelBuffer: CVPixelBuffer,
                       orientation: CGImagePropertyOrientation) -> [Raw] {
        schedule(pixelBuffer: pixelBuffer, orientation: orientation)
        resultsLock.lock(); defer { resultsLock.unlock() }
        return lastResults
    }

    private func schedule(pixelBuffer: CVPixelBuffer,
                          orientation: CGImagePropertyOrientation) {
        guard let request, !inFlight else { return }
        inFlight = true

        queue.async { [weak self] in
            guard let self else { return }
            defer { self.inFlight = false }

            let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer,
                                                orientation: orientation,
                                                options: [:])
            do {
                try handler.perform([request])
            } catch {
                return
            }

            let observations = (request.results as? [VNRecognizedObjectObservation]) ?? []
            let parsed: [Raw] = observations.prefix(self.maxResults).compactMap { obs in
                guard let top = obs.labels.first,
                      top.confidence >= self.minConfidence
                else { return nil }
                return Raw(label: top.identifier,
                           confidence: top.confidence,
                           normalizedBoundingBox: obs.boundingBox)
            }

            self.resultsLock.lock()
            self.lastResults = parsed
            self.resultsLock.unlock()
        }
    }
}
