class_name RobotParts
extends RefCounted
## [ui2] Salvaged robot parts are Parts now. Lumi's scoop, robot salvage, events, Lumi Level
## rewards and the Requests track still roll a part type and a rarity (for the toast and the
## "parts_found" stat), but what the player gets is Parts at the rarity's value
## (data/parts.json rarities[].parts: Rusty 10, Worn 25, Restored 60, Vintage 150, Legendary 450).
## Robot builds and Mk tiers cost Parts (+ cubes) instead of a recipe of items (robots/fleet.gd).
##
## GameState.parts (the old item list) is kept as an empty array for older code: fold_items()
## turns anything still appended to it into Parts (save v3 migration, and every fleet tick, so a
## caller from a parallel branch that still appends items loses nothing).


## Parts paid for one salvaged robot part of this rarity.
static func value(rarity: int) -> float:
	return float(Economy.rarity(clampi(rarity, 0, 4)).get("parts", 10))


## A salvaged robot part: pays Parts, counts as a find. Returns the Parts paid.
## `announce` emits EventBus.part_found (the stat, achievements, Requests and the Settler
## Fragment roll listen to it).
static func salvage(type_idx: int, rarity: int, announce: bool = true) -> float:
	var v: float = value(rarity)
	GameState.add_currency("parts", BigNum.from_float(v))
	if announce:
		EventBus.part_found.emit(type_idx, rarity)
	return v


## How much of its Parts Lumi's scoop finds now: all of them, or data/parts.json full_store.share
## while the wallet already holds more than the dearest things on sale.
static func scoop_share() -> float:
	var c: Dictionary = Economy.parts.get("full_store", {})
	if c.is_empty():
		return 1.0
	var enough := maxf(float(c["from"]), float((RocketTiers.next_def().get("cost", {}) as Dictionary).get("parts", 0.0)))
	return float(c["share"]) if GameState.get_currency("parts").to_float() >= enough else 1.0


## "+25 parts" line for a find's toast.
static func gain_text(rarity: int) -> String:
	return L10nFmt.amount("parts", value(rarity), true)


## [v10pace] What an old held item was worth when the items became Parts (save v4). Finds pay
## less now (data/parts.json, critic 11); a save's items keep the value they had.
const ITEM_VALUE: Array[float] = [10.0, 25.0, 60.0, 150.0, 450.0]


## Folds an item list ([{type, rarity}]) into its Parts value.
static func items_value(items: Array) -> float:
	var total: float = 0.0
	for p: Variant in items:
		if p is Dictionary:
			total += ITEM_VALUE[clampi(int((p as Dictionary).get("rarity", 0)), 0, ITEM_VALUE.size() - 1)]
	return total


## Anything left in GameState.parts becomes Parts. Returns the Parts added.
static func fold_items() -> float:
	if GameState.parts.is_empty():
		return 0.0
	var v: float = items_value(GameState.parts)
	GameState.parts.clear()
	if v > 0.0:
		GameState.add_currency("parts", BigNum.from_float(v))
	return v
