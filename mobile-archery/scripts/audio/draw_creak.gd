class_name DrawCreak
extends AudioStreamPlayer
## Creaks while the bow's draw strength changes, and goes quiet when it is held still.
## Each clip is stretched over its own part of the draw, so the strength picks the spot in the
## clip that is heard: forward while drawing, reversed while easing back.
## The clips are cut into short overlapping slices, so a slow pull lasts longer without sounding
## lower. The slices are cut once at load.

## One clip per part of the draw, weakest first. Import them uncompressed (PCM), mono.
@export var clips: Array[AudioStreamWAV] = []
## Draw strength where each clip hands over to the next, one per clip.
@export var clip_ends: PackedFloat32Array = PackedFloat32Array([0.3333, 0.6667, 1.0])

@export_group("Loudness")
## Strength changes slower than this are silent, so an unsteady finger doesn't creak.
@export_range(0.0, 1.0, 0.01, "suffix:draws/s") var silent_speed: float = 0.04
## Strength changes at least this fast creak at full volume.
@export_range(0.01, 5.0, 0.01, "suffix:draws/s") var loud_speed: float = 0.5
## Higher values react faster when the pull starts, stops or turns around.
@export_range(1.0, 60.0, 0.5) var sharpness: float = 25.0

@export_group("Slices")
@export_range(0.02, 0.3, 0.005, "suffix:s") var slice_time: float = 0.1
## Slices playing at the same time. More is smoother.
@export_range(2, 6) var overlap: int = 3
## Distance between the spots in a clip where slices are cut.
@export_range(0.002, 0.05, 0.001, "suffix:s") var slice_spacing: float = 0.01
## Picks slices up to this many spots away at random, so a slow pull doesn't buzz.
@export_range(0, 5) var scatter: int = 1

## Slices of each clip, in clip order.
var _forward: Array[Array] = []
var _reversed: Array[Array] = []
var _playback: AudioStreamPlaybackPolyphonic
## Only varies the sound, never gameplay.
var _random := RandomNumberGenerator.new()
var _strength: float = 0.0
var _heard_strength: float = 0.0
## Smoothed change of strength per second, negative while easing back.
var _speed: float = 0.0
var _slice_wait: float = 0.0


func _ready() -> void:
	set_process(false)
	if clips.is_empty() or clips.size() != clip_ends.size():
		push_error("%s needs clips and one clip end for each." % get_path())
		return
	for clip in clips:
		if clip == null or clip.format != AudioStreamWAV.FORMAT_16_BITS or clip.stereo:
			push_error("%s needs mono clips imported as uncompressed PCM." % get_path())
			_forward.clear()
			_reversed.clear()
			return
		_cut(clip)
	var voices := AudioStreamPolyphonic.new()
	# Room for slices that are still finishing when a frame runs long.
	voices.polyphony = overlap * 2 + 2
	stream = voices


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var change := _strength - _heard_strength
	_heard_strength = _strength
	_speed = lerpf(_speed, change / delta, 1.0 - exp(-sharpness * delta))
	_slice_wait -= delta
	if absf(_speed) <= silent_speed or _slice_wait > 0.0:
		return
	# Carry the leftover, so slices stay evenly spaced at any frame rate.
	# Slices last longer in slow motion, so space them out to match.
	var slice_interval := slice_time / overlap / maxf(AudioServer.playback_speed_scale, 0.01)
	_slice_wait = maxf(_slice_wait, -slice_interval) + slice_interval
	_play_slice()


## Starts listening to a new draw, from rest.
func begin() -> void:
	if _forward.is_empty():
		return
	_strength = 0.0
	_heard_strength = 0.0
	_speed = 0.0
	_slice_wait = 0.0
	play()
	_playback = get_stream_playback()
	set_process(_playback != null)


func set_strength(strength: float) -> void:
	_strength = clampf(strength, 0.0, 1.0)


func end() -> void:
	set_process(false)
	_playback = null
	stop()


func _play_slice() -> void:
	var index := 0
	while index < clip_ends.size() - 1 and _heard_strength > clip_ends[index]:
		index += 1
	var start := 0.0 if index == 0 else clip_ends[index - 1]
	var part := clampf(inverse_lerp(start, clip_ends[index], _heard_strength), 0.0, 1.0)
	var slices: Array = _forward[index] if _speed > 0.0 else _reversed[index]
	var last := slices.size() - 1
	var spot := clampi(roundi(part * last) + _random.randi_range(-scatter, scatter), 0, last)
	var loudness := clampf(inverse_lerp(silent_speed, maxf(loud_speed, silent_speed + 0.01), absf(_speed)), 0.0, 1.0)
	_playback.play_stream(
		slices[spot], 0.0, linear_to_db(loudness), 1.0, AudioServer.PLAYBACK_TYPE_DEFAULT, bus
	)


## Cuts a clip into slices that fade in and out, so overlapping ones blend at an even volume.
func _cut(clip: AudioStreamWAV) -> void:
	var source := clip.data
	@warning_ignore("integer_division")
	var source_length := source.size() / 2
	var length := mini(int(slice_time * clip.mix_rate), source_length)
	var spots := maxi(int((source_length - length) / (slice_spacing * clip.mix_rate)), 0) + 1
	var fade := PackedFloat32Array()
	fade.resize(length)
	for i in length:
		# The fades of all overlapping slices add up to 1.
		fade[i] = (1.0 - cos(TAU * (i + 0.5) / length)) / overlap

	var forward: Array[AudioStreamWAV] = []
	var reversed: Array[AudioStreamWAV] = []
	for spot in spots:
		var offset := 0 if spots == 1 else roundi(float(spot) / (spots - 1) * (source_length - length))
		var samples := PackedByteArray()
		samples.resize(length * 2)
		for i in length:
			samples.encode_s16(i * 2, int(source.decode_s16((offset + i) * 2) * fade[i]))
		forward.append(_create_slice(samples, clip.mix_rate))
		# Reversing the bytes also swaps the two bytes of each sample, so swap those back.
		var backward := samples.duplicate()
		backward.reverse()
		backward.bswap16()
		reversed.append(_create_slice(backward, clip.mix_rate))
	_forward.append(forward)
	_reversed.append(reversed)


func _create_slice(samples: PackedByteArray, mix_rate: int) -> AudioStreamWAV:
	var slice := AudioStreamWAV.new()
	slice.format = AudioStreamWAV.FORMAT_16_BITS
	slice.mix_rate = mix_rate
	slice.data = samples
	return slice
