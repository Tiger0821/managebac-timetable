import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/* Glow's day, read as a timetable is: the times down the left, then a
   line with a dot to each class, then the classes. A class taught for two
   periods running is one stop. A short break is "Break" and its minutes
   beside the line; lunch, or any longer gap, is a bar of its own. What is
   on now, class or gap, has a glowing dot and counts down; the next
   class's dot is white. (The times were against the right-hand edge, and every break was
   a pill on a branch, as tall as a class: a five-minute break took the
   room lunch did.) Every name is in the one heavy, wide face at the one size,
   as long as it is: "TOK" short, "Service Clubs" long. (They were once all
   drawn to one length, the short ones pulled wide and the long ones
   squeezed, so a day's names looked like five faces, and changing the day
   flickered: each row kept the last name's width for a frame.) */
struct GlassTimeline: View {
    let line: [Segment]
    let live: Bool
    let now: Date
    /// Whether the page is on this day by itself, following the clock (today, or the next school day once today's are done).
    var upNext = false
    /// Whether the short breaks between classes are listed (Settings); lunch always is.
    @AppStorage(GlassTimeline.showsBreaksKey) private var showsBreaks = true
    @Environment(\.pageStyle) private var style

    static let showsBreaksKey = "showsBreaks"

    /// The column the line and its dots run down, and the gap either side of it.
    static let gutter: CGFloat = 20
    static let gap: CGFloat = 12

    /// A stop on the line: a class, as many periods of it as run back to back, or a break.
    struct Stop: Identifiable {
        let id: Int
        let segments: [Segment]
        var first: Segment { segments[0] }
        var start: Int { first.start }
        var end: Int { segments[segments.count - 1].end }
        var isLesson: Bool { first.isLesson }
    }

    static func stops(_ line: [Segment]) -> [Stop] {
        var stops: [Stop] = []
        for (index, segment) in line.enumerated() {
            if let last = stops.last, last.isLesson, segment.isLesson, same(last.segments[last.segments.count - 1], segment) {
                stops[stops.count - 1] = Stop(id: last.id, segments: last.segments + [segment])
            } else {
                stops.append(Stop(id: index, segments: [segment]))
            }
        }
        return stops
    }

    /// The same class again: the same subjects in the same rooms.
    private static func same(_ a: Segment, _ b: Segment) -> Bool {
        a.lessons.map(\.subject) == b.lessons.map(\.subject) && a.lessons.map(\.rooms) == b.lessons.map(\.rooms)
    }

