class_name LevelProgress
extends RefCounted
## The XP a player earned within one level.

var level: int = 1
var rank: String = ""
## Whether the level comes with another rank than the one before it.
var is_new_rank: bool = false
## XP in this level before and after.
var from_xp: int = 0
var to_xp: int = 0
## What the whole level takes, or 0 at the highest level.
var cost: int = 0


## Whether the next level was reached.
func is_complete() -> bool:
	return cost > 0 and to_xp >= cost
