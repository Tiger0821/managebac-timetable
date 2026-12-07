import SwiftUI

/* Glow's one moment of motion: a box's sentence that says something new
   rises into place a word at a time, as Wrapped's pages do. It is still,
   and simply there, with Reduce Motion on. (The holiday count used to
   count up as the page opened, and school things fell behind the boxes;
   both are gone, so the one thing that moves is the thing that changed.) */

/// Which word of a sentence a piece of text is, for `WordRise` to take them in turn.
struct WordIndex: TextAttribute {
    let index: Int
}

extension Text {
    /* A sentence in runs, each run in its own face — "Physics HL" heavy,
       " ends in " light — with every word marked by its place, so WordRise
       can bring them up one after another. */
    static func words(_ parts: [(String, Font)]) -> Text {
        var text = Text(verbatim: "")
        var index = 0
        for (string, font) in parts {
            for word in tokens(string) {
                text = Text("\(text)\(Text(verbatim: word).font(font).customAttribute(WordIndex(index: index)))")
                index += 1
            }
        }
        return text
    }

    /// " ends in " as " ", "ends ", "in ": each word with the space after it.
    private static func tokens(_ string: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var afterSpace = false
        for character in string {
            if !character.isWhitespace && afterSpace && !current.isEmpty {
                tokens.append(current)
                current = ""
            }
            current.append(character)
            afterSpace = character.isWhitespace
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}

/* Draws a sentence's words coming up into place as `progress` runs from 0
   to 1: each rises from half a line below and out of nothing, starting a
   little after the word before it, so the sentence reads itself in. */
struct WordRiseRenderer: TextRenderer, Animatable {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        guard progress < 1 else {
            for line in layout { context.draw(line) }
            return
        }
        let runs = layout.flatMap { $0 }
        let count = (runs.compactMap { $0[WordIndex.self]?.index }.max() ?? 0) + 1
        // each word takes `span` of the way; the next one starts `stagger` after it
        let span = 0.45
        let stagger = count > 1 ? (1 - span) / Double(count - 1) : 0
        for run in runs {
            guard let index = run[WordIndex.self]?.index else {
                context.draw(run)
                continue
            }
            let along = min(1, max(0, (progress - Double(index) * stagger) / span))
            let eased = 1 - pow(1 - along, 3)
            var word = context
            word.opacity = eased
            word.translateBy(x: 0, y: (1 - eased) * run.typographicBounds.rect.height * 0.5)
            word.draw(run)
        }
    }
}

/// A sentence's way in: its words rising one after another.
struct WordRise: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.textRenderer(WordRiseRenderer(progress: phase.isIdentity ? 1 : 0))
    }
}

/* A sentence that, when it says something new, rises into place a word at
   a time, while the old one fades. `topic` is what it says, leaving out any
   figure the clock changes on its own (the minutes left): those go on
   ticking over in place, and only a new class or holiday brings the words
   up again. */
struct RisingText: View {
    let text: Text
    let topic: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            text
                .id(topic)
                .transition(AsymmetricTransition(insertion: WordRise(), removal: OpacityTransition()))
        }
        .animation(reduceMotion ? nil : .linear(duration: 0.9), value: topic)
    }
}
