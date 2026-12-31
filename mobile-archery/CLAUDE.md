# MobileArchery

3D archery game for Android and iOS, **portrait only**. Godot 4.8, GDScript, Mobile renderer.

Main reference: the archery minigame in Wii Sports Resort. A stationary player shoots arrows at a target and is rewarded for accuracy. Keep it simple. Planned: upgrade pickups, curved shots, hidden targets.

## Working rules
- **Gameplay decisions are the user's.** Ask before choosing or changing anything the player would notice: controls, scoring, rewards, upgrades, difficulty, aim/arrow feel, level content. The reference game shows the direction; it is not approval to copy a feature. Pure implementation choices are yours.
- **Get context before planning or coding.** Read the scripts, scenes and resources involved, what uses them, and any relevant file in `documentation/`. If something is still unclear, ask instead of assuming.

## Arrow simulation
- Everything that affects the result is simulated in our own code: flight, drop, curve, hit detection and target movement. No physics engine, which also means no raycasts, `Area3D` or collision callbacks. Surfaces an arrow can hit are described by our own math shapes.
- Detection must be exact: solve for the hit point along the segment between the previous and new arrow positions, relative to the target's own movement in that step. Never test only the end position. If several surfaces are crossed, the earliest hit wins.
- The simulation decides the outcome of a hit:
  - **Lodge:** the arrow sticks into the surface, at a depth based on its speed.
  - **Glance:** it hits a "hard" surface at up to 45° and bounces off like a mirror. An arrow of normal weight keeps 90% of its speed when it skims and 60% at 45°, a heavy one more and a light one less. It flies on without its spin and curve. It can still hit a target for the normal points; ricochets are an intended skill shot.
  - **Break:** it hits a "hard" surface steeper than that and snaps. The shot is a miss. Too slow to bounce or break (below 5 m/s), it drops down whole. `ArrowDebris` shows the pieces.
  - **Sink:** it hits a liquid, splashes and disappears. The shot is a miss.
- Hardness, angle limits and depth are exported surface data (`SurfaceData`). Rock models and ground that shows rock or pebbles are hard. Wood, grass, dirt and targets are soft.
- A flight only ends at a hit, or when the arrow leaves the `bounds` of the `ArrowSystem`. Set those for every level.
- **Curve** is set by the pull angle at release: pull left and the arrow spins and curves left, same for right. It is a constant sideways acceleration, and the bend is the same at any draw strength. In-flight steering was an earlier idea and isn't built; ask before adding it.
- Rigidbodies are cosmetic only: coins, broken pieces and unimportant props. They never feed back into the simulation or score. They land on every `ArrowSurface` that has a `SurfaceBody` below it.

## Time and determinism
- The game is lightly competitive: the same shot in the same conditions must always give the same result, at any frame rate or game speed.
- One simulation clock owns gameplay time and can be paused, slowed or sped up to any value. It advances in fixed-size steps; speed changes how many steps run, never their size. Everything in gameplay uses this clock.
- **Skipping never cuts anything out, except the replay.** A tap speeds up the part that is showing, and the next part starts at normal speed again. For a shot, `ShotCamera` does that with the clock's `boost`, which multiplies its `speed`, so results stay the same. The results screen and `XpFinale` speed up their own tweens. Read the clock with `get_speed()`, not `speed`, or the boost is missed. A tap during the replay ends it at once, because the shot is already scored by then.
- Don't use `Engine.time_scale` for this: it changes the `_physics_process` delta, and so the results. Match cosmetic physics and effects to the clock separately.
- Interpolate visuals between steps so slow motion stays smooth.
- Capture aim, power and curve strength once, at release. They are stored in `ShotData`, which fully defines a shot. Any input added during flight must be sampled once per simulation step and stored with that step. Gameplay randomness comes from a seeded `RandomNumberGenerator`, never global `randf()`.

## Scoring
- Like Wii Sports Resort: a target has 10 equally wide concentric colored zones, worth 10 points in the center down to 1 in the outermost, which includes the rounded rim. Not hitting a target is a "miss".
- The **special target** (`scenes/special_target.tscn`) is half the size of the main one, in shades of green with only 3 zones worth 25, 20 and 15. The thin gold outline around them is worth 50. Each `ShootingSpot` can have them next to its main target: a `TargetMarker` with a `Kind` to pick. They are meant to be concealed, so they keep no lane free of plants. See `documentation/targets.md`.
- Score comes from the simulated hit point's distance to the target center. Zone sizes, colors and points are exported data. The number of zones is set twice, as `ring_points` on the `Target` and as `ring_count` in its material. So is `outline_width`.
- **Tricks** multiply the points of a hit, and with that also its gold, gems and XP. A ricochet gives ×3, and every further bounce adds 2 (×5, ×7). Spin gives ×2, but only if the curve moved the arrow sideways by at least the width of the target, so that it would have missed without it. A shot that does both gets both.
- `TrickRules` turns an arrow that landed into a `ShotScore`. The numbers are in `resources/tricks/`.

