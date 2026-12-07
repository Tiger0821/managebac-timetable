import Foundation
import SwiftUI
import RealityKit
import Metal
import simd
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/* Kuei Shan, built in code for RealityKit: the L block of six floors with
   its open stair and red corridor fences, the curved roof, the PU with its
   track, three volleyball courts and fourteen hoops, the spiral slide, the
   trees and the fence round the grounds.

   One unit is one cell of SchoolMap's plan (about 3 m): x runs east with i,
   z runs south with j, y is up. Every floor is its own entity, so a floor
   and the roof can be lifted away to show the one under them. Each part is
   one mesh per colour, so the whole school is a few dozen draw calls. */
enum SchoolModel {
    /// A floor's height.
    static let floorHeight: Float = 1.17
    /// How far the floors above a room rise to show it.
    static let lift: Float = 5.5
    /// What the camera looks at when it shows the whole school.
    static let center = SIMD3<Float>(12, 2.5, 8.5)

    struct Built {
        let root: Entity
        /// 1F first, then the roof last.
        let layers: [Entity]
        /// Each floor's room tiles, shown only while one of its rooms is.
        let plans: [Entity]
        let glow: ModelEntity
        let glowColors: [UnlitMaterial]
        let pin: Entity
        /// Under Glow, the room's light, in the key, that falls on the walls and floors round it.
        let lamp: Entity?
        /// Under Glow, the room's light pooled on the roof round it.
        let halo: Entity?
        /// Under Glow, the room's colours from the key's middle to its pale, for its breath.
        let breathColors: [UnlitMaterial]
    }

    /// The school's meshes as plain numbers. They take a moment to work
    /// out, so they're made off the main thread, once.
    struct Geometry: Sendable {
        let grounds: Painter
        let floors: [Painter]
        let plans: [Painter]
        let roof: Painter
    }

    @MainActor private static var made: Geometry?

    @MainActor
    static func geometry() async -> Geometry {
        if let made { return made }
        let g = await Task.detached(priority: .userInitiated) {
            let floors = (0..<SchoolMap.floors).map(storey)
            return Geometry(grounds: grounds(), floors: floors.map { $0.0 }, plans: floors.map { $0.1 }, roof: roof())
        }.value
        made = g
        return g
    }

    /* Built for the look: as it was, in colour, or under Glow (`night`, the
       key) as a model in a dark room, every part one matte grey by how light
       its colour is, with the room lit in the key and its light falling on
       what is round it, and no pin: the light is what marks it. */
    @MainActor
    static func build(_ geometry: Geometry, night: WrappedKey? = nil) -> Built {
        let root = Entity()
        let grey = night != nil
        root.addChild(geometry.grounds.entity(night: grey))

        var layers: [Entity] = []
        var plans: [Entity] = []
        for f in 0..<SchoolMap.floors {
            let e = geometry.floors[f].entity(night: grey)
            let p = geometry.plans[f].entity(night: grey)
            p.isEnabled = false
            e.addChild(p)
            root.addChild(e)
            layers.append(e)
            plans.append(p)
        }
        let roofEntity = geometry.roof.entity(night: grey)
        root.addChild(roofEntity)
        layers.append(roofEntity)

        // in colour, two yellows it flashes between; under Glow, the key, steady
        let glowColors = night.map { key in [UnlitMaterial(color: Color(key.color)), UnlitMaterial(color: Color(key.color))] }
            ?? [UnlitMaterial(color: .rgb(0xffd23f)), UnlitMaterial(color: .rgb(0xffb703))]
        let glow = ModelEntity(mesh: .generateBox(size: 1), materials: [glowColors[0]])
        glow.isEnabled = false
        root.addChild(glow)

        let pin = Entity()
        let red = UnlitMaterial(color: .rgb(0xe63946))
        let cone = ModelEntity(mesh: .generateCone(height: 0.7, radius: 0.28), materials: [red])
        cone.orientation = simd_quatf(angle: .pi, axis: [1, 0, 0])
        cone.position.y = 0.35
        let ball = ModelEntity(mesh: .generateSphere(radius: 0.3), materials: [red])
        ball.position.y = 0.8
        pin.addChild(cone)
        pin.addChild(ball)
        pin.isEnabled = false
        root.addChild(pin)

        var lamp: Entity?
        if let night {
            let light = Entity()
            light.components.set(PointLightComponent(color: Color(night.color), intensity: 1500000, attenuationRadius: 14))
            light.isEnabled = false
            root.addChild(light)
            lamp = light
        }

        let halo = night.flatMap(halo)
        if let halo { root.addChild(halo) }
        // made once here, not each frame: the room picks the one for where its breath is
        let breathColors: [UnlitMaterial] = night.map { key -> [UnlitMaterial] in
            (0..<24).map { i in
                let low = key.ramp[4], high = key.ramp[6]
                return UnlitMaterial(color: color(low + (high - low) * Double(i) / 23))
            }
        } ?? []

        return Built(root: root, layers: layers, plans: plans, glow: glow, glowColors: glowColors, pin: pin, lamp: lamp,
                     halo: halo, breathColors: breathColors)
    }

