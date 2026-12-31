# Targets

Every spot below `Spots` has a main target and room for special ones. For the spots themselves, see `level_building.md`.

## Seeing the targets of a spot
Click a spot in the editor, or a marker in it: `Spot` on the `Spots` node switches to it, and its targets show up. While `Spot` is on "Placed by hand", clicking changes nothing, so that the player and target stay where you put them. Pick a spot from the list to go on.

## Special targets
A spot has a `SpecialTarget` marker next to its `Target`. If it doesn't show in the scene tree, turn on Editable Children for the spot.

- **Add one:** select the marker, pick its `Kind` and move it. It hangs there only while that spot is picked, and always faces the player. A green line shows the shot and its length.
- **Take it away:** set `Kind` to None.
- **More than one:** duplicate the marker.
- **Hide it:** only the main target keeps a lane free of plants, so everything around a special one stays. Trees start 3 to 6 m beside a lane, bushes and stones 1.4 m. Keep a gap for the arrow: trunks, rocks and wood stop it, leaves and grass don't.
- **Distance:** hang it about as far from the player as the main target. Arrows cross the middle of the screen only at the distance of the main one. At one and a half times that, they land 0.2 m further to the side and 0.25 m further up or down than where the player points.

## Another kind of target
1. Make a scene that inherits `scenes/main_target.tscn`, with its own mesh, material and `Ring Points`. `scenes/special_target.tscn` is an example. The mesh has to be the same one on `Face` and on `Surface`.
2. Set `ring_count` in the material to the number of `Ring Points`.
   For an outline with its own points, fill in `Outline Points`, and set the same `Outline Width` on the target and in the material. Without points it is only decoration.
3. Add the scene to `Kinds` in `scenes/target_marker.tscn`. Its file name becomes its name in the list.
