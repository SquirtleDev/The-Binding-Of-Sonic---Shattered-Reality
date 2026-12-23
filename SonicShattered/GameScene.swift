import SpriteKit
import GameController
import UIKit

enum Mode { case title, story, playing, paused, gameOver, victory, help }

final class Enemy {
    var node: SKNode; var kind: String; var hp: Double; var maxHp: Double
    var radius: CGFloat; var speed: CGFloat; var timer: Double = 0; var shootTimer: Double
    var vel: CGPoint = .zero; var flash: Double = 0; var summoned = 0
    init(node: SKNode, kind: String, hp: Double, radius: CGFloat, speed: CGFloat) {
        self.node = node; self.kind = kind; self.hp = hp; self.maxHp = hp
        self.radius = radius; self.speed = speed; self.shootTimer = Double.random(in: 0.8...1.8)
    }
}
final class Projectile {
    var node: SKNode; var vel: CGPoint; var friendly: Bool; var damage: Double; var pierce: Bool; var life: Double = 1.6
    var hitIDs = Set<ObjectIdentifier>()
    var bounces = 0
    init(node: SKNode, vel: CGPoint, friendly: Bool, damage: Double, pierce: Bool) {
        self.node = node; self.vel = vel; self.friendly = friendly; self.damage = damage; self.pierce = pierce
    }
}
final class Pickup {
    var node: SKNode; var kind: String; var itemID: String?; var price: Int
    init(node: SKNode, kind: String, itemID: String? = nil, price: Int = 0) {
        self.node = node; self.kind = kind; self.itemID = itemID; self.price = price
    }
}
final class Obstacle {
    var rect: CGRect; var node: SKNode; var hp: Int
    init(rect: CGRect, node: SKNode, hp: Int) { self.rect = rect; self.node = node; self.hp = hp }
}

final class GameScene: SKScene {
    let W: CGFloat = 1334, H: CGFloat = 750
    let roomRect = CGRect(x: 150, y: 105, width: 1034, height: 555)
    var mode: Mode = .title
    var world = SKNode(); var hud = SKNode(); var overlay = SKNode()
    var player = SKNode()
    var progress = SaveStore.loadProgress()

    var seed: UInt64 = 1; var chapter = 1; var floor = 1
    var hp = 6; var maxHp = 6; var rings = 0; var keys = 1; var bombs = 1
    var items: [String] = []
    var rooms: [GridPos: RoomType] = [:]; var current = GridPos.zero
    var cleared = Set<GridPos>(); var visited = Set<GridPos>(); var unlocked = Set<GridPos>(); var claimed = Set<GridPos>()
    var enemies: [Enemy] = []; var projectiles: [Projectile] = []; var pickups: [Pickup] = []; var obstacles: [Obstacle] = []
    var particles: [(SKNode, CGPoint, Double)] = []
    var portal: SKNode?
    var lastTime: TimeInterval = 0
    var moveVec: CGPoint = .zero; var shootVec: CGPoint = .zero
    var touchMove: CGPoint = .zero; var touchShoot: CGPoint = .zero
    var moveTouch: ObjectIdentifier?; var shootTouch: ObjectIdentifier?
    var moveOrigin: CGPoint = .zero; var shootOrigin: CGPoint = .zero
    var stickL = SKNode(); var stickR = SKNode()
    var shootCooldown: Double = 0; var invuln: Double = 0; var dashCooldown: Double = 0; var dashTime: Double = 0
    var shieldReady = true; var shieldTimer: Double = 0
    var bannerTimer: Double = 0; var messageTimer: Double = 0
    var hudLabel = SKLabelNode(); var statsLabel = SKLabelNode(); var bannerLabel = SKLabelNode(); var messageLabel = SKLabelNode()
    var minimap = SKNode()
    var padAWas = false; var padBWas = false; var padMenuWas = false
    var pendingChapter = 1
    var secretRoom: GridPos?
    var shopGrace: Double = 0
    var shotCount = 0
    var dashHitIDs = Set<ObjectIdentifier>()
    var shake: CGFloat = 0
    var hitstop: Double = 0
    var bossBarBG = SKShapeNode(); var bossBar = SKShapeNode(); var bossNameLabel = SKLabelNode()
    var vignette = SKShapeNode()
    var runKills = 0; var runDamageTaken = 0

