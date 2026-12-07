import SwiftUI

/* Glow's colours and art, wherever they are drawn: the app's page
   (PageLook, WrappedField), and the widgets and the Live Activity, which
   take the look the app last picked (SharedLook). */

/* Glow's key colour, and the ramp of light its art runs through. Five
   presets, or a colour of the person's own, stored as "#RRGGBB". Lilac,
   coral and lime are Wrapped's, their glows made by hand; the others' are
   worked out from the key (KeyColours). */
struct WrappedKey: RawRepresentable, Hashable, Identifiable, Sendable {
    let rawValue: String
    private let keyRGB: SIMD3<Double>
    private let cornerRGB: SIMD3<Double>

    /* The glow's eight colours, from the dark halo at its faint edge to the
       hottest core. Each keeps to its key's own family, warming a little
       towards the middle as a lit thing does: lilac from indigo through
       violet to a pale rose, coral from oxblood to apricot, lime from moss to
       cream. (Wrapped's own ramps left the hue: lilac's glowed green and gold,
       so the page picked as lilac read green.) */
    let ramp: [SIMD3<Double>]

    var id: String { rawValue }
    static let key = "lookKey"

    static let lilac = WrappedKey(preset: "lilac", key: 0x968EF1, corner: 0x2E2454,
                                  ramp: [0x221C42, 0x34289A, 0x5641D8, 0x7A63F0, 0xA07FF2, 0xC69AE8, 0xE6BCE6, 0xFBE4F0])
    static let coral = WrappedKey(preset: "coral", key: 0xEB7D81, corner: 0x382124,
                                  ramp: [0x3A1A1E, 0x7A2430, 0xB8363F, 0xE0575A, 0xF07B6E, 0xF6A07E, 0xFBC59A, 0xFFE7C8])
    static let lime = WrappedKey(preset: "lime", key: 0xC9F56C, corner: 0x303621,
                                 ramp: [0x1F2E14, 0x2F5A1E, 0x4C8A26, 0x77B52E, 0xA2D93E, 0xC9F06A, 0xE4F79E, 0xF7FFD6])
    static let gold = WrappedKey(preset: "gold", key: 0xF5C04E)
    static let sky = WrappedKey(preset: "sky", key: 0x72C2F7)
    /// Round the colour wheel from lilac.
    static let presets = [lilac, coral, gold, lime, sky]

    private init(preset name: String, key: UInt32, corner: UInt32? = nil, ramp: [UInt32]? = nil) {
        rawValue = name
        keyRGB = rgb(key)
        cornerRGB = corner.map(rgb) ?? KeyColours.corner(for: rgb(key))
        self.ramp = ramp?.map(rgb) ?? KeyColours.ramp(for: rgb(key))
    }

    /// A colour of the person's own. Words are in it, lifted if need be till
    /// they read on the ground; the glow, corners and boxes are worked out from it.
    init(own picked: SIMD3<Double>) {
        let byte = (picked.clamped(lowerBound: .zero, upperBound: .one) * 255).rounded(.toNearestOrAwayFromZero)
        let color = byte / 255
        rawValue = String(format: "#%02X%02X%02X", Int(byte.x), Int(byte.y), Int(byte.z))
        keyRGB = KeyColours.readable(color, on: Wrapped.groundRGB)
        cornerRGB = KeyColours.corner(for: color)
        ramp = KeyColours.ramp(for: color)
    }

    init?(rawValue: String) {
        if let preset = Self.presets.first(where: { $0.rawValue == rawValue }) {
            self = preset
        } else if rawValue.hasPrefix("#"), rawValue.count == 7, let hex = UInt32(rawValue.dropFirst(), radix: 16) {
            self.init(own: rgb(hex))
        } else {
            return nil
        }
    }

    static func == (a: Self, b: Self) -> Bool { a.rawValue == b.rawValue }
    func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }

    /// One the person picked, not a preset.
    var isOwn: Bool { rawValue.hasPrefix("#") }

    var title: String { isOwn ? "Yours" : rawValue.capitalized }

    /// Every word and number on the page. 6.0, 6.3 and 13.6 to 1 on the ground
    /// for lilac, coral and lime; 6 to 1 at the least for any other.
    var color: Color { Color(rgb: keyRGB) }

    /// The soft light Wrapped leaves in a page's corners when the art is elsewhere.
    var cornerGlow: Color { Color(rgb: cornerRGB) }

    /// A box on the page: the ground raised a step, with a touch of the key in it,
    /// so the boxes belong to the colour picked. Solid: the words on it never have
    /// the glow moving about behind them.
    var panel: Color {
        let raised = SIMD3<Double>(repeating: 0x27) / 255
        return Color(rgb: raised + (keyRGB - raised) * 0.06)
    }

    /* A point of the glow, from how bright the light is there, 0 to 1: the
       ground where there is next to none, then up the ramp, as After
       Effects' Colorama does with a blurred shape. */
    func fieldColor(_ intensity: Double) -> Color {
        let ramp = ramp
        let amount = min(1, max(0, (intensity - 0.03) / 0.15))
        let step = min(0.999, max(0, (intensity - 0.03) / 0.85)) * Double(ramp.count - 1)
        let below = Int(step), fraction = step - Double(below)
        let color = ramp[below] + (ramp[min(ramp.count - 1, below + 1)] - ramp[below]) * fraction
        return Color(rgb: Wrapped.groundRGB + (color - Wrapped.groundRGB) * amount)
    }

    /* One pool of the art as a radial gradient, reaching twice `spread` from
       its middle: the ramp read out along the radius, from the core to where
       it has faded into the ground. The light falls off softly and is a
       little rippled, on a scale of `scale` points, so the ramp's colours
       lie in bands; `time` moves the bands in towards the middle. */
    /// `peak` is how bright its core gets, 1 being the ramp's palest colour.
    func pool(spread: Double, scale: Double, time: Double = 0, peak: Double = 1) -> Gradient {
        let steps = 40
        let stops = (0...steps).map { step in
            let along = Double(step) / Double(steps)
            let r = along * spread * 2
            let light = peak * exp(-pow(r / spread, 2)) * (0.86 + 0.14 * cos(r / scale * 15 - time * 1.16))
            return Gradient.Stop(color: fieldColor(light), location: along)
        }
        return Gradient(stops: stops)
    }
}

