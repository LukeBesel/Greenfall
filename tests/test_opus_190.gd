extends GutTest
## [O190] Legacy duplicate collectible IDs. An old or merged save can hold the same id twice in an
## owned list (a v4 save carrying both the Ledger memo and its renamed pause memo, two worlds' lists
## concatenated by hand or by an older merge, JSON number/int part indices). Every owned reward must
## stay owned through Continue and planet travel, no re-grant may pay again, and no buff may apply
## twice. Counters and plinths should count each id once.
## Real production calls only: GameState.to_dict/from_dict, SaveManager.migrate (runs on every load),
## CradleMode.LockerItems.archive/restore_locker, Collection, Treasures, Tunes, EasterEggs, Codex,
## Museum, Achievements.value_of, Designs and Economy.stat. No disk access.

const SEED: int = 190

var _before: Dictionary
var _profile: Dictionary
var _persist: bool
var _cache: Dictionary = {}


func before_each() -> void:
	_before = GameState.to_dict()
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.currencies = {"cubes": BigNum.from_float(1000), "parts": BigNum.from_float(100)}


func after_each() -> void:
	GameState.from_dict(_before)
	CradleMode.profile = _profile
	CradleMode.persist = _persist


# --- Fixture ---------------------------------------------------------------------------------

func _ids(kind: String) -> Array[String]:
	if _cache.has(kind):
		return _cache[kind]
	var out: Array[String] = []
	match kind:
		"trinkets":
			for t: Dictionary in Collection.defs():
				out.append(str(t["id"]))
		"treasures":
			for p: String in Treasures.planets():
				for d: Dictionary in Treasures.list(p):
					out.append(str(d["id"]))
		"shards":
			for d: Dictionary in Economy.read_json("res://data/shards.json").get("shards", []):
				out.append(str(d["id"]))
		"eggs":
			for e: Dictionary in Codex.egg_defs():
				out.append(str(e["id"]))
		"wild":
			for e: Dictionary in Codex.egg_defs():
				if str(e.get("where", "")) == "wild":
					out.append(str(e["id"]))
		"songs":
			for id: String in Tunes.available():
				if not Tunes.is_start(id) and not Tunes.is_secret(id):
					out.append(id)
	_cache[kind] = out
	return out


## The save a player reaches with Continue: JSON text round trip, then the loader's migrate.
func _continue() -> void:
	var text := JSON.stringify(GameState.to_dict())
	var d: Dictionary = JSON.parse_string(text)
	GameState.from_dict(SaveManager.migrate(d))


func _uniq(a: Array) -> int:
	var seen := {}
	for v: Variant in a:
		seen[str(v)] = true
	return seen.size()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## A legacy world with `n` distinct finds per list, each written twice (the second copy appended
## after the whole list, as two concatenated world lists would be).
func _legacy(n: int) -> Dictionary:
	var f := {}
	for pair: Array in [["trinkets", "trinkets"], ["treasures", "treasures"], ["shards_found", "shards"], ["eggs_wild", "wild"]]:
		var ids: Array = _ids(pair[1]).slice(0, mini(n, _ids(pair[1]).size()))
		f[pair[0]] = ids + ids
	var eggs: Array = _ids("eggs").slice(0, n)
	f["eggs_found"] = eggs + eggs
	for id: String in eggs:
		f["egg_" + id] = true
	f["museum_eggs"] = eggs.duplicate()
	var songs: Array = _ids("songs").slice(0, mini(n, _ids("songs").size()))
	f["songs"] = {"found": songs + songs, "first_cd": true}
	f["egg_gnomes_parts"] = [0, 0.0, 1, 1.0, 2]
	f["museum_gnomes"] = [2, 1, 0, 2.0]
	f["skins_unlocked"] = ["aurora", "bolt", "bolt", "sprout", "bolt"]
	f["patch_skin"] = "bolt"
	f["pet_friends"] = ["Pip", "Pip"]
	f["codex"] = ["shards:%s" % _ids("shards")[0], "shards:%s" % _ids("shards")[0]]
	return f


