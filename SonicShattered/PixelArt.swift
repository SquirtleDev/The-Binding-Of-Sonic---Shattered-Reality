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

    // Blue hedgehog hero, two run frames (legs/shoes swap, spikes bounce).
    static func player(frame: Int) -> SKTexture {
        let legsA = [
            ".....RR....RR...",
            "....RWWRR.RWWRR..",
            "...RRRRR..RRRRR..",
        ]
        let legsB = [
            "....RR......RR..",
            "...RWWRR...RWWRR.",
            "..RRRRR.....RRRR.",
        ]
        let map = [
            "....DD......DD....",
            "...DBBD....DBBD...",
            "..DBBBD..DBBBD....",
            ".DBBBBBBBBBBBD....",
            "DBBBBBBBBBBBBBD...",
            "DBBWWBBBBBWWBBD...",
            ".DBWKBBBBBKWBD....",
            "..DBBBBBBBBBD.....",
            "...DTTTTTTTD......",
            "..DTTKTTTTTTD.....",
            "...DTTTTTTD.......",
            "....BBBBBB........",
            "...BB.TT.BB.......",
        ] + (frame == 0 ? legsA : legsB)
        return texture("player\(frame)", map: map, palette: basePalette)
    }

    // Robot enemy, body color swapped per kind, two frames (antenna/feet).
    static func enemy(kind: String, frame: Int) -> SKTexture {
        let body: UIColor
        switch kind {
        case "shooter": body = basePalette["P"]!
        case "dasher": body = basePalette["O"]!
        case "tank": body = UIColor(red: 0.32, green: 0.34, blue: 0.40, alpha: 1)
        case "splitter", "mini": body = basePalette["G"]!
        case "orbiter": body = basePalette["C"]!
        default: body = basePalette["R"]!
        }
        var palette = basePalette; palette["X"] = body
        let antenna = frame == 0 ? ".......YY......." : "......Y..Y......"
        let feet = frame == 0 ? ["...SS......SS...", "..SSSS....SSSS.."] : ["....SS....SS....", "...SSSS..SSSS..."]
        let map = [
            antenna,
            ".......SS.......",
            "....SSSSSSSS....",
            "..SSXXXXXXXXSS..",
            ".SXXXXXXXXXXXXS.",
            ".XXYYXXXXXXYYXX.",
            ".XXYKXXXXXXKYXX.",
            ".XXXXXXXXXXXXXX.",
            "..XXXKKKKKKXXX..",
            "..XXKXKXXKXKXX..",
            "...XXXXXXXXXX...",
            "..SXXXXXXXXXXS..",
            "..SS.XXXXXX.SS..",
            ".....XXXXXX.....",
        ] + feet
        return texture("enemy-\(kind)-\(frame)", map: map, palette: palette)
    }

    static func boss(frame: Int) -> SKTexture {
        let crown = frame == 0
            ? ["..M....M....M....M..", ".MMM..MMM..MMM..MMM."]
            : [".MMM..MMM..MMM..MMM.", "..M....M....M....M.."]
        let map = crown + [
            "..PPPPPPPPPPPPPPPP..",
            ".PPPPPPPPPPPPPPPPPP.",
            "PPYYPPPPPPPPPPPPYYPP",
            "PPYKPPPPPPPPPPPPKYPP",
            "PPPPPPPPPPPPPPPPPPPP",
            ".PPPPKKKKKKKKKKPPPP.",
            ".PPPKWKWKWKWKWKPPPP.",
            "..PPKKKKKKKKKKKKPP..",
            "...PPPPPPPPPPPPPP...",
            "..SPPPPPPPPPPPPPPS..",
            ".SS.PPPPPPPPPPPP.SS.",
            ".SS..PPPPPPPPPP..SS.",
            "......PPPPPPPP......",
            ".....SSS....SSS.....",
            "....SSSSS..SSSSS....",
        ]
        return texture("boss\(frame)", map: map, palette: basePalette)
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
        ]
        return texture("item-\(id)", map: maps[id] ?? maps["power"]!, palette: basePalette)
    }
    static func sprite(_ tex: SKTexture, size: CGSize) -> SKSpriteNode {
        let s = SKSpriteNode(texture: tex, size: size)
        s.texture?.filteringMode = .nearest
        return s
    }
}