    var body: some View {
        let cal = Timetable.calendar
        let minute = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let stops = Self.stops(line)
        let lessons = stops.filter(\.isLesson)
        /* what is on now glows (`GlowDot`); the next class's dot is the white one: today's next, or the
           first of the next school day. A day picked by hand to look at has none filled: nothing on it is next */
        let marked = live ? lessons.first { minute < Double($0.start) }?.id : upNext ? lessons.first?.id : nil
        VStack(alignment: .leading, spacing: 0) {
            if line.isEmpty {
                Text("Nothing on this day.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
            ForEach(stops) { stop in
                if stop.isLesson {
                    let isNow = live && Double(stop.start) <= minute && minute < Double(stop.end)
                    TimelineClass(stop: stop, isNow: isNow, isDone: live && minute >= Double(stop.end),
                                  marked: stop.id == marked, showsStaff: stop.id == lessons.first?.id,
                                  minutesLeft: Int((Double(stop.end) - minute).rounded(.up)),
                                  progress: isNow ? (minute - Double(stop.start)) / Double(stop.end - stop.start) : 0)
                } else if showsBreaks || stop.first.title != "Break" {
                    let isNow = live && Double(stop.start) <= minute && minute < Double(stop.end)
                    TimelineBreak(segment: stop.first, isNow: isNow,
                                  minutesLeft: Int((Double(stop.end) - minute).rounded(.up)),
                                  progress: isNow ? (minute - Double(stop.start)) / Double(stop.end - stop.start) : 0)
                        .opacity(live && minute >= Double(stop.end) ? 0.45 : 1)
                }
            }
        }
        .padding(.horizontal, style.bareDay ? 4 : 12)
        // the line, from dot to dot, stopping short of each
        .backgroundPreferenceValue(DotKey.self) { dots in
            GeometryReader { geo in
                let frames = dots.map { geo[$0] }
                Path { path in
                    for (upper, lower) in zip(frames, frames.dropFirst()) {
                        path.move(to: CGPoint(x: upper.midX, y: upper.maxY + 3))
                        path.addLine(to: CGPoint(x: lower.midX, y: lower.minY - 3))
                    }
                }
                .stroke(.white.opacity(0.2), lineWidth: 2)
            }
        }
    }
}

/// Where each class's dot is, for the line between them.
private struct DotKey: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

/* What is on now, on the line: a drop of water in the key, with its light
   about it. It floats, bobbing, its edge never quite still; every few
   seconds a bead swells at its foot, hangs, lets go and runs down the line
   towards what is next, thinning as it goes; and small drops fly off its
   top and drift up and away. The drops are drawn soft and then cut at half
   their strength (`alphaThreshold`), so those near each other run together
   and pull apart as water does. A glint of white sits on it. With Reduce
   Motion it is a still drop. It all spills past the dot's frame and takes
   no room; what comes after it on the page draws over it. */
struct GlowDot: View {
    @Environment(\.pageStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// The water's canvas, and where in it the dot's middle is: room above for the drops that fly, more below for the drip.
    private static let canvas = CGSize(width: 56, height: 140)
    private static let middle = CGPoint(x: 28, y: 44)

    var body: some View {
        let key = style.keyColor
        let still = reduceMotion
        Color.clear
            .overlay {
                TimelineView(.animation(paused: still || scenePhase != .active)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    Canvas { ctx, _ in
                        Self.draw(in: &ctx, t: t, still: still, key: key)
                    }
                }
                .frame(width: Self.canvas.width, height: Self.canvas.height)
                .offset(y: Self.canvas.height / 2 - Self.middle.y)
                .allowsHitTesting(false)
            }
            .accessibilityHidden(true)
    }

    nonisolated private static func draw(in ctx: inout GraphicsContext, t: Double, still: Bool, key: Color) {
        let m = middle
        func blob(_ x: Double, _ y: Double, _ r: Double) -> Path {
            Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        // floating: the drop bobs a little
        let bob = still ? 0 : sin(t * 1.7) * 1.6
        let y = m.y + bob

        // its light, breathing
        let breath = still ? 0.5 : (sin(t * 2 * .pi / 2.8) + 1) / 2
        var light = ctx
        light.addFilter(.blur(radius: 6 + 4 * breath))
        light.opacity = 0.4 + 0.4 * breath
        light.fill(blob(m.x, y, 9 + 4 * breath), with: .color(key))

        var water = ctx
        water.addFilter(.alphaThreshold(min: 0.5, color: key))
        water.addFilter(.blur(radius: 1.8))
        water.drawLayer { layer in
            // the body: three blobs turning slowly about its middle, so its edge wobbles
            let wobble = still ? 0 : 1.4
            for i in 0..<3 {
                let a = t * 2.3 + Double(i) * 2.09
                layer.fill(blob(m.x + cos(a) * wobble, y + sin(a) * wobble, 6), with: .color(.black))
            }
            guard !still else { return }
            // the drip: a bead swells at the foot, then lets go and falls down the line, thinning
            let drip = (t / 2.8).truncatingRemainder(dividingBy: 1)
            if drip < 0.5 {
                let swell = drip / 0.5
                layer.fill(blob(m.x, y + 5 + 4.5 * swell, 2 + 2.4 * swell), with: .color(.black))
            } else {
                let fall = (drip - 0.5) / 0.5
                layer.fill(blob(m.x, y + 9.5 + 82 * fall * fall, 4.2 * (1 - 0.3 * fall)), with: .color(.black))
                // the neck it leaves for a moment as it pinches off
                if fall < 0.2 {
                    layer.fill(blob(m.x, y + 7, 2.6 * (1 - fall * 5)), with: .color(.black))
                }
            }
            // flying: small drops thrown off the top, rising and drifting aside, shrinking to nothing
            for i in 0..<3 {
                let period = 2.2 + Double(i) * 0.55
                let q = ((t + Double(i) * 0.9) / period).truncatingRemainder(dividingBy: 1)
                let side = i == 1 ? -1.0 : 1.0
                let x = m.x + side * (2 + 10 * q) + sin(q * 6 + Double(i)) * 2
                layer.fill(blob(x, y - 3 - 32 * q, 3.2 * (1 - 0.65 * q)), with: .color(.black))
            }
        }

        // a glint, as light on water
        var glint = ctx
        glint.opacity = 0.75
        glint.fill(Path(ellipseIn: CGRect(x: m.x - 3.6, y: y - 3.8, width: 3.2, height: 2.2)), with: .color(.white))
    }
}

extension VerticalAlignment {
    /// The middle of a class's name, which its dot is set on.
    private enum NameMiddle: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    static let nameMiddle = VerticalAlignment(NameMiddle.self)
}

/* A class on the line: its time, its dot, its name, and under the name its
   room (and, the day's first class, its teacher) with its homework at the
   far end. While it is on, the minutes left are at the end of its name's
   line, in the key. Tapped, it shows
   where it is in the 3D school; its homework count, or holding it, shows
   the homework. */
private struct TimelineClass: View {
    let stop: GlassTimeline.Stop
    let isNow: Bool
    let isDone: Bool
    let marked: Bool
    let showsStaff: Bool
    let minutesLeft: Int
    let progress: Double
    @State private var showsHomework = false
    @State private var showsSchool = false
    @Environment(\.pageStyle) private var style

    var body: some View {
        let segment = stop.first
        let lessons = segment.lessons
        let mapped = !segment.schoolRooms.isEmpty
        Button {
            // where it is in school; a class off the school's map shows its homework instead
            if mapped { showsSchool = true } else { showsHomework = true }
        } label: {
            HStack(alignment: .nameMiddle, spacing: GlassTimeline.gap) {
                TimeColumn(time: Timetable.hhmm(stop.start))
                    .foregroundStyle(.white)
                // on now, it glows; next, it is filled white; any other, a ring
                Group {
                    if isNow {
                        GlowDot()
                    } else {
                        Circle()
                            .fill(marked ? Color.white : Color.clear)
                            .overlay { Circle().strokeBorder(.white.opacity(marked ? 1 : 0.5), lineWidth: 2) }
                    }
                }
                .frame(width: 12, height: 12)
                .anchorPreference(key: DotKey.self, value: .bounds) { [$0] }
                .frame(width: GlassTimeline.gutter)
                VStack(alignment: .leading, spacing: 5) {
                    if let first = lessons.first {
                        HStack(alignment: .center, spacing: 10) {
                            ClassName(name: first.name)
                            Spacer(minLength: 0)
                            if isNow {
                                Text("\(minutesLeft) min")
                                    .font(.heavy(.subheadline))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    // whole, always: a long name gives way to it, not it to the name
                                    .fixedSize()
                            }
                        }
                        .alignmentGuide(.nameMiddle) { $0[VerticalAlignment.center] }
                        // no homework badge: held, the row has its homework
                        details(first)
                    }
                    // a block of options: each of the others under the first, on the same length
                    ForEach(Array(lessons.dropFirst().enumerated()), id: \.offset) { _, lesson in
                        ClassName(name: lesson.name)
                            .padding(.top, 6)
                        details(lesson)
                    }
                    if isNow {
                        TimerLine(progress: progress)
                            .padding(.top, 6)
                    }
                }
            }
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .opacity(isDone ? 0.45 : 1)
        // held, either: its homework, or where it is
        .contextMenu {
            Button {
                showsHomework = true
            } label: {
                Label("Homework", systemImage: "checklist")
            }
            if mapped {
                Button {
                    showsSchool = true
                } label: {
                    Label("Location", systemImage: "building.2")
                }
            }
        }
        .popover(isPresented: $showsHomework) {
            HomeworkList(segment: segment, now: .now)
        }
        .accessibilityHint(mapped ? "Shows where it is in school" : "Shows its homework")
        .sheet(isPresented: $showsSchool) {
            SchoolView(rooms: segment.schoolRooms, tint: style.keyColor)
        }
    }

    /* The room in the light grey under a name, as on every class; and on the
       day's first class, the teacher on a line of their own under it, in
       brackets: "(Benedikt Gottschlich)". Narrower if it must be, never cut. */
    @ViewBuilder
    private func details(_ lesson: Lesson) -> some View {
        let staff = showsStaff ? lesson.staff.joined(separator: ", ") : ""
        if !lesson.room.isEmpty || !staff.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                if !lesson.room.isEmpty {
                    NarrowingText(text: lesson.room, font: { .system(.subheadline).width($0) })
                }
                // smaller than the room: the smallest text size there is
                if !staff.isEmpty {
                    NarrowingText(text: "(\(staff))", font: { .system(.caption2).width($0) })
                }
            }
            .foregroundStyle(.secondary)
        }
    }
}

/* A gap between classes. A break is "Break · 5 min" and a rule, small and
   grey, beside the line; lunch, or any longer gap, a faint bar across the
   names' column, with what it is said in it. While one is on, it is where
   you are: a glowing dot of its own on the line, between the class just
   done and the white dot of the next, its name and the minutes left in
   white, and a bar filling as it runs, as a class's does while it is on. */
private struct TimelineBreak: View {
    let segment: Segment
    let isNow: Bool
    let minutesLeft: Int
    let progress: Double

    var body: some View {
        let short = segment.title == "Break"
        HStack(alignment: .nameMiddle, spacing: GlassTimeline.gap) {
            // under the times and the line
            TimeColumn(time: nil)
            if isNow {
                GlowDot()
                    .frame(width: 12, height: 12)
                    .anchorPreference(key: DotKey.self, value: .bounds) { [$0] }
                    .frame(width: GlassTimeline.gutter)
                on(short: short)
            } else {
                Color.clear
                    .frame(width: GlassTimeline.gutter, height: 1)
                off(short: short)
            }
        }
        .padding(.vertical, isNow && short ? 10 : short ? 0 : 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isNow ? "\(segment.title), \(minutesLeft) minutes left"
                                  : "\(segment.title), \(segment.minutes) minutes")
    }

    /// The gap while it is on: its name, the minutes left, and the bar running.
    private func on(short: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(segment.title)
                    .font(.heavy(.subheadline))
                Spacer(minLength: 0)
                Text("\(minutesLeft) min left")
                    .font(.heavy(.subheadline))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
            }
            .alignmentGuide(.nameMiddle) { $0[VerticalAlignment.center] }
            TimerLine(progress: progress)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, short ? 0 : 12)
        .padding(.vertical, short ? 0 : 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(short ? Color.clear : Color.white.opacity(0.12), in: .rect(cornerRadius: 12, style: .continuous))
    }

    /// The breaks' own red, the same whatever the key.
    static let red = Color(red: 1, green: 0x5A / 255, blue: 0x52 / 255)

    /// The gap any other time: a short break in red on a branch, or lunch's faint bar.
    @ViewBuilder
    private func off(short: Bool) -> some View {
        if short {
            // on a small branch curling off the line, so it reads as the gap between
            // two classes and not as a third line of the one above it
            Text("\(segment.title) · \(segment.minutes) min")
                .font(.light(.caption))
                .fixedSize()
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Self.red)
            .background(alignment: .leading) {
                ZStack {
                    Branch()
                        .stroke(Self.red.opacity(0.75), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    // and a tiny dot on the line where it leaves
                    Knot()
                        .fill(Self.red)
                }
                .frame(width: GlassTimeline.gutter / 2 + GlassTimeline.gap - 4)
                    .offset(x: -(GlassTimeline.gutter / 2 + GlassTimeline.gap))
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(segment.title)
                    .font(.heavy(.footnote))
                Text("\(segment.minutes) min")
                    .font(.light(.footnote))
            }
            .foregroundStyle(.white.opacity(0.75))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.07), in: .rect(cornerRadius: 12, style: .continuous))
        }
    }
}

