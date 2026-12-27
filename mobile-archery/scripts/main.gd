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
@export var wallet: Wallet

var _level: Level


func _ready() -> void:
	if (
		level_scene == null or level_parent == null or preview_screen == null
		or results_screen == null or results_screen.wallet_display == null or music == null
		or wallet == null
	):
		push_error("%s is missing parts." % get_path())
		return
	_level = level_scene.instantiate() as Level
	if _level == null:
		push_error("%s needs a scene with a Level as its root." % get_path())
		return
	level_parent.add_child(_level)
	_level.round_finished.connect(_on_round_finished)
	_level.currency_collected.connect(results_screen.wallet_display.add)
	_level.set_currency_goal(results_screen.wallet_display.opening)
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


func _on_round_finished(shot_points: PackedInt32Array) -> void:
	var old_balance := wallet.balance
	if _level.pays_currency():
		var total := 0
		for points in shot_points:
			total += points
		# Everything is earned right away. What flies into the bag only catches up with it, so nothing
		# is lost by leaving early.
		wallet.add(total)
	results_screen.wallet_display.show_amount(old_balance, wallet.balance)
	results_screen.show_points(shot_points)


func _on_menu_confirmed() -> void:
	results_screen.wallet_display.finish()
	results_screen.close()
	_show_preview(false)
