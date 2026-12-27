class_name MusicPlayer
extends AudioStreamPlayer
## Music that fades in and out. Once faded out it pauses, and goes on from there the next time.
## Its volume in the scene is the full volume.

@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_in_time: float = 1.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var fade_out_time: float = 1.2

var _full_volume: float
var _tween: Tween


func _ready() -> void:
	if stream == null:
		push_warning("%s has no music." % get_path())
	_full_volume = volume_linear
	volume_linear = 0.0


func fade_in() -> void:
	stream_paused = false
	if not playing:
		play()
	_fade(_full_volume, fade_in_time)


func fade_out() -> void:
	_fade(0.0, fade_out_time)
	_tween.tween_callback(set_stream_paused.bind(true))


func _fade(volume: float, time: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"volume_linear", volume, time)
