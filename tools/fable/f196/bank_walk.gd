extends RefCounted
## F196 harness: the real game (scenes/slice.tscn, the Profiles page calls, the save
## file) on its own save folder, and one fixed cleanup of the Wend's two banks that can
## be replayed on any profile. Everything the walk reads is the game's own Bellford node.
##
## Profiles:
##   fresh     a new game on this build (flags.wend_local_route set by the landing)
##   old       the same ground saved before that flag existed, opened with Continue
##   old_shore a save on the older coast (--shore-old ground), opened with Continue

const DEV_DIR := "fable_f196"
const SLICE := "res://scenes/slice.tscn"

var host: Node
var world: Node3D
var _keep: Dictionary = {}


func _init(p_host: Node) -> void:
	host = p_host


func begin() -> void:
	_keep = {
		"dev_dir": SaveManager.dev_dir, "profile_slot": SaveManager.profile_slot, "slot": SaveManager.slot,
		"enabled": SaveManager.enabled, "profile": CradleMode.profile.duplicate(true), "persist": CradleMode.persist,
		"path_override": CradleMode.path_override, "args": DevHooks.args.duplicate(),
	}
	SaveManager.finish_write()
	SaveManager.dev_dir = DEV_DIR
	wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	DevHooks.args.erase("fresh")
	DevHooks.args.erase("nosave")
	for k: String in ["orbit", "no-intro"]:
		DevHooks.args[k] = "1"


func end() -> void:
	await quit(false)
	SaveManager.finish_write()
	wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep["dev_dir"]
	SaveManager.profile_slot = _keep["profile_slot"]
	SaveManager.slot = _keep["slot"]
	SaveManager.enabled = _keep["enabled"]
	CradleMode.profile = _keep["profile"]
	CradleMode.persist = _keep["persist"]
	CradleMode.path_override = _keep["path_override"]
	DevHooks.args = _keep["args"]
	GameState.new_game()


static func wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func new_game(n: int, pilot: String) -> void:
	await quit(false)
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	ProfilePicker.start_new_game(pilot)
	await _build()


func continue_game(n: int) -> void:
	await quit(false)
	if n != SaveManager.profile_slot:
		SaveManager.set_profile(n)
		CradleMode.reload_for_profile()
	CradleMode.select_world(CradleMode.current_index())
	await _build()


## Quit to Title with a save, then Continue: what a player does between two sittings.
func save_and_continue(n: int) -> void:
	await quit(true)
	await continue_game(n)


func _build() -> void:
	world = (load(SLICE) as PackedScene).instantiate()
	host.add_child(world)
	var t0 := Time.get_ticks_msec()
	while (world.get("orbit") == null or orbit().layers == null or orbit().sites == null) and Time.get_ticks_msec() - t0 < 240000:
		await host.get_tree().process_frame
	for k: int in 3:
		await host.get_tree().physics_frame


func orbit() -> SliceOrbit:
	return world.get("orbit") as SliceOrbit


func town() -> Bellford:
	return Bellford.inst if Bellford.active() else null


func quit(save: bool = true) -> void:
	if not is_instance_valid(world):
		world = null
		return
	if save:
		SaveManager.save_game()
	host.get_tree().paused = false
	world.queue_free()
	world = null
	for k: int in 3:
		await host.get_tree().process_frame
	SaveManager.finish_write()
	SaveManager._timer = 0.0


## The three profiles, each left open at its first frame. Returns "" or what went wrong.
func open_profile(kind: String, n: int) -> String:
	match kind:
		"fresh":
			await new_game(n, "Fresh")
		"old":
			await new_game(n, "Old")
			GameState.flags.erase("wend_local_route")  # the save predates the flag
			await save_and_continue(n)
		"old_shore":
			DevHooks.args["shore-old"] = "1"
			await new_game(n, "Coast")
			DevHooks.args.erase("shore-old")
			GameState.flags.erase("wend_local_route")
			await save_and_continue(n)
	return "" if town() != null else "no river town on profile " + kind


# --- The cleanup ------------------------------------------------------------------------

