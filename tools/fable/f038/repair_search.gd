extends RefCounted
## [F038] Counterexample search: the Wend bridge is repaired while the crew holds routes, claims,
## cached searches and a painted order. Does the east bank's work become selectable at once,
## with no restart?
##
## One seeded scenario is played twice on the real SphereCrew over the real Bellford ground:
##   live      the repair flag is set at second T and the same crew plays on;
##   restart   at second T the crew is saved, thrown away and rebuilt from the save (Continue),
##             with the flag set: every cache starts empty.
## Faults of the live run:
##   blind    a free robot of the right kind sat idle more than BLIND_S after the repair while
##            east work nobody held was waiting
##   broken   a route held at the repair ended in "no path", or its robot stalled
##   hidden   an east hex is in the crew's skip list after the repair
##   unpaid   east work was left at the end
##   ledger   the scale's total differs from the restart's
## The two end times are reported, not judged: a restart drops every held job, so its robots
## start east sooner and come back for the dropped west job last (docs/fable/F038.md, seed 26).

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")

const STEP_S := 0.5
const LIMIT_S := 4000.0
const BLIND_S := 4.0

var fx: Fixture
var parent: Node
var kind: GDScript
var trace := false


func _init(p_fx: Fixture, p_parent: Node, p_kind: GDScript = null) -> void:
	fx = p_fx
	parent = p_parent
	kind = p_kind


