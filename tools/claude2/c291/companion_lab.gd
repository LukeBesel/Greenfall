extends RefCounted
## C291-C295 companion lab. Drives the production companion calls (fauna/trail_cat.gd,
## fauna/pet_friends.gd, Designs perks, LockerItems archive/restore through CradleMode, and the
## real SaveManager.save_game/load_game JSON path) and keeps an independent ledger of what the
## player has persisted. Worlds are real profile slots in a private --save-dir style folder.
## Used by tests/test_c2_291.gd. No production file is changed.

const Pets := preload("res://fauna/trail_cat.gd")
const HAT := "cap_red"
const STATS := ["move_speed", "scoop_width", "scoop_reach"]

## Ledger: what the player did, independent of the game's own bookkeeping.
var owned: Dictionary = {}      # pet id -> true
var sel: int = -1               # last explicit Locker choice (-1 = walk alone)
var hats: Dictionary = {}       # pet id -> hat id ("" removed)
var adopted: Dictionary = {}    # world index -> wild cat record (independent per world)
var juno_found: bool = false
var looks: bool = false         # Designs "looks only" (a travelling CHOICES flag)
var committed: Dictionary = {}  # ledger at the last disk save
var log: Array[String] = []
var ops: Dictionary = {}
var errors: Array[String] = []


func _req(ok: bool, what: String) -> void:
	if not ok:
		errors.append(what)


func snapshot() -> Dictionary:
	return {"owned": owned.duplicate(), "sel": sel, "hats": hats.duplicate(), "adopted": adopted.duplicate(true), "juno": juno_found, "looks": looks}


func rollback() -> void:
	owned = (committed["owned"] as Dictionary).duplicate()
	sel = int(committed["sel"])
	hats = (committed["hats"] as Dictionary).duplicate()
	adopted = (committed["adopted"] as Dictionary).duplicate(true)
	juno_found = bool(committed["juno"])
	looks = bool(committed["looks"])


func count(op: String) -> void:
	ops[op] = int(ops.get(op, 0)) + 1


## A fresh profile with `n` worlds; world 0 is current. legacy = an old save that only knew
## cat_friend (GameState.from_dict turns it into legacy_cats, which owns ids 0-5).
func start(n: int, legacy: bool) -> void:
	CradleMode.profile = CradleMode.default_profile()
	for i in range(1, n):
		CradleMode._add_world()
	for w: Dictionary in CradleMode.worlds():
		SaveManager.delete_save(int(w["slot"]))
	CradleMode.profile["current"] = 0
	CradleMode.apply_current()
	GameState.new_game()
	GameState.flags["glim"] = {"owned": [Glim.key_of("hats", HAT)], "found": true}
	juno_found = true
	looks = false
	owned = {}
	sel = -1
	hats = {}
	adopted = {}
	if legacy:
		GameState.flags["cat_friend"] = true
		for i in 6:
			owned[i] = true
	save()
	if legacy:
		reload()  # the migration runs in from_dict, as on a real Continue


## --- operations (each one a production call) -------------------------------------------------

func befriend(id: int) -> bool:
	count("befriend")
	var ok := Pets.befriend(id)
	if ok:
		owned[id] = true
	return ok


func choose(id: int) -> void:
	count("choose")
	Pets.select(id)
	if id == -1 or owned.has(id):
		sel = id


func dress(hat: String) -> void:
	count("dress")
	Pets.dress(hat)
	if sel >= 0:
		hats[sel] = hat


func looks_only(on: bool) -> void:
	count("looks")
	Designs.set_looks_only(on)
	looks = on


func save() -> void:
	count("save")
	_req(SaveManager.save_game(false), "save written")
	committed = snapshot()


## Continue: SaveManager.load_game (migrate, from_dict, game_loaded -> CradleMode.restore_locker).
func reload() -> void:
	count("reload")
	var ok := SaveManager.load_game()
	_req(ok, "load")


## The app closes without saving, then Continue.
func crash() -> void:
	count("crash")
	rollback()
	reload()


## The app dies inside a departure after CradleMode.bank() (profile written with the Locker
## archive) but before the world save. Continue reloads the older world file; the Locker merge must
## bring back the newer profile-wide choices, while per-world state (the wild cat) rolls back.
func bank_crash() -> void:
	count("bank_crash")
	CradleMode.bank()
	adopted = (committed["adopted"] as Dictionary).duplicate(true)
	committed = snapshot()
	reload()


## Rocket or map travel to world i: production order of CradleMode.switch_world/travel_to_planet
## (bank -> save_game -> point at the slot -> load_game or prepare_new_world_state).
func travel(i: int) -> void:
	count("travel")
	if sel >= 0:
		count("travel_with_pet")
	CradleMode.bank()
	save()
	CradleMode.CampaignParts.leave_in_memory()
	var carry: Dictionary = CradleMode._carry_flags()
	CradleMode.profile["current"] = i
	CradleMode.apply_current()
	if SaveManager.has_save():
		reload()
	else:
		CradleMode.prepare_new_world_state(carry)
		save()