    /* The room's light pooled on the roof round it under Glow: a flat
       pane lying on the room's top, in the key, brightest at the room and
       fading out over the roof on every side, as light through a roof
       would. It lies flat, so nothing stands up out of the school. A unit
       square, scaled to the room. */
    @MainActor
    private static func halo(_ key: WrappedKey) -> Entity? {
        guard let image = haloImage(), let texture = try? TextureResource(image: image, options: .init(semantic: .raw))
        else { return nil }
        // read to its edges and no further, so no light wraps round to the far side
        let edges = MTLSamplerDescriptor()
        edges.sAddressMode = .clampToEdge
        edges.tAddressMode = .clampToEdge
        edges.minFilter = .linear
        edges.magFilter = .linear
        var material = UnlitMaterial(color: color(key.ramp[5]))
        material.blending = .transparent(opacity: .init(scale: 0.55, texture: .init(texture, sampler: .init(edges))))
        let pane = ModelEntity(mesh: .generatePlane(width: 1, depth: 1), materials: [material])
        pane.isEnabled = false
        return pane
    }

    /// A colour of the key's, for RealityKit.
    static func color(_ rgb: SIMD3<Double>) -> Color {
        #if os(macOS)
        NSColor(srgbRed: rgb.x, green: rgb.y, blue: rgb.z, alpha: 1)
        #else
        UIColor(red: rgb.x, green: rgb.y, blue: rgb.z, alpha: 1)
        #endif
    }

