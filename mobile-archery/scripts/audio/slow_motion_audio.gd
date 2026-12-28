class_name SlowMotionAudio
extends Node
## Slows down and deepens every sound while the game is in slow motion, whether that comes from
## the simulation clock or from the replay. Faster than normal game speed leaves sounds as they are.

@export var clock: SimulationClock
## Leave empty if the level has no replay.
@export var replay: ShotReplay
## Sounds never play slower than this, however slow the game gets. 0.5 is an octave lower.
@export_range(0.1, 1.0, 0.01) var slowest_playback: float = 0.4


func _ready() -> void:
	# Read the replay after it has moved on for this frame.
	process_priority = 110
	set_process(false)
	if clock == null:
		push_error("%s needs a clock." % get_path())
		return
	clock.speed_changed.connect(_on_clock_speed_changed)
	if replay != null:
		replay.playing_changed.connect(_on_replay_playing_changed)
	_update_playback()


func _process(_delta: float) -> void:
	_update_playback()


func _exit_tree() -> void:
	# This setting is global, so don't leave the next scene slowed down.
	AudioServer.playback_speed_scale = 1.0


func _on_clock_speed_changed(_speed: float) -> void:
	_update_playback()


func _on_replay_playing_changed(is_playing: bool) -> void:
	set_process(is_playing)
	_update_playback()


func _update_playback() -> void:
	var rate := clock.get_speed()
	if replay != null:
		rate *= replay.get_time_scale()
	AudioServer.playback_speed_scale = clampf(rate, slowest_playback, 1.0)
