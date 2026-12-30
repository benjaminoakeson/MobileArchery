class_name SurfaceData
extends Resource
## How a surface reacts to being hit. Share one resource between surfaces of the same material.

enum Outcome {
	## The arrow gets stuck.
	LODGE,
	## It vanishes into a liquid, which counts as a miss.
	SINK,
	## It bounces off and flies on.
	GLANCE,
	## It snaps, which counts as a miss.
	BREAK,
	## It is too slow to bounce or break, and falls down. A miss as well.
	DROP,
}

## How deep an arrow sinks in for each m/s of impact speed.
@export_range(0.0, 0.02, 0.0001, "or_greater", "suffix:m per m/s") var depth_per_speed: float = 0.002
@export_range(0.0, 1.0, 0.005, "or_greater", "suffix:m") var max_depth: float = 0.12
## For water: arrows sink and vanish instead of getting stuck, which counts as a miss.
@export var is_liquid: bool = false

## For stone and the like: arrows glance off or break instead of getting stuck.
@export_group("Hard")
@export var is_hard: bool = false
## Arrows that come in at up to this angle glance off, steeper ones break. Measured from the surface:
## 0° skims along it, 90° is head on.
@export_range(0.0, 90.0, 0.5, "radians_as_degrees") var max_glance_angle: float = deg_to_rad(45.0)
## How much of its speed an arrow keeps when it only skims the surface.
@export_range(0.0, 1.0, 0.01) var skim_speed_kept: float = 0.9
## How much of its speed an arrow keeps when it glances off at the steepest angle.
@export_range(0.0, 1.0, 0.01) var steep_speed_kept: float = 0.6
## A slower arrow doesn't bounce or break any more, but drops down.
@export_range(0.1, 30.0, 0.1, "suffix:m/s") var min_glance_speed: float = 5.0

@export_group("Sound")
## Played when an arrow hits. Leave empty for no sound.
@export var hit_sound: AudioStream
## Played on top of hit_sound when an arrow lands close to the player. Only for soft surfaces, so
## leave it empty for hard ones.
@export var close_hit_sound: AudioStream


func get_lodge_depth(impact_speed: float) -> float:
	return 0.0 if is_hard else minf(impact_speed * depth_per_speed, max_depth)


## What happens to an arrow with this velocity where the surface faces along the normal.
func get_outcome(velocity: Vector3, normal: Vector3) -> Outcome:
	if is_liquid:
		return Outcome.SINK
	if not is_hard:
		return Outcome.LODGE
	if velocity.length() < min_glance_speed:
		return Outcome.DROP
	return Outcome.GLANCE if _get_impact_angle(velocity, normal) <= max_glance_angle else Outcome.BREAK


## The velocity after glancing off: mirrored, and slower the steeper it came in. For the loss, see ShotData.
func get_glance_velocity(velocity: Vector3, normal: Vector3, loss: float) -> Vector3:
	var steepness := 0.0
	if max_glance_angle > 0.0:
		steepness = minf(_get_impact_angle(velocity, normal) / max_glance_angle, 1.0)
	# Rounding can make the lightest skim point away from the surface already.
	var mirrored := velocity.bounce(normal) if velocity.dot(normal) < 0.0 else velocity
	return mirrored * get_glance_speed_kept(steepness, loss)


## How much of its speed an arrow keeps, from 0 for only skimming the surface to 1 for the steepest glance.
func get_glance_speed_kept(steepness: float, loss: float) -> float:
	return pow(lerpf(skim_speed_kept, steep_speed_kept, steepness), loss)


## The angle between the path and the surface, from 0 to a quarter turn.
func _get_impact_angle(velocity: Vector3, normal: Vector3) -> float:
	return asin(clampf(-velocity.normalized().dot(normal), 0.0, 1.0))