# --- 1. Owned rewards stay owned, re-grants pay nothing ---------------------------------------

func test_duplicates_keep_every_reward_and_refuse_regrants_over_two_continues() -> void:
	GameState.flags = _legacy(5)
	for cycle: int in 2:
		_continue()
		var cubes := _cubes()
		var stats: String = JSON.stringify(GameState.stats)
		for id: String in _ids("trinkets").slice(0, 5):
			assert_true(Collection.has(id), "trinket %s kept (cycle %d)" % [id, cycle])
			assert_false(Collection.grant(id, true), "trinket %s not granted again" % id)
		for id: String in _ids("treasures").slice(0, 5):
			assert_true(Treasures.is_found(id), "treasure %s kept" % id)
			assert_false(Treasures.keep(id), "treasure %s not kept again" % id)
		for id: String in _ids("songs").slice(0, 5):
			assert_true(Tunes.is_found(id), "CD %s kept" % id)
			assert_false(Tunes.grant(id, true), "CD %s not granted again" % id)
		for id: String in _ids("eggs").slice(0, 5):
			assert_true(EasterEggs.is_found(id) and Codex.kept_curiosity(id), "curiosity %s kept" % id)
		assert_eq(EggCollect.parts("gnomes"), [0, 1, 2], "gnome slots, ints, once each")
		assert_eq(Codex.kept_parts("gnomes").size(), 3)
		assert_eq(EggCollect.add("gnomes", 1), 3, "re-adding a held gnome changes nothing")
		assert_eq(_cubes(), cubes, "no currency paid by any refused re-grant")
		assert_eq(JSON.stringify(GameState.stats), stats, "no stat bumped by any refused re-grant")


# --- 2. Counters ---------------------------------------------------------------------------

## What each player-facing counter shows for the legacy world, against the distinct ids it owns.
func _counter_rows() -> Array:
	var f := GameState.flags
	var sh: Vector2i = Museum.progress(Museum.exhibit("shards"))
	var tr_: Vector2i = Museum.progress(Museum.exhibit("trinkets"))
	return [
		["Collection.count (Codex TRINKETS, Museum trinkets, Decor finds)", Collection.count(), _uniq(f.get("trinkets", []))],
		["Museum trinkets plinth have", tr_.x, mini(_uniq(f.get("trinkets", [])), tr_.y)],
		["Museum shards plinth have", sh.x, mini(_uniq(f.get("shards_found", [])), sh.y)],
		["EasterEggs.found_count (receipt toast)", EasterEggs.found_count(), _uniq(f.get("eggs_found", []))],
		["Achievements list eggs_wild", int(Achievements.value_of({"type": "list", "key": "eggs_wild"})), _uniq(f.get("eggs_wild", []))],
		["Treasures.found_ids", Treasures.found_ids().size(), _uniq(f.get("treasures", []))],
		["Tunes.found_count", Tunes.found_count(), _songs_owned()],
		["Codex.curiosities_found", Codex.curiosities_found(), _uniq(f.get("eggs_found", []))],
	]


## Start songs plus distinct found CDs that have a file.
func _songs_owned() -> int:
	var found: Array = (GameState.flags.get("songs", {}) as Dictionary).get("found", [])
	return Tunes.available().filter(func(id: String) -> bool: return Tunes.is_start(id) or id in found).size()


func test_counters_count_each_legacy_id_once_after_continue() -> void:
	GameState.flags = _legacy(5)
	_continue()
	for row: Array in _counter_rows():
		gut.p("[o190] %s: shows %d, distinct %d" % row)
		assert_eq(row[1], row[2], "%s counts each id once" % row[0])


