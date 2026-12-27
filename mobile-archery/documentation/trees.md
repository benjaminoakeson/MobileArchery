# Trees

11 species with 2 shapes each, in `models/trees`: oak, maple, cherry, birch, willow, pine, pine_snowy, cypress, palm, acacia, dead. `scenes/trees/tree_gallery.tscn` shows all of them, plus a forest of 400.

## Placing them
- **A few by hand:** drag a `.glb` from `models/trees` into the scene. Each tree is one draw call.
- **Many, with Proton Scatter:** see the `Oaks` node in level 1. Use its "Create Inside (Random)" and "Relax Position" modifiers; "Create Inside (Poisson)" fails on areas that aren't square.
- **Many, without the addon:** add a `TreePatch` node, drag trees into its `Trees` list and set the area, count and spacing. `Clearing` keeps the shooting lane free. Equal trees that stand near each other are drawn together, which saves most of the draw calls.

## Letting arrows hit them
Trees are only visual until a `TrunkSurface` node is added, with `Trees` set to the node that holds them and `Data` to `resources/wood_surface.tres`, which has the hit sound. One node covers all trees below it.

Each trunk is a plain upright cylinder that scales with its tree. Arrows fly through leaves and branches. The default size fits the oaks. Species with other trunks need their own `Trunk Radius` and `Trunk Height`, and so their own scatter and `TrunkSurface`.

## How they stay cheap
- All trees share one texture (`textures/trees/tree_atlas.png`) and one material (`materials/trees/tree.tres`). Wind, tint and color variation are set there.
- Every mesh has three detail levels, picked by its size on screen. The sizes are in `scripts/trees/tree_import.gd`.
- `cast_shadows` on `TreePatch` is off by default. Trees placed by hand cast shadows if the sun does.

## Changing or adding a species
1. Edit `models/source/trees.py` (shapes, colors) or `tree_atlas.py` (leaves, bark) and run it with Blender, as described at the top of each file.
2. A new `.glb` needs its import settings once: import script `scripts/trees/tree_import.gd`, and Generate LODs, Create Shadow Meshes and Ensure Tangents off. Copying `[params]` from another tree's `.import` file does the same.
