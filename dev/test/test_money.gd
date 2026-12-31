extends GutTest


func before_each() -> void:
	Money.set_balance(0)
	watch_signals(Money)


func test_add_raises_balance_and_emits() -> void:
	Money.add(100)
	assert_eq(Money.balance, 100)
	assert_signal_emitted_with_parameters(Money, "balance_changed", [100])


func test_add_zero_changes_nothing() -> void:
	Money.add(0)
	assert_eq(Money.balance, 0)
	assert_signal_not_emitted(Money, "balance_changed")


func test_add_negative_is_rejected() -> void:
	Money.add(-5)
	assert_push_error("non-negative")
	assert_eq(Money.balance, 0)


func test_can_afford_checks_range() -> void:
	Money.add(100)
	assert_true(Money.can_afford(50))
	assert_true(Money.can_afford(100))
	assert_false(Money.can_afford(101))
	assert_false(Money.can_afford(-1))


func test_spend_within_balance() -> void:
	Money.add(100)
	assert_true(Money.spend(40))
	assert_eq(Money.balance, 60)


func test_spend_beyond_balance_keeps_money() -> void:
	Money.add(100)
	assert_false(Money.spend(1000))
	assert_eq(Money.balance, 100)
	assert_signal_emit_count(Money, "balance_changed", 1)


func test_spend_zero_returns_false() -> void:
	Money.add(10)
	assert_false(Money.spend(0))
	assert_eq(Money.balance, 10)


func test_spend_negative_is_rejected() -> void:
	Money.add(10)
	assert_false(Money.spend(-5))
	assert_push_error("non-negative")
	assert_eq(Money.balance, 10)


func test_set_balance_skips_affordability() -> void:
	Money.set_balance(7)
	assert_eq(Money.balance, 7)
	assert_signal_emitted_with_parameters(Money, "balance_changed", [7])


func test_load_state_casts_json_float() -> void:
	Money.load_state({"balance": 42.0})
	assert_eq(Money.balance, 42)
	assert_eq(Money.save_state(), {"balance": 42})


func test_new_game_starts_with_100_coins() -> void:
	Money.load_state({})
	assert_eq(Money.START_BALANCE, 100)
	assert_eq(Money.balance, 100)


func test_saved_zero_stays_zero() -> void:
	Money.set_balance(55)
	Money.load_state({"balance": 0.0})
	assert_eq(Money.balance, 0)
