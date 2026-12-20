extends RefCounted
## C201-C205 harness (docs/claude2/C201.md): interrupted payment chains.
## Drives the real production calls (SaveManager.save_game / load_game,
## Homeward.travel_to_planet / buy_drive, CradleMode.read_continue_save /
## select_world / reset_all) on real compressed files in a private dev save
## folder, as tests/test_campaign_parts.gd and opus/O029 tests/test_opus_029.gd do.
##
## Two things are new here:
##  1. record(): with the snapfs.so shim preloaded (tools/claude2/c201/snapfs.c) the
##     save folder is copied before every file mutation of a production call, so
##     every crash point (and torn temp-file variants) can be replayed in this
##     process: native file states, simulated restart.
##  2. An independent transaction ledger. Every earn, spend, kit and drive payment
##     is a transaction with an id; the id travels in the world's own save
##     (GameState.orbit[TX]). The audit never trusts the game's wallet: it reads
##     which transactions are visible in the live world and in every other
##     world's loadable slot file and adds them up.

const TX := "c2_tx"
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var ledger: Dictionary = {}  # id -> {k, kind, parts, cubes, tier}
var next_id: int = 1
var acked: Dictionary = {}   # planet -> ids in its last acknowledged checkpoint
var base_drive: int = 0
var _state: Dictionary = {}
var _previous: Array = []


# --- fixture ---------------------------------------------------------------------

func begin() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "c2_201_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	fresh_profile()


func end() -> void:
	SaveManager.finish_write()
	wipe()
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func wipe() -> void:
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var d := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				DirAccess.remove_absolute(d.path_join(f))
			DirAccess.remove_absolute(d)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)


## An empty profile on Verdance with one checkpoint. The ledger starts over.
func fresh_profile() -> void:
	wipe()
	ledger = {}
	next_id = 1
	acked = {}
	base_drive = 0
	SaveManager.set_profile(1)
	relaunch()
	GameState.orbit[TX] = []


## What a process restart does to memory (the files stay as they are).
func relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


# --- save folder -----------------------------------------------------------------

func dir() -> String:
	return ProjectSettings.globalize_path(SaveManager.save_dir())


func files() -> Dictionary:
	return _read_dir(dir())


func put(state: Dictionary) -> void:
	SaveManager.finish_write()
	var d := dir()
	DirAccess.make_dir_recursive_absolute(d)
	for f: String in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for f: String in state:
		var out := FileAccess.open(d.path_join(f), FileAccess.WRITE)
		out.store_buffer(state[f])
		out.close()


static func _read_dir(d: String) -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(d):
		for f: String in DirAccess.get_files_at(d):
			out[f] = FileAccess.get_file_as_bytes(d.path_join(f))
	return out


static func describe(state: Dictionary) -> String:
	var names: Array = state.keys()
	names.sort()
	var out: Array[String] = []
	for f: String in names:
		out.append("%s:%d" % [f, (state[f] as PackedByteArray).size()])
	return " ".join(out)


# --- crash recorder ----------------------------------------------------------------

static func snap_dir() -> String:
	return OS.get_environment("C201_SNAP")


## True when the snapfs.so shim is preloaded and watches this run's save folder.
static func native() -> bool:
	return snap_dir() != "" and OS.get_environment("LD_PRELOAD").contains("snapfs") \
		and OS.get_environment("C201_WATCH") != "" and SaveManager.dev_dir.contains(OS.get_environment("C201_WATCH"))


## Runs `op` (a production call) and returns every file state a kill could leave:
## {ok, log: [[kind, file, file2]], states: [{label, files}]}. states[0] is the folder
## before the first mutation. Without the shim only that state and the write
## order are unknown, so `states` holds just the state before the call.
func record(op: Callable) -> Dictionary:
	SaveManager.finish_write()
	var before := files()
	if not native():
		return {"ok": op.call(), "log": [], "states": [{"label": "before the call (no shim)", "files": before}], "native": false}
	var out := snap_dir()
	DirAccess.make_dir_recursive_absolute(out)
	_clear_snaps(out)
	FileAccess.open(out.path_join("ARMED"), FileAccess.WRITE).close()
	var ok: Variant = op.call()
	SaveManager.finish_write()
	DirAccess.remove_absolute(out.path_join("ARMED"))
	var log: Array = []
	var snaps: Array = []
	for line: String in FileAccess.get_file_as_string(out.path_join("log.txt")).split("\n", false):
		var c := line.split("\t")
		log.append([c[1], c[2].get_file(), c[3].get_file() if c.size() > 3 else ""])
		snaps.append(_read_dir(out.path_join(c[0])))
	_clear_snaps(out)
	var after := files()
	var states: Array = []
	var seen := {}
	for i: int in log.size():
		var label := "before #%d %s %s" % [i + 1, log[i][0], log[i][1]]
		_add_state(states, seen, label, snaps[i])
		if log[i][0] == "close-write":
			# The whole temp file exists only after the close. A power cut can leave
			# any prefix of it: none, half, or all but the last byte.
			var whole: Dictionary = snaps[i + 1] if i + 1 < snaps.size() else after
			var name: String = log[i][1]
			if whole.has(name):
				var bytes: PackedByteArray = whole[name]
				for cut: Array in [["zero", 0], ["half", bytes.size() / 2], ["short", bytes.size() - 1]]:
					var torn := (snaps[i] as Dictionary).duplicate()
					torn[name] = bytes.slice(0, int(cut[1]))
					_add_state(states, seen, "%s torn(%s)" % [label, cut[0]], torn)
	return {"ok": ok, "log": log, "states": states, "native": true}


