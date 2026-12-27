class_name Wallet
extends Node
## The player's currency. Saved on the device every time it changes.

const SECTION := "wallet"
const BALANCE_KEY := "balance"

@export var save_path: String = "user://wallet.cfg"

var balance: int = 0


func _ready() -> void:
	_load()


## Adds an amount and saves right away, so it can't be lost by leaving the app.
func add(amount: int) -> void:
	if amount <= 0:
		return
	balance += amount
	_save()


func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := ConfigFile.new()
	var error := file.load(save_path)
	var saved: Variant = file.get_value(SECTION, BALANCE_KEY, null) if error == OK else null
	if saved is int and saved >= 0:
		balance = saved
		return
	push_error("%s can't read %s. Starting empty and keeping a copy of the file." % [get_path(), save_path])
	DirAccess.copy_absolute(save_path, save_path + ".broken")


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, BALANCE_KEY, balance)
	# Written next to the old file first, so being closed halfway never damages the save.
	var new_path := save_path + ".new"
	var error := file.save(new_path)
	if error == OK:
		error = DirAccess.rename_absolute(new_path, save_path)
	if error != OK:
		push_error("%s can't save to %s: %s" % [get_path(), save_path, error_string(error)])
