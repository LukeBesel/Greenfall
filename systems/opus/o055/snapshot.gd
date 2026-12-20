class_name O055Snapshot
extends RefCounted
## [O055] Autosave snapshot prototype: the main-thread part of SaveManager.save_game(true, true)
## with (1) the garden encoded incrementally (O055GardenSnapshot) and (2) GameState.to_dict()'s
## deep copy skipping the garden, which is a fresh read-only dictionary per save and is shared
## with the save thread instead of copied. The result must equal GameState.to_dict() taken in the
## same frame (tests/test_opus_055.gd proves it, with payments landing between and during steps).
##
## Consistency rule (why payments can never be lost or doubled): every value a payment touches
## (currencies, income/crew-sale ticks, stats, flags, orbit.hexes_paid, cubes, cargo, robots) is
## read fresh in the commit. Only the garden's per-cell strings are reused, and a cell is reused
## only when its slot bytes are byte-identical to the bytes the strings were made from. prewarm()
## (optional, on an earlier frame) only fills that cache; it never decides what is saved.
## The commit is one synchronous main-thread pass. A seqlock on the wallet retries it if a payment
## lands inside it anyway (a signal handler that pays during a persist_save, say).
##
## Headless prototype: nothing in the game calls this (docs/opus/O055.md has the proposed diff).

const HOLE := "\u0000o055-garden"

var garden := O055GardenSnapshot.new()
## Test hook, called as between.call(step_name) between the commit's steps.
var between: Callable = Callable()
var retries: int = 0
var max_retries: int = 3


## Fill the garden cache on a frame before the save (optional).
func prewarm(g: Garden) -> void:
	if g != null:
		garden.persist(g)


## The save dictionary as SaveManager.save_game would build it in this frame.
## `gather` runs the other persist_save hooks (the "persist" group minus the garden's part).
## `hub` is the dictionary the garden snapshot goes into (GameState.world on the globe).
func commit(g: Garden, gather: Callable = Callable(), hub: Variant = null) -> Dictionary:
	var d: Dictionary = {}
	for attempt: int in max_retries + 1:
		var v0: String = ledger_stamp()
		if gather.is_valid():
			gather.call()
		_step("after_gather")
		if g != null:
			var into: Dictionary = hub if hub is Dictionary else GameState.world
			into["garden"] = garden.persist(g)
		_step("after_garden")
		d = to_dict_shared()
		var steady: bool = ledger_stamp() == v0
		_step("after_to_dict")  # a payment from here on belongs to the next save
		if steady:
			return d
		retries += 1
	push_warning("[O055] the wallet kept changing during the snapshot: saved the last pass")
	return d


func _step(name: String) -> void:
	if between.is_valid():
		between.call(name)


## Everything a payment changes, as one string (cheap: a few small values and the stats' hash).
static func ledger_stamp() -> String:
	var parts: PackedStringArray = []
	for k: String in GameState.currencies:
		parts.append("%s=%s" % [k, str((GameState.currencies[k] as BigNum).serialize())])
	parts.append(str(GameState._crew_sales.size()))
	parts.append(str(GameState._income_log.size()))
	parts.append(str((GameState.orbit.get("hexes_paid", {}) as Dictionary).size()))
	parts.append(str(GameState.stats.hash()))  # plants_bloomed, hexes_cleaned, cubes_earned_total...
	return ",".join(parts)


## GameState.to_dict(), except that a read-only "garden" in the live hub world is put into the
## result by reference (it is never changed after it is made) instead of being deep-copied.
static func to_dict_shared() -> Dictionary:
	var live: Dictionary = GameState.world
	var gd: Variant = live.get("garden")
	if not (gd is Dictionary and (gd as Dictionary).is_read_only()):
		return GameState.to_dict()
	live["garden"] = HOLE  # same key, same place: the copy keeps the key order
	var d: Dictionary
	d = GameState.to_dict()
	live["garden"] = gd
	_fill(d.get("world"), gd)
	var ds: Variant = d.get("districts")
	if ds is Dictionary:
		for k: Variant in ds:
			_fill(ds[k], gd)
	var od: Variant = d.get("orbit")
	if od is Dictionary and (od as Dictionary).get("hub_worlds") is Dictionary:
		for k: Variant in od["hub_worlds"]:
			_fill(od["hub_worlds"][k], gd)
	return d


static func _fill(hub: Variant, gd: Dictionary) -> void:
	if hub is Dictionary and (hub as Dictionary).get("garden") is String and hub["garden"] == HOLE:
		hub["garden"] = gd