/// From the line at the left edge, down and round to the right, ending level with the middle.
private struct Branch: Shape {
    /// How tight it turns.
    static func radius(in rect: CGRect) -> CGFloat { min(9, rect.width - 2, rect.midY) }

    func path(in rect: CGRect) -> Path {
        let radius = Self.radius(in: rect)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY - radius - 2))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.midY), control: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// The tiny dot on the line where a branch leaves it.
private struct Knot: Shape {
    func path(in rect: CGRect) -> Path {
        let size: CGFloat = 5
        let y = rect.midY - Branch.radius(in: rect)
        return Path(ellipseIn: CGRect(x: rect.minX - size / 2, y: y - size / 2, width: size, height: size))
    }
}

/* The column of times down the left of the day: each as wide as the widest
   a time can be, "00:00" at the text size, so the line and the names after
   it stay straight. A row with no time keeps the column's width and adds
   no height. */
private struct TimeColumn: View {
    let time: String?

    var body: some View {
        ZStack(alignment: .leading) {
            Text("00:00")
                .hidden()
            if let time {
                Text(time)
            }
        }
        .font(.light(.subheadline))
        .monospacedDigit()
        .lineLimit(1)
        .fixedSize()
        .frame(height: time == nil ? 0 : nil, alignment: .top)
    }
}

/* A class's name: heavy and wide, at its own length. One that won't fit
   beside the time is set in a narrower cut of the face, and only past the
   compressed one a little smaller (NarrowingText); it is never cut short. */
struct ClassName: View {
    let name: String

    var body: some View {
        NarrowingText(text: name, font: { .system(.title3, weight: .black).width($0) }, smallest: 0.75)
            // its own height, always: offered less from above (the box is measured once and
            // laid out again at that height), a name with a room under it shrank to share
            .fixedSize(horizontal: false, vertical: true)
            // and offered the row before the gap beside it is, so a short name keeps its size
            .layoutPriority(1)
    }
}
