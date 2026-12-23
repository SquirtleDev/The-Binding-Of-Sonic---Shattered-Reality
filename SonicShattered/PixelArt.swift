import SpriteKit
import UIKit

// Procedural 16-bit pixel art. Every sprite is an original pixel map drawn
// in code and rendered with nearest-neighbor filtering — no image assets.
enum PixelArt {
    private static var cache: [String: SKTexture] = [:]

    static func texture(_ key: String, map: [String], palette: [Character: UIColor]) -> SKTexture {
        if let cached = cache[key] { return cached }
        let h = map.count
        let w = map.map { $0.count }.max() ?? 1
        let px: CGFloat = 4
        let size = CGSize(width: CGFloat(w) * px, height: CGFloat(h) * px)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            for (row, line) in map.enumerated() {
                for (col, ch) in line.enumerated() {
                    guard let color = palette[ch] else { continue }
                    ctx.cgContext.setFillColor(color.cgColor)
                    ctx.cgContext.fill(CGRect(x: CGFloat(col) * px, y: CGFloat(row) * px, width: px, height: px))
                }
            }
        }
        let tex = SKTexture(image: image)
        tex.filteringMode = .nearest
        cache[key] = tex
        return tex
    }

    static let basePalette: [Character: UIColor] = [
        "B": UIColor(red: 0.08, green: 0.35, blue: 1.0, alpha: 1),
        "D": UIColor(red: 0.03, green: 0.16, blue: 0.62, alpha: 1),
        "T": UIColor(red: 0.98, green: 0.80, blue: 0.58, alpha: 1),
        "W": .white, "K": .black,
        "R": UIColor(red: 0.92, green: 0.10, blue: 0.12, alpha: 1),
        "Y": UIColor(red: 1.0, green: 0.82, blue: 0.05, alpha: 1),
        "G": UIColor(red: 0.15, green: 0.80, blue: 0.30, alpha: 1),
        "P": UIColor(red: 0.55, green: 0.20, blue: 0.90, alpha: 1),
        "O": UIColor(red: 1.0, green: 0.52, blue: 0.08, alpha: 1),
        "C": UIColor(red: 0.15, green: 0.90, blue: 0.95, alpha: 1),
        "M": UIColor(red: 0.95, green: 0.20, blue: 0.80, alpha: 1),
        "S": UIColor(red: 0.62, green: 0.66, blue: 0.72, alpha: 1),
        "N": UIColor(red: 0.50, green: 0.32, blue: 0.16, alpha: 1),
        "E": UIColor(red: 0.10, green: 0.85, blue: 0.45, alpha: 1),
        // Character / prop accents (remapped per-character where noted).
        "F": UIColor(red: 1.00, green: 0.62, blue: 0.10, alpha: 1), // fox orange
        "L": UIColor(red: 1.00, green: 0.93, blue: 0.78, alpha: 1), // cream
        "J": UIColor(red: 0.55, green: 0.05, blue: 0.10, alpha: 1), // maroon
        "Q": UIColor(red: 0.16, green: 0.16, blue: 0.22, alpha: 1), // near-black blue-grey
        "V": UIColor(red: 0.30, green: 0.12, blue: 0.55, alpha: 1), // deep violet
        "A": UIColor(red: 0.85, green: 0.62, blue: 0.25, alpha: 1), // brass / wood light
        "H": UIColor(red: 0.35, green: 0.20, blue: 0.10, alpha: 1), // wood dark
        "I": UIColor(red: 0.75, green: 0.95, blue: 1.00, alpha: 1), // ice
        "X": UIColor(red: 0.92, green: 0.10, blue: 0.12, alpha: 1), // per-character accent
        "Z": UIColor(red: 1.00, green: 0.82, blue: 0.05, alpha: 1), // per-character secondary
    ]


    // MARK: - Playable characters (Genesis 16-bit style, original maps)
    //
    // player(frame:) is the original API (blue hedgehog). The character
    // variant adds "tails" (twin-tailed fox), "knuckles" (red echidna) and
    // "shadow" (black/red hedgehog); unknown ids fall back to sonic.
    // Frames 0-3 are a 4-frame run cycle: stride / passing / stride /
    // passing with opposite arm swing, so `frame: tick % 4` reads as a run.
    // All characters share the 24x21 silhouette grid; heads, chest marks,
    // fists/tails and palettes are what tell them apart.

    private static func playerPalette(_ character: String) -> [Character: UIColor] {
        var pal = basePalette
        switch character.lowercased() {
        case "tails":
            pal["B"] = pal["F"]; pal["D"] = UIColor(red: 0.80, green: 0.42, blue: 0.04, alpha: 1)
            pal["T"] = pal["L"]; pal["X"] = pal["W"]; pal["Z"] = pal["R"]
        case "knuckles":
            pal["B"] = pal["R"]; pal["D"] = pal["J"]
            pal["X"] = pal["W"]; pal["Z"] = pal["Y"]
        case "shadow":
            pal["B"] = pal["Q"]; pal["D"] = .black
            pal["X"] = pal["R"]; pal["Z"] = pal["R"]
        default:
            pal["Z"] = pal["R"] // sonic: blue / tan / red shoes as before
        }
        return pal
    }

    static func player(frame: Int) -> SKTexture {
        player(frame: frame, character: "sonic")
    }

    static func player(frame: Int, character: String) -> SKTexture {
        let f = ((frame % 4) + 4) % 4
        let char = ["tails", "knuckles", "shadow"].contains(character.lowercased())
            ? character.lowercased() : "sonic"
        // 4-frame run legs: 0 = stride L, 1 = passing, 2 = stride R, 3 = passing.
        let legs: [[String]] = [
            ["......TT....TT..........",
             ".....WW......WW.........",
             "....ZZZZ....ZZZZ........",
             "...ZWWZZZ..ZWWZZZ.......",
             "..ZZZZZZ....ZZZZZZ......"],
            [".......TTTT.............",
             "......WW..WW............",
             ".....ZZZZ..ZZZZ.........",
             "....ZWWZZZZWWZZZ........",
             "...ZZZZZ....ZZZZ........"],
            ["....TT......TT..........",
             "...WW........WW.........",
             "..ZZZZ......ZZZZ........",
             ".ZWWZZZ....ZWWZZZ.......",
             "ZZZZZZ......ZZZZZZ......"],
            ["........TTTT............",
             ".......WW..WW...........",
             "......ZZZZZZZZ..........",
             ".....ZWWZZZWWZZZ........",
             "....ZZZZZ..ZZZZZ........"],
        ]
        // Arm swing alternates with the stride; knuckles gets big fists,
        // tails gets his twin tails fanned out behind him.
        let armRow: String
        switch (char, f) {
        case ("knuckles", 0), ("knuckles", 2):
            armRow = ".WWWTBBBBBBBBBBTWWW....."
        case ("knuckles", _):
            armRow = "..WWTBBBBBBBBBBTWW......"
        case ("tails", 0), ("tails", 2):
            armRow = "FF.TTBBBBBBBBBBTT.FF...."
        case ("tails", _):
            armRow = ".FFTTBBBBBBBBBBTTFF....."
        case (_, 0), (_, 2):
            armRow = "..TTBBBBBBBBBBTT........"
        default:
            armRow = "...TBBBBBBBBBBT........."
        }
        let head: [String]
        switch char {
        case "tails":
            // Pointed ears, cream muzzle, hair tuft.
            head = [
                "..FF..............FF....",
                ".FFFF....FFFF....FFFF...",
                ".FLFF..FFBBBBFF..FFLF...",
                "..FF.FFBBBBBBBBFF.FF....",
                "...FBBBBBBBBBBBBBBF.....",
                "..FBBBWWWWWWWWBBBF......",
                "..FBBWWKKWWKKWWBBF......",
                "...BBWWKKWWKKWWBB.......",
                "...BBTTTTTTTTTTBB.......",
                "....BTTTKTTTTTTB........",
                ".....BTTTTTTTTB.........",
            ]
        case "knuckles":
            // Dreadlock spines hanging either side of the muzzle.
            head = [
                "....DDD........DDD......",
                "..DDBBBDD....DDBBBDD....",
                ".DBBBBBBBDDDBBBBBBBD....",
                "DBBBBBBBBBBBBBBBBBBBD...",
                "DBDBBBBBBBBBBBBBBBDBD...",
                "DBDBBBWWWWWWWWBBDBD.....",
                "DBDBBWWKKWWKKWWBDBD.....",
                ".DBBWWKKWWKKWWBBBD......",
                ".DBBTTTTTTTTTTBBD.......",
                "..DBTTTKTTTTTTBD........",
                "..DDBTTTTTTTTBDD........",
            ]
        case "shadow":
            // Up-swept quills with red stripes, red eyes.
            head = [
                "..DD..XX....XX..DD......",
                ".DBBD.XX....XX.DBBDD....",
                ".DBBBDXXDDDDXXDBBBD.....",
                "DBBBBBBBBBBBBBBBBBBD....",
                "DBXBBBBBBBBBBBBBBXBD....",
                ".DBBBWWWWWWWWBBBBD......",
                "..DBBWWXXWWXXWWBBD......",
                "..DBBWWXXWWXXWWBD.......",
                "...DBBTTTTTTTTBBD.......",
                "....DBTTKTTTTBBD........",
                ".....DBTTTTTTBD.........",
            ]
        default:
            head = [
                "....DDD........DDD......",
                "..DDBBBDD....DDBBBDD....",
                ".DBBBBBBBDDDBBBBBBBD....",
                "DBBBBBBBBBBBBBBBBBBBD...",
                "DBBBBBBBBBBBBBBBBBBBBD..",
                ".DBBBBWWWWWWWWBBBBBBD...",
                "..DBBWWKKWWKKWWBBBD.....",
                "..DBBWWKKWWKKWWBBD......",
                "...DBBTTTTTTTTBBD.......",
                "....DBTTKTTTTBBD........",
                ".....DBTTTTTTBD.........",
            ]
        }
        // Chest: knuckles' white crescent, shadow's white chest fur,
        // tails' cream belly, sonic's tan belly.
        let chest = char == "knuckles" ? "......BBXXXXBB.........."
            : char == "shadow" ? "......BBWWWWBB.........."
            : "......BBBBBBBB.........."
        let belly = "....WW.TTTTTT.WW........"
        let map = head + [
            chest,
            armRow,
            belly,
            ".......TTTTTT...........",
            ".......BBBBBB...........",
        ] + legs[f]
        return texture("gen-player-\(char)-\(f)", map: map, palette: playerPalette(char))
    }

    /// Hurt pose: X-eyes, arms thrown up, knocked-back lean. frame 0/1 flickers.
    static func playerHurt(frame: Int = 0, character: String = "sonic") -> SKTexture {
        let char = ["tails", "knuckles", "shadow"].contains(character.lowercased())
            ? character.lowercased() : "sonic"
        let blink = ((frame % 2) + 2) % 2 == 1
        let eye = blink ? "K" : "W"
        let map = [
            ".WW..............WW.....",
            "WWWW..DDD..DDD..WWWW....",
            ".WW.DDBBBBBBBBBBDD.WW...",
            "..TDBBBBBBBBBBBBBDT.....",
            "...DBBBBWWWWWWBBBBD.....",
            "...DBBWK\(eye)WWK\(eye)WBBBD.....",
            "...DBB\(eye)KWW\(eye)KWBBBD.....",
            "....DBBTTTTTTTTBBD......",
            ".....DBTTKKKKTTBD.......",
            "......DBTTTTTTBD........",
            ".......BBBBBBBB.........",
            "......TBBBBBBT..........",
            ".....WWTTTTTTWW.........",
            ".......TTTTTT...........",
            ".......BBBBBB...........",
            "......TT....TT..........",
            ".....WW......WW.........",
            "....ZZZZ....ZZZZ........",
            "...ZWWZZZ..ZWWZZZ.......",
            "..ZZZZZZ....ZZZZZZ......",
        ]
        return texture("gen-player-hurt-\(char)-\(blink ? 1 : 0)", map: map, palette: playerPalette(char))
    }

    /// Death pose: greyed-out, X-eyes, little halo. frame 0/1 bobs the halo.
    static func playerDeath(frame: Int = 0, character: String = "sonic") -> SKTexture {
        let char = ["tails", "knuckles", "shadow"].contains(character.lowercased())
            ? character.lowercased() : "sonic"
        var pal = playerPalette(char)
        pal["B"] = UIColor(red: 0.55, green: 0.58, blue: 0.65, alpha: 1)
        pal["D"] = UIColor(red: 0.32, green: 0.35, blue: 0.42, alpha: 1)
        pal["T"] = UIColor(red: 0.80, green: 0.78, blue: 0.72, alpha: 1)
        pal["Z"] = UIColor(red: 0.45, green: 0.45, blue: 0.50, alpha: 1)
        pal["X"] = UIColor(red: 0.70, green: 0.70, blue: 0.75, alpha: 1)
        let bob = ((frame % 2) + 2) % 2
        let halo = bob == 0
            ? [".......YYYYYY...........", ".....YY......YY........."]
            : ["........................", ".......YYYYYY..........."]
        let map = halo + [
            "....DDD........DDD......",
            "..DDBBBDD....DDBBBDD....",
            ".DBBBBBBBDDDBBBBBBBD....",
            "DBBBBBBBBBBBBBBBBBBBD...",
            ".DBBBBWWWWWWWWBBBBBBD...",
            "..DBBWKWWWWKWBBBD.......",
            "..DBBKWKWWKWKBBBD.......",
            "...DBBTTTTTTTTBBD.......",
            "....DBTTKKKKTTBD........",
            ".....DBTTTTTTBD.........",
            "......BBBBBBBB..........",
            "....TTBBBBBBBBTT........",
            "....WW.TTTTTT.WW........",
            ".......TTTTTT...........",
            ".......BBBBBB...........",
            "......TT....TT..........",
            ".....WW......WW.........",
            "....ZZZZ....ZZZZ........",
            "...ZWWZZZ..ZWWZZZ.......",
            "..ZZZZZZ....ZZZZZZ......",
        ]
        return texture("gen-player-death-\(char)-\(bob)", map: map, palette: pal)
    }

    static func spin(frame: Int) -> SKTexture { spin(frame: frame, character: "sonic") }

    static func spin(frame: Int, character: String) -> SKTexture {
        let char = ["tails", "knuckles", "shadow"].contains(character.lowercased())
            ? character.lowercased() : "sonic"
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            ".....DDDDDD.....",
            "...DDBBBBBBDD...",
            "..DBBXXBBBBBBD..",
            ".DBXBBBBBBBBBBD.",
            ".BBBBBBDDBBBBBB.",
            "BBBBBBDDDDBBBBBB",
            "BBBBBDDDDBBBBBBB",
            ".BBBBDDBBBBBBBD.",
            ".DBBBBBBBBBBBD..",
            "..DBBBBBBBBBD...",
            "...DDBBBBBBDD...",
            ".....DDDDDD.....",
        ] : [
            ".....DDDDDD.....",
            "...DDBBBBBBDD...",
            "..DBBBBBBBXXBD..",
            ".DBBBBBBBBBBXBD.",
            ".BBBBBBDDBBBBBB.",
            "BBBBBBDDDDBBBBBB",
            "BBBBBDDDDBBBBBBB",
            ".BBBBDDBBBBBBBD.",
            ".DBBBBBBBBBBBD..",
            "..DBBBBBBBBBD...",
            "...DDBBBBBBDD...",
            ".....DDDDDD.....",
        ]
        return texture("gen-spin-\(char)-\(f)", map: map, palette: playerPalette(char))
    }


    // Genesis badnik-style enemies: motobug, crab cannon, bee, caterpillar,
    // bat, armored rhino. Two animation frames each (wheels/wings/legs).
    static func enemy(kind: String, frame: Int) -> SKTexture {
        let maps: [String: [String]] = [
            "chaser": [
                "......KKKKKK......",
                "....KKRRRRRRKK....",
                "...KRRWWRRRRRRK...",
                "..KRWRRRRRRRRRRK..",
                "..KRRRRKKKKRRRRK..",
                ".SKRRRKYYYKRRRKS..",
                ".SSKRRKYKYKRRKSS..",
                "..SKRRRKKKKRRKS...",
                "...KKSSSSSSSSKK...",
                "....KSSKSSKSSK....",
                "...KKKKKKKKKKKK...",
                "..KSSKSSSSSSKSSK..",
                "..KSK.KSSSSK.KSK..",
                "...KK.KSSSSK.KK...",
                "......KKKKKK......",
            ],
            "shooter": [
                ".RR..........RR.",
                "RWWRR......RRWWR",
                "RWRRR.KKKK.RRRWR",
                ".RRR.KPPPPK.RRR.",
                "..RRKPPPPPPKRR..",
                "...KPPYYPPYYK...",
                "..KPPYKPPKYPK...",
                "..KPPPPPPPPPPK..",
                "...KPPKKKKPPK...",
                "....KKSSSSKK....",
                "...KSSKSSKSSK...",
                "..KK.K.KK.K.KK..",
                ".KK..K.KK.K..KK.",
            ],
            "dasher": [
                frame % 2 == 0 ? ".WWWW......WWWW." : "..WW........WW..",
                frame % 2 == 0 ? "WWCCWW....WWCCWW" : ".WCCW......WCCW.",
                "..WW..KKKK..WW..",
                ".....KYYYYK.....",
                "....KYKKKKYK....",
                "...KYYKYYKYYK...",
                "...KYYYYYYYYK.S.",
                "....KKKKKKKK.SS.",
                "...KYYKYYKYYK...",
                "...KYYYYYYYYK...",
                "....KYKYYKYK....",
                ".....KKKKKK.....",
                "......K..K......",
            ],
            "splitter": [
                "..KKKK...KKKK...KKKK..",
                ".KGGGGK.KGGGGK.KGGGGK.",
                "KGWWGGKGWGGGGKGWGGGGGK",
                "KGWKGGKGGGGGGKGGGGGGGK",
                ".KGGGGKKGGGGKKGGGGGGK.",
                "..KKKKK.KKKK..KKKKKK..",
                "...K.K...K.K...K..K...",
            ],
            "mini": [
                "...KKKK...",
                ".KKGGGGKK.",
                "KGWWGGGGGK",
                "KGWKGGGGGK",
                ".KGGGGGGK.",
                "..KKKKKK..",
                "...K..K...",
            ],
            "orbiter": [
                "KK............KK",
                "KPPK........KPPK",
                "KPPPK..KK..KPPPK",
                ".KPPPKKPPKKPPPK.",
                "..KPPPPPPPPPPK..",
                "...KPYKPPKYPK...",
                "...KPPPPPPPPK...",
                "....KPKKKKPK....",
                ".....KKKKKK.....",
                "......K..K......",
            ],
            "turret": [
                ".....KKKK.....",
                "...KKSSSSKK...",
                "..KSSRRRRSSK..",
                ".KSRWWRRWRSK..",
                ".KSRRRRRRRSK..",
                "..KSSKKKKSSK..",
                "...KSSSSSSK...",
                "..KKSSSSSSKK..",
                ".KSSKSSSSKSSK.",
                "KK..KKKKKK..KK",
            ],
            "weaver": [
                ".WW...KK...WW.",
                "WCCW.KPPK.WCCW",
                ".WW.KPPPPK.WW.",
                "....KPYKPK....",
                "...KPPPPPPK...",
                "....KPPPPK....",
                "...KPPPPPPK...",
                "....KKKKKK....",
                ".....K..K.....",
            ],
            "bomber": [
                "......YY......",
                ".....YOOY.....",
                "....KKKKKK....",
                "..KKOOOOOOKK..",
                ".KOWWOOOOOOK..",
                ".KOWOOOOOOK...",
                "KOOOOOOOOOOOK.",
                "KOOOKKKKOOOOK.",
                ".KOOOOOOOOOK..",
                "..KKOOOOOKK...",
                "....KKKKKK....",
                "...K.K..K.K...",
            ],
            "healer": [
                "....KKKKKK....",
                "..KKWWWWWWKK..",
                ".KWWKRRRRKWWK.",
                ".KWKRRRRRRKWK.",
                "KWWKRRRRRRKWWK",
                "KWWKKRRRRKKWWK",
                ".KWWKRRRRKWWK.",
                ".KWWKRRRRKWWK.",
                "..KKWWWWWWKK..",
                "....KKKKKK....",
                "...K.K..K.K...",
            ],
            "tank": [
                ".......WW.......",
                "......WWWW......",
                ".....KSSSSK.....",
                "...KKSSSSSSKK...",
                "..KSSWWSSWWSSK..",
                ".KSSWKSSKSWKSSK.",
                ".KSSSSSSSSSSSSK.",
                "KSSKSSSSSSSSKSSK",
                "KSK.KSSSSSSK.KSK",
                "KK..KKKKKKKK..KK",
                "....KSSKSSK.....",
                "...KKK.K.KKK....",
            ],
            // --- New badniks (frame 1 variants in frame1Maps below) ---
            "sniper": [
                "....KKKK................",
                "...KCCCCK...............",
                "...KCKKCK...SSSSSSSSSS..",
                "....KKKK...SKSSSSSSSSSK.",
                "..KKVVVVKK.KS..........",
                ".KVVVVVVVVK.............",
                ".KVWVVVVWVK.............",
                ".KVVVKKVVVK.............",
                "..KVVVVVVK..............",
                "...KSSSSK...............",
                "..KS.KK.SK..............",
                ".KS..KK..SK.............",
                "KS...KK...SK............",
            ],
            "lancer": [
                "......KK..........WW....",
                ".....KSSK........WW.....",
                "....KSSSSK......WW......",
                "...KSWSSWSK....WW.......",
                "..KSSSSSSSSK..WW........",
                ".KRRRRKSSSKK.WW.........",
                "KRRYYRRKSSKWW...........",
                "KRRYYRRKSSK.............",
                ".KRRRRKSSSK.............",
                "..KRRRKSSK..............",
                "...KK.KSSK..............",
                ".....KSSSK..............",
                "....KSS.KSS.............",
                "...KKK...KKK............",
            ],
            "spawner": [
                ".....KKKKKK.....",
                "...KKSSSSSSKK...",
                "..KSSCCCCCCSSK..",
                ".KSCCWWCCCCCCSK.",
                ".KSCCCCCCCCCCSK.",
                "KSSKCCCCCCCCKSSK",
                "KSK.KKKKKKKK.KSK",
                ".K..KPPPPPPK..K.",
                "....KPWPPPPK....",
                "....KPPPPPPK....",
                "...KKPPPPPPKK...",
                "..KSSKSSSSKSSK..",
                ".KK..KKKKKK..KK.",
            ],
            "phantom": [
                ".....KKKKKK.....",
                "...KKVVVVVVKK...",
                "..KVVVVVVVVVVK..",
                ".KVVWWVVVVWWVVK.",
                ".KVWKKVVVVKKWVK.",
                ".KVVVVVVVVVVVVK.",
                "KCVVVVVKKVVVVVCK",
                "KCVVVVKKKKVVVVCK",
                ".KVVVVVVVVVVVVK.",
                ".KVVVVVVVVVVVVK.",
                "..KVK.KVVK.KVK..",
                "..K...K..K...K..",
            ],
            "triad": [
                ".......KK.......",
                "......KRRK......",
                ".....KRWWRK.....",
                ".....KRRRRK.....",
                "......KKKK......",
                ".....K....K.....",
                "....K......K....",
                "..KK........KK..",
                ".KCCK......KYYK.",
                "KCWWCK....KYWYYK",
                "KCCCCK....KYYYYK",
                ".KCCK......KYYK.",
                "..KK........KK..",
            ],
            "warden": [
                "....KKKKKKKK....",
                "..KKSSSSSSSSKK..",
                ".KSSKYYYYYYKSSK.",
                ".KSKYKSSSSKYKSK.",
                ".KSKYKSSSSKYKSK.",
                "KKSSKYYYYYYKSSKK",
                "KRRRKSSSSSSKRRRK",
                "KRYRKSSYYSSKRYRK",
                "KRRRKSSYYSSKRRRK",
                ".KK.KSSSSSSK.KK.",
                "....KSSSSSSK....",
                "...KSSKSSKSSK...",
                "..KKK.KKKK.KKK..",
            ],

        ]
        // Real second frames for the new badniks: recoil, thrust, hatch,
        // wave, rotation and shield-raise — not just a feet shuffle.
        let frame1Maps: [String: [String]] = [
            "sniper": [
                "....KKKK................",
                "...KCCCCK...............",
                "...KCRKCK..SSSSSSSS.YY..",
                "....KKKK..SKSSSSSSSKYOOY",
                "..KKVVVVKK.KS.......YY..",
                ".KVVVVVVVVK.............",
                ".KVWVVVVWVK.............",
                ".KVVVKKVVVK.............",
                "..KVVVVVVK..............",
                "...KSSSSK...............",
                "..KS.KK.SK..............",
                ".KS..KK..SK.............",
                "KS...KK...SK............",
            ],
            "lancer": [
                "......KK..............WW",
                ".....KSSK............WW.",
                "....KSSSSK..........WW..",
                "...KSWSSWSK........WW...",
                "..KSSSSSSSSK......WW....",
                ".KRRRRKSSSKK....WW......",
                "KRRYYRRKSSKWWWWWW.......",
                "KRRYYRRKSSK.............",
                ".KRRRRKSSSK.............",
                "..KRRRKSSK..............",
                "...KK.KSSK..............",
                "......KSSSK.............",
                ".....KSS.KSS............",
                "....KKK...KKK...........",
            ],
            "spawner": [
                ".KK..........KK.",
                "KSSK.KKKKKK.KSSK",
                ".KSKSSSSSSSSKSK.",
                "..KSCWWCCCCCSK..",
                ".KSCCCCCCCCCCSK.",
                "KSSKCCCCCCCCKSSK",
                "KSK.KKKKKKKK.KSK",
                ".K.KPPPPPPPPK.K.",
                "...KPWPPPPPPK...",
                "...KPPPPPPPPK...",
                "..KKPPPPPPPPKK..",
                ".KSSKSSSSSSKSSK.",
                "KK..KKKKKKKK..KK",
            ],
            "phantom": [
                ".....KKKKKK.....",
                "...KKVVVVVVKK...",
                "..KVVVVVVVVVVK..",
                ".KVVWWVVVVWWVVK.",
                ".KVWKKVVVVKKWVK.",
                "CKVVVVVVVVVVVVKC",
                "CCKVVVVKKVVVVKCC",
                ".KVVVKKKKKKVVVK.",
                ".KVVVVVVVVVVVVK.",
                "..KVVVVVVVVVVK..",
                "...K.KVVK.KVK...",
                ".......K..K.....",
            ],
            "triad": [
                "..KK........KK..",
                ".KCCK......KYYK.",
                "KCWWCK....KYWYYK",
                "KCCCCK....KYYYYK",
                ".KCCK......KYYK.",
                "..KK........KK..",
                "....K......K....",
                ".....K....K.....",
                "......KKKK......",
                ".....KRRRRK.....",
                ".....KRWWRK.....",
                "......KRRK......",
                ".......KK.......",
            ],
            "warden": [
                "....KKKKKKKK....",
                "..KKSSSSSSSSKK..",
                ".KSSKRRRRRRKSSK.",
                ".KSKYKSRRSSKYKSK",
                ".KSKYKSSSSKYKSK.",
                "KKSSKYYYYYYKSSKK",
                "KRRRKSSSSSSKRRRK",
                "KRYRKSSYYSSKRYRK",
                "KRRRKSSYYSSKRRRK",
                "KKK.KSSSSSSK.KKK",
                "KRR.KSSSSSSK.RRK",
                "....KSSKSSK.....",
                "...KKK.KKKK.....",
            ],
        ]
        let f = ((frame % 2) + 2) % 2
        var map = (f == 1 ? frame1Maps[kind] : nil) ?? maps[kind] ?? maps["chaser"]!
        if frame1Maps[kind] == nil && kind != "dasher" {
            // Legacy badniks keep their two-frame feet shuffle.
            map.append(f == 1 ? "...K.K....K.K..." : "....K......K....")
        }
        return texture("gen-enemy-\(kind)-\(f)", map: map, palette: basePalette)
    }


    // Egg-mech boss: dome cockpit, claw arms, thruster base.
    static func boss(frame: Int) -> SKTexture {
        let thruster = frame % 2 == 0
            ? ["......OO....OO......", ".....OOOO..OOOO.....", "......OO....OO......"]
            : [".....O.O....O.O.....", "....OO.OO..OO.OO....", "......OO....OO......"]
        let map = [
            "........KKKKKKKK........",
            "......KKCCCCCCCCKK......",
            ".....KCCWWCCCCCCCCK.....",
            "....KCCWCCCCCCCCCCCK....",
            "....KCCCCKKKKCCCCCCK....",
            "...KKRRRRRRRRRRRRRRKK...",
            "..KRRRRRRRRRRRRRRRRRRK..",
            ".KRRYYRRRRRRRRRRRRYYRRK.",
            ".KRYKRRRRRKKKKRRRRRKYK..",
            "SKRRRRRRRKWWWWKRRRRRRRKS",
            "SSKRRRRRKWWKKWWKRRRRRKSS",
            ".SKRRRRRKWWWWWWKRRRRKS..",
            "..KRRRRRRKKKKKKRRRRRK...",
            "...KSSSSSSSSSSSSSSK.....",
            "..KSSKSSSSSSSSSSKSSK....",
            ".KSSK.KSSSSSSSSK.KSSK...",
            ".KK....KKKKKKKK....KK...",
            ".......KSSSSSSK.........",
            "......KSSKSSKSSK........",
        ] + thruster
        return texture("gen-boss\(((frame % 2) + 2) % 2)", map: map, palette: basePalette)
    }
    static func monitor() -> SKTexture {
        texture("monitor", map: [
            ".SSSSSSSSSSSSSS.",
            "SWSSSSSSSSSSSSWS",
            "SS.KKKKKKKKKK.SS",
            "SS.KCCCCCCCCK.SS",
            "SS.KCCCCCCCCK.SS",
            "SS.KCCCCCCCCK.SS",
            "SS.KCCCCCCCCK.SS",
            "SS.KKKKKKKKKK.SS",
            "SWSSSSSSSSSSSSWS",
            ".SSSSSSSSSSSSSS.",
            "....SSSSSSSS....",
            "...SSSSSSSSSS...",
        ], palette: basePalette)
    }
    static func palm() -> SKTexture {
        texture("palm", map: [
            "..GGG..GGG..GGG...",
            ".GGGGGGGGGGGGGGG..",
            "GGG..GGGGG..GGGG..",
            ".....GGGGG........",
            ".......NN.........",
            "......NNN.........",
            "......NN..........",
            ".....NNN..........",
            ".....NN...........",
            "....NNN...........",
            "....NN............",
            "...NNN............",
            "...NN.............",
            "..NNNN............",
        ], palette: basePalette)
    }
    static func pillar() -> SKTexture {
        texture("pillar", map: [
            "NNNNNNNNNNNN",
            "NWWNNNWWNNWN",
            "NWWNNNWWNNWN",
            "NNNWWNNNWWNN",
            "NNNWWNNNWWNN",
            "NWWNNNWWNNWN",
            "NWWNNNWWNNWN",
            "NNNWWNNNWWNN",
            "NNNWWNNNWWNN",
            "NWWNNNWWNNWN",
            "NNNNNNNNNNNN",
        ], palette: basePalette)
    }
    static func sparkle() -> SKTexture {
        texture("sparkle", map: [
            "....Y....",
            "....Y....",
            ".Y..Y..Y.",
            "..YYYYY..",
            "YYYYWYYYY",
            "..YYYYY..",
            ".Y..Y..Y.",
            "....Y....",
            "....Y....",
        ], palette: basePalette)
    }
    static func ring() -> SKTexture {
        texture("ring", map: [
            "...YYYY...",
            ".YYWWWWYY.",
            ".YW....WY.",
            "YY......YY",
            "YY......YY",
            "YY......YY",
            ".YW....WY.",
            ".YYWWWWYY.",
            "...YYYY...",
        ], palette: basePalette)
    }
    static func heart() -> SKTexture {
        texture("heart", map: [
            ".RRR...RRR.",
            "RWWRR.RRRRR",
            "RWRRRRRRRRR",
            ".RRRRRRRRR.",
            "..RRRRRRR..",
            "...RRRRR...",
            "....RRR....",
            ".....R.....",
        ], palette: basePalette)
    }
    static func key() -> SKTexture {
        texture("key", map: [
            "..YYYY....",
            ".YW..WY...",
            ".Y....Y...",
            ".YW..WY...",
            "..YYYY....",
            "....YY....",
            "....YY.YY.",
            "....YYYY..",
            "....YY....",
            "....YY.YY.",
            "....YYYY..",
        ], palette: basePalette)
    }
    static func bomb() -> SKTexture {
        texture("bomb", map: [
            "......YY..",
            ".....Y....",
            "....SS....",
            "..KKKKKK..",
            ".KWWKKKKK.",
            ".KWKKKKKK.",
            "KKKKKKKKKK",
            "KKKKKKKKKK",
            ".KKKKKKKK.",
            "..KKKKKK..",
        ], palette: basePalette)
    }
    static func orb() -> SKTexture {
        texture("orb", map: [
            "..MMMM..",
            ".MWWMMM.",
            "MWMMMMMM",
            "MMMMMMMM",
            "MMMMMMMM",
            ".MMMMMM.",
            "..MMMM..",
        ], palette: basePalette)
    }
    static func crate(destructible: Bool) -> SKTexture {
        let map = destructible ? [
            "NNNNNNNNNNNN",
            "NWWNNNNNNWWN",
            "NWN.NNNN.NWN",
            "NNN.NNNN.NNN",
            "NNNNNNNNNNNN",
            "NNN.NNNN.NNN",
            "NNN.NNNN.NNN",
            "NNNNNNNNNNNN",
            "NNN.NNNN.NNN",
            "NWN.NNNN.NWN",
            "NWWNNNNNNWWN",
            "NNNNNNNNNNNN",
        ] : [
            "SSSSSSSSSSSS",
            "SWSSSSSSSSWS",
            "SS..SSSS..SS",
            "SSS.SSSS.SSS",
            "SSSSSSSSSSSS",
            "SSS.SSSS.SSS",
            "SSS.SSSS.SSS",
            "SSSSSSSSSSSS",
            "SSS.SSSS.SSS",
            "SS..SSSS..SS",
            "SWSSSSSSSSWS",
            "SSSSSSSSSSSS",
        ]
        return texture(destructible ? "crate" : "block", map: map, palette: basePalette)
    }

    // MARK: - Props, familiars and overlays (all original pixel maps)
    // frame defaults to 0; frame 1 is the alternate animation pose.

    /// Gold crown to overlay on elite enemies (draw above the sprite).
    static func eliteCrown(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            "Y....Y....Y....Y",
            "YY...YY...YY..YY",
            "YYY..YYY.YYY.YYY",
            "YYYYYYYYYYYYYYYY",
            "YYWYYRRYYCCYYYYY",
            "YYYYYYYYYYYYYYYY",
            ".YYYYYYYYYYYYYY.",
        ] : [
            "..W......W......",
            "Y....Y....Y....Y",
            "YY...YY...YY..YY",
            "YYYYYYYYYYYYYYYY",
            "YYWYYCCYYRRYYYYY",
            "YYYYYYYYYYYYYYYY",
            ".YYYYYYYYYYYYYY.",
        ]
        return texture("elite-crown-\(f)", map: map, palette: basePalette)
    }
    static func crown(frame: Int = 0) -> SKTexture { eliteCrown(frame: frame) }
    static func eliteOverlay(frame: Int = 0) -> SKTexture { eliteCrown(frame: frame) }

    /// Chao familiar: blue blob, yellow emotion ball, tiny wings.
    static func chao(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            ".......YY.......",
            "......YWWY......",
            ".......YY.......",
            ".......BB.......",
            ".....BBBBBB.....",
            "...BBBBBBBBBB...",
            "..BBWWBBBBWWBB..",
            "WWBBWKBBBBKWBBWW",
            ".WWBBBBBBBBBBWW.",
            "..BBBBTTTTBBBB..",
            "...BBTTTTTTBB...",
            "....BBBBBBBB....",
            ".....BB..BB.....",
            "....BBB..BBB....",
        ] : [
            ".......YY.......",
            "......YWWY......",
            ".......BB.......",
            ".....BBBBBB.....",
            "...BBBBBBBBBB...",
            "WWBBWWBBBBWWBBWW",
            ".WWBWKBBBBKWBWW.",
            "..WBBBBBBBBBBW..",
            "...BBBTTTTBBB...",
            "....BBTTTTBB....",
            ".....BBBBBB.....",
            "....BB....BB....",
            "...BBB....BBB...",
        ]
        return texture("chao-\(f)", map: map, palette: basePalette)
    }
    static func chaoFamiliar(frame: Int = 0) -> SKTexture { chao(frame: frame) }

    /// Wooden barrel; frame 1 is cracked (about to break / explode).
    static func barrel(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            "..AAAAAAAAAA..",
            ".AHHHAAAAHHHA.",
            "AHHAAAAAAAAHHA",
            "SSSSSSSSSSSSSS",
            "AHHAAHHHHAAHHA",
            "AHHAAHHHHAAHHA",
            "AHHAAHHHHAAHHA",
            "SSSSSSSSSSSSSS",
            "AHHAAHHHHAAHHA",
            "AHHAAHHHHAAHHA",
            ".AHHHAAAAHHHA.",
            "..AAAAAAAAAA..",
        ] : [
            "..AAAAAAAAAA..",
            ".AHHHAAKAHHHA.",
            "AHHAAAKAAAHHHA",
            "SSSSSSKSSSSSSS",
            "AHHAAKHHHAAHHA",
            "AHHAKAHHHAAHHA",
            "AHHAAKHHKAAHHA",
            "SSSSSSSKSSSSSS",
            "AHHAAHHKAAAHHA",
            "AHHAAHKHHAAHHA",
            ".AHHHAAKAHHHA.",
            "..AAAAAAAAAA..",
        ]
        return texture("barrel-\(f)", map: map, palette: basePalette)
    }

    /// Floor spikes; frame 1 = fully extended, frame 0 = retracted.
    static func spikes(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            "........................",
            "........................",
            "..S....S....S....S......",
            ".SSS..SSS..SSS..SSS.....",
            "SSSSSSSSSSSSSSSSSSSSSS..",
            "SKSSKSSKSSKSSKSSKSSKS...",
            "SSSSSSSSSSSSSSSSSSSSSS..",
        ] : [
            "..W....W....W....W......",
            ".SWS..SWS..SWS..SWS.....",
            ".SSS..SSS..SSS..SSS.....",
            "SSSSS.SSSSS.SSSSS.SSSS..",
            "SSSSSSSSSSSSSSSSSSSSSS..",
            "SKSSKSSKSSKSSKSSKSSKS...",
            "SSSSSSSSSSSSSSSSSSSSSS..",
        ]
        return texture("spikes-\(f)", map: map, palette: basePalette)
    }

    /// Lava surface tile; frame 1 shifts the bubbles/crust.
    static func lava(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            "YYYYOOYYYYOOYYYY",
            "YOOOORROOOOORROY",
            "OORRRRRRRRRRRROO",
            "ORROOORRRROOORRO",
            "RRRRRRROORRRRRRR",
            "RROORRRRRRRROORR",
            "RRRRRROORRRRRRRR",
            "JRRRRRRRRRRRRRRJ",
        ] : [
            "OOYYYYOOYYYYOOYY",
            "ORROOOORROOOOORR",
            "ORRRRRRRRRRRRROO",
            "ROOORRRROOORRRRO",
            "RRROORRRRRROORRR",
            "RRRRRRROORRRRRRR",
            "ROORRRRRRRROORRR",
            "JRRRRRRRRRRRRRRJ",
        ]
        return texture("lava-\(f)", map: map, palette: basePalette)
    }

    /// Bumper spring; frame 0 compressed, frame 1 extended.
    static func spring(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            ".RRRRRRRRRRRR.",
            "RWWRRRRRRRRRRR",
            "RRRRRRRRRRRRRR",
            "...SSSSSSSS...",
            "..S..S..S..S..",
            "...SSSSSSSS...",
            ".YYYYYYYYYYYY.",
            "YYKKYYYYYYKKYY",
            ".YYYYYYYYYYYY.",
        ] : [
            ".RRRRRRRRRRRR.",
            "RWWRRRRRRRRRRR",
            "RRRRRRRRRRRRRR",
            "....SSSSSS....",
            "...S......S...",
            "....SSSSSS....",
            "...S......S...",
            "....SSSSSS....",
            ".YYYYYYYYYYYY.",
            "YYKKYYYYYYKKYY",
            ".YYYYYYYYYYYY.",
        ]
        return texture("spring-\(f)", map: map, palette: basePalette)
    }

    /// Casino slot machine; frame 1 spins the reels / flashes the lights.
    static func slotMachine(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let lights = f == 0 ? "YRYRYRYRYRYRYR" : "RYRYRYRYRYRYRY"
        let reels = f == 0
            ? ["KWWWKWWWKWWWK", "KWRRKWRRKWRRK", "KWWWKWWWKWWWK"]
            : ["KWWWKWWWKWWWK", "KWYYKWCCKWMMK", "KWWWKWWWKWWWK"]
        let map = [
            "......YY......",
            ".....YRRY.....",
            "....KKKKKK....",
            "...KPPPPPPK...",
            "..KPPYYYYPPK..",
            ".." + lights + "..",
            "..K" + reels[0] + "K..",
            "..K" + reels[1] + "K.S",
            "..K" + reels[2] + "K.S",
            "..KPPPPPPPPPKR",
            "..KPPKYYYKPPK.",
            "..KPPPPPPPPPK.",
            ".KKPPPPPPPPPKK",
            ".KSSKSSSSKSSK.",
            "KK..KKKKKK..KK",
        ]
        return texture("slot-machine-\(f)", map: map, palette: basePalette)
    }

    /// Devil statue shrine; frame 1 = eyes/mouth lit (deal offered).
    static func devilStatue(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let eye = f == 1 ? "R" : "K"
        let map = [
            ".KK..........KK.",
            "KQQK..KKKK..KQQK",
            "KQQQKKQQQQKKQQQK",
            ".KQQQQQQQQQQQQK.",
            "..KQ\(eye)QQQQQQ\(eye)QK..",
            "..KQQQQKKQQQQK..",
            "...KQWKWWKWQK...",
            "....KQQQQQQK....",
            ".KK.KQQQQQQK.KK.",
            "KQQKKQQQQQQKKQQK",
            "KQQK.KQQQQK.KQQK",
            ".KK..KQQQQK..KK.",
            ".....KQQQQK.....",
            "...KKQQQQQQKK...",
            "..KSSSSSSSSSSK..",
            ".KSSKSSSSSSKSSK.",
            "KKKKKKKKKKKKKKKK",
        ]
        return texture("devil-statue-\(f)", map: map, palette: basePalette)
    }

    /// Challenge-room flag; frame 1 waves the banner.
    static func challengeFlag(frame: Int = 0) -> SKTexture {
        let f = ((frame % 2) + 2) % 2
        let map = f == 0 ? [
            ".YY...........",
            ".YAYRRRRRRRR..",
            ".A.RWWRRRRRRR.",
            ".A.RWKWWKRRR..",
            ".A.RWWWWRRRR..",
            ".A.RRWWRRRR...",
            ".A.RRRRRRR....",
            ".A............",
            ".A............",
            ".A............",
            ".A............",
            "AAA...........",
            "SSSSS.........",
        ] : [
            ".YY...........",
            ".YAYRRRRRR....",
            ".A.RWWRRRRRRR.",
            ".A.RWKWWKRRRRR",
            ".A.RWWWWRRRR..",
            ".A.RRWWRRR....",
            ".A.RRRRR......",
            ".A............",
            ".A............",
            ".A............",
            ".A............",
            "AAA...........",
            "SSSSS.........",
        ]
        return texture("challenge-flag-\(f)", map: map, palette: basePalette)
    }

    /// String-id dispatcher for the props above (unknown id -> barrel).
    static func prop(_ id: String, frame: Int = 0) -> SKTexture {
        switch id.lowercased() {
        case "crown", "elite", "elitecrown": return eliteCrown(frame: frame)
        case "chao", "familiar": return chao(frame: frame)
        case "spikes", "spike": return spikes(frame: frame)
        case "lava": return lava(frame: frame)
        case "spring": return spring(frame: frame)
        case "slot", "slotmachine", "slots": return slotMachine(frame: frame)
        case "devil", "devilstatue", "statue": return devilStatue(frame: frame)
        case "flag", "challengeflag", "challenge": return challengeFlag(frame: frame)
        default: return barrel(frame: frame)
        }
    }

    static func itemIcon(_ id: String) -> SKTexture {
        let maps: [String: [String]] = [
            "power": ["....YY....", "...YYY....", "..YYY.....", ".YYYYYY...", "....YYY...", "...YYY....", "..YY......", "..Y......."],
            "rapid": ["..YYYYYY..", ".Y......Y.", "Y..YYYY..Y", "Y.Y....Y.Y", "Y.Y....Y.Y", "Y..YYYY..Y", ".Y......Y.", "..YYYYYY.."],
            "speed": ["..CC......", ".CCCC..CC.", "CCCCCCCCCC", ".CCCC..CC.", "..CC......", "..CC......", ".CCCC..CC.", "CCCCCCCCCC"],
            "twin": ["..YY..YY..", ".Y..YY..Y.", "Y....Y...Y", ".Y..YY..Y.", "..YY..YY.."],
            "pierce": ["....CC....", "...CCCC...", "..CCWWCC..", ".CCWWWWCC.", "..CCCCCC..", "...CCCC...", "....CC...."],
            "homing": ["....EE....", "...EEEE...", ".EEEWWEEE.", "EEEWWWWEEE", ".EEEWWEEE.", "...EEEE...", "....EE...."],
            "heart": [".RRR...RRR.", "RWWRR.RRRRR", "RWRRRRRRRRR", ".RRRRRRRRR.", "..RRRRRRR..", "...RRRRR...", "....RRR....", ".....R....."],
            "magnet": [".RRR..RRR.", "RWWRRRWWRR", "RR....RR..", "RR....RR..", "RR....RR..", ".RR..RR...", "..RRRR...."],
            "shield": ["...CCCC...", ".CC....CC.", "C..CCCC..C", "C.C....C.C", "C.C....C.C", ".CC....CC.", "...CCCC..."],
            "big": ["...YYYY...", ".YYWWWWYY.", "YWYYYYYYWY", "YYYYYYYYYY", "YYYYYYYYYY", "YWYYYYYYWY", ".YYWWWWYY.", "...YYYY..."],
            "dash": ["..CC..CC..", ".CCC.CCC..", "CCCC.CCCC.", ".CCC.CCC..", "..CC..CC.."],
            "luck": ["....YY....", "...YWWY...", "...YWWY...", "..YYYYYY..", ".YYYYYYYY.", ".YYYYYYYY.", "..YYYYYY..", "....YY...."],
            "bounce": ["..CC......", ".C..C.....", "C....CC...", ".....C..C.", "....C....C", "...CC.....", "..C......."],
            "orbit": ["....YY....", ".Y......Y.", "Y..BBBB..Y", "Y.BWWWWB.Y", "Y..BBBB..Y", ".Y......Y.", "....YY...."],
            "vamp": [".WW....WW.", "WWWW..WWWW", "WWWWWWWWWW", ".WWWWWWWW.", "..W.WW.W..", "..W....W..", "...W..W..."],
            "glass": ["....CC....", "...CWWC...", "..CW..WC..", ".C......C.", "..C....C..", "...CCCC...", "....CC...."],
            "boots": ["...RRR....", "..RWWRR...", "..RRRRRRR.", "..RRRRRRRR", ".RRRRRRRRR", "RRRRRRRRRR"],
            "echo": ["....YY....", "...Y..Y...", "..Y....Y..", ".Y..YY..Y.", ".Y.Y..Y.Y.", "..Y....Y..", "...YYYY..."],
            // --- New item icons ---
            "crit": ["....RR....", "...RWWRR..", "..RWWRRR..", ".RRRRRRR..", "RRRRRR....", ".RRRR.....", "..RR.RR...", ".RR...RR.."],
            "chain": [".YY....YY.", "Y..Y..Y..Y", "Y...YY...Y", ".Y.Y..Y.Y.", "..YY..YY..", ".Y.Y..Y.Y.", "Y...YY...Y", "Y..Y..Y..Y"],
            "frost": ["....II....", "I...II...I", ".I..II..I.", "..IIIIII..", "IIIIWWIIII", "..IIIIII..", ".I..II..I.", "I...II...I"],
            "ember": ["....OO....", "...OWWO...", "...OWWO...", "..OOOOOO..", ".OORRRROO.", ".ORYYYYRO.", "..ORRRRO..", "...OOOO..."],
            "sniper": ["....KK....", "..KK..KK..", ".K..KK..K.", "K...KK...K", "KKKKRRKKKK", "K...KK...K", ".K..KK..K.", "..KK..KK.."],
            "regen": ["....GG....", "....GG....", "..GGGGGG..", ".GGWWWWGG.", ".GGWWWWGG.", "..GGGGGG..", "....GG....", "....GG...."],
            "armor": ["..SSSSSS..", ".SWSSSSWS.", "SSSSSSSSSS", "SSSKKKKSSS", "SSSSSSSSSS", ".SSSSSSSS.", "..SSSSSS..", "...SSSS..."],
            "greed": ["...YYYY...", ".YYWWWWYY.", "YWYKKKKYWY", "YYKYYYYKYY", "YYKYYYYKYY", "YWYKKKKYWY", ".YYWWWWYY.", "...YYYY..."],
            "bombbag": [".....YY...", "....Y.....", "...HHHH...", "..HKKKKH..", ".HKWWKKKH.", "HKWKKKKKKH", "HKKKKKKKKH", ".HKKKKKKH.", "..HHHHHH.."],
            "keyring": [".YY....YY.", "YWY....YWY", "Y.Y....Y.Y", ".YY....YY.", "..Y.YY.Y..", "...Y..Y...", "..YY..YY..", ".........."],
            "chao": ["....YY....", "...YWWY...", "....BB....", "..BBBBBB..", ".BWWBBWWB.", ".BWKBBKWB.", "..BTTTTB..", "...BBBB..."],
            "supercharge": ["...YYYY...", "..YWWWWY..", ".YWYYYYWY.", "YYYYYYYYYY", ".YYYYYYYY.", "..YYYYYY..", ".YY.YY.YY.", "YY..YY..YY"],
        ]
        return texture("item-\(id)", map: maps[id] ?? maps["power"]!, palette: basePalette)
    }
    static func sprite(_ tex: SKTexture, size: CGSize) -> SKSpriteNode {
        let s = SKSpriteNode(texture: tex, size: size)
        s.texture?.filteringMode = .nearest
        return s
    }
}
