import SwiftUI
import RealityKit

/* The school in 3D, to show where a class is: the floors above its room
   lift away and fade, the room glows on its floor and a pin bobs over it.
   It moves the way Apple Maps does (SchoolGestures has how): drag to move
   it, pinch to zoom, twist two fingers to turn it, drag two fingers up or
   down to tilt, double-tap to zoom in, tap with two fingers to zoom out.
   It turns slowly by itself until it's touched; the compass turns it back
   to north, the front of the building facing you.

   Under Glow it is the page's night: the school a grey model in the dark,
   the room lit in the key with its light on the walls round it (no pin,
   no yellow), the words white and wide as the page's are, and the room
   chips as the day picker's. It doesn't turn by itself: it glides in to
   the room once as it opens, and then moves only when it is touched. */
struct SchoolView: View {
    /// The rooms to choose between, as the timetable names them.
    let rooms: [String]
    var tint: Color = .accentColor

    @Environment(\.dismiss) private var dismiss
    @Environment(\.pageStyle) private var style
    @State private var stage = SchoolStage()
    @State private var chosen: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack(alignment: .topTrailing) {
                SchoolScene(stage: stage)
                VStack(spacing: 10) {
                    // under Glow it never turns by itself, so there is nothing to stop
                    if !style.isGlass {
                        Button {
                            stage.spinning.toggle()
                        } label: {
                            Image(systemName: stage.spinning ? "pause.fill" : "rotate.3d")
                                .font(.footnote.weight(.bold))
                                .frame(width: 40, height: 40)
                                .background(.regularMaterial, in: .circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(stage.spinning ? "Stop turning" : "Turn the school")
                    }
                    Compass(stage: stage)
                }
                .padding(12)
            }
            chips
        }
        .background(style.isGlass ? Wrapped.ground : Color.schoolSky)
        // in colour, a light sky, so dark words on it, whatever the rest of the app is in;
        // under Glow, the page's own dark, and its white
        .environment(\.colorScheme, style.isGlass ? .dark : .light)
        // words of its own colour, not the white or the key the page's boxes set
        .foregroundStyle(Color.primary)
        #if os(macOS)
        .frame(minWidth: 620, idealWidth: 780, minHeight: 540, idealHeight: 660)
        #endif
        .onAppear { choose(rooms.first) }
    }

    private var room: SchoolMap.Room? { chosen.flatMap(SchoolMap.room(named:)) }

    @ViewBuilder
    private var header: some View {
        if style.isGlass {
            // as the page's own title: the room heavy and wide in white, the floor light and
            // grey under it, and a round of glass to close it, as the gear is
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(caption)
                        .font(.heavy(.title))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(detail)
                        .font(.light(.subheadline))
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(.white)
                Spacer(minLength: 12)
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close")
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 10)
        } else {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(caption)
                        .font(.title2.weight(.bold))
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .font(.body.weight(.semibold))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 10)
        }
    }

    private var caption: String {
        guard let room else { return "Kuei Shan" }
        return room.shortName == room.floorName ? room.floorName : "\(room.floorName) · \(room.shortName)"
    }

    private var detail: String {
        guard let room else { return "Drag to turn · pinch to zoom" }
        guard room.area != nil else { return "Floor \(room.floor + 1) · the room isn't on the plan yet" }
        return room.floor == SchoolMap.floors - 1 ? "Floor \(room.floor + 1) · roof lifted away" : "Floor \(room.floor + 1) · floors above lifted away"
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("Whole school", for: nil)
                ForEach(rooms, id: \.self) { name in
                    let room = SchoolMap.room(named: name)
                    chip(room.map { $0.shortName == $0.floorName ? $0.floorName : "\($0.floorName) \($0.shortName)" } ?? name, for: name)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        // under Glow, on the page's dark, as the day picker is
        .background { if style.isGlass { Wrapped.ground } else { Rectangle().fill(.bar) } }
    }

    private func chip(_ title: String, for name: String?) -> some View {
        let on = chosen == name
        return Button {
            choose(name)
        } label: {
            if style.isGlass {
                // the day picker's chips: the one picked filled in white, the rest white on the panel
                Text(title)
                    .font(.system(.footnote, weight: .black).width(.expanded))
                    .padding(.horizontal, 16)
                    .frame(minHeight: 40)
                    .foregroundStyle(on ? Wrapped.onKey : .white)
                    .background(on ? Color.white : style.key.panel, in: .rect(cornerRadius: 14, style: .continuous))
            } else {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .foregroundStyle(on ? Color.white : Color.primary)
                    .background(on ? tint : Color.secondary.opacity(0.15), in: .capsule)
            }
        }
        .buttonStyle(.plain)
    }

    private func choose(_ name: String?) {
        chosen = name
        stage.show(name.flatMap(SchoolMap.room(named:)))
    }
}

