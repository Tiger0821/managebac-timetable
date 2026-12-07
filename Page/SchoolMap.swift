import Foundation

/* Where Kuei Shan's rooms are, for the 3D school.

   The building is an L of six floors: a long wing along the north edge of
   the grounds, a short wing down the west edge, and the PU in the crook in
   front of them. The plan is measured in units of about 3 m: x counts east
   along the long wing (0...19), z counts south (0...10). The long wing's
   rooms take z 0...2 with the corridor in front of them; the short wing's
   take x 0...2.

   Where the wings meet is the side stair, which runs to every floor. The
   grand stair, in the middle of the long wing, runs from 1F to 5F, with two
   classrooms each side of it. 6F has no grand stair: its long wing is the
   MPR (the west half), the DP VA Studio, then the MYP Studio by the slide,
   and its short wing is one big room, the DP Library. 1F's short wing is
   one big room too, the MYP Library.

   Which classroom of a floor each room is, below 6F, is a best guess:
   change a room's place here and the model follows. */
enum SchoolMap {
    /// A rectangle on one floor of the plan.
    struct Area: Hashable, Sendable {
        let x0, x1, z0, z1: Float

        init(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float) {
            (self.x0, self.x1, self.z0, self.z1) = (x0, x1, z0, z1)
        }

        var middle: SIMD2<Float> { [(x0 + x1) / 2, (z0 + z1) / 2] }
        var width: Float { x1 - x0 }
        var depth: Float { z1 - z0 }
        /// In the long wing, with its doors on the corridor to the south;
        /// otherwise in the short wing, with them to the east.
        var inLongWing: Bool { z1 <= 2 }
    }

    struct Room: Hashable, Sendable {
        /// As the timetable writes it, "5F HS3".
        let name: String
        /// 0 is 1F.
        let floor: Int
        /// Where on its floor, when the plan knows.
        let area: Area?

        /// "HS3", the name without its floor; "1F" for a room that goes by its floor alone.
        var shortName: String {
            let words = name.split(separator: " ")
            guard let first = words.first, SchoolMap.floor(in: String(first)) != nil, words.count > 1 else { return name }
            return words.dropFirst().joined(separator: " ")
        }

        var floorName: String { "\(floor + 1)F" }
    }

    static let floors = 6

    /// The side stair, where the wings meet, on every floor.
    static let sideStair = Area(0, 2, 0, 3)
    /// The grand stair, open to the front, from 1F up to 5F.
    static let grandStair = Area(9, 11, 0, 2)
    /// Floors 1F to 5F: four classrooms along the long wing, two each side of
    /// the grand stair, and two rooms down the short wing.
    static let classrooms = [Area(2, 5.5, 0, 2), Area(5.5, 9, 0, 2), Area(11, 15, 0, 2), Area(15, 19, 0, 2)]
    static let wingRooms = [Area(0, 2, 3, 6.5), Area(0, 2, 6.5, 10)]
    /// 6F: the MPR, the DP VA Studio and the MYP Studio along the long wing,
    /// west to east, and the DP Library filling the short wing.
    static let mpr = Area(2, 10.5, 0, 2), vaStudio = Area(10.5, 14.75, 0, 2), mypStudio = Area(14.75, 19, 0, 2)
    static let library = Area(0, 2, 3, 10)

    /// Every room's place on a floor, named or not.
    static func spaces(on floor: Int) -> [Area] {
        floor == floors - 1 ? [mpr, vaStudio, mypStudio, library] : floor == 0 ? classrooms + [library] : classrooms + wingRooms
    }

    static let rooms: [Room] = [
        Room(name: "1F HS9 10B", floor: 0, area: classrooms[2]),
        Room(name: "1F MYP Library", floor: 0, area: library),
        // the Scout Club's, at the west end of the long wing, by the side stair; it goes by its floor alone
        Room(name: "1F", floor: 0, area: classrooms[0]),
        Room(name: "2F HS8 10A", floor: 1, area: classrooms[2]),
        Room(name: "2F DP Chi Lib", floor: 1, area: wingRooms[1]),
        Room(name: "3F HS6 9A", floor: 2, area: classrooms[1]),
        Room(name: "3F HS7 9B", floor: 2, area: classrooms[2]),
        Room(name: "5F HS2", floor: 4, area: classrooms[0]),
        Room(name: "5F HS3", floor: 4, area: classrooms[1]),
        Room(name: "5F HS4", floor: 4, area: classrooms[2]),
        Room(name: "5F HS5", floor: 4, area: classrooms[3]),
        Room(name: "5F CC", floor: 4, area: wingRooms[0]),
        Room(name: "5F Lab", floor: 4, area: wingRooms[1]),
        Room(name: "6F MPR", floor: 5, area: mpr),
        Room(name: "6F DP VA Studio", floor: 5, area: vaStudio),
        Room(name: "6F MYP Studio", floor: 5, area: mypStudio),
        Room(name: "6F DP Library", floor: 5, area: library),
    ]

    /// The room a timetable's room stands for: the plan's own, or only its
    /// floor when the plan doesn't have it. Nil when it names no floor the
    /// plan knows either ("Gym", "Online").
    static func room(named text: String) -> Room? {
        let words = tokens(text)
        guard !words.isEmpty else { return nil }
        // a room the plan knows by exactly this name: "1F" alone is the Scout Club's
        if let exact = rooms.first(where: { tokens($0.name) == words }) { return exact }
        let level = SchoolMap.floor(in: words[0])
        let rest = level == nil ? words : Array(words.dropFirst())

        if !rest.isEmpty {
            // every word given is in the room's name: "5F-Lab", "HS9", "Chi Lib"
            let found = rooms.filter { room in
                let theirs = tokens(room.name).dropFirst()
                return (level == nil || level == room.floor) && rest.allSatisfy { theirs.contains($0) }
            }
            if let best = found.min(by: { tokens($0.name).count < tokens($1.name).count }) {
                return best
            }
        }
        guard let level else { return nil }
        return Room(name: text.trimmingCharacters(in: .whitespaces), floor: level, area: nil)
    }

    /// "5f-lab" → ["5F", "LAB"].
    private static func tokens(_ text: String) -> [String] {
        text.uppercased()
            .replacingOccurrences(of: "-", with: " ")
            .split(whereSeparator: { $0 == " " || $0 == "_" || $0 == "/" })
            .map(String.init)
    }

    /// The floor a word like "5F" names, 0 for 1F.
    static func floor(in word: String) -> Int? {
        let w = word.uppercased()
        guard w.count == 2, w.hasSuffix("F"), let n = Int(w.prefix(1)), (1...floors).contains(n) else { return nil }
        return n - 1
    }
}
