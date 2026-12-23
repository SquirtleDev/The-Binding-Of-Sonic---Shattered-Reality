# Sonic: Shattered Reality

A full playable Sonic-themed, Binding-of-Isaac-style story roguelike for iOS.

**Migrated off Godot.** The game is now native Swift + SpriteKit (Apple frameworks only — no game-engine license, no third-party dependencies, no copyrighted assets; all art is original Sega Genesis-style 16-bit pixel sprites drawn in code).

## The game

- **Story:** 3 chapters (Green Shatter → Clockwork Ruin → The Void Egg), 3 floors each, story cards, chapter unlocks, final boss and ending.
- **Procedural floors:** random-walk room layouts every run — start, combat, treasure (key-locked), shop, and boss rooms, with a minimap.
- **Combat:** twin-stick ring shooting, invincible spin dash, bombs, destructible blocks.
- **Enemies:** chasers, shooters, dashers, splitters (+minis), orbiters, tanks, turrets, weavers, bombers, healers, and a boss per floor with radial bullet patterns, summons, and an enrage phase.
- **Items:** 18 stacking passives (damage, fire rate, multishot, pierce, homing, magnet, bubble shield, heart containers, luck…) from treasure rooms, shops (gold rings), and boss drops.
- **Pickups:** rings (currency), hearts, keys, bombs.
- **Controls:** dual virtual thumbsticks + DASH/BOMB buttons, or a Bluetooth controller (sticks, A = dash, B/X = bomb, Menu = pause).
- **Secret rooms:** bomb a wall touching 3+ rooms.
- **Audio:** procedural chiptune SFX + per-chapter music loop, synthesized live (mute on title/pause).
- **Juice:** screen shake, hitstop, floating damage numbers, boss health bar + intro, low-HP vignette pulse.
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
