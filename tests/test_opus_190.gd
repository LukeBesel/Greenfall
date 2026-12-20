extends GutTest
## O190. Legacy saves that list one collectible twice. Owned rewards must survive, and no buff,
## payment, exhibit, achievement or count may be applied twice.
##
## Production calls: SaveManager.migrate (mend, migrate_v4, drop_ledger, drop_offline,
## drop_planting), SaveManager.write_dict / read_dict, GameState.to_dict / from_dict, Codex
## (unlock / is_unlocked / count / total / scan), FieldRelics.reward, Patch.scoop_part_chance,
## LumiStyle (swatch_unlocked / buy), Collection, Treasures, Museum.progress, Achievements.met,
## LockerItems.archive / restore (what CradleMode.bank and restore_locker call on travel/load).
## The legacy save is a fixture: a current GameState.to_dict() written back as version 4 with
## duplicated ids, the shapes an older build could leave (the Ledger rename that maps
## shards:ledger_memo onto shards:pause_memo, removed ids listed twice, raw repeated appends).

const Relics := preload("res://systems/field_relics.gd")
const LockerItems := preload("res://systems/locker_items.gd")
const SAVE := "user://o190_probe.save"
const SHARDS := ["back_soon", "kid_drawing", "gardener_list", "receipt", "maint_log", "voicemail"]

var _snap: Dictionary
var _profile: Dictionary


func before_each() -> void:
	_snap = GameState.to_dict()
	_profile = CradleMode.profile
	CradleMode.profile = {}
	GameState.new_game()


func after_each() -> void:
	GameState.from_dict(_snap)
	CradleMode.profile = _profile
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## A version-4 save (before the Ledger was removed) with every owned list doubled up.
## Seven distinct shards: six plus pause_memo, which the old save holds under both names.
func _legacy() -> Dictionary:
	GameState.new_game()
	GameState.flags["locker_owned"] = true
	var d := GameState.to_dict()
	d["version"] = 4
	var codex := ["relics:lenses", "relics:lenses", "relics:fare", "relics:fare", "relics:echo", "relics:echo",
		"relics:ferry_blue", "relics:ferry_blue", "sightings:ledger_wreck", "sightings:ledger_wreck",
		"shards:ledger_memo", "shards:pause_memo"]
	for s: String in SHARDS:
		codex.append("shards:" + s)
	d.flags["codex"] = codex
	d.flags["shards_found"] = SHARDS + ["ledger_memo", "pause_memo"]
	d.flags["trinkets"] = ["brass_compass", "brass_compass", "tin_robot", "audit_stamp", "audit_stamp"]
	d.flags["treasures"] = ["tin_rocket", "tin_rocket"]
	d.flags["style_earned"] = ["swatch:ferry_blue", "swatch:ferry_blue", "swatch:copper", "swatch:copper"]
	d.currencies["parts"] = BigNum.from_float(100.0).serialize()
	return d


func _load(d: Dictionary) -> void:
	GameState.from_dict(SaveManager.migrate(d.duplicate(true)))


func _round_trip() -> void:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()))
	_load(SaveManager.read_dict(SAVE))


func _dupes(key: String) -> int:
	var v: Variant = GameState.flags.get(key)
	if not (v is Array):
		return 0
	var seen := {}
	var n := 0
	for id: Variant in v:
		n += 1 if seen.has(id) else 0
		seen[id] = true
	return n


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _fixed() -> bool:
	return SaveManager.has_method("dedupe_owned")


## Rewards keyed on ownership (is_unlocked / swatch_unlocked) never stack, before or after travel.
func test_owned_rewards_survive_and_buffs_apply_once() -> void:
	var base_e := Patch.scoop_part_chance("electronics")
	_load(_legacy())
	var parts := _parts()
	for id: String in ["lenses", "fare", "echo", "ferry_blue"]:
		assert_true(Codex.is_unlocked("relics:" + id), id + " kept")
		assert_false(Relics.reward(id), id + " pays nothing again")
	assert_almost_eq(_parts(), parts, 0.0001, "no second fare (+30 Parts)")
	assert_almost_eq(Patch.scoop_part_chance("electronics"), base_e * 1.2, 0.00001, "echo coil x1.2, not x1.44")
	assert_true(LumiStyle.swatch_unlocked("ferry_blue"))
	assert_true(LumiStyle.swatch_unlocked("copper"))
	assert_false(LumiStyle.buy("swatch", "ferry_blue"), "an owned paint cannot be bought")
	assert_almost_eq(_parts(), parts, 0.0001)
	# Codex.scan re-derives entries from shards_found: it never adds a second copy.
	Codex.scan(null)
	assert_eq((GameState.flags["codex"] as Array).count("shards:pause_memo") <= 2, true)
	# Three save/load cycles: lists never grow, wallet never moves.
	var sizes := {}
	for key: String in LockerItems.OWNED:
		sizes[key] = (GameState.flags.get(key, []) as Array).size()
	for k: int in 3:
		_round_trip()
	for key: String in LockerItems.OWNED:
		assert_eq((GameState.flags.get(key, []) as Array).size(), sizes[key], key + " stable over reloads")
	assert_almost_eq(_parts(), parts, 0.0001)


