class_name PreviewScreen
extends MenuScreen
## The menu in front of the live view of a level, with three pages: the shop, the levels and the equipment.
## The levels page has arrows to look through the sets, and a button to play the one that is shown. A locked
## set can be looked at but not played.
## Above every page are the player's profile, which opens the settings, and currency.

## An arrow was pressed: -1 for the set before this one, 1 for the one after it.
signal browsed(step: int)
## The player's profile was pressed.
signal profile_pressed

@export var previous_button: Button
@export var next_button: Button
@export var title_label: Label
## Says how to unlock a locked set.
@export var hint_label: Label
@export var profile_button: ProfileButton
## Shows how much currency the player has.
@export var balance_label: Label
@export var tabs: MenuTabs
@export var equipment_page: EquipmentPage

@export_group("Locked")
@export var locked_text: String = "Locked"
## With %s for the title of the set to complete first.
@export var hint_text: String = "Complete %s to unlock"
@export var locked_icon: Texture2D
## Look of the button, from the theme.
@export var locked_look: StringName = &"LockedButton"

var _play_text: String


func _ready() -> void:
	super()
	if (
		previous_button == null or next_button == null or title_label == null or hint_label == null
		or profile_button == null or balance_label == null or tabs == null or equipment_page == null
	):
		push_error("%s is missing parts." % get_path())
		return
	_play_text = button.text
	previous_button.pressed.connect(_browse.bind(-1))
	next_button.pressed.connect(_browse.bind(1))
	profile_button.pressed.connect(_on_profile_pressed)


func open() -> void:
	# It can be opened again while it is still open, after looking at another set.
	if not _is_open:
		tabs.go_home()
	super()


## Shows one set. With the title of another set in locked_by, it is locked until that one is completed.
func show_set(title: String, has_previous: bool, has_next: bool, locked_by: String = "") -> void:
	var is_locked := not locked_by.is_empty()
	title_label.text = title
	previous_button.visible = has_previous
	next_button.visible = has_next
	hint_label.visible = is_locked
	if is_locked:
		hint_label.text = hint_text % locked_by
	button.disabled = is_locked
	button.text = locked_text if is_locked else _play_text
	button.icon = locked_icon if is_locked else null
	button.theme_type_variation = locked_look if is_locked else &""


func show_profile(profile: PlayerProfile) -> void:
	profile_button.show_progress(profile.current)


func show_balance(amount: int) -> void:
	balance_label.text = str(amount)


func _browse(step: int) -> void:
	if _is_open:
		browsed.emit(step)


func _on_profile_pressed() -> void:
	if _is_open:
		profile_pressed.emit()
