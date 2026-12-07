import SwiftUI
import CoreText
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/* What the phone and the Mac both put on the page: the date and the time,
   whose timetable it is with the weather beside it, the class that is on,
   the next holiday, the ten-day picker, and the day picked. Each lays them
   out in its own way — the phone in one column it can rearrange, the Mac in
   a window as wide as it is given — but the boxes are the same ones. */

// MARK: - Date and time

/// Today's date, and the time to the second.
struct DateHeader: View {
    var body: some View {
        // from midnight, so each tick lands on the second
        TimelineView(.periodic(from: Timetable.calendar.startOfDay(for: .now), by: 1)) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(Timetable.clock(context.date))
                    .font(.title2.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Who, and the weather

/* Under the date: whose timetable this is — a name and a form, which open
   setup again when tapped — and, when the weather is known, the reading. The
   strip is kept tall, so there is open sky beside the two for the sun or moon
   and the clouds to show in, clear of the boxes; tall from the start, as the
   sky is there from the start, so the boxes don't move down when the reading
   comes. */
struct SkyStrip: View {
    let profile: Profile
    let weather: Weather?
    let isDay: Bool
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NameButton(profile: profile, edit: edit)
            if let weather {
                WeatherReading(weather: weather, isDay: isDay)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading)
    }
}

/// Whose timetable this is, a name and a form, on glass; tapped, it opens setup again.
struct NameButton: View {
    let profile: Profile
    let edit: () -> Void
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // Wrapped's controls are white pills with the words in the ground's colour
            Button(action: edit) {
                HStack(spacing: 6) {
                    Text(profile.name)
                        .lineLimit(1)
                    Text("·")
                    Text(profile.form)
                        .font(.heavy(.subheadline))
                }
                .font(.subheadline)
                .foregroundStyle(Wrapped.onKey)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(.white, in: .capsule)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(profile.name), \(profile.form)")
            .accessibilityHint("Changes your name, form and classes")
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        Button(action: edit) {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle")
                Text(profile.name)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                Text(profile.form)
                    .font(.footnote.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.tint.opacity(0.35), in: .capsule)
            }
            .font(.subheadline)
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("\(profile.name), \(profile.form)")
        .accessibilityHint("Changes your name, form and classes")
    }
}

/// The temperature and the conditions, then the place and the day's high and low.
struct WeatherReading: View {
    let weather: Weather
    let isDay: Bool
    @Environment(\.pageStyle) private var style

    var body: some View {
        let range = [weather.high.map { "H " + Weather.degrees($0) }, weather.low.map { "L " + Weather.degrees($0) }]
            .compactMap { $0 }.joined(separator: "  ")
        let detail = [weather.place, range].filter { !$0.isEmpty }
        if style.isGlass {
            // one line on a pill of frosted glass, in the white of the chrome: the sky, the
            // temperature and the conditions, and nothing more
            HStack(spacing: 6) {
                Image(systemName: weather.sky.symbol(isDay: isDay))
                    .symbolRenderingMode(.hierarchical)
                Text(Weather.degrees(weather.temperature))
                    .font(.heavy(.subheadline))
                Text(weather.sky.label(isDay: isDay))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .glassPill()
            .accessibilityElement(children: .combine)
        } else {
            pixelBody(detail: detail)
        }
    }

    private func pixelBody(detail: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(Weather.degrees(weather.temperature))
                    .font(.title2.weight(.bold))
                Label(weather.sky.label(isDay: isDay), systemImage: weather.sky.symbol(isDay: isDay))
                    .font(.subheadline.weight(.semibold))
            }
            if !detail.isEmpty {
                Text(detail.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Holidays

/* The next national holiday and how long until it: whole days while it is
   more than a day off, then hours, minutes and seconds. The few after it are
   listed underneath. */
struct HolidayCard: View {
    let now: Date
    /// The column the later holidays' symbols sit in; it grows with the text size.
    @ScaledMetric(relativeTo: .subheadline) private var iconWidth: CGFloat = 22
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            glassBody
        } else {
            pixelBody
        }
    }

    /* Under Glow, as a Wrapped stat: the count large and heavy, and the
       sentence it belongs to beside it, "days until Constitution Day", the
       name in the heavy face and the rest in the light one. The later ones
       are a list under it, ruled off in the key, each name with its date
       beside it, or under it when the line has no room, and the count at the
       end. It sits below the day now, and is kept small to suit: the figure
       and the sentence were each a size up, and took a third of the screen. */
    @ViewBuilder
    private var glassBody: some View {
        let upcoming = Holidays.upcoming(at: now)
        if let next = upcoming.first {
            let countdown = Holidays.countdown(to: next, at: now)
            VStack(alignment: .leading, spacing: 10) {
                Text(countdown == .today ? "Holiday today" : "Next holiday")
                    .boxTitle(.red)
                HStack(alignment: .center, spacing: 14) {
                    // the figure takes its width first, and the sentence wraps in what is left
                    CountdownBadge(countdown: countdown, now: now)
                        .layoutPriority(1)
                    VStack(alignment: .leading, spacing: 3) {
                        RisingText(text: Text.words([(countdownWords(countdown), .light(.headline)), (next.name, .heavy(.headline))]),
                                   topic: countdownWords(countdown) + next.name)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        Text([next.localName, next.dateText, next.dayOffText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                let later = upcoming.dropFirst().prefix(3)
                if !later.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(later) { holiday in
                            let name = Text(holiday.name).font(.heavy(.footnote))
                            let date = Text(Holidays.short(holiday.start)).font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 10) {
                                ViewThatFits(in: .horizontal) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        name
                                        date
                                    }
                                    .lineLimit(1)
                                    .fixedSize()
                                    VStack(alignment: .leading, spacing: 1) {
                                        name
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                        date
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 4)
                                CountdownLabel(countdown: Holidays.countdown(to: holiday, at: now), now: now)
                                    .font(.footnote.monospacedDigit())
                                    .fixedSize()
                            }
                            .padding(.vertical, 8)
                            .overlay(alignment: .top) { KeyRule() }
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .box()
        }
    }

    /// What goes before the holiday's name, by how far off it is.
    private func countdownWords(_ countdown: Countdown) -> String {
        switch countdown {
        case .today: "Today is "
        case .timer: "to go until "
        case .days(let days): days == 1 ? "day until " : "days until "
        }
    }

    @ViewBuilder
    private var pixelBody: some View {
        let upcoming = Holidays.upcoming(at: now)
        if let next = upcoming.first {
            let countdown = Holidays.countdown(to: next, at: now)
            VStack(alignment: .leading, spacing: 12) {
                Label(countdown == .today ? "Holiday today" : "Next holiday", systemImage: next.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(.red)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(next.name)
                            .font(.title2.weight(.bold))
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Text("\(next.localName) · \(next.dateText)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let off = next.dayOffText {
                            Text(off)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    CountdownBadge(countdown: countdown, now: now)
                }
                let later = upcoming.dropFirst().prefix(3)
                if !later.isEmpty {
                    Divider()
                    ForEach(later) { holiday in
                        let name = Text(holiday.name).font(.subheadline.weight(.semibold))
                        let date = Text(Holidays.short(holiday.start)).font(.footnote).foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            Image(systemName: holiday.symbol)
                                .foregroundStyle(.red)
                                .frame(width: iconWidth)
                            // on one line while there is room; with larger text the date drops under the name
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 4) {
                                    name.lineLimit(1)
                                    Spacer(minLength: 4)
                                    date.lineLimit(1)
                                }
                                VStack(alignment: .leading, spacing: 0) {
                                    name
                                    date
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            CountdownLabel(countdown: Holidays.countdown(to: holiday, at: now), now: now)
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .frame(minWidth: 62, alignment: .trailing)
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(Color.red.opacity(0.08)), in: .rect(cornerRadius: 28))
        }
    }
}

/* A number in the heavy, wide face drawn hollow: each figure is cut out
   of the box it is in (`CutOut`, `BoxSurface`), so the page itself shows
   through it, its light moving past as the page scrolls, with a thin
   outline, in the foreground style, to keep it read on the dark. `size`
   is the font's, as for a Text; the frame is the figures' own, foot to
   cap. */
struct HollowNumber: View {
    let text: String
    let size: CGFloat

    var body: some View {
        let figures = Self.outline(text, size: size)
        let line = max(1.25, size * 0.03)
        figures.path
            .stroke(style: StrokeStyle(lineWidth: line, lineJoin: .round))
            .frame(width: figures.width, height: figures.height)
            .anchorPreference(key: CutOutKey.self, value: .bounds) { [CutOut(bounds: $0, path: figures.path)] }
            .padding(line / 2)
            .accessibilityElement()
            .accessibilityLabel(text)
    }

    /// The figures' outlines at `size`, sat with their caps on the top edge, and how wide and tall they are.
    private static func outline(_ text: String, size: CGFloat) -> (path: Path, width: CGFloat, height: CGFloat) {
        #if canImport(UIKit)
        let font = UIFont.systemFont(ofSize: size, weight: .black, width: .expanded) as CTFont
        #else
        let font = NSFont.systemFont(ofSize: size, weight: .black, width: .expanded) as CTFont
        #endif
        let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let line = CTLineCreateWithAttributedString(attributed)
        var path = Path()
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &places)
            for (glyph, place) in zip(glyphs, places) {
                if let figure = CTFontCreatePathForGlyph(font, glyph, nil) {
                    path.addPath(Path(figure), transform: CGAffineTransform(translationX: place.x, y: place.y))
                }
            }
        }
        // the font's y runs up from the baseline; the view's down from the tops of the figures
        let cap = CTFontGetCapHeight(font)
        let flipped = path.applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: cap))
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        return (flipped, width, cap)
    }
}

/// The count, large: "6 days", or the clock running down once it is under one.
struct CountdownBadge: View {
    let countdown: Countdown
    let now: Date
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // the stat figure: heavy and wide, in the key, as every figure on the page
            // is; the words that go with it are in the sentence beside it
            Group {
                switch countdown {
                case .today:
                    Text("Today")
                        .font(.system(size: 30, weight: .black).width(.expanded))
                case .timer(let start):
                    Text(timerInterval: now...start, countsDown: true)
                        .font(.system(size: 34, weight: .black).width(.expanded).monospacedDigit())
                case .days(let days):
                    // hollow: the figure's outline only, the box showing through
                    HollowNumber(text: "\(days)", size: 46)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(.white)
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        VStack(alignment: .trailing, spacing: -2) {
            switch countdown {
            case .today:
                Text("Today")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
            case .timer(let start):
                Text(timerInterval: now...start, countsDown: true)
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                Text("to go")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .days(let days):
                Text("\(days)")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Text("days")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.red)
    }
}


// MARK: - Now

struct NowCard: View {
    let snapshot: Snapshot
    let now: Date
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            glassBody
        } else {
            pixelBody
        }
    }

    /* Under Glow, as a Wrapped page says a thing: one sentence with
       its data in the heavy face and the words round it in the light one —
       "Physics HL ends in 23 min" — then the room and the teacher, and the
       time running out as Wrapped's white timer line. */
    private var glassBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let current = snapshot.current {
                Text("Now · until \(Timetable.hhmm(current.segment.end))")
                    .boxTitle(.accentColor)
                sentence(current.segment.shortTitle, " ends in ", "\(minutesLeft(current)) min")
                Details(segment: current.segment, showsStaff: isFirstClass(current))
                TimerLine(progress: current.progress(at: now))
                    .padding(.top, 2)
                if let next = snapshot.upcoming.first {
                    NextLine(item: next, label: "Next")
                        .padding(.top, 4)
                }
            } else if let holiday = snapshot.holidayToday {
                Text("No class today")
                    .boxTitle(.red)
                Text(holiday.name)
                    .font(.heavy(.title))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(holiday.localName) · \(holiday.offReason)")
                    .font(.subheadline)
                    .quiet()
                if let next = snapshot.upcoming.first {
                    NextLine(item: next, label: snapshot.dayLabel)
                        .padding(.top, 4)
                }
                daysOffAhead
            } else if let next = snapshot.upcoming.first {
                HStack(alignment: .firstTextBaseline) {
                    Text("Next · \(snapshot.dayLabel)")
                        .boxTitle(.accentColor)
                    Spacer(minLength: 8)
                    // how long until it, once it is not today and so not in the sentence:
                    // the list under the box says the rest again, and this it does not
                    if !snapshot.isToday, let wait = waitText(until: next.start) {
                        Text(wait)
                            .font(.light(.footnote))
                            .monospacedDigit()
                            .quiet()
                            .accessibilityLabel("in " + Duration.seconds(minutesLeft(until: next.start) * 60)
                                .formatted(.units(allowed: [.hours, .minutes], width: .wide)))
                    }
                }
                if snapshot.isToday {
                    sentence(next.segment.shortTitle, " in ", "\(minutesLeft(until: next.start)) min")
                } else {
                    sentence(next.segment.shortTitle, " at ", Timetable.hhmm(next.segment.start))
                }
                Details(segment: next.segment, showsStaff: isFirstClass(next))
                daysOffAhead
            } else {
                Text("Nothing on the timetable")
                    .font(.heavy(.headline))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        // the one box filled in the key: what is on now, or next
        .box(filled: true)
    }

    /// "Physics HL ends in 23 min": the name and the figure heavy, the words between light.
    /// A new class brings it up a word at a time; the minutes tick over in place.
    private func sentence(_ name: String, _ words: String, _ figure: String) -> some View {
        RisingText(text: Text.words([(name, .heavy(.title2)), (words, .light(.title2)), (figure, .heavy(.title2))]),
                   topic: name + words)
            .lineLimit(3)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Whether this is the day's first class, its form time: the one whose teacher is named.
    private func isFirstClass(_ item: TimedSegment) -> Bool {
        snapshot.day.first(where: \.segment.isLesson)?.id == item.id
    }

    @ViewBuilder
    private var pixelBody: some View {
        let tint = snapshot.holidayToday != nil ? .red : snapshot.focus?.segment.tint ?? .accentColor
        VStack(alignment: .leading, spacing: 10) {
            if let current = snapshot.current {
                Label("Now", systemImage: current.segment.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(current.segment.tint)
                Text(current.segment.shortTitle)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Details(segment: current.segment)
                ProgressView(value: current.progress(at: now))
                    .tint(current.segment.tint)
                HStack {
                    Text("\(minutesLeft(current)) min left")
                    Spacer()
                    Text("until \(Timetable.hhmm(current.segment.end))")
                }
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                if let next = snapshot.upcoming.first {
                    Divider()
                    NextLine(item: next, label: "Next")
                }
            } else if let holiday = snapshot.holidayToday {
                // a weekday with no school on it says so, and why, before it says what is next
                Label("No class today", systemImage: holiday.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(.red)
                Text(holiday.name)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(holiday.localName) · \(holiday.offReason)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let next = snapshot.upcoming.first {
                    Divider()
                    NextLine(item: next, label: snapshot.dayLabel)
                }
                daysOffAhead
            } else if let next = snapshot.upcoming.first {
                Label("Next · \(snapshot.dayLabel)", systemImage: "arrow.forward.circle")
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(next.segment.tint)
                Text(next.segment.shortTitle)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(Timetable.hhmm(next.segment.start))–\(Timetable.hhmm(next.segment.end))")
                    .font(.headline.monospacedDigit())
                Details(segment: next.segment)
                if snapshot.isToday {
                    Text("in \(minutesLeft(until: next.start)) min")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                daysOffAhead
            } else {
                Label("Nothing on the timetable", systemImage: "calendar")
                    .font(.headline)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(tint.opacity(0.15)), in: .rect(cornerRadius: 28))
    }

    /// Why the next class is not on the next day: the holiday in between.
    @ViewBuilder
    private var daysOffAhead: some View {
        if let note = snapshot.daysOffAhead {
            Label(note, systemImage: "flag.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(style.tint(.red))
        }
    }

    private func minutesLeft(_ item: TimedSegment) -> Int { minutesLeft(until: item.end) }

    /// "in 14h 57m", while it is under a day off; past that the day's name says enough.
    /// Short, in Glow's wide face: "in 14 h 57 min" spread across the box's top line.
    private func waitText(until date: Date) -> String? {
        let minutes = minutesLeft(until: date)
        guard minutes < 24 * 60 else { return nil }
        return minutes < 60 ? "in \(minutes) min"
            : minutes % 60 == 0 ? "in \(minutes / 60)h" : "in \(minutes / 60)h \(minutes % 60)m"
    }

    private func minutesLeft(until date: Date) -> Int {
        max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }
}

/// Room and teacher, under a name.
struct Details: View {
    let segment: Segment
    /// Under Glow, only the day's first class names its teacher.
    var showsStaff = true

    var body: some View {
        let parts = [segment.place, showsStaff ? segment.staff : ""].filter { !$0.isEmpty }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.subheadline)
                .quiet()
        }
    }
}

struct NextLine: View {
    let item: TimedSegment
    let label: String
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // ruled off from the class above it, and said in the key: "Next  Maths  10:10 · S204"
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(label)
                    .font(.light(.footnote))
                    .tracking(0.6)
                    .quiet()
                Text(item.segment.title)
                    .font(.heavy(.subheadline))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text([Timetable.hhmm(item.segment.start), item.segment.place].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .lineLimit(1)
            }
            .padding(.top, 10)
            .overlay(alignment: .top) { KeyRule() }
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Capsule()
                .fill(item.segment.tint)
                .frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.segment.title)
                    .font(.subheadline.weight(.semibold))
                Text([Timetable.hhmm(item.segment.start), item.segment.place].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - The ten days

/* In the pixel look each week gets a row of its own, marked Odd and Even in
   the gutter (they were ١ and ٢, as the dock marks them, and said less).
   The published timetable numbers Week 1's columns and names Week 2's, so
   the rows carry 1-5 and Mon-Fri. Under Glow it is one week's row at a
   time (glassBody). */
struct DayPicker: View {
    @Binding var picked: Int?
    let shown: Int
    let today: Int?
    /// The day the page shows when it is left to follow the clock.
    let followed: Int?
    /// The days off for a national holiday, by cycle day, in this fortnight.
    let daysOff: [DayOff?]
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            glassBody
        } else {
            pixelBody
        }
    }

    /* Under Glow, one week at a time: its five days in a row, and before
       them which week it is, Odd or Even, which turns the row over to the
       other week, on the same weekday. (Both weeks were up at once, two rows
       of ten chips, one headed 1-5 and the other Mon-Fri as the published
       timetable heads them, which read as two different things.) The day
       shown is filled in the key; today has its dot when its week is up. */
    @ViewBuilder
    private var glassBody: some View {
        let week = shown / 5
        let row = HStack(spacing: 6) {
            Button {
                let other = (shown + 5) % 10
                picked = other == followed ? nil : other
            } label: {
                VStack(spacing: 3) {
                    Text(Timetable.weekMarks[week])
                        .font((Self.big ? Font.system(size: 13) : .caption).weight(.black).width(.expanded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(.white.opacity(0.75))
                // "Even" is the longer word, and it has a margin of its own inside the box
                .padding(.horizontal, 6)
                .frame(width: Self.big ? 66 : 60)
                .frame(minHeight: Self.big ? 46 : 44)
                .background(.white.opacity(0.07), in: chip)
                .overlay { chip.strokeBorder(.white.opacity(0.14), lineWidth: 1) }
                .contentShape(chip)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Timetable.weekName(week))
            .accessibilityHint("Shows the \(Timetable.weekName(1 - week).lowercased())")
            // the five days in one track, the day shown a pill of the key that slides along it
            HStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { weekday in
                    dayButton(week * 5 + weekday)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { trackWidth = $0 }
            // one pill under the days, slid along to the one shown (two pills, one fading
            // in as the other faded out, left a ghost of each on the way)
            .background(alignment: .leading) {
                if trackWidth > 0 {
                    Capsule()
                        .fill(style.keyColor)
                        .frame(width: trackWidth / 5)
                        .offset(x: CGFloat(shown % 5) * trackWidth / 5)
                }
            }
            #if os(iOS)
            .gesture(HoldAndSlide { slide(to: $0, week: week) })
            #endif
            .padding(Self.trackInset)
            // round at the ends, as the pill in it is
            .background(style.bareDay ? style.key.panel : Wrapped.scrim, in: .capsule)
            // held, it swells a little, and the finger slides the pill from day to day
            .scaleEffect(scrubbing ? 1.03 : 1)
            .animation(.snappy, value: scrubbing)
            .sensoryFeedback(.selection, trigger: shown)
            .sensoryFeedback(.impact(weight: .light), trigger: scrubbing) { _, held in held }
            breaksButton
        }
        /* Under Glow only the pill moves when a day is picked. The list under
           them is swapped at once, as a tab is: animated, a shorter day slid
           the box under it up from the bottom edge, which read as a sheet
           popping up. */
        .animation(.snappy, value: shown)
        if style.bareDay {
            row
        } else {
            row
                .padding(Self.inset)
                .box(cornerRadius: 24)
        }
    }

    /// A chip's corner: concentric with the box's, the box's padding less round;
    /// out of a box, a little rounder than the chip is tall is wide.
    private var chip: RoundedRectangle {
        RoundedRectangle(cornerRadius: chipRadius, style: .continuous)
    }

    private var chipRadius: CGFloat { style.bareDay ? 14 : style.innerRadius(0, gap: Self.inset) }

    private var pixelBody: some View {
        VStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { week in
                HStack(spacing: 6) {
                    Text(Timetable.weekMarks[week])
                        .font(style.isGlass ? .light(.caption2)
                              : DayPicker.big ? .system(size: 12, weight: .semibold) : .caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        // one line, smaller if a large text size won't fit it:
                        // the gutter is the same width on both rows, so the days line up
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: DayPicker.big ? 36 : 34)
                        .accessibilityHidden(true)
                    ForEach(0..<5, id: \.self) { weekday in
                        dayButton(week * 5 + weekday)
                    }
                }
            }
        }
        .padding(Self.inset)
        .box(cornerRadius: 24)
    }

    /// The box's padding round the chips.
    static let inset: CGFloat = 10
    /// Under Glow, the track's padding round the pill.
    static let trackInset: CGFloat = 4
    /// Whether a finger is holding the track, sliding the pill along it.
    @State private var scrubbing = false
    /// How wide the track's five days are, to tell which one a finger is over.
    @State private var trackWidth: CGFloat = 0
    @AppStorage(GlassTimeline.showsBreaksKey) private var showsBreaks = true

    /* Held a moment, then slid along: the day under the finger is picked as
       it goes, with a tick at each (`x` across the five days; nil, let go).
       A tap is still each day's own button. */
    private func slide(to x: CGFloat?, week: Int) {
        guard let x else {
            scrubbing = false
            return
        }
        scrubbing = true
        guard trackWidth > 0 else { return }
        let weekday = min(4, max(0, Int(x / (trackWidth / 5))))
        let day = week * 5 + weekday
        let pick = day == followed ? nil : day
        if picked != pick { picked = pick }
    }

    /* Beside the track, a round button that lists the short breaks or leaves
       them out (Settings › Day says the same): lit with them in, dim without. */
    private var breaksButton: some View {
        Button {
            showsBreaks.toggle()
        } label: {
            BreaksCup(on: showsBreaks, key: style.key)
                .frame(width: Self.big ? 46 : 44, height: Self.big ? 46 : 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: showsBreaks)
        .animation(.snappy, value: showsBreaks)
        .accessibilityLabel("Breaks")
        .accessibilityValue(showsBreaks ? "Shown" : "Hidden")
    }

    /// Larger on a Mac, where the picker is a window's half and not a
    /// phone's width, and the days read small across it.
    #if os(macOS)
    static let big = true
    #else
    static let big = false
    #endif

    private func dayButton(_ day: Int) -> some View {
        let week = day / 5, weekday = day % 5
        let isShown = day == shown
        let holiday = daysOff[day]?.holiday
        return Button {
            // picking the day the clock is on anyway is going back to the clock,
            // not a pick: left as one, "Today" stayed up over today's own list
            let pick = day == followed ? nil : day
            if style.isGlass {
                picked = pick
            } else {
                withAnimation(.snappy) { picked = pick }
            }
        } label: {
            if style.isGlass {
                // Wrapped's chips, the day's name alone, small and in the very middle
                Text(Timetable.dayNames[weekday])
                    .font((Self.big ? Font.system(size: 13) : .caption).weight(.black).width(.expanded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    // today, marked as the pixel look marks it, in the chip's own ink: under the
                    // name and taking no room, so the name stays in the middle of its pill
                    .overlay(alignment: .bottom) {
                        if day == today {
                            Circle()
                                .fill(.foreground)
                                .frame(width: 4, height: 4)
                                .offset(y: 7)
                        }
                    }
                .frame(maxWidth: .infinity, minHeight: (Self.big ? 46 : 44) - 2 * Self.trackInset)
                    // the day shown on a pill of the key, the rest white on the track, a day off greyed
                    .foregroundStyle(isShown ? Wrapped.onKey : holiday != nil ? Color.white.opacity(0.4) : .white)
                    .contentShape(.rect)
            } else {
                VStack(spacing: 3) {
                    Text(week == 0 ? "\(weekday + 1)" : Timetable.dayNames[weekday])
                        .font((Self.big ? Font.system(size: 14.5) : .subheadline).weight(isShown ? .bold : .regular))
                    Circle()
                        .fill(day == today ? Color.yellow : .clear)
                        .frame(width: Self.big ? 6 : 5, height: Self.big ? 6 : 5)
                }
                .frame(maxWidth: .infinity, minHeight: Self.big ? 46 : 44)
                // a day off is in red, as a calendar prints one
                .foregroundStyle(holiday != nil ? Color.red : isShown ? Color.primary : .secondary)
                .background {
                    if isShown { Capsule().fill(.tint.opacity(0.2)) }
                }
                .contentShape(.capsule)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Timetable.dayNames[weekday]), \(Timetable.weekName(week))" + (holiday.map { ", no class, \($0.name)" } ?? "")
                            + (day == today ? ", today" : ""))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}

#if os(iOS)
/* A finger held still on the day track a moment, then moved along it.
   UIKit's long press, as the boxes' own (HoldAndDrag) is: SwiftUI's never
   began over the days' buttons in the scrolling page. On the track it comes
   before the hold that lifts the row to move it (that one waits for this
   to fail), it goes along with the days' buttons until it begins and then
   takes the touch from them, and once it has begun the page doesn't scroll. */
private struct HoldAndSlide: UIGestureRecognizerRepresentable {
    /// Where the finger is across the view, as it moves; nil when it lets go.
    let moved: (CGFloat?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> First {
        First()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let hold = UILongPressGestureRecognizer()
        hold.minimumPressDuration = 0.3
        hold.delegate = context.coordinator
        return hold
    }

    func handleUIGestureRecognizerAction(_ hold: UILongPressGestureRecognizer, context: Context) {
        switch hold.state {
        case .began:
            context.coordinator.takeTouch()
            moved(context.converter.localLocation.x)
        case .changed:
            moved(context.converter.localLocation.x)
        default:
            moved(nil)
        }
    }

    final class First: NSObject, UIGestureRecognizerDelegate {
        private let others = NSHashTable<UIGestureRecognizer>.weakObjects()

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            // not the page's scrolling, nor the hold that lifts the row; the buttons' own, yes
            guard !(other is UIPanGestureRecognizer), !(other.delegate is HoldAndDrag.Alongside) else { return false }
            others.add(other)
            return true
        }

        /// The row's own hold, to lift it and move it, waits until this one fails.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other.delegate is HoldAndDrag.Alongside
        }

        /// The days' buttons, turned off and on again, so the one under the finger isn't picked on letting go.
        func takeTouch() {
            for other in others.allObjects {
                other.isEnabled = false
                other.isEnabled = true
            }
            others.removeAllObjects()
        }
    }
}
#endif

/* The breaks button's face. While the breaks are shown: a cup like a
   sticker, tilted, in the heat-map finish with a cut-out edge and a hard
   shadow, steam curling up off it, and the circle's rim running round the
   key's whole ramp. While they are hidden it goes cold: grey, faint, a
   plain rim and no steam. With Reduce Motion the steam stands still. */
private struct BreaksCup: View {
    let on: Bool
    let key: WrappedKey
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let ramp = key.ramp.map { Color(.sRGB, red: $0.x, green: $0.y, blue: $0.z) }
        VStack(spacing: -3) {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !on)) { timeline in
                Steam(phase: reduceMotion ? 0.6 : timeline.date.timeIntervalSinceReferenceDate * 3)
                    .stroke(LinearGradient(colors: [ramp[7], ramp[5], ramp[2].opacity(0)], startPoint: .bottom, endPoint: .top),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            .frame(width: 15, height: 9)
            .offset(x: -2)
            .opacity(on ? 1 : 0)
            StickerSymbol(symbol: "cup.and.saucer.fill", key: key, size: 25)
                .rotationEffect(.degrees(-12))
                .frame(height: 22)
                .saturation(on ? 1 : 0)
                .opacity(on ? 1 : 0.4)
        }
        .offset(y: 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white.opacity(on ? 0.16 : 0.04), in: .circle)
        .overlay {
            Circle()
                .strokeBorder(AngularGradient(colors: Array(ramp.dropFirst()) + [ramp[1]], center: .center, angle: .degrees(-90)),
                              lineWidth: 3)
                .opacity(on ? 1 : 0)
            Circle()
                .strokeBorder(.white.opacity(on ? 0 : 0.14), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

/// Three wavy wisps of steam, rising as `phase` grows.
private struct Steam: Shape {
    var phase: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for wisp in 0..<3 {
            let x = rect.minX + rect.width * (0.25 + 0.25 * Double(wisp))
            // the middle one the tallest
            let height = rect.height * (wisp == 1 ? 1 : 0.8)
            path.move(to: CGPoint(x: x, y: rect.maxY))
            for step in 1...20 {
                let up = Double(step) / 20
                path.addLine(to: CGPoint(x: x + sin(up * .pi * 2 - phase + Double(wisp)) * rect.width * 0.09,
                                         y: rect.maxY - up * height))
            }
        }
        return path
    }
}

/// A symbol in the heat-map finish, cut out like a sticker: a thick dark edge, and a hard shadow in the key's deep colour.
private struct StickerSymbol: View {
    let symbol: String
    let key: WrappedKey
    let size: CGFloat

    var body: some View {
        let glyph = Image(systemName: symbol).font(.system(size: size * 0.7, weight: .heavy))
        let deep = key.ramp[1]
        ZStack {
            glyph
                .foregroundStyle(Color(.sRGB, red: deep.x, green: deep.y, blue: deep.z))
                .offset(x: 2.5, y: 2.5)
            ForEach(0..<12, id: \.self) { turn in
                let angle = Double(turn) / 12 * 2 * .pi
                glyph
                    .foregroundStyle(Wrapped.ground)
                    .offset(x: cos(angle) * 1.6, y: sin(angle) * 1.6)
            }
            ThermalSymbol(symbol: symbol, key: key, size: size)
        }
        .frame(width: size * 1.25, height: size * 1.25)
    }
}

/* A symbol finished as Wrapped finishes its objects (the video's After
   Effects Colorama trick): the shape is softened and its depth read off
   through the key's ramp, so it is coolest at its rim and hottest where it
   is thickest, then cut back to its own sharp outline, with the ramp's
   darkest colour left glowing round it. The hotter bands sit a little up
   and to the left, so it looks lit from there. */
private struct ThermalSymbol: View {
    let symbol: String
    let key: WrappedKey
    let size: CGFloat

    /// Where each of the ramp's colours after the first begins, by how solid the softened shape is.
    private static let bands: [Double] = [0.001, 0.5, 0.62, 0.72, 0.8, 0.87, 0.93]

    var body: some View {
        let ramp = key.ramp.map { Color(.sRGB, red: $0.x, green: $0.y, blue: $0.z) }
        let glyph = Image(systemName: symbol).font(.system(size: size * 0.7, weight: .heavy))
        ZStack {
            // the dark glow round it
            glyph.foregroundStyle(ramp[0]).blur(radius: size * 0.09)
            glyph.foregroundStyle(ramp[0]).blur(radius: size * 0.04)
            Canvas { context, canvas in
                guard let shape = context.resolveSymbol(id: 0) else { return }
                let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                for (band, color) in ramp.dropFirst().enumerated() {
                    var layer = context
                    layer.addFilter(.alphaThreshold(min: Self.bands[band], color: color))
                    layer.addFilter(.blur(radius: size * 0.055))
                    layer.drawLayer { layer in
                        layer.translateBy(x: -Double(band) * size * 0.007, y: -Double(band) * size * 0.011)
                        layer.draw(shape, at: middle)
                    }
                }
            } symbols: {
                // solid, so the softened shape's depth runs all the way to one
                glyph.foregroundStyle(.black).tag(0)
            }
            .mask(glyph)
        }
        .frame(width: size * 1.25, height: size * 1.25)
        .accessibilityHidden(true)
    }
}

extension Snapshot {
    /* The day the page is on when left to follow the clock: the one the
       snapshot has turned to, except on a weekday off for a holiday, which is
       today all day — it has no last bell to turn over at, and its own list
       is what says there is no class. */
    var followedDay: Int? {
        let today = Timetable.cycleDay(of: date)
        return holidayToday != nil ? today : day.first?.cycleDay ?? today
    }

    /* Which of the ten days are off for a national holiday, by cycle day.
       The picker's days are days of the cycle and carry no dates, so each is
       taken for the date it falls on this week or next; the day the page
       follows the clock to is the one date known for certain. */
    var cycleDaysOff: [DayOff?] {
        var dates = Timetable.fortnight(at: date)
        if let first = day.first { dates[first.cycleDay] = dayDate }
        return dates.map { date in Holidays.off(on: date).map { DayOff(date: date, holiday: $0) } }
    }
}

// MARK: - The day

/// The day picked, or the one the clock is on: its name, and its classes.
struct DayCard: View {
    let day: Int
    let today: Int?
    let snapshot: Snapshot
    let now: Date
    let dayOff: DayOff?
    @Binding var picked: Int?
    /// How far the card has gone up under the Mac's header: its title stays
    /// at the top of what is left, and the lessons go on up under the title.
    @Environment(\.tucked) private var tucked
    @State private var height: CGFloat = 0
    /// The rows' time column, and how wide a time is drawn in it: the title
    /// starts where the times do, under it.
    var metrics = RowMetrics()
    @State private var timeWidth: CGFloat = 0
    @Environment(\.pageStyle) private var style

    private static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

    var body: some View {
        // the title rides down the card as it goes under, until there is only room for the title
        let pinned = max(0, min(tucked, height - 72))
        let card = VStack(alignment: .leading, spacing: 6) {
            header
                .offset(y: pinned)
                .zIndex(1)
            DayList(day: day, live: day == today, now: now, dayOff: dayOff, upNext: day == snapshot.followedDay)
                .mask(alignment: .top) { Rectangle().padding(.top, pinned) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        Group {
            if style.bareDay {
                // straight on the page: the day's title and times on the header's edge
                card
                    .contentShape(.rect)
            } else {
                card
                    .padding(.horizontal, Self.inset)
                    .padding(.vertical, 14)
                    .box()
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }

    /// Which day the list underneath is: "Tomorrow · Monday · Even week", with
    /// the way back to the clock once a day has been picked by hand.
    @ViewBuilder
    private var header: some View {
        if style.isGlass {
            banner
        } else {
            pixelHeader
        }
    }

    private var lead: String? {
        day == today ? "Today"
            : !snapshot.isToday && snapshot.day.first?.cycleDay == day ? snapshot.dayLabel
            : nil
    }

    private var pixelHeader: some View {
        let lead = lead
        let name = Self.weekdays[day % 5]
        // the button is set on the middle of the title's line, not on its
        // baseline: its own text is smaller, and by the baseline it hung low
        return HStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(lead == name ? name : lead ?? name)
                    .display(.dayTitle)
                Text((lead == nil || lead == name ? "" : name + " · ") + Timetable.weekName(day / 5))
                    .font(.dayTitleDetail)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if picked != nil {
                Button {
                    withAnimation(.snappy) { picked = nil }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                        Text("Today")
                    }
                }
                .buttonStyle(PillButtonStyle(compact: true))
            }
        }
        // a row of some height, so the title has room over and under it; and
        // the same with the button in it or not, so the list does not shift
        .frame(minHeight: 44)
        // in line with the times down the rows, which sit at the right of their column: at the
        // column's own left edge, the title stood out to the left of everything under it
        .padding(.leading, 12 + max(0, metrics.time - timeWidth))
        .padding(.trailing, 12)
        .background(alignment: .leading) {
            Text("00:00")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .fixedSize()
                .hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { timeWidth = $0 }
        }
    }

    /* Under Glow, the day as a heading: "Tomorrow" heavy, in the key, and
       "Tuesday · Odd week" light beside it, or under it when the line has no
       room for both. (It was a banner filled in the key, which made the day's
       name the loudest thing on the page, louder than the class on now.)
       Once a day has been picked by hand, the way back to the clock is the
       white pill at its right. */
    private var banner: some View {
        let lead = lead
        let name = Self.weekdays[day % 5]
        let title = Text(lead == name ? name : lead ?? name)
            .font(.heavy(.title3))
            .foregroundStyle(.white)
        let detail = Text((lead == nil || lead == name ? "" : name + " · ") + Timetable.weekName(day / 5))
            .font(.light(.footnote))
            .foregroundStyle(.secondary)
        return HStack(alignment: .center, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title
                    detail
                }
                .fixedSize()
                VStack(alignment: .leading, spacing: 2) {
                    title
                    detail
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            if picked != nil {
                Button {
                    picked = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                        Text("Today")
                    }
                }
                .buttonStyle(PillButtonStyle(compact: true))
                .accessibilityLabel("Back to today")
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, style.bareDay ? 4 : 12)
        .padding(.bottom, 4)
    }

    /// Under Glow, how far in from the card's edge the day's list sits.
    private static let inset: CGFloat = 8
}

extension EnvironmentValues {
    /// How far a box has gone up under the header that the Mac's page tucks
    /// its boxes under: nought on the phone, whose page scrolls plainly.
    @Entry var tucked: CGFloat = 0
}

/* The boxes' titles, larger on a Mac: there a box is half a window wide,
   and the phone's captions read small across it, in either backdrop. */
extension Font {
    /// A box's title in capitals: "NOW", "NEXT HOLIDAY", "HOMEWORK".
    static var boxTitle: Font {
        #if os(macOS)
        .system(size: 14, weight: .bold)
        #else
        .caption.weight(.bold)
        #endif
    }

    /// The day card's title, "Today", and what follows it, "Friday · Even week".
    static var dayTitle: Font {
        #if os(macOS)
        .system(size: 21, weight: .bold)
        #else
        .title3.weight(.bold)
        #endif
    }

    static var dayTitleDetail: Font {
        #if os(macOS)
        .system(size: 14)
        #else
        .subheadline
        #endif
    }
}

extension Color {
    /// The plain background of a page, light or dark: the colour the words
    /// on a pill are cut out in.
    static var plainBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}

/* The buttons on a day's card, Today and Show: a pill filled in the text's
   own colour, with the words cut out of it in the background's, lifted a
   little off the card and giving under the finger. As tinted text, and then
   as a pale pill of the tint, Today was first lost against a blue sky and
   then read as a label; filled, it stands off any sky and looks like what it
   is. The fill is not quite solid, so some of the sky comes through it. */
struct PillButtonStyle: ButtonStyle {
    /// The small one, for the end of a title's line: no taller than the title.
    var compact = false
    /// Under Glow, Wrapped's pill: white, with the words in the ground's colour.
    @Environment(\.pageStyle) private var style

    func makeBody(configuration: Configuration) -> some View {
        // what it takes a touch on reaches this far past what is drawn
        let reach: CGFloat = compact ? 9 : 5
        configuration.label
            .font((compact ? Font.footnote : .subheadline).weight(.semibold))
            .foregroundStyle(style.isGlass ? Wrapped.onKey : Color.plainBackground)
            .padding(.horizontal, compact ? 10 : 14)
            .frame(minHeight: compact ? 26 : 34)
            .background(style.isGlass ? Color.white.opacity(configuration.isPressed ? 0.7 : 1)
                        : Color.primary.opacity(configuration.isPressed ? 0.5 : 0.7), in: .capsule)
            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .padding(reach)
            .contentShape(.rect)
            .padding(-reach)
    }
}

/* In place of a day's classes when it is off for a national holiday: that
   there are none, which holiday it is, and the date it takes out. Show
   brings the day's usual classes up under it all the same, for looking at
   what the cycle has there, and Hide puts them away again. */
struct DayOffNotice: View {
    let dayOff: DayOff
    @Binding var showsUsual: Bool
    @Environment(\.pageStyle) private var style

    var body: some View {
        let holiday = dayOff.holiday
        VStack(spacing: 4) {
            VStack(spacing: 4) {
                Image(systemName: holiday.symbol)
                    .font(.largeTitle)
                    .foregroundStyle(style.tint(.red))
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text("No class")
                    .display(.title3.weight(.bold))
                Text("\(holiday.name) · \(holiday.localName)")
                    .font(.subheadline.weight(.semibold))
                Text("\(Holidays.short(dayOff.date)) · \(holiday.offReason)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Button {
                withAnimation(.snappy) { showsUsual.toggle() }
            } label: {
                Label(showsUsual ? "Hide" : "Show", systemImage: showsUsual ? "eye.slash" : "eye")
            }
            .buttonStyle(PillButtonStyle())
            .padding(.top, 12)
            .accessibilityLabel(showsUsual ? "Hide the usual classes" : "Show the usual classes")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, showsUsual ? 12 : 22)
        .padding(.horizontal, 12)
    }
}

/// One day, in order. When it is today, what's done is greyed back and the
/// block running now fills across as it runs down. A day off for a holiday
/// has none of it: the cycle's classes for that day are not on, and are
/// only listed, under the notice, when asked for.
struct DayList: View {
    let day: Int
    let live: Bool
    let now: Date
    var dayOff: DayOff?
    /// Whether this is the day the page follows the clock to, today or the next school day: its next class is marked.
    var upNext = false
    /// Whether a day off has its usual classes listed under its notice.
    @State private var showsUsual = false
    @Environment(\.pageStyle) private var style

    var body: some View {
        Group {
            if let dayOff {
                VStack(spacing: 4) {
                    DayOffNotice(dayOff: dayOff, showsUsual: $showsUsual)
                    if showsUsual {
                        Text("Usual classes — not on")
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                        // none of it is running, whatever the time
                        list(live: false, upNext: false)
                    }
                }
            } else {
                list(live: live, upNext: upNext)
            }
        }
        // asked for on one day off, not on every one after it
        .onChange(of: day) { showsUsual = false }
    }

    /// The day's classes: under Glow, down a line (GlassTimeline).
    @ViewBuilder
    private func list(live: Bool, upNext: Bool) -> some View {
        if style.isGlass {
            GlassTimeline(line: Timetable.lines[day], live: live, now: now, upNext: upNext)
        } else {
            rows(live: live)
        }
    }

    private func rows(live: Bool) -> some View {
        let cal = Timetable.calendar
        let minute = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let line = Timetable.lines[day]
        return VStack(spacing: 4) {
            if line.isEmpty {
                Text("Nothing on this day.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
            ForEach(Array(line.enumerated()), id: \.offset) { index, segment in
                let isNow = live && Double(segment.start) <= minute && minute < Double(segment.end)
                let isDone = live && minute >= Double(segment.end)
                let progress = isNow ? (minute - Double(segment.start)) / Double(segment.minutes) : 0
                Group {
                    if segment.isLesson {
                        LessonRow(segment: segment, isNow: isNow, minutesLeft: Int((Double(segment.end) - minute).rounded(.up)),
                                  progress: progress)
                    } else {
                        GapRow(segment: segment)
                    }
                }
                .background(alignment: .leading) {
                    if isNow {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 16).fill(segment.tint.opacity(0.08))
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(segment.tint.opacity(0.22))
                                    .frame(width: max(16, geo.size.width * progress))
                            }
                        }
                    }
                }
                .opacity(isDone ? 0.45 : 1)
            }
        }
    }
}

/* The width of the time column down the left of a day, and the gap either
   side of the colour bar. Both grow with the text size in Settings, so a time
   is never broken over two lines and the rows stay in line with each other. */
struct RowMetrics: DynamicProperty {
    @ScaledMetric(relativeTo: .subheadline) var time: CGFloat = 54
    @ScaledMetric(relativeTo: .subheadline) var gap: CGFloat = 12
}

/// A class in the day's list. Clicked, it shows the class's homework.
struct LessonRow: View {
    let segment: Segment
    let isNow: Bool
    let minutesLeft: Int
    /// How far through it is, while it is on.
    var progress: Double = 0
    var metrics = RowMetrics()
    @State private var showsHomework = false
    @State private var showsSchool = false

    var body: some View {
        Button {
            showsHomework = true
        } label: {
            pixelRow
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showsHomework) {
            HomeworkList(segment: segment, now: .now)
        }
        .accessibilityHint("Shows its homework")
        .sheet(isPresented: $showsSchool) {
            SchoolView(rooms: segment.schoolRooms, tint: segment.tint)
        }
    }

    private var pixelRow: some View {
        HStack(alignment: .top, spacing: metrics.gap) {
            VStack(alignment: .trailing, spacing: 1) {
                Text(Timetable.hhmm(segment.start))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(segment.minutes) min")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: metrics.time, alignment: .trailing)
            RoundedRectangle(cornerRadius: 2)
                .fill(segment.tint)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(segment.lessons, id: \.self) { lesson in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lesson.name)
                            .font(.body.weight(.semibold))
                        let detail = [lesson.room, lesson.staff.joined(separator: ", ")].filter { !$0.isEmpty }
                        if !detail.isEmpty {
                            Text(detail.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                if isNow {
                    Text("\(minutesLeft) min")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(segment.tint)
                }
                HomeworkBadge(segment: segment, tint: segment.tint)
                if !segment.schoolRooms.isEmpty {
                    Button {
                        showsSchool = true
                    } label: {
                        Image(systemName: "building.2.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(segment.tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(segment.tint.opacity(0.16), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Where it is in school")
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GapRow: View {
    let segment: Segment
    var metrics = RowMetrics()

    var body: some View {
        pixelBody
    }

    private var pixelBody: some View {
        HStack(spacing: metrics.gap) {
            Text(Timetable.hhmm(segment.start))
                .font(.footnote.monospacedDigit())
                .lineLimit(1)
                .frame(width: metrics.time, alignment: .trailing)
            Image(systemName: segment.symbol)
                .frame(width: 4)
            Text("\(segment.title) — \(segment.minutes) min")
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
    }
}
