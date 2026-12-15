extends Node
## F202 probe: the cooldown of systems/fable/f202/invite_cooldown.gd laid over the real event
## director in the real game, fresh scratch profile only. The director is not edited: before a
## step the probe holds its countdown while the budget is empty and hides the things that are
## resting from its pick, which is what the two-line change in docs/fable/F202.md would do.
##   godot --headless --path . res://tools/fable/f202/cooldown.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=NEW [--f202-out=FILE] [--f202-hours=4]
## Every run reloads (event state and cooldown through JSON, new director) every 2 to 10 minutes
## and pauses every 3 to 15, so the numbers include Continue and paused time.

const Ledger := preload("res://systems/fable/f201/invite_ledger.gd")
const Cool := preload("res://systems/fable/f202/invite_cooldown.gd")
const DT := 0.5

var lines: PackedStringArray = []
var w: Node
var home: Vector3
var found0: PackedByteArray
var toasts := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f202] " + text)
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
	ev.active = {}
	ev.queue_free()


## player: "ignores", "follows", "half" (follows every second invitation on average) or
## "late" (ignores for the first half of the run, follows after).
func _replay(policy: String, c: Dictionary, on: bool, player: String, hours: float, seed_n: int) -> Dictionary:
	GameState.flags["events"] = {"next_in": float(WorldEvents.sched().get("first_after_s", 210)), "recent": [], "done": {}}
	GameState.stats["hexes_cleaned"] = 10
	GameState.flags["has_signal_finder"] = true
	for i: int in found0.size():
		w.field.part_found[i] = found0[i]
	w.patch.global_position = home
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n * 7919 + 13
	var ev := _director(seed_n)
	var led := Ledger.new()
	var cool: Dictionary = Cool.fresh(c)
	var t := 0.0
	var fresh := true
	var follow_at := INF
	var seeds := seed_n
	var next_reload := rng.randf_range(120.0, 600.0)
	var next_pause := rng.randf_range(180.0, 900.0)
	var collected := 0
	var held_s := 0.0       # active seconds the director was ready and the cooldown said no
	var first_after_half := -1.0
	var cur := ""
	var paused_s := 0.0
	var pause_moves := 0
	while t < hours * 3600.0:
		if t >= next_reload:
			next_reload = t + rng.randf_range(120.0, 600.0)
			GameState.flags["events"] = JSON.parse_string(JSON.stringify(GameState.flags["events"]))
			cool = Cool.clean(JSON.parse_string(JSON.stringify(cool)), c)
			_drop(ev)
			seeds += 1
			ev = _director(seeds)
			fresh = true
		if t >= next_pause:
			next_pause = t + rng.randf_range(180.0, 900.0)
			var before: String = JSON.stringify([GameState.flags["events"], cool])
			w.set("launching", true)
			var n: int = rng.randi_range(20, 2400)
			for i: int in n:
				ev._process(DT)  # the cooldown is not ticked: the caller ticks it only in play
			w.set("launching", false)
			paused_s += n * DT
			pause_moves += int(JSON.stringify([GameState.flags["events"], cool]) != before)
		var hidden: Array[int] = []
		var ps: Dictionary = WorldEvents.persist_state()
		if on:
			Cool.tick(cool, DT, c)
			if ev.active.is_empty() and not (fresh and ps.get("active") is Dictionary):  # a saved event is put back, not gated
				if not Cool.allows(cool, c):
					if float(ps.get("next_in", 0.0)) <= DT:
						ps["next_in"] = DT * 2.0
						held_s += DT
				elif float(ps.get("next_in", 0.0)) <= DT:
					for i: int in w.field.part_found.size():
						if w.field.part_found[i] == 0 and Cool.blocked(cool, "rare_part_signal:%d" % i):
							w.field.part_found[i] = 1
							hidden.append(i)
		var was: String = str(ev.active.get("id", ""))
		var toasts0 := toasts
		ev._process(DT)
		t += DT
		for i: int in hidden:
			w.field.part_found[i] = 0
		if not hidden.is_empty() and ev.active.is_empty():
			held_s += DT
		var now: String = str(ev.active.get("id", ""))
		if now != "":
			led.shown(DT)
		if was == "" and now != "":
			var what: String = now + ":" + str(ev.active.get("part", ""))
			var returned: bool = fresh and toasts == toasts0
			led.start(t, now, what, returned)
			cur = what
			if not returned:
				if on:
					Cool.invited(cool, what, c)
				var follows: bool = player == "follows" or (player == "half" and rng.randf() < 0.5) or (player == "late" and t >= hours * 1800.0)
				follow_at = t + rng.randf_range(30.0, 150.0) if follows else INF
				if player == "late" and t >= hours * 1800.0 and first_after_half < 0.0:
					first_after_half = t - hours * 1800.0
		elif was != "" and now == "":
			led.end(t, was)
			var followed: bool = cur != "" and w.field.part_found[int(cur.get_slice(":", 1))] == 1
			collected += int(followed)
			if on:
				Cool.outcome(cool, cur, followed, c)
			follow_at = INF
		if now == "rare_part_signal" and t >= follow_at:
			w.field.part_found[int(ev.active["part"])] = 1
			follow_at = INF
		fresh = false
	_drop(ev)
	var s: Dictionary = led.summary(t)
	s["collected"] = collected
	s["held_s"] = held_s
	_say("%-22s %-8s | invites %3d = %5.2f/h | same thing again %2d, longest run %2d | collected %2d | banner up %2.0f%% | start-start min %4.0f med %4.0f s | held back %5.0f s%s | paused %.0f s, state moved %d" % [
		policy, player, s.invites, s.per_hour, s.repeats, s.longest_run, collected, 100.0 * s.shown_share, s.gap_min, s.gap_med, held_s,
		(" | first invitation after he starts following: %.0f s" % first_after_half) if player == "late" else "", paused_s, pause_moves])
	return s


func _run() -> void:
	var so: Node = null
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
	(w.get("events") as WorldEvents).set_process(false)
	EventBus.toast.connect(func(_text: String, kind: String = "") -> void:
		if kind == "story":
			toasts += 1)
	home = w.patch.global_position
	found0 = PackedByteArray()
	for i: int in w.field.part_pos.size():
		found0.append(w.field.part_found[i])
	var hours := 4.0
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f202-out="):
			out = a.trim_prefix("--f202-out=")
		if a.begins_with("--f202-hours="):
			hours = float(a.trim_prefix("--f202-hours="))
	_say("ready after %.0f s; %d hidden parts in the loaded ground; %.0f h of active play per run" % [waited, found0.size(), hours])
	var policies: Array = [
		["live", Cool.cfg(), false],
		["rest ignored 15 min", Cool.cfg({"refill_s": 0.0, "growth": 1.0}), true],
		["rest, doubling to 2 h", Cool.cfg({"refill_s": 0.0}), true],
		["budget 3 + 1 per 20 min", Cool.cfg({"ignored_s": 0.0}), true],
		["both (defaults)", Cool.cfg(), true],
	]
	for player: String in ["ignores", "follows", "half", "late"]:
		for p: Array in policies:
			_replay(str(p[0]), p[1], bool(p[2]), player, hours, 1)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)
