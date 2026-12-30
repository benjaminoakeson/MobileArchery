class_name ShotData
extends RefCounted
## Everything that defines a shot, fixed at the moment of release.

var origin: Vector3
var velocity: Vector3
## Constant sideways pull during flight, on top of gravity.
var curve_acceleration: Vector3 = Vector3.ZERO
## Spin around the shaft in rad/s, positive to the left as seen by the archer. Visual only.
var spin: float = 0.0
## How hard a glance slows the arrow down, as a power of the speed that the surface lets it keep. 1 is normal,
## and heavy arrows have less.
var glance_loss: float = 1.0