func plan(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var grid := fx.globe.grid
	var west := fx.bank_cells(false)
	var east := fx.bank_cells(true)
	var near: Array[int] = []
	for c: int in west:
		if grid.distance_m(c, fx.home) < 230.0 and c != fx.home:
			near.append(c)
	var east_near: Array[int] = []
	for c: int in east:
		if grid.distance_m(c, fx.home) < 420.0:
			east_near.append(c)
	var out := {"seed": seed_value, "cleaners": [], "drivers": [], "west_junk": [], "west_bales": [],
		"east_junk": [], "east_bales": [], "east_paint": [], "paint": rng.randf() < 0.5, "paint_n": rng.randi_range(0, 2),
		"west_done": rng.randf() < 0.5, "repair_at": rng.randf_range(4.0, 160.0)}
	for i: int in rng.randi_range(1, 3):
		out.cleaners.append(near[rng.randi() % near.size()])
	for i: int in rng.randi_range(1, 2):
		out.drivers.append(near[rng.randi() % near.size()])
	# Zero west work is a case too: the whole crew is resting on empty searches at the repair.
	for i: int in rng.randi_range(0, 4):
		out.west_junk.append(near[rng.randi() % near.size()])
	for i: int in rng.randi_range(0, 4):
		out.west_bales.append([near[rng.randi() % near.size()], 4.0 + float(rng.randi() % 9)])
	for i: int in rng.randi_range(2, 5):
		out.east_junk.append(east_near[rng.randi() % east_near.size()])
	for i: int in rng.randi_range(1, 5):
		out.east_bales.append([east_near[rng.randi() % east_near.size()], 20.0 + float(rng.randi() % 9), rng.randf() < 0.4])
	out.east_paint.append(out.east_junk[0])
	return out


func play(p: Dictionary, restart: bool) -> Dictionary:
	var grid := fx.globe.grid
	var cells := fx.globe.cells
	cells.junk.fill(0.0)
	cells.state = fx.globe.planet.state.duplicate()
	fx.town.shares = {"west": 0.25 if p.west_done else 0.0, "east": 0.0}
	GameState.flags.erase(Bellford.FLAG_FIXED)
	seed(int(p.seed))
	var crew := fx.crew(parent, kind)
	for c: int in (p.west_junk as Array) + (p.east_junk as Array):
		cells.state[c] = 0
		cells.junk[c] = 0.15
	var id := 0
	for b: Array in (p.west_bales as Array) + (p.east_bales as Array):
		id += 1
		crew.bales.append({"id": id, "cell": b[0], "dir": grid.centers[b[0]], "value": b[1], "units": 1.0, "claimed": ""})
		if b.size() > 2 and b[2]:
			crew.bales[-1]["raw"] = b[1]
	crew._bale_seq = id
	for c: int in p.cleaners:
		crew.spawn("scoopie", 0, c, fx.home)
	for c: int in p.drivers:
		crew.spawn("haulbug", 0, c, fx.home)
	if p.paint:
		# An order painted across the broken bridge waits there.
		for c: int in p.east_paint:
			crew.set_zone_cell("clean", c, true)
		crew.set_zone_count("clean", int(p.paint_n), fx.home)
	var faults: Array[String] = []
	var t := 0.0
	var repaired := false
	var held := {}  # robot -> the mode it held at the repair
	var idle_for := {}
	var first_claim := -1.0
	var done_at := -1.0
	var modes := {}
	while t < LIMIT_S:
		crew.run_far(STEP_S, STEP_S)
		t += STEP_S
		if not repaired:
			if t < float(p.repair_at):
				continue
			repaired = true
			for u: Dictionary in crew.units:
				modes[str(u["mode"])] = int(modes.get(str(u["mode"]), 0)) + 1
				if u["mode"] != "idle":
					held[str(u["name"])] = str(u["mode"])
			if restart:
				var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
				crew.free()
				GameState.flags[Bellford.FLAG_FIXED] = true
				crew = fx.crew(parent, kind)
				crew.from_dict(saved)
				held.clear()
			else:
				GameState.flags[Bellford.FLAG_FIXED] = true
			continue
		var open := _east_open(crew)
		if trace and int(t * 2.0) % 80 == 0:
			var line := "[trace %s] +%.0f s bales %d east junk %d:" % ["restart" if restart else "live", t - float(p.repair_at), crew.bales.size(), open.junk]
			for u: Dictionary in crew.units:
				line += " %s %s/%s job %d hop %.2f carry %d |" % [u["type"], u["mode"], u["idle"], int(u["job"]), float(u["hopper"]), (u["carry"] as Array).size()]
			print(line)
		for u: Dictionary in crew.units:
			var who := str(u["name"])
			var job := int(u["job"])
			var bi := crew._bale_index(int(u["bale"]))
			if first_claim < 0.0 and ((job >= 0 and crew.crossing.east.has(job)) or (bi >= 0 and crew.crossing.east.has(int(crew.bales[bi]["cell"])))):
				first_claim = t - float(p.repair_at)
			if held.has(who):
				if u["mode"] == "idle":
					if str(u["idle"]) == "no path" or float(u["log"]["unstuck"]) > 0.0:
						_note(faults, "broken %s held %s, now %s" % [who, held[who], u["idle"]])
					held.erase(who)
			var wants: bool = (u["role"] == "haul" and open.bales > 0 and (u["carry"] as Array).is_empty()) or (u["role"] == "clean" and open.junk > 0)
			if u["mode"] == "idle" and wants:
				idle_for[who] = float(idle_for.get(who, 0.0)) + STEP_S
				if float(idle_for[who]) > BLIND_S:
					_note(faults, "blind %s (%s) at %.1f s after the repair" % [who, u["idle"], t - float(p.repair_at)])
			else:
				idle_for.erase(who)
		for c: int in crew._skip:
			if crew.crossing.east.has(c) and float(crew._skip[c]) >= crew._t:
				_note(faults, "hidden east hex %d at %.1f s after the repair" % [c, t - float(p.repair_at)])
		if _all_done(crew):
			done_at = t - float(p.repair_at)
			break
	if done_at < 0.0:
		_note(faults, "unpaid: %d east bales and %d east hexes left" % [_east_open(crew).bales, _east_open(crew).junk])
	var out := {"done_at": done_at, "first_claim": first_claim, "paid": crew.cashed / Hub.trade_mult(), "faults": faults, "modes": modes}
	crew.free()
	GameState.flags.erase(Bellford.FLAG_FIXED)
	return out


func compare(seed_value: int) -> Dictionary:
	var p := plan(seed_value)
	var restart := play(p, true)
	var live := play(p, false)
	var faults: Array[String] = (live.faults as Array[String]).duplicate()
	if float(restart.done_at) > 0.0 and float(live.done_at) > 0.0 and absf(float(live.paid) - float(restart.paid)) > 0.001:
		_note(faults, "ledger: paid %.3f, restart %.3f" % [live.paid, restart.paid])
	return {"seed": seed_value, "plan": p, "live": live, "restart": restart, "faults": faults}


func _note(faults: Array[String], line: String) -> void:
	var kind_of := line.get_slice(" ", 0)
	for f: String in faults:
		if f.begins_with(kind_of):
			return
	faults.append(line)


func _east_open(crew: SphereCrew) -> Dictionary:
	var n := 0
	for b: Dictionary in crew.bales:
		if str(b["claimed"]) == "" and crew.crossing.east.has(int(b["cell"])) and crew.can_pick_up_bale(fx.home, int(b["cell"])):
			n += 1
	var junk := 0
	for c: int in fx.town.east_cells:
		if fx.globe.cells.is_dirty(c) and not crew.is_claimed(c):
			junk += 1
	return {"bales": n, "junk": junk}


func _all_done(crew: SphereCrew) -> bool:
	for c: int in fx.town.east_cells:
		if fx.globe.cells.is_dirty(c):
			return false
	for c: int in fx.town.west_cells:
		if fx.globe.cells.is_dirty(c):
			return false
	if not crew.bales.is_empty():
		return false
	for u: Dictionary in crew.units:
		if not (u["carry"] as Array).is_empty() or float(u["hopper"]) > 0.0 or u["mode"] != "idle":
			return false
	return true
