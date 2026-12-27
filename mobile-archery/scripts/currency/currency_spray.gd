class_name CurrencySpray
extends Node3D
## Pays out points as currency that sprays out of the back of an arrow and piles up on the ground.
## Visual only, and slows and pauses with the game. Pieces are pooled.

## A piece has come to rest. It stays there unless it is taken out.
signal landed(item: CurrencyItem)

@export var clock: SimulationClock
## What it pays with. An amount is paid with the most valuable pieces that fit in it, so this needs
## one with a value of 1.
@export var currencies: Array[CurrencyData] = []
## Pieces of each currency made ahead of time. More are added if they run out.
@export_range(0, 64) var pool_size: int = 12
## Compared to the size of the models.
@export_range(0.05, 3.0, 0.01) var item_size: float = 0.6

@export_group("Launch")
## Speed out of the back of the arrow.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var out_speed: float = 0.3
## Speed sideways, evenly spread around the arrow.
@export_range(0.0, 10.0, 0.05, "suffix:m/s") var spread_speed: float = 0.45
## Extra speed upward.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var up_speed: float = 1.9
## How much the speed and direction of each piece can differ.
@export_range(0.0, 1.0, 0.01) var variation: float = 0.2
@export_range(0.0, 10.0, 0.1, "suffix:turns/s") var spin_speed: float = 1.2
## Time between one piece and the next.
@export_range(0.0, 0.5, 0.01, "suffix:s") var stagger_time: float = 0.08
## Compared to normal gravity. Less keeps pieces in the air for longer.
@export_range(0.05, 2.0, 0.05) var fall_scale: float = 0.65

@export_group("Landing")
## A piece slower than this counts as lying still.
@export_range(0.01, 2.0, 0.01, "suffix:m/s") var still_speed: float = 0.15
## Time a piece has to lie still to count as landed.
@export_range(0.05, 3.0, 0.05, "suffix:s") var rest_time: float = 0.25
## Counts as landed after this long, even if it still rolls.
@export_range(0.5, 20.0, 0.5, "suffix:s") var longest_fall_time: float = 4.0

@export_group("Clearing")
## Time to shrink away when the pieces are cleared.
@export_range(0.01, 5.0, 0.01, "suffix:s") var shrink_time: float = 0.3

## The unused pieces of each of the currencies.
var _pools: Array[Array] = []
var _used: Array[CurrencyItem] = []
var _random := RandomNumberGenerator.new()
var _shrink_left: float = 0.0
var _is_clearing: bool = false


func _ready() -> void:
	set_process(false)
	if clock == null:
		push_error("%s needs a clock." % get_path())
		return
	clock.speed_changed.connect(_on_clock_changed)
	clock.paused_changed.connect(_on_clock_changed)
	currencies = currencies.filter(_is_usable)
	currencies.sort_custom(func(a: CurrencyData, b: CurrencyData) -> bool: return a.value > b.value)
	if currencies.is_empty() or currencies[-1].value != 1:
		push_error("%s needs a currency with a value of 1 to pay every amount." % get_path())
	for kind in currencies.size():
		_pools.append([])
		for i in pool_size:
			var item := _create_item(kind)
			if item == null:
				break
			_pools[kind].append(item)


func _process(delta: float) -> void:
	var time := clock.scale_delta(delta)
	if _is_clearing:
		_shrink_left -= time
		if _shrink_left <= 0.0:
			clear(true)
			return
		for item in _used:
			item.set_model_size(item_size * _shrink_left / shrink_time)
		return
	var is_busy := false
	# Backward, because a piece that lands can be taken out.
	for i in range(_used.size() - 1, -1, -1):
		var item := _used[i]
		if item.wait(time, _get_speed()):
			is_busy = true
		elif item.check_landed(time, still_speed, rest_time, longest_fall_time):
			landed.emit(item)
		elif not item.has_landed():
			is_busy = true
	if not is_busy:
		set_process(false)


## Sprays an amount out of the back of an arrow. Earlier pieces stay where they are.
func pay(amount: int, arrow: Arrow) -> void:
	if clock == null or amount <= 0 or not is_instance_valid(arrow):
		return
	if _is_clearing:
		clear(true)
	var first := _used.size()
	for kind in currencies.size():
		@warning_ignore("integer_division")
		var pieces := amount / currencies[kind].value
		amount -= pieces * currencies[kind].value
		for i in pieces:
			_take_item(kind)
	var from := arrow.get_tail()
	var back := arrow.global_basis.z.normalized()
	var side := back.cross(Vector3.UP if absf(back.y) < 0.99 else Vector3.BACK).normalized()
	# From the hit itself, so the same shot always pays out the same way.
	_random.seed = hash(arrow.hit_local_point)
	var first_angle := _random.randf() * TAU
	var count := _used.size() - first
	for i in count:
		var angle := first_angle + TAU * (i + _vary()) / count
		var sideways := side.rotated(back, angle)
		var velocity := (
			back * out_speed * (1.0 + _vary())
			+ sideways * spread_speed * (1.0 + _vary())
			+ Vector3.UP * up_speed * (1.0 + _vary())
		)
		# Tumbles in the direction it flies.
		var spin := back.cross(sideways) * spin_speed * TAU * (1.0 + _vary())
		var item := _used[first + i]
		item.set_size(item_size)
		item.throw(from, velocity, spin, _random.randf() * TAU, fall_scale, i * stagger_time)
	if count > 0:
		set_process(true)


## Hands over a piece, which then isn't cleared with the others. Give it back with put_back().
func take_out(item: CurrencyItem) -> void:
	_used.erase(item)


## Puts away a piece that was taken out, to be used again.
func put_back(item: CurrencyItem) -> void:
	item.put_away()
	_pools[item.kind].append(item)


func get_value(item: CurrencyItem) -> int:
	return currencies[item.kind].value


## Takes all pieces away, shrinking first unless it should happen at once.
func clear(is_instant: bool = false) -> void:
	if not is_instant and not _used.is_empty():
		if not _is_clearing:
			_is_clearing = true
			_shrink_left = shrink_time
			set_process(true)
		return
	for item in _used:
		put_back(item)
	_used.clear()
	_is_clearing = false
	set_process(false)


func _take_item(kind: int) -> void:
	var item: CurrencyItem = _create_item(kind) if _pools[kind].is_empty() else _pools[kind].pop_back()
	if item != null:
		_used.append(item)


func _create_item(kind: int) -> CurrencyItem:
	var node := currencies[kind].scene.instantiate()
	var item := node as CurrencyItem
	if item == null:
		push_error("%s needs scenes with a CurrencyItem as their root." % get_path())
		node.free()
		return null
	if currencies[kind].material != null:
		item.set_material(currencies[kind].material)
	item.kind = kind
	add_child(item)
	return item


func _get_speed() -> float:
	return 0.0 if clock.paused else clock.speed


func _on_clock_changed(_value: Variant) -> void:
	for item in _used:
		item.match_speed(_get_speed())


func _is_usable(currency: CurrencyData) -> bool:
	if currency != null and currency.scene != null and currency.value > 0:
		return true
	push_error("%s has a currency without a scene or value." % get_path())
	return false


func _vary() -> float:
	return _random.randf_range(-variation, variation)
