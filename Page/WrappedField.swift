import SwiftUI

/* Glow's backdrop: two soft pools of light behind the page, run through
   the key's ramp of eight colours (`WrappedKey.ramp`), so the faint edge of
   the light is a dark halo that melts into the ground and its brightest
   core climbs to the palest tint of the key, like a thermal image. One
   hangs over the top of the screen and one rises from a bottom corner; the
   middle is left dark, and the boxes go there.

   This is the light where it rests, still: Setup, Settings, the small
   pictures of the look, the Mac, and the iPhone's page with Reduce Motion
   on. Elsewhere on the iPhone's page the same two pools are alive
   (LivingGlow, in the app): they breathe, drift, trail the finger and
   follow the day. Over it goes a fine grain, still. */

struct WrappedField: View {
    enum Kind {
        /// The page: a pool over the top and one rising from the bottom right.
        case page
        /// Setup, Settings and the look question: a pool rising from the bottom, and faint glows in the top corners.
        case question
        /// A small picture of the look: one pool, low in the middle.
        case swatch
    }

    let key: WrappedKey
    var kind = Kind.page
    var grain = true

    var body: some View {
        Canvas { gc, size in
            gc.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Wrapped.ground))
            gc.blendMode = .lighten
            if kind == .question {
                // the words of a question start at the top, so the art keeps to the bottom and
                // the top has only Wrapped's corner glows, faint enough to read over
                let reach = min(size.width, size.height * 0.46) * 0.9
                for corner in [CGPoint(x: 0, y: 0), CGPoint(x: size.width, y: 0)] {
                    gc.fill(Path(ellipseIn: CGRect(x: corner.x - reach, y: corner.y - reach, width: reach * 2, height: reach * 2)),
                            with: .radialGradient(Gradient(colors: [key.cornerGlow, Wrapped.ground]), center: corner,
                                                  startRadius: 0, endRadius: reach))
                }
            }
            for pool in pools(in: size) {
                let reach = pool.spread * 2
                let circle = CGRect(x: pool.center.x - reach, y: pool.center.y - reach, width: reach * 2, height: reach * 2)
                gc.fill(Path(ellipseIn: circle),
                        with: .radialGradient(key.pool(spread: pool.spread, scale: pool.scale, peak: pool.peak), center: pool.center,
                                              startRadius: 0, endRadius: reach))
            }
        }
        // drawn on the graphics card: on the page it is drawn again on every frame of a swipe
        .drawingGroup()
        .overlay {
            if grain { Grain() }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One pool of light: where it is, how far it spreads, and the scale its ripples are measured on.
    private struct Pool {
        var center: CGPoint
        var spread: Double
        var scale: Double
        /// How bright its core gets (`WrappedKey.pool`).
        var peak = 1.0
    }

    /* Where the pools are, for a screen of this size. Their size goes by the
       screen's width, but no more than a phone's worth of it for each 874
       points of height, so on an iPad or a Mac window they keep to the
       edges and the corner rather than filling the middle. */
    private func pools(in size: CGSize) -> [Pool] {
        let w = size.width, h = size.height
        switch kind {
        case .page:
            let base = min(w, h * 0.46)
            // the top one a shade dimmer: the day's name and the weather are over it, in white.
            // It is the Next box's light: the box's top is about 0.6 of `base` under it
            return [Pool(center: CGPoint(x: w / 2, y: -0.22 * base), spread: 0.46 * base, scale: base, peak: 0.8),
                    Pool(center: CGPoint(x: w + 0.05 * base, y: h + 0.22 * base), spread: 0.62 * base, scale: base)]
        case .question:
            let base = min(w, h * 0.46)
            // low and small: the boxes of Settings scroll over it, and their words stay readable
            return [Pool(center: CGPoint(x: w / 2, y: h + 0.25 * base), spread: 0.45 * base, scale: base)]
        case .swatch:
            return [Pool(center: CGPoint(x: w / 2, y: h * 0.62), spread: 0.55 * w, scale: w)]
        }
    }
}

/// The grain (WrappedGrain), held still.
private struct Grain: View {
    var body: some View {
        if let tile = WrappedGrain.tiles.first {
            Image(decorative: tile, scale: 2)
                .resizable(resizingMode: .tile)
                .blendMode(.overlay)
                .opacity(0.4)
        }
    }
}
