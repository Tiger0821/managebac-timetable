import SwiftUI

/* Settings: everything that isn't the day itself — the Lock Screen switch,
   whose timetable this is, how the page and the widgets work, and where the
   timetable, the holidays and the weather come from.

   It is a page of its own, kept off the right-hand edge of the screen so the
   day's page has nothing on it but the day. Swipe in from that edge, or tap
   the gear, and it slides across; swipe back from the left edge, or tap the
   arrow, and it goes. ContentView does the sliding. */
struct SettingsPanel: View {
    let profile: Profile
    /// Open setup again, to change the name, the form or the classes.
    let edit: () -> Void
    let close: () -> Void
    @AppStorage(GlassTimeline.showsBreaksKey) private var showsBreaks = true
    @AppStorage("boxOrder") private var savedOrder = ""
    @AppStorage("classReminders") private var reminders = true
    @AppStorage(ClassReminders.leadsKey) private var leads = ClassReminders.standard
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @Environment(\.pageStyle) private var style

    var body: some View {
        // its own clock, for the Lock Screen switch's status
        TimelineView(.everyMinute) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack(spacing: 14) {
                        Button(action: close) {
                            Image(systemName: "chevron.left")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(style.isGlass ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                                .frame(width: 44, height: 44)
                                .background(style.isGlass ? Color.clear : Color(.secondarySystemGroupedBackground), in: .circle)
                        }
                        .buttonStyle(.plain)
                        .modifier(GlassPillIf(style.isGlass))
                        .accessibilityLabel("Back to the timetable")
                        Text("Settings")
                            .display(.largeTitle.weight(.bold))
                    }

                    // Glow keeps the main screen to the day, so whose timetable it is lives here, first
                    if style.isGlass {
                        you(hint: "Your form, your classes and your clubs.")
                    }

                    SettingsSection("Look", symbol: "paintpalette") {
                        LookChoice()
                        Text(look == .pixel
                             ? "The weather outside as pixel art, behind Liquid Glass boxes."
                             : "Spotify Wrapped \u{2019}26 in glass: near-black, the words in white, the day picked and the boxes\u{2019} titles in one key color, and the color glowing through frosted boxes from the top and bottom of the screen. The widgets and the Lock Screen follow it; the Apple Watch and the iPad's idle room stay pixel art.")
                    }

                    if style.isGlass {
                        SettingsSection("Day", symbol: "list.bullet") {
                            Toggle(isOn: $showsBreaks) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Show breaks")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(showsBreaks ? "Each short break between classes, and its minutes."
                                                     : "Classes follow one another. Lunch is still shown.")
                                }
                            }
                        }
                    }

                    SettingsSection("Lock Screen", symbol: "lock.iphone") {
                        LockScreenSettings(now: context.date)
                    }

                    if IdleMode.isPad {
                        SettingsSection("Idle Screen", symbol: "moon.stars") {
                            IdleSettings()
                        }
                    }

                    SettingsSection("Reminders", symbol: "bell.badge") {
                        Toggle(isOn: $reminders) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Send notifications")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(ClassReminders.summary(ClassReminders.parse(leads)))
                            }
                        }
                        .onChange(of: reminders) { TimetableApp.remind() }
                        if reminders {
                            // up to three times, each on a wheel of its own, as the Clock app's timer
                            ReminderTimes { TimetableApp.remind() }
                        }
                        Text("Turn a wheel to Off for fewer. The Apple Watch sends its own, 15 and 5 minutes before, and taps your wrist; with Timetable open once on it, the phone leaves those two to it.")
                    }

                    SettingsSection("ManageBac", symbol: "checklist") {
                        ManageBacSettings()
                        Text(style.isGlass ? "Hold a class in the day's list, or tap its homework count, to see its homework; tap the class for where it is in school. Timetable reads what's set from your ManageBac, signed in as you."
                             : "Tap a class in the day's list to see its homework. Timetable reads what's set from your ManageBac, signed in as you.")
                    }

                    // the pixel look keeps it here; Glow has it first (see the top)
                    if !style.isGlass {
                        you(hint: "Your form, your classes and your clubs. Tapping your name under the clock opens this too.")
                    }

                    SettingsSection("The page", symbol: "rectangle.3.group") {
                        Text("Touch and hold a box to move it; the others make room, and the order is kept. Hold it at the top or bottom of the screen to scroll.")
                        if Box.order(from: savedOrder) != Box.allCases {
                            Divider()
                            Button("Put the boxes back as they came") {
                                withAnimation(.snappy) { savedOrder = "" }
                            }
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.tint)
                        }
                    }

                    SettingsSection("Widgets", symbol: "square.grid.2x2") {
                        Text("Touch and hold the Home Screen or Lock Screen, tap Edit, then Add Widget, and search for Timetable.")
                    }

                    SettingsSection("Sources", symbol: "book.closed") {
                        Link(destination: Timetable.source) {
                            Label("Prime Timetable", systemImage: "arrow.up.right.square")
                        }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        Text("Read from the school's published timetable on \(TimetableData.readOn) (\(TimetableData.edition)). The week of Mon 7 Sep is an even week; the rest alternate.")
                        Divider()
                        Text("Holidays are Taiwan's national holidays from the government office calendars for 2026 and 2027.")
                        Divider()
                        Link(destination: URL(string: "https://open-meteo.com/")!) {
                            Label("Weather data by Open-Meteo.com", systemImage: "arrow.up.right.square")
                        }
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                        Text("The sky behind the page is the weather near where the phone is, looked up again every ten minutes.")
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .keyInk()
            .background {
                if style.isGlass {
                    WrappedField(key: style.key, kind: .question).ignoresSafeArea()
                } else {
                    Color(.systemGroupedBackground).ignoresSafeArea()
                }
            }
        }
    }

    /// Whose timetable it is, and the way back into setup to change it.
    private func you(hint: String) -> some View {
        SettingsSection("You", symbol: "person.crop.circle") {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name.isEmpty ? "Your timetable" : profile.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("\(profile.form) · \(profile.subjects.count) classes")
                }
                Spacer()
                Button("Change", action: edit)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.tint)
            }
            Text(hint)
        }
    }
}

