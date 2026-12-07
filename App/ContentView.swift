import SwiftUI
import WidgetKit

/// The boxes that can be moved around, in the order they come in: what is on,
/// then the day it is part of, then the holidays and the homework, which are
/// looked at now and then. (The holidays were second, and pushed the day's
/// classes, what the page is for, down to the bottom of the screen.)
enum Box: String, CaseIterable {
    case now, days, timetable, holiday, homework

    /// A saved order, with anything missing from it put back at the end.
    static func order(from saved: String) -> [Box] {
        var boxes: [Box] = []
        for name in saved.split(separator: ",") {
            if let box = Box(rawValue: String(name)), !boxes.contains(box) { boxes.append(box) }
        }
        return boxes + allCases.filter { !boxes.contains($0) }
    }
}

/* The dock, as an app: today's date and the time, what's on now, a picker
   for any of the ten days in the cycle, the picked day underneath, and the
   next national holiday. It follows the clock until a day is picked by hand;
   Today brings it back. The four boxes can be put in any order — touch and
   hold one to move it — and the order is kept. Behind it all is the sky as it
   is outside, and a clear one until the weather is known.

   Nothing else is on the page. The settings, and where everything comes
   from, are a page of their own off the right-hand edge: a swipe in from
   that edge, or the gear by the clock, slides it across. */
struct ContentView: View {
    /// A cycle day (0-9) picked by hand; nil follows the clock.
    @State private var picked: Int?
    @AppStorage("boxOrder") private var savedOrder = ""
    /// The page's scroll position, so a box held at the edge can scroll it.
    @State private var scrollPosition = ScrollPosition()
    @State private var scroller = Scroller()
    /// Where the finger and the day have the page, for Glow's light (LivingGlow).
    @State private var light = PageLight()
    @State private var weather = WeatherModel()
    /// The strip of open sky under the date, measured on the page, and where
    /// the page starts on the screen: together they place the sun.
    @State private var skyWindow = CGRect.zero
    @State private var pageOrigin = CGPoint.zero
    @Environment(\.scenePhase) private var scenePhase
    /// Whose timetable it is; nil until setup has been done.
    @State private var profile = Timetable.profile
    /// Setup again, to change the name, the form or the classes.
    @State private var editing = false
    /// The homework read from ManageBac, and whether its sign-in page is up.
    @Bindable private var homework = Homework.shared
    /// Whether the settings page is across the screen.
    @State private var settingsOpen = false
    /// While a finger is pulling it: how far across it is, 0 (away) to 1.
    @State private var pull: CGFloat?
    /// The iPad's idle screen, up in place of the page while it is charging.
    private var idle = IdleMode.shared
    /// The page's look (`PageLook.swift`), its key colour under Glow, and
    /// whether the look has been asked for yet.
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @AppStorage(WrappedKey.key) private var lookKey = WrappedKey.lilac
    @AppStorage(PageLook.askedKey) private var lookAsked = false

    private var style: PageStyle { PageStyle(look: look, key: lookKey) }

    /* Those who set up before there was a choice of look are asked once,
       the next time the page is up; new people are asked in setup. */
    private var askingLook: Binding<Bool> {
        Binding {
            profile != nil && !lookAsked && !idle.showing && !editing
        } set: { showing in
            if !showing { lookAsked = true }
        }
    }

    private var boxOrder: Binding<[Box]> {
        Binding {
            Box.order(from: savedOrder)
        } set: { boxes in
            savedOrder = boxes.map(\.rawValue).joined(separator: ",")
        }
    }

    var body: some View {
        let _ = homework.signingIn
        Group {
            if profile != nil, idle.showing {
                // the page goes while the room is up, sky and all: one sky painting at a time
                IdleScreen(weather: weather)
                    .transition(.opacity)
            } else if let profile {
                GeometryReader { geo in
                    let span = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
                    let across = pull ?? (settingsOpen ? 1 : 0)
                    ZStack {
                        // the day's rows are laid out from the profile without being handed it,
                        // so a changed profile gets a page of its own rather than a stale one
                        page(for: profile)
                            .id(profile)
                            // it gives way as settings comes over it, a little, and dims
                            .offset(x: -across * span * 0.3)
                            .overlay {
                                Color.black.opacity(0.35 * across)
                                    .ignoresSafeArea()
                                    .allowsHitTesting(false)
                            }
                            .allowsHitTesting(across == 0)
                            .accessibilityHidden(settingsOpen)
                            .gesture(EdgeSwipe(edge: .right) { state, distance, speed in
                                pulled(state, fraction: -distance / span, speed: -speed, opening: true)
                            })
                        SettingsPanel(profile: profile) {
                            editing = true
                        } close: {
                            withAnimation(.snappy(duration: 0.3)) { settingsOpen = false }
                        }
                        .offset(x: (1 - across) * span)
                        .accessibilityHidden(!settingsOpen)
                        .gesture(EdgeSwipe(edge: .left) { state, distance, speed in
                            pulled(state, fraction: distance / span, speed: speed, opening: false)
                        })
                    }
                }
                // a knock as it opens, and a lighter one as it goes
                .sensoryFeedback(trigger: settingsOpen) { _, open in
                    open ? .impact(weight: .medium) : .impact(weight: .light)
                }
            } else {
                SetupView(existing: nil) { use($0) }
            }
        }
        .sheet(isPresented: $editing) {
            SetupView(existing: profile) {
                use($0)
                editing = false
            } cancel: {
                editing = false
            }
        }
        .sheet(isPresented: $homework.signingIn) {
            ManageBacSignIn()
        }
        .sheet(isPresented: askingLook) {
            LookQuestion { lookAsked = true }
        }
        // ManageBac is read from a page that has to be in the window to load here
        .background { ManageBacReading() }
        .environment(\.pageStyle, style)
        // the widgets and the day on the Lock Screen are drawn in the look too; once
        // it has settled, so a colour being dragged about the picker isn't sent at every step
        .task(id: style) {
            guard (try? await Task.sleep(for: .milliseconds(600))) != nil else { return }
            shareLook()
        }
    }

