class_name TrickRules
extends Resource
## Works out what a shot is worth: the points of the ring it hit, multiplied for every trick on the way.

## For glancing off something before the hit.
@export var ricochet: TrickData
## For a curve that made the difference.
@export var spin: TrickData
## How far the curve has to move the arrow sideways to count, compared to the width of the target. From 1
## on, the arrow would have missed without it.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:widths") var spin_bend: float = 1.0


## The score of an arrow that has landed.
func get_score(arrow: Arrow) -> ShotScore:
	var score := ShotScore.new()
	if not arrow.is_on_target():
		return score
	var target := arrow.hit_surface.target
	score.points = target.get_points(arrow.hit_local_point)
	if score.points == 0:
		return score
	score.target = target
	score.arrow = arrow
	if ricochet != null and arrow.bounces > 0:
		score.add_trick(ricochet, arrow.bounces)
	if spin != null and arrow.bend > 0.0 and arrow.bend >= spin_bend * target.get_width():
		score.add_trick(spin)
	return score
