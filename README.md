# Sonic: Shattered Reality

A full playable Sonic-themed, Binding-of-Isaac-style story roguelike for iOS.

**Migrated off Godot.** The game is now native Swift + SpriteKit (Apple frameworks only — no game-engine license, no third-party dependencies, no copyrighted assets; all art is original Sega Genesis-style 16-bit pixel sprites drawn in code).

## The game

- **Story:** 3 chapters (Green Shatter → Clockwork Ruin → The Void Egg), 3 floors each, story cards, chapter unlocks, final boss and ending.
- **Procedural floors:** random-walk room layouts every run — start, combat, treasure (key-locked, choose 1 of 2), shop (+reroll), challenge (2 waves), devil deal (item for a heart), arcade (ring slot machine), secret, and boss rooms, with a minimap.
- **Combat:** twin-stick ring shooting, invincible spin dash, bombs, destructible blocks, explosive barrels, spikes/lava hazards, springs, and a kill-charged **Chaos Blast** special (✪ button / controller Y).
- **Enemies:** 17 types — chasers, shooters, dashers, splitters (+minis), orbiters, tanks, turrets, weavers, bombers, healers, snipers, lancers, spawners, phantoms, triads, wardens — plus crowned **elites** with guaranteed item drops, and 9 named floor bosses (radial/spiral/bullet-wall/charge patterns, summons, enrage).
- **Items:** 30 stacking passives (damage, fire rate, multishot, pierce, homing, magnet, shield, crits, chain lightning, frost slow, burn, sniper shots, regen, armor, greed, bomb bag, master keyring, Chao familiar, super capacitor…) from treasure, shops, devil deals, challenge rooms, elites, arcade jackpots, and boss drops.
- **Characters:** Sonic (balanced), Tails (fast/lucky/fragile), Knuckles (tank, brutal dash), Shadow (crits, fast dash) — each with own Genesis sprite + spin ball.
- **Modes/meta:** Normal/Hard difficulty, seeded Daily Run, collection log (30 items), 12 achievements, total-kill stats, settings (sound, music volume, screen shake, damage numbers).
- **Pickups:** rings (currency), hearts, keys, bombs.
- **Controls:** dual virtual thumbsticks + DASH/BOMB buttons, or a Bluetooth controller (sticks, A = dash, B/X = bomb, Menu = pause).
- **Secret rooms:** bomb a wall touching 3+ rooms.
- **Audio:** procedural chiptune SFX (crit/chain/freeze/special/slot/devil…) + title/shop/boss/per-chapter music loops, synthesized live.
- **Juice:** screen shake, hitstop, floating damage numbers, boss health bar + intro, room-transition fades, spawn-ins, elite crowns, low-HP vignette pulse, 4-frame run cycles, hurt/death sprites.
- **Save:** run auto-saves (Continue on title), plus persistent chapter unlocks, wins, best floor, run count.

## Build

GitHub Actions (`.github/workflows/build.yml`) builds an **unsigned IPA** on `macos-15` with XcodeGen and publishes it as a `build-N` release. Sign it with your own method before installing.

- Bundle ID: `com.squirtle.sonicshattered`
- Landscape, iOS 15+

## Layout

- `SonicShattered/App.swift` — app entry + SpriteKit view
- `SonicShattered/GameScene.swift` — game loop, rooms, combat, enemies, bosses, HUD, input
- `SonicShattered/Models.swift` — RNG, items, save data, story text
- `SonicShattered/PixelArt.swift` — procedural Genesis pixel sprites
- `SonicShattered/Audio.swift` — procedural chiptune SFX/music
- `web/` — playable web mirror (same sim core): open `web/index.html`, WASD + arrows/mouse
- `playtest/` — headless bot that actually plays the game (`node playtest/bot.js`), screenshots via `playtest/screenshots.py`
- `art/` — key art, covers, icon, store screenshots
- `project.yml` — XcodeGen project definition