    /// Hands the look to the widgets and the Live Activity, which redraw in it when it has changed.
    private func shareLook() {
        guard SharedLook.save(style.isGlass ? style.key : nil) else { return }
        WidgetCenter.shared.reloadAllTimelines()
        Task { await ClassActivityManager.restyle() }
    }

    /* A finger pulling the settings page in from the right edge, or pushing
       it back from the left. `fraction` is how far across the screen it has
       come and `speed` how fast, both in the direction of the swipe. The page
       follows the finger; let go and it carries on if it was past a third of
       the way or moving quickly, and goes back otherwise. */
    private func pulled(_ state: UIGestureRecognizer.State, fraction: CGFloat, speed: CGFloat, opening: Bool) {
        let fraction = min(1, max(0, fraction))
        switch state {
        case .began, .changed:
            pull = opening ? fraction : 1 - fraction
        case .ended:
            let carriesOn = fraction > 0.35 || speed > 600
            withAnimation(.snappy(duration: 0.3)) {
                settingsOpen = opening ? carriesOn : !carriesOn
                pull = nil
            }
        default:
            withAnimation(.snappy(duration: 0.3)) { pull = nil }
        }
    }

    /// Take up a profile from setup: keep it, lay the fortnight out for it,
    /// and have the widgets do the same.
    private func use(_ new: Profile) {
        new.save()
        Timetable.profile = new
        withAnimation(.snappy) {
            profile = new
            picked = nil
        }
        WidgetCenter.shared.reloadAllTimelines()
        // the watch lays out the same profile, and the reminders name its classes
        TimetableApp.remind()
        // a day already on the Lock Screen was laid out for the old profile
        Task { await ClassActivityManager.refresh(reset: .everything) }
    }

