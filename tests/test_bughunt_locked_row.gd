extends GutTest
## A locked row on the workbench or the Bot Bay, pressed with the price in hand, answered
## "Not enough cubes or Parts." It says what opens it.

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _said: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	GameState.flags = {"signal_tower": 1}
	GameState.stats = {}
	_said.clear()
	Refuse._last.clear()
	EventBus.toast.connect(_heard)


func after_each() -> void:
	EventBus.toast.disconnect(_heard)
	Refuse._last.clear()
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur


func _heard(text: String, _kind: String) -> void:
	_said.append(text)


func _press_bot_bay(cubes: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(cubes)
	var panel := ListDetail.new()
	panel.provider = func() -> Array: return BenchLists.upgrades(null)
	panel.categories = BenchLists.UPGRADE_CATS
	add_child_autofree(panel)
	panel.refresh(true)
	assert_eq(panel._find("bot_bay").get("state"), "locked", "no hex is clean yet")
	panel._do("bot_bay")


func test_a_locked_row_says_what_opens_it_when_the_price_is_covered() -> void:
	_press_bot_bay(5000.0)
	assert_eq(_said, [BenchTiers.block_reason()] as Array[String])


func test_a_locked_row_names_the_lock_before_the_money() -> void:
	_press_bot_bay(0.0)
	assert_eq(_said, [BenchTiers.block_reason()] as Array[String])
