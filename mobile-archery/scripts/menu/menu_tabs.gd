class_name MenuTabs
extends Control
## Pages that lie side by side, with a button for each. Slides to the page whose button is pressed. The pages
## are its children, in the same order as the buttons.

@export var buttons: Array[BaseButton] = []
## The page to start on, counted from 0.
@export_range(0, 10) var home_page: int = 1
## Darkens what is behind the menu on every page except the home page, where it has to be seen.
@export var shade: CanvasItem
@export_range(0.05, 2.0, 0.05, "suffix:s") var slide_time: float = 0.35

var _pages: Array[Control] = []
var _page: int = 0
## The page that is in view right now. In between two of them while sliding.
var _shown: float = 0.0
var _tween: Tween


func _ready() -> void:
	for child in get_children():
		_pages.append(child as Control)
	if shade == null or buttons.size() != _pages.size() or _pages.has(null) or home_page >= _pages.size():
		push_error("%s needs a shade, a home page and a button for each of its pages." % get_path())
		return
	var group := ButtonGroup.new()
	for i in buttons.size():
		_pages[i].offset_transform_enabled = true
		buttons[i].toggle_mode = true
		buttons[i].button_group = group
		buttons[i].pressed.connect(show_page.bind(i))
	go_home()


## Shows the home page at once.
func go_home() -> void:
	if _tween != null:
		_tween.kill()
	_select(home_page)
	_slide(home_page)


func show_page(page: int) -> void:
	if page == _page:
		return
	_select(page)
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_slide, _shown, float(page), slide_time)


func _select(page: int) -> void:
	_page = page
	buttons[page].set_pressed_no_signal(true)
	for i in _pages.size():
		# Only the page it slides to can be touched.
		_pages[i].mouse_behavior_recursive = (
			MOUSE_BEHAVIOR_INHERITED if i == page else MOUSE_BEHAVIOR_DISABLED
		)


func _slide(shown: float) -> void:
	_shown = shown
	for i in _pages.size():
		_pages[i].offset_transform_position_ratio = Vector2(i - shown, 0.0)
		_pages[i].visible = absf(i - shown) < 1.0
	shade.modulate.a = minf(absf(shown - home_page), 1.0)
	shade.visible = shade.modulate.a > 0.0
