import UIKit
import CoreHaptics
import QuartzCore

/// Distance-driven haptic feedback for visually-impaired users.
///
/// Silence beyond 1 m. Inside that threshold, four **tactically distinct**
/// patterns convey how close the obstacle is — the change in pattern, pulse
/// rate, intensity and sharpness is what a blind user feels.
///
///   distance band    pattern              feel
///   ───────────────  ───────────────────  ────────────────────────
///   > 1.00 m         silence              nothing
///   0.70 – 1.00 m    single soft tap      "something's there"
///   0.40 – 0.70 m    double tap           "closer"
///   0.20 – 0.40 m    triple rapid tap     "very close"
///   < 0.20 m         continuous buzz      "STOP"
///
/// **Person override:** when the nearest object is a human and within 1.5 m
/// the manager uses a distinctive four-tap pattern on top of the regular
/// band. A blind user feels: *"human close"* different to *"wall close"*.
///
/// Call `update(distance:isPerson:)` every AR frame. The manager rate-limits
/// itself, so pulses fire only at each band's configured interval regardless
/// of how often it is called.
@MainActor
final class HapticManager {

    static let shared = HapticManager()

    private let silenceBeyond: Float = 1.0
    private let personAlertMaxDistance: Float = 1.5

    private struct Band {
        let maxDistance: Float
        let intensity: Float
        let sharpness: Float
        let interval: TimeInterval
        let pattern: Pattern

        enum Pattern {
            case taps(count: Int, spacing: TimeInterval)
            case continuousBuzz(duration: TimeInterval)
        }
    }

    private let bands: [Band] = [
        Band(maxDistance: 1.00, intensity: 0.45, sharpness: 0.30,
             interval: 0.60, pattern: .taps(count: 1, spacing: 0)),
        Band(maxDistance: 0.70, intensity: 0.65, sharpness: 0.45,
             interval: 0.40, pattern: .taps(count: 2, spacing: 0.10)),
        Band(maxDistance: 0.40, intensity: 0.85, sharpness: 0.65,
             interval: 0.28, pattern: .taps(count: 3, spacing: 0.06)),
        Band(maxDistance: 0.20, intensity: 1.00, sharpness: 0.95,
             interval: 0.22, pattern: .continuousBuzz(duration: 0.18)),
    ]

    /// Distinctive pattern for a person at close range — four taps, widely
    /// spaced, low-sharpness. Tactile signature is unambiguous: "human."
    private let personBand = Band(
        maxDistance: 1.50,
        intensity: 0.90,
        sharpness: 0.25,
        interval: 0.45,
        pattern: .taps(count: 4, spacing: 0.08)
    )

    private var engine: CHHapticEngine?
    private let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private var lastPulseTime: TimeInterval = 0

    private init() { prepareEngine() }

    func update(distance: Float?, isPerson: Bool) {
        guard let d = distance, d.isFinite, d > 0 else { return }

        // Person override takes precedence inside its range.
        if isPerson, d <= personAlertMaxDistance {
            maybeFire(personBand)
            return
        }

        guard d <= silenceBeyond, let band = bandFor(d) else { return }
        maybeFire(band)
    }

    private func maybeFire(_ band: Band) {
        let now = CACurrentMediaTime()
        guard now - lastPulseTime >= band.interval else { return }
        lastPulseTime = now
        fire(band)
    }

    private func bandFor(_ d: Float) -> Band? {
        bands.last(where: { d <= $0.maxDistance })
    }

    private func prepareEngine() {
        guard supportsHaptics else { return }
        do {
            let e = try CHHapticEngine()
            e.resetHandler = { [weak e] in try? e?.start() }
            e.stoppedHandler = { _ in }
            try e.start()
            engine = e
        } catch {
            engine = nil
        }
    }

    private func fire(_ band: Band) {
        guard supportsHaptics, let engine else {
            fireFallback(intensity: band.intensity)
            return
        }

        let intensity = CHHapticEventParameter(parameterID: .hapticIntensity,
                                               value: band.intensity)
        let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness,
                                               value: band.sharpness)

        var events: [CHHapticEvent] = []
        switch band.pattern {
        case .taps(let count, let spacing):
            for i in 0..<count {
                events.append(CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [intensity, sharpness],
                    relativeTime: Double(i) * spacing))
            }
        case .continuousBuzz(let duration):
            events.append(CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [intensity, sharpness],
                relativeTime: 0,
                duration: duration))
        }

        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            try? engine.start()
            fireFallback(intensity: band.intensity)
        }
    }

    private func fireFallback(intensity: Float) {
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        switch intensity {
        case 0.8...: style = .heavy
        case 0.5...: style = .medium
        default:     style = .light
        }
        let gen = UIImpactFeedbackGenerator(style: style)
        gen.prepare()
        gen.impactOccurred(intensity: CGFloat(intensity))
    }
}
