import Foundation
import CoreGraphics

struct RNG {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> UInt64 {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return state
    }
    mutating func int(_ upper: Int) -> Int { upper <= 0 ? 0 : Int(next() % UInt64(upper)) }
    mutating func range(_ lo: Int, _ hi: Int) -> Int { lo + int(max(1, hi - lo + 1)) }
    mutating func double() -> Double { Double(next() % 100000) / 100000.0 }
    mutating func chance(_ p: Double) -> Bool { double() < p }
    mutating func pick<T>(_ array: [T]) -> T? { array.isEmpty ? nil : array[int(array.count)] }
}

struct GridPos: Hashable, Codable {
    var x: Int; var y: Int
    static let zero = GridPos(x: 0, y: 0)
    func moved(_ dx: Int, _ dy: Int) -> GridPos { GridPos(x: x + dx, y: y + dy) }
    var manhattan: Int { abs(x) + abs(y) }
}

enum RoomType: String, Codable { case start, normal, treasure, shop, boss, challenge, devil, arcade }

struct ItemDef {
    let id: String; let name: String; let desc: String; let symbol: String; let price: Int
}

let allItems: [ItemDef] = [
    ItemDef(id: "power", name: "Power Sneakers", desc: "+damage", symbol: "⚡", price: 15),
    ItemDef(id: "rapid", name: "Rapid Rings", desc: "+fire rate", symbol: "◎", price: 15),
    ItemDef(id: "speed", name: "Tailwind Charm", desc: "+move speed", symbol: "≋", price: 10),
    ItemDef(id: "twin", name: "Twin Halo", desc: "+1 projectile", symbol: "∞", price: 30),
    ItemDef(id: "pierce", name: "Crystal Quill", desc: "shots pierce", symbol: "◆", price: 20),
    ItemDef(id: "homing", name: "Seeker Emerald Shard", desc: "shots home", symbol: "✦", price: 25),
    ItemDef(id: "heart", name: "Heart Container", desc: "+1 max heart, heal", symbol: "♥", price: 20),
    ItemDef(id: "magnet", name: "Ring Magnet", desc: "pickups fly to you", symbol: "🧲", price: 12),
    ItemDef(id: "shield", name: "Bubble Shield", desc: "blocks a hit, recharges", symbol: "◯", price: 20),
    ItemDef(id: "big", name: "Giant Ring Core", desc: "bigger, stronger shots", symbol: "⬤", price: 18),
    ItemDef(id: "dash", name: "Phase Boots", desc: "faster dash recharge", symbol: "»", price: 12),
    ItemDef(id: "luck", name: "Lucky Chao Bell", desc: "more drops", symbol: "♪", price: 12),
    ItemDef(id: "bounce", name: "Bounce Pads", desc: "shots bounce off walls", symbol: "↩", price: 22),
    ItemDef(id: "orbit", name: "Orbit Rings", desc: "2 orbiting guards", symbol: "☉", price: 26),
    ItemDef(id: "vamp", name: "Vampire Fang", desc: "kills sometimes heal", symbol: "♠", price: 24),
    ItemDef(id: "glass", name: "Glass Cannon", desc: "+2 dmg, -1 heart", symbol: "◇", price: 28),
    ItemDef(id: "boots", name: "Spike Boots", desc: "dash hurts more, longer", symbol: "»", price: 16),
    ItemDef(id: "echo", name: "Echo Bell", desc: "every 5th shot triple", symbol: "♫", price: 26),
    ItemDef(id: "crit", name: "Crit Lens", desc: "20% crits x2.5", symbol: "◎", price: 24),
    ItemDef(id: "chain", name: "Chain Spark", desc: "hits arc to nearby foe", symbol: "ϟ", price: 26),
    ItemDef(id: "frost", name: "Frost Shard", desc: "shots slow badniks", symbol: "❄", price: 20),
    ItemDef(id: "ember", name: "Ember Core", desc: "shots burn over time", symbol: "♨", price: 22),
    ItemDef(id: "sniper", name: "Sniper Scope", desc: "faster, longer shots", symbol: "⌖", price: 18),
    ItemDef(id: "regen", name: "Regen Ring", desc: "heal on room clears", symbol: "✚", price: 26),
    ItemDef(id: "armor", name: "Armor Plating", desc: "25% to shrug off hits", symbol: "⛨", price: 24),
    ItemDef(id: "greed", name: "Greed Idol", desc: "rings sometimes double", symbol: "♛", price: 20),
    ItemDef(id: "bombbag", name: "Bomb Bag", desc: "+3 bombs, bigger blasts", symbol: "✸", price: 16),
    ItemDef(id: "keyring", name: "Master Keyring", desc: "+2 keys, free treasure", symbol: "⚿", price: 22),
    ItemDef(id: "chao", name: "Chao Buddy", desc: "a chao shoots for you", symbol: "☺", price: 28),
    ItemDef(id: "supercharge", name: "Super Capacitor", desc: "Chaos Blast charges faster", symbol: "✪", price: 24),
]

