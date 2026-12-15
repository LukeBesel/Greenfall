extends RefCounted
## [f068] The 15% launch gate as whole cells, and a search over the orders in which the things
## that move it can happen. Every verdict comes from the game's own code (Homeward.leave_ready,
## store_current, sanitize, Goals' `value >= target`); this file only drives it and keeps count.
## docs/fable/F068.md has the findings and the proposed integration.

const EVENTS: Array[String] = ["clean", "pave_dirty", "pave_clean", "refill", "tick", "poll", "reload"]


## The fewest clean cells of `counted` that reach `pct`, in whole numbers (pct to a hundredth of a
## percent, as the data files give it).
static func need_cells(counted: int, pct: float) -> int:
	var bp: int = roundi(pct * 10000.0)
	return int((counted * bp + 9999) / 10000)


## Whether the survey has reached planet k's gate, by counting, not by dividing.
static func met(counts: Vector2i, k: int) -> bool:
	var pct: float = Homeward.leave_pct(k)
	return pct > 0.0 and counts.y > 0 and counts.x >= need_cells(counts.y, pct)


## The proposed hook: bank the survey the moment it reaches the gate, not at the next 3 s check.
## Returns true when it stored something. Safe to call on every survey change.
static func observe(counts: Vector2i) -> bool:
	var k: int = Homeward.current_planet()
	if k < 0 or not met(counts, k) or Homeward.stored_pct(k) >= Homeward.leave_pct(k) - Homeward.SHARE_EPS:
		return false
	Homeward.store_current(float(counts.x) / float(counts.y))
	return true


## The share a card should show next to the gate: what the gate itself reads.
static func card_share(k: int) -> float:
	return Homeward.clean_share(k)


## One step of the model. `s` = {ok, n, goal} (clean cells, counted cells, the 15% goal paid).
## The profile (the stored best) is the real one, in CradleMode.profile.
static func apply(s: Dictionary, event: String, hooked: bool) -> void:
	match event:
		"clean":  # Lumi or a robot finishes a counted cell
			s.ok = mini(s.ok + 1, s.n)
		"pave_dirty":  # a town's buildings land on a junk cell: hub ground, no longer counted
			if s.n - s.ok > 0:
				s.n -= 1
		"pave_clean":  # the same on a cell a robot had already cleaned
			if s.ok > 0:
				s.ok -= 1
				s.n -= 1
		"refill":  # an old save's far pad gets its junk back (OrbitPlanet.refill_far_pads)
			s.n += 1
		"tick":  # HomewardDirector._process, every 3 s
			Homeward.store_current(float(s.ok) / float(s.n))
		"poll":  # Goals.check: value_of >= target_of on the live survey
			if float(s.ok) / float(s.n) >= Homeward.leave_pct(0):
				s.goal = true
		"reload":  # the profile through the save file and back (SaveManager.write_dict is JSON)
			var text: String = JSON.stringify(CradleMode.profile.get("homeward", {}))
			CradleMode.profile["homeward"] = Homeward.sanitize(JSON.parse_string(text))
	Homeward.hud_override = float(s.ok) / float(s.n)
	if hooked:
		observe(Vector2i(s.ok, s.n))


## Every order of up to `depth` events from `start`. Returns the shortest trace for each broken
## rule: "flip" (the gate was open and shut again), "paid_shut" (the 15% goal is paid and the gate
## is shut), "card_low" (the gate is open and the card's reading is under the mark).
static func search(start: Vector2i, depth: int, hooked: bool) -> Dictionary:
	var found: Dictionary = {}
	var fresh: Dictionary = CradleMode.profile.duplicate(true)
	_walk({"ok": start.x, "n": start.y, "goal": false}, false, [], depth, hooked, found, fresh)
	CradleMode.profile = fresh
	return found


static func _walk(s: Dictionary, was_open: bool, trace: Array, depth: int, hooked: bool, found: Dictionary, profile: Dictionary) -> int:
	var nodes: int = 1
	if depth <= 0:
		return nodes
	for event: String in EVENTS:
		var next: Dictionary = s.duplicate()
		CradleMode.profile = profile.duplicate(true)
		apply(next, event, hooked)
		var open: bool = Homeward.leave_ready(0)
		var step: Array = trace.duplicate()
		step.append("%s %d/%d%s" % [event, next.ok, next.n, " OPEN" if open else ""])
		var live: float = float(next.ok) / float(next.n)
		var shown: float = card_share(0) if hooked else live
		_note(found, "flip", was_open and not open, step)
		_note(found, "paid_shut", bool(next.goal) and not open, step)
		_note(found, "card_low", open and shown < Homeward.leave_pct(0), step)
		nodes += _walk(next, was_open or open, step, depth - 1, hooked, found, CradleMode.profile.duplicate(true))
	found["nodes"] = int(found.get("nodes", 0)) + 1
	return nodes


static func _note(found: Dictionary, rule: String, broken: bool, trace: Array) -> void:
	if broken and (not found.has(rule) or (found[rule] as Array).size() > trace.size()):
		found[rule] = trace
