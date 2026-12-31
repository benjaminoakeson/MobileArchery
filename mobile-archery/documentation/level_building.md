# Building a forest level

What level 1 is made of, and how to change it. Ground is in `terrain.md`, trees and other plants in `trees.md`. Why the level looks the way it does, how it was built and how to check it is in `environment_design.md`.

## Moving the player and the target
The `Spots` node of a level holds the places to shoot from. Pick one under `Spot`, and the player and target move there, facing each other. In the editor, a line shows every shot, with the distance from the player's eyes to the middle of the target. It updates while you move either one.

- **Change a spot:** move it, or move the `Target` below it. The player always stands on the ground. Use `Height Above Ground` to stand on a rock or bridge.
- **Add a spot:** drag `scenes/shooting_spot.tscn` onto `Spots`, name it, and turn on Editable Children to move its target.
- **Place them freely:** choose "Placed by hand", then move `Player` and `MainTarget` yourself.
- **From code:** set `spot` to the name of a spot.

Set the player's `Aim Target` to the level's target. Without it, shots drift to the right on long stages. Arrows still drop: at full draw 0.2 m over 10 m, 0.65 m over 20 m and 1.4 m over 29 m.

The preview camera belongs to the player and comes along. The player can turn all the way around, and the camera swings along up to 1.7 m from the player. Keep that much room free on every side of a spot. The aim only reaches 45° up or down, so a target far below needs more distance.

## Sets and stages
The `Sets` node has one `StageSet` per set. They are played from top to bottom, and each lists its shooting spots under `Stages`, in the order they are played.

- **Change a set:** pick other spots under `Stages`, or drag them into another order.
- **Add a set:** duplicate one below `Sets`, rename it and choose its spots. A spot can be in more than one set, or in none, like `Lake` and `RockValley` now.
- **Its name in the menu** is the name of the node, unless `Title` is filled in. Progress is saved under the name of the node, so use `Title` to rename a set that players already know.
- **The menu shows the first stage** of a set, from behind the player.
- **Try any set right away:** turn on `Unlock All` on the `Progress` node in `scenes/main.tscn`. An exported release ignores it.

A new level needs `Spots` and `Sets` filled in on its root node.

## Water
1. Sculpt a channel with Terrain3D and bake the ground.
2. In the sculpt scene, add a `WaterBaker` with a `Path3D` as its `Course`. The path runs down the middle, in the direction the water flows. Its height is the water level.
3. Set `Ground` to the baked ground, choose an `Output Path` and press **Bake**. Water fills everything along the course that is lower than it.
4. Drag `scenes/water/water.tscn` into the level, at 0, 0, 0, and set its `Mesh` to the baked file.

Bake the water again after changing the ground, or the shore no longer fits. `terrain/level_1_sculpt.tscn` has four bakers as an example.

An arrow that hits water sinks: it splashes, disappears and counts as a miss. That comes from `Is Liquid` in `resources/water_surface.tres`. A level needs one `scenes/water/splash.tscn`, with `ArrowSystem.arrow_sank` connected to its `play`.

`scenes/water/waterfall.tscn` is 17.6 m tall and starts at the edge of the cliff. Scale its Y for another height. It is only visual, so arrows fly through it.

To join it to the river above without a gap, end the river's course at the edge of the cliff, since the water never reaches past the end of its course. Then place the waterfall there, at the height of the water. Its first 4.5 m lie flat on the river and slowly cover it. `River Color` in `materials/water/waterfall.tres` sets the color at the top.

## Rocks, logs and bridges
Boulders, stones and cliffs are in `models/rocks`. Logs, stumps and the footbridge are in `models/plants`. Place them by hand or with a `TreePatch`, below a node that also holds a `HullSurface` with its `Solids` set to that node. Arrows then hit exactly what is drawn. What happens then is up to the `Data` of the `HullSurface`: with `resources/rock_surface.tres` they glance off or break, with `wood_surface.tres` they get stuck.

A new level also needs these, see level 1:
- **`Bounds` of the `ArrowSystem`:** the size of the level. Arrows that leave it are a miss.
- **`Solids` of the `ShotCamera`:** the surfaces of the ground and the rocks, so that the view never goes through them.
- **An `ArrowDebris`:** shows the pieces of broken arrows.
- **A `SurfaceBody`** below every surface, with `Surface` set to that surface: coins and pieces of arrows land on it instead of falling through. Arrows don't need it. Water has none, so that things sink.