## Sets and stages
- A **stage** is one location with one main target, maybe special ones, and 3 shots. A **set** is 3 stages played in a row, with the results screen after each one. The last also shows the total of the set.
- Finishing a set, with any score, unlocks the next one. `SetProgress` saves that on the device. Arrows in the menu look through all sets, but a locked one can't be played.
- `CloudCover` hides every change of place: between sets in the menu, between stages, and back to the menu. Change things only on its `covered` signal.

## Rewards
- Everything is earned and saved right away. What the results screen shows only catches up with it, so nothing is lost by skipping or leaving.
- **Gold:** a shot pays one coin per point, but the most valuable gems that fit come first: emerald 10, sapphire 20, ruby 40, topaz 100. A shot that pays gems gets a flash and a vibration. Tricks slam in one by one and multiply the points before they are paid. Pieces burst out of the arrow and are caught in the air by the bag (`CurrencySpray`, `CurrencyCollector`, `WalletDisplay`).
- **Counting:** the results screen counts the shots at the main target first. Then the `ResultsCamera` jumps to each special target that was hit and counts the shots there, with the same swing. It starts at the special target if the main one wasn't hit. Misses are counted at the first target that is shown. The swing gets smaller where something solid is in the way.
- **XP:** after the last stage of a set, `XpFinale` streams it into a bar. A new level bursts out of the bar, and a new rank gets the whole screen (`RankReveal`). It stays under about 4 seconds, and every tap speeds up one part.
- **Sounds:** short, warm hits in G major, never sparkly or glittering. `tools/sounds/reward_sounds.py` makes them.
- No random rewards.

## Menu and settings
- The menu (`PreviewScreen`) has three pages with a tab for each at the bottom: Shop (still empty), Levels and Equipment. `MenuTabs` slides between them and always starts on Levels. The profile and the balance stay on top of every page.
- **Equipment:** the player always has one bow, one kind of arrows and one quiver equipped. Every item is an `EquipmentItem` in `resources/equipment/`, listed in the `Equipment` node of the main scene, which also saves what is equipped. Everything is unlocked for now, and there is only one quiver.
- **Bows** are `BowItem`s. Each has its own `BowStats` and a `BowModel` scene from `scenes/bows/`. They differ in arrow speed, in how far the finger pulls for a full draw, and in how far a full curve bends. These are trade-offs: no bow is better at everything, so that scores stay comparable. Every bow bends enough for the spin trick at the closest stage (at least 1.2 m over 10 m). The `BowStatsPanel` shows the numbers of the equipped bow. `models/source/bows.py` builds the models and prints what their scenes need.
- **Arrows** are `ArrowItem`s. Each has `ArrowStats`, which is only its weight, an `ArrowLook` and a picture for the quiver. Light arrows are faster but lose more speed in a glance, heavy ones are slower but keep more of it. Weight never changes the curve, so that every bow can still do the spin trick. The Basic Arrows (26 g) are the normal weight: with them a bow shoots at exactly its own speed. The `ArrowStatsPanel` shows the numbers of the equipped arrows.
- An `ArrowLook` holds the materials of the tip, shaft and vanes. It replaces the materials of the arrow models by their names, so new arrows need no new model, and those names in `models/source/arrow.py` have to stay. Arrows in flight, on the bow and in pieces all get it.
- Top left is the `PlayerProfile`: level, rank and XP. Tapping it opens the `SettingsScreen`. Every completed set gives XP, also when it is played again: a fixed amount plus some for every point. There are 10 levels, with a new rank at level 5 and at level 10. Top right is the `Wallet` balance. Gold and gems share that one balance: gems are only worth more.
- Tapping the quiver during a round opens the `QuickMenu`, which pauses the `SimulationClock`. Its options are the children of a `RadialFan`, which spreads them to the top right of the quiver. "Exit" goes back to the menu, and the set has to be started over.
- `GameSettings` holds the volumes and the shot preview, and saves them on the device.
- Every sound player needs its `bus` set to `SFX` or `Music`, or the volume settings don't reach it.

