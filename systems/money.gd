extends Node

signal balance_changed(new_balance: int)
## Coins came in. now asks the HUD to show it right away, even with the game paused, like a shop sale
signal gained(amount: int, now: bool)
## Coins went out, like a purchase
signal spent(amount: int)

## Coins a new game starts with
const START_BALANCE := 100

var _balance: int = 0

var balance: int:
	get:
		return _balance

func _ready() -> void:
	Save.register("money", self)

func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= _balance

func add(amount: int, now: bool = false) -> void:
	if amount < 0:
		push_error("Money.add expects a non-negative amount")
		return
	if amount == 0:
		return
	_balance += amount
	# Before balance_changed, so the HUD knows these coins are still to count in
	gained.emit(amount, now)
	balance_changed.emit(_balance)

func spend(amount: int) -> bool:
	if amount < 0:
		push_error("Money.spend expects a non-negative amount")
		return false
	if not can_afford(amount):
		return false
	if amount == 0:
		return false
	_balance -= amount
	# Before balance_changed, so the HUD knows these coins are still to count off
	spent.emit(amount)
	balance_changed.emit(_balance)
	return true

## Restore from save. Skips can_afford
func set_balance(value: int) -> void:
	if value < 0:
		push_error("Money.set_balance expects a non negative balance")
		return
	if value == _balance:
		return
	_balance = value
	balance_changed.emit(_balance)

func save_state() -> Dictionary:
	return {"balance": _balance}

## New Game passes {}, so no balance means a fresh start
func load_state(data: Dictionary) -> void:
	set_balance(int(data.get("balance", START_BALANCE)))
