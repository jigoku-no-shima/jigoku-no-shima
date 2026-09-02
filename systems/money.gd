extends Node

signal balance_changed(new_balance: int)

var _balance: int = 0

var balance: int:
	get:
		return _balance

func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= _balance
	
func add(amount: int) -> void:
	if amount < 0:
		push_error("Money.add expects a non-negative amount")
		return
	if amount == 0:
		return
	_balance += amount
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
	balance_changed.emit(_balance)
	return true

func set_balance(value: int) -> void:
	if value < 0:
		push_error("Money.set_balance expects a non negative balance")
		return
	if value == _balance:
		return
	_balance = value
	balance_changed.emit(_balance)
