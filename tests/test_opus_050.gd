extends GutTest
## O050: a town's fleet for an hour loaded (Lumi there: bodies), unloaded on the same planet (Lumi
## at another yard: far records) and unloaded on another planet (save -> OrbitCrews.catch_up ->
## restore). Compares which cells were cleaned, where the work went, the painted work order, cargo,
## pay, travel and assignments with an independent ledger (tools/opus/o050/fleet_ledger.gd).
## Real SphereCrew / SphereBot / OrbitCrews / SphereWork code; the grid is Verdance-sized
## (163,842 cells, 16-ring crew region) with seeded junk on the region only.

const Ledger := preload("res://tools/opus/o050/fleet_ledger.gd")
const HOUR := 3600.0
const FLEET := [["scoopie", 0], ["scoopie", 0], ["scoopie", 0], ["haulbug", 0]]

var _g: SphereGrid
var _t: SphereTerrain
var _cur: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(7)
	_g.radius_m = SphereGrid.radius_for(7, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_cur = GameState.currencies
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}


func after_each() -> void:
	GameState.currencies = _cur


func _line(tag: String, s: Dictionary) -> String:
	return "%-5s taken=%6.0f cells=%3d ring=%5.2f order_left=%2d/%d hop=%5.1f lying=%6.1f forks=%5.1f sold=%6.1f paid_units=%6.1f travel=%5.0f m work=%5.0f s on_order=%4.0f s" % [
		tag, s.taken, s.cells, s.mean_ring, s.order_left, s.order_n, s.hopper, s.lying, s.forks, s.sold, s.paid_units, s.travel_m, s.work_s, s.order_work_s]


## One town, one painted order, one hour. `mode`: live / far / away. Returns the ledger summary
## plus the cleaned cell list.
func _hour(mode: String, seed_n: int, ring: int, n: int) -> Dictionary:
	var L = Ledger.new(self, _g, _t, seed_n, FLEET, ring, n)
	if n > 0:
		L.paint_order()
	# A minute of play with the order under way, Lumi elsewhere on the planet.
	L.play(60.0, false, 0.25)
	var paid_units := 0.0
	if mode == "live":
		L.play(HOUR, true, 0.2)
	elif mode == "far":
		L.play(HOUR, false, 0.25)
	else:
		var res: Dictionary = L.away_trip(HOUR)
		paid_units = float(res.units)
	var s: Dictionary = L.summary()
	s["paid_units"] = paid_units + float(s.sold)
	s["list"] = L.cleaned_cells()
	s["order"] = L.order_cells
	s["assign"] = L.assignments()
	gut.p(_line(mode, s) + "  seed=%d order=%d@ring%d" % [seed_n, n, ring])
	L.close()
	return s


## The report's main table: a 30-cell order on ring 12, nothing painted, a single pin on ring 14.
func test_hour_live_far_away(p: Array = use_parameters([[50, 12, 30], [51, 12, 30], [52, 0, 0], [53, 14, 1]])) -> void:
	var seed_n: int = p[0]
	var out: Dictionary = {}
	for mode: String in ["live", "far", "away"]:
		out[mode] = _hour(mode, seed_n, p[1], p[2])
	gut.p("   overlap live/far %.2f live/away %.2f far/away %.2f" % [Ledger.overlap(out.live.list, out.far.list),
		Ledger.overlap(out.live.list, out.away.list), Ledger.overlap(out.far.list, out.away.list)])
	# Unloading on the planet keeps the work (F071's 1-2 % drift, now over an hour).
	assert_almost_eq(float(out.far.taken) / float(out.live.taken), 1.0, 0.05, "far records take what bodies take")
	if int(p[2]) > 0:
		assert_eq(int(out.live.order_left), 0, "loaded: the painted order is finished within the hour")
		assert_eq(int(out.far.order_left), 0, "unloaded on the planet: the order is finished within the hour")
	# Away pay is exactly the units taken from the ground: nothing paid twice, nothing lost
	# (hoppers and forks saved at departure are restored and sold later, once).
	var away_ground: float = float(out.away.taken) - float(out.away.hopper) - float(out.away.forks) - float(out.away.lying)
	assert_almost_eq(float(out.away.paid_units), away_ground, 1.0, "away pay = ground units taken")


## Counterexample (minimized): one painted cell 14 rings out, an hour on another planet. Loaded or
## far, the crew does the pin first (within the first minutes); away, OrbitCrews.catch_up works the
## region nearest the hub and the pin is still dirty on landing. With the O050 diff the pin is worked
## first, and the crew reports the finished order once after landing.
func test_pinned_cell_is_worked_while_away() -> void:
	var L = Ledger.new(self, _g, _t, 53, [["scoopie", 0], ["haulbug", 0]], 14, 1)
	L.paint_order()
	var pin: int = L.order_cells[0]
	L.play(10.0, false, 0.25)
	assert_true(L.crew.cells.is_dirty(pin), "the pin is still dirty when Lumi leaves")
	var res: Dictionary = L.away_trip(HOUR)
	gut.p("pin %d ring %.1f, away units %.1f cells %d, pin junk left %.3f" % [pin, _g.distance_m(L.HOME, pin) / 17.3, float(res.units), int(res.cells), L.crew.cells.junk[pin]])
	assert_false(L.crew.cells.is_dirty(pin), "an hour away: the crew's pinned cell was worked first")
	watch_signals(L.crew)
	L.play(60.0, false, 0.25)
	assert_signal_emit_count(L.crew, "area_finished", 1, "the finished order is reported once after landing")
	L.close()
