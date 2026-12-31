class_name RisingSoundPlayer
extends AudioStreamPlayer
## Plays a short sound over and over, higher every time, such as for coins that drop in one after another.
## Starts low again after a pause. Sounds ring out under the next one.

@export var sound: AudioStream
## Semitones above the sound itself, one for each time. Stays at the last one from there on.
@export var steps: PackedInt32Array = PackedInt32Array([0, 2, 4, 5, 7, 9, 11, 12, 14])
@export_range(0.05, 5.0, 0.05, "suffix:s") var restart_time: float = 0.5
@export_range(1, 32) var voices: int = 10

var _playback: AudioStreamPlaybackPolyphonic
var _next: int = 0
var _last_time: int = 0


func _ready() -> void:
	if sound == null or steps.is_empty():
		push_warning("%s has no sound or steps." % get_path())
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = voices
	stream = polyphonic


func play_next() -> void:
	if sound == null or steps.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - _last_time > restart_time * 1000.0:
		_next = 0
	_last_time = now
	if not playing:
		play()
		_playback = get_stream_playback()
	if _playback == null:
		return
	var pitch := pow(2.0, steps[mini(_next, steps.size() - 1)] / 12.0)
	_playback.play_stream(sound, 0.0, 0.0, pitch, AudioServer.PLAYBACK_TYPE_DEFAULT, bus)
	_next += 1


func restart() -> void:
	_next = 0
