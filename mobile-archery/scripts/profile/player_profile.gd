class_name PlayerProfile
extends Node
## The player's XP, and the level and rank that come with it. Saved on the device every time it changes.
## Only the XP is saved, so changing what levels cost also changes the level a player is at.

const SECTION := "profile"
const XP_KEY := "xp"

@export var save_path: String = "user://profile.cfg"

@export_group("Earning")
## For completing a set, whatever its score.
@export_range(0, 1000, 1, "or_greater", "suffix:XP") var set_xp: int = 50
## For every point scored in it.
@export_range(0, 100, 1, "or_greater", "suffix:XP") var point_xp: int = 1

@export_group("Levels")
@export_range(1, 100, 1, "or_greater") var max_level: int = 10
## From level 1 to level 2.
@export_range(1, 10000, 1, "or_greater", "suffix:XP") var first_level_cost: int = 100
## How much more every level costs than the one before it.
@export_range(0, 10000, 1, "or_greater", "suffix:XP") var level_cost_growth: int = 50

@export_group("Ranks")
## Lowest first. The last one stays from there on.
@export var ranks: PackedStringArray = ["Rookie", "Beginner", "Trainee"]
## A new rank starts at every level that can be divided by this.
@export_range(1, 100, 1, "or_greater") var levels_per_rank: int = 5

## Everything earned so far. Goes on counting at the highest level, for when more levels are added.
var xp: int = 0
## Where the player is now.
var current: LevelProgress


func _ready() -> void:
	if ranks.is_empty():
		push_error("%s has no ranks." % get_path())
	xp = maxi(SaveFile.read(save_path, SECTION, XP_KEY, 0), 0)
	current = _advance(1, 0, xp)[-1]


## Earns the XP for a set and saves right away, so it can't be lost by leaving the app. Returns every level
## that some of it went into. The last one is where the player is now.
func complete_set(points: int) -> Array[LevelProgress]:
	var earned := set_xp + maxi(points, 0) * point_xp
	var steps := _advance(current.level, current.to_xp, earned)
	current = steps[-1]
	xp += earned
	SaveFile.write(save_path, SECTION, XP_KEY, xp)
	return steps


## Spreads XP over the levels, starting at some XP within a level.
func _advance(level: int, level_xp: int, earned: int) -> Array[LevelProgress]:
	var steps: Array[LevelProgress] = []
	while steps.is_empty() or steps[-1].is_complete():
		var step := LevelProgress.new()
		step.level = level
		step.rank = _get_rank(level)
		step.is_new_rank = level > 1 and step.rank != _get_rank(level - 1)
		step.cost = 0 if level >= max_level else first_level_cost + (level - 1) * level_cost_growth
		step.from_xp = level_xp
		step.to_xp = level_xp + earned
		if step.cost > 0:
			step.to_xp = mini(step.to_xp, step.cost)
		earned -= step.to_xp - step.from_xp
		steps.append(step)
		level += 1
		level_xp = 0
	return steps


func _get_rank(level: int) -> String:
	if ranks.is_empty():
		return ""
	@warning_ignore("integer_division")
	return ranks[mini(level / levels_per_rank, ranks.size() - 1)]
