extends RefCounted
## [F172] A rare part signal (systems/events.gd, the game's own WorldEvents node) running while
## the Night Ferry finds are collected, with a quit and Continue at every point. Continue is the
## whole save, GameState.to_dict() through JSON text and GameState.from_dict(), and a new events
## node, as tests/test_event_save.gd does it. The field keeps its buried parts across the
## Continue, as the saved world does.
##
## Events: lenses, fare, echo (FieldRelics.reward), sig_start (the signal begins), sig_found (its
## part is collected and the events node runs one frame, which is when the game pays).

const Ferry := preload("res://systems/field_relics.gd")
const EVENTS: Array[String] = ["lenses", "fare", "echo", "sig_start", "sig_found"]


class Ground extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false


var host: Node
var ground: Ground
var events: WorldEvents
var faults: Array[String] = []
var sequences := 0
var checks := 0
var signal_part := -1
var parts_after_signal := -1.0
var _kept: Dictionary = {}


func open(parent: Node) -> void:
	host = parent
	_kept = GameState.to_dict()


func close() -> void:
	_drop()
	GameState.from_dict(_kept)


func _drop() -> void:
	if is_instance_valid(events):
		events.active = {}
	if is_instance_valid(ground):
		ground.free()
	ground = null
	events = null


func _fresh(start: Dictionary) -> void:
	_drop()
	GameState.new_game()
	for k: String in start:
		GameState.flags[k] = (start[k] as Variant)
	GameState.flags["has_signal_finder"] = true
	GameState.stats["hexes_cleaned"] = 10
	ground = Ground.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	ground.field = HexField.new(3, 10.0, 5)
	ground.field.generate(types, Vector2i(40, 50))
	ground.field.bury_parts(Economy.read_json("res://data/parts.json"))
	ground.patch = Node3D.new()
	ground.add_child(ground.patch)
	host.add_child(ground)
	_director()
	signal_part = -1
	parts_after_signal = -1.0


func _director() -> void:
	events = WorldEvents.new()
	events.world = ground
	events.rng.seed = 172
	ground.add_child(events)
	events.set_process(false)
	events.rng.seed = 172
	events._process(0.1)


func continue_game() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	events.active = {}
	events.free()
	GameState.from_dict(d)
	_director()


func parts() -> float:
	return GameState.get_currency("parts").to_float()


func signals_done() -> int:
	return int((WorldEvents.persist_state().get("done", {}) as Dictionary).get("rare_part_signal", 0))


func act(event: String) -> bool:
	match event:
		"lenses", "fare", "echo":
			return Ferry.reward(event)
		"sig_start":
			var ok := events.start("rare_part_signal", true)
			if ok:
				signal_part = int(events.active["part"])
				events._process(0.1)
			return ok
		"sig_found":
			var before := parts()
			ground.field.part_found[signal_part] = 1
			events._process(0.1)
			parts_after_signal = parts() - before
			return parts_after_signal > 0.0
	return false


## After `done`: the fare paid 30 exactly once, the signal paid once (50 to 100 Parts plus one
## robot part's worth), the Codex holds exactly the finds made, a started signal is still the
## same part until it is found, and nothing is counted twice.
func check(done: Array, where: String, paid: Dictionary) -> void:
	checks += 1
	var want: float = (30.0 if "fare" in done else 0.0) + float(paid.get("signal", 0.0))
	if not is_equal_approx(parts(), want):
		faults.append("%s: %.0f Parts, expected %.0f" % [where, parts(), want])
	for id: String in ["lenses", "fare", "echo"]:
		if Codex.is_unlocked("relics:" + id) != (id in done):
			faults.append("%s: Codex relics:%s is %s" % [where, id, Codex.is_unlocked("relics:" + id)])
	var running := "sig_start" in done and not ("sig_found" in done)
	if running != (not events.active.is_empty()):
		faults.append("%s: signal running is %s" % [where, not events.active.is_empty()])
	if running and int(events.active.get("part", -1)) != signal_part:
		faults.append("%s: the signal moved to part %s" % [where, events.active.get("part", -1)])
	if signals_done() != (1 if "sig_found" in done else 0):
		faults.append("%s: %d signals counted" % [where, signals_done()])


func run(start_name: String, start: Dictionary, order: Array, reload_after: int) -> void:
	sequences += 1
	_fresh(start)
	var done: Array = []
	var paid: Dictionary = {}
	var where := "%s | %s | Continue after %d" % [start_name, ",".join(PackedStringArray(order)), reload_after]
	if reload_after == 0:
		continue_game()
	for i: int in order.size():
		var e := str(order[i])
		if not act(e):
			faults.append("%s: %s did not happen" % [where, e])
		if e == "sig_found":
			paid["signal"] = parts_after_signal
			if parts_after_signal < 50.0:
				faults.append("%s: the signal paid %.0f Parts" % [where, parts_after_signal])
		done.append(e)
		check(done, where + " | after " + e, paid)
		if reload_after == i + 1:
			continue_game()
			check(done, where + " | after Continue", paid)
	# Everything asked again, a few frames, Continue, and again.
	for pass_no: int in 2:
		for id: String in ["lenses", "fare", "echo"]:
			if id in done and Ferry.reward(id):
				faults.append("%s: %s was granted again (pass %d)" % [where, id, pass_no + 2])
		for k: int in 3:
			events._process(0.1)
		check(done, where + " | asked again %d" % (pass_no + 2), paid)
		continue_game()
	_drop()


## Orders of EVENTS with the signal started before its part is found.
static func orders() -> Array:
	var out: Array = []
	_perm(EVENTS.duplicate(), [], out)
	return out


static func _perm(left: Array, head: Array, out: Array) -> void:
	if left.is_empty():
		if head.find("sig_start") < head.find("sig_found"):
			out.append(head.duplicate())
		return
	for i: int in left.size():
		var rest := left.duplicate()
		rest.remove_at(i)
		_perm(rest, head + [left[i]], out)


static func starts() -> Dictionary:
	return {
		"new game": {},
		"Codex with other entries": {"codex": ["eggs:duck"]},
		"save with a finished signal list from before": {"events": {"next_in": 0.0, "recent": ["rain_shower"], "done": {"rain_shower": 2}}},
	}


func run_all() -> void:
	var all := starts()
	for name: String in all:
		for order: Array in orders():
			for cut: int in range(-1, order.size() + 1):
				run(name, all[name], order, cut)
