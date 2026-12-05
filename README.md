# Voxel Swarm

A voxel auto-shooter (Vampire Survivors-like) for iOS 17+, built with SwiftUI + RealityKit.
Move with a floating joystick; weapons fire on their own. Survive 5 minutes: a mini-boss arrives at 2:30, the Voxel Titan at 5:00.

## Run it

Requires Xcode 15+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen generate
open VoxelSwarm.xcodeproj   # pick an iPhone simulator (or your device + team) and Run
```

Every CI run also uploads a ready-built simulator app (`VoxelSwarm-simulator-app`). To try it without building:
unzip it, boot a simulator, then `xcrun simctl install booted VoxelSwarm.app && xcrun simctl launch booted dev.benih.voxelswarm`.

## Layout

| Path | What |
| --- | --- |
| `Packages/SwarmCore` | Pure-Swift simulation (no rendering): pooled entities, spatial hash collisions, waves, bosses, weapons, upgrades. Compiled into the app and unit-tested on Linux/macOS (`swift test`). |
| `Sources/Rendering` | RealityKit: merged voxel meshes, arena, pooled entities synced from the simulation each frame, camera follow + shake. |
| `Sources/Core` | `GameSession` (sim ↔ SwiftUI bridge, low-frequency `@Published` state only), local profile persistence, ad/IAP seams. |
| `Sources/UI` | Lobby, shop, HUD, joystick, level-up cards, revive and game-over overlays. |

## MVP content

- Characters: Bit (blaster, free), Dash (orbital cubes, 1,500 gold), Brick (mortar, 3,000 gold).
- Weapons: Voxel Blaster, Orbital Cubes, Mortar Block (5 levels each). Passives: Speed Boots, Magnet Core, Fire Rate Chip.
- Enemies: Chaser, Runner, Tank, Cube Brute mini-boss, Voxel Titan final boss (bullet patterns).
- Meta: gold from runs buys permanent upgrades (Vitality, Power, Magnetism, Greed).

## Monetization (stubbed)

Rewarded ads (reroll cards, revive + shockwave, double gold) go through `RewardedAdService`; IAPs (starter pack, permanent 2x gold, gold packs) through `PurchaseService`.
The test build uses simulated implementations; plug AdMob + UMP and RevenueCat/StoreKit 2 into those protocols.
