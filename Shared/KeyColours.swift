import Foundation

/* Glow's colours, worked out from a key colour alone. Lilac, coral and
   lime have theirs made by hand (WrappedKey); the other presets and a
   colour of the person's own have theirs made here, in Oklab, where equal
   steps of lightness look equal. The ramp climbs from a dark halo to a pale
   core in the key's own hue, most vivid a little below the middle and
   faint at both ends, and warms towards gold as it brightens, as the
   hand-made ones do. */
enum KeyColours {
    /// Lightness 0 to 1, chroma, and hue in degrees.
    struct LCh {
        var l: Double, c: Double, h: Double
    }

    /// The glow's eight colours for a key, from the dark halo to the hottest core.
    static func ramp(for key: SIMD3<Double>) -> [SIMD3<Double>] {
        let k = lch(key)
        // the key's own lightness falls a little past the middle of the ramp
        let lifted = (min(0.92, max(0.5, k.l)) - 0.26) / 0.69
        let bend = min(1.1, max(0.55, log(lifted) / log(0.62)))
        // warms towards gold, the short way round: barely, for a hue already near it, and by 45° at most
        let away = turn(from: k.h, to: 75)
        let drift = (away < 0 ? -1 : 1) * min(45, away * away / 120)
        return (0..<8).map { step in
            let t = Double(step) / 7
            let rise = t < 0.4 ? sin(t / 0.4 * .pi / 2) : cos((t - 0.4) / 0.6 * .pi / 2)
            let vivid = t < 0.4 ? 0.4 + 0.95 * rise : 0.3 + 1.05 * rise
            let warm = smooth(min(1, max(0, (t - 0.35) / 0.65)))
            return fit(LCh(l: 0.26 + 0.69 * pow(t, bend), c: k.c * vivid, h: k.h + drift * warm))
        }
    }

    /// The soft light left in a page's corners: the key, dark and quiet.
    static func corner(for key: SIMD3<Double>) -> SIMD3<Double> {
        let k = lch(key)
        return fit(LCh(l: 0.3, c: min(0.06, 0.35 * k.c), h: k.h))
    }

    /// The key lifted, if it must be, till words in it read on `ground` at `ratio` to 1, and the ground's colour reads on it.
    static func readable(_ key: SIMD3<Double>, on ground: SIMD3<Double>, ratio: Double = 6) -> SIMD3<Double> {
        let floor = ratio * (luminance(ground) + 0.05) - 0.05
        guard luminance(key) < floor else { return key }
        var k = lch(key), color = key
        while luminance(color) < floor, k.l < 1 {
            k.l = min(1, k.l + 0.01)
            color = fit(k)
        }
        return color
    }

    /// How bright a colour looks, 0 to 1, as WCAG reckons contrast.
    static func luminance(_ rgb: SIMD3<Double>) -> Double {
        let linear = rgb.map(toLinear)
        return 0.2126 * linear.x + 0.7152 * linear.y + 0.0722 * linear.z
    }

    static func lch(_ rgb: SIMD3<Double>) -> LCh {
        let r = toLinear(rgb.x), g = toLinear(rgb.y), b = toLinear(rgb.z)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
        let bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        let hue = atan2(bb, a) * 180 / .pi
        return LCh(l: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                   c: (a * a + bb * bb).squareRoot(), h: hue < 0 ? hue + 360 : hue)
    }

    /// A colour as sRGB, its chroma lowered till it is one a screen can show.
    static func fit(_ color: LCh) -> SIMD3<Double> {
        if let shown = srgb(color) { return shown }
        var low = 0.0, high = color.c
        for _ in 0..<18 {
            let mid = (low + high) / 2
            if srgb(LCh(l: color.l, c: mid, h: color.h)) != nil { low = mid } else { high = mid }
        }
        return srgb(LCh(l: color.l, c: low, h: color.h)) ?? SIMD3(repeating: min(1, max(0, color.l)))
    }

    /// sRGB, or nil when the colour is outside it.
    private static func srgb(_ color: LCh) -> SIMD3<Double>? {
        let a = color.c * cos(color.h * .pi / 180), b = color.c * sin(color.h * .pi / 180)
        let l = pow(color.l + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(color.l - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(color.l - 0.0894841775 * a - 1.2914855480 * b, 3)
        let linear = SIMD3(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                           -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                           -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
        let slack = 0.0005
        guard linear.min() >= -slack, linear.max() <= 1 + slack else { return nil }
        return linear.map { fromLinear(min(1, max(0, $0))) }
    }

    /// The short way round the wheel from one hue to another, in degrees, -180 to 180.
    private static func turn(from: Double, to: Double) -> Double {
        let d = (to - from).truncatingRemainder(dividingBy: 360)
        return d > 180 ? d - 360 : d < -180 ? d + 360 : d
    }

    private static func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
    private static func toLinear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    private static func fromLinear(_ c: Double) -> Double { c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055 }
}

private extension SIMD3 where Scalar == Double {
    func map(_ transform: (Double) -> Double) -> SIMD3<Double> {
        SIMD3(transform(x), transform(y), transform(z))
    }
}
