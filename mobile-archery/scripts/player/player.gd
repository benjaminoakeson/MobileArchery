class_name Player
extends Node3D
## Connects the player's parts: draw input, aim, camera and on-screen feedback.

signal shot_fired(shot: ShotData)

@export var clock: SimulationClock
## What the player shoots with until hold_bow() changes it, along with the bow model.
@export var bow: BowStats
## The same for load_arrows(). Leave empty for arrows of normal weight.
@export var arrows: ArrowStats
## Predicts shots for the preview. Leave empty for no preview.
@export var arrow_system: ArrowSystem
## Shows where the shot would go while drawing. A testing aid that the menu turns on and off.
@export var is_preview_shown: bool = false
## The camera is next to the bow, so arrows cross the center of the screen at only one distance, ignoring
## drop and curve. That is as far away as this, so that they go where the player points. Usually the target.
@export var aim_target: Node3D
## Distance in front of the camera where they cross without an aim target.
@export_range(1.0, 100.0, 0.1, "or_greater", "suffix:m") var aim_distance: float = 11.4

@export_group("Parts")
@export var draw_input: DrawInput
@export var aim: AimController
@export var camera: Camera3D
@export var arrow_spawn: Node3D
@export var draw_overlay: DrawOverlay
## Leave empty for no crosshair.
@export var crosshair: Crosshair
@export var shot_preview: ShotPreview
@export var draw_zoom: DrawZoom
@export var bow_model: BowModel
@export var bow_sounds: BowSounds

## Whether the player may shoot. Turning this off cancels the current draw.
var active: bool = true:
	set(value):
		active = value
		if is_node_ready():
			_update_draw_enabled()

## Leave empty for the look of the arrow in the bow scene.
var _arrow_look: ArrowLook
var _busy: bool = false
var _last_strength: float = 0.0
var _strength: float = 0.0
var _curve: float = 0.0
## Reused every frame while drawing.
var _preview_shot := ShotData.new()
var _preview_path := ShotPath.new()


func _ready() -> void:
	# Preview the shot after the aim and zoom have moved for this frame.
	process_priority = 50
	set_process(false)
	if bow == null:
		push_warning("%s has no BowStats, using defaults." % get_path())
		bow = BowStats.new()
	if arrows == null:
		arrows = ArrowStats.new()
	draw_input.full_draw_screen_fraction = bow.full_draw_screen_fraction
	draw_input.engaged.connect(_on_draw_engaged)
	draw_input.drawn.connect(_on_draw_changed)
	draw_input.released.connect(_on_draw_released)
	draw_input.cancelled.connect(_on_draw_cancelled)
	bow_model.clock = clock
	point_bow()
	if clock != null:
		clock.paused_changed.connect(_on_clock_paused_changed)
	_update_draw_enabled()


func _process(_delta: float) -> void:
	# Letting go this early cancels, so there is no shot to show.
	if _strength < draw_input.minimum_strength:
		shot_preview.hide()
		return
	_set_up_shot(_preview_shot, _strength, _curve)
	arrow_system.predict(_preview_shot, _preview_path)
	shot_preview.show_shot(_preview_path, camera, _get_aim_distance())


## Blocks drawing the bow, for example while the camera is following a shot.
func set_busy(is_busy: bool) -> void:
	_busy = is_busy
	if not _busy:
		bow_model.set_arrow_nocked(true)
	_update_draw_enabled()


## Puts another bow in the player's hands. A draw with the old one is cancelled.
func hold_bow(stats: BowStats, model: PackedScene) -> void:
	if stats == null or model == null:
		push_error("%s needs both the stats and the model of a bow." % get_path())
		return
	draw_input.cancel()
	bow = stats
	draw_input.full_draw_screen_fraction = bow.full_draw_screen_fraction
	if bow_model.scene_file_path == model.resource_path:
		return
	var root := model.instantiate()
	var new_model := root as BowModel
	if new_model == null:
		push_error("%s needs a BowModel as its root." % model.resource_path)
		root.free()
		return
	new_model.clock = clock
	arrow_spawn.add_child(new_model)
	new_model.set_arrow_nocked(bow_model.nocked_arrow.visible)
	new_model.set_arrow_look(_arrow_look)
	bow_model.queue_free()
	bow_model.hide()
	bow_model = new_model


