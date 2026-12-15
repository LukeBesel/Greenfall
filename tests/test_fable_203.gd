extends GutTest
## F203: the one map flag shared by the player and the USB clues. A bounded search over what the
## player and the clues can do, on the live functions (SphereCommand._set_pin,
## Waypoint.set_personal, usb_clues.remember and update_pin) and on the F203 owner record.

const Clues := preload("res://systems/usb_clues.gd")
const Owner := preload("res://systems/fable/f203/flag_owner.gd")

var _flags: Dictionary
var _cmd: SphereCommand
var _ids: Array[String] = []
## Per clue: pad (known when read) and exact (known once its ground is loaded).
var _pad := {}
var _exact := {}
var _cells: Array[int] = [14, 18]


func before_all() -> void:
	for d: Dictionary in Treasures.cds("verdance"):
		if _ids.size() < 2:
			_ids.append(str(d.cd))


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_cmd = SphereCommand.new()
	autofree(_cmd)
	_cmd.grid = SphereGrid.new()
	_cmd.grid.generate(3)
	_cmd.surface = SphereSurface.new(1450)
	_cmd.crew = autofree(SphereCrew.new())


func after_each() -> void:
	GameState.flags = _flags


func _cell_point(cell: int) -> Vector3:
	return _cmd.surface.ground(_cmd.grid.centers[cell])


## Clue places. apart: every clue place is metres from any block centre (the real layout, see the
## probe). Otherwise clue 0's pad is exactly the centre of block 14.
func _layout(apart: bool) -> void:
	_pad[_ids[0]] = _cell_point(14) + (SphereGrid.frame(_cmd.grid.centers[14]).x * 3.0 if apart else Vector3.ZERO)
	_exact[_ids[0]] = _cell_point(14) + SphereGrid.frame(_cmd.grid.centers[14]).x * 21.0
	_pad[_ids[1]] = _cell_point(40) + SphereGrid.frame(_cmd.grid.centers[40]).x * 4.0
	_exact[_ids[1]] = _cell_point(40) + SphereGrid.frame(_cmd.grid.centers[40]).x * 17.0


const OPS := ["press14", "press18", "readA", "readB", "seeA", "seeB", "takeA", "takeB", "poll", "load"]


## One trace on the live functions. Returns "" or the first broken rule.
## world: {read, seen, taken} per clue; truth: who really put the flag where it is.
func _live(trace: Array) -> Dictionary:
	GameState.flags = {}
	var read := {}
	var seen := {}
	var taken := {}
	var truth := ""          # "", "player" or a clue id
	var truth_at := Vector3.ZERO
	var never_pinned := {}
	for step: int in trace.size():
		var op: String = OPS[trace[step]]
		var before := Waypoint.personal_point()
		match op:
			"press14", "press18":
				var cell: int = 14 if op == "press14" else 18
				_cmd._set_pin(cell)
				var now := Waypoint.personal_point()
				truth = "player" if now != Vector3.ZERO else ""
				truth_at = now
				continue
			"readA", "readB":
				var id: String = _ids[0 if op == "readA" else 1]
				if not taken.has(id) and Clues.remember(id, _exact[id] if seen.has(id) else _pad[id]):
					read[id] = true
					if before == Vector3.ZERO:
						truth = id
						truth_at = Waypoint.personal_point()
					else:
						never_pinned[id] = true
			"seeA", "seeB":
				seen[_ids[0 if op == "seeA" else 1]] = true
			"takeA", "takeB":
				taken[_ids[0 if op == "takeA" else 1]] = true
			"poll":
				var pin: Variant = GameState.flags.get(Clues.PIN)
				if pin is Dictionary:
					var id := str(pin.get("id", ""))
					Clues.update_pin(id, _exact[id] if seen.has(id) and not taken.has(id) else Vector3.ZERO, taken.has(id))
			"load":
				GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		var now := Waypoint.personal_point()
		if truth == "player":
			if now != truth_at:
				return {"broke": "the player's flag was %s by '%s' at step %d" % ["taken down" if now == Vector3.ZERO else "moved", op, step], "never": never_pinned}
		elif truth != "":
			if now == Vector3.ZERO:
				truth = ""
			elif now != _pad[truth] and now != _exact[truth]:
				return {"broke": "clue flag for %s points somewhere else after '%s'" % [truth, op], "never": never_pinned}
			truth_at = now
		elif now != Vector3.ZERO:
			return {"broke": "a flag appeared from '%s' with nobody setting it" % op, "never": never_pinned}
	return {"broke": "", "never": never_pinned, "left_up": truth != "" and truth != "player" and taken.has(truth)}


func _all(depth: int, f: Callable) -> void:
	var trace: Array = []
	trace.resize(depth)
	trace.fill(0)
	while true:
		f.call(trace)
		var i := depth - 1
		while i >= 0:
			trace[i] += 1
			if trace[i] < OPS.size():
				break
			trace[i] = 0
			i -= 1
		if i < 0:
			return


func test_live_rule_with_the_real_layout_never_touches_the_players_flag() -> void:
	if _ids.size() < 2:
		pass_test("fewer than two Verdance CDs")
		return
	_layout(true)
	var broke: Array = []
	var n := [0]
	var lost := [0]
	_all(5, func(trace: Array) -> void:
		n[0] += 1
		var r: Dictionary = _live(trace)
		if str(r.broke) != "" and broke.size() < 3:
			broke.append([trace.map(func(i: int) -> String: return OPS[i]), r.broke])
		lost[0] += int(not (r.never as Dictionary).is_empty()))
	assert_eq(n[0], 100000)
	assert_eq(broke, [], "every order of 5 actions")
	gut.p("live, real layout: %d traces, 0 broken; in %d a clue was read and never got the flag" % [n[0], lost[0]])
	assert_gt(lost[0], 0, "a clue read while the flag is taken gets no flag, then or later")


