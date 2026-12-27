class_name Main
extends Node
## Runs the game's loop: level preview, a round of shots, the score, and back to the preview.
## The level stays loaded throughout, so every change is a camera move instead of a cut.

@export var level_scene: PackedScene
## The level is added here.
@export var level_parent: Node
@export var preview_screen: MenuScreen
@export var results_screen: ResultsScreen
@export var music: MusicPlayer

var _level: Level


func _ready() -> void:
	if (
		level_scene == null or level_parent == null or preview_screen == null
		or results_screen == null or music == null
	):
		push_error("%s is missing parts." % get_path())
		return
	_level = level_scene.instantiate() as Level
	if _level == null:
		push_error("%s needs a scene with a Level as its root." % get_path())
		return
	level_parent.add_child(_level)
	_level.round_finished.connect(results_screen.show_points)
	results_screen.shot_shown.connect(_level.pay_shot)
	preview_screen.confirmed.connect(_on_play_confirmed)
	results_screen.confirmed.connect(_on_menu_confirmed)
	_show_preview(true)


func _show_preview(is_cut: bool) -> void:
	_level.show_preview(is_cut)
	preview_screen.open()
	music.fade_in()


func _on_play_confirmed() -> void:
	if _level.start_round():
		preview_screen.close()
		music.fade_out()


func _on_menu_confirmed() -> void:
	results_screen.close()
	_show_preview(false)
