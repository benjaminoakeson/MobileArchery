class_name CrosshairStyle
extends Resource
## What a crosshair looks like: a ring made of loose pieces. Only the look, because the Crosshair decides
## where it is, how big it is and how it moves. That way no design aims better than another.
## For another shape, extend this and override draw(). Never draw anything in the middle.

@export var color: Color = Color(1.0, 1.0, 1.0, 0.92)
@export_range(1.0, 40.0, 0.5, "suffix:px") var width: float = 8.0
## Keeps it visible in front of anything.
@export var outline_color: Color = Color(0.06, 0.07, 0.1, 0.7)
@export_range(0.0, 20.0, 0.5, "suffix:px") var outline_width: float = 3.5

@export_group("Ring")
@export_range(1, 12) var pieces: int = 4
## Space between two pieces.
@export_range(0.0, 170.0, 1.0, "radians_as_degrees") var gap: float = deg_to_rad(44.0)
## Turns the whole ring. At 0 the first gap is on the right.
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var turn: float = 0.0
@export_range(4, 64) var points_per_piece: int = 24


## Draws it on something that is being drawn right now. The tilt turns it with the spin, and the weight goes
## from -1 to 1 for spin to the left or right: the pieces on that side get thicker.
func draw(
	canvas: CanvasItem, center: Vector2, radius: float, tilt: float, weight: float, alpha: float
) -> void:
	var share := TAU / pieces
	var half := maxf(share - gap, 0.0) * 0.5
	# The outline goes around the ends as well.
	var end := outline_width / maxf(radius, 1.0)
	for i in pieces:
		var middle := turn + tilt + (i + 0.5) * share
		var piece_width := maxf(width * (1.0 + weight * cos(middle)), 1.0)
		canvas.draw_arc(
			center, radius, middle - half - end, middle + half + end, points_per_piece,
			Color(outline_color, outline_color.a * alpha), piece_width + outline_width * 2.0, true
		)
		canvas.draw_arc(
			center, radius, middle - half, middle + half, points_per_piece,
			Color(color, color.a * alpha), piece_width, true
		)
