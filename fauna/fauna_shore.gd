class_name FaunaShore
extends RefCounted
## Where the globe's water really begins. A water cell's edge is not its waterline: the ground runs
## down as a bank that wanders over the cell borders (SphereChunkJob._wetness), and in a corner
## between two lake cells the water stands on dry land's cell. Animals that went by the cells alone
## stood over the water in one place and drank from the sand two metres short of it in another.

const DRY_M: float = 0.16  # how far down the bank a land animal goes: the water stands SphereWater.BELOW_LAND under the land
const AFLOAT: float = 0.76  # and from which there is water to swim in
const DEEP_M: float = 0.2  # no lower than this under the land: that is where the water stands

static var _job: SphereChunkJob  # the ground's own sums, so the two never differ


## 0 dry land .. 1 open water. (On the flat game a cell is one or the other.)
static func wet(fa: Fauna, p: Vector3) -> float:
	var f: SphereField = fa.world.field as SphereField
	if f == null:
		return 1.0 if fa.world.field.is_water(fa._hex_at(p)) else 0.0
	if _job == null or _job.grid != f.grid or _job.terrain != f.terrain:
		var g: Variant = fa.world.get("orbit").get("globe") if fa.world.get("orbit") != null else null
		_job = SphereChunkJob.new()
		_job.grid = f.grid
		_job.terrain = f.terrain
		_job.warp = (g as OrbitPlanet).streamer._warp if g is OrbitPlanet and (g as OrbitPlanet).streamer != null else []
		var c0: int = mini(12, f.grid.cell_count() - 1)  # as SphereChunkJob.run
		_job._cell_ang = f.grid.centers[c0].angle_to(f.grid.tri_center[f.grid.cell_tri[c0 * SphereGrid.MAX_N]])
	_job.state = f.cells.state
	var h: int = fa._hex_at(p)
	return _job._wetness(fa.to_global(p).normalized(), h) if h >= 0 else 0.0


## How far the ground there lies under the land (0 or less). The bank is drawn in triangles metres
## wide, so near Lumi, where the ground can be hit, it is measured; further off it is reckoned.
static func low(fa: Fauna, p: Vector3, w: float = -1.0) -> float:
	var at: float = w if w >= 0.0 else wet(fa, p)
	if at < 0.35:
		return 0.0
	if not fa._globe:
		return -0.6
	var gy: float = fa._land_y(p)  # (_ground_y already follows the bank)
	var w3: World3D = fa.get_world_3d() if fa.is_inside_tree() else null
	if w3 != null and w3.direct_space_state != null:
		var ray := PhysicsRayQueryParameters3D.create(fa._w(Vector3(p.x, gy + 0.3, p.z)), fa._w(Vector3(p.x, gy - 1.2, p.z)), 1)
		var hit: Dictionary = w3.direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			return minf(fa._l(hit["position"]).y - gy, 0.0)
	return -0.6 * smoothstep(0.55, 0.85, at)


## Where an animal's feet go at the water's edge: on the bank, and no lower than the water.
static func bank(fa: Fauna, p: Vector3, w: float) -> float:
	return maxf(low(fa, p, w), -DEEP_M)


## The beach part of a water cell: dry, though the cell says water.
static func beach(fa: Fauna, p: Vector3) -> bool:
	return fa._globe and fa.world.field.is_water(fa._hex_at(p)) and low(fa, p) > -DRY_M


## Water standing over a land cell.
static func flooded(fa: Fauna, p: Vector3) -> bool:
	if not fa._globe or fa.world.field.is_water(fa._hex_at(p)):
		return false
	var w: float = wet(fa, p)
	return w > 0.35 and low(fa, p, w) < -DRY_M


## From a dry place toward way: the last dry point before the water, or Vector3.INF.
static func edge(fa: Fauna, from: Vector3, way: Vector3, reach: float) -> Vector3:
	var d: float = 0.0
	var last := Vector3.INF
	while d <= reach:
		var p: Vector3 = from + way * d
		var w: float = wet(fa, p)
		if low(fa, p, w) < -DRY_M:
			if last == Vector3.INF:
				return last
			for k: int in 3:  # to a hand's breadth
				var m: Vector3 = (last + p) * 0.5
				if low(fa, m) < -DRY_M:
					p = m
				else:
					last = m
			return last
		last = p
		d += 0.5 if w > 0.0 else 1.0
	return Vector3.INF


## The way to the water from its edge.
static func toward(fa: Fauna, p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var most: float = wet(fa, p) + 0.03
	for k: int in 12:
		var way := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
		var w: float = wet(fa, p + way * 1.2)
		if w > most:
			most = w
			best = way
	return best
