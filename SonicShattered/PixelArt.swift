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
    ]


    // Genesis-style blue hedgehog hero: big head spikes, tan belly/arms,
    // white gloves, red shoes with white stripe. Two run frames + spin ball.
    static func player(frame: Int) -> SKTexture {
        let legsA = [
            "......TT....TT..........",
            ".....WW......WW.........",
            "....RRRR....RRRR........",
            "...RWWRRR..RWWRRR.......",
            "..RRRRRR....RRRRRR......",
        ]
        let legsB = [
            ".......TTTT.............",
            "......WW..WW............",
            ".....RRRR..RRRR.........",
            "....RWWRRRRWWRRR........",
            "...RRRRR....RRRR........",
        ]
        let arm = frame == 0 ? "..TTBBBBBBBBBBTT...." : "...TBBBBBBBBBBT....."
        let map = [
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
            "......BBBBBBBB..........",
            arm,
            "....WW.TTTTTT.WW........",
            ".......TTTTTT...........",
            ".......BBBBBB...........",
        ] + (frame == 0 ? legsA : legsB)
        return texture("gen-player\(frame)", map: map, palette: basePalette)
    }
    static func spin(frame: Int) -> SKTexture {
        let map = frame == 0 ? [
            ".....DDDDDD.....",
            "...DDBBBBBBDD...",
            "..DBBWWBBBBBBD..",
            ".DBWBBBBBBBBBBD.",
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
            "..DBBBBBBBWWBD..",
            ".DBBBBBBBBBBWBD.",
            ".BBBBBBDDBBBBBB.",
            "BBBBBBDDDDBBBBBB",
            "BBBBBDDDDBBBBBBB",
            ".BBBBDDBBBBBBBD.",
            ".DBBBBBBBBBBBD..",
            "..DBBBBBBBBBD...",
            "...DDBBBBBBDD...",
            ".....DDDDDD.....",
        ]
        return texture("gen-spin\(frame)", map: map, palette: basePalette)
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
                frame == 0 ? ".WWWW......WWWW." : "..WW........WW..",
                frame == 0 ? "WWCCWW....WWCCWW" : ".WCCW......WCCW.",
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
        ]
        var map = maps[kind] ?? maps["chaser"]!
        if frame == 1 && kind != "dasher" {
            map.append("...K.K....K.K...")
        } else if kind != "dasher" {
            map.append("....K......K....")
        }
        return texture("gen-enemy-\(kind)-\(frame)", map: map, palette: basePalette)
    }


    // Egg-mech boss: dome cockpit, claw arms, thruster base.
    static func boss(frame: Int) -> SKTexture {
        let thruster = frame == 0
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
        return texture("gen-boss\(frame)", map: map, palette: basePalette)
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
        ]
        return texture("item-\(id)", map: maps[id] ?? maps["power"]!, palette: basePalette)
    }
    static func sprite(_ tex: SKTexture, size: CGSize) -> SKSpriteNode {
        let s = SKSpriteNode(texture: tex, size: size)
        s.texture?.filteringMode = .nearest
        return s
    }
}
