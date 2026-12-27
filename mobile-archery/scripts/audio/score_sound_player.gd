class_name ScoreSoundPlayer
extends AudioStreamPlayer
## Plays the sound that belongs to a score. Sounds ring out under the next one.

const NO_SOUND := -1

## Lowest score first.
@export var sounds: Array[ScoreSound] = []

var _playback: AudioStreamPlaybackPolyphonic
var _playing_id: int = NO_SOUND


func _ready() -> void:
	if sounds.is_empty():
		push_warning("%s has no score sounds." % get_path())
	var voices := AudioStreamPolyphonic.new()
	voices.polyphony = 4
	stream = voices


## Can cut off the last sound instead of letting it ring out.
func play_score(score: int, cuts_last: bool = false) -> void:
	var score_sound := get_score_sound(score)
	if score_sound == null or score_sound.sound == null:
		return
	if not playing:
		play()
		_playback = get_stream_playback()
		_playing_id = NO_SOUND
	if _playback == null:
		return
	if cuts_last and _playing_id != NO_SOUND:
		_playback.stop_stream(_playing_id)
	_playing_id = _playback.play_stream(
		score_sound.sound, 0.0, score_sound.volume_db, 1.0, AudioServer.PLAYBACK_TYPE_DEFAULT, bus
	)


## The last sound whose minimum is reached, or null if there is none.
func get_score_sound(score: int) -> ScoreSound:
	var reached: ScoreSound = null
	for score_sound in sounds:
		if score_sound != null and score >= score_sound.minimum_score:
			reached = score_sound
	return reached
