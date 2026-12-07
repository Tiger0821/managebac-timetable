import SwiftUI

/* The page's look, asked the first time the app is opened and changed in
   Settings after that.

   Pixel is the page as it always was: the weather outside painted as pixel
   art, with Liquid Glass boxes over it.

   Glow (stored as "glassmorphism", its first name) began as Spotify
   Wrapped '26 in glass and keeps what worked of it: one near-black ground,
   #1C1C1C; one key colour, lilac, coral or lime, picked in Settings; a
   wide face, SF Pro Expanded, heavy for names and figures and light for
   the words between them ("Physics HL ends in 23 min"); and a glow of the
   key at the top and bottom of the screen (`WrappedField`). Its rules:
   - the boxes are solid, the ground raised a step with a touch of the key
     in it (`WrappedKey.panel`): words never sit on the glow;
   - glass is for the controls that float over the glow (the weather, the
     gear), and it is Apple's Liquid Glass, so they bend the colour behind
     them; frosted boxes with a hairline round them over a black middle
     were grey cards, and over the glow they were a smear behind the words;
   - one lit thing: the box that says what is on now or next is filled in
     the key, and the glow over it is its light. Everything else is white
     or grey, the picked day and the boxes' titles too;
   - names are set in the face as they are, never stretched to a length;
   - the glow is the one thing alive (LivingGlow): it breathes, its shape
     drifts, it trails the Next box on a spring, leans towards a finger,
     and quickens before a class; the boxes and words never move by
     themselves, but for a new sentence rising into place. With Reduce
     Motion the glow is still too.
   The widgets and the Live Activity take the look too, still, with the
   glow in one corner (WrappedCorner); the colours they share with the page
   are in Shared/WrappedLook.swift. The Apple Watch and the iPad's idle
   room stay pixel art. */
enum PageLook: String, CaseIterable, Identifiable {
    case pixel, glassmorphism

    var id: Self { self }

    var title: String {
        switch self {
        case .pixel: "Pixel"
        case .glassmorphism: "Glow"
        }
    }

    var detail: String {
        switch self {
        case .pixel: "The sky, as it was"
        case .glassmorphism: "Dark, lit in one colour"
        }
    }

    static let key = "look"
    /// Whether the look has been asked for: in setup, or once on opening
    /// for those who set up before there was a choice.
    static let askedKey = "lookAsked"
}

// MARK: - The look, on the page

/// The look in use, and its key colour, for the page's parts to draw themselves in.
struct PageStyle: Equatable {
    var look = PageLook.pixel
    var key = WrappedKey.lilac

    var isGlass: Bool { look == .glassmorphism }
    var keyColor: Color { key.color }

    /// A colour of the pixel look, or, under Glow, the key that every word is in.
    func tint(_ color: Color) -> Color { isGlass ? keyColor : color }
}

extension EnvironmentValues {
    @Entry var pageStyle = PageStyle()
    /// Whether what is drawn sits on a box filled in the key, where Glow's key-coloured
    /// marks (titles, rules, the timer line) are drawn in the ground's colour instead.
    @Entry var onKeyFill = false
}

extension View {
    /// A box on the page: Liquid Glass, tinted, in the pixel look; under Glow, the
    /// solid panel, or filled in the key (`filled`), its words then in the ground's colour.
    func box(tint: Color? = nil, cornerRadius: CGFloat = 28, filled: Bool = false) -> some View {
        modifier(BoxSurface(tint: tint, cornerRadius: cornerRadius, filled: filled))
    }

    /// A box's title: in capitals and its colour in the pixel look; under
    /// Glow, light, wide and spaced, in the key, with no symbol.
    func boxTitle(_ tint: Color) -> some View {
        modifier(BoxTitle(tint: tint))
    }

    /// Under Glow, every word and control in the key; the pixel look as it was.
    func keyInk() -> some View {
        modifier(KeyInk())
    }

    /// Under Glow, the boxes' words in white, so the key is left to the clock,
    /// the date, the day picked and the boxes' titles; in the pixel look, nothing.
    func whiteInk() -> some View {
        modifier(WhiteInk())
    }

