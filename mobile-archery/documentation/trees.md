# Trees and other plants

11 species with 2 shapes each, in `models/trees`: oak, maple, cherry, birch, willow, pine, pine_snowy, cypress, palm, acacia, dead. `scenes/trees/tree_gallery.tscn` shows all of them, plus a forest of 400.

## Placing them
- **A few by hand:** drag a `.glb` from `models/trees` into the scene. Each tree is one draw call.
- **Many, with Proton Scatter:** only for flat ground. Use its "Create Inside (Random)" and "Relax Position" modifiers; "Create Inside (Poisson)" fails on areas that aren't square.
- **Many, without the addon:** add a `TreePatch` node, drag trees into its `Trees` list and set the area, count and spacing. `Clearing` keeps the shooting lane free. Equal trees that stand near each other are drawn together, which saves most of the draw calls.
- **On uneven ground:** set the `Ground` of a `TreePatch` to the level's `Ground` node. Trees then stand on the hills, stay off holes, and move along when the ground is baked again. On steep slopes, raise `Sink` until no gap shows below the trunks. Proton Scatter can't do this.

## Choosing where they grow
A `TreePatch` also plants bushes, grass, stones and logs. Under `Placement`:
- `Grows On`: only on these ground textures, which keeps trails and riverbeds free.
- `Max Slope`, and `Water` with a depth range, for reeds.
- `Keep Off` with `Keep Off Space`: stays this far away from a texture, such as `DirtTexture.png` for a trail. `Grows On` only looks at the middle of a plant, so wide things like trees, rocks and logs need this too.
- `Avoid` with `Avoid Space`: stays out of the rocks and logs below these nodes, such as `Rocks` and `Wood`. Another `TreePatch` only counts if it comes earlier in the scene, so keep rocks first, then wood, trees and undergrowth. After moving a rock, reload the scene to see its plants move.
- `Patchiness`: leaves open space between groups.
- `Path` with `Path Reach`, under `Area`: plants along a path instead of over the area.
- `Spots` with `Lane Space`: keeps the way to the target free at every shooting spot. Plants move out of the way when a spot moves, and the rest stay where they are.

`View Distance` hides small plants that are far away. If fewer plants show up than `Count`, there was no more room.

`Foot Size`, under the ground settings, is how wide the foot of a tree or rock is. On a slope it's sunk until its whole foot is in the ground, so nothing hangs in the air.

## Undergrowth
`models/plants` has grass, tall grass, reeds, daisies, bluebells, poppies, ground leaves, ferns, bushes, flower bushes, mushrooms and sticks, 2 shapes each. Arrows fly through all of them. Small plants come in patches of about a meter. They share `textures/plants/plant_atlas.png` and `materials/plants/plants.tres`, and are made by `models/source/plants.py` and `plant_atlas.py`.

## Letting arrows hit them
Trees are only visual until a `TrunkSurface` node is added, with `Trees` set to the node that holds them and `Data` to `resources/wood_surface.tres`, which has the hit sound. One node covers all trees below it. A `SurfaceBody` below it, with `Surface` set to the `TrunkSurface`, stops coins and pieces of arrows too.

Each trunk is a plain upright cylinder that scales with its tree. Arrows fly through leaves and branches. The default size fits the oaks. Species with other trunks need their own `Trunk Radius` and `Trunk Height`, and so their own scatter and `TrunkSurface`.

## How they stay cheap
- All trees share one texture (`textures/trees/tree_atlas.png`) and one material (`materials/trees/tree.tres`). Wind, tint and color variation are set there.
- Every mesh has three detail levels, picked by its size on screen. The sizes are in `scripts/trees/tree_import.gd`.
- `cast_shadows` on `TreePatch` is off by default. Trees placed by hand cast shadows if the sun does.

## Changing or adding a species
1. Edit `models/source/trees.py` (shapes, colors) or `tree_atlas.py` (leaves, bark) and run it with Blender, as described at the top of each file.
2. A new `.glb` needs its import settings once: import script `scripts/trees/tree_import.gd` (`scripts/plants/plant_import.gd` for plants), and Generate LODs, Create Shadow Meshes and Ensure Tangents off. Copying `[params]` from another tree's `.import` file does the same.
