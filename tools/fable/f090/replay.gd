extends RefCounted
## [F090 / F087] A seed replay of buried-part discoveries over a trip away and back.
## A session is one SphereField (one load of the planet). The player walks a route, which makes
## hexes in the order they come near; digs some parts; crews clean hexes whether they are made
## or not; the game saves; a later session makes its hexes in another order. Everything is read
## back through the stable-key ledger (systems/fable/f082/part_ledger.gd).
## Test and report tool only. Nothing here is wired into the game.

const Ledger := preload("res://systems/fable/f082/part_ledger.gd")
const WATER_STATE := 5


## Opens a session: a new field for world_seed, with a save and the cells' junk applied.
static func open(grid: SphereGrid, world_seed: int, saved: Dictionary = {}, junk: Variant = null) -> Dictionary:
	var cells := SphereCells.new(grid.cell_count())
	if junk is PackedFloat32Array:
		cells.junk = (junk as PackedFloat32Array).duplicate()
	var f := SphereField.new(grid, SphereTerrain.new(grid), cells, world_seed)
	var ok := true
	if not saved.is_empty():
		ok = f.apply_dict(saved)
	return {"field": f, "made": PackedInt32Array(), "seen": {}, "ok": ok, "paid": 0.0}


## The player (or anything the streamer tracks) comes near `cell`: its ring is made.
static func visit(s: Dictionary, cell: int, rings: int = 2) -> void:
	var f: SphereField = s["field"]
	var made: PackedInt32Array = s["made"]
	for c: int in f.grid.cells_around(cell, rings):
		if not s["seen"].has(c):
			s["seen"][c] = true
			made.append(c)
			f.materialize(c)
	s["made"] = made


