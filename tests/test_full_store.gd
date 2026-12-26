extends GutTest
## Lumi's scoop finds fewer Parts while the wallet is full (RobotParts.scoop_share).

var _flags: Dictionary
var _wallet: BigNum


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {"rocket_tier": RocketTiers.max_tier()}
	_wallet = GameState.get_currency("parts")


func after_each() -> void:
	GameState.flags = _flags
	_hold(_wallet.to_float())


func _hold(n: float) -> void:
	GameState.currencies["parts"] = BigNum.from_float(n)


func test_full_finds_up_to_the_mark_and_fewer_from_there() -> void:
	_hold(4999.0)
	assert_eq(RobotParts.scoop_share(), 1.0)
	var chance := Patch.scoop_part_chance("electronics")
	_hold(5000.0)
	var share := RobotParts.scoop_share()
	assert_between(share, 0.05, 0.95)
	assert_almost_eq(Patch.scoop_part_chance("electronics"), chance * share, 0.00001)


func test_saving_for_the_next_rocket_is_not_slowed() -> void:
	GameState.flags["rocket_tier"] = 3
	var price := float(RocketTiers.next_def()["cost"]["parts"])
	assert_gt(price, 5000.0)
	_hold(price - 1.0)
	assert_eq(RobotParts.scoop_share(), 1.0)
	_hold(price)
	assert_lt(RobotParts.scoop_share(), 1.0)


func test_scrap_pays_the_share_and_takes_nothing() -> void:
	var yard = autofree(preload("res://scenes/slice.gd").new())
	yard.hub = autofree(Hub.new())
	yard.hub.data = Economy.read_json("res://data/hub.json")
	_hold(23000.0)
	yard.salvage_materials("metal", 400.0)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 23000.0 + 400.0 * 0.3 * RobotParts.scoop_share(), 1.01)


func test_a_find_keeps_its_value() -> void:
	_hold(23000.0)
	assert_eq(RobotParts.salvage(0, 2, false), RobotParts.value(2))