## Controls
- **Draw:** hold on the screen to engage the bow, pull back, let go to shoot. Pull distance sets strength, and the bow decides how far a full draw is. Pull angle sets curve: straight down is none, 80° to either side is full. The pull is clamped to that fan, so it never goes above the first touch. Letting go below 5% of a full draw cancels the shot. A finger that draws is followed all over the screen, before any button gets to see it.
- **Draw feedback:** a circle marks the 5% deadzone around the first touch. A line runs from it to the finger, going white, yellow, then red with strength.
- **Shot preview:** a testing aid, called "Aim debugger" in the settings. Off by default, and not available in a release export. While drawing past the deadzone, `ShotPreview` shows a faint line along the arrow's path and a dot where it lands, hollow if it would miss. The path comes from `ArrowSystem.predict()`, which must keep sharing its step math and hit tests (`ArrowHit`) with real arrows. It includes glances, but only the first 2 seconds of flight, to stay cheap.
- **Aim:** the gyroscope steers the aim, and only while the bow is engaged. Read it with `Input.get_gyroscope()` (rad/s, so scale by delta). `Input.get_gravity()` says which way is up, so that turning around counts in full however the phone is held. The player can turn all the way around, and look 45° up or down.
- **Crosshair:** while the bow is engaged, an open ring shows where the bow points, always in the middle of the screen. It is a hint and never the point of impact: drop, spin and the exact middle are left to the player. It tightens with draw strength, leans and gets thicker toward the spin, and breathes so that its edge can't be used for measuring. `Crosshair` decides all of that, and a `CrosshairStyle` (`resources/crosshairs/`) only the look, because crosshairs will become cosmetics. No style may draw anything in the middle or aim better than another.
- The camera is next to the bow, so arrows cross the middle of the screen at one distance only. The player's `aim_target` keeps that at the target. Set it in every level, or shots drift sideways.
- **Camera:** over the right shoulder while aiming, zooming in with draw strength (`DrawZoom`). On every shot, `ShotCamera` chases the arrow for its whole flight, glances included, zooms in where it ends, then returns. After the last shot of a stage it doesn't return: the `ResultsCamera` takes over from there. A tap speeds up the flight or the view of where it ended, and skips the replay. It stays out of the ground and rocks listed in its `solids`. The bow can't be drawn until it's back.
- **Replay:** after a hit shows its score, `ShotReplay` plays the whole shot from in front and to the left of the target. It looks back at the player for the release, follows the arrow, and slows down as the arrow nears the target. A tap cuts straight to the player's next shot, or to the results after the last shot of a stage. It plays back the arrow's `ShotRecording` and never touches the simulation; moving targets will need recording too.
- Each aim input is an `AimSource` under the player's `AimPivot`. Desktop has no gyro, so testing uses the arrow keys, with the mouse acting as a finger. Confirm gyro behaviour on a real device.

## Code
- Composition over inheritance: small, single-purpose component nodes that can be reused and removed independently. Signals go up, calls go down. No hard-coded paths into other scenes.
- Every tunable value is a typed `@export` with a sensible default, using `@export_range` (with units) and `@export_group` where useful. No magic numbers. Use custom `Resource`s for data shared between objects, such as arrow, target or upgrade stats.
- Static typing everywhere.
- Write the default of an exported packed array as `PackedInt32Array([1, 2])`, never as `[1, 2]`. With a plain list, exported builds lose the values that scenes set, without any error. Desktop runs don't show it.
- Efficient on phones: no allocations, node lookups or `load()` in per-frame code; cache references; turn off processing when idle; pool objects that spawn often, such as arrows and debris.
- Stable: handle missing exports, freed nodes, app pause/resume and varying frame rates. Use `push_error`/`push_warning` for bad setup instead of failing silently.
- UI must adapt to different portrait aspect ratios and safe areas (notches).

## Project
- Shot flow: `DrawInput` -> `Player` -> `ArrowSystem` (runs on `SimulationClock`) -> `ArrowHit` -> `ArrowSurface` -> `Target` score. New hittable shapes extend `ArrowSurface` and override `_cast_local()`.
- Game flow: `Main` runs the menu, the stages of a set and the clouds. `Level` shows a stage and runs its `ShotRound`.
- Levels: `Spots` holds the places to shoot from; picking one moves the player and target. `Sets` groups them into `StageSet`s. Rocks and wood are `HullMesh`es hit through a `HullSurface`, ground and water are `HeightfieldMesh`es. See `documentation/level_building.md`.
- Folders: `scenes/`, `scripts/`, `resources/` (shared stats), `shaders/`, `materials/`, `textures/`, `documentation/`. Files are `snake_case`, classes `PascalCase`.
- `addons/godot_ai` is third-party: don't edit it. Its `godot-ai` MCP tools control the open editor; use them for scene edits, running the game and reading logs.
- After changes, run the game and check the logs for errors before calling it done. Say what still needs testing on a device.