## The bank's blocks that still hold junk, nearest the bank's own middle first. The same
## list on every profile that shares the ground.
func dirty_order(bank: String) -> PackedInt32Array:
	var t: Bellford = town()
	var g: OrbitPlanet = orbit().globe
	var list: PackedInt32Array = t.west_cells if bank == "west" else t.east_cells
	var from: Vector3 = (t.geo["c0"] as Vector3).normalized() if bank == "west" else t.world_at(BellfordRiver.east_core(t.geo)).normalized()
	var rows: Array = []
	for c: int in list:
		if g.cells.state[c] == 5 or (g.cells.flags[c] & SphereCells.F_HUB) != 0 or not g.cells.is_dirty(c):
			continue
		rows.append([g.grid.centers[c].distance_squared_to(from), c])
	rows.sort()
	var out := PackedInt32Array()
	for r: Array in rows:
		out.append(int(r[1]))
	return out


## One block comes clean, the way robot work lands it (core/sphere_work.gd).
func clean(c: int) -> void:
	var g: OrbitPlanet = orbit().globe
	SphereWork.write_cell(g.cells, g.get("field") as SphereField, c, 0.0)


## What the card and the bridge controls say now.
func reading() -> Dictionary:
	var t: Bellford = town()
	t._measure()
	var task: Dictionary = t.crossing_task() if Bellford.crossing_due() else {}
	return {"task": str(task.get("id", "")), "need": int(task.get("need", 0)), "have": int(task.get("have", 0)),
		"west": t.totals.west.x, "east": t.totals.east.x, "fixed": Bellford.bridge_fixed(),
		"banks": bool(GameState.flags.get(Bellford.FLAG_BANKS, false)), "prompt": t.prompt(),
		"repair_at": t._blocks_needed(t.totals.west.y, t.west_needed()),
		"goal_w": t._blocks_needed(t.totals.west.y, t.bank_goal()), "goal_e": t._blocks_needed(t.totals.east.y, t.bank_goal()),
		"local": t.local_route(), "inland": t.inland(), "due": Bellford.crossing_due()}


## Plays `script` ([[bank, clean blocks to reach], ...]) on the open profile. The player
## repairs the bridge the moment the controls allow it. `stops` are west counts at which
## the game is saved, quit and continued on profile n. Returns one row per event:
## {at: "w12 e0", task, need, ...} whenever the card's task or the bridge changes.
func walk(script: Array, n: int = -1, stops: Array = []) -> Array:
	var rows: Array = []
	var last: String = "?"
	var todo: Array = stops.duplicate()
	for leg: Array in script:
		var bank: String = leg[0]
		var order: PackedInt32Array = dirty_order(bank)
		var i: int = 0
		while true:
			var r: Dictionary = reading()
			if not r["fixed"] and int(r["west"]) >= int(r["repair_at"]):
				r["at"] = "w%d e%d" % [r["west"], r["east"]]
				r["offer"] = true
				rows.append(r)
				GameState.add_all(town().cost())
				town().use()
				r = reading()
				r["repaired_here"] = true
			var key: String = "%s|%s|%d" % [r["task"], r["fixed"], r["need"]]
			if key != last or r.has("repaired_here"):
				last = key
				r["at"] = "w%d e%d" % [r["west"], r["east"]]
				rows.append(r)
			if not todo.is_empty() and bank == "west" and int(r["west"]) >= int(todo[0]) and n >= 0:
				todo.pop_front()
				await save_and_continue(n)
				var again: Dictionary = reading()
				again["at"] = "w%d e%d after Continue" % [again["west"], again["east"]]
				again["continued"] = true
				rows.append(again)
				order = dirty_order(bank)
				i = 0
			if int(r[bank]) >= int(leg[1]) or i >= order.size():
				break
			clean(order[i])
			i += 1
	var end_row: Dictionary = reading()
	end_row["at"] = "w%d e%d at the end" % [end_row["west"], end_row["east"]]
	rows.append(end_row)
	return rows


## The order of tasks the card showed, without repeats.
static func phases(rows: Array) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in rows:
		if r.has("continued"):
			continue
		var t: String = str(r["task"]) if str(r["task"]) != "" else "none"
		if out.is_empty() or out[out.size() - 1] != t:
			out.append(t)
	return out