static func _add_state(states: Array, seen: Dictionary, label: String, state: Dictionary) -> void:
	var names: Array = state.keys()
	names.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA1)
	for f: String in names:
		ctx.update(f.to_utf8_buffer())
		ctx.update(PackedByteArray([0]))
		if not (state[f] as PackedByteArray).is_empty():
			ctx.update(state[f])
		ctx.update(PackedByteArray([1]))
	var h := ctx.finish().hex_encode()
	if seen.has(h):
		return
	seen[h] = true
	states.append({"label": label, "files": state})


static func _clear_snaps(out: String) -> void:
	for d: String in DirAccess.get_directories_at(out):
		for f: String in DirAccess.get_files_at(out.path_join(d)):
			DirAccess.remove_absolute(out.path_join(d).path_join(f))
		DirAccess.remove_absolute(out.path_join(d))
	DirAccess.remove_absolute(out.path_join("log.txt"))
	DirAccess.remove_absolute(out.path_join("ARMED"))


# --- ledger ------------------------------------------------------------------------

func _live() -> Array:
	var v: Variant = GameState.orbit.get(TX)
	return v if v is Array else []


func _new_tx(kind: String, parts: float, cubes: float, tier: int = 0) -> int:
	var id := next_id
	next_id += 1
	ledger[id] = {"k": Homeward.current_planet(), "kind": kind, "parts": parts, "cubes": cubes, "tier": tier}
	var list := _live().duplicate()
	list.append(id)
	GameState.orbit[TX] = list
	return id


func earn(parts: float, cubes: float = 0.0) -> int:
	if parts > 0.0:
		GameState.add_currency("parts", BigNum.from_float(parts))
	if cubes > 0.0:
		GameState.add_currency("cubes", BigNum.from_float(cubes))
	return _new_tx("earn", parts, cubes)


## A purchase kept in this world's save, paid from the shared Parts wallet.
func spend(parts: float) -> int:
	if parts <= 0.0 or not GameState.spend("parts", BigNum.from_float(parts)):
		return 0
	return _new_tx("spend", -parts, 0.0)


func parts() -> float:
	return GameState.get_currency("parts").to_float()


func cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## Call after every way into a world. A state with no transaction list is a
## landing the game just prepared: the ledger books that planet's kit once.
func note_arrival() -> void:
	if GameState.orbit.has(TX):
		return
	GameState.orbit[TX] = []
	var k := Homeward.current_planet()
	if k > 0:
		var kit := Homeward.arrival_kit(k)
		_new_tx("kit", float(kit.get("parts", 0.0)), float(kit.get("cubes", 0.0)))


## Ids visible right now: the live world plus every other world's slot file.
func visible() -> Array:
	var out: Array = []
	for id: Variant in _live():
		out.append(int(id))
	for w: Dictionary in CradleMode.worlds():
		var slot := int(w.get("slot", -1))
		if slot < 0 or slot == SaveManager.slot or slot == CradleMode.LEGACY_CHALLENGE_SLOT:
			continue
		for id: Variant in _slot_ids(slot):
			if int(id) not in out:
				out.append(int(id))
	return out


func _slot_ids(slot: int) -> Array:
	var v: Variant = SaveManager.read_world(SaveManager.slot_path(slot)).get("orbit", {}).get(TX)
	return v if v is Array else []


