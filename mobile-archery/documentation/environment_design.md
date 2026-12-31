# How the level 1 environment was made

The reasoning behind the forest in level 1, the order it was built in, and what went wrong on the way. It's for whoever changes that level or builds the next one. How to use each tool is in the other docs:

- `terrain.md`: sculpting and baking the ground.
- `level_building.md`: water, rocks, trail, cave and shooting spots.
- `trees.md`: trees, undergrowth and the `TreePatch` settings.

## What was asked for
These came from the user. Ask before going against them.

- A forest with a waterfall and a river, big enough to move the player and the target around for variety without changing the scene.
- Later about 3 times as large, with steep mountains at the edges, and the path going along a cliffside, through a cave and through a valley of rocks. What existed had to stay.
- Hitting water splashes and counts as a miss. Arrows glance off rock and pebbles or break on them, and stick in everything else. Positions are ready-made spots, picked by name.
- Everything solid shows the checkerboard look.
- Nothing may look sloppy. The cliff at the waterfall is the example of what looks natural.
- Props show that people use the forest. It is a safe place near a good kingdom, where residents camp, hunt, work and travel through to other parts of the world. Nothing looks like war. The colors of the kingdom are blue and gold, signs show pictures and no words, and nothing may look like a target.

Everything else below was an implementation choice and can change.

## Where things are
The map is about 450 x 450 m. X points east, -Z north. Positions are X, Z, and heights are in meters.

| Place | Where | Height | Spots |
| --- | --- | --- | --- |
| Main waterfall, its pool and cliff | 6, -104 | 0 to 18 | Riverside, WaterfallPool |
| River | from the pool in bends to the lake in the southwest | 0 to -2 | RiverBend, Bridge |
| Lookout hill, with crags in the west and north | 52, 2 | 9.4 | Lookout |
| Glade | -51, -3 | 2 | Glade |
| Older paths through the forest | the middle of the map | 0 to 2 | ForestTrail |
| Plateau above the cliff, with the upper river | north of Z -104 | 18 to 21 | NorthBridge |
| High waterfall | 13, -194 | 18 to 41 | HighFalls |
| Gorge with the cliff path, its fence and a rope bridge | 140, -115 | water 2.6, path 17 to 21 | CliffPath, GorgePillar |
| Cave, open to the sky in the middle | -146, -112 | 19.6 | CaveEntrance, CaveChamber |
| Hillside down to the lake | -141, -50 | 17 to 0 | Hillside |
| Lake | -158, 110 | -2.1 | Lake |
| Valley of rocks, with the stone arch | from 60, 116 to -87, 117 | 12 to 1 | RockValley, StoneArch |
| Mountains | all around the edge | up to 138 | |

The outer trail, the `Trail` node, is about 930 m long and joins the older paths in the middle.

## The order to build in
Each step depends on the ones before it. After changing one, redo or check those that follow.

| Step | Made with | Ends up in |
| --- | --- | --- |
| 1. Shape and paint the ground | the ground scripts in `tools/level_1`, or Terrain3D by hand | `terrain/level_1` |
| 2. Bake the ground | `TerrainBaker` in `terrain/level_1_sculpt.tscn` | `models/terrain/level_1.res` |
| 3. Bake the water | the four `WaterBaker` nodes there | `models/terrain/level_1_*.res` |
| 4. Waterfalls | `models/source/waterfall.py` | `Waterfall`, `HighWaterfall` |
| 5. Cliffs, walls, cave, boulders | `models/source/rocks.py`, `cave.py` | `Rocks` |
| 6. Bridges, fence, torches, logs | `models/source/wood.py` | `Wood` |
| 6b. Props | `models/source/props.py`, `river_props.py`, `highland_props.py`, `cliff_props.py`, `cave_props.py` | `ForestProps`, `RiverProps`, `HighlandProps` and `CaveProps` in `Wood` and `Rocks`, `Wood/CliffProps`, `Wood/MillWheel` |
| 7. Trees, then undergrowth | `TreePatch` nodes | `Trees`, `Undergrowth` |
| 8. Shooting spots | `scenes/shooting_spot.tscn` | `Spots` |
| 9. Checks | see below | |

Two ideas hold it together:

- **What you see is what arrows hit.** Ground and water are grids of heights, rocks and wood are blocks without dents. Both can be tested exactly with our own math, so a new kind of surface has to fit one of them.
- **The paint on the ground is data.** `TreePatch` reads it. Dirt keeps trees off the path, pebbles attract river stones, rock keeps plants out of the cave. Get the paint right first, and most of the planting follows.