    /// The second voice of a box's words (the room and teacher, a date): the system's
    /// secondary, or on a box filled in the key, the ground's colour a shade down, which
    /// the secondary's grey sank into.
    func quiet() -> some View {
        modifier(QuietInk())
    }

    /// Glow's glass, for a pill or a round button floating over the glow: Apple's
    /// Liquid Glass, which bends the colour behind it. `interactive` for a button,
    /// so it gives under the finger.
    func glassPill(interactive: Bool = false) -> some View {
        glassEffect(.regular.interactive(interactive), in: .capsule)
    }

    /// Names and numbers: as given in the pixel look, and wide and heavy under Glow.
    func display(_ font: Font) -> some View {
        modifier(DisplayFont(font: font))
    }
}

/* How round a box is drawn in the look. Under Glow every box is
   28 points round on Apple's continuous corner (the squircle, whose curve
   eases in rather than starting at once as a circle's arc does), and what
   sits inside one is rounded concentrically: its radius is the box's less
   the gap between them, so the two curves run parallel. */
extension PageStyle {
    static let glassRadius: CGFloat = 28

    func boxRadius(_ pixel: CGFloat) -> CGFloat { isGlass ? Self.glassRadius : pixel }

    /// The radius of a shape inset `gap` points inside a box, so its corner follows the box's.
    func innerRadius(_ pixel: CGFloat, gap: CGFloat) -> CGFloat {
        isGlass ? max(0, Self.glassRadius - gap) : pixel
    }

    /* Under Glow on the phone, the day's picker and its classes sit straight
       on the page, out of a box: the day is what the page is for, and it was
       one more box of five the same. The Mac keeps them boxed, as each is
       half a window there and the box is what holds it together. */
    var bareDay: Bool {
        #if os(macOS)
        false
        #else
        isGlass
        #endif
    }
}

/// A shape a Glow box leaves out of its panel, so the page behind shows through: a hollow figure (`HollowNumber`).
struct CutOut: Sendable {
    let bounds: Anchor<CGRect>
    /// The shape, in the bounds' own space.
    let path: Path
}

struct CutOutKey: PreferenceKey {
    static let defaultValue: [CutOut] = []
    static func reduce(value: inout [CutOut], nextValue: () -> [CutOut]) {
        value += nextValue()
    }
}

private struct BoxSurface: ViewModifier {
    let tint: Color?
    let cornerRadius: CGFloat
    let filled: Bool
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            let shape = RoundedRectangle(cornerRadius: style.boxRadius(cornerRadius), style: .continuous)
            if filled {
                content
                    .foregroundStyle(Wrapped.onKey)
                    .environment(\.onKeyFill, true)
                    .background { shape.fill(style.keyColor) }
            } else {
                // the panel, with any hollow figure in the box cut out of it, so the page shows through
                content
                    .backgroundPreferenceValue(CutOutKey.self) { cuts in
                        GeometryReader { geo in
                            shape.fill(style.key.panel)
                                .mask {
                                    ZStack(alignment: .topLeading) {
                                        Rectangle()
                                        ForEach(Array(cuts.enumerated()), id: \.offset) { _, cut in
                                            let frame = geo[cut.bounds]
                                            cut.path
                                                .offsetBy(dx: frame.minX, dy: frame.minY)
                                                .fill(.black)
                                                .blendMode(.destinationOut)
                                        }
                                    }
                                    .compositingGroup()
                                }
                        }
                    }
                    .transformPreference(CutOutKey.self) { $0 = [] }
            }
        } else {
            content.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
        }
    }
}

private struct BoxTitle: ViewModifier {
    let tint: Color
    @Environment(\.pageStyle) private var style

    @Environment(\.onKeyFill) private var onKeyFill

    func body(content: Content) -> some View {
        if style.isGlass {
            content
                .labelStyle(.titleOnly)
                .font(.light(boxTitleStyle))
                .tracking(0.6)
                // grey, not the key: the key is the Next box's and its light's alone
                .foregroundStyle(onKeyFill ? AnyShapeStyle(Wrapped.onKey.opacity(0.72)) : AnyShapeStyle(.secondary))
        } else {
            content
                .font(.boxTitle)
                .textCase(.uppercase)
                .foregroundStyle(tint)
        }
    }

