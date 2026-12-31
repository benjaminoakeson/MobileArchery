class_name HitSoundPlayer
extends AudioStreamPlayer
## Plays the hit sound of whatever surface an arrow landed in, broke on or glanced off, equally loud at
## any distance.
## Soft surfaces close to where the arrow was shot from get an extra sound on top.

## Plays the extra sound, so both can be heard at once. Leave empty for no close hits.
@export var close_player: AudioStreamPlayer
## Hits up to this far from where the arrow was shot count as close.
@export_range(0.0, 50.0, 0.1, "or_greater", "suffix:m") var close_distance: float = 5.0


func play_hit(arrow: Arrow) -> void:
	if not is_instance_valid(arrow) or not is_instance_valid(arrow.hit_surface):
		return
	_play_on(self, _get_hit_sound(arrow))
	if close_player != null and arrow.hit_distance <= close_distance:
		_play_on(close_player, arrow.hit_data.close_hit_sound)


func play_glance(_arrow: Arrow, data: SurfaceData) -> void:
	_play_on(self, data.hit_sound)


## A bullseye or a hit on the outline replaces the sound of the surface.
func _get_hit_sound(arrow: Arrow) -> AudioStream:
	var target: Target = arrow.hit_surface.target
	if target != null and target.bullseye_sound != null:
		if target.is_bullseye(arrow.hit_local_point) or target.is_outline(arrow.hit_local_point):
			return target.bullseye_sound
	return arrow.hit_data.hit_sound


func _play_on(player: AudioStreamPlayer, sound: AudioStream) -> void:
	if sound == null:
		return
	if player.stream != sound:
		player.stream = sound
	player.play()
