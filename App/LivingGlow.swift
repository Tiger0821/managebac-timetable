import SwiftUI

/* Glow's light on the page, alive: it breathes, its shape drifts, it has
   weight, it notices a finger, and its breath follows the day.

   - It breathes, a slow swell and fade about every five and a half
     seconds, whether it is touched or not.
   - Each pool is three soft blobs that drift round each other on slow
     clocks that never line up, and run together into one shape that keeps
     changing (the shader, GlowField.metal, adds them up), with its bands
     of colour moving in towards the middle.
   - The top light hangs over the Next box and follows it on a spring: it
     trails a swipe, stretches the way it is flung, and wobbles still when
     the page stops. The bottom one rises a third as fast as the page, on a
     softer spring. Pulled past an end, the light at that end swells.
   - Where a finger is down, the top light leans a little towards it and
     brightens, as if it had turned to look.
   - In the last five minutes before a class its breath quickens, to about
     two and a half seconds; while a class is on, it shrinks as the class
     runs out.

   It is drawn on the graphics card at up to sixty frames a second while
   the app is in front, and not at all behind it. With Reduce Motion it is
   the still field (WrappedField), where it rests. */
struct PageGlow: View {
    let key: WrappedKey
    let light: PageLight
    var grain = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            WrappedField(key: key, grain: grain)
        } else {
            LivingGlow(key: key, light: light, grain: grain)
        }
    }
}

/* Where the finger and the day have the page, for the light. The page
   writes it, on every frame of a swipe; the light reads it on each of its
   own frames. */
@Observable
final class PageLight {
    /// The top of the Next box on the screen.
    var boxTop: CGFloat?
    /// How far the page is scrolled from where it rests, up being more: past
    /// the top, it goes below nought, and past the end, over `length`.
    var scrolled: CGFloat = 0
    /// How far it scrolls, from the top to the end.
    var length: CGFloat = 0
    /// Where a finger is on the screen, while one is down.
    var touch: CGPoint?
    /// Minutes until the next class today; nil when there is none today.
    var minutesToNext: Double?
    /// How much of the class on now is still to go, 1 to 0; nil between classes.
    var classLeft: Double?

    /// The light's body, moved frame by frame; not watched.
    @ObservationIgnored let body = GlowBody()

    /// Takes the day's pulse, once a minute.
    func feel(_ snapshot: Snapshot, at now: Date) {
        classLeft = snapshot.current.map { 1 - $0.progress(at: now) }
        minutesToNext = snapshot.isToday ? snapshot.upcoming.first.map { $0.start.timeIntervalSince(now) / 60 } : nil
    }
}

/* The light's body: springs for where it is, the breath's phase, and the
   clock its blobs drift by. Stepped once a frame; asked twice in a frame
   (the page draws it again over the top of the screen), it answers the
   same. */
final class GlowBody {
    private var last: Date?
    private var frame = Frame()

    struct Frame {
        /// The top light's anchor, the Next box's top on the screen, and how much it is stretched by its speed.
        var anchor: Double?
        var stretch = 1.0
        /// How far the top light leans towards a finger.
        var lean = CGPoint.zero
        /// How far the bottom light has come up.
        var rise = 0.0
        /// How much it has noticed a finger, 0 to 1.
        var notice = 0.0
        /// The breath, -1 to 1, and the same a little behind, for the bottom light.
        var breath = 0.0
        var breathBehind = 0.0
        /// Seconds the blobs have drifted for.
        var drift = 0.0
    }

    private var velocity = 0.0
    private var leanVelocity = CGPoint.zero
    private var riseVelocity = 0.0
    private var phase = 0.0

    struct Goals {
        var anchor: Double?
        var lean: CGPoint
        var rise: Double
        var touching: Bool
        /// Seconds a breath takes.
        var period: Double
    }

    func step(at date: Date, toward goals: Goals) -> Frame {
        let dt = last.map { date.timeIntervalSince($0) } ?? 0
        // the second ask in the same frame, or a clock gone back: as it was
        if last != nil && dt < 0.004 { return frame }
        last = date
        let step = min(dt, 1.0 / 30)

        // where the box is: on a spring a little under critical, so it trails, overshoots a touch and settles
        if let goal = goals.anchor {
            var y = frame.anchor ?? goal
            for _ in 0..<2 {
                let h = step / 2
                velocity += (170 * (goal - y) - 16 * velocity) * h
                y += velocity * h
            }
            frame.anchor = y
            frame.stretch = 1 + min(0.45, abs(velocity) / 2600)
        }
        // the lean and the rise, softer
        leanVelocity.x += (60 * (goals.lean.x - frame.lean.x) - 13 * leanVelocity.x) * step
        leanVelocity.y += (60 * (goals.lean.y - frame.lean.y) - 13 * leanVelocity.y) * step
        frame.lean.x += leanVelocity.x * step
        frame.lean.y += leanVelocity.y * step
        riseVelocity += (55 * (goals.rise - frame.rise) - 15 * riseVelocity) * step
        frame.rise += riseVelocity * step
        frame.notice += ((goals.touching ? 1 : 0) - frame.notice) * (1 - exp(-step * 6))

        phase += step * 2 * .pi / goals.period
        frame.breath = sin(phase)
        frame.breathBehind = sin(phase - 1.3)
        frame.drift += step
        return frame
    }
}