extension Color {
    static let schoolSky = Color(red: 0.81, green: 0.90, blue: 0.95)
}

extension Segment {
    /// The rooms of this segment's classes that the school plan can show,
    /// at least by their floor.
    var schoolRooms: [String] {
        var seen = Set<String>()
        return lessons.flatMap(\.rooms).filter { SchoolMap.room(named: $0) != nil && seen.insert($0).inserted }
    }
}

/// The 3D view itself, with the Apple Maps gestures laid over it.
private struct SchoolScene: View {
    let stage: SchoolStage
    @Environment(\.pageStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            RealityView { content in
                content.camera = .virtual
                stage.install(await SchoolModel.geometry(), night: style.isGlass ? style.key : nil,
                              alive: style.isGlass && !reduceMotion, in: &content)
            } placeholder: {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .overlay { SchoolGestures(stage: stage) }
            .onChange(of: geo.size, initial: true) { _, size in
                stage.fit(size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("3D model of the school")
    }
}

/// As in Maps: shows which way is north once the school is turned, and
/// turns it back when tapped.
private struct Compass: View {
    let stage: SchoolStage
    @Environment(\.pageStyle) private var style

    var body: some View {
        let heading = stage.heading
        if abs(heading) > 0.02 {
            Button {
                stage.faceNorth()
            } label: {
                ZStack {
                    if !style.isGlass {
                        Circle().fill(.regularMaterial)
                    }
                    Text("N")
                        .font(.system(size: 10, weight: .heavy))
                        .offset(y: -11)
                    // under Glow in white and grey: the key is the room's light alone
                    Needle().fill(style.isGlass ? Color.white : .red).frame(width: 8, height: 9).offset(y: 1)
                    Needle().rotation(.degrees(180)).fill(Color.secondary).frame(width: 8, height: 9).offset(y: 10)
                }
                .frame(width: 40, height: 40)
                // north turns with the school
                .rotationEffect(.radians(Double(heading)))
                .glassEffect(style.isGlass ? .regular.interactive() : .identity, in: .circle)
            }
            .buttonStyle(.plain)
            .transition(.opacity)
            .accessibilityLabel("Turn to north")
        }
    }

    private struct Needle: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: r.midX, y: r.minY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
                p.closeSubpath()
            }
        }
    }
}

/// What the 3D view shows and where its camera is, kept apart from SwiftUI
/// so the scene's frame updates and the gestures can read and move it.
/// Only whether it's turning by itself, and which way it faces, are watched.
@MainActor @Observable
final class SchoolStage {
    /// Turning slowly by itself, until it's touched.
    var spinning = true
    /// Which way the camera faces, -π...π from north, for the compass.
    private(set) var heading: Float = 0

    let camera = PerspectiveCamera()
    @ObservationIgnored private var model: SchoolModel.Built?
    @ObservationIgnored private var subscription: EventSubscription?
    /// The view's own camera maths, to find what's under a finger exactly.
    @ObservationIgnored private var content: RealityViewCameraContent?

    /// The camera's place round the point it looks at: turned from due south
    /// (0 is north up, the building's front facing you), raised from the
    /// ground, and how far away.
    @ObservationIgnored private var turn: Float = 0.71
    @ObservationIgnored private var tilt: Float = 0.54
    @ObservationIgnored private var distance: Float = 46
    @ObservationIgnored private var look = SchoolModel.center

    /// Where a chosen room has the camera going.
    @ObservationIgnored private var lookGoal: SIMD3<Float>?
    @ObservationIgnored private var distanceGoal: Float?
    /// A zoom or turn on its way, from a double tap or the compass.
    @ObservationIgnored private var tween: Tween?
    /// Gliding on after a finger lets go, in ground units a second.
    @ObservationIgnored private var glide = SIMD2<Float>.zero

    /// The view's size, and how far the view spreads across and up for one
    /// unit ahead, to find what's under a finger.
    @ObservationIgnored private var size = CGSize.zero
    @ObservationIgnored private var spread = SIMD2<Float>(0.42, 0.42)