## A walk of `steps` land hexes from `start`, each one a neighbour of the last.
static func route(f: SphereField, start: int, steps: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var out := PackedInt32Array([start])
	var at := start
	var last := -1
	for _i: int in steps:
		var opts := PackedInt32Array()
		for n: int in f.grid.neighbors(at):
			if f.cells.state[n] != WATER_STATE and n != last:
				opts.append(n)
		if opts.is_empty():
			break
		last = at
		at = opts[rng.randi() % opts.size()]
		out.append(at)
	return out


## Lumi digs each unclaimed part of the made cells among `cells` with probability `p`.
static func dig(s: Dictionary, cells: PackedInt32Array, p: float, rng: RandomNumberGenerator) -> int:
	var f: SphereField = s["field"]
	var n := 0
	for c: int in cells:
		for i: int in f.parts_in(c):
			if f.part_found[i] == 0 and rng.randf() < p:
				s["paid"] = float(s["paid"]) + Ledger.claim(f, f._part_key[i])
				n += 1
	return n


## A crew cleans each land cell among `cells` with probability `p`, made or not
## (SphereCrew.work_cell writes the junk only).
static func sweep(s: Dictionary, cells: PackedInt32Array, p: float, rng: RandomNumberGenerator) -> int:
	var f: SphereField = s["field"]
	var n := 0
	for c: int in cells:
		if f.cells.state[c] != WATER_STATE and rng.randf() < p:
			f.cells.set_junk(c, 0.0)
			n += 1
	return n


## What the game writes for the field (scenes/slice_orbit.gd "field"), through JSON as on disk.
static func save(s: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify((s["field"] as SphereField).to_dict()))


static func ledger(s: Dictionary, cells: Variant = null) -> Dictionary:
	return Ledger.ledger(s["field"], cells if cells is PackedInt32Array else s["made"])


## spawned = claimed + unclaimed over a ledger, with their worth.
static func account(book: Dictionary) -> Dictionary:
	var claimed := 0
	var copies := 0
	for key: int in book:
		claimed += 1 if book[key]["claimed"] else 0
		copies = maxi(copies, int(book[key]["copies"]))
	return {"spawned": book.size(), "claimed": claimed, "unclaimed": book.size() - claimed,
		"claimed_worth": Ledger.total(book, true), "unclaimed_worth": Ledger.total(book, false), "most_copies": copies}


## The part the rare-part signal would choose for a player standing at `pos`
## (the choice in systems/events.gd _start_signal: unfound, 8 m or more away, nearest to 25 m).
static func signal_pick(f: SphereField, pos: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i: int in f.part_pos.size():
		if f.part_found[i] == 1:
			continue
		var dd := f.part_distance(i, pos)
		if dd >= 8.0 and absf(dd - 25.0) < best_d:
			best_d = absf(dd - 25.0)
			best = i
	return best


## What a saved signal resumes as when the save holds the part's array index, as events.gd does
## today: "same" part, "other" (a different, unfound part: the marker and the reward disagree),
## or "dropped" (the index is out of range or names a found part: the event does not resume).
static func resume_by_index(f: SphereField, saved_index: int, key: int) -> String:
	if saved_index < 0 or saved_index >= f.part_pos.size() or f.part_found[saved_index] == 1:
		return "dropped"
	return "same" if f._part_key[saved_index] == key else "other"


## The same resume when the save holds the stable key instead (the proposed fix): the key
## names its hex, so the hex can be made first if this session has not reached it yet.
static func resume_by_key(f: SphereField, key: int) -> String:
	f.materialize(key >> 2)
	var i := Ledger.index_of(f, key)
	if i < 0 or f.part_found[i] == 1:
		return "dropped"
	return "same"


## One whole trip. `arrive` is "continue" (the next session starts where the player stood) or
## "return" (it starts on the home pad, as after a flight back).
static func trip(grid: SphereGrid, world_seed: int, home: int, route_seed: int, arrive: String, sweep_p: float = 0.5, near_rings: int = 2) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, route_seed, 90])
	var out := {}
	# Session 1: walk out from home, dig half of what is passed, crews sweep the start region.
	var a := open(grid, world_seed)
	var fa: SphereField = a["field"]
	var walk := route(fa, home, 30, rng)
	for c: int in walk:
		visit(a, c)
		dig(a, grid.cells_around(c, 1), 0.5, rng)
	out["swept"] = sweep(a, grid.cells_around(home, 7), sweep_p, rng)
	var stand: int = walk[walk.size() - 1]
	var stand_pos: Vector3 = fa.terrain.ground(grid.centers[stand])
	var sig := signal_pick(fa, stand_pos)
	var sig_key: int = fa._part_key[sig] if sig >= 0 else -1
	var book_a := ledger(a)
	var saved := save(a)
	var junk: PackedFloat32Array = fa.cells.junk.duplicate()
	out["first"] = account(book_a)
	out["paid_first"] = float(a["paid"])
	# Session 2: the planet is built again from the save, in another order.
	var b := open(grid, world_seed, saved, junk)
	var fb: SphereField = b["field"]
	out["save_ok"] = b["ok"]
	out["kept_unmade"] = save(b) == saved  # nothing made yet: the claims must all still be in the save
	visit(b, stand if arrive == "continue" else home, near_rings)
	if sig >= 0:
		out["signal_by_index"] = resume_by_index(fb, sig, sig_key)
		out["signal_by_key"] = resume_by_key(fb, sig_key)
		visit(b, sig_key >> 2, 0)
	var back := walk.duplicate()
	back.reverse()
	for c: int in back:
		visit(b, c)
	for c: int in route(fb, home, 20, rng):
		visit(b, c)
	var book_b_old := ledger(b, a["made"])
	out["difference"] = Ledger.differences(book_a, book_b_old)
	var moved := 0
	for key: int in book_a:
		if book_b_old.has(key) and int(book_b_old[key]["index"]) != int(book_a[key]["index"]):
			moved += 1
	out["indexes_moved"] = moved
	out["sweep_paid"] = 0.0
	dig(b, b["made"], 0.3, rng)
	sweep(b, b["made"], sweep_p, rng)
	var book_b := ledger(b)
	out["second"] = account(book_b)
	out["paid_total"] = float(a["paid"]) + float(b["paid"])
	# Session 3: a third build, lowest cell first, compared with session 2's ledger and with a
	# world regenerated from the seed alone (no save).
	var saved2 := save(b)
	var c3 := open(grid, world_seed, saved2, fb.cells.junk)
	var order: PackedInt32Array = (b["made"] as PackedInt32Array).duplicate()
	order.sort()
	for c: int in order:
		visit(c3, c, 0)
	out["difference_third"] = Ledger.differences(book_b, ledger(c3))
	var fresh := open(grid, world_seed)
	for c: int in order:
		visit(fresh, c, 0)
	var book_f := ledger(fresh)
	var regen := ""
	for key: int in book_b:
		if not book_f.has(key) or float(book_f[key]["value"]) != float(book_b[key]["value"]) or (book_f[key]["pos"] as Vector3).distance_to(book_b[key]["pos"]) > 0.01:
			regen = "part %d is not what the seed makes" % key
	if book_f.size() != book_b.size():
		regen = "the seed makes %d parts, the ledger has %d" % [book_f.size(), book_b.size()]
	out["difference_seed"] = regen
	return out