    private func page(for profile: Profile) -> some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let snapshot = Timetable.snapshot(at: now)
            let today = Timetable.cycleDay(of: now)
            let followed = snapshot.followedDay
            let shown = picked ?? followed ?? 0
            let daysOff = snapshot.cycleDaysOff
            let phase = weather.current?.phase(at: now)
            let scene = weather.scene(at: now)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if style.isGlass {
                        GlassHeader(weather: weather.current, isDay: phase != .night) {
                            withAnimation(.snappy(duration: 0.3)) { settingsOpen = true }
                        }
                    } else {
                        DateHeader()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            // beside the clock, where the date above it has the full width
                            .overlay(alignment: .bottomTrailing) {
                                Button {
                                    withAnimation(.snappy(duration: 0.3)) { settingsOpen = true }
                                } label: {
                                    Image(systemName: "gearshape")
                                        .font(.body.weight(.medium))
                                        .frame(width: 38, height: 38)
                                }
                                .buttonStyle(.plain)
                                .glassEffect(.regular.interactive(), in: .circle)
                                .offset(y: 6)
                                .accessibilityLabel("Settings")
                            }
                        SkyStrip(profile: profile, weather: weather.current, isDay: phase != .night) {
                            editing = true
                        }
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .named("page"))
                        } action: { frame in
                            skyWindow = frame
                        }
                    }
                    ReorderableStack(order: boxOrder, scroller: scroller) { box in
                        switch box {
                        case .now:
                            NowCard(snapshot: snapshot, now: now)
                                // the light behind the page hangs over this box, and goes where it goes
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
                                    if style.isGlass { light.boxTop = top }
                                }
                        case .holiday: HolidayCard(now: now)
                        case .days: DayPicker(picked: $picked, shown: shown, today: today,
                                               followed: followed, daysOff: daysOff)
                        case .timetable:
                            DayCard(day: shown, today: today, snapshot: snapshot, now: now,
                                    dayOff: daysOff[shown], picked: $picked)
                        case .homework: HomeworkCard(now: now)
                        }
                    }
                    // the boxes are in white: the key is the Next box's, filled, and its light's
                    .whiteInk()
                }
                .padding(.horizontal)
                .padding(.top, 12)
                .padding(.bottom, 40)
                .coordinateSpace(.named("page"))
                // under Glow every word is in the one key colour, and in the one wide face
                .keyInk()
                .fontWidth(style.isGlass ? .expanded : nil)
            }
            .scrollPosition($scrollPosition)
            // a finger down anywhere on the page, for the light to lean towards
            .gesture(TouchWatch { point in
                if style.isGlass, light.touch != point { light.touch = point }
            })
            // the light's breath follows the day: quicker before a class, smaller as one runs out
            .onChange(of: now, initial: true) {
                if style.isGlass { light.feel(snapshot, at: now) }
            }
            // keep the Lock Screen's day going: today's up, the next one booked
            .task(id: now) { await ClassActivityManager.refresh() }
            .onScrollGeometryChange(for: ScrollExtent.self) { geometry in
                let top = -geometry.contentInsets.top
                return ScrollExtent(offset: geometry.contentOffset.y, top: top,
                                    bottom: max(top, geometry.contentSize.height + geometry.contentInsets.bottom
                                                - geometry.containerSize.height),
                                    leading: geometry.contentInsets.leading)
            } action: { _, extent in
                scroller.offset = extent.offset
                scroller.range = extent.top...extent.bottom
                if style.isGlass {
                    light.scrolled = extent.offset - extent.top
                    light.length = extent.bottom - extent.top
                }
                let origin = CGPoint(x: extent.leading, y: -extent.top)
                if origin != pageOrigin { pageOrigin = origin }
            }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                scroller.frame = frame
            }
            .onAppear {
                let position = $scrollPosition
                scroller.scrollTo = { position.wrappedValue.scrollTo(y: $0) }
            }
            .background {
                backdrop(scene)
                    .ignoresSafeArea()
            }
            // the backdrop again over the top of the screen, thinning out just below the
            // status bar, so the page fades away as it slides up under the clock
            .overlay {
                backdrop(scene, grain: false)
                    .mask(alignment: .top) {
                        LinearGradient(stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: pageOrigin.y + 8)
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            // every sky is dark at the top, so over one the page is always in its dark colours
            // and Glow is always on Wrapped's near-black
            .preferredColorScheme(style.isGlass || scene != nil ? .dark : nil)
        }
        .task {
            // look again every couple of minutes; each refresh decides whether it is time to fetch
            while !Task.isCancelled {
                await weather.refresh()
                await Homework.shared.refresh()
                try? await Task.sleep(for: .seconds(120))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await weather.refresh() }
                Task { await Homework.shared.refresh() }
            }
        }
    }

    /// What is behind the page: the sky, from the first frame (`WeatherModel.scene`),
    /// or under Glow, Wrapped's art (`WrappedField`).
    @ViewBuilder
    private func backdrop(_ scene: SkyScene, grain: Bool = true) -> some View {
        if style.isGlass {
            PageGlow(key: lookKey, light: light, grain: grain)
        } else {
            PixelSky(scene: scene, window: skyWindow.offsetBy(dx: pageOrigin.x, dy: pageOrigin.y))
        }
    }
}

/* The top of the page under Glow: the day as the page's title, "Monday",
   heavy and in white, with the date and the weather in a line under it,
   and the gear for Settings across from it on a round of glass. All of it
   on the one left edge the page's boxes keep to. (It was a pill of
   weather and the date centred over boxes that were not.) No clock: the
   phone has its own. Whose timetable it is is in Settings. */
private struct GlassHeader: View {
    let weather: Weather?
    let isDay: Bool
    let settings: () -> Void

    var body: some View {
        // turning over at midnight
        TimelineView(.everyMinute) { context in
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.date.formatted(.dateTime.weekday(.wide)))
                        .font(.heavy(.largeTitle))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    line(date: context.date)
                }
                .foregroundStyle(.white)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button(action: settings) {
                    Image(systemName: "gearshape")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("Settings")
            }
            .padding(.horizontal, 4)
        }
    }

    /// "December 7 · ☁ 24° Partly cloudy": the date, then the weather once it is known.
    private func line(date: Date) -> some View {
        HStack(spacing: 5) {
            Text(date.formatted(.dateTime.day().month(.wide)))
            if let weather {
                Text("·")
                Image(systemName: weather.sky.symbol(isDay: isDay))
                    .symbolRenderingMode(.hierarchical)
                Text(Weather.degrees(weather.temperature))
                    .font(.heavy(.subheadline))
                Text(weather.sky.label(isDay: isDay))
            }
        }
        .font(.light(.subheadline).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .opacity(0.8)
    }
}

/// How far the page is scrolled, how far it can go either way, and how far
/// in from the left edge of the screen it starts.
private struct ScrollExtent: Equatable {
    var offset: CGFloat
    var top: CGFloat
    var bottom: CGFloat
    var leading: CGFloat
}

#Preview {
    ContentView()
}
