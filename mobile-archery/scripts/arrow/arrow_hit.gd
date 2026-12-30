class_name ArrowHit
extends RefCounted
## What an arrow runs into during one step, and what that does to it. Flight and prediction share
## this, so they always agree.

## A glancing arrow turns this far in front of the surface, so rounding can't put it inside.
const CLEARANCE := 0.001

var surface: ArrowSurface
## Where it hits, in the surface's local space.
var local_point: Vector3
## Where it hits, in world space at that moment.
var point: Vector3
## The way the surface faces there.
var normal: Vector3
## What the surface is made of there.
var data: SurfaceData
## The arrow's velocity as it hits.
var velocity: Vector3
var outcome: SurfaceData.Outcome
## How much of the step is left after the hit, in seconds.
var time_left: float = 0.0
## Where a glancing arrow turns: on its path, just before the hit.
var turning_point: Vector3


## Tests one step of an arrow's path against every surface, and stores the earliest hit. Takes the
## velocity at the end of the step. Returns whether it hits anything.
func find(
	from: Vector3, to: Vector3, end_velocity: Vector3, acceleration: Vector3, step_delta: float
) -> bool:
	surface = null
	var fraction := ArrowSurface.NO_HIT
	for candidate in ArrowSurface.active:
		var hit := candidate.cast(from, to)
		if hit < fraction:
			fraction = hit
			surface = candidate
	if surface == null:
		return false
	local_point = surface.get_local_point(from, to, fraction)
	point = from.lerp(to, fraction)
	normal = surface.get_normal(local_point)
	data = surface.get_data(local_point)
	time_left = (1.0 - fraction) * step_delta
	velocity = end_velocity - acceleration * time_left
	outcome = data.get_outcome(velocity, normal)
	if outcome == SurfaceData.Outcome.GLANCE:
		# Straight back along the path, since nothing is in the way there. A flat path has to go back
		# further to be clear of the surface.
		var path := to - from
		var approach := maxf(-path.dot(normal), 0.0)
		var back := CLEARANCE / approach if approach > 0.0 else INF
		turning_point = from + path * maxf(fraction - back, 0.0)
	return true


## The velocity after a glance. For the loss, see ShotData.
func get_glance_velocity(loss: float) -> Vector3:
	return data.get_glance_velocity(velocity, normal, loss)