    @ObservationIgnored private var room: SchoolMap.Room?
    @ObservationIgnored private var lifts = [Float](repeating: 0, count: SchoolMap.floors + 1)
    @ObservationIgnored private var clock: Float = 0
    @ObservationIgnored private var pinHeight: Float = 0
    @ObservationIgnored private var fitted = false
    /// Glow's grey school: the room marked by its light alone.
    @ObservationIgnored private var night = false
    /// Under Glow, whether the room's light breathes (not with Reduce Motion).
    @ObservationIgnored private var alive = false
    /// Which of the room's breath colours it has on, so it is swapped only when that changes.
    @ObservationIgnored private var breathStep = -1

    private struct Tween {
        /// How much nearer by the end, as a log, and how far round.
        var zoom: Float = 0, turn: Float = 0
        /// The spot on screen that stays put; the middle when nil.
        var spot: CGPoint?
        var fromTurn: Float
        var time: Float = 0
        /// How much of the zoom is done so far, as a log.
        var zoomed: Float = 0
    }

    /* Puts the school in the view: in colour, or under Glow (`night`) in
       grey, by a dim cool light, with only the room lit, and still until
       it is touched. `alive` (no Reduce Motion) has the camera start far
       off and high, so it comes in to the room once as the school opens,
       and has the room's light breathe. */
    func install(_ geometry: SchoolModel.Geometry, night: WrappedKey? = nil, alive: Bool = false,
                 in content: inout RealityViewCameraContent) {
        let model = SchoolModel.build(geometry, night: night)
        self.model = model
        self.night = night != nil
        self.alive = alive
        content.add(model.root)
        if night != nil {
            spinning = false
            if alive {
                distance = 95
                if distanceGoal == nil { distanceGoal = 46 }
            }
        }

        let sun = DirectionalLight()
        sun.light.intensity = night != nil ? 1100 : 2600
        if night != nil { sun.light.color = .rgb(0xc9d2ff) }
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 90, depthBias: 3)
        sun.look(at: SchoolModel.center, from: SchoolModel.center + [-25, 40, 35], relativeTo: nil)
        content.add(sun)