struct RunSave: Codable {
    var seed: UInt64; var chapter: Int; var floor: Int
    var hp: Int; var maxHp: Int; var rings: Int; var keys: Int; var bombs: Int
    var items: [String]
    var character: String? = nil
    var difficulty: String? = nil
    var special: Double? = nil
    var clearedRooms: [String]? = nil
    var claimedRooms: [String]? = nil
    var unlockedRooms: [String]? = nil
}

struct ProgressSave: Codable {
    var unlockedChapter: Int = 1
    var bestFloor: Int = 0
    var wins: Int = 0
    var runs: Int = 0
    var totalKills: Int? = nil
    var seenItems: [String]? = nil
    var achievements: [String]? = nil
    var character: String? = nil
    var difficulty: String? = nil
    var shakeOn: Bool? = nil
    var damageNumbersOn: Bool? = nil
}

enum SaveStore {
    static func loadProgress() -> ProgressSave {
        guard let data = UserDefaults.standard.data(forKey: "ssr.progress"),
              let value = try? JSONDecoder().decode(ProgressSave.self, from: data) else { return ProgressSave() }
        return value
    }
    static func saveProgress(_ value: ProgressSave) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: "ssr.progress") }
    }
    static func loadRun() -> RunSave? {
        guard let data = UserDefaults.standard.data(forKey: "ssr.run") else { return nil }
        return try? JSONDecoder().decode(RunSave.self, from: data)
    }
    static func saveRun(_ value: RunSave?) {
        if let value, let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: "ssr.run")
        } else { UserDefaults.standard.removeObject(forKey: "ssr.run") }
    }
}

let chapterNames = ["GREEN SHATTER", "CLOCKWORK RUIN", "THE VOID EGG"]
let chapterStory: [[String]] = [
    ["The Chaos shards cracked the sky.",
     "Every room rearranges itself. Every door lies.",
     "Run, little blue blur. Put reality back together."],
    ["Beneath the hills, a machine is dreaming.",
     "Its gears turn the floors into a maze of teeth.",
     "Break the dream before it finishes building itself."],
    ["The final shard beats like a heart inside the Void Egg.",
     "Whatever hatched in the dark is wearing your shadow.",
     "End it. Then run home."],
]
let bossNames = ["CRACKED GOLEM", "GEAR SERPENT", "SHADOW HEDGEHOG"]
let floorBossNames = ["CRACKED GOLEM","PALM SENTINEL","CHECKER COLOSSUS","GEAR SERPENT","BOILER BRUTE","CLOCKWORK WIDOW","VOID EGG","MIRROR MAW","SHADOW HEDGEHOG"]
let characterNames = ["sonic":"SONIC","tails":"TAILS","knuckles":"KNUCKLES","shadow":"SHADOW"]
let characterDesc = ["sonic":"Balanced speed + rings","tails":"Fast, fragile, lucky","knuckles":"Slow tank, brutal dash","shadow":"Crits + fast dash, fragile"]
let achievementDefs: [(String,String)] = [
 ("first_clear","First Steps — clear a room"),("boss1","Boss Breaker — beat a boss"),
 ("rich","Ring Rich — hold 50 rings"),("collector","Collector — 8 items in a run"),
 ("flawless","Flawless Floor — no damage on a floor"),("secret","Secret Finder — open a secret room"),
 ("devil","Deal Maker — take a devil deal"),("jackpot","Jackpot — win the arcade"),
 ("elite","Elite Hunter — kill an elite"),("winner","Reality Restored — win a run"),
 ("hardwin","Hardcore — win on Hard"),("blast","Chaos Blast — unleash the special"),
]

func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
extension CGPoint {
    var length: CGFloat { hypot(x, y) }
    var normalized: CGPoint { length == 0 ? .zero : CGPoint(x: x / length, y: y / length) }
    func distance(to other: CGPoint) -> CGFloat { (self - other).length }
}