    func count(_ id: String) -> Int { items.filter { $0 == id }.count }
    var damage: Double { 1.0 + 0.45 * Double(count("power")) + 0.35 * Double(count("big")) + 2.0 * Double(count("glass")) }
    var fireInterval: Double { max(0.09, 0.28 - 0.045 * Double(count("rapid"))) }
    var moveSpeed: CGFloat { 300 + 35 * CGFloat(count("speed")) }
    var projectileCount: Int { 1 + count("twin") }
    var luck: Double { 0.12 + 0.10 * Double(count("luck")) }

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.03, green: 0.04, blue: 0.10, alpha: 1)
        addChild(world); addChild(hud); addChild(overlay)
        buildPlayer(); buildHUD(); showTitle()
        GameAudio.shared.start()
    }

    // MARK: helpers
    func label(_ text: String, size: CGFloat, color: SKColor = .white, bold: Bool = true) -> SKLabelNode {
        let l = SKLabelNode(fontNamed: bold ? "Menlo-Bold" : "Menlo-Regular")
        l.text = text; l.fontSize = size; l.fontColor = color
        l.verticalAlignmentMode = .center; l.horizontalAlignmentMode = .center
        return l
    }
    func box(_ size: CGSize, _ color: SKColor, radius: CGFloat = 12) -> SKShapeNode {
        let n = SKShapeNode(rectOf: size, cornerRadius: radius)
        n.fillColor = color; n.strokeColor = SKColor.white.withAlphaComponent(0.35); n.lineWidth = 2
        return n
    }
    func circle(_ r: CGFloat, _ color: SKColor) -> SKShapeNode {
        let n = SKShapeNode(circleOfRadius: r); n.fillColor = color; n.strokeColor = .clear; return n
    }
    func button(_ text: String, name: String, at pos: CGPoint, width: CGFloat = 340, color: SKColor = SKColor(red: 0.05, green: 0.25, blue: 0.75, alpha: 0.95)) {
        let b = box(CGSize(width: width, height: 58), color, radius: 16)
        b.position = pos; b.name = "btn:" + name; b.zPosition = 50
        let l = label(text, size: 26); l.name = "btn:" + name; l.zPosition = 51
        b.addChild(l); overlay.addChild(b)
    }
    func palette() -> (floor: SKColor, tile: SKColor, wall: SKColor, accent: SKColor) {
        switch chapter {
        case 2: return (SKColor(red: 0.16, green: 0.12, blue: 0.10, alpha: 1), SKColor(red: 0.22, green: 0.17, blue: 0.13, alpha: 1), SKColor(red: 0.35, green: 0.22, blue: 0.12, alpha: 1), .orange)
        case 3: return (SKColor(red: 0.10, green: 0.05, blue: 0.18, alpha: 1), SKColor(red: 0.15, green: 0.08, blue: 0.25, alpha: 1), SKColor(red: 0.30, green: 0.12, blue: 0.45, alpha: 1), .magenta)
        default: return (SKColor(red: 0.08, green: 0.28, blue: 0.16, alpha: 1), SKColor(red: 0.11, green: 0.35, blue: 0.20, alpha: 1), SKColor(red: 0.45, green: 0.30, blue: 0.16, alpha: 1), .yellow)
        }
    }
    func showMessage(_ text: String) { messageLabel.text = text; messageTimer = 2.4 }
    func showBanner(_ text: String) { bannerLabel.text = text; bannerTimer = 2.6 }

    func buildPlayer() {
        player = SKNode(); player.zPosition = 20
        let sprite = PixelArt.sprite(PixelArt.player(frame: 0), size: CGSize(width: 96, height: 84))
        sprite.name = "sprite"
        player.addChild(sprite)
        player.position = CGPoint(x: W / 2, y: H / 2)
    }

    func buildHUD() {
        hudLabel = label("", size: 28); hudLabel.horizontalAlignmentMode = .left
        hudLabel.position = CGPoint(x: 28, y: H - 38); hudLabel.zPosition = 60; hud.addChild(hudLabel)
        statsLabel = label("", size: 20, color: SKColor.white.withAlphaComponent(0.85))
        statsLabel.horizontalAlignmentMode = .left; statsLabel.position = CGPoint(x: 28, y: H - 74); statsLabel.zPosition = 60; hud.addChild(statsLabel)
        bannerLabel = label("", size: 44, color: .yellow); bannerLabel.position = CGPoint(x: W / 2, y: H - 95); bannerLabel.zPosition = 61; hud.addChild(bannerLabel)
        messageLabel = label("", size: 26, color: .cyan); messageLabel.position = CGPoint(x: W / 2, y: 62); messageLabel.zPosition = 61; hud.addChild(messageLabel)
        minimap.zPosition = 60; hud.addChild(minimap)
        for (text, name, pos) in [("DASH", "dash", CGPoint(x: W - 105, y: 255)), ("💣", "bomb", CGPoint(x: W - 205, y: 255)), ("Ⅱ", "pause", CGPoint(x: 55, y: 650))] {
            let b = circle(name == "pause" ? 30 : 42, SKColor.black.withAlphaComponent(0.45))
            b.strokeColor = SKColor.white.withAlphaComponent(0.6); b.lineWidth = 2
            b.position = pos; b.name = "hud:" + name; b.zPosition = 59
            let l = label(text, size: name == "dash" ? 19 : 28); l.name = "hud:" + name; b.addChild(l); hud.addChild(b)
        }
        stickL = makeStick(); stickR = makeStick(); hud.addChild(stickL); hud.addChild(stickR)
        bossBarBG = box(CGSize(width: 800, height: 26), SKColor(red: 0.25, green: 0, blue: 0, alpha: 0.85), radius: 8)
        bossBarBG.position = CGPoint(x: W / 2, y: 48); bossBarBG.zPosition = 62; bossBarBG.isHidden = true; hud.addChild(bossBarBG)
        bossBar = box(CGSize(width: 792, height: 18), .red, radius: 6)
        bossBar.position = CGPoint(x: W / 2, y: 48); bossBar.zPosition = 63; bossBar.isHidden = true; hud.addChild(bossBar)
        bossNameLabel = label("", size: 24, color: .yellow)
        bossNameLabel.position = CGPoint(x: W / 2, y: 82); bossNameLabel.zPosition = 63; bossNameLabel.isHidden = true; hud.addChild(bossNameLabel)
        vignette = SKShapeNode(rectOf: CGSize(width: W, height: H))
        vignette.position = CGPoint(x: W / 2, y: H / 2); vignette.fillColor = .clear
        vignette.strokeColor = SKColor.black.withAlphaComponent(0.55); vignette.lineWidth = 90
        vignette.zPosition = 55; hud.addChild(vignette)
        hud.isHidden = true
    }
    func makeStick() -> SKNode {
        let n = SKNode(); n.zPosition = 58; n.isHidden = true
        let base = circle(62, SKColor.white.withAlphaComponent(0.12)); base.strokeColor = SKColor.white.withAlphaComponent(0.5); base.lineWidth = 2
        let knob = circle(28, SKColor.white.withAlphaComponent(0.35)); knob.name = "knob"
        n.addChild(base); n.addChild(knob); return n
    }

    // MARK: screens
    func clearOverlay() { overlay.removeAllChildren() }
    func backdrop(_ title: String, subtitle: String) {
        clearOverlay(); world.removeAllChildren(); hud.isHidden = true
        let bg = box(CGSize(width: W, height: H), SKColor(red: 0.02, green: 0.05, blue: 0.16, alpha: 1), radius: 0)
        bg.position = CGPoint(x: W / 2, y: H / 2); bg.strokeColor = .clear; overlay.addChild(bg)
        for i in 0..<40 {
            var r = RNG(seed: UInt64(i * 7919 + 13))
            let star = circle(CGFloat(r.range(1, 4)), SKColor.white.withAlphaComponent(0.7))
            star.position = CGPoint(x: CGFloat(r.range(20, 1310)), y: CGFloat(r.range(20, 730))); overlay.addChild(star)
        }
        let ring = PixelArt.sprite(PixelArt.ring(), size: CGSize(width: 230, height: 205))
        ring.position = CGPoint(x: W / 2, y: 560); overlay.addChild(ring)
        for i in 0..<28 {
            let sq = box(CGSize(width: 48, height: 24), i % 2 == 0 ? SKColor(red: 0.55, green: 0.36, blue: 0.18, alpha: 1) : SKColor(red: 0.92, green: 0.78, blue: 0.52, alpha: 1), radius: 0)
            sq.strokeColor = .clear; sq.position = CGPoint(x: 24 + CGFloat(i) * 48, y: 12); overlay.addChild(sq)
            let sq2 = box(CGSize(width: 48, height: 24), i % 2 == 0 ? SKColor(red: 0.92, green: 0.78, blue: 0.52, alpha: 1) : SKColor(red: 0.55, green: 0.36, blue: 0.18, alpha: 1), radius: 0)
            sq2.strokeColor = .clear; sq2.position = CGPoint(x: 24 + CGFloat(i) * 48, y: 36); overlay.addChild(sq2)
        }
        let t = label(title, size: 64, color: .yellow); t.position = CGPoint(x: W / 2, y: 555); overlay.addChild(t)
        let s = label(subtitle, size: 27, color: .cyan); s.position = CGPoint(x: W / 2, y: 492); overlay.addChild(s)
    }
    func showTitle() {
        mode = .title
        backdrop("SONIC: SHATTERED REALITY", subtitle: "A Binding-of-Isaac-style story roguelike")
        var y: CGFloat = 420
        if SaveStore.loadRun() != nil { button("▶  CONTINUE RUN", name: "continue", at: CGPoint(x: W / 2, y: y)); y -= 72 }
        button("NEW RUN — CHAPTER 1", name: "new1", at: CGPoint(x: W / 2, y: y)); y -= 72
        for ch in 2...3 {
            let unlockedCh = progress.unlockedChapter >= ch
            button(unlockedCh ? "CHAPTER \(ch): \(chapterNames[ch - 1])" : "🔒 CHAPTER \(ch)", name: "new\(ch)", at: CGPoint(x: W / 2, y: y),
                   color: unlockedCh ? SKColor(red: 0.35, green: 0.10, blue: 0.65, alpha: 0.95) : SKColor.darkGray)
            y -= 72
        }
        button("HOW TO PLAY", name: "help", at: CGPoint(x: W / 2, y: y), width: 300); y -= 72
        button(GameAudio.shared.muted ? "🔇 SOUND OFF" : "🔊 SOUND ON", name: "mute", at: CGPoint(x: W / 2, y: y), width: 300)
        let info = label("Wins \(progress.wins)   •   Best floor \(progress.bestFloor)   •   Runs \(progress.runs)   •   Touch + controller supported", size: 22, color: SKColor.white.withAlphaComponent(0.8))
        info.position = CGPoint(x: W / 2, y: 42); overlay.addChild(info)
    }
    func showHelp() {
        mode = .help
        backdrop("HOW TO PLAY", subtitle: "Clear rooms • find treasure & shops • beat the boss • descend")
        let lines = [
            "Left thumb / left stick — move        Right thumb / right stick — shoot rings",
            "DASH button / A — spin dash (invincible)      💣 / B — bomb",
            "Gold rings are shop money. Keys open treasure doors. Hearts heal.",
            "Items stack. Bosses guard the portal to the next floor.",
            "3 chapters × 3 floors. Beat a chapter boss to unlock the next chapter.",
            "Your run auto-saves. Death ends the run — that's the roguelike deal.",
            "Secret rooms hide behind cracked walls — bomb a wall touching 3+ rooms.",
            "Healers mend badniks, bombers explode, turrets snipe. Kill healers first.",
        ]
        for (i, line) in lines.enumerated() {
            let l = label(line, size: 26, bold: false); l.position = CGPoint(x: W / 2, y: 405 - CGFloat(i) * 48); overlay.addChild(l)
        }
        button("BACK", name: "title", at: CGPoint(x: W / 2, y: 85), width: 260)
    }
    func showStory(_ ch: Int) {
        mode = .story; pendingChapter = ch
        backdrop("CHAPTER \(ch)", subtitle: chapterNames[ch - 1])
        for (i, line) in chapterStory[ch - 1].enumerated() {
            let l = label(line, size: 31, bold: false); l.position = CGPoint(x: W / 2, y: 390 - CGFloat(i) * 58); overlay.addChild(l)
        }
        button("START RUN  ▶", name: "startStory", at: CGPoint(x: W / 2, y: 150))
    }
    func showPause() {
        mode = .paused; clearOverlay()
        let dim = box(CGSize(width: W, height: H), SKColor.black.withAlphaComponent(0.65), radius: 0)
        dim.position = CGPoint(x: W / 2, y: H / 2); dim.strokeColor = .clear; overlay.addChild(dim)
        let t = label("PAUSED", size: 56, color: .yellow); t.position = CGPoint(x: W / 2, y: 545); overlay.addChild(t)
        let inv = items.isEmpty ? "No items yet" : items.map { id in allItems.first { $0.id == id }?.symbol ?? "?" }.joined(separator: " ")
        let l = label("Items: \(inv)", size: 28); l.position = CGPoint(x: W / 2, y: 478); overlay.addChild(l)
        button("RESUME", name: "resume", at: CGPoint(x: W / 2, y: 395))
        button("SAVE & TITLE", name: "title", at: CGPoint(x: W / 2, y: 320))
        button("ABANDON RUN", name: "abandon", at: CGPoint(x: W / 2, y: 245), color: SKColor(red: 0.6, green: 0.1, blue: 0.1, alpha: 0.95))
        button(GameAudio.shared.muted ? "🔇 SOUND OFF" : "🔊 SOUND ON", name: "mute", at: CGPoint(x: W / 2, y: 170), width: 300)
    }
    func showEnd(victory: Bool) {
        mode = victory ? .victory : .gameOver
        backdrop(victory ? "REALITY RESTORED!" : "SHATTERED…", subtitle: victory ? "The sky is whole again. You ran it back together." : "The maze keeps your rings. Run it again.")
        let stats = label("Chapter \(chapter) • Floor \(floor) • Rings \(rings) • Items \(items.count) • Kills \(runKills)", size: 30)
        stats.position = CGPoint(x: W / 2, y: 390); overlay.addChild(stats)
        button("NEW RUN", name: "new1", at: CGPoint(x: W / 2, y: 300))
        button("TITLE", name: "title", at: CGPoint(x: W / 2, y: 225), width: 300)
    }

    // MARK: run / floor generation
    func startRun(chapter ch: Int) {
        chapter = ch; floor = (ch - 1) * 3 + 1
        seed = UInt64(Date().timeIntervalSince1970 * 1000) ^ UInt64.random(in: 1...UInt64.max / 2)
        hp = 6; maxHp = 6; rings = 0; keys = 1; bombs = 1; items = []
        progress.runs += 1; SaveStore.saveProgress(progress)
        beginFloor()
    }
    func continueRun() {
        guard let s = SaveStore.loadRun() else { showTitle(); return }
        seed = s.seed; chapter = s.chapter; floor = s.floor; hp = s.hp; maxHp = s.maxHp
        rings = s.rings; keys = s.keys; bombs = s.bombs; items = s.items
        beginFloor()
        func parse(_ list: [String]?) -> Set<GridPos> {
            Set((list ?? []).compactMap { str in
                let parts = str.split(separator: ",").compactMap { Int($0) }
                return parts.count == 2 ? GridPos(x: parts[0], y: parts[1]) : nil
            })
        }
        cleared.formUnion(parse(s.clearedRooms)); claimed.formUnion(parse(s.claimedRooms)); unlocked.formUnion(parse(s.unlockedRooms))
        loadRoom(current)
    }
    func saveRun() {
        SaveStore.saveRun(RunSave(seed: seed, chapter: chapter, floor: floor, hp: hp, maxHp: maxHp, rings: rings, keys: keys, bombs: bombs, items: items,
            clearedRooms: cleared.map { "\($0.x),\($0.y)" }, claimedRooms: claimed.map { "\($0.x),\($0.y)" },
            unlockedRooms: unlocked.map { "\($0.x),\($0.y)" }))
        progress.bestFloor = max(progress.bestFloor, floor); SaveStore.saveProgress(progress)
    }
    func beginFloor() {
        var rng = RNG(seed: seed ^ UInt64(floor * 2654435761))
        rooms = [.zero: .start]
        var frontier = [GridPos.zero]
        let target = 8 + floor
        while rooms.count < target {
            guard let base = rng.pick(frontier) else { break }
            let dir = [(1, 0), (-1, 0), (0, 1), (0, -1)][rng.int(4)]
            let next = base.moved(dir.0, dir.1)
            if rooms[next] == nil {
                let neighbors = [(1, 0), (-1, 0), (0, 1), (0, -1)].filter { rooms[next.moved($0.0, $0.1)] != nil }.count
                if neighbors <= 1 || rng.chance(0.25) { rooms[next] = .normal; frontier.append(next) }
            }
            if rng.chance(0.2) { frontier.removeAll { $0 == base } }
            if frontier.isEmpty { frontier = Array(rooms.keys) }
        }
        let sorted = rooms.keys.filter { $0 != .zero }.sorted { $0.manhattan > $1.manhattan }
        if let boss = sorted.first { rooms[boss] = .boss }
        let rest = Array(sorted.dropFirst())
        func neighborCount(_ p: GridPos) -> Int {
            [(1, 0), (-1, 0), (0, 1), (0, -1)].filter { rooms[p.moved($0.0, $0.1)] != nil }.count
        }
        let deadEnds = rest.filter { neighborCount($0) == 1 }.shuffled()
        let pool = deadEnds.count >= 2 ? deadEnds : rest.shuffled()
        if let treasure = pool.first { rooms[treasure] = .treasure }
        if let shop = pool.first(where: { $0 != pool.first }) ?? rest.dropFirst().first { rooms[shop] = .shop }
        // Secret room: empty cell touching 3+ rooms, opened by bombing its wall.
        secretRoom = nil
        var cellCounts: [GridPos: Int] = [:]
        for pos in rooms.keys {
            for dir in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let cell = pos.moved(dir.0, dir.1)
                if rooms[cell] == nil { cellCounts[cell, default: 0] += 1 }
            }
        }
        secretRoom = cellCounts.first { $0.value >= 3 }?.key
        current = .zero; cleared = [.zero]; visited = [.zero]; unlocked = []; claimed = []
        mode = .playing; clearOverlay(); hud.isHidden = false
        player.position = CGPoint(x: W / 2, y: H / 2)
        loadRoom(.zero)
        showBanner("CHAPTER \(chapter) — FLOOR \(floor)")
        GameAudio.shared.startMusic(chapter: chapter)
        saveRun()
    }
    func roomSeed(_ pos: GridPos) -> UInt64 {
        seed ^ UInt64(bitPattern: Int64(pos.x * 73856093 ^ pos.y * 19349663 ^ floor * 83492791))
    }
    func doorsOpen() -> Bool { enemies.isEmpty }

    func loadRoom(_ pos: GridPos) {
        current = pos; visited.insert(pos); shopGrace = 0.7
        world.removeAllChildren(); enemies = []; projectiles = []; pickups = []; obstacles = []; particles = []; portal = nil
        let pal = palette()
        let floorNode = box(roomRect.size, pal.floor, radius: 0)
        floorNode.position = CGPoint(x: roomRect.midX, y: roomRect.midY); floorNode.strokeColor = .clear; world.addChild(floorNode)
        let tile: CGFloat = 86
        var tx = roomRect.minX
        var col = 0
        while tx < roomRect.maxX {
            var ty = roomRect.minY; var row = 0
            while ty < roomRect.maxY {
                if (col + row) % 2 == 0 {
                    let t = box(CGSize(width: tile, height: tile), pal.tile, radius: 0)
                    t.position = CGPoint(x: tx + tile / 2, y: ty + tile / 2); t.strokeColor = .clear; t.alpha = 0.55; world.addChild(t)
                }
                ty += tile; row += 1
            }
            tx += tile; col += 1
        }
        var speckle = RNG(seed: roomSeed(pos) ^ 0xABCDEF)
        for _ in 0..<90 {
            let side = CGFloat(speckle.range(5, 11))
            let dot = box(CGSize(width: side, height: side), pal.accent.withAlphaComponent(0.30), radius: 0)
            dot.strokeColor = .clear
            dot.position = CGPoint(x: CGFloat(speckle.range(Int(roomRect.minX) + 16, Int(roomRect.maxX) - 16)),
                                   y: CGFloat(speckle.range(Int(roomRect.minY) + 16, Int(roomRect.maxY) - 16)))
            world.addChild(dot)
        }
        // Genesis set dressing: checkered pillars + palms (chapter 1),
        // pillars only in the ruin, crystal pillars in the void.
        for corner in [CGPoint(x: roomRect.minX + 52, y: roomRect.maxY - 58), CGPoint(x: roomRect.maxX - 52, y: roomRect.maxY - 58),
                       CGPoint(x: roomRect.minX + 52, y: roomRect.minY + 58), CGPoint(x: roomRect.maxX - 52, y: roomRect.minY + 58)] {
            let pillar = PixelArt.sprite(PixelArt.pillar(), size: CGSize(width: 72, height: 96))
            pillar.position = corner; pillar.alpha = 0.9
            if chapter == 3 { pillar.color = .magenta; pillar.colorBlendFactor = 0.45 }
            world.addChild(pillar)
        }
        if chapter == 1 {
            for x: CGFloat in [roomRect.minX + 130, roomRect.maxX - 130] {
                let palm = PixelArt.sprite(PixelArt.palm(), size: CGSize(width: 110, height: 96))
                palm.position = CGPoint(x: x, y: roomRect.maxY - 62); palm.alpha = 0.95
                world.addChild(palm)
            }
        }
        drawWallsAndDoors(pal.wall)
        var rng = RNG(seed: roomSeed(pos))
        let type = rooms[pos] ?? .normal
        if type == .normal || type == .boss {
            let obstacleCount = type == .boss ? 2 : rng.range(2, 5)
            for _ in 0..<obstacleCount {
                let p = CGPoint(x: CGFloat(rng.range(Int(roomRect.minX) + 130, Int(roomRect.maxX) - 130)),
                                y: CGFloat(rng.range(Int(roomRect.minY) + 100, Int(roomRect.maxY) - 100)))
                if p.distance(to: player.position) < 170 { continue }
                // keep door corridors + entry points clear, never overlap crates
                if abs(p.y - roomRect.midY) < 95 && (p.x < roomRect.minX + 340 || p.x > roomRect.maxX - 340) { continue }
                if abs(p.x - roomRect.midX) < 95 && (p.y < roomRect.minY + 260 || p.y > roomRect.maxY - 260) { continue }
                if obstacles.contains(where: { hypot($0.rect.midX - p.x, $0.rect.midY - p.y) < 125 }) { continue }
                addObstacle(at: p, destructible: rng.chance(0.5), pal: pal)
            }
        }
        if !cleared.contains(pos) {
            switch type {
            case .normal:
                let count = min(3 + floor + rng.int(3), 9)
                for _ in 0..<count { spawnEnemy(kind: pickEnemyKind(&rng), rng: &rng) }
            case .boss:
                spawnBoss()
            case .treasure:
                if !claimed.contains(pos) {
                    let item = allItems[rng.int(allItems.count)]
                    addPickup(kind: "item", itemID: item.id, at: CGPoint(x: W / 2, y: H / 2 + 40))
                    let l = label("TREASURE", size: 30, color: .yellow); l.position = CGPoint(x: W / 2, y: H / 2 + 130); world.addChild(l)
                }
            case .shop:
                if !claimed.contains(pos) {
                    let l = label("🛒  RING SHOP  —  walk over to buy", size: 30, color: .yellow)
                    l.position = CGPoint(x: W / 2, y: H / 2 + 150); world.addChild(l)
                    var pool = allItems.shuffled()
                    for i in 0..<3 {
                        let item = pool.removeFirst()
                        addPickup(kind: "shopItem", itemID: item.id, price: item.price, at: CGPoint(x: W / 2 - 220 + CGFloat(i) * 220, y: H / 2 + 20))
                    }
                    addPickup(kind: "shopHeart", price: 5, at: CGPoint(x: W / 2 - 220, y: H / 2 - 130))
                    addPickup(kind: "shopKey", price: 5, at: CGPoint(x: W / 2, y: H / 2 - 130))
                    addPickup(kind: "shopBomb", price: 5, at: CGPoint(x: W / 2 + 220, y: H / 2 - 130))
                }
            case .start:
                let l = label("Clear rooms → beat the boss → take the portal", size: 28, color: .white)
                l.position = CGPoint(x: W / 2, y: H / 2 + 150); world.addChild(l)
            }
        }
        if type == .boss && cleared.contains(pos) { spawnPortal() }
        if player.parent == nil { world.addChild(player) } else { player.removeFromParent(); world.addChild(player) }
        updateHUD()
    }
    func drawWallsAndDoors(_ wall: SKColor) {
        let t: CGFloat = 34
        let segments: [(CGSize, CGPoint)] = [
            (CGSize(width: roomRect.width + t * 2, height: t), CGPoint(x: roomRect.midX, y: roomRect.maxY + t / 2)),
            (CGSize(width: roomRect.width + t * 2, height: t), CGPoint(x: roomRect.midX, y: roomRect.minY - t / 2)),
            (CGSize(width: t, height: roomRect.height), CGPoint(x: roomRect.minX - t / 2, y: roomRect.midY)),
            (CGSize(width: t, height: roomRect.height), CGPoint(x: roomRect.maxX + t / 2, y: roomRect.midY)),
        ]
        for (size, pos) in segments {
            let w = box(size, wall, radius: 6); w.position = pos; world.addChild(w)
        }
        let dirs: [(Int, Int, CGPoint)] = [
            (1, 0, CGPoint(x: roomRect.maxX + 17, y: roomRect.midY)),
            (-1, 0, CGPoint(x: roomRect.minX - 17, y: roomRect.midY)),
            (0, 1, CGPoint(x: roomRect.midX, y: roomRect.maxY + 17)),
            (0, -1, CGPoint(x: roomRect.midX, y: roomRect.minY - 17)),
        ]
        for (dx, dy, pos) in dirs {
            let target = current.moved(dx, dy)
            guard let type = rooms[target] else { continue }
            let horizontal = dx != 0
            let doorSize = horizontal ? CGSize(width: 40, height: 110) : CGSize(width: 110, height: 40)
            let lockedTreasure = type == .treasure && !unlocked.contains(target)
            let color: SKColor = lockedTreasure ? .yellow : (type == .boss ? .red : (type == .shop ? .cyan : SKColor(red: 0.25, green: 0.16, blue: 0.08, alpha: 1)))
            let door = box(doorSize, color, radius: 8); door.position = pos; door.name = "door"; world.addChild(door)
            let icon = type == .treasure ? "🔑" : (type == .boss ? "💀" : (type == .shop ? "🛒" : ""))
            if !icon.isEmpty { let l = label(icon, size: 30); l.position = pos; world.addChild(l) }
        }
    }
    func addObstacle(at p: CGPoint, destructible: Bool, pal: (floor: SKColor, tile: SKColor, wall: SKColor, accent: SKColor)) {
        let size = CGSize(width: 74, height: 74)
        let n = PixelArt.sprite(PixelArt.crate(destructible: destructible), size: size)
        n.position = p; world.addChild(n)
        obstacles.append(Obstacle(rect: CGRect(x: p.x - 37, y: p.y - 37, width: 74, height: 74), node: n, hp: destructible ? 3 : 9999))
    }
    func pickEnemyKind(_ rng: inout RNG) -> String {
        let roll = rng.double()
        if floor >= 4 && roll < 0.12 { return "tank" }
        if floor >= 3 && roll < 0.20 { return "turret" }
        if floor >= 2 && roll < 0.28 { return "weaver" }
        if floor >= 5 && roll < 0.34 { return "bomber" }
        if floor >= 6 && roll < 0.39 { return "healer" }
        if roll < 0.58 { return "chaser" }
        if roll < 0.74 { return "shooter" }
        if roll < 0.87 { return "dasher" }
        if roll < 0.95 { return "splitter" }
        return "orbiter"
    }
    func spawnPos(_ rng: inout RNG) -> CGPoint {
        for _ in 0..<20 {
            let p = CGPoint(x: CGFloat(rng.range(Int(roomRect.minX) + 90, Int(roomRect.maxX) - 90)),
                            y: CGFloat(rng.range(Int(roomRect.minY) + 80, Int(roomRect.maxY) - 80)))
            if p.distance(to: player.position) > 240 &&
               !obstacles.contains(where: { $0.rect.insetBy(dx: -40, dy: -40).contains(p) }) { return p }
        }
        return CGPoint(x: roomRect.minX + 120, y: roomRect.maxY - 120)
    }
    func makeEnemyNode(kind: String, radius: CGFloat) -> SKNode {
        let n = SKNode(); n.zPosition = 15
        let tex = kind == "boss" ? PixelArt.boss(frame: 0) : PixelArt.enemy(kind: kind, frame: 0)
        let sprite = PixelArt.sprite(tex, size: CGSize(width: radius * 2.5, height: radius * 2.5))
        sprite.name = "sprite"
        n.addChild(sprite)
        // pixel HP bar
        let barBG = box(CGSize(width: radius * 1.8, height: 8), SKColor.black.withAlphaComponent(0.65), radius: 2)
        barBG.position = CGPoint(x: 0, y: radius + 16); barBG.strokeColor = .clear; n.addChild(barBG)
        let bar = box(CGSize(width: radius * 1.8, height: 8), .green, radius: 2)
        bar.name = "hpbar"; bar.position = CGPoint(x: 0, y: radius + 16); bar.strokeColor = .clear; n.addChild(bar)
        return n
    }
    func spawnEnemy(kind: String, rng: inout RNG, at pos: CGPoint? = nil) {
        let scale = 1.0 + 0.16 * Double(floor - 1)
        let stats: [String: (hp: Double, r: CGFloat, speed: CGFloat)] = [
            "chaser": (3, 28, 118), "shooter": (3, 27, 82), "dasher": (2.5, 26, 95),
            "tank": (12, 44, 55), "splitter": (4, 32, 90), "orbiter": (3, 27, 105), "mini": (1.5, 19, 140),
            "turret": (5, 30, 0), "weaver": (3, 26, 150), "bomber": (2, 26, 130), "healer": (4, 27, 95),
        ]
        let s = stats[kind] ?? (3, 28, 100)
        let node = makeEnemyNode(kind: kind, radius: s.r)
        node.position = pos ?? spawnPos(&rng)
        world.addChild(node)
        enemies.append(Enemy(node: node, kind: kind, hp: s.hp * scale, radius: s.r, speed: s.speed + CGFloat(floor * 4)))
    }
    func spawnBoss() {
        let hpValue = (38.0 + 22.0 * Double(chapter - 1)) * (1.0 + 0.10 * Double((floor - 1) % 3))
        let node = makeEnemyNode(kind: "boss", radius: 72)
        node.position = CGPoint(x: W / 2, y: H / 2 + 130)
        world.addChild(node)
        enemies.append(Enemy(node: node, kind: "boss", hp: hpValue, radius: 72, speed: 72))
        showBanner("💀 \(bossNames[chapter - 1])")
        GameAudio.shared.boss(); shake = 14
        if let sprite = node.childNode(withName: "sprite") as? SKSpriteNode, chapter > 1 {
            sprite.color = chapter == 2 ? .orange : .magenta
            sprite.colorBlendFactor = 0.35
        }
    }
    func spawnPortal() {
        let ring = PixelArt.sprite(PixelArt.ring(), size: CGSize(width: 150, height: 135))
        ring.color = .cyan; ring.colorBlendFactor = 0.55
        ring.position = CGPoint(x: W / 2, y: H / 2); ring.zPosition = 12; ring.name = "portal"
        ring.run(SKAction.repeatForever(SKAction.rotate(byAngle: .pi * 2, duration: 2.5)))
        world.addChild(ring); portal = ring
        let l = label("▼ NEXT FLOOR ▼", size: 26, color: .cyan); l.position = CGPoint(x: W / 2, y: H / 2 + 82); world.addChild(l)
    }
    func addPickup(kind: String, itemID: String? = nil, price: Int = 0, at pos: CGPoint) {
        let n = SKNode(); n.position = pos; n.zPosition = 14
        switch kind {
        case "ring":
            n.addChild(PixelArt.sprite(PixelArt.ring(), size: CGSize(width: 40, height: 36)))
        case "heart", "shopHeart":
            n.addChild(PixelArt.sprite(PixelArt.heart(), size: CGSize(width: 48, height: 36)))
        case "key", "shopKey":
            n.addChild(PixelArt.sprite(PixelArt.key(), size: CGSize(width: 36, height: 44)))
        case "bomb", "shopBomb":
            n.addChild(PixelArt.sprite(PixelArt.bomb(), size: CGSize(width: 42, height: 42)))
        default:
            let def = allItems.first { $0.id == itemID }
            let monitor = PixelArt.sprite(PixelArt.monitor(), size: CGSize(width: 92, height: 72)); monitor.position = CGPoint(x: 0, y: -6); n.addChild(monitor)
            let icon = PixelArt.sprite(PixelArt.itemIcon(itemID ?? "power"), size: CGSize(width: 46, height: 46)); icon.position = CGPoint(x: 0, y: 2)
            icon.run(SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.15, duration: 0.45), SKAction.scale(to: 1.0, duration: 0.45)])))
            n.addChild(icon)
            let name = label(def?.name ?? "", size: 21); name.position = CGPoint(x: 0, y: -68); n.addChild(name)
            let desc = label(def?.desc ?? "", size: 18, color: .cyan); desc.position = CGPoint(x: 0, y: -92); n.addChild(desc)
        }
        if price > 0 {
            let p = label("◎ \(price)", size: 24, color: .yellow); p.position = CGPoint(x: 0, y: kind.hasPrefix("shop") && itemID == nil ? -42 : -118); n.addChild(p)
        }
        n.run(SKAction.repeatForever(SKAction.sequence([SKAction.moveBy(x: 0, y: 7, duration: 0.6), SKAction.moveBy(x: 0, y: -7, duration: 0.6)])))
        world.addChild(n)
        pickups.append(Pickup(node: n, kind: kind, itemID: itemID, price: price))
    }

    // MARK: update
    override func update(_ currentTime: TimeInterval) {
        var dt = lastTime == 0 ? 0.016 : min(0.05, currentTime - lastTime)
        lastTime = currentTime
        if hitstop > 0 { hitstop -= dt; dt *= 0.12 }
        if shake > 0.3 {
            world.position = CGPoint(x: CGFloat.random(in: -shake...shake), y: CGFloat.random(in: -shake...shake))
            shake *= 0.86
        } else { world.position = .zero; shake = 0 }
        shopGrace -= dt
        vignette.strokeColor = hp <= 2 && mode == .playing
            ? SKColor.red.withAlphaComponent(0.35 + 0.25 * sin(CGFloat(currentTime * 6)))
            : SKColor.black.withAlphaComponent(0.55)
        pollController()
        guard mode == .playing else { return }
        if bannerTimer > 0 { bannerTimer -= dt; if bannerTimer <= 0 { bannerLabel.text = "" } }
        if messageTimer > 0 { messageTimer -= dt; if messageTimer <= 0 { messageLabel.text = "" } }
        shootCooldown -= dt; invuln -= dt; dashCooldown -= dt
        if shieldTimer > 0 { shieldTimer -= dt; if shieldTimer <= 0 { shieldReady = true } }
        player.alpha = invuln > 0 ? (Int(currentTime * 14) % 2 == 0 ? 0.35 : 1) : 1
        if let sprite = player.childNode(withName: "sprite") as? SKSpriteNode {
            let moving = touchMove.length > 0.12
            let frame = moving ? (Int(currentTime * 10) % 2) : (Int(currentTime * 2) % 2)
            sprite.texture = dashTime > 0 ? PixelArt.spin(frame: Int(currentTime * 18) % 2) : PixelArt.player(frame: frame)
            sprite.position.y = moving ? (frame == 0 ? 2 : -2) : 0
            if touchMove.x < -0.12 { sprite.xScale = -1 } else if touchMove.x > 0.12 { sprite.xScale = 1 }
        }

        var move = touchMove
        if let pad = GCController.controllers().first?.extendedGamepad {
            let lx = CGFloat(pad.leftThumbstick.xAxis.value), ly = CGFloat(pad.leftThumbstick.yAxis.value)
            if hypot(lx, ly) > 0.22 { move = CGPoint(x: lx, y: ly) }
            let rx = CGFloat(pad.rightThumbstick.xAxis.value), ry = CGFloat(pad.rightThumbstick.yAxis.value)
            touchShoot = hypot(rx, ry) > 0.25 ? CGPoint(x: rx, y: ry) : (shootTouch == nil ? .zero : touchShoot)
        }
        moveVec = move
        let speed = dashTime > 0 ? moveSpeed * 2.7 : moveSpeed
        if dashTime > 0 { dashTime -= dt }
        if move.length > 0.12 {
            let dir = move.normalized
            tryMovePlayer(by: dir * (speed * CGFloat(dt) * min(1, move.length)))
            if dashTime > 0 { spawnParticles(at: player.position, color: .cyan, count: 2) }
        }
        if touchShoot.length > 0.25 && shootCooldown <= 0 {
            shoot(direction: touchShoot.normalized)
            shootCooldown = fireInterval
        }
        if count("orbit") > 0 {
            for e in enemies {
                for i in 0..<2 {
                    let a = CGFloat(currentTime * 3.2) + CGFloat(i) * .pi
                    let o = CGPoint(x: player.position.x + cos(a) * 95, y: player.position.y + sin(a) * 95)
                    if o.distance(to: e.node.position) < e.radius + 20 && e.timer > 0.5 {
                        damageEnemy(e, amount: 1.2, knock: (e.node.position - player.position).normalized)
                    }
                }
            }
        }
        updateEnemies(dt)
        updateProjectiles(dt)
        updatePickups(dt)
        updateParticles(dt)
        checkDoors()
        if let portal, player.position.distance(to: portal.position) < 62 { nextFloor() }
        updateHUD()
    }
    func tryMovePlayer(by delta: CGPoint) {
        var p = player.position + delta
        let r: CGFloat = 24
        let doorGapX = abs(p.x - roomRect.midX) < 48
        let doorGapY = abs(p.y - roomRect.midY) < 48
        let open = doorsOpen()
        p.x = max(roomRect.minX + r, min(roomRect.maxX - r, p.x))
        p.y = max(roomRect.minY + r, min(roomRect.maxY - r, p.y))
        if open && doorGapY {
            if delta.x > 0 && rooms[current.moved(1, 0)] != nil && player.position.x > roomRect.maxX - r - 4 { p.x = player.position.x + delta.x }
            if delta.x < 0 && rooms[current.moved(-1, 0)] != nil && player.position.x < roomRect.minX + r + 4 { p.x = player.position.x + delta.x }
        }
        if open && doorGapX {
            if delta.y > 0 && rooms[current.moved(0, 1)] != nil && player.position.y > roomRect.maxY - r - 4 { p.y = player.position.y + delta.y }
            if delta.y < 0 && rooms[current.moved(0, -1)] != nil && player.position.y < roomRect.minY + r + 4 { p.y = player.position.y + delta.y }
        }
        for o in obstacles {
            let expanded = o.rect.insetBy(dx: -r + 6, dy: -r + 6)
            if expanded.contains(p) {
                let left = abs(p.x - expanded.minX), right = abs(p.x - expanded.maxX)
                let bottom = abs(p.y - expanded.minY), top = abs(p.y - expanded.maxY)
                let m = min(left, right, bottom, top)
                if m == left { p.x = expanded.minX } else if m == right { p.x = expanded.maxX }
                else if m == bottom { p.y = expanded.minY } else { p.y = expanded.maxY }
            }
        }
        player.position = p
    }
    func checkDoors() {
        guard doorsOpen() else { return }
        var target: GridPos?; var entry = player.position
        if player.position.x > roomRect.maxX + 8 { target = current.moved(1, 0); entry = CGPoint(x: roomRect.minX + 55, y: roomRect.midY) }
        else if player.position.x < roomRect.minX - 8 { target = current.moved(-1, 0); entry = CGPoint(x: roomRect.maxX - 55, y: roomRect.midY) }
        else if player.position.y > roomRect.maxY + 8 { target = current.moved(0, 1); entry = CGPoint(x: roomRect.midX, y: roomRect.minY + 55) }
        else if player.position.y < roomRect.minY - 8 { target = current.moved(0, -1); entry = CGPoint(x: roomRect.midX, y: roomRect.maxY - 55) }
        guard let target, rooms[target] != nil else { return }
        if rooms[target] == .treasure && !unlocked.contains(target) {
            if keys > 0 { keys -= 1; unlocked.insert(target); showMessage("🔑 Treasure door unlocked!") }
            else {
                showMessage("🔒 Locked! Find a key.")
                player.position = CGPoint(x: min(max(player.position.x, roomRect.minX + 40), roomRect.maxX - 40),
                                          y: min(max(player.position.y, roomRect.minY + 40), roomRect.maxY - 40))
                return
            }
        }
        player.position = entry
        GameAudio.shared.door()
        loadRoom(target)
        saveRun()
    }
    func nextFloor() {
        portal = nil
        let chapterEnd = floor % 3 == 0
        if chapterEnd {
            progress.unlockedChapter = max(progress.unlockedChapter, min(3, chapter + 1))
            SaveStore.saveProgress(progress)
            if chapter == 3 {
                progress.wins += 1; SaveStore.saveProgress(progress)
                SaveStore.saveRun(nil); hud.isHidden = true; showEnd(victory: true); return
            }
            chapter += 1; floor += 1
            hp = min(maxHp, hp + 2)
            showBanner("CHAPTER \(chapter): \(chapterNames[chapter - 1])")
        } else {
            floor += 1; hp = min(maxHp, hp + 2)
        }
        player.position = CGPoint(x: W / 2, y: H / 2)
        beginFloor()
    }
    func shoot(direction: CGPoint) {
        shotCount += 1
        GameAudio.shared.shoot()
        let total = projectileCount + (count("echo") > 0 && shotCount % 5 == 0 ? 2 : 0)
        let baseAngle = atan2(direction.y, direction.x)
        for i in 0..<total {
            let offset = (CGFloat(i) - CGFloat(total - 1) / 2) * 0.13
            let a = baseAngle + offset
            let dir = CGPoint(x: cos(a), y: sin(a))
            let r: CGFloat = 13 + 4 * CGFloat(count("big"))
            let n = PixelArt.sprite(PixelArt.ring(), size: CGSize(width: r * 2.4, height: r * 2.2))
            n.zPosition = 18
            n.position = player.position + dir * 34
            n.run(SKAction.repeatForever(SKAction.rotate(byAngle: .pi * 2, duration: 0.35)))
            world.addChild(n)
            let proj = Projectile(node: n, vel: dir * 720, friendly: true, damage: damage, pierce: count("pierce") > 0)
            proj.bounces = count("bounce")
            projectiles.append(proj)
        }
    }
    func enemyShoot(from pos: CGPoint, direction: CGPoint, speed: CGFloat = 300) {
        let n = PixelArt.sprite(PixelArt.orb(), size: CGSize(width: 30, height: 26)); n.zPosition = 18; n.position = pos
        n.run(SKAction.repeatForever(SKAction.rotate(byAngle: .pi * 2, duration: 0.5)))
        world.addChild(n)
        projectiles.append(Projectile(node: n, vel: direction.normalized * speed, friendly: false, damage: 1, pierce: false))
    }
    func updateEnemies(_ dt: Double) {
        for e in enemies {
            e.timer += dt; e.shootTimer -= dt
            if let sprite = e.node.childNode(withName: "sprite") as? SKSpriteNode {
                let frame = Int(e.timer * (e.kind == "boss" ? 3 : 6)) % 2
                sprite.texture = e.kind == "boss" ? PixelArt.boss(frame: frame) : PixelArt.enemy(kind: e.kind, frame: frame)
                if e.kind == "boss" { let pulse = 1 + 0.05 * sin(CGFloat(e.timer * 5)); sprite.setScale(pulse) }
            }
            if let bar = e.node.childNode(withName: "hpbar") as? SKShapeNode {
                let frac = max(0, min(1, e.hp / e.maxHp))
                bar.xScale = CGFloat(frac)
                bar.fillColor = frac > 0.5 ? .green : (frac > 0.25 ? .yellow : .red)
            }
            if e.flash > 0 { e.flash -= dt; e.node.alpha = 0.55 } else { e.node.alpha = 1 }
            let toPlayer = player.position - e.node.position
            let dist = max(1, toPlayer.length); let dir = toPlayer.normalized
            var vel: CGPoint = .zero
            switch e.kind {
            case "chaser", "mini", "tank", "splitter", "bomber":
                vel = dir * e.speed
            case "weaver":
                let tangent = CGPoint(x: -dir.y, y: dir.x)
                vel = (dir + tangent * CGFloat(sin(e.timer * 6)) * 0.9) * e.speed
            case "turret":
                vel = .zero
                if e.shootTimer <= 0 { enemyShoot(from: e.node.position, direction: dir, speed: 320); e.shootTimer = 1.9 }
            case "healer":
                vel = dist < 320 ? dir * -e.speed : dir * (e.speed * 0.6)
                if e.shootTimer <= 0 {
                    e.shootTimer = 2.2
                    for other in enemies where other !== e && other.node.position.distance(to: e.node.position) < 260 {
                        other.hp = min(other.maxHp, other.hp + 1.5)
                        spawnSparkle(at: other.node.position)
                    }
                }
            case "shooter":
                vel = dist < 300 ? dir * -e.speed : (dist > 430 ? dir * e.speed : CGPoint(x: -dir.y, y: dir.x) * e.speed * 0.6)
                if e.shootTimer <= 0 { enemyShoot(from: e.node.position, direction: dir); e.shootTimer = Double.random(in: 1.6...2.4) }
            case "dasher":
                let phase = e.timer.truncatingRemainder(dividingBy: 2.2)
                if phase < 1.3 { vel = dir * e.speed * 0.55; e.vel = dir }
                else if phase < 1.55 { vel = .zero }
                else { vel = e.vel * 430 }
            case "orbiter":
                let tangent = CGPoint(x: -dir.y, y: dir.x)
                vel = tangent * e.speed + dir * (dist > 280 ? 55 : -55)
                if e.shootTimer <= 0 { enemyShoot(from: e.node.position, direction: dir, speed: 260); e.shootTimer = 2.6 }
            case "boss":
                let enraged = e.hp < e.maxHp * 0.35
                vel = dir * e.speed * (enraged ? 1.45 : 1)
                if e.shootTimer <= 0 {
                    let shots = enraged ? 14 : 10
                    for i in 0..<shots {
                        let a = CGFloat(i) / CGFloat(shots) * .pi * 2 + CGFloat(e.timer)
                        enemyShoot(from: e.node.position, direction: CGPoint(x: cos(a), y: sin(a)), speed: enraged ? 300 : 255)
                    }
                    if chapter >= 2 {
                        for i in -1...1 {
                            let a = atan2(dir.y, dir.x) + CGFloat(i) * 0.22
                            enemyShoot(from: e.node.position, direction: CGPoint(x: cos(a), y: sin(a)), speed: 360)
                        }
                    }
                    enemyShoot(from: e.node.position, direction: dir, speed: 380)
                    e.shootTimer = enraged ? 1.7 : 2.4
                }
                let thresholds = [0.75, 0.5, 0.25]
                if e.summoned < thresholds.count && e.hp < e.maxHp * thresholds[e.summoned] {
                    e.summoned += 1
                    var rng = RNG(seed: UInt64(Date().timeIntervalSince1970 * 1000))
                    for _ in 0..<2 { spawnEnemy(kind: "chaser", rng: &rng, at: e.node.position + CGPoint(x: CGFloat.random(in: -130...130), y: CGFloat.random(in: -100...100))) }
                    showMessage("The boss calls for help!")
                }
            default: vel = dir * e.speed
            }
            for other in enemies where other !== e {
                let d = e.node.position.distance(to: other.node.position)
                if d > 0 && d < e.radius + other.radius {
                    vel = vel + (e.node.position - other.node.position).normalized * 60
                }
            }
            var p = e.node.position + vel * CGFloat(dt)
            p.x = max(roomRect.minX + e.radius, min(roomRect.maxX - e.radius, p.x))
            p.y = max(roomRect.minY + e.radius, min(roomRect.maxY - e.radius, p.y))
            for o in obstacles {
                let bounds = o.rect.insetBy(dx: -e.radius + 8, dy: -e.radius + 8)
                if bounds.contains(p) {
                    // slide along the crate instead of freezing forever
                    let tryX = CGPoint(x: p.x, y: e.node.position.y)
                    let tryY = CGPoint(x: e.node.position.x, y: p.y)
                    if !bounds.contains(tryX) { p = tryX }
                    else if !bounds.contains(tryY) { p = tryY }
                    else { p = e.node.position }
                }
            }
            e.node.position = p
            if dist < e.radius + 24 && dashTime <= 0 { hurtPlayer() }
            else if dist < e.radius + 24 && dashTime > 0 && !dashHitIDs.contains(ObjectIdentifier(e)) {
                dashHitIDs.insert(ObjectIdentifier(e))
                damageEnemy(e, amount: damage * (0.8 + 0.6 * Double(count("boots"))), knock: dir * -1)
            }
        }
    }
    func updateProjectiles(_ dt: Double) {
        var deadProjectiles: [Projectile] = []
        for p in projectiles {
            p.life -= dt
            if p.friendly && count("homing") > 0, let target = enemies.min(by: { $0.node.position.distance(to: p.node.position) < $1.node.position.distance(to: p.node.position) }) {
                let desired = (target.node.position - p.node.position).normalized * p.vel.length
                p.vel = (p.vel * 0.86 + desired * 0.14).normalized * p.vel.length
            }
            p.node.position = p.node.position + p.vel * CGFloat(dt)
            let pos = p.node.position
            if p.life <= 0 { deadProjectiles.append(p); continue }
            if !roomRect.insetBy(dx: -30, dy: -30).contains(pos) {
                if p.bounces > 0 {
                    p.bounces -= 1
                    if pos.x < roomRect.minX || pos.x > roomRect.maxX { p.vel.x *= -1 }
                    if pos.y < roomRect.minY || pos.y > roomRect.maxY { p.vel.y *= -1 }
                    p.node.position = CGPoint(x: min(max(pos.x, roomRect.minX), roomRect.maxX),
                                              y: min(max(pos.y, roomRect.minY), roomRect.maxY))
                } else { deadProjectiles.append(p); continue }
            }
            var consumed = false
            for o in obstacles where o.rect.contains(pos) {
                if o.hp < 9000 { o.hp -= 1; if o.hp <= 0 { destroyObstacle(o) } }
                consumed = true; break
            }
            if consumed { deadProjectiles.append(p); continue }
            if p.friendly {
                for e in enemies where !p.hitIDs.contains(ObjectIdentifier(e)) && pos.distance(to: e.node.position) < e.radius + 13 {
                    p.hitIDs.insert(ObjectIdentifier(e))
                    damageEnemy(e, amount: p.damage, knock: p.vel.normalized)
                    if !p.pierce { deadProjectiles.append(p) }
                    break
                }
            } else if pos.distance(to: player.position) < 30 {
                if dashTime <= 0 { hurtPlayer() }
                deadProjectiles.append(p)
            }
        }
        for p in deadProjectiles { p.node.removeFromParent() }
        projectiles.removeAll { p in deadProjectiles.contains(where: { $0 === p }) }
        let deadEnemies = enemies.filter { $0.hp <= 0 }
        for e in deadEnemies { killEnemy(e) }
        enemies.removeAll { $0.hp <= 0 }
        if enemies.isEmpty && !cleared.contains(current) && (rooms[current] == .normal || rooms[current] == .boss) {
            cleared.insert(current)
            showMessage("Room clear! Doors open.")
            GameAudio.shared.clear()
            dropRewards(boss: rooms[current] == .boss)
            if rooms[current] == .boss { spawnPortal() }
            // doors just open — reloading the room reset crates/pickups
            saveRun()
        }
    }
    func damageEnemy(_ e: Enemy, amount: Double, knock: CGPoint) {
        e.hp -= amount; e.flash = 0.08
        GameAudio.shared.hit()
        let dmg = label("\(Int(amount.rounded()))", size: 24, color: .yellow)
        dmg.position = e.node.position + CGPoint(x: CGFloat.random(in: -18...18), y: e.radius + 26)
        dmg.zPosition = 40; world.addChild(dmg)
        dmg.run(SKAction.sequence([SKAction.moveBy(x: 0, y: 46, duration: 0.55),
                                   SKAction.fadeOut(withDuration: 0.2), SKAction.removeFromParent()]))
        if e.kind != "boss" && e.kind != "tank" {
            e.node.position = e.node.position + knock * 16
        }
        spawnParticles(at: e.node.position, color: .yellow, count: 3)
    }
    func killEnemy(_ e: Enemy) {
        runKills += 1
        GameAudio.shared.kill()
        if e.kind == "boss" { shake = 18; hitstop = 0.12 }
        spawnParticles(at: e.node.position, color: .red, count: e.kind == "boss" ? 40 : 12)
        if e.kind == "bomber" && e.node.position.distance(to: player.position) < 120 { hurtPlayer() }
        if count("vamp") > 0 && Double.random(in: 0...1) < 0.08 && hp < maxHp {
            hp += 1; showMessage("♠ Vampire Fang healed you")
        }
        e.node.removeFromParent()
        if e.kind == "splitter" {
            var rng = RNG(seed: UInt64.random(in: 1...UInt64.max / 2))
            for _ in 0..<2 { spawnEnemy(kind: "mini", rng: &rng, at: e.node.position + CGPoint(x: CGFloat.random(in: -35...35), y: CGFloat.random(in: -35...35))) }
        }
        if e.kind != "boss" && Double.random(in: 0...1) < luck {
            addPickup(kind: ["ring", "ring", "heart", "key", "bomb"].randomElement()!, at: e.node.position)
        }
    }
    func destroyObstacle(_ o: Obstacle) {
        spawnParticles(at: CGPoint(x: o.rect.midX, y: o.rect.midY), color: .brown, count: 10)
        o.node.removeFromParent()
        obstacles.removeAll { $0 === o }
        if Double.random(in: 0...1) < 0.35 { addPickup(kind: "ring", at: CGPoint(x: o.rect.midX, y: o.rect.midY)) }
    }
    func dropRewards(boss: Bool) {
        let center = CGPoint(x: W / 2, y: H / 2)
        let ringCount = boss ? 6 : Int.random(in: 1...3)
        for i in 0..<ringCount {
            let a = CGFloat(i) / CGFloat(max(1, ringCount)) * .pi * 2
            addPickup(kind: "ring", at: center + CGPoint(x: cos(a) * 70, y: sin(a) * 55))
        }
        if boss {
            let item = allItems.randomElement()!
            addPickup(kind: "item", itemID: item.id, at: center + CGPoint(x: 0, y: 120))
            addPickup(kind: "heart", at: center + CGPoint(x: -130, y: 0))
            addPickup(kind: "key", at: center + CGPoint(x: 130, y: 0))
        } else if Double.random(in: 0...1) < 0.30 {
            addPickup(kind: ["heart", "key", "bomb"].randomElement()!, at: center)
        }
    }
    func hurtPlayer() {
        guard invuln <= 0 && mode == .playing else { return }
        if count("shield") > 0 && shieldReady {
            shieldReady = false; shieldTimer = 18; invuln = 1.2
            showMessage("🫧 Bubble Shield blocked it!")
            spawnParticles(at: player.position, color: .cyan, count: 16)
            return
        }
        hp -= 1; invuln = 1.1; runDamageTaken += 1
        GameAudio.shared.hurt(); shake = 12; hitstop = 0.05
        spawnParticles(at: player.position, color: .red, count: 14)
        if hp <= 0 {
            SaveStore.saveRun(nil); hud.isHidden = true
            showEnd(victory: false)
        } else { saveRun() }
    }
    func updatePickups(_ dt: Double) {
        var collected: [Pickup] = []
        for p in pickups {
            let dist = p.node.position.distance(to: player.position)
            if count("magnet") > 0 && (p.kind == "ring" || p.kind == "heart") && dist < 260 && dist > 45 {
                p.node.position = p.node.position + (player.position - p.node.position).normalized * CGFloat(330 * dt)
            }
            guard dist < 52 else { continue }
            switch p.kind {
            case "ring": rings += 1; collected.append(p); spawnSparkle(at: p.node.position); GameAudio.shared.ring()
            case "heart": if hp < maxHp { hp += 1; collected.append(p); showMessage("♥ +1") }
            case "key": keys += 1; collected.append(p); showMessage("🔑 +1 key")
            case "bomb": bombs += 1; collected.append(p); showMessage("💣 +1 bomb")
            case "item":
                if let id = p.itemID { gainItem(id) }
                claimed.insert(current); collected.append(p)
            case "shopItem", "shopHeart", "shopKey", "shopBomb":
                if shopGrace > 0 { break }
                if p.kind == "shopHeart" && hp >= maxHp { break }
                if rings >= p.price {
                    GameAudio.shared.buy()
                    rings -= p.price
                    if p.kind == "shopItem", let id = p.itemID { gainItem(id) }
                    if p.kind == "shopHeart" { hp = min(maxHp, hp + 2); showMessage("♥ Healed") }
                    if p.kind == "shopKey" { keys += 1; showMessage("🔑 +1 key") }
                    if p.kind == "shopBomb" { bombs += 1; showMessage("💣 +1 bomb") }
                    collected.append(p)
                } else if messageTimer <= 0 { showMessage("Need ◎ \(p.price) — you have ◎ \(rings)") }
            default: break
            }
        }
        for p in collected { p.node.removeFromParent(); spawnParticles(at: p.node.position, color: .yellow, count: 6) }
        if !collected.isEmpty {
            pickups.removeAll { c in collected.contains(where: { $0 === c }) }
            saveRun()
        }
    }
    func gainItem(_ id: String) {
        items.append(id)
        GameAudio.shared.item()
        if id == "heart" { maxHp += 2; hp = min(maxHp, hp + 2) }
        if id == "glass" { maxHp = max(2, maxHp - 2); hp = min(hp, maxHp) }
        if id == "shield" { shieldReady = true }
        let def = allItems.first { $0.id == id }
        showMessage("\(def?.symbol ?? "") \(def?.name ?? id) — \(def?.desc ?? "")")
        spawnParticles(at: player.position, color: .yellow, count: 20)
    }
    func spawnSparkle(at pos: CGPoint) {
        let n = PixelArt.sprite(PixelArt.sparkle(), size: CGSize(width: 44, height: 44))
        n.position = pos; n.zPosition = 31; world.addChild(n)
        particles.append((n, CGPoint(x: 0, y: 55), 0.45))
    }
    func spawnParticles(at pos: CGPoint, color: SKColor, count: Int) {
        for _ in 0..<count {
            let side = CGFloat.random(in: 6...13); let n = box(CGSize(width: side, height: side), color, radius: 0); n.strokeColor = .clear; n.position = pos; n.zPosition = 30; world.addChild(n)
            let a = CGFloat.random(in: 0...(2 * .pi))
            particles.append((n, CGPoint(x: cos(a), y: sin(a)) * CGFloat.random(in: 70...260), Double.random(in: 0.3...0.7)))
        }
    }
    func updateParticles(_ dt: Double) {
        var alive: [(SKNode, CGPoint, Double)] = []
        for (node, vel, life) in particles {
            let remaining = life - dt
            if remaining > 0 {
                node.position = node.position + vel * CGFloat(dt)
                node.alpha = CGFloat(remaining / 0.7)
                alive.append((node, vel * 0.92, remaining))
            } else { node.removeFromParent() }
        }
        particles = alive
    }
    func doDash() {
        guard mode == .playing && dashCooldown <= 0 else { return }
        dashTime = 0.22 + 0.06 * Double(count("boots"))
        dashHitIDs.removeAll()
        GameAudio.shared.dash()
        dashCooldown = max(0.45, 1.15 - 0.25 * Double(count("dash")))
        invuln = max(invuln, 0.28)
        spawnParticles(at: player.position, color: .cyan, count: 12)
    }
    func doBomb() {
        guard mode == .playing && bombs > 0 else {
            if mode == .playing { showMessage("No bombs!") }
            return
        }
        bombs -= 1
        GameAudio.shared.bomb(); shake = 16
        spawnParticles(at: player.position, color: .orange, count: 36)
        if let secret = secretRoom, rooms[secret] == nil,
           abs(secret.x - current.x) + abs(secret.y - current.y) == 1 {
            let nearWall = secret.x > current.x ? player.position.x > roomRect.maxX - 160
                : secret.x < current.x ? player.position.x < roomRect.minX + 160
                : secret.y > current.y ? player.position.y > roomRect.maxY - 160
                : player.position.y < roomRect.minY + 160
            if nearWall {
                rooms[secret] = .treasure
                showMessage("💥 Secret room opened!")
                loadRoom(current)
            }
        }
        for e in enemies where e.node.position.distance(to: player.position) < 210 {
            damageEnemy(e, amount: 6, knock: (e.node.position - player.position).normalized)
        }
        for o in obstacles.filter({ CGPoint(x: $0.rect.midX, y: $0.rect.midY).distance(to: player.position) < 210 && $0.hp < 9000 }) {
            destroyObstacle(o)
        }
        saveRun()
    }

    func updateHUD() {
        let hearts = String(repeating: "♥", count: max(0, hp / 2)) + (hp % 2 == 1 ? "♡" : "")
        let empty = String(repeating: "·", count: max(0, (maxHp - hp) / 2))
        hudLabel.text = "\(hearts)\(empty)   ◎ \(rings)   🔑 \(keys)   💣 \(bombs)"
        hudLabel.fontColor = hp <= 2 ? .red : .white
        let shield = count("shield") > 0 ? (shieldReady ? "  🫧" : "  🫧…") : ""
        statsLabel.text = "CH \(chapter) \(chapterNames[chapter - 1]) • FLOOR \(floor)/9\(shield)  \(items.map { id in allItems.first { $0.id == id }?.symbol ?? "" }.joined(separator: " "))"
        if let boss = enemies.first(where: { $0.kind == "boss" }) {
            bossBarBG.isHidden = false; bossBar.isHidden = false; bossNameLabel.isHidden = false
            bossNameLabel.text = bossNames[chapter - 1]
            bossBar.xScale = CGFloat(max(0, boss.hp / boss.maxHp))
        } else {
            bossBarBG.isHidden = true; bossBar.isHidden = true; bossNameLabel.isHidden = true
        }
        minimap.removeAllChildren()
        let cell: CGFloat = 17
        let origin = CGPoint(x: W - 205, y: H - 118)
        for (pos, type) in rooms where visited.contains(pos) || pos == current || type == .boss || type == .treasure || type == .shop {
            let color: SKColor = pos == current ? .white : (type == .boss ? .red : (type == .treasure ? .yellow : (type == .shop ? .cyan : SKColor.white.withAlphaComponent(0.45))))
            let sq = box(CGSize(width: cell - 3, height: cell - 3), color, radius: 3)
            sq.position = CGPoint(x: origin.x + CGFloat(pos.x) * cell, y: origin.y + CGFloat(pos.y) * cell)
            sq.strokeColor = .clear
            minimap.addChild(sq)
        }
    }
    func pollController() {
        guard let pad = GCController.controllers().first?.extendedGamepad else { return }
        let a = pad.buttonA.isPressed, b = pad.buttonB.isPressed || pad.buttonX.isPressed, menu = pad.buttonMenu.isPressed
        if a && !padAWas {
            if mode == .playing { doDash() }
            else if mode == .story { startRun(chapter: pendingChapter) }
            else if mode == .title { showStory(1) }
            else if mode == .paused { mode = .playing; clearOverlay() }
        }
        if b && !padBWas && mode == .playing { doBomb() }
        if menu && !padMenuWas {
            if mode == .playing { showPause() }
            else if mode == .paused { mode = .playing; clearOverlay() }
        }
        padAWas = a; padBWas = b; padMenuWas = menu
    }
    func handleButton(_ name: String) {
        switch name {
        case "continue": continueRun()
        case "new1": showStory(1)
        case "new2": if progress.unlockedChapter >= 2 { showStory(2) } else { showMessage("Beat chapter 1 first") }
        case "new3": if progress.unlockedChapter >= 3 { showStory(3) } else { showMessage("Beat chapter 2 first") }
        case "startStory": startRun(chapter: pendingChapter)
        case "help": showHelp()
        case "title": if mode == .paused { saveRun() }; showTitle()
        case "resume": mode = .playing; clearOverlay()
        case "abandon": SaveStore.saveRun(nil); showTitle()
        case "mute":
            GameAudio.shared.muted.toggle()
            if mode == .paused { showPause() } else { showTitle() }
        default: break
        }
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let pos = touch.location(in: self)
            if mode != .playing {
                for node in nodes(at: pos) {
                    if let name = node.name, name.hasPrefix("btn:") {
                        handleButton(String(name.dropFirst(4))); return
                    }
                }
                continue
            }
            var handled = false
            for node in nodes(at: pos) {
                if let name = node.name, name.hasPrefix("hud:") {
                    switch String(name.dropFirst(4)) {
                    case "dash": doDash()
                    case "bomb": doBomb()
                    case "pause": showPause()
                    default: break
                    }
                    handled = true; break
                }
            }
            if handled { continue }
            if pos.x < W / 2 && moveTouch == nil {
                moveTouch = ObjectIdentifier(touch); moveOrigin = pos
                stickL.position = pos; stickL.isHidden = false
                stickL.childNode(withName: "knob")?.position = .zero
            } else if pos.x >= W / 2 && shootTouch == nil {
                shootTouch = ObjectIdentifier(touch); shootOrigin = pos
                stickR.position = pos; stickR.isHidden = false
                stickR.childNode(withName: "knob")?.position = .zero
            }
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let pos = touch.location(in: self); let id = ObjectIdentifier(touch)
            if id == moveTouch {
                var delta = pos - moveOrigin
                if delta.length > 62 { delta = delta.normalized * 62 }
                touchMove = delta * (1.0 / 62.0)
                stickL.childNode(withName: "knob")?.position = delta
            } else if id == shootTouch {
                var delta = pos - shootOrigin
                if delta.length > 62 { delta = delta.normalized * 62 }
                touchShoot = delta * (1.0 / 62.0)
                stickR.childNode(withName: "knob")?.position = delta
            }
        }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches) }
    func endTouches(_ touches: Set<UITouch>) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            if id == moveTouch { moveTouch = nil; touchMove = .zero; stickL.isHidden = true }
            if id == shootTouch { shootTouch = nil; touchShoot = .zero; stickR.isHidden = true }
        }
    }
}