func test_live_rule_breaks_only_when_a_clue_sits_exactly_on_a_block_centre() -> void:
	if _ids.size() < 2:
		pass_test("fewer than two Verdance CDs")
		return
	_layout(false)
	var broke: Array = []
	var count := [0]
	_all(5, func(trace: Array) -> void:
		var r: Dictionary = _live(trace)
		if str(r.broke) != "":
			count[0] += 1
			if broke.size() < 2:
				broke.append([trace.map(func(i: int) -> String: return OPS[i]), r.broke]))
	gut.p("live, clue pad on a block centre: %d of 100000 traces break; first: %s" % [count[0], str(broke)])
	assert_gt(count[0], 0, "the two-record comparison cannot tell the player's flag from the clue's there")
	# the shortest case, spelled out: read, press (down), press (up, now his own), then pickup
	var r: Dictionary = _live([OPS.find("readA"), OPS.find("press14"), OPS.find("press14"), OPS.find("takeA"), OPS.find("poll")])
	assert_string_contains(str(r.broke), "the player's flag was taken down")


## The same traces on the owner record. Returns "" or the first broken rule.
func _owned(trace: Array) -> String:
	var st := Owner.fresh()
	var seen := {}
	var taken := {}
	var read := {}
	var where := func(id: String) -> Vector3:
		return Vector3.ZERO if taken.has(id) else (_exact[id] if seen.has(id) else _pad[id])
	var mine := Vector3.ZERO
	for step: int in trace.size():
		var op: String = OPS[trace[step]]
		match op:
			"press14", "press18":
				var p := _cell_point(14 if op == "press14" else 18)
				if Owner.point(st) == p or (Owner.clue_id(st) != "" and _cmd.grid.cell_at(_cmd.surface.up_at(Owner.point(st))) == _cmd.grid.cell_at(_cmd.surface.up_at(p))):
					Owner.player_clear(st, where)
					mine = Vector3.ZERO
				else:
					Owner.player_set(st, p)
					mine = p
			"readA", "readB":
				var id: String = _ids[0 if op == "readA" else 1]
				if not taken.has(id) and not read.has(id):
					read[id] = true
					Owner.clue_read(st, id, where.call(id))
			"seeA", "seeB":
				var id: String = _ids[0 if op == "seeA" else 1]
				seen[id] = true
			"takeA", "takeB":
				taken[_ids[0 if op == "takeA" else 1]] = true
			"poll":
				for id: String in _ids:
					if taken.has(id):
						Owner.clue_done(st, id, where)
					elif seen.has(id):
						Owner.clue_moved(st, id, _exact[id])
			"load":
				var back: Dictionary = Owner.clean(JSON.parse_string(JSON.stringify(st)))
				if back != st:
					return "load changed the state at step %d" % step
				st = back
		if mine != Vector3.ZERO and (st.owner != "player" or Owner.point(st) != mine):
			return "the player's flag changed on '%s' at step %d" % [op, step]
		var c := Owner.clue_id(st)
		if c != "":
			if Owner.point(st) != _pad[c] and Owner.point(st) != _exact[c]:
				return "clue %s points at another thing's place" % c
			if not read.has(c):
				return "an unread clue holds the flag"
		if op == "poll":
			if c != "" and taken.has(c):
				return "a collected clue still holds the flag"
			# nothing read and still wanted is forgotten while the flag is free
			if st.owner == "":
				for id: String in read:
					if not taken.has(id) and id in st.waiting:
						return "the flag is free and %s still waits" % id
	return ""


func test_owner_record_holds_every_rule_in_both_layouts() -> void:
	if _ids.size() < 2:
		pass_test("fewer than two Verdance CDs")
		return
	for apart: bool in [true, false]:
		_layout(apart)
		var broke: Array = []
		_all(5, func(trace: Array) -> void:
			var r: String = _owned(trace)
			if r != "" and broke.size() < 3:
				broke.append([trace.map(func(i: int) -> String: return OPS[i]), r]))
		assert_eq(broke, [], "apart %s" % str(apart))


func test_owner_record_bounds_and_bad_saves() -> void:
	var st := Owner.fresh()
	Owner.player_set(st, Vector3(1, 2, 3))
	for i: int in 30:
		Owner.clue_read(st, "c%d" % i, Vector3(i + 1, 0, 0))
	assert_eq(st.waiting.size(), Owner.MAX_WAITING)
	assert_eq(Owner.point(st), Vector3(1, 2, 3))
	Owner.player_clear(st, func(id: String) -> Vector3: return Vector3(9, 9, 9) if id == "c2" else Vector3.ZERO)
	assert_eq(st.owner, "clue:c2", "the first waiting clue that still has a place")
	for raw: Variant in [null, 3, "x", {"owner": "clue:", "at": [1, 2, 3]}, {"owner": "player", "at": [1, "a", 3]},
			{"owner": "wren", "at": [1, 2, 3]}, {"owner": "player", "at": [NAN, 0, 0]}, {"owner": "player", "at": [0, 0, 0], "waiting": [1, "", "a", "a"]}]:
		var c := Owner.clean(raw)
		assert_eq(c.owner, "", str(raw))
		assert_eq(Owner.point(c), Vector3.ZERO)
		assert_lte(c.waiting.size(), 1)