        camera.camera.near = 0.5
        camera.camera.far = 600
        content.add(camera)
        place()
        apply(room)
        self.content = content
        subscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            let dt = Float(event.deltaTime)
            MainActor.assumeIsolated { self?.update(dt) }
        }
    }

    /// Frames the school for the view's shape: as wide in portrait as in landscape.
    func fit(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        self.size = size
        let aspect = Float(size.height / size.width)
        if !fitted {
            // a tall view has room to look down on the school from higher up
            fitted = true
            if aspect > 1 { tilt = 0.82 }
        }
        // Always given as the field of view up and down: RealityKit draws a
        // sideways one, but its touch rays read the number as up and down,
        // and then the ground slides from under the fingers.
        let up: Float
        if aspect > 1 {
            // 46° across, however tall the view is
            up = tan(Float(23) * .pi / 180) * aspect
        } else {
            up = tan(Float(15) * .pi / 180)
        }
        camera.camera.fieldOfViewOrientation = .vertical
        camera.camera.fieldOfViewInDegrees = 2 * atan(up) * 180 / .pi
        spread = [up / aspect, up]
    }

    /// Shows one room, or the whole school.
    func show(_ room: SchoolMap.Room?) {
        self.room = room
        tween = nil
        glide = .zero
        if let room {
            let top = Float(room.floor + 1) * SchoolModel.floorHeight
            // halfway between the room and the middle of the school, so both are in view
            let spot: SIMD3<Float> = room.area.map { [$0.middle.x, top, $0.middle.y] } ?? [9, top, 2]
            lookGoal = (spot + SchoolModel.center) / 2
            distanceGoal = 40
        } else {
            lookGoal = SchoolModel.center
            distanceGoal = 46
        }
        apply(room)
    }

    // MARK: - Moving it, for the gestures

    /// Stops all that moves by itself: the turning, a glide, a zoom on its
    /// way, the trip to a room. A finger on the school does this.
    func halt() {
        if spinning { spinning = false }
        tween = nil
        lookGoal = nil
        distanceGoal = nil
        glide = .zero
    }

    /// Moves the school so the ground under `a` comes to be under `b`.
    func pan(from a: CGPoint, to b: CGPoint) {
        guard let p = ground(at: a), let q = ground(at: b) else { return }
        move(by: [p.x - q.x, p.z - q.z])
        place()
    }

    /// Comes nearer by `factor` (further off when it's under 1), keeping
    /// the ground under `spot` where it is; round the middle when nil.
    /// Nearer to that ground, not to the point it turns round, so the
    /// ground under two fingers grows just as fast as they spread.
    func zoom(by factor: Float, at spot: CGPoint?) {
        guard factor.isFinite, factor > 0 else { return }
        guard let spot, let before = ground(at: spot) else {
            distance = min(max(distance / factor, 6), 110)
            place()
            return
        }
        // the camera's height above that ground shrinks by the factor
        let height = before.y + (eye.y - before.y) / factor
        distance = min(max((height - look.y) / max(sin(tilt), 0.1), 6), 110)
        place()
        if let after = ground(at: spot) {
            move(by: [before.x - after.x, before.z - after.z])
            place()
        }
    }

    /// Turns the school `angle` clockwise on the screen, round the ground
    /// under `spot`; round the middle when nil.
    func rotate(by angle: Float, at spot: CGPoint?) {
        guard angle.isFinite else { return }
        if let spot, let p = ground(at: spot) {
            let dx = look.x - p.x, dz = look.z - p.z, c = cos(angle), s = sin(angle)
            look.x = p.x + dx * c + dz * s
            look.z = p.z - dx * s + dz * c
        }
        turn += angle
        place()
    }

    /// Tilts the camera: up the screen (negative) lowers it towards the
    /// ground, down raises it until it looks straight down, as Maps' 2D.
    func lean(by amount: Float) {
        tilt = min(max(tilt + amount, 0.15), .pi / 2 - 0.005)
        place()
    }

    /// Lets go of a drag moving `velocity` points a second at `spot`: the
    /// school glides on and slows, as a map does. Zooms and turns stop dead.
    func fling(from spot: CGPoint, velocity: CGPoint) {
        let step: CGFloat = 0.02
        guard let a = ground(at: spot), let b = ground(at: CGPoint(x: spot.x + velocity.x * step, y: spot.y + velocity.y * step)) else { return }
        glide = SIMD2(a.x - b.x, a.z - b.z) / Float(step)
        // never faster than crossing the grounds in about a second
        if simd_length(glide) > 30 { glide = simd_normalize(glide) * 30 }
    }

    /// Zooms by `factor` over a moment, keeping the ground under `spot`
    /// still: a double tap zooms in by 2, a two-finger tap out by 2.
    func zoomSmoothly(by factor: Float, at spot: CGPoint?) {
        halt()
        tween = Tween(zoom: log(factor), spot: spot, fromTurn: turn)
    }

    /// Turns back to north the short way round, as tapping Maps' compass does.
    func faceNorth() {
        halt()
        tween = Tween(turn: -turn.remainder(dividingBy: 2 * .pi), fromTurn: turn)
    }

    /// Where the ground is under a point of the view. Towards the horizon
    /// it's never further than twice the camera's distance, so a finger up
    /// there can't throw the school far away.
    func ground(at point: CGPoint) -> SIMD3<Float>? {
        guard size.width > 0, size.height > 0 else { return nil }
        let eye = self.eye
        var ray: SIMD3<Float>
        if let content, let r = content.ray(through: point, in: .local, to: .scene) {
            ray = simd_normalize(r.direction)
        } else {
            // the same sum by hand, before the view is ready
            let (right, up, forward) = axes
            let x = Float(point.x / size.width) * 2 - 1, y = 1 - Float(point.y / size.height) * 2
            ray = simd_normalize(forward + right * x * spread.x + up * y * spread.y)
        }
        let far = distance * 2
        let t = ray.y < -0.001 ? min(-eye.y / ray.y, far) : far
        return eye + ray * t
    }

    // MARK: - Frame by frame

    private var eye: SIMD3<Float> {
        look + SIMD3(cos(tilt) * sin(turn), sin(tilt), cos(tilt) * cos(turn)) * distance
    }

    /// Which way the camera faces: turned, then tilted down. Worked out
    /// from the angles, so looking straight down doesn't spin it.
    private var facing: simd_quatf {
        simd_quatf(angle: turn, axis: [0, 1, 0]) * simd_quatf(angle: -tilt, axis: [1, 0, 0])
    }

    private var axes: (right: SIMD3<Float>, up: SIMD3<Float>, forward: SIMD3<Float>) {
        let q = facing
        return (q.act([1, 0, 0]), q.act([0, 1, 0]), q.act([0, 0, -1]))
    }

    /// Moves what the camera looks at across the ground, keeping it over
    /// the grounds; a glide stops where it meets the edge.
    private func move(by d: SIMD2<Float>) {
        let x = min(max(look.x + d.x, -4), 28), z = min(max(look.z + d.y, -2), 21)
        if x != look.x + d.x { glide.x = 0 }
        if z != look.z + d.y { glide.y = 0 }
        look.x = x
        look.z = z
    }

    private func apply(_ room: SchoolMap.Room?) {
        guard let model else { return }
        for (f, plan) in model.plans.enumerated() { plan.isEnabled = room?.floor == f }
        guard let room, let area = room.area else { return }
        let top = Float(room.floor + 1) * SchoolModel.floorHeight
        let middle = SIMD3<Float>(area.middle.x, top + 0.05, area.middle.y)
        model.glow.scale = [area.width - 0.1, 0.04, area.depth - 0.1]
        model.glow.position = middle
        pinHeight = top + 0.9
        model.pin.position = [middle.x, pinHeight, middle.z]
        model.lamp?.position = [middle.x, top + 1.3, middle.z]
        // the pool: the room in its flat middle (three fifths each way), the rest spilling a little way round it
        model.halo?.position = [middle.x, top + 0.02, middle.z]
        model.halo?.scale = [area.width / 0.6 + 1, 1, area.depth / 0.6 + 1]
    }

    /* Under Glow the room's light breathes as the page's does, swelling
       and fading every five and a half seconds: the room's glow, the pool
       round it, and the light it throws on the walls. */
    private func breathe() {
        guard let model else { return }
        let breath = alive ? sin(clock * 2 * .pi / 5.5) : 0
        if let lamp = model.lamp, var light = lamp.components[PointLightComponent.self] {
            light.intensity = 1_500_000 * (1 + 0.4 * breath)
            lamp.components.set(light)
        }
        model.halo?.components.set(OpacityComponent(opacity: 0.8 + 0.2 * breath))
        // the room itself, from the key's middle to its pale, and back; swapped only when it moves a step
        let colors = model.breathColors
        if !colors.isEmpty {
            let step = Int((Double(0.5 + 0.5 * breath) * Double(colors.count - 1)).rounded())
            if step != breathStep {
                breathStep = step
                model.glow.model?.materials = [colors[step]]
            }
        }
    }

    private func place() {
        camera.transform = Transform(scale: .one, rotation: facing, translation: eye)
    }

    private func update(_ dt: Float) {
        guard let model, dt > 0 else { return }
        clock += dt
        if spinning { turn += dt * 0.09 }

        if var t = tween {
            t.time += dt
            let k = min(t.time / 0.35, 1), e = 1 - (1 - k) * (1 - k) * (1 - k)
            zoom(by: exp(t.zoom * e - t.zoomed), at: t.spot)
            t.zoomed = t.zoom * e
            rotate(by: t.fromTurn + t.turn * e - turn, at: nil)
            tween = k < 1 ? t : nil
        }
        // a glide slows as a scrolled page does
        if glide != .zero {
            move(by: glide * dt)
            glide *= exp(-dt * 2.6)
            if simd_length(glide) < 0.05 { glide = .zero }
        }

        let ease = 1 - exp(-dt * 6)
        if let goal = lookGoal {
            look += (goal - look) * ease
            if simd_distance(goal, look) < 0.01 { lookGoal = nil }
        }
        if let goal = distanceGoal {
            distance += (goal - distance) * ease
            if abs(goal - distance) < 0.05 { distanceGoal = nil }
        }
        place()
        let facing = turn.remainder(dividingBy: 2 * .pi)
        if abs(facing - heading) > 0.008 { heading = facing }

        // the floors above the room, and the roof, rise and fade
        var settled = true
        let rise = 1 - exp(-dt * 7.5)
        for (f, layer) in model.layers.enumerated() {
            let goal: Float = room.map { f > $0.floor } == true ? SchoolModel.lift : 0
            var l = lifts[f] + (goal - lifts[f]) * rise
            if abs(goal - l) < 0.01 { l = goal } else { settled = false }
            guard l != lifts[f] || layer.position.y != l else { continue }
            lifts[f] = l
            layer.position.y = l
            let opacity = 1 - 0.8 * l / SchoolModel.lift
            if opacity > 0.995 {
                layer.components.remove(OpacityComponent.self)
            } else {
                layer.components.set(OpacityComponent(opacity: opacity))
            }
        }

        let marked = settled && room?.area != nil
        model.glow.isEnabled = marked
        model.pin.isEnabled = marked && !night
        model.lamp?.isEnabled = marked
        model.halo?.isEnabled = marked
        if marked && night {
            breathe()
        }
        if marked && !night {
            let bright = sin(clock * 6.7) > 0
            model.glow.model?.materials = [model.glowColors[bright ? 0 : 1]]
            model.pin.position.y = pinHeight + sin(clock * 5) * 0.15
        }
    }
}
