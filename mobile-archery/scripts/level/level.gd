class_name Level
extends Node3D
## Root of a level. Moves between its preview and a round of shots.
## Run on its own, without a menu, it goes straight into a round and keeps starting new ones.

## The round is over, with the points of every shot in order.
signal round_finished(shot_points: PackedInt32Array)
## Paid out currency worth this much has reached its goal on the screen.
signal currency_collected(value: int)

enum State { PREVIEW, STARTING, ROUND, FINISHED }

@export var player: Player
@export var arrow_system: ArrowSystem
@export var preview_camera: PreviewCamera
@export var shot_round: ShotRound
## Shows the target after a round. Leave empty to stay at the player's view.
@export var results_camera: ResultsCamera
## Pays out the points of a round. Leave empty for no currency.
@export var currency_spray: CurrencySpray
## Brings the currency to a goal on the screen. Leave empty to let it lie on the ground.
@export var currency_collector: CurrencyCollector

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
	_begin_round()


## Shows the level from behind the player, cleared of earlier shots. Glides there unless it should cut.
func show_preview(is_cut: bool = false) -> void:
	_state = State.PREVIEW
	player.active = false
	shot_round.stop()
	if results_camera != null:
		results_camera.stop()
	preview_camera.show_view(is_cut)
	if currency_spray != null:
		currency_spray.clear(is_cut)
	player.reset_aim()
	arrow_system.clear()


## Flies from the preview to the player and starts the round. Returns false outside the preview.
func start_round() -> bool:
	if _state != State.PREVIEW:
		return false
	_state = State.STARTING
	preview_camera.hand_over(player.camera)
	return true


## Sprays the points of a shot of the finished round out of its arrow, as currency.
func pay_shot(shot: int) -> void:
	if currency_spray != null and _state == State.FINISHED:
		currency_spray.pay(shot_round.get_points(shot), shot_round.get_arrow(shot))


func pays_currency() -> bool:
	return currency_spray != null


## Sets where on the screen the currency of a round is brought to.
func set_currency_goal(goal: Control) -> void:
	if currency_collector != null:
		currency_collector.goal = goal


func _begin_round() -> void:
	_state = State.ROUND
	shot_round.begin()
	player.active = true


func _on_last_shot_fired() -> void:
	player.active = false


func _on_round_finished(shot_points: PackedInt32Array) -> void:
	_state = State.FINISHED
	if round_finished.get_connections().is_empty():
		_begin_round()
		return
	if results_camera != null:
		results_camera.show_view()
	round_finished.emit(shot_points)