## Gives the player other arrows. A draw with the old ones is cancelled.
func load_arrows(stats: ArrowStats, look: ArrowLook) -> void:
	if stats == null or look == null:
		push_error("%s needs both the stats and the look of the arrows." % get_path())
		return
	draw_input.cancel()
	arrows = stats
	_arrow_look = look
	bow_model.set_arrow_look(look)


## Holds the bow along the shot. The camera turns with it, so this stays right until the aim target or the
## player is moved.
func point_bow() -> void:
	arrow_spawn.look_at(_get_aim_point())


## Turns the aim back to straight ahead, at once if nobody sees it.
func reset_aim(is_instant: bool = false) -> void:
	aim.recenter(is_instant)


## Shows the bow as it was drawn for the last shot, for replays. Turning it off puts it at rest.
func show_last_draw(is_shown: bool) -> void:
	bow_model.set_draw(_last_strength if is_shown else 0.0)


## Lets the string go without shooting, for replays.
func release_string() -> void:
	bow_model.release()
	bow_sounds.play_launch()


func _on_draw_engaged(anchor: Vector2) -> void:
	aim.engaged = true
	_strength = 0.0
	_curve = 0.0
	set_process(is_preview_shown and arrow_system != null and shot_preview != null)
	bow_model.set_draw(0.0)
	bow_model.set_arrow_nocked(true)
	draw_overlay.begin_draw(anchor, draw_input.get_deadzone_pixels())
	if crosshair != null:
		crosshair.begin_draw()
	bow_sounds.begin_draw()


func _on_draw_changed(handle: Vector2, strength: float, curve: float) -> void:
	_strength = strength
	_curve = curve
	draw_overlay.update_draw(handle, strength, curve)
	if crosshair != null:
		crosshair.update_draw(strength, curve)
	draw_zoom.strength = strength
	bow_model.set_draw(strength)
	bow_sounds.update_draw(strength)


func _on_draw_released(strength: float, curve: float) -> void:
	_end_draw()
	_last_strength = strength
	bow_model.set_arrow_nocked(false)
	bow_model.release()
	bow_sounds.play_launch()
	var shot := ShotData.new()
	_set_up_shot(shot, strength, curve)
	shot_fired.emit(shot)


func _on_draw_cancelled() -> void:
	_end_draw()
	bow_model.relax()


## Fills in the shot that letting go right now would fire.
func _set_up_shot(shot: ShotData, strength: float, curve: float) -> void:
	var arrow_speed := bow.get_speed(strength, draw_input.minimum_strength) * arrows.get_speed_factor()
	shot.origin = arrow_spawn.global_position
	var direction := shot.origin.direction_to(_get_aim_point())
	shot.velocity = direction * arrow_speed
	# Curve sideways along the ground, never up or down.
	var right := direction.cross(Vector3.UP).normalized()
	shot.curve_acceleration = right * bow.get_curve_acceleration(curve, arrow_speed)
	shot.spin = bow.get_spin(curve)
	shot.glance_loss = arrows.get_glance_loss()


func _get_aim_point() -> Vector3:
	return camera.global_position - camera.global_basis.z.normalized() * _get_aim_distance()


## The camera's distance to the aim target while that is in the center of the screen. Worked out from the
## point the aim turns around, so it stays the same wherever the player looks.
func _get_aim_distance() -> float:
	if not is_instance_valid(aim_target):
		return aim_distance
	var offset := camera.position
	var reach := aim.global_position.distance_squared_to(aim_target.global_position)
	return offset.z + sqrt(maxf(reach - offset.x * offset.x - offset.y * offset.y, 1.0))


func _end_draw() -> void:
	aim.engaged = false
	set_process(false)
	if shot_preview != null:
		shot_preview.hide()
	draw_overlay.end_draw()
	if crosshair != null:
		crosshair.end_draw()
	draw_zoom.strength = 0.0
	bow_sounds.end_draw()


func _on_clock_paused_changed(_is_paused: bool) -> void:
	_update_draw_enabled()


func _update_draw_enabled() -> void:
	draw_input.enabled = active and not _busy and (clock == null or not clock.paused)