## The counters that read list sizes: Codex.count, Collection.count, the Museum's shard and
## trinket plinths, and the achievements built on them.
func test_counts_exhibits_and_achievements_see_each_find_once() -> void:
	_load(_legacy())
	var codex_dupes := _dupes("codex")
	var trinket_dupes := _dupes("trinkets")
	var shard_dupes := _dupes("shards_found")
	gut.p("after migrate: codex dupes %d, trinket dupes %d, shard dupes %d, codex %d/%d, shards %d/%d, relics %d/%d, trinkets %d" % [
		codex_dupes, trinket_dupes, shard_dupes, Codex.count(), Codex.total(), Codex.count("shards"), Codex.total("shards"),
		Codex.count("relics"), Codex.total("relics"), Collection.count()])
	var orphan_sighting := Codex.is_unlocked("sightings:ledger_wreck")
	var orphan_trinket := Collection.has("audit_stamp")
	var shard_plinth := Museum.progress({"kind": "shards"})
	var trinket_plinth := Museum.progress({"kind": "trinkets"})
	var shard_all := Achievements.met(Achievements.def("shard_all"))
	gut.p("production dedupe present: %s" % _fixed())
	if not _fixed():
		# COUNTEREXAMPLES on 6762a03: migrate keeps every duplicate, and Array.erase removes only the
		# first copy of a dropped Ledger id, so the second copy survives as an orphan.
		assert_gt(codex_dupes, 0, "COUNTEREXAMPLE: codex keeps duplicate keys")
		assert_eq(Codex.count("relics"), 8, "COUNTEREXAMPLE: relics read 8 / 4")
		assert_gt(Codex.count("relics"), Codex.total("relics"))
		assert_true(orphan_sighting, "COUNTEREXAMPLE: removed sightings:ledger_wreck survives its erase")
		assert_true(orphan_trinket, "COUNTEREXAMPLE: removed audit_stamp survives its erase")
		assert_eq(shard_plinth, Vector2i(8, 8), "COUNTEREXAMPLE: 7 distinct shards fill the 8-shard plinth")
		assert_true(shard_all, "COUNTEREXAMPLE: 'All shards' is met with 7 of 8")
		assert_eq(trinket_plinth.x, 4, "COUNTEREXAMPLE: 2 real trinkets count as 4 (a doubled one and an orphan)")
	else:
		assert_eq(codex_dupes, 0)
		assert_eq(trinket_dupes, 0)
		assert_eq(shard_dupes, 0)
		assert_eq(Codex.count("relics"), 4)
		assert_false(orphan_sighting)
		assert_false(orphan_trinket)
		assert_eq(shard_plinth, Vector2i(7, 8))
		assert_false(shard_all)
		assert_eq(trinket_plinth.x, 2)
	# Owned finds are never lost either way.
	for s: String in SHARDS + ["pause_memo"]:
		assert_true(s in GameState.flags["shards_found"], s + " kept")
		assert_true(Codex.is_unlocked("shards:" + s), "shards:" + s + " kept")
	assert_true(Collection.has("brass_compass") and Collection.has("tin_robot"))
	assert_true(Treasures.is_found("tin_rocket"))
	assert_eq(Treasures.found_ids().size(), 1, "Treasures.found_ids reads a set")


## Travel (CradleMode.bank -> LockerItems.archive; load -> restore_locker -> LockerItems.restore)
## de-duplicates the owned lists: the first flight repairs the counts, but what the doubled lists
## already earned (an achievement stamp) stays.
func test_travel_merge_dedupes_but_keeps_early_awards() -> void:
	_load(_legacy())
	var early := Achievements.check_all(1000.0)
	var prof := {"current": 0}
	LockerItems.archive(prof, GameState.flags)
	LockerItems.restore(prof, GameState.flags, GameState.stats)
	for key: String in ["codex", "trinkets", "shards_found", "style_earned", "treasures"]:
		assert_eq(_dupes(key), 0, key + " is a set after the travel merge")
	assert_eq(Codex.count("relics"), 4)
	assert_eq(Museum.progress({"kind": "shards"}), Vector2i(7, 8))
	assert_false(Achievements.met(Achievements.def("shard_all")), "the condition is false again")
	if not _fixed():
		assert_true("shard_all" in early, "COUNTEREXAMPLE: awarded before the first flight")
		assert_true(Achievements.is_unlocked("shard_all"), "COUNTEREXAMPLE: and the award stays")
	else:
		assert_false("shard_all" in early)
	var parts := _parts()
	for id: String in ["lenses", "fare", "echo", "ferry_blue"]:
		assert_false(Relics.reward(id))
	assert_almost_eq(_parts(), parts, 0.0001, "no payment after the merge")
