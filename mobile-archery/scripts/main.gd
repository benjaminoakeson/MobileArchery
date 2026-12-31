class_name Main
extends Node
## Runs the game's loop: the menu in front of a live view of a set, its stages with the score after each
## of them, and back to the menu. The quick menu can leave a set early. Clouds cover every change of place.
## The level stays loaded throughout, since all of its sets are in the same scene.

@export var level_scene: PackedScene
## The level is added here.
@export var level_parent: Node
@export var preview_screen: PreviewScreen
@export var results_screen: ResultsScreen
@export var settings_screen: SettingsScreen
@export var quick_menu: QuickMenu
@export var clouds: CloudCover
@export var music: MusicPlayer
@export var wallet: Wallet
@export var progress: SetProgress
@export var profile: PlayerProfile
@export var settings: GameSettings
@export var equipment: Equipment

@export_group("Results Button")
@export var next_text: String = "Next"
@export var menu_text: String = "Menu"

var _level: Level
var _sets: Array[StageSet] = []
var _set_index: int = 0
var _stage_index: int = 0
## Points of the stages of this set that were played so far.
var _set_total: int = 0
## Whether the clouds are for the next stage. Otherwise they are for the menu.
var _is_next_stage: bool = false


func _ready() -> void:
	if (
		level_scene == null or level_parent == null or preview_screen == null
		or results_screen == null or results_screen.wallet_display == null or clouds == null
		or music == null or wallet == null or progress == null or settings_screen == null
		or profile == null or settings == null or quick_menu == null or equipment == null
	):
		push_error("%s is missing parts." % get_path())
		return
	_level = level_scene.instantiate() as Level
	if _level == null:
		push_error("%s needs a scene with a Level as its root." % get_path())
		return
	level_parent.add_child(_level)
	_sets = _level.get_sets()
	if _sets.is_empty():
		push_error("%s has no sets of stages to play." % _level.get_path())
		return
	_level.round_finished.connect(_on_round_finished)
	_level.currency_collected.connect(results_screen.wallet_display.add)
	_level.set_currency_goal(results_screen.wallet_display.opening)
	_level.quick_menu_requested.connect(_on_quick_menu_requested)
	results_screen.shot_shown.connect(_level.pay_shot)
	results_screen.target_changed.connect(_level.show_target)
	settings.shot_preview_changed.connect(_level.set_shot_preview_shown)
	_level.set_shot_preview_shown(settings.is_shot_preview_shown())
	preview_screen.confirmed.connect(_on_play_confirmed)
	preview_screen.browsed.connect(_on_set_browsed)
	preview_screen.profile_pressed.connect(settings_screen.open)
	preview_screen.equipment_page.chosen.connect(equipment.equip)
	equipment.changed.connect(_update_equipment)
	_update_equipment()
	results_screen.confirmed.connect(_on_results_confirmed)
	quick_menu.confirmed.connect(_on_exit_confirmed)
	quick_menu.dismissed.connect(_level.set_paused.bind(false))
	clouds.covered.connect(_on_clouds_covered)
	clouds.opened.connect(_on_clouds_opened)
	_set_index = progress.get_next_index(_sets)
	_show_preview()


## Shows the first stage of the set behind the menu.
func _show_preview() -> void:
	_level.show_preview(true, _sets[_set_index].stages[0])
	_update_menu()
	preview_screen.show_profile(profile)
	preview_screen.show_balance(wallet.balance)
	preview_screen.open()
	music.fade_in()


func _update_menu() -> void:
	var is_locked := not progress.is_unlocked(_sets, _set_index)
	preview_screen.show_set(
		_sets[_set_index].get_title(),
		_set_index > 0,
		_set_index < _sets.size() - 1,
		_sets[_set_index - 1].get_title() if is_locked else ""
	)


func _update_equipment() -> void:
	preview_screen.equipment_page.show_equipment(equipment)
	var bow := equipment.get_equipped(EquipmentItem.Slot.BOW) as BowItem
	var arrows := equipment.get_equipped(EquipmentItem.Slot.ARROWS) as ArrowItem
	if bow == null or arrows == null:
		push_error("%s needs a BowItem for the bow and an ArrowItem for the arrows." % equipment.get_path())
		return
	_level.set_bow(bow)
	_level.set_arrows(arrows)


## The menu changes right away and stays in front of the clouds, so arrows can be pressed quickly.
func _on_set_browsed(step: int) -> void:
	_set_index = clampi(_set_index + step, 0, _sets.size() - 1)
	_update_menu()
	_is_next_stage = false
	clouds.cover()


func _on_play_confirmed() -> void:
	# The view behind the clouds is still that of another set.
	if clouds.is_closing() or not progress.is_unlocked(_sets, _set_index):
		return
	if _level.start_round():
		_stage_index = 0
		_set_total = 0
		preview_screen.close()
		music.fade_out()


func _on_quick_menu_requested(point: Vector2) -> void:
	# Already on the way out.
	if clouds.is_closing():
		return
	_level.set_paused(true)
	quick_menu.open_at(point)


## Leaves the set without finishing it. The game stays paused until the clouds hide it, so that nothing can
## happen on the way out.
func _on_exit_confirmed() -> void:
	quick_menu.close()
	_is_next_stage = false
	clouds.cover()


func _on_round_finished(scores: Array[ShotScore]) -> void:
	var total := 0
	for score in scores:
		total += score.get_total()
	_set_total += total
	var old_balance := wallet.balance
	if _level.pays_currency():
		# Everything is earned right away. What flies into the bag only catches up with it, so nothing
		# is lost by leaving early.
		wallet.add(total)
	results_screen.wallet_display.show_amount(old_balance, wallet.balance)
	if _is_last_stage():
		progress.complete(_sets[_set_index])
		var xp_steps := profile.complete_set(_set_total)
		results_screen.show_scores(scores, menu_text, _set_total, xp_steps)
	else:
		results_screen.show_scores(scores, next_text)


func _on_results_confirmed() -> void:
	results_screen.wallet_display.finish()
	results_screen.close()
	_is_next_stage = not _is_last_stage()
	if _is_next_stage:
		_stage_index += 1
	clouds.cover()


func _on_clouds_covered() -> void:
	if _is_next_stage:
		_level.show_stage(_sets[_set_index].stages[_stage_index])
	else:
		_show_preview()


func _on_clouds_opened() -> void:
	if _is_next_stage:
		_is_next_stage = false
		_level.begin_stage()


func _is_last_stage() -> bool:
	return _stage_index >= _sets[_set_index].stages.size() - 1
