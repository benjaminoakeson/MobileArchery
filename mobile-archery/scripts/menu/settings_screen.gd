class_name SettingsScreen
extends MenuScreen
## Changes the settings of the game, in front of another screen. The button closes it.

@export var settings: GameSettings
@export var music_slider: Slider
@export var sfx_slider: Slider
@export var shot_preview_toggle: BaseButton
## Holds everything that is only for developers. Hidden in an exported release.
@export var developer_settings: Control


func _ready() -> void:
	super()
	if (
		settings == null or music_slider == null or sfx_slider == null
		or shot_preview_toggle == null or developer_settings == null
	):
		push_error("%s is missing parts." % get_path())
		return
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	# Saving on every step of a drag would write the file many times a second.
	music_slider.drag_ended.connect(_on_drag_ended)
	sfx_slider.drag_ended.connect(_on_drag_ended)
	shot_preview_toggle.toggled.connect(_on_shot_preview_toggled)
	confirmed.connect(close)


func open() -> void:
	music_slider.set_value_no_signal(settings.music_volume)
	sfx_slider.set_value_no_signal(settings.sfx_volume)
	shot_preview_toggle.set_pressed_no_signal(settings.shot_preview)
	developer_settings.visible = settings.has_developer_settings()
	super()


func _on_music_changed(value: float) -> void:
	settings.music_volume = value


func _on_sfx_changed(value: float) -> void:
	settings.sfx_volume = value


func _on_drag_ended(is_changed: bool) -> void:
	if is_changed:
		settings.save()


func _on_shot_preview_toggled(is_on: bool) -> void:
	settings.shot_preview = is_on
	settings.save()
