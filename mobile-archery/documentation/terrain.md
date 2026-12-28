# Uneven ground

Ground is sculpted with Terrain3D in the editor and baked to a plain mesh. Levels only use the mesh. Terrain3D and everything in `terrain/` is left out of the exported game by the `exclude_filter` in `export_presets.cfg`; a new export preset needs the same filter. Never put a `Terrain3D` node or anything from `terrain/` in a level.

## Making ground for a level
1. Duplicate `terrain/sculpt_template.tscn`, for example as `terrain/level_3_sculpt.tscn`.
2. On its `Terrain3D` node, set `Data Directory` to a new, empty folder, such as `terrain/level_3`. Every level needs its own, or they overwrite each other.
3. Drag the level's scene in as a child, at 0, 0, 0, to see it while sculpting. This is optional. Changes to the level itself still belong in its own scene.
4. Add regions that cover the area, then sculpt and paint. The player stands at 0, 0 and looks toward -Z. Save the scene, which also saves the terrain data.
5. On `TerrainBaker`, set `Output Path`, such as `models/terrain/level_3.res`, check `Area` and press **Bake**. The result is printed in the Output panel.
6. The first time, drag `scenes/ground.tscn` into the level, at 0, 0, 0 without rotation or scale, and set its `Mesh` to the baked file. Remove the level's old flat ground.

After more sculpting, only press Bake again. Every level with that ground updates, and the copy next to the terrain stays hidden.

Level 1 is a finished example: `terrain/level_1_sculpt.tscn`, about 450 x 450 m. It also bakes the water, see `level_building.md`.

## Limits
- One point every 2 m (`Spacing`), or 1.5 m in level 1. Smaller details are lost, and holes must be at least that wide. They end up up to that much wider on each side.
- The ground is drawn in tiles (`Tile Squares`), and only those in view cost anything. Tiles far away get simpler. Larger tiles save draw calls but cost triangles.
- Four textures per level. Paint with any in the list, which all levels share through `terrain/textures.tres`; the baker uses the four painted the most and warns about the rest. Painted color is only baked as light and dark, such as for a cave. Wetness is not baked. Terrain3D needs all textures to have the same size, now 1028 x 1028.
- On steep slopes the textures are laid against the side, so they don't stretch. Their checker squares are 4 times as large there (`steep_size` in `shaders/ground.gdshader`), since small ones turn into noise on a distant mountain. The rock models still look better up close, see `level_building.md`.
- What arrows do on the ground is set on its `Surface` in `scenes/ground.tscn`, for all levels: `Data` for the ground in general, and `Texture Data` for textures that differ. Arrows glance off or break where the ground shows rock or pebbles the most. That is decided per point of the ground, so the border can be off by half the spacing.
- Trees planted with Proton Scatter don't follow hills. Use a `TreePatch` with its `Ground` set, see `trees.md`.

## How it works
- `HeightfieldMesh` holds the grid of heights and the tiles drawn from it. `HeightfieldTiles`, in `scenes/ground.tscn`, shows the tiles. Up close a tile is exactly the grid that arrows hit. Simpler versions only appear where the difference is a few pixels.
- `HeightfieldSurface` follows an arrow's path from square to square and solves for where it meets the triangles. Arrows only hit from above. It also gives coins the same ground to land on.
- `shaders/ground.gdshader` blends the textures by vertex color and only reads those a pixel shows.

## Textures
Everything solid in a level has the same look: a checker of light and dark squares, 2 m wide on the ground and on cliffs. Boulders, stones, wood and bark have smaller squares. Leaves and flowers have none. Give new textures and models one too.

Dirt, rock, stone, wood and pebbles are made by `models/source/ground_textures.py`, which says how to run it. Every ground texture also has a material in `materials/ground` for boxes and other models.