## Pause -> Quit to title (saves), title world picker selects i (archives the disk snapshot), Continue.
func title_switch(i: int) -> void:
	count("title_switch")
	save()
	_req(CradleMode.select_world(i), "select_world")
	if SaveManager.has_save():
		reload()
	else:
		save()


## --- checks ---------------------------------------------------------------------------------

## Returns a list of mismatches between the game and the ledger.
func diff() -> Array[String]:
	var out: Array[String] = []
	var f := GameState.flags
	for id in Pets.NAMES.size():
		if Pets.owned(id) != owned.has(id):
			out.append("owned(%d) game=%s ledger=%s" % [id, Pets.owned(id), owned.has(id)])
	var names: Array = f.get("pet_friends", [])
	var seen := {}
	for n: Variant in names:
		if seen.has(n):
			out.append("pet_friends duplicate " + str(n))
		seen[n] = true
	if Pets.chosen() != sel:
		out.append("chosen game=%d ledger=%d" % [Pets.chosen(), sel])
	var want_hat: String = str(hats.get(sel, "")) if sel >= 0 else ""
	if Pets.current_hat() != want_hat:
		out.append("hat game=%s ledger=%s" % [Pets.current_hat(), want_hat])
	for s: String in STATS:
		var want := 1.0
		if sel >= 0 and Designs.COMPANIONS[sel][1] == s and not looks:
			want = 1.03
		if absf(Designs.companion_mult(s) - want) > 1e-9:
			out.append("perk %s game=%f ledger=%f" % [s, Designs.companion_mult(s), want])
	var wi := CradleMode.current_index()
	var cat: Variant = f.get("fauna_cat")
	var want_cat: Variant = adopted.get(wi)
	if (cat is Dictionary) != (want_cat != null) or (cat is Dictionary and str((cat as Dictionary).get("name")) != str((want_cat as Dictionary).get("name"))):
		out.append("wild cat world %d game=%s ledger=%s" % [wi, str(cat), str(want_cat)])
	if Glim.st().get("found", false) != juno_found:
		out.append("juno found game=%s ledger=%s" % [Glim.st().get("found", false), juno_found])
	return out


## Pets the encounter layer would still place after this load (PetFriends._plan skips owned).
static func encounter_ids() -> Array[int]:
	var ids: Array[int] = []
	for id in Pets.NAMES.size():
		if not Pets.owned(id):
			ids.append(id)
	return ids


## --- wild cats (fauna.gd): petting is per encounter, the third pet adopts (one cat per world) ---

## A bare production Fauna node with a stand-in world; the caller adds it to the tree.
static func make_fauna(seed_: int) -> Fauna:
	var f := Fauna.new()
	f.world = Node.new()
	f.add_child(f.world)
	f.district_seed = seed_
	return f


static func make_cat(coat: int, key: String) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = "cat"
	a.kind = "walk"
	a.key = key
	a.coat = coat
	a.pos = Vector3(1, 0, 1)
	return a


## n real Fauna.pet presses on one animal. Mirrors the ledger: one adoption per world, ever.
func pet_wild(f: Fauna, a: Fauna.Animal, n: int) -> void:
	count("pet_wild")
	var wi := CradleMode.current_index()
	for i in n:
		f.pet(a)
	if not adopted.has(wi) and a.pets >= 3 and not (GameState.flags.get("fauna_cat") is Dictionary and adopted.has(wi)):
		var rec: Variant = GameState.flags.get("fauna_cat")
		if rec is Dictionary:
			adopted[wi] = (rec as Dictionary).duplicate()
			count("adopted")


## --- C292+: whole-state snapshots ----------------------------------------------------------------

## The save projection (GameState.to_dict) without its wall-clock stamp, JSON-normalised so ints,
## floats and BigNums compare the way the save file would.
static func state() -> Dictionary:
	var d := GameState.to_dict()
	d.erase("saved_unix")
	return JSON.parse_string(JSON.stringify(d))


## Paths that differ between two snapshots ("flags.pet_friends", "stats.cats_petted", ...).
static func diff_paths(a: Variant, b: Variant, path: String = "") -> Array[String]:
	var out: Array[String] = []
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for k: Variant in (a as Dictionary).keys() + (b as Dictionary).keys():
			keys[k] = true
		for k: Variant in keys:
			out.append_array(diff_paths((a as Dictionary).get(k), (b as Dictionary).get(k), path + ("." if path != "" else "") + str(k)))
	elif a != b:
		out.append(path)
	return out