## What makes it look natural
- **Cliffs are walls, not loose rocks.** Single boulders around the hill looked like patchy hair. A closed row of cliff models that overlap, vary in height and stand in front of steep ground looks right.
- **Let a cliff run out.** Use the end pieces that get lower, sink the last one deeper, and make the ground beside it gentle. Otherwise bare, steep ground shows next to it.
- **Hide steep ground behind rock models.** Textures on steep ground only look good from far away, such as on the mountains.
- **Paint rock only where something explains it,** such as a cliff, its foot or a steep slope. Smears of grey in the grass look like mistakes. So do specks of pebbles away from water.
- **Paths climb gently and go around.** The path up the hill first went straight up the steepest side. It now winds up the south side, at 19° at most.
- **A path never fades out.** Paint it through, also over bare rock, with some rock showing. Only bridges interrupt it.
- **Put big things into the ground.** On a slope the lower side of a rock hangs in the air. `Foot Size` handles that for planted rocks. Sink those placed by hand, except the ones a target stands on.
- **Leave open space.** `Patchiness` makes groups and clearings. An even spread looks planted.
- **Light has to be painted.** There are no shadows. The dark in the cave is in the vertex colors, and the shine on rock fades out where little light reaches (`shine` in `shaders/rock.gdshader`). Without that, the sun is mirrored on the roof of the cave.
- **Checker squares fit the size of the thing:** 2 m on ground and cliffs, 1 m on boulders, 0.35 m on stones, 8 m on mountains. Leaves have none, since it looked like a rendering error.

## The scripts
The scripts that made the ground and check the level are in `tools/level_1`. Godot ignores that folder, so it isn't in the exported game. The scripts need `uv` for Python, and `gamescope` to run without a window.

| Command | What it does |
| --- | --- |
| `tools/level_1/run.sh ground` | Makes the maps of the ground, and `map.png`, a picture of the whole level from above |
| `run.sh compare` | Says where those maps differ from the terrain in the project |
| `run.sh import` | Writes them into the terrain and bakes the ground and the water |
| `run.sh check` | Runs all checks, about 10 seconds |
| `run.sh speed` | Measures planting and the shot preview |
| `run.sh planting save`, then `compare` | Shows which plants a change moves or removes |
| `run.sh views spots` | Saves pictures. Also `paths`, names of spots, or `from:to` such as `27,4,10:46,5,0` |

Only `import` changes the game. Results go to `tools/level_1/output`, which git ignores.

The level scene, `level_1.tscn`, has no script. It was first put together by scripts, but has been edited since, so change it in the editor.

## Changing the ground
The scripts make exactly the ground that is in the project:

- `ground_forest.py`: the forest in the middle, with the waterfall and the river.
- `ground_outer.py`: everything around it. It never changes the forest.
- `ground_lookout.py`: the Lookout hill.
- `ground_tidy.py`: closes gaps in paths and removes specks of paint.

Change the numbers at the top of a file, then run `ground`, `compare` and `import`. `compare` lists the places that change; there should be none outside your region.

- **Sculpting by hand** in Terrain3D is fine for small changes. But the scripts don't know about it, so `import` then refuses to write. Bring the change into the scripts first, or use `import force` to give it up.
- **The old state** is kept in `output/before_...` on every import.
- **Rivers and the trail exist twice.** After moving one in the scripts, also move the `Course` of its `WaterBaker` in `terrain/level_1_sculpt.tscn`, or the `Trail` node in the level.
- **Make dirt at least 2 m wide.** The baked ground only has a point every 1.5 m. Narrower paths get holes, even though Terrain3D shows them whole.
- **The paint map** packs three values into one number: `texture << 27 | second_texture << 22 | blend << 14`, with the blend from 0 to 255. The numbers of the textures are in `terrain/textures.tres`.

The ideas worth repeating in another level:

- Rivers, paths and walls are smooth curves. The distance to the curve decides height and paint.
- A river sets the ground from its water level: deeper towards the middle, a bank outside.
- A path takes a smoothed height along its line and blends into the slope beside it.
- Mountains are the distance to the edge of the map plus noise, cut into steps for bands of rock.
- Slope decides where rock shows, distance and height to the water decide where pebbles are.

## Changing the models
Every model comes from a script in `models/source`, never from hand edits in the `.blend` files.

- Run Blender in the background with the **absolute** path of the script. With a relative path it does nothing and reports no error. Don't run the scripts in a Blender window that is open, since they clear the file.
- A new `.glb` needs its import settings before the first import. Copy `[params]` from the `.import` of a similar model.
- Add new blocks at the **end** of a build. They then use the later random numbers, and all existing blocks keep their shape.
- Dents: the import checks that blocks have none. For large cliffs, a difference of a quarter of a degree between two faces already adds up to centimeters.

