extends RefCounted
## F207. Mixed robots crossing in front of Lumi on scripted paths, read by the game's own
## Navigator.scan and groups() every 0.1 s, and by the F207 candidate on the same contacts.
## Real SphereCrew on a bare globe (robots are placed, the crew is not ticked).

const Stable := preload("res://systems/fable/f207/stable_clusters.gd")
const HERE_CELL := 100

var host: Node
var grid: SphereGrid
var crew: SphereCrew
var nav: Waypoint.Badge.Navigator
var here: Vector3
var up: Vector3
var north: Vector3
var east: Vector3
var paths: Array = []   # per robot {u, theta0, omega, r0, r_amp, r_rate}


func _init(p_host: Node) -> void:
	host = p_host
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	var terrain := SphereTerrain.new(grid, 7)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.set_process(false)
	crew.set_physics_process(false)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HERE_CELL
	crew.depot_cell = HERE_CELL
	here = surface.ground(grid.centers[HERE_CELL])
	up = here.normalized()
	north = -SphereGrid.frame(here).z
	north = north.slide(up).normalized()
	east = north.cross(up).normalized()
	nav = Waypoint.Badge.Navigator.new()
	host.add_child(nav)
	nav.size = Vector2(620, 106)


func free_nodes() -> void:
	for n: Node in [nav, crew]:
		if is_instance_valid(n):
			n.free()


## Convoys: `count` robots of `type` side by side `gap_deg` apart, turning round Lumi at `omega`
## degrees a second, `r0` m away, breathing in and out by `r_amp` m (past 55 m they leave the tape).
func convoy(type: String, role: String, count: int, theta0: float, gap_deg: float, omega: float, r0: float, r_amp: float, r_rate: float, jitter: float, rng: RandomNumberGenerator) -> void:
	for i: int in count:
		var u: Dictionary = crew.spawn(type, 0, HERE_CELL, HERE_CELL, "", role)
		paths.append({"u": u, "theta0": theta0 + i * gap_deg, "omega": omega + rng.randf_range(-jitter, jitter),
			"r0": r0 + rng.randf_range(-3.0, 3.0), "r_amp": r_amp, "r_rate": r_rate, "phase": rng.randf_range(0.0, TAU)})


## A seeded scene: two to four convoys of different jobs crossing in opposite directions, spaced
## near the 5 degree joining distance.
func scene(p_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var kinds := [["scoopie", "clean"], ["haulbug", "haul"], ["scoopie", "clean"], ["haulbug", "haul"]]
	for k: int in rng.randi_range(2, 4):
		var dir := 1.0 if k % 2 == 0 else -1.0
		convoy(kinds[k][0], kinds[k][1], rng.randi_range(2, 6), rng.randf_range(-180.0, 180.0), rng.randf_range(3.0, 6.5),
			dir * rng.randf_range(4.0, 20.0), rng.randf_range(15.0, 45.0), rng.randf_range(0.0, 25.0) if rng.randf() < 0.5 else 0.0,
			rng.randf_range(0.2, 0.8), 0.6, rng)


func place(t: float) -> void:
	for p: Dictionary in paths:
		var theta := deg_to_rad(float(p.theta0) + float(p.omega) * t)
		var r := (float(p.r0) + float(p.r_amp) * sin(float(p.r_rate) * t + float(p.phase))) / grid.radius_m
		var d := (up * cos(r) + (north * cos(theta) + east * sin(theta)) * sin(r)).normalized()
		var u: Dictionary = p.u
		if u["bot"] != null:
			(u["bot"] as SphereBot).dir = d
		(u["rec"] as Dictionary)["dir"] = d


## The camera looking along compass bearing `deg` from Lumi.
func camera(deg: float) -> Basis:
	var a := deg_to_rad(deg)
	var forward := (north * cos(a) + east * sin(a)).normalized()
	return Basis(forward.cross(up).normalized(), up, -forward)


## One scan by the game. Returns the contacts it kept as [{id, role, angle, distance}] in the
## game's order (id = the robot's name), read back from nav.contacts against the crew list.
func scan(cam_deg: float) -> Array:
	var cam := camera(cam_deg)
	nav.heading = -Waypoint.Badge.Navigator.angle(Waypoint.home_direction(here, north, cam))
	nav.refresh = 0.0
	nav.scan(crew, here, cam, 0.1)
	var out: Array = []
	var k := 0
	var limit := Waypoint.Badge.Navigator.RANGE_M / maxf(here.length(), 1.0)
	for u: Dictionary in crew.robots():
		var d := crew.unit_dir(u)
		if up.distance_squared_to(d) > limit * limit:
			continue
		if Waypoint.home_direction(here, d, cam).is_zero_approx():
			continue
		out.append({"id": str(u["name"]), "role": str(nav.roles[k]), "angle": wrapf(nav.contacts[k].x - nav.heading, -180.0, 180.0),
			"distance": nav.contacts[k].y})
		k += 1
	return out


## The game's grouping with the members written down: the same walk as Navigator.groups()
## (compare with it through same_as_game). contacts in list order.
static func game_groups(contacts: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c: Dictionary in contacts:
		var a := float(c.angle)
		if absf(a) > 75.0:
			continue
		var found := false
		for group: Dictionary in result:
			if group.role == c.role and absf(float(group.angle) - a) <= 5.0:
				group.n += 1
				group.angle += (a - group.angle) / group.n
				group.distance = minf(group.distance, float(c.distance))
				(group.members as Array).append(c.id)
				found = true
				break
		if not found:
			result.append({"role": c.role, "angle": a, "distance": float(c.distance), "n": 1, "members": [c.id]})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return result


func same_as_game(mine: Array[Dictionary]) -> bool:
	var real: Array[Dictionary] = nav.groups()
	if real.size() != mine.size():
		return false
	for i: int in real.size():
		if real[i].role != mine[i].role or real[i].n != mine[i].n or absf(float(real[i].angle) - float(mine[i].angle)) > 0.001:
			return false
	return true


## Robot -> sorted list of its group-mates.
static func mates(groups: Array[Dictionary]) -> Dictionary:
	var out := {}
	for g: Dictionary in groups:
		var m: Array = (g.members as Array).duplicate()
		m.sort()
		for id: Variant in m:
			out[id] = m
	return out


## The partition as a comparable value.
static func partition(groups: Array[Dictionary]) -> Array:
	var out: Array = []
	for g: Dictionary in groups:
		var m: Array = (g.members as Array).duplicate()
		m.sort()
		out.append(m)
	out.sort()
	return out