Every model is made of blocks without dents, because only those can be tested exactly. Keep to that when changing `models/source/rocks.py` or `wood.py`. The import fails with an error if a block has a dent.

Cliffs face +Z and reach 2.5 m into the ground. Place them side by side in front of a steep slope, overlapping a little. The four `crag` models are lower cliffs for around a hill, up to 9.6 m tall. `crag_3` gets lower to the right and `crag_4` to the left, for the ends. Let the ground run out into a gentle slope there, or bare steep ground shows next to them. `Rocks/Crags` in level 1 is an example.

`arch_1` stands over a path, `pillar_1` and `pillar_2` stand free.

## Trail and fences
`Trail` in level 1 is a `Path3D` along the outer trail. Two things follow it:
- **Plants:** set the `Path` of a `TreePatch`, and it plants along the path instead of over its area.
- **Fences:** a `PathRow` repeats `models/plants/fence.glb` along part of a path. Set where it starts and ends, and how far to the side it stands. Below a node with a `HullSurface`, arrows hit it.

Moving the path moves the plants and the fence, but not the trail painted on the ground. Paint dirt all along it, also over bare rock: that's what keeps trees and stones off the trail.

## Props
Tents, carts, lanterns, signs and other things people left are in `models/props`, made by `models/source/props.py` and, for the River, Highlands, Cliffs and Cave sets, `river_props.py`, `highland_props.py`, `cliff_props.py` and `cave_props.py`. They are placed in `scenes/levels/world_1/level_1_forest_props.tscn`, `level_1_river_props.tscn`, `level_1_highland_props.tscn`, `level_1_cliff_props.tscn` and `level_1_cave_props.tscn`, one group per place.

- **Wood, cloth, straw and metal** go below `Wood`, where arrows stick in them. **Stone** goes below `Rocks` (`Rocks/ForestProps`, `Rocks/RiverProps`, `Rocks/HighlandProps`, `Rocks/CaveProps`), where arrows glance off or break.
- **Flowers and paint on a wall** use `decoration_import.gd` as their import script. Arrows fly through them and hit what is behind.
- **Fire against the sky** needs the `cover` of its flame at 1 and dark smoke, or it can't be seen.
- **Things under a roof** are drawn even when the camera is above it. List them in a `HiddenFromAbove`, like `CaveInside`.
- Plants keep out of props by themselves. Then lower the `Count` of the patches, as `run.sh planting compare` says, or new plants show up elsewhere.
- **Keep the way of curved shots free too.** The bow that bends the most swings out to the side by 0.0085 x distance², halfway to the target: 2.7 m at ForestTrail, 7.7 m at Glade.
- **Look at them from the player's spot,** and from the replay camera, which looks back past the player. Boulders and trees easily hide them.
- Every prop is a draw call. `Visibility Range End` hides small ones from 60 m and large ones from 100 m. The mill only shows up to 55 m, since trees hide it from further away.
- The front of a prop faces +Z. Tents and carts lean with the slope, posts stand upright.
- **Things that turn** use `SteadyTurn`, like `scenes/mill_wheel.tscn`. They need a `HullSurface` of their own, and have to be listed in `Except` of `Wood/Surface`, which only knows where things were at the start. Arrows then hit them exactly and turn along.
- Boats and the jetty stand at the height of the water, not the ground. Move the rowboat along with the jetty, since its rope is part of the jetty.
- The arms of the signpost point to where the paths of the crossroads go, so don't turn it.
- Cloth moves where the alpha of its vertex color is above 0. That is only visual, arrows hit it where it hangs still.

## The cave
The cave in level 1 is made to fit. Its rocks stand in a trench in the ground, built by `models/source/cave.py`, which holds the line it follows. The three parts all sit at the position of the `Cave` node, so only move them together with the ground.

The game has no shadows, so the dark is painted on: on the rocks by `cave.py`, and on the ground with Terrain3D's color brush. The light of the torches is painted on too. After moving a torch, change `TORCHES` in `cave.py` and run it again.