    private var boxTitleStyle: Font.TextStyle {
        #if os(macOS)
        .callout
        #else
        .footnote
        #endif
    }
}

private struct QuietInk: ViewModifier {
    @Environment(\.onKeyFill) private var onKeyFill

    func body(content: Content) -> some View {
        content.foregroundStyle(onKeyFill ? AnyShapeStyle(Wrapped.onKey.opacity(0.72)) : AnyShapeStyle(.secondary))
    }
}

private struct KeyInk: ViewModifier {
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            content
                .foregroundStyle(style.keyColor)
                .tint(style.keyColor)
        } else {
            content
        }
    }
}

private struct WhiteInk: ViewModifier {
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

private struct DisplayFont: ViewModifier {
    let font: Font
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        content.font(style.isGlass ? font.weight(.black).width(.expanded) : font)
    }
}

/// The rule between the rows of a list: a hairline of white, faint.
struct KeyRule: View {
    @Environment(\.pageStyle) private var style
    @Environment(\.onKeyFill) private var onKeyFill

    var body: some View {
        Rectangle()
            .fill(onKeyFill ? Wrapped.onKey.opacity(0.2) : Color.white.opacity(0.12))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// The timer line: thin, filling from the left as the time runs; white, or on a
/// box filled in the key, the ground's colour.
struct TimerLine: View {
    let progress: Double
    @Environment(\.onKeyFill) private var onKeyFill

    var body: some View {
        let ink = onKeyFill ? Wrapped.onKey : .white
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(ink.opacity(0.18))
                Capsule().fill(ink)
                    .frame(width: geo.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Choosing it

/* The two looks side by side, each a small picture of itself, ringed when
   it is the one; and under Glow, its key colours. The same
   in setup, in the question asked once on opening, and in Settings. */
struct LookChoice: View {
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @AppStorage(WrappedKey.key) private var key = WrappedKey.lilac

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ForEach(PageLook.allCases) { option in
                    tile(option)
                }
            }
            if look == .glassmorphism {
                KeyPicker(selection: $key)
                    .transition(.opacity)
            }
        }
    }

    private func tile(_ option: PageLook) -> some View {
        let chosen = option == look
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            withAnimation(.snappy) { look = option }
        } label: {
            VStack(spacing: 8) {
                LookSwatch(look: option, key: key)
                    .frame(height: 96)
                    .clipShape(.rect(cornerRadius: 8, style: .continuous))
                Text(option.title)
                    .font(option == .glassmorphism ? .heavy(.subheadline) : .subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(option.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .background(.ultraThinMaterial, in: shape)
        .overlay {
            shape.strokeBorder(chosen ? (look == .glassmorphism ? key.color : Color.accentColor) : Color.primary.opacity(0.14),
                               lineWidth: chosen ? 2.5 : 1)
        }
        .accessibilityLabel("\(option.title), \(option.detail)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/* Glow's key colour: five presets, each a dot of itself, and a sixth dot,
   Yours, that opens the colour picker. The page takes a picked colour as
   it is picked; its glow, corners and boxes are worked out from it. */
struct KeyPicker: View {
    @Binding var selection: WrappedKey
    @Environment(\.self) private var environment

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Key colour")
                .font(.light(.footnote))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 4) {
                ForEach(WrappedKey.presets) { key in
                    let chosen = key == selection
                    Button {
                        withAnimation(.snappy) { selection = key }
                    } label: {
                        dot(Circle().fill(key.color), title: key.title, ink: key.color, chosen: chosen)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(key.title)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
                own
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /* The system's colour well, grown to a dot's size, under a dot that
       lets touches through: a rainbow until a colour is picked, then that
       colour. */
    private var own: some View {
        let chosen = selection.isOwn
        let well = ColorPicker("Your own key colour", selection: picked, supportsOpacity: false)
            .labelsHidden()
            .scaleEffect(1.3)
            .frame(width: 30, height: 30)
        let face = Circle().fill(chosen ? AnyShapeStyle(selection.color)
                                        : AnyShapeStyle(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                                                                        center: .center)))
        return dot(well.overlay { face.allowsHitTesting(false) }, title: "Yours",
                   ink: chosen ? selection.color : Wrapped.whiteMuted, chosen: chosen)
            .accessibilityElement(children: .contain)
    }

    /// The colour well's colour, the key's own; a pick becomes the key.
    private var picked: Binding<Color> {
        Binding {
            selection.color
        } set: { color in
            guard let srgb = CGColorSpace(name: CGColorSpace.sRGB),
                  let parts = color.resolve(in: environment).cgColor
                      .converted(to: srgb, intent: .defaultIntent, options: nil)?.components,
                  parts.count >= 3
            else { return }
            selection = WrappedKey(own: SIMD3(Double(parts[0]), Double(parts[1]), Double(parts[2])))
        }
    }

    private func dot(_ face: some View, title: String, ink: Color, chosen: Bool) -> some View {
        VStack(spacing: 6) {
            face
                .frame(width: 30, height: 30)
                .clipShape(.circle)
                .padding(4)
                .overlay {
                    Circle().strokeBorder(.white, lineWidth: 2).opacity(chosen ? 1 : 0)
                }
            Text(title)
                .font(chosen ? .heavy(.caption) : .light(.caption))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(ink)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }
}

/// A small picture of a look: a pixel sky painted once, or the Wrapped art moving.
private struct LookSwatch: View {
    let look: PageLook
    let key: WrappedKey
    /// A partly cloudy afternoon, painted once.
    @State private var sky: CGImage?

    var body: some View {
        switch look {
        case .pixel:
            Group {
                if let sky {
                    Image(decorative: sky, scale: 1)
                        .interpolation(.none)
                        .resizable()
                } else {
                    Color(red: 0.36, green: 0.6, blue: 0.86)
                }
            }
            .task {
                guard sky == nil else { return }
                sky = SkyPainter(scene: SkyScene(sky: .partlyCloudy, phase: .day, wind: 12),
                                 width: 48, height: 40, bodyX: 36, bodyY: 10, cloudTop: 6, still: true)
                    .paint(at: 120).image
            }
        case .glassmorphism:
            WrappedField(key: key, kind: .swatch)
        }
    }
}

/* The question, asked once on opening by those who set up before there was
   a choice of look. New people are asked it in setup instead. */
struct LookQuestion: View {
    let done: () -> Void
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @AppStorage(WrappedKey.key) private var key = WrappedKey.lilac

    var body: some View {
        let style = PageStyle(look: look, key: key)
        VStack(alignment: .leading, spacing: 10) {
            Text("New: pick a look")
                .font(.light(.footnote))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text("Which look is yours?")
                .display(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text("You can change it any time in Settings.")
                .font(.subheadline)
                .foregroundStyle(style.isGlass ? AnyShapeStyle(Wrapped.whiteMuted) : AnyShapeStyle(.secondary))
                .padding(.bottom, 10)
            LookChoice()
            Spacer(minLength: 20)
            Button(action: done) {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(Wrapped.onKey)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(style.isGlass ? style.keyColor : .white, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: 620, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity)
        .foregroundStyle(style.isGlass ? style.keyColor : .primary)
        .fontWidth(style.isGlass ? .expanded : nil)
        .background { LookBackdrop(style: style).ignoresSafeArea() }
        .environment(\.pageStyle, style)
        .preferredColorScheme(.dark)
    }
}

/// Behind setup and the look question: a clear night as pixel art, or Wrapped's art.
struct LookBackdrop: View {
    let style: PageStyle

    var body: some View {
        if style.isGlass {
            WrappedField(key: style.key, kind: .question)
        } else {
            GeometryReader { proxy in
                // a clear night: nothing drifts behind the questions, white reads over all
                // of it, and the moon sits low on the right, clear of the words
                PixelSky(scene: SkyScene(sky: .clear, phase: .night, wind: 0),
                         window: CGRect(x: 0, y: proxy.size.height - 232, width: proxy.size.width, height: 96))
            }
        }
    }
}
