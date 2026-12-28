class_name GameSettings
extends Node
## The player's settings. They work as soon as they change, and are saved on the device with save().
## The values in the scene are the defaults.

signal shot_preview_changed(is_shown: bool)

const SECTION := "settings"
const VALUES_KEY := "values"
const MUSIC_VOLUME_KEY := "music_volume"
const SFX_VOLUME_KEY := "sfx_volume"
const SHOT_PREVIEW_KEY := "shot_preview"

@export var save_path: String = "user://settings.cfg"

@export_group("Sound")
@export_range(0.0, 1.0, 0.01) var music_volume: float = 1.0:
	set(value):
		music_volume = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_set_bus_volume(music_bus, music_volume)
@export_range(0.0, 1.0, 0.01) var sfx_volume: float = 1.0:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
		if is_node_ready():
			_set_bus_volume(sfx_bus, sfx_volume)
@export var music_bus: StringName = &"Music"
@export var sfx_bus: StringName = &"SFX"

@export_group("Developer")
## Shows where a shot would go while drawing the bow. Does nothing in an exported release.
@export var shot_preview: bool = false:
	set(value):
		shot_preview = value
		if is_node_ready():
			shot_preview_changed.emit(is_shot_preview_shown())


func _ready() -> void:
	var saved: Dictionary = SaveFile.read(save_path, SECTION, VALUES_KEY, {})
	music_volume = _get_saved(saved, MUSIC_VOLUME_KEY, music_volume)
	sfx_volume = _get_saved(saved, SFX_VOLUME_KEY, sfx_volume)
	shot_preview = _get_saved(saved, SHOT_PREVIEW_KEY, shot_preview)
	_set_bus_volume(music_bus, music_volume)
	_set_bus_volume(sfx_bus, sfx_volume)


func save() -> void:
	SaveFile.write(save_path, SECTION, VALUES_KEY, {
		MUSIC_VOLUME_KEY: music_volume,
		SFX_VOLUME_KEY: sfx_volume,
		SHOT_PREVIEW_KEY: shot_preview,
	})


## Whether developer settings can be used at all.
func has_developer_settings() -> bool:
	return OS.is_debug_build()


func is_shot_preview_shown() -> bool:
	return shot_preview and has_developer_settings()


## The default, if the setting wasn't saved yet or has another type.
func _get_saved(saved: Dictionary, key: String, default: Variant) -> Variant:
	var value: Variant = saved.get(key, default)
	return value if typeof(value) == typeof(default) else default


func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		push_error("%s needs an audio bus called %s." % [get_path(), bus])
		return
	AudioServer.set_bus_volume_linear(index, volume)
