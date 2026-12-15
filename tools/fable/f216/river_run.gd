extends RefCounted
## F216-F218: boats and drivers working the real Wend for a while. The
## river is kept dirty. With `handoff` set, every load a boat presses is
## put on the prototype's bank instead of the crew's (the crew code already
## places a boat's load on a bank without the boat travelling there).

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Handoff := preload("res://systems/fable/f216/handoff.gd")

var fx: Fixture
var crew: SphereCrew
var handoff: Handoff
var t := 0.0
var pressed := 0
var moved := 0
var hauler_m := 0.0
var _seen_id := 0
var _dir := {}
var _counts := {}
var road_sum := 0.0  # road metres to the scale of every load as it landed


func start(p_fx: Fixture, p_crew: SphereCrew, boats: int, drivers: int, driver_tier: int = 0, use_handoff: bool = false) -> void:
	fx = p_fx
	crew = p_crew
	for c: int in fx.waters(crew):
		fx.globe.cells.set_junk(c, 1.0)
	for i: int in boats:
		crew.spawn("skimmer", 0, fx.home, fx.home)
	for i: int in drivers:
		crew.spawn("haulbug", driver_tier, fx.home, fx.home)
	if use_handoff:
		handoff = Handoff.new().attach(crew, fx.home)
	_measure_field = Handoff.new().attach(crew, fx.home).build()


var _measure_field: Handoff


func run(seconds: float, step: float = 0.25) -> void:
	var waters := fx.waters(crew)
	var until := t + seconds
	while t < until:
		for u: Dictionary in crew.units:
			if str(u["role"]) == "skim":
				_counts[int(u["slot"])] = [float(u["log"]["bales"]), crew.unit_cell(u)]
		crew.tick(step)
		t += step
		_after_tick()
		if int(t / step) % 40 == 0:
			for c: int in waters:
				if not crew.water_dirty(c):
					fx.globe.cells.set_junk(c, 1.0)


func _after_tick() -> void:
	var sources: Array[int] = []
	for u: Dictionary in crew.units:
		var slot := int(u["slot"])
		if str(u["role"]) == "skim" and _counts.has(slot):
			for i: int in int(float(u["log"]["bales"]) - float(_counts[slot][0])):
				sources.append(int(_counts[slot][1]))
		if str(u["role"]) == "haul":
			var d: Vector3 = crew.unit_dir(u)
			if _dir.has(slot):
				hauler_m += (_dir[slot] as Vector3).angle_to(d) * crew.surface.radius
			_dir[slot] = d
	var fresh: Array[Dictionary] = []
	for b: Dictionary in crew.bales:
		if int(b["id"]) > _seen_id:
			fresh.append(b)
	for b: Dictionary in fresh:
		_seen_id = maxi(_seen_id, int(b["id"]))
	for i: int in fresh.size():
		pressed += 1
		var b: Dictionary = fresh[i]
		if handoff and i < sources.size() and str(b["claimed"]) == "" and fx.globe.cells.state[sources[i]] == 5:
			var k := handoff.point(sources[i])
			if k >= 0 and k != int(b["cell"]):
				var at := handoff.slot(sources[i])
				b["dir"] = at
				b["cell"] = crew.grid.cell_at(at)
				moved += 1
		road_sum += float(_measure_field.road.get(int(b["cell"]), 0.0))


func waiting() -> int:
	return crew.bales.size()


func delivered() -> float:
	var n := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul":
			n += float(u["log"].get("hauled", 0.0))
	return n


func line() -> String:
	var del := delivered()
	return "pressed %d, delivered %.0f, waiting %d, paid %.0f cubes, drivers drove %.0f m (%.0f m a load), mean road to the scale of a landed load %.0f m, loads re-pointed %d" % [
		pressed, del, waiting(), crew.cashed, hauler_m, hauler_m / maxf(del, 1.0), road_sum / maxf(float(pressed), 1.0), moved]