/// Glow's frosted pill, only under it.
private struct GlassPillIf: ViewModifier {
    let on: Bool
    init(_ on: Bool) { self.on = on }

    func body(content: Content) -> some View {
        if on { content.glassPill() } else { content }
    }
}

/// A titled box of settings.
struct SettingsSection<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: Content
    @Environment(\.pageStyle) private var style

    init(_ title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if style.isGlass {
                Text(title)
                    .boxTitle(.secondary)
                    .padding(.horizontal, 6)
            } else {
                Label(title, systemImage: symbol)
                    .font(.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
            }
            if style.isGlass {
                VStack(alignment: .leading, spacing: 12) {
                    content
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .box()
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    content
                }
                // the explanations are the small grey print; titles, switches
                // and buttons say so themselves
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
            }
        }
    }
}

/* A swipe in from one edge of the screen, reporting how far the finger has
   come and how fast it is going. It is UIKit's own edge recogniser, the one
   behind the swipe back in every navigation stack: it only answers to a
   touch that starts at the edge, so scrolling the page, and holding a box to
   move it, are left alone. */
struct EdgeSwipe: UIGestureRecognizerRepresentable {
    let edge: UIRectEdge
    /// The state, then the distance and the speed across the screen, in
    /// points and points a second, to the right being positive.
    let action: (UIGestureRecognizer.State, CGFloat, CGFloat) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIScreenEdgePanGestureRecognizer {
        let recognizer = UIScreenEdgePanGestureRecognizer()
        recognizer.edges = edge
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        action(recognizer.state, recognizer.translation(in: recognizer.view).x, recognizer.velocity(in: recognizer.view).x)
    }
}