/// Wrapped's colours that are the same whatever the key.
enum Wrapped {
    static let groundRGB = rgb(0x1C1C1C)
    /// The page, behind everything.
    static let ground = Color(rgb: groundRGB)
    /// Words on a key-coloured or a white fill.
    static let onKey = Color(rgb: groundRGB)
    /// Behind a control with nothing else to it: the ground, a little see-through.
    static let scrim = Color(rgb: groundRGB).opacity(0.65)
    /// The second half of a line of chrome.
    static let whiteMuted = Color.white.opacity(0.62)
}

private func rgb(_ hex: UInt32) -> SIMD3<Double> {
    SIMD3(Double(hex >> 16 & 0xFF), Double(hex >> 8 & 0xFF), Double(hex & 0xFF)) / 255
}

private extension Color {
    init(rgb: SIMD3<Double>) {
        self.init(.sRGB, red: rgb.x, green: rgb.y, blue: rgb.z)
    }
}

/* A line under Glow that never ends in "…". Too long for its room, it is
   set in a narrower cut of the same face: Glow's wide one, then the
   standard, the condensed and the compressed, and only past those
   smaller. The letters keep their shapes; each width is the typeface's
   own, not a squeeze. */
struct NarrowingText: View {
    let text: String
    /// The face at a width.
    let font: (Font.Width) -> Font
    /// How small the compressed cut may go, as a last resort.
    var smallest: CGFloat = 0.6

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(.expanded)
            line(.standard)
            line(.condensed)
            line(.compressed)
                .minimumScaleFactor(smallest)
        }
    }

    private func line(_ width: Font.Width) -> some View {
        Text(text)
            .font(font(width))
            .lineLimit(1)
    }
}

extension Font {
    /// Glow's heavy face: names, numbers, the data in a sentence.
    static func heavy(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .black).width(.expanded)
    }

    /// Its light face: the words round the data, and the boxes' titles.
    static func light(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .regular).width(.expanded)
    }

    /// The heavy face at a size given outright, for the Live Activity, which sets every size.
    static func heavy(size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.expanded)
    }
}

/* Wrapped's grain: one to two device pixels of grey noise, laid over the
   art with an overlay blend so it shows most on the colour and hardly on
   the ground. Six tiles of it are made once; the page takes them in turn,
   twelve a second, and a widget, which can't move, takes the first. */
enum WrappedGrain {
    static let tiles: [CGImage] = (0..<6).compactMap { _ in noise(side: 256) }

    private static func noise(side: Int) -> CGImage? {
        let bytes = (0..<side * side).map { _ in UInt8(128 + Int.random(in: -45...45)) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

// MARK: - Widgets and the Live Activity

/* The look the widgets and the Live Activity are drawn in. They can't see
   the app's own settings, so the app writes the look here, in the defaults
   it shares with them, each time it is picked: the key colour under
   Glow, or "pixel". */
enum SharedLook {
    private static let storeKey = "widgetLook"
    private static var defaults: UserDefaults { UserDefaults(suiteName: Profile.group) ?? .standard }

    /// Glow's key when that is the look; nil for Pixel.
    static var key: WrappedKey? {
        defaults.string(forKey: storeKey).flatMap(WrappedKey.init(rawValue:))
    }

    /// Records the look picked in the app, nil being Pixel; true when that is a change.
    @discardableResult
    static func save(_ key: WrappedKey?) -> Bool {
        let value = key?.rawValue ?? "pixel"
        guard defaults.string(forKey: storeKey) != value else { return false }
        defaults.set(value, forKey: storeKey)
        return true
    }
}

extension EnvironmentValues {
    /// Glow's key colour where a widget or the Live Activity is drawn in it; nil for Pixel.
    @Entry var wrappedKey: WrappedKey? = nil
}

extension Color {
    /// This colour in Pixel; under Glow, the key, which every word and number is in.
    func keyed(_ key: WrappedKey?) -> Color { key?.color ?? self }
}

/* Glow where nothing can move: behind a widget, and behind the
   Live Activity on the Lock Screen. The ground, and one pool of the art
   rising from the bottom right-hand corner, low, so the words keep to the
   dark; it is the page's bottom pool, held still. A widget has grain over
   it as the page does. The Live Activity has none: everything it draws is
   saved to a file with a limit on its size (see BlockPanel), and grain is
   a picture. */
struct WrappedCorner: View {
    let key: WrappedKey
    var grain = true

    var body: some View {
        GeometryReader { geo in
            let spread = 0.42 * min(geo.size.width, geo.size.height, 180)
            let center = CGPoint(x: geo.size.width + 0.1 * spread, y: geo.size.height + 0.35 * spread)
            ZStack {
                Wrapped.ground
                RadialGradient(gradient: key.pool(spread: spread, scale: spread * 2),
                               center: UnitPoint(x: center.x / max(1, geo.size.width), y: center.y / max(1, geo.size.height)),
                               startRadius: 0, endRadius: spread * 2)
                if grain, let tile = WrappedGrain.tiles.first {
                    Image(decorative: tile, scale: 2)
                        .resizable(resizingMode: .tile)
                        .blendMode(.overlay)
                        .opacity(0.4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
