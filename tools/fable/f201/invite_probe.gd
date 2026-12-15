extends Node
## F201 probe: the real event director (systems/events.gd) in the real game on a fresh scratch
## profile, stepped by hand so hours of active play take seconds. Never run it on a player's save.
##   godot --headless --path . res://tools/fable/f201/invite.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=NEW [--f201-out=FILE] [--f201-hours=20]
## Each run counts invitations (an event that starts with its toast), the gaps between them and
## how often the same thing is offered again, for players who ignore or follow them, with
## reloads (the save's JSON and a new director), flights (a new director at another spot) and
## pauses (the director's own pause test).

const Ledger := preload("res://systems/fable/f201/invite_ledger.gd")
const DT := 0.5

var lines: PackedStringArray = []
var so: Node
var w: Node
var home: Vector3
var spots: Array[Vector3] = []
var found0: PackedByteArray
var toasts := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f201] " + text)
	lines.append(text)


func _first(kind: String) -> Node:
	for n: Node in get_tree().root.find_children("*", kind, true, false):
		return n
	return null


func _director(seed_n: int) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	ev.rng.seed = seed_n
	return ev


func _drop(ev: WorldEvents) -> void:
	ev._clear_props()
	ev.active = {}  # the old process is gone; nothing of it finishes the event
	ev.queue_free()


## One replay. opts: finder (bool), robot (bool), follow_s ([lo, hi] or [] to ignore),
## reload_s, flight_s, pause_s ([lo, hi] active seconds between ops, or [] for none).
func _replay(label: String, hours: float, seed_n: int, opts: Dictionary) -> Dictionary:
	GameState.flags["events"] = {"next_in": float(WorldEvents.sched().get("first_after_s", 210)), "recent": [], "done": {}}
	GameState.stats["hexes_cleaned"] = 10
	for i: int in found0.size():
		w.field.part_found[i] = found0[i]
	w.patch.global_position = home
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n * 7919 + 13
	var ev := _director(seed_n)
	var led := Ledger.new()
	var next_op := {}
	for k: String in ["reload_s", "flight_s", "pause_s"]:
		var r: Array = opts.get(k, [])
		next_op[k] = rng.randf_range(float(r[0]), float(r[1])) if r.size() == 2 else INF
	var t := 0.0
	var fresh := true
	var follow_at := INF
	var seeds := seed_n
	var paused_s := 0.0
	var pause_moves := 0
	var fails := 0
	toasts = 0
	while t < hours * 3600.0:
		for k: String in next_op:
			if t < float(next_op[k]):
				continue
			var r: Array = opts[k]
			next_op[k] = t + rng.randf_range(float(r[0]), float(r[1]))
			match k:
				"reload_s":
					GameState.flags["events"] = JSON.parse_string(JSON.stringify(GameState.flags["events"]))
					_drop(ev)
					seeds += 1
					ev = _director(seeds)
					fresh = true
					led.op(t, "reload")
				"flight_s":
					_drop(ev)
					w.patch.global_position = spots[rng.randi() % spots.size()]
					seeds += 1
					ev = _director(seeds)
					fresh = true
					led.op(t, "flight")
				"pause_s":
					# the director's own pause test: a launch in progress
					var st0: String = JSON.stringify(GameState.flags["events"])
					w.set("launching", true)
					var n: int = rng.randi_range(20, 2400)
					for i: int in n:
						ev._process(DT)
					w.set("launching", false)
					paused_s += n * DT
					if JSON.stringify(GameState.flags["events"]) != st0:
						pause_moves += 1
					led.op(t, "pause")
		GameState.flags["has_signal_finder"] = bool(opts.get("finder", false))
		var was: String = str(ev.active.get("id", ""))
		var before: float = float(WorldEvents.persist_state().get("next_in", 0.0))
		var toasts0 := toasts
		ev._process(DT)
		t += DT
		var now: String = str(ev.active.get("id", ""))
		if now != "":
			led.shown(DT)
		var after: float = float(WorldEvents.persist_state().get("next_in", 0.0))
		if now == "" and was == "" and before <= DT and after == float(WorldEvents.sched().get("retry_s", 40)):
			fails += 1
		if was == "" and now != "":
			var what: String = now + ":" + str(ev.active.get("part", ev.active.get("robot_name", "")))
			led.start(t, now, what, fresh and toasts == toasts0)
			var f: Array = opts.get("follow_s", [])
			follow_at = t + rng.randf_range(float(f[0]), float(f[1])) if f.size() == 2 else INF
		elif was != "" and now == "":
			led.end(t, was)
			follow_at = INF
		if now == "rare_part_signal" and t >= follow_at:
			w.field.part_found[int(ev.active["part"])] = 1  # Lumi collected it
			follow_at = INF
		fresh = false
	_drop(ev)
	var s: Dictionary = led.summary(t)
	s["label"] = label
	s["failed_starts_per_h"] = fails / (t / 3600.0)
	s["toasts"] = toasts
	s["paused_s"] = paused_s
	s["pause_moves"] = pause_moves
	_say("%-34s %5.1f h | invites %3d = %.2f/h | by id %s | same thing again %d (%.0f%%), longest run %d | gap start-start min %.0f med %.0f max %.0f s | end-start min %.0f s | under 5 min apart %d | returns after load or flight %d | failed starts %.0f/h | banner up %.0f%% of play | toasts %d%s" % [
		label, t / 3600.0, s.invites, s.per_hour, str(s.by_id), s.repeats, 100.0 * s.repeat_share, s.longest_run, s.gap_min, s.gap_med, s.gap_max, s.rest_min,
		s.close, s.returns, s.failed_starts_per_h, 100.0 * s.shown_share, toasts, (" | paused %.0f s, state moved %d times" % [paused_s, pause_moves]) if paused_s > 0.0 else ""])
	return s