## A duplicate must not fill a plinth (or the Museum) while a find is still missing.
func test_duplicate_cannot_fill_a_museum_plinth_early() -> void:
	var trinkets: Array = _ids("trinkets").slice(0, _ids("trinkets").size() - 1)
	var shards: Array = _ids("shards").slice(0, _ids("shards").size() - 1)
	GameState.flags = {"trinkets": trinkets + [trinkets[0]], "shards_found": shards + [shards[0]]}
	_continue()
	assert_false(Collection.has(_ids("trinkets")[-1]))
	assert_false(Museum.is_full(Museum.exhibit("trinkets")), "trinkets plinth not full with %s missing" % _ids("trinkets")[-1])
	assert_false(Museum.is_full(Museum.exhibit("shards")), "shards plinth not full with %s unread" % _ids("shards")[-1])
	# The missing trinket can still be earned afterwards, once.
	assert_true(Collection.grant(_ids("trinkets")[-1], true))
	assert_false(Collection.grant(_ids("trinkets")[-1], true))


# --- 3. Planet travel (locker) -------------------------------------------------------------

func test_locker_travel_keeps_owned_and_never_inflates_stats() -> void:
	GameState.flags = _legacy(5)
	GameState.stats = {"trinkets_found": 5, "treasures_found": 5, "shards_found": 5, "cds_found": 5}
	_continue()
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
	for hop: int in 3:  # arrive on a fresh world, then a world holding its own legacy duplicates
		GameState.flags = {} if hop == 0 else _legacy(3)
		GameState.stats = {}
		CradleMode.restore_locker()
		CradleMode.restore_locker()
		_continue()
		for id: String in _ids("trinkets").slice(0, 5):
			assert_true(Collection.has(id))
		for id: String in _ids("treasures").slice(0, 5):
			assert_true(Treasures.is_found(id))
		for id: String in _ids("songs").slice(0, 5):
			assert_true(Tunes.is_found(id))
		for id: String in _ids("eggs").slice(0, 5):
			assert_true(Codex.kept_curiosity(id), "curiosity %s kept after travel" % id)
		assert_eq(Codex.kept_parts("gnomes").size(), 3)
		for key: String in ["trinkets", "treasures", "shards_found", "skins_unlocked", "pet_friends", "museum_eggs", "codex"]:
			assert_eq((GameState.flags[key] as Array).size(), _uniq(GameState.flags[key]), "%s deduplicated by the locker (hop %d)" % [key, hop])
		assert_eq(int(GameState.stats.get("trinkets_found", 0)), 5, "trinkets_found stat = distinct finds")
		assert_eq(int(GameState.stats.get("treasures_found", 0)), 5)
		assert_eq(int(GameState.stats.get("shards_found", 0)), 5)
		assert_eq(int(GameState.stats.get("cds_found", 0)), 5)
		CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)


# --- 4. Ledger rename collision (v4 -> current) --------------------------------------------

func test_v4_save_with_ledger_memo_and_pause_memo_keeps_one_copy() -> void:
	var v4 := {"version": 4,
		"currencies": {"cubes": BigNum.from_float(100).serialize(), "parts": BigNum.from_float(10).serialize()},
		"stats": {"shards_found": 2},
		"flags": {"codex": ["shards:ledger_memo", "shards:pause_memo", "homeward:ledger_system", "homeward:buried_worlds"],
			"shards_found": ["ledger_memo", "pause_memo"]}}
	GameState.from_dict(SaveManager.migrate(v4))
	gut.p("[o190] v4 collision -> shards_found %s codex %s" % [GameState.flags["shards_found"], GameState.flags["codex"]])
	assert_eq(GameState.flags["shards_found"], ["pause_memo"], "one pause memo")
	assert_eq(GameState.flags["codex"], ["shards:pause_memo", "homeward:buried_worlds"], "one page each")
	assert_eq(Museum.progress(Museum.exhibit("shards")).x, 1)
	assert_true(Codex.is_unlocked("shards:pause_memo"))


# --- 5. Buffs apply once -------------------------------------------------------------------

