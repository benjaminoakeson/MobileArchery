class_name Level
extends Node3D
## Root of a level. Moves between its preview and rounds of shots, and between the stages of its sets.
## Run on its own, without a menu, it goes straight into a round and keeps starting new ones.

## The round is over, with the score of every shot. They are in the order to count them in, target by target.
signal round_finished(scores: Array[ShotScore])
## Paid out currency worth this much has reached its goal on the screen.
signal currency_collected(value: int)
## The quiver was tapped during a round. The point is the middle of it, on the screen.
signal quick_menu_requested(point: Vector2)

enum State { PREVIEW, STARTING, READY, ROUND, FINISHED }

@export var player: Player
@export var arrow_system: ArrowSystem
@export var preview_camera: PreviewCamera
@export var shot_round: ShotRound
## Shows the targets that were hit after a round, its own one first. Leave empty to stay at the player's view.
@export var results_camera: ResultsCamera
## Pays out the points of a round. Leave empty for no currency.
@export var currency_spray: CurrencySpray
## Brings the currency to a goal on the screen. Leave empty to let it lie on the ground.
@export var currency_collector: CurrencyCollector
## Tapping it asks for the quick menu. Leave empty for no quick menu.
@export var quiver: Quiver

@export_group("Stages")
## Moves the player and the target to a stage. Leave empty for a level with only one place.
@export var spots: ShootingSpots
## Has the StageSets of this level as its children, in the order they are played.
@export var sets: Node

var _state := State.FINISHED


func _ready() -> void:
	if player == null or arrow_system == null or preview_camera == null or shot_round == null:
		push_error("%s is missing parts." % get_path())
		return
	preview_camera.handed_over.connect(_begin_round)
	shot_round.last_shot_fired.connect(_on_last_shot_fired)
	shot_round.finished.connect(_on_round_finished)
	if currency_collector != null:
		currency_collector.collected.connect(currency_collected.emit)
	if quiver != null:
		quiver.pressed.connect(_on_quiver_pressed)
	_begin_round()


## The sets of this level that have stages.
func get_sets() -> Array[StageSet]:
	var found: Array[StageSet] = []
	if spots == null or sets == null:
		return found
	for child in sets.get_children():
		var stage_set := child as StageSet
		if stage_set == null:
			continue
		if stage_set.stages.is_empty() or stage_set.stages.has(null):
			push_error("%s needs a shooting spot for every stage." % stage_set.get_path())
			continue
		found.append(stage_set)
	return found


## Shows the level from behind the player, cleared of earlier shots. Glides there unless it should cut.
## Goes to a stage first if there is one, which only looks right with a cut.
func show_preview(is_cut: bool = false, stage: ShootingSpot = null) -> void:
	_clear_round(is_cut)
	if stage != null:
		_go_to(stage)
	_state = State.PREVIEW
	preview_camera.show_view(is_cut)


## Cuts to the player at another stage. The round there starts with begin_stage().
func show_stage(stage: ShootingSpot) -> void:
	_clear_round(true)
	_go_to(stage)
	_state = State.READY
	player.camera.make_current()


## Starts the round at a stage that is shown.
func begin_stage() -> void:
	if _state == State.READY:
		_begin_round()


## Flies from the preview to the player and starts the round. Returns false outside the preview.
func start_round() -> bool:
	if _state != State.PREVIEW:
		return false
	_state = State.STARTING
	preview_camera.hand_over(player.camera)
	return true


## Sprays the points of a shot of the finished round out of its arrow, as currency.
func pay_shot(score: ShotScore) -> void:
	if currency_spray != null and _state == State.FINISHED and is_instance_valid(score.arrow):
		currency_spray.pay(score.get_total(), score.arrow)


## Jumps to another target that was hit in the finished round. Gliding there would go through plants.
func show_target(target: Target) -> void:
	if results_camera != null and _state == State.FINISHED:
		results_camera.show_view(target, true)


## Stops game time in the middle of a round. Leaving the round starts it again.
func set_paused(is_paused: bool) -> void:
	arrow_system.clock.paused = is_paused


## Shows where shots would go while drawing the bow. A testing aid.
func set_shot_preview_shown(is_shown: bool) -> void:
	player.is_preview_shown = is_shown


## Gives the player another bow.
func set_bow(bow: BowItem) -> void:
	player.hold_bow(bow.stats, bow.model)


## Gives the player other arrows.
func set_arrows(arrows: ArrowItem) -> void:
	player.load_arrows(arrows.stats, arrows.look)
	arrow_system.arrow_look = arrows.look
	if quiver != null:
		quiver.arrow_texture = arrows.quiver_picture


func pays_currency() -> bool:
	return currency_spray != null


## Sets where on the screen the currency of a round is brought to.
func set_currency_goal(goal: Control) -> void:
	if currency_collector != null:
		currency_collector.goal = goal


func _go_to(stage: ShootingSpot) -> void:
	spots.spot = stage.name
	player.point_bow()


func _clear_round(is_cut: bool) -> void:
	player.active = false
	shot_round.stop()
	if results_camera != null:
		results_camera.stop()
	if currency_spray != null:
		currency_spray.clear(is_cut)
	player.reset_aim(is_cut)
	arrow_system.clear()
	set_paused(false)


func _begin_round() -> void:
	_state = State.ROUND
	shot_round.begin()
	player.active = true


func _on_quiver_pressed() -> void:
	quick_menu_requested.emit(quiver.get_screen_center())


func _on_last_shot_fired() -> void:
	player.active = false


func _on_round_finished(scores: Array[ShotScore]) -> void:
	_state = State.FINISHED
	if round_finished.get_connections().is_empty():
		player.camera.make_current()
		_begin_round()
		return
	if results_camera == null:
		player.camera.make_current()
		round_finished.emit(scores)
		return
	var targets := _get_hit_targets(scores)
	results_camera.show_view(results_camera.target if targets.is_empty() else targets[0])
	round_finished.emit(_sort_by_target(scores, targets))


## Every target that was hit, once. The main one comes first, then the others in the order they were hit.
func _get_hit_targets(scores: Array[ShotScore]) -> Array[Target]:
	var targets: Array[Target] = []
	for score in scores:
		if score.target == null or targets.has(score.target):
			continue
		if score.target == results_camera.target:
			targets.push_front(score.target)
		else:
			targets.append(score.target)
	return targets


## Puts the shots at the same target together. Misses go with the first target.
func _sort_by_target(scores: Array[ShotScore], targets: Array[Target]) -> Array[ShotScore]:
	if targets.is_empty():
		return scores
	var sorted: Array[ShotScore] = []
	for target in targets:
		for score in scores:
			if score.target == target or (score.target == null and target == targets[0]):
				sorted.append(score)
	return sorted
