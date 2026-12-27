class_name SurfaceData
extends Resource
## How a surface reacts to being hit. Share one resource between surfaces of the same material.

## How deep an arrow sinks in for each m/s of impact speed.
@export_range(0.0, 0.02, 0.0001, "or_greater", "suffix:m per m/s") var depth_per_speed: float = 0.002
@export_range(0.0, 1.0, 0.005, "or_greater", "suffix:m") var max_depth: float = 0.12
## Played when an arrow lands. Leave empty for no sound.
@export var hit_sound: AudioStream
## Played on top of hit_sound when an arrow lands close to the player. Only for soft surfaces, so
## leave it empty for hard ones.
@export var close_hit_sound: AudioStream


func get_lodge_depth(impact_speed: float) -> float:
	return minf(impact_speed * depth_per_speed, max_depth)