    /* How much light there is across the pool (its opacity): full in the
       middle, where the room is, and falling away smoothly to nothing at
       the edges, each way on its own, so a long room keeps a long pool. */
    private static func haloImage() -> CGImage? {
        let n = 96
        var bytes = [UInt8](repeating: 0, count: n * n * 4)
        func fall(_ i: Int) -> Double {
            let t = abs((Double(i) + 0.5) / Double(n) * 2 - 1)
            // flat over the room's part, then a soft tail out to the edge
            let out = max(0, (t - 0.6) / 0.4)
            return pow(1 - out * out, 3) * exp(-out * 2.2)
        }
        for row in 0..<n {
            for col in 0..<n {
                let v = UInt8((fall(row) * fall(col) * 255).rounded())
                let i = (row * n + col) * 4
                bytes[i] = v; bytes[i + 1] = v; bytes[i + 2] = v; bytes[i + 3] = v
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /* A colour of the school as Glow has it: a grey as light as the colour
       was, within a narrow, dark range, so the roof is still lighter than
       the grass and the shapes still read, and none of it is a colour. */
    static func nightGrey(_ hex: UInt32) -> UInt32 {
        let r = Double((hex >> 16) & 0xff), g = Double((hex >> 8) & 0xff), b = Double(hex & 0xff)
        let light = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
        let v = UInt32((26 + light * 62).rounded())
        return v << 16 | v << 8 | v
    }

    // MARK: - The grounds

    private static func grounds() -> Painter {
        var p = Painter()
        // the plot ends at the back of the building, where the fence runs
        let north: Float = -0.45
        p.draw(0x7bb661) { $0.box(-4, 28, -0.4, 0, north, 20) }
        p.draw(0x9a9a96) { $0.box(-4, -1.7, 0, 0.02, north, 20) }
        p.draw(0xe8e4d8) { b in
            for z in stride(from: Float(0), to: 20, by: 2) { b.box(-2.95, -2.75, 0.02, 0.03, z, z + 1) }
        }
        p.draw(0xd8d2c6) { b in
            b.box(3, 20, 0, 0.02, 3, 3.8)
            b.box(3, 3.8, 0, 0.02, 3.8, 10)
        }
        track(&p)
        courts(&p)
        hoops(&p)
        perimeter(&p)
        trees(&p)
        slide(&p, at: slideSpot)
        return p
    }

    /// The PU: a rounded track of red lanes round a green field.
    private static func track(_ p: inout Painter) {
        let y: Float = 0.015
        let red: UInt32 = 0xc05a3c, white: UInt32 = 0xf4f1ea
        let bands: [(Float, Float, UInt32)] = [
            (5, 4.6, red), (4.6, 4.56, white), (4.56, 4.16, red), (4.16, 4.12, white),
            (4.12, 3.72, red), (3.72, 3.68, white), (3.68, 3.56, red), (3.56, 3.5, white),
        ]
        for (outer, inner, c) in bands {
            p.draw(c) { $0.band(outer: stadium(outer, y: y), inner: stadium(inner, y: y), normal: [0, 1, 0]) }
        }
        p.draw(0x5aa65a) { $0.fan(center: [12.5, y, 9.5], ring: stadium(3.5, y: y), normal: [0, 1, 0]) }
    }

    /// The track's outline r out from its middle line, going round once.
    private static func stadium(_ r: Float, y: Float, steps: Int = 24) -> [SIMD3<Float>] {
        var points: [SIMD3<Float>] = []
        for k in 0...steps {
            let a = -Float.pi / 2 + Float.pi * Float(k) / Float(steps)
            points.append([16.5 + r * cos(a), y, 9.5 + r * sin(a)])
        }
        for k in 0...steps {
            let a = Float.pi / 2 + Float.pi * Float(k) / Float(steps)
            points.append([8.5 + r * cos(a), y, 9.5 + r * sin(a)])
        }
        return points
    }

    private static func courts(_ p: inout Painter) {
        for (a, b) in [(Float(8.07), Float(10.07)), (11.5, 13.5), (14.93, 16.93)] {
            p.draw(0xf4f1ea) { s in
                s.box(a - 0.1, b + 0.1, 0.015, 0.03, 7.1, 11.9)
                s.box(a, b, 0.05, 0.06, 9.45, 9.55)
            }
            p.draw(0x2f78b7) { $0.box(a, b, 0.03, 0.04, 7.2, 11.8) }
            p.draw(0x3a87c6) { s in
                s.box(a, b, 0.04, 0.05, 7.2, 8.7)
                s.box(a, b, 0.04, 0.05, 10.3, 11.8)
            }
            p.draw(0x4a4a4a) { s in
                s.box(a - 0.2, a - 0.14, 0, 0.9, 9.47, 9.53)
                s.box(b + 0.14, b + 0.2, 0, 0.9, 9.47, 9.53)
            }
            p.draw(0xe9e6de) { $0.box(a - 0.14, b + 0.14, 0.55, 0.85, 9.485, 9.515) }
        }
    }

    /// Fourteen hoops round the PU, each facing its middle.
    private static func hoops(_ p: inout Painter) {
        var spots: [SIMD2<Float>] = []
        for x: Float in [9, 11.3, 13.7, 16] {
            spots.append([x, 4.05])
            spots.append([x, 14.95])
        }
        for (cx, degrees) in [(Float(8.5), Float(135)), (8.5, 180), (8.5, 225), (16.5, -45), (16.5, 0), (16.5, 45)] {
            let a = degrees * .pi / 180
            spots.append([cx + 5.45 * cos(a), 9.5 + 5.45 * sin(a)])
        }
        for s in spots {
            let turn = atan2(12.5 - s.x, 9.5 - s.y)
            p.with(Matrix.translation(s.x, 0, s.y) * Matrix.rotationY(turn)) { p in
                p.draw(0x2f6fd0) { b in
                    b.box(-0.04, 0.04, 0, 1.25, -0.04, 0.04)
                    b.box(-0.03, 0.03, 1.18, 1.24, 0, 0.35)
                }
                p.draw(0xffffff) { $0.box(-0.3, 0.3, 1.05, 1.42, 0.35, 0.39) }
                p.draw(0xd23b2f) { $0.box(-0.1, 0.1, 1.12, 1.24, 0.39, 0.4) }
                p.draw(0xf08a24) { $0.torus(center: [0, 1.08, 0.54], radius: 0.13, tube: 0.02, around: 12, sides: 5) }
            }
        }
    }

    /// The fence round the grounds: a concrete footing, thick posts with
    /// caps, two rails and close bars. Its north side runs right along the
    /// back of the building.
    private static func perimeter(_ p: inout Painter) {
        let north: Float = -0.3, south: Float = 19.8, west: Float = -1.4, east: Float = 27.8
        let sides: [(SIMD2<Float>, SIMD2<Float>)] = [
            ([west, north], [east, north]), ([west, north], [west, south]),
            ([east, north], [east, south]), ([west, south], [east, south]),
        ]
        for (a, b) in sides {
            let length = simd_distance(a, b)
            let along = (b - a) / length
            let across = SIMD2<Float>(-along.y, along.x)
            func bar(_ s0: Float, _ s1: Float, _ w: Float, _ y0: Float, _ y1: Float) -> (Float, Float, Float, Float, Float, Float) {
                let c0 = a + along * s0 - across * w, c1 = a + along * s1 + across * w
                return (min(c0.x, c1.x), max(c0.x, c1.x), y0, y1, min(c0.y, c1.y), max(c0.y, c1.y))
            }
            p.draw(0xb9b2a5) { $0.box(bar(-0.09, length + 0.09, 0.09, 0, 0.22)) }
            p.draw(0xcc463c) { s in
                s.box(bar(0, length, 0.035, 0.4, 0.47))
                s.box(bar(0, length, 0.035, 0.79, 0.86))
                let bars = Int((length / 0.22).rounded())
                for k in 0...bars {
                    let t = length * Float(k) / Float(bars)
                    s.box(bar(t - 0.023, t + 0.023, 0.023, 0.22, 0.86))
                }
            }
            p.draw(0x9e2f27) { s in
                let posts = max(1, Int((length / 1.8).rounded()))
                for k in 0...posts {
                    let t = length * Float(k) / Float(posts)
                    s.box(bar(t - 0.07, t + 0.07, 0.07, 0, 0.95))
                    s.box(bar(t - 0.09, t + 0.09, 0.09, 0.95, 0.99))
                }
            }
        }
    }

    /// The slide's middle: against the east end of the long wing, in line
    /// with its corridor, so each floor steps straight into it.
    private static let slideSpot = SIMD2<Float>(20.35, 2.5)

    /// The school's trees, scattered the same way every time. None stand
    /// behind the building: the grounds stop at its back wall.
    private static func trees(_ p: inout Painter) {
        var seed: Int64 = 20261205
        func random() -> Float {
            seed = (seed * 16807) % 2147483647
            return Float(Double(seed) / 2147483647)
        }
        func blocked(_ i: Float, _ j: Float) -> Bool {
            if i < 0.3 || i > 27.1 || j < 0.6 || j > 19.2 { return true }
            if i < 20.2 && j < 4.4 { return true }                       // the long wing and the paving in front
            if i < 4.4 && j < 11.4 { return true }                       // the short wing
            if simd_distance(SIMD2(i, j), slideSpot) < 3 { return true }
            let dx = max(8.5 - i, 0, i - 16.5)
            return (dx * dx + (j - 9.5) * (j - 9.5)).squareRoot() < 6.3  // the PU and its hoops
        }
        var trees: [(Float, Float, Int)] = []
        var tries = 0
        while tries < 4000 && trees.count < 26 {
            tries += 1
            let i = -1 + random() * 29, j = -4 + random() * 24
            if blocked(i, j) { continue }
            if trees.allSatisfy({ simd_distance(SIMD2($0.0, $0.1), SIMD2(i, j)) >= 2.4 }) {
                trees.append((i, j, Int(random() * 3)))
            }
        }
        let leaves: [UInt32] = [0x4f913e, 0x5fa847, 0x3f7f3a]
        let blobs: [(Float, Float, Float, Float)] = [
            (0, 1, 0, 1.05), (-0.75, 0.7, 0.25, 0.75), (0.75, 0.75, -0.2, 0.78), (-0.15, 1.65, 0.1, 0.7), (0.35, 1.35, 0.55, 0.6),
        ]
        for (i, j, v) in trees {
            let s: Float = [1, 0.85, 1.2][v]
            let trunk = 1.5 * s
            p.draw(0x5b412a) { $0.cylinder(base: [i, 0, j], bottom: 0.16 * s, top: 0.1 * s, height: trunk, sides: 6) }
            for (k, blob) in blobs.enumerated() {
                p.draw(leaves[(k + v) % 3]) {
                    $0.blob(center: [i + blob.0 * s, trunk + blob.1 * s, j + blob.2 * s], radius: blob.3 * s)
                }
            }
        }
    }

    /// The spiral slide: a steel chute winding down a pole beside the
    /// building, a turn to a floor, so it passes the end of every corridor
    /// from 6F down to 2F before it runs out onto the paving.
    private static func slide(_ p: inout Painter, at spot: SIMD2<Float>) {
        let coil: Float = 1, tube: Float = 0.15, turns = SchoolMap.floors - 1
        let top = Float(turns) * floorHeight + 0.27
        p.with(Matrix.translation(spot.x, 0, spot.y)) { p in
            p.draw(0xd8c6a0) { $0.cylinder(base: [0, 0.005, 0], bottom: 1.3, top: 1.3, height: 0.03, sides: 24) }
            p.draw(0x8a9096) { b in
                b.cylinder(base: .zero, bottom: 0.11, top: 0.09, height: top + 0.5, sides: 8)
                for k in 0..<3 {
                    // round the side away from the building, clear of the steps in
                    let a = Float(k - 1) * 2 * .pi / 3
                    b.cylinder(base: [(coil + 0.2) * cos(a), 0, (coil + 0.2) * sin(a)], bottom: 0.04, top: 0.04, height: top, sides: 5)
                }
            }
            p.draw(0xd07a45) { $0.cylinder(base: [0, top + 0.5, 0], bottom: 0.3, top: 0.05, height: 0.25, sides: 12) }
            // downhill the chute turns from the building towards the PU, and is
            // back by the building, a floor lower, at every turn
            var path: [SIMD3<Float>] = []
            let steps = turns * 40
            for k in 0...steps {
                let t = Float(k) / Float(steps), a = .pi - t * Float(turns) * 2 * .pi
                path.append([coil * cos(a), top - t * Float(turns) * floorHeight, coil * sin(a)])
            }
            path.append([-coil, 0.14, 0.95])
            p.draw(0xdfe2e5) { $0.tube(path, radius: tube, sides: 8) }
        }
    }

    // MARK: - The building

    private static let wall: UInt32 = 0xebe5d9
    private static let slab: UInt32 = 0xf3efe8

    /// One floor, and the tiles of its rooms for when it is shown alone.
    /// The grand stair climbs from 1F to 5F; 6F's long wing is all rooms.
    private static func storey(_ f: Int) -> (Painter, Painter) {
        var p = Painter()
        let h = floorHeight, y = Float(f) * h
        let top = f == SchoolMap.floors - 1, stairTop = f == SchoolMap.floors - 2

        p.draw(wall) { b in
            if top {
                b.box(0, 19, y, y + h, 0, 2)
            } else {
                b.box(0, 9, y, y + h, 0, 2)
                b.box(11, 19, y, y + h, 0, 2)
                b.box(9, 11, y, y + h, 0, 0.14)        // the stair is open only to the front
            }
            b.box(0, 2, y, y + h, 2, 10)
            for x: Float in [3, 6, 9, 11, 14, 17] { b.box(x - 0.07, x + 0.07, y, y + h, 2.86, 3) }
            b.box(18.86, 19, y, y + h, 2.86, 3)
            for z: Float in [5.5, 8, 9.86] { b.box(2.86, 3, y, y + h, z - 0.07, z + 0.07) }
        }
        p.draw(slab) { b in
            b.box(2, 19, y, y + 0.12, 2, 3)
            b.box(2, 3, y, y + 0.12, 3, 10)
            if f > 0 { b.box(19, 19.2, y, y + 0.12, 2.2, 2.8) }   // the step out to the slide
            if stairTop { b.box(9, 11, y, y + 0.12, 0.14, 2) }     // the grand stair's last landing
            if top {
                b.box(2, 19, y + h - 0.1, y + h, 2, 3)
                b.box(2, 3, y + h - 0.1, y + h, 3, 10)
            }
        }
        p.draw(0x34414f) { b in
            let w0 = y + 0.41, w1 = y + 0.83
            for x in 0..<19 { b.box(Float(x) + 0.19, Float(x) + 0.81, w0, w1, -0.04, 0) }
            for z in 3..<10 { b.box(-0.04, 0, w0, w1, Float(z) + 0.19, Float(z) + 0.81) }
            // the side stair's tall window, from floor to floor
            b.box(-0.04, 0, y + 0.18, y + h - 0.12, 1.25, 1.75)
            for k in 0..<2 {
                b.box(19, 19.04, w0, w1, Float(k) + 0.19, Float(k) + 0.81)
                b.box(Float(k) + 0.19, Float(k) + 0.81, w0, w1, 10, 10.04)
            }
        }
        // two doors to each room, onto the corridor, teal and orange by turns
        let rooms = SchoolMap.spaces(on: f)
        for teal in [true, false] {
            p.draw(teal ? 0x2f9e95 : 0xe07b39) { b in
                let d0 = y + 0.12, d1 = y + 0.78
                for (n, a) in rooms.enumerated() where (n % 2 == 0) == teal {
                    if a.inLongWing {
                        for x in [a.x0 + 0.3, a.x1 - 0.62] { b.box(x, x + 0.32, d0, d1, 2, 2.04) }
                    } else {
                        for z in [a.z0 + 0.3, a.z1 - 0.62] { b.box(2, 2.04, d0, d1, z, z + 0.32) }
                    }
                }
                if teal { b.box(2, 2.04, d0, d1, 2.34, 2.66) }   // the side stair's
            }
        }
        p.draw(0xcc463c) { b in
            var lines: [(Float, Float, Float, Float)] = [
                (3, 3, 19, 3), (3, 3, 3, 10), (2, 10, 3, 10),
                (0, -0.1, 19, -0.1), (-0.1, 0, -0.1, 10), (19.1, 0, 19.1, 2), (0, 10.1, 2, 10.1),
            ]
            // from 2F up, the corridor's end opens onto the slide
            lines += f > 0 ? [(19, 2, 19, 2.2), (19, 2.8, 19, 3)] : [(19, 2, 19, 3)]
            for l in lines { b.railing(from: [l.0, l.1], to: [l.2, l.3], y: y + 0.12, height: 0.42) }
        }
        if !top && !stairTop {
            p.draw(0xe4ddd0) { b in
                let rise = h / 10, run: Float = 1.6 / 5
                for k in 0..<5 {
                    let k = Float(k)
                    b.box(9, 10, y, y + (k + 1) * rise, 2 - (k + 1) * run, 2 - k * run)
                    b.box(10, 11, y + h / 2 + k * rise - 0.1, y + h / 2 + (k + 1) * rise, 0.4 + k * run, 0.4 + (k + 1) * run)
                }
                b.box(9, 11, y + h / 2 - 0.1, y + h / 2, 0.14, 0.4)
            }
        }

        // the plan: every room a tile, the ones the timetable names warmer,
        // and the side stair in grey with its steps
        var plan = Painter()
        let level = y + h
        let named = Set(SchoolMap.rooms.filter { $0.floor == f }.compactMap(\.area))
        for (n, a) in rooms.enumerated() {
            let color: UInt32 = named.contains(a) ? (n % 2 == 0 ? 0xf0e3c4 : 0xe3cfa5) : (n % 2 == 0 ? 0xe6e2da : 0xdcd7ce)
            plan.draw(color) { $0.box(a.x0 + 0.05, a.x1 - 0.05, level, level + 0.02, a.z0 + 0.05, a.z1 - 0.05) }
        }
        let stair = SchoolMap.sideStair
        plan.draw(0xc4beb3) { $0.box(stair.x0 + 0.05, stair.x1 - 0.05, level, level + 0.02, stair.z0 + 0.05, stair.z1 - 0.05) }
        plan.draw(0x9c968b) { b in
            for x0: Float in [0.2, 1.05] {
                for k in 0..<7 {
                    let z = 0.35 + Float(k) * 0.33
                    b.box(x0, x0 + 0.75, level + 0.02, level + 0.035, z, z + 0.1)
                }
            }
        }
        return (p, plan)
    }

    // MARK: - The roof

    /// A smooth half-round hump running down the middle of both wings,
    /// joined round the corner, on a dark slab a little wider than the walls.
    private static func roof() -> Painter {
        var p = Painter()
        let out: Float = 0.28, reach: Float = 1.78, rise: Float = 0.75
        let base = Float(SchoolMap.floors) * floorHeight, y = base + 0.12

        p.draw(0x6d7378) { b in
            b.box(-out, 19 + out, base, y, -out, 3 + out)
            b.box(-out, 3 + out, base, y, 3 + out, 10 + out)
        }

        func smoothMin(_ a: Float, _ b: Float, _ k: Float) -> Float {
            let h = max(k - abs(a - b), 0) / k
            return min(a, b) - h * h * k * 0.25
        }
        func height(_ i: Float, _ j: Float) -> Float {
            let corner = ((i - 1.5) * (i - 1.5) + (j - 1.5) * (j - 1.5)).squareRoot()
            let a = j >= 1.5 ? abs(i - 1.5) : corner, b = i >= 1.5 ? abs(j - 1.5) : corner
            let d = smoothMin(a, b, 0.8)
            guard d < reach else { return 0 }
            // the join bulges a little into the inside corner: bring it down to the edge there
            let e = 3 + out
            let inside = i > e ? e - j : j > e ? e - i : ((e - i) * (e - i) + (e - j) * (e - j)).squareRoot()
            let t = max(0, min(1, inside / 0.6))
            return rise * (1 - (d / reach) * (d / reach)).squareRoot() * t * t * (3 - 2 * t)
        }
        p.draw(0xaab1b6) { b in
            let x0 = -out, x1 = 19 + out, z0 = -out, z1 = 10 + out, nx = 96, nz = 52
            let sx = (x1 - x0) / Float(nx), sz = (z1 - z0) / Float(nz)
            let e: Float = 1e-4
            func inside(_ x: Float, _ z: Float) -> Bool { z <= 3 + out + e || x <= 3 + out + e }
            var index: [Int: UInt32] = [:]
            func vertex(_ ix: Int, _ iz: Int) -> UInt32 {
                let key = iz * (nx + 1) + ix
                if let v = index[key] { return v }
                let x = x0 + Float(ix) * sx, z = z0 + Float(iz) * sz
                let gx = (height(x + 0.02, z) - height(x - 0.02, z)) / 0.04
                let gz = (height(x, z + 0.02) - height(x, z - 0.02)) / 0.04
                let v = b.vertex([x, y + height(x, z), z], normalize(SIMD3(-gx, 1, -gz)))
                index[key] = v
                return v
            }
            for iz in 0..<nz {
                for ix in 0..<nx {
                    let xa = x0 + Float(ix) * sx, za = z0 + Float(iz) * sz
                    guard inside(xa, za), inside(xa + sx, za), inside(xa, za + sz), inside(xa + sx, za + sz) else { continue }
                    let a = vertex(ix, iz), c = vertex(ix + 1, iz), d = vertex(ix + 1, iz + 1), f = vertex(ix, iz + 1)
                    b.triangle(a, f, c, facing: [0, 1, 0])
                    b.triangle(c, f, d, facing: [0, 1, 0])
                }
            }
        }
        p.draw(0x8a9196) { b in
            // the two open ends of the hump
            var east: [SIMD3<Float>] = [], south: [SIMD3<Float>] = []
            for k in 0...16 {
                let t = Float.pi * Float(k) / 16
                east.append([19 + out, y + rise * sin(t), 1.5 + reach * cos(t)])
                south.append([1.5 + reach * cos(t), y + rise * sin(t), 10 + out])
            }
            b.fan(center: [19 + out, y, 1.5], ring: east, normal: [1, 0, 0], closed: false)
            b.fan(center: [1.5, y, 10 + out], ring: south, normal: [0, 0, 1], closed: false)
        }
        return p
    }
}

// MARK: - Making meshes

/// Colours as the plan writes them, 0xRRGGBB.
extension SchoolModel {
    #if os(macOS)
    typealias Color = NSColor
    #else
    typealias Color = UIColor
    #endif
}

extension SchoolModel.Color {
    static func rgb(_ hex: UInt32) -> SchoolModel.Color {
        let r = CGFloat((hex >> 16) & 0xff) / 255, g = CGFloat((hex >> 8) & 0xff) / 255, b = CGFloat(hex & 0xff) / 255
        #if os(macOS)
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        #else
        return UIColor(red: r, green: g, blue: b, alpha: 1)
        #endif
    }
}

typealias Matrix = simd_float4x4

extension simd_float4x4 {
    static func translation(_ x: Float, _ y: Float, _ z: Float) -> Matrix {
        var m = matrix_identity_float4x4
        m.columns.3 = [x, y, z, 1]
        return m
    }

    static func rotationY(_ a: Float) -> Matrix { Matrix(simd_quatf(angle: a, axis: [0, 1, 0])) }
    static func rotationZ(_ a: Float) -> Matrix { Matrix(simd_quatf(angle: a, axis: [0, 0, 1])) }
}

/// Parts of one entity, sorted by colour: each colour becomes one mesh.
struct Painter: Sendable {
    private var parts: [UInt32: MeshBuilder] = [:]
    private var order: [UInt32] = []
    private var transform = matrix_identity_float4x4

    /// Adds to the mesh of one colour, moved by the current transform.
    mutating func draw(_ color: UInt32, _ body: (inout MeshBuilder) -> Void) {
        if parts[color] == nil {
            parts[color] = MeshBuilder()
            order.append(color)
        }
        parts[color]!.transform = transform
        body(&parts[color]!)
    }

    /// Draws with everything moved by m.
    mutating func with(_ m: Matrix, _ body: (inout Painter) -> Void) {
        let old = transform
        transform = old * m
        body(&self)
        transform = old
    }

    /// The entity, its colours as they are, or at `night` each as Glow's grey (`SchoolModel.nightGrey`), matte.
    @MainActor
    func entity(night: Bool = false) -> Entity {
        let e = Entity()
        for color in order {
            guard let mesh = parts[color]?.resource() else { continue }
            var material = SimpleMaterial(color: .rgb(night ? SchoolModel.nightGrey(color) : color),
                                          roughness: night ? 1 : 0.85, isMetallic: false)
            material.faceCulling = .back
            e.addChild(ModelEntity(mesh: mesh, materials: [material]))
        }
        return e
    }
}

/// Triangles with their normals, turned so each faces the way it should.
struct MeshBuilder: Sendable {
    var positions: [SIMD3<Float>] = []
    var normals: [SIMD3<Float>] = []
    var indices: [UInt32] = []
    var transform = matrix_identity_float4x4

    @MainActor
    func resource() -> MeshResource? {
        guard !indices.isEmpty else { return nil }
        var d = MeshDescriptor(name: "school")
        d.positions = MeshBuffers.Positions(positions)
        d.normals = MeshBuffers.Normals(normals)
        d.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [d])
    }

    /// A corner, moved by the transform.
    mutating func vertex(_ p: SIMD3<Float>, _ n: SIMD3<Float>) -> UInt32 {
        let tp = transform * SIMD4(p, 1), tn = transform * SIMD4(n, 0)
        positions.append([tp.x, tp.y, tp.z])
        normals.append(normalize(SIMD3(tn.x, tn.y, tn.z)))
        return UInt32(positions.count - 1)
    }

    /// A triangle wound so its front is the side facing points to (in the
    /// coordinates before the transform), counter-clockwise as RealityKit wants.
    mutating func triangle(_ a: UInt32, _ b: UInt32, _ c: UInt32, facing: SIMD3<Float>) {
        let pa = positions[Int(a)], pb = positions[Int(b)], pc = positions[Int(c)]
        let tf = transform * SIMD4(facing, 0)
        if dot(cross(pb - pa, pc - pa), SIMD3(tf.x, tf.y, tf.z)) >= 0 {
            indices += [a, b, c]
        } else {
            indices += [a, c, b]
        }
    }

    /// A flat convex face.
    mutating func face(_ points: [SIMD3<Float>], normal: SIMD3<Float>) {
        let v = points.map { vertex($0, normal) }
        for k in 1..<(v.count - 1) { triangle(v[0], v[k], v[k + 1], facing: normal) }
    }

    mutating func box(_ x0: Float, _ x1: Float, _ y0: Float, _ y1: Float, _ z0: Float, _ z1: Float) {
        face([[x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]], normal: [0, 1, 0])
        face([[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1]], normal: [0, -1, 0])
        face([[x1, y0, z0], [x1, y1, z0], [x1, y1, z1], [x1, y0, z1]], normal: [1, 0, 0])
        face([[x0, y0, z0], [x0, y1, z0], [x0, y1, z1], [x0, y0, z1]], normal: [-1, 0, 0])
        face([[x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]], normal: [0, 0, 1])
        face([[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0]], normal: [0, 0, -1])
    }

    mutating func box(_ b: (Float, Float, Float, Float, Float, Float)) {
        box(b.0, b.1, b.2, b.3, b.4, b.5)
    }

    /// The red railing along a corridor or a floor's edge: bars every third
    /// of a cell between a rail at the foot and one on top.
    mutating func railing(from a: SIMD2<Float>, to b: SIMD2<Float>, y: Float, height: Float) {
        let length = simd_distance(a, b)
        let n = max(1, Int((length * 3).rounded()))
        for k in 0...n {
            let t = Float(k) / Float(n), p = a + (b - a) * t
            box(p.x - 0.025, p.x + 0.025, y, y + height, p.y - 0.025, p.y + 0.025)
        }
        let alongX = abs(b.x - a.x) > abs(b.y - a.y)
        let mid = (a + b) / 2
        for yy in [y + 0.03, y + height] {
            if alongX {
                box(mid.x - length / 2, mid.x + length / 2, yy - 0.03, yy + 0.03, mid.y - 0.035, mid.y + 0.035)
            } else {
                box(mid.x - 0.035, mid.x + 0.035, yy - 0.03, yy + 0.03, mid.y - length / 2, mid.y + length / 2)
            }
        }
    }

    /// A ring between two outlines that go round the same number of steps.
    mutating func band(outer: [SIMD3<Float>], inner: [SIMD3<Float>], normal: SIMD3<Float>) {
        let o = outer.map { vertex($0, normal) }, i = inner.map { vertex($0, normal) }
        for k in 0..<o.count {
            let n = (k + 1) % o.count
            triangle(o[k], o[n], i[k], facing: normal)
            triangle(o[n], i[n], i[k], facing: normal)
        }
    }

    /// A flat fan from a middle point out to a ring.
    mutating func fan(center: SIMD3<Float>, ring: [SIMD3<Float>], normal: SIMD3<Float>, closed: Bool = true) {
        let c = vertex(center, normal)
        let r = ring.map { vertex($0, normal) }
        for k in 0..<(closed ? r.count : r.count - 1) {
            triangle(c, r[k], r[(k + 1) % r.count], facing: normal)
        }
    }

    /// An upright cylinder or cone from base, smooth round the side.
    mutating func cylinder(base: SIMD3<Float>, bottom: Float, top: Float, height: Float, sides: Int,
                           capped: Bool = true, inward: Bool = false) {
        let slope = (bottom - top) / height
        var low: [UInt32] = [], high: [UInt32] = []
        for k in 0...sides {
            let a = Float(k) / Float(sides) * 2 * .pi
            var n = normalize(SIMD3(cos(a), slope, sin(a)))
            if inward { n = -n }
            low.append(vertex(base + [bottom * cos(a), 0, bottom * sin(a)], n))
            high.append(vertex(base + [top * cos(a), height, top * sin(a)], n))
        }
        for k in 0..<sides {
            let a = (Float(k) + 0.5) / Float(sides) * 2 * .pi
            let out = SIMD3<Float>(cos(a), 0, sin(a)) * (inward ? -1 : 1)
            triangle(low[k], low[k + 1], high[k], facing: out)
            triangle(low[k + 1], high[k + 1], high[k], facing: out)
        }
        guard capped else { return }
        var ringTop: [SIMD3<Float>] = [], ringBottom: [SIMD3<Float>] = []
        for k in 0..<sides {
            let a = Float(k) / Float(sides) * 2 * .pi
            ringTop.append(base + [top * cos(a), height, top * sin(a)])
            ringBottom.append(base + [bottom * cos(a), 0, bottom * sin(a)])
        }
        if top > 0 { fan(center: base + [0, height, 0], ring: ringTop, normal: [0, 1, 0]) }
        fan(center: base, ring: ringBottom, normal: [0, -1, 0])
    }

    /// A ring lying flat, like a hoop's rim.
    mutating func torus(center: SIMD3<Float>, radius: Float, tube: Float, around: Int, sides: Int) {
        var grid: [[UInt32]] = []
        for k in 0...around {
            let a = Float(k) / Float(around) * 2 * .pi
            let dir = SIMD3<Float>(cos(a), 0, sin(a))
            var ring: [UInt32] = []
            for s in 0...sides {
                let b = Float(s) / Float(sides) * 2 * .pi
                let n = dir * cos(b) + SIMD3(0, sin(b), 0)
                ring.append(vertex(center + dir * radius + n * tube, n))
            }
            grid.append(ring)
        }
        for k in 0..<around {
            for s in 0..<sides {
                let a = grid[k][s], b = grid[k + 1][s], c = grid[k + 1][s + 1], d = grid[k][s + 1]
                let out = normals[Int(a)] + normals[Int(c)]
                triangleWorld(a, b, c, facing: out)
                triangleWorld(a, c, d, facing: out)
            }
        }
    }

    /// A round tube along a path, like the slide's chute.
    mutating func tube(_ path: [SIMD3<Float>], radius: Float, sides: Int) {
        var grid: [[UInt32]] = []
        var normal = SIMD3<Float>(0, 1, 0)
        for k in path.indices {
            let ahead = path[min(k + 1, path.count - 1)] - path[max(k - 1, 0)]
            let t = normalize(ahead)
            // carry the frame along so the tube doesn't twist
            normal = normalize(normal - t * dot(normal, t))
            let side = cross(t, normal)
            var ring: [UInt32] = []
            for s in 0...sides {
                let a = Float(s) / Float(sides) * 2 * .pi
                let n = normal * cos(a) + side * sin(a)
                ring.append(vertex(path[k] + n * radius, n))
            }
            grid.append(ring)
        }
        for k in 0..<(path.count - 1) {
            for s in 0..<sides {
                let a = grid[k][s], b = grid[k + 1][s], c = grid[k + 1][s + 1], d = grid[k][s + 1]
                let out = normals[Int(a)] + normals[Int(c)]
                triangleWorld(a, b, c, facing: out)
                triangleWorld(a, c, d, facing: out)
            }
        }
    }

    /// A low-poly round clump of leaves, each facet flat.
    mutating func blob(center: SIMD3<Float>, radius: Float) {
        for f in Self.sphere {
            let p = f.map { center + $0 * radius }
            let n = normalize(f[0] + f[1] + f[2])
            let v = p.map { vertex($0, n) }
            triangle(v[0], v[1], v[2], facing: n)
        }
    }

    /// Like triangle, but facing is already moved by the transform.
    private mutating func triangleWorld(_ a: UInt32, _ b: UInt32, _ c: UInt32, facing: SIMD3<Float>) {
        let pa = positions[Int(a)], pb = positions[Int(b)], pc = positions[Int(c)]
        if dot(cross(pb - pa, pc - pa), facing) >= 0 {
            indices += [a, b, c]
        } else {
            indices += [a, c, b]
        }
    }

    /// An icosahedron split once: 80 faces of a unit sphere.
    private static let sphere: [[SIMD3<Float>]] = {
        let t = Float((1 + 5.0.squareRoot()) / 2)
        let v: [SIMD3<Float>] = [
            [-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t],
            [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1],
        ].map { normalize($0) }
        let faces: [(Int, Int, Int)] = [
            (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
            (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1),
        ]
        var out: [[SIMD3<Float>]] = []
        for (a, b, c) in faces {
            let ab = normalize((v[a] + v[b]) / 2), bc = normalize((v[b] + v[c]) / 2), ca = normalize((v[c] + v[a]) / 2)
            out += [[v[a], ab, ca], [ab, v[b], bc], [ca, bc, v[c]], [ab, bc, ca]]
        }
        return out
    }()
}