## Changing the planting
- A `TreePatch` tries spots from a fixed seed. The same settings always give the same forest, and a plant keeps its look when others come or go.
- A rejected spot is filled by a later try. So after a new rule, some plants show up in new places at the end. To keep the rest as it was, lower `Count`. `run.sh planting compare` says to what.
- The order in the scene matters for `Avoid`: rocks, wood, trees, undergrowth.
- Large, far away patches want a large `Tile Size`, since every kind of tree in every tile is one draw call.

## Checks before calling it done
Look at the pictures *and* measure. Each found problems that the other missed.

`run.sh check` measures:

- **Shots:** a flight from every spot to its target must be free, also 0.6 m beside the target and 1 m higher in the middle.
- **Things inside each other:** trunks, stumps, logs and plants against the blocks of all rocks and wood.
- **On a path or in the water:** the whole width of a thing counts, not only its middle.
- **In the air:** the underside of rocks against the ground below.
- **Gaps in paths:** where dirt is missing along the middle.
- **Hits:** random lines at the rocks and wood, compared with the triangles that are drawn.

Then do the rest by hand:

- Run `run.sh views spots` and `run.sh views paths`, and look at the pictures. Also look at every changed place from several sides and from above.
- Compare the draw calls printed there with the numbers below.
- Run the game and read the logs.

Known and fine: two bridges, the stone arch and the edge of a chest in the cave standing on the path, a chopping block that is sunk a little into the roof of the cave, and about 90 things "in the air", which are mostly walls and pillars that bulge out. Known and not fixed yet: the trail fades out for 4 m south of the cave, at -141, -66, and so does an old path for 3 m, at -117, 15.

## Traps
- **`--headless` lies about planted things.** Without a renderer, `MultiMesh.get_instance_transform()` returns no position, so every tree, stone and fence post seems to stand in the middle of its tile. Checks then pass that shouldn't. Use `gamescope` for anything that reads planted instances, as `run.sh` does. Baking ground and water is fine.
- **The editor keeps old scripts.** After a tool script gets a new setting from outside, the editor may still run the old one, and drops the setting when it saves the scene. Change the script through the `godot-ai` tools (`script_patch` reloads it), and compare the file before and after the first save.
- **The editor keeps old scenes.** Close the level's tab before writing its `.tscn` from outside, without discarding changes, so that unsaved work isn't lost. Then open and save it again.
- **Don't stop a game that the user started.** The `godot-ai` tools refuse to edit while it runs.
- **`cast()` on a surface is slow over long distances.** Keep test lines short, and split a big check into parts that run at the same time.
- **A water course cuts the water off straight at its end,** and the water never reaches past it. A waterfall has to start exactly there.
- **A flowing texture can run the wrong way** without looking wrong in a still picture. Compare two pictures a moment apart.
- **After an import script changes,** import its models again, or they keep the old result.

## What it costs
Measured on a desktop in portrait, at all 17 spots:

- 58 to 231 draw calls. The most are at Hillside, 231, and Bridge, 216. The aim is to stay below about 200. The props of the Forest set add 6 at Bridge and 11 at Glade, those of the River set 2 to 5 at its own spots and 3 at Bridge, those of the Highlands set 1 to 3 at five spots, those of the Cliffs set 1 to 3 at seven, those of the Cave set 14 at CaveEntrance and 9 at CaveChamber. Hillside gets a signal fire but stays at 231, because `CaveInside` hides what is under the roof.
- That is facing the target. Turning around takes up to 334 draw calls and 162,000 triangles, at the outer spots when they look across the whole forest.
- 45,000 to 118,000 triangles.
- Everything is planted in about 0.2 s when the level loads.
- The shot preview takes 0.4 to 2 ms per frame while drawing the bow. The most is at Lookout.

The level loads quickly on the user's phone. The frame rate there hasn't been measured.

What keeps it cheap: the ground is drawn in tiles that get simpler with distance, all trees share one texture and material, small plants disappear with distance, the sun casts no shadows, and the water never reads the screen or its depth.

## Loose ends
- `terrain/old_level_1`, `terrain/before_expansion` and `terrain/before_cleanup` are backups of earlier states. They aren't exported and can go once nobody needs them.
- The editor logs an error from `addons/terrain_3d/src/export_plugin.gd`, line 21, on export. It belongs to the addon and was there before this level.
