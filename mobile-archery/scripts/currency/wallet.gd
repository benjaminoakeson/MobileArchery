class_name Wallet
extends Node
## The player's currency. Saved on the device every time it changes.

const SECTION := "wallet"
const BALANCE_KEY := "balance"

@export var save_path: String = "user://wallet.cfg"

var balance: int = 0


func _ready() -> void:
	balance = maxi(SaveFile.read(save_path, SECTION, BALANCE_KEY, 0), 0)


## Adds an amount and saves right away, so it can't be lost by leaving the app.
func add(amount: int) -> void:
	if amount <= 0:
		return
	balance += amount
	SaveFile.write(save_path, SECTION, BALANCE_KEY, balance)
