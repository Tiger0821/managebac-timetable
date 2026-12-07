import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/* Glow's day, read as a timetable is: the times down the left, then a
   line with a dot to each class, then the classes. A class taught for two
   periods running is one stop. A short break is no more than its minutes,
   in the key, beside the line; lunch, or any longer gap, is a bar of its
   own. (The times were against the right-hand edge, and every break was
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
    @Environment(\.pageStyle) private var style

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
        // the full dot: the class on now, or the next; on any other day, its first
        let marked = lessons.first { !live || minute < Double($0.end) }?.id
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
                } else {
                    TimelineBreak(segment: stop.first)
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
                // white: the key is the Next box's alone
                Circle()
                    .fill(marked ? Color.white : Color.clear)
                    .overlay { Circle().strokeBorder(.white.opacity(marked ? 1 : 0.5), lineWidth: 2) }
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
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            details(first)
                            Spacer(minLength: 0)
                            Button {
                                showsHomework = true
                            } label: {
                                HomeworkBadge(segment: segment, tint: .white)
                            }
                            .buttonStyle(.plain)
                        }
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
                    Label("Where it is in school", systemImage: "building.2")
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

    /// The room, and on the day's first class the teacher, in the light grey under a name.
    @ViewBuilder
    private func details(_ lesson: Lesson) -> some View {
        let staff = showsStaff ? lesson.staff.joined(separator: ", ") : ""
        let words = [lesson.room, staff].filter { !$0.isEmpty }
        if !words.isEmpty {
            Text(words.joined(separator: " · "))
                .font(.light(.subheadline))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/* A gap between classes. A break is its minutes and a rule, small and
   grey, beside the line; lunch, or any longer gap, a faint bar across the
   names' column, with what it is said in it. None of it in the key, which
   is the Next box's and its light's alone. */
private struct TimelineBreak: View {
    let segment: Segment
    @Environment(\.pageStyle) private var style

    var body: some View {
        let short = segment.title == "Break"
        HStack(spacing: GlassTimeline.gap) {
            // under the times and the line
            TimeColumn(time: nil)
            Color.clear
                .frame(width: GlassTimeline.gutter, height: 1)
            if short {
                // ruled across, so it reads as the gap between two classes and not
                // as a third line of the one above it
                HStack(spacing: 8) {
                    Text("\(segment.minutes) min")
                        .font(.light(.caption))
                        .fixedSize()
                    Rectangle()
                        .frame(height: 1)
                        .opacity(0.3)
                }
                .foregroundStyle(.secondary)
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
        .padding(.vertical, short ? 0 : 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(segment.title), \(segment.minutes) minutes")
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
   beside the time is set a little smaller, all of it evenly, and past that
   it ends in an ellipsis; its letters are never pulled out of shape. */
struct ClassName: View {
    let name: String

    var body: some View {
        Text(name)
            .font(.heavy(.title3))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            // its own height, always: offered less from above (the box is measured once and
            // laid out again at that height), a name with a room under it shrank to share
            .fixedSize(horizontal: false, vertical: true)
            // and offered the row before the gap beside it is, so a short name keeps its size
            .layoutPriority(1)
    }
}
