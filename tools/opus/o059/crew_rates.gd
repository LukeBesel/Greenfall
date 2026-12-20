extends RefCounted
## O059 probe. A real SphereCrew on a seeded all-dirty grid, stepped by hand at a
## fixed frame delta (1/15, 1/30, 1/60, 1/120 s) for the same game seconds and
## the same seed. The crew's _process is SphereCrew.tick(delta) and every near
## robot's _process is SphereBot.step(delta) (parents run first in the tree,
## so tick before the bots), exactly the per-frame calls of the live game.
## No world, no buildings: the swarm only separates robots.
##
## near = a focus node at the hub (every robot within PROMOTE_M is a real
## SphereBot); far = no focus (every robot is a record moved by SphereCrewSim
## every far_every seconds).

const GRID_LEVEL := 5
const HUB := 100
const RINGS := 6

var grid: SphereGrid
var crew: SphereCrew
var host: Node3D
var focus: Node3D
var cash := 0.0
var bales_cashed := 0
var cleaned := 0
var first_clean := {}  # cell -> t
var t := 0.0
var arrivals := 0  # go -> work transitions seen (job arrivals)
var _prev_mode := {}
## Per tick: the arrival distance a near robot had when the crew stopped it.
var stop_d: Array[float] = []


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


func build(parent: Node, g: SphereGrid, run_seed: int, team: Array, haulers: int, near: bool) -> SphereCrew:
	seed(run_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	grid = g
	host = Node3D.new()
	parent.add_child(host)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	for c: int in grid.cell_count():
		cells.junk[c] = rng.randf_range(0.3, 1.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	var surf := SphereSurface.new(grid.radius_m)
	var sw: SphereSwarm = SphereSwarm.new(surf) if near else null
	crew.setup(grid, cells, null, surf, sw)
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	if near:
		focus = Node3D.new()
		host.add_child(focus)
		focus.global_position = grid.centers[HUB] * grid.radius_m
		crew.focus = focus
	crew.bale_cashed.connect(_on_cash)
	crew.cell_cleaned.connect(_on_clean)
	for i: int in team.size():
		var at: int = grid.cells_around(HUB, 1)[i % 7]
		crew.spawn(str(team[i][0]), int(team[i][1]), at, HUB, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", 0, HUB, HUB)
	return crew


func _on_cash(v: float) -> void:
	cash += v
	bales_cashed += 1


func _on_clean(c: int) -> void:
	cleaned += 1
	if not first_clean.has(c):
		first_clean[c] = t


## One frame: SphereCrew._process then each near SphereBot._process.
func frame(dt: float) -> void:
	t += dt
	if crew.swarm != null:
		crew.swarm._frame = -2  # the probe has no process frames: rebuild the buckets every frame
	crew.tick(dt)
	for u: Dictionary in crew.units:
		var b: SphereBot = u["bot"]
		if b != null and is_instance_valid(b):
			b.step(dt)
	for u: Dictionary in crew.units:
		var m := str(u["mode"])
		var was := str(_prev_mode.get(u["name"], ""))
		if was == "go" and m == "work":
			arrivals += 1
		_prev_mode[u["name"]] = m


func run(seconds: float, dt: float) -> Dictionary:
	var n := int(round(seconds / dt))
	for i: int in n:
		frame(dt)
	var logs := {}
	var stall := 0.0
	var unstuck := 0.0
	var idle := 0.0
	var junk := 0.0
	var hauled := 0.0
	for u: Dictionary in crew.units:
		stall += float(u["log"]["stall_s"])
		unstuck += float(u["log"]["unstuck"])
		idle += float(u["log"]["idle_s"])
		junk += float(u["log"]["junk"])
		hauled += float(u["log"]["hauled"])
	var dirty_left := 0
	for c: int in grid.cells_around(HUB, RINGS):
		if crew.cells.is_dirty(c):
			dirty_left += 1
	var ground_v := 0.0
	for b: Dictionary in crew.bales:
		ground_v += float(b["value"])
	var carry_v := 0.0
	var hopper := 0.0
	for u: Dictionary in crew.units:
		for v: float in u["carry"]:
			carry_v += v
		hopper += float(u["hopper"])
	return {"t": t, "cleaned": cleaned, "ground_v": ground_v, "carry_v": carry_v, "hopper": hopper,
		"value": cash / Hub.trade_mult() + ground_v + carry_v, "cash": cash, "bales_cashed": bales_cashed, "arrivals": arrivals,
		"stall_s": stall, "unstuck": unstuck, "idle_s": idle, "junk": junk, "hauled": hauled,
		"dirty_left": dirty_left, "bales_on_ground": crew.bales.size(), "near": crew.near_count()}


func close() -> void:
	if host:
		host.free()
	host = null
