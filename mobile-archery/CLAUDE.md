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
  - **Glance:** it hits a "hard" surface at an angle and deflects. It stays in the simulation and can still hit a target and score; ricochets are an intended skill shot.
  - **Break:** it hits a "hard" surface flat, head on, and snaps.
- Hardness, angle limits and depth are exported surface data.
- **Curve** is set by the pull angle at release: pull left and the arrow spins and curves left, same for right. It is a constant sideways acceleration, and the bend is the same at any draw strength. In-flight steering was an earlier idea and isn't built; ask before adding it.
- Rigidbodies are cosmetic only: broken pieces and unimportant props. They never feed back into the simulation or score.

## Time and determinism
- The game is lightly competitive: the same shot in the same conditions must always give the same result, at any frame rate or game speed.
- One simulation clock owns gameplay time and can be paused, slowed or sped up to any value. It advances in fixed-size steps; speed changes how many steps run, never their size. Everything in gameplay uses this clock.
- Don't use `Engine.time_scale` for this: it changes the `_physics_process` delta, and so the results. Match cosmetic physics and effects to the clock separately.
- Interpolate visuals between steps so slow motion stays smooth.
- Capture aim, power and curve strength once, at release. They are stored in `ShotData`, which fully defines a shot. Any input added during flight must be sampled once per simulation step and stored with that step. Gameplay randomness comes from a seeded `RandomNumberGenerator`, never global `randf()`.

## Scoring
- Like Wii Sports Resort: a target has 10 equally wide concentric colored zones, worth 10 points in the center down to 1 in the outermost, which includes the rounded rim. Not hitting a target is a "miss".
- Score comes from the simulated hit point's distance to the target center. Zone sizes, colors and points are exported data.

## Controls
- **Draw:** hold on the screen to engage the bow, pull back, let go to shoot. Pull distance sets strength. Pull angle sets curve: straight down is none, 80° to either side is full. The pull is clamped to that fan, so it never goes above the first touch. Letting go below 5% of a full draw cancels the shot.
- **Draw feedback:** a circle marks the 5% deadzone around the first touch. A line runs from it to the finger, going white, yellow, then red with strength.
- **Shot preview:** a testing aid. While drawing past the deadzone, `ShotPreview` shows a faint line along the arrow's path and a dot where it lands, hollow if it would miss. The path comes from `ArrowSystem.predict()`, which must keep sharing its step math and hit tests with real arrows.
- **Aim:** the gyroscope steers the aim, and only while the bow is engaged. Read it with `Input.get_gyroscope()` (rad/s, so scale by delta).
- **Camera:** over the right shoulder while aiming, zooming in with draw strength (`DrawZoom`). On every shot, `ShotCamera` chases the arrow, zooms in where it lands, then returns. The bow can't be drawn until it's back.
- **Replay:** after a hit shows its score, `ShotReplay` plays the whole shot from in front and to the left of the target. It looks back at the player for the release, follows the arrow, and slows down as the arrow nears the target. Tapping skips it. It plays back the arrow's `ShotRecording` and never touches the simulation; moving targets will need recording too.
- Each aim input is an `AimSource` under the player's `AimPivot`. Desktop has no gyro, so testing uses the arrow keys, with the mouse acting as a finger. Confirm gyro behaviour on a real device.

## Code
- Composition over inheritance: small, single-purpose component nodes that can be reused and removed independently. Signals go up, calls go down. No hard-coded paths into other scenes.
- Every tunable value is a typed `@export` with a sensible default, using `@export_range` (with units) and `@export_group` where useful. No magic numbers. Use custom `Resource`s for data shared between objects, such as arrow, target or upgrade stats.
- Static typing everywhere.
- Efficient on phones: no allocations, node lookups or `load()` in per-frame code; cache references; turn off processing when idle; pool objects that spawn often, such as arrows and debris.
- Stable: handle missing exports, freed nodes, app pause/resume and varying frame rates. Use `push_error`/`push_warning` for bad setup instead of failing silently.
- UI must adapt to different portrait aspect ratios and safe areas (notches).

## Project
- Shot flow: `DrawInput` -> `Player` -> `ArrowSystem` (runs on `SimulationClock`) -> `ArrowSurface` -> `Target` score. New hittable shapes extend `ArrowSurface` and override `_cast_local()`.
- Folders: `scenes/`, `scripts/`, `resources/` (shared stats), `shaders/`, `materials/`, `textures/`, `documentation/`. Files are `snake_case`, classes `PascalCase`.
- `addons/godot_ai` is third-party: don't edit it. Its `godot-ai` MCP tools control the open editor; use them for scene edits, running the game and reading logs.
- After changes, run the game and check the logs for errors before calling it done. Say what still needs testing on a device.