private struct LivingGlow: View {
    let key: WrappedKey
    let light: PageLight
    var grain = true
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: scenePhase != .active)) { context in
                let field = layout(in: geo.size, at: context.date)
                Rectangle()
                    .colorEffect(ShaderLibrary.glowField(.floatArray(field.blobs), .floatArray(field.groups),
                                                         .floatArray(ramp), .float3(ground.x, ground.y, ground.z),
                                                         .float(field.time)))
            }
        }
        .overlay {
            if grain, let tile = WrappedGrain.tiles.first {
                Image(decorative: tile, scale: 2)
                    .resizable(resizingMode: .tile)
                    .blendMode(.overlay)
                    .opacity(0.4)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var ramp: [Float] { key.ramp.flatMap { [Float($0.x), Float($0.y), Float($0.z)] } }
    private var ground: SIMD3<Float> { SIMD3<Float>(Wrapped.groundRGB) }

    private struct Field {
        var blobs: [Float] = []
        var groups: [Float] = []
        var time: Float = 0
    }

    /* The blobs for this frame: where the page and the finger are, run
       through the light's body. As WrappedField has them where they rest:
       a pool over the top, hung over the Next box, and one rising from the
       bottom right; `base` is the screen's width, but no more than a
       phone's worth for each 874 points of height. */
    private func layout(in size: CGSize, at date: Date) -> Field {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0 else { return Field() }
        let base = min(w, h * 0.46)
        let restAnchor = 0.6 * base - 0.22 * base

        // where the top light would be, still, for the lean towards a finger
        let anchor = light.boxTop.map(Double.init)
        let centre = CGPoint(x: w / 2, y: (anchor ?? restAnchor) - 0.6 * base)
        var lean = CGPoint.zero
        if let touch = light.touch {
            let pull = 0.14, most = 46.0
            lean = CGPoint(x: max(-most, min(most, (touch.x - centre.x) * pull)),
                           y: max(-most, min(most, (touch.y - centre.y) * pull)))
        }
        // the breath: five and a half seconds, quickening to two and a half over the last five minutes before a class
        var period = 5.5
        if let minutes = light.minutesToNext, minutes >= 0, minutes < 5 {
            period = 2.5 + 3 * minutes / 5
        }
        // pulled past the top, the box comes down with the finger; its light lags well behind, so it doesn't flood the screen
        let pullTop = max(0, -Double(light.scrolled))
        let f = light.body.step(at: date, toward: .init(anchor: anchor.map { $0 - 0.75 * pullTop }, lean: lean,
                                                       rise: min(max(0, Double(light.scrolled)) / 3, 220),
                                                       touching: light.touch != nil, period: period))

        // pulled past an end, that end swells and brightens: the top only a little, as it is over the words
        func swell(_ pull: Double) -> (size: Double, light: Double) {
            let pull = max(0, pull)
            return (1 + min(0.6, pull / 320), min(1, pull / 140))
        }
        let top = (size: 1 + min(0.15, pullTop / 900), light: min(0.3, pullTop / 500))
        let end = swell(Double(light.scrolled - light.length))
        // while a class is on, the light shrinks as it runs out
        let running = light.classLeft.map { 0.72 + 0.28 * $0 } ?? 1

        var field = Field(time: Float(f.drift))
        func group(_ blobs: [(x: Double, y: Double, spread: Double, strength: Double)], scale: Double) {
            field.groups += [Float(field.blobs.count / 4), Float(blobs.count), Float(scale)]
            for b in blobs { field.blobs += [Float(b.x), Float(b.y), Float(b.spread), Float(b.strength)] }
        }
        let t = f.drift
        let tau = 2 * Double.pi

        // the top light: a core and two that drift round it, pulled apart up and down by its speed
        do {
            let spread = 0.46 * base * top.size * running * (1 + 0.06 * f.breath)
            let strength = (0.8 + 0.2 * top.light + 0.12 * f.notice) * (1 + 0.08 * f.breath)
            let x = w / 2 + f.lean.x
            let y = (f.anchor ?? restAnchor) - 0.6 * base + f.lean.y
            let pulled = (f.stretch - 1) * spread * 1.4
            group([(x, y, spread, strength * 0.74),
                   (x + cos(t * tau / 13) * 0.4 * spread, y + sin(t * tau / 17) * 0.24 * spread - pulled,
                    spread * 0.62, strength * 0.34),
                   (x - cos(t * tau / 19 + 2) * 0.44 * spread, y + sin(t * tau / 11 + 1) * 0.28 * spread + pulled,
                    spread * 0.56, strength * 0.3)],
                  scale: base)
        }
        // the bottom light, breathing a little behind the top one
        do {
            let spread = 0.62 * base * end.size * (1 + 0.05 * f.breathBehind)
            let strength = (1 + 0.15 * end.light) * (1 + 0.07 * f.breathBehind)
            let x = w + 0.05 * base
            let y = h + 0.22 * base - f.rise
            group([(x, y, spread, strength * 0.76),
                   (x - 0.42 * spread + cos(t * tau / 23) * 0.2 * spread, y - 0.3 * spread + sin(t * tau / 14) * 0.22 * spread,
                    spread * 0.6, strength * 0.32),
                   (x - 0.1 * spread + sin(t * tau / 16 + 3) * 0.3 * spread, y - 0.5 * spread + cos(t * tau / 21) * 0.2 * spread,
                    spread * 0.5, strength * 0.26)],
                  scale: base)
        }
        return field
    }
}

/* A finger anywhere on the page, for the light to lean towards: a press
   recognised the moment it lands and followed until it lifts, alongside
   everything else, and taking nothing from it (the page still scrolls,
   the buttons still press). */
struct TouchWatch: UIGestureRecognizerRepresentable {
    let action: (CGPoint?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Alongside {
        Alongside()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0
        recognizer.allowableMovement = .greatestFiniteMagnitude
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: action(recognizer.location(in: nil))
        default: action(nil)
        }
    }

    final class Alongside: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
