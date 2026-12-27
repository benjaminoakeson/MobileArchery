class_name ScoreSound
extends Resource
## A sound for scores from a minimum up to the next sound's minimum.

@export_range(0, 100, 1, "or_greater") var minimum_score: int = 0
@export var sound: AudioStream
@export_range(-40.0, 12.0, 0.1, "suffix:dB") var volume_db: float = 0.0