func test_duplicate_design_and_pet_entries_apply_one_buff() -> void:
	var base_val: float = Economy.base_stat("cube_value_mult")
	var base_move: float = Economy.base_stat("move_speed")
	GameState.flags = _legacy(5)
	var pet: int = -1
	for i: int in Designs.COMPANIONS.size():
		if Designs.COMPANIONS[i][1] == "move_speed":
			pet = i
			break
	GameState.flags["trail_cat"] = pet
	for cycle: int in 4:
		_continue()
		if cycle >= 2:
			CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
			GameState.flags = {"skins_unlocked": ["bolt", "bolt"], "patch_skin": "bolt", "trail_cat": pet}
			CradleMode.restore_locker()
		assert_eq(Designs.current(), "bolt")
		assert_almost_eq(Economy.stat("cube_value_mult"), base_val * 1.05, 1e-9, "Bolt +5%% once (cycle %d)" % cycle)
		assert_almost_eq(Economy.stat("move_speed"), base_move * 1.03, 1e-9, "pet +3%% once (cycle %d)" % cycle)
	assert_eq(Designs.check_unlocks(true).filter(func(id: String) -> bool: return id == "bolt"), [], "no second Bolt unlock")


# --- 6. Seeded fuzz ------------------------------------------------------------------------

## Random legacy worlds: each owned list gets random duplicates in random order (strings, plus
## float/int gnome slots). Ownership and refusal must hold every time; counter mismatches are tallied.
func test_seeded_duplicate_fuzz() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = SEED
	var iters: int = 150
	var lost: int = 0
	var regrants: int = 0
	var mismatch := {}
	for it: int in iters:
		var f := {}
		var own := {}
		for pair: Array in [["trinkets", "trinkets"], ["treasures", "treasures"], ["shards_found", "shards"], ["eggs_wild", "wild"]]:
			var pool: Array[String] = _ids(pair[1])
			var list: Array = []
			for k: int in r.randi_range(0, 12):
				list.append(pool[r.randi_range(0, pool.size() - 1)])
			for k: int in r.randi_range(0, 4):
				if not list.is_empty():
					list.append(list[r.randi_range(0, list.size() - 1)])
			f[pair[0]] = list
			own[pair[0]] = list.duplicate()
		var songs: Array = []
		for k: int in r.randi_range(0, 6):
			songs.append(_ids("songs")[r.randi_range(0, _ids("songs").size() - 1)])
		f["songs"] = {"found": songs, "first_cd": true}
		GameState.flags = f
		GameState.currencies = {"cubes": BigNum.from_float(1000), "parts": BigNum.from_float(100)}
		_continue()
		if r.randf() < 0.5:
			CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)
			GameState.flags = {}
			CradleMode.restore_locker()
			_continue()
		for id: Variant in own["trinkets"]:
			if not Collection.has(str(id)):
				lost += 1
			if Collection.grant(str(id), true):
				regrants += 1
		for id: Variant in own["treasures"]:
			if not Treasures.is_found(str(id)):
				lost += 1
			if Treasures.keep(str(id)):
				regrants += 1
		for id: Variant in songs:
			if not Tunes.is_found(str(id)):
				lost += 1
			if Tunes.grant(str(id), true):
				regrants += 1
		if _cubes() != 1000.0:
			regrants += 1
		for row: Array in _counter_rows():
			if row[1] != row[2]:
				mismatch[row[0]] = int(mismatch.get(row[0], 0)) + 1
		CradleMode.profile = CradleMode.default_profile()
	gut.p("[o190] fuzz seed %d, %d worlds: lost %d, paid re-grants %d, counter mismatches %s" % [SEED, iters, lost, regrants, mismatch])
	assert_eq(lost, 0, "no owned find lost")
	assert_eq(regrants, 0, "no re-grant paid")
	assert_eq(mismatch, {}, "every counter counts distinct ids")