func _run() -> void:
	var waited := 0.0
	while true:
		so = _first("SliceOrbit")
		if so != null and so.get("globe") != null and so.get("hub_frame") != null and so.w != null and not bool(so.w.get("building")) and so.w.get("events") != null:
			break
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		if waited > 600.0:
			_say("no game after 600 s")
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	w = so.w
	get_tree().paused = true
	(w.get("events") as WorldEvents).set_process(false)  # the game's own director stands still
	EventBus.toast.connect(func(_text: String, kind: String = "") -> void:
		if kind == "story":
			toasts += 1)
	home = w.patch.global_position
	found0 = PackedByteArray()
	var near: Array = []
	for i: int in w.field.part_pos.size():
		found0.append(w.field.part_found[i])
		near.append(OrbitUp.ground_dist(home, w.field.part_pos[i]))
	near.sort()
	_say("ready after %.0f s; %d hidden parts in the loaded ground, %.0f to %.0f m from Lumi (median %.0f)" % [waited, near.size(), near[0], near[-1], near[near.size() / 2]])
	_say("schedule %s" % str(WorldEvents.sched()))
	var cmd := _first("SphereCommand") as SphereCommand
	for cell: int in cmd.grid.cells_around(cmd.crew.hub_cell, 9):
		if cmd.crew.cells.state[cell] != 5 and cmd.grid.distance_m(cell, cmd.crew.hub_cell) > 70.0 and spots.size() < 6 and cell % 7 == 0:
			spots.append(cmd.surface.ground(cmd.grid.centers[cell]) + cmd.grid.centers[cell] * 0.3)
	spots.append(home)
	_say("flight spots: %d, within 90 m of the Landing Yard" % spots.size())
	var hours := 20.0
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f201-out="):
			out = a.trim_prefix("--f201-out=")
		if a.begins_with("--f201-hours="):
			hours = float(a.trim_prefix("--f201-hours="))

	# Stage 1: a robot, no Signal Finder. Only the hiccup is "eligible" and it cannot start here.
	cmd.crew.spawn("scoopie", 0, cmd.crew.hub_cell, cmd.crew.hub_cell, "F201 Bot")
	var ctx: Dictionary = (w.get("events") as WorldEvents).context()
	_say("with one robot: context %s, eligible %s, fleet.robots() %d" % [str(ctx), str(WorldEvents.eligible_ids(ctx)), (w.get("fleet") as Fleet).robots().size()])
	_replay("robot, no finder, ignores", 4.0, 1, {})
	# Stage 2: Signal Finder.
	for seed_n: int in [1, 2, 3]:
		_replay("finder, ignores (seed %d)" % seed_n, hours, seed_n, {"finder": true})
	for seed_n: int in [1, 2, 3]:
		_replay("finder, follows (seed %d)" % seed_n, hours, seed_n, {"finder": true, "follow_s": [30.0, 150.0]})
	_replay("finder, ignores, pauses", hours, 1, {"finder": true, "pause_s": [60.0, 600.0]})
	_replay("finder, ignores, reload 1-5 min", hours, 1, {"finder": true, "reload_s": [60.0, 300.0]})
	_replay("finder, ignores, reload 5-60 s", hours, 1, {"finder": true, "reload_s": [5.0, 60.0]})
	_replay("finder, ignores, flight 1-5 min", hours, 1, {"finder": true, "flight_s": [60.0, 300.0]})
	_replay("finder, follows, flight 20-90 s", hours, 1, {"finder": true, "follow_s": [30.0, 150.0], "flight_s": [20.0, 90.0]})
	_replay("finder, follows, all three", hours, 1, {"finder": true, "follow_s": [30.0, 150.0], "flight_s": [60.0, 400.0], "reload_s": [120.0, 900.0], "pause_s": [120.0, 900.0]})
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