## Compares the game with the ledger. Returns findings ("" prefix = class):
##   DUP +n / LOSS -n   Parts differ from the visible transactions
##   LOCAL              the planet's own money differs from its transactions
##   DRIVE              the profile's drive differs from the visible payments
##   LOST-COMMIT        an acknowledged checkpoint's transaction is gone
##   WORLDS             two world records for one planet
func audit() -> Array[String]:
	var bad: Array[String] = []
	var want_parts := 0.0
	var want_cubes := 0.0
	var want_drive := base_drive
	var ids := visible()
	var live: Array = []
	for id: Variant in _live():
		live.append(int(id))
	for id: int in ids:
		var t: Dictionary = ledger.get(id, {})
		want_parts += float(t.get("parts", 0.0))
		want_drive = maxi(want_drive, int(t.get("tier", 0)))
		if id in live:
			want_cubes += float(t.get("cubes", 0.0))
	var diff := parts() - want_parts
	if absf(diff) > 0.001:
		bad.append("%s %+d: Parts %.0f, ledger %.0f" % ["DUP" if diff > 0.0 else "LOSS", int(round(diff)), parts(), want_parts])
	if absf(cubes() - want_cubes) > 0.001:
		bad.append("LOCAL %+d: planet money %.0f, ledger %.0f" % [int(round(cubes() - want_cubes)), cubes(), want_cubes])
	if Homeward.drive() != want_drive:
		bad.append("DRIVE: profile tier %d, paid tier %d" % [Homeward.drive(), want_drive])
	for k: int in acked:
		var wi := Homeward.world_of(k)
		var have: Array = []
		if wi >= 0:
			var slot := int(CradleMode.worlds()[wi].get("slot", -1))
			for id: Variant in (_live() if slot == SaveManager.slot else _slot_ids(slot)):
				have.append(int(id))
		for id: int in acked[k]:
			if id not in have:
				bad.append("LOST-COMMIT: planet %d lost acknowledged transaction %d (%s)" % [k, id, str(ledger.get(id))])
				break
	var per := {}
	for w: Dictionary in CradleMode.worlds():
		var p := Homeward._planet_of(w) if w.has("planet") else (0 if int(w.get("index", -1)) == 0 else -1)
		per[p] = int(per.get(p, 0)) + 1
		if int(per[p]) == 2:
			bad.append("WORLDS: two world records for planet %d" % p)
	return bad


func mark() -> Dictionary:
	return {"files": files(), "acked": acked.duplicate(true)}


## Puts a recorded folder back and forgets everything a restart forgets.
func crash_to(state: Dictionary, acked_before: Dictionary) -> void:
	put(state)
	acked = acked_before.duplicate(true)
	relaunch()


# --- production steps ----------------------------------------------------------------

func save() -> bool:
	if not SaveManager.save_game(false):
		return false
	_ack()
	return true


func _ack() -> void:
	var list: Array = []
	for id: Variant in _live():
		list.append(int(id))
	acked[Homeward.current_planet()] = list


## OrbitSites._begin_launch: the pad save first, then the hop. `arrive` adds the
## arrival checkpoint (OrbitSites.prepare_arrival).
func fly(k: int, arrive: bool = false) -> bool:
	if not save():
		return false
	if not Homeward.travel_to_planet(k, null):
		return false
	note_arrival()
	return save() if arrive else true


## The title's Continue after a restart.
func continue_game() -> bool:
	relaunch()
	if CradleMode.read_continue_save().is_empty() or not SaveManager.load_game():
		return false
	note_arrival()
	return true


## The title's world picker after a restart, then Continue.
func pick(k: int) -> bool:
	relaunch()
	var wi := Homeward.world_of(k)
	if wi < 0 or not CradleMode.select_world(wi):
		return false
	if SaveManager.has_save() and not SaveManager.load_game():
		return false
	note_arrival()
	return true


## Forced state: the gates of the next drive are opened (restoration share), the
## price is earned as ledger transactions, then the production purchase runs.
func fund_drive() -> Dictionary:
	Homeward.hud_override = 1.0
	for p: Dictionary in Homeward.planets():
		(Homeward.state()["pct"] as Dictionary)[str(p["id"])] = 1.0
	var nd := Homeward.next_drive()
	if nd.is_empty() or (nd.get("cost", {}) as Dictionary).is_empty():
		return {}
	var cost: Dictionary = nd["cost"]
	var need_parts := maxf(0.0, float(cost.get("parts", 0.0)) - parts())
	var need_cubes := maxf(0.0, float(cost.get("cubes", 0.0)) - cubes())
	if need_parts > 0.0 or need_cubes > 0.0:
		earn(need_parts, need_cubes)
	return nd if Homeward.drive_blocker() == "" else {}


func buy_drive() -> bool:
	var nd := fund_drive()
	if nd.is_empty():
		return false
	var cost: Dictionary = nd["cost"]
	var id := _new_tx("drive", -float(cost.get("parts", 0.0)), -float(cost.get("cubes", 0.0)), int(nd["tier"]))
	if Homeward.buy_drive():
		_ack()
		return true
	var list := _live().duplicate()
	list.erase(id)
	GameState.orbit[TX] = list
	ledger.erase(id)
	return false


func new_game() -> bool:
	if not CradleMode.reset_all():
		return false
	relaunch()
	acked = {}
	base_drive = 0
	GameState.orbit[TX] = []
	return save()


## Which validated proposals are in this tree (reported with every result).
static func tree() -> String:
	var src := FileAccess.get_file_as_string("res://systems/cradle_mode.gd")
	var tags: Array[String] = []
	if src.contains("set_aside_cut_landing"):
		tags.append("O011")
	if src.contains("must make the\n\t\t# same choice") or src.contains("Start from the newest checkpoint, as Continue does"):
		tags.append("O029")
	if src.contains("[C201]"):
		tags.append("C201")
	return "base" if tags.is_empty() else "base+" + "+".join(tags)
