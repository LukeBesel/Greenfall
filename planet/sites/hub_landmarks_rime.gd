extends RefCounted
## One readable piece of equipment per Rime landmark. All dimensions are
## local metres. Append after the native props, before the builders flush.
## Only the existing material batches change. There are no extra scene
## nodes, lights, colliders, gameplay anchors or draws from the site RNG.


class Mount:
	var fixed: KitMesh.Builder
	var frozen: KitMesh.Builder
	var awake: KitMesh.Builder
	var future: KitMesh.Builder
	var origin: Vector3
	var axes: Basis

	func box(b: KitMesh.Builder, finish: String, p: Vector3, size: Vector3, tilt := Vector3.ZERO) -> void:
		TideProps.box(b, origin, axes, p, size, TideProps.m(null, finish), tilt)

	func pipe(b: KitMesh.Builder, finish: String, a: Vector3, c: Vector3, radius: float, sides: int = 8) -> void:
		TideProps.pipe(b, origin, axes, a, c, radius, TideProps.m(null, finish), sides)


static func dress(site: RimeHubSite, fixed: KitMesh.Builder, frozen: KitMesh.Builder,
		awake: KitMesh.Builder, future: KitMesh.Builder) -> void:
	var info: Dictionary = site.landmark_info()
	if not info.has("top"):
		return
	var m := Mount.new()
	m.fixed = fixed
	m.frozen = frozen
	m.awake = awake
	m.future = future
	var p: Vector3 = info["top"]
	p.y = site.ground_y(p.x, p.z)
	m.origin = p
	m.axes = Basis(Vector3.UP, atan2(-p.x, -p.z))
	match site.site_id:
		"hub_camp":
			_camp(m)


## Camp Mast. Two directional arrays fold at their clevises in a whiteout.
static func _camp(m: Mount) -> void:
	m.pipe(m.fixed, "navy", Vector3(0, 11.68, 0), Vector3(0, 12.4, 0), 0.56, 10)
	m.box(m.fixed, "ledger", Vector3(0, 12.05, 0), Vector3(4.75, 0.3, 0.31))
	m.pipe(m.fixed, "steel", Vector3(0, 11.71, 0), Vector3(-1.74, 12.04, 0), 0.09)
	m.pipe(m.fixed, "dark", Vector3(-2.2, 12.05, -0.265), Vector3(-2.2, 12.05, 0.265), 0.33, 10)
	m.pipe(m.fixed, "orange", Vector3(-2.2, 12.05, 0.235), Vector3(-2.2, 12.05, 0.325), 0.2)
	m.pipe(m.awake, "navy", Vector3(-2.2, 12.05, 0), Vector3(-3.05, 14.16, 0), 0.104)
	m.pipe(m.awake, "cream", Vector3(-1.53, 12.91, 0), Vector3(-3.48, 12.13, 0), 0.082)
	m.pipe(m.awake, "cream", Vector3(-1.9, 13.49, 0), Vector3(-3.524, 12.85, 0), 0.082)
	m.pipe(m.awake, "cream", Vector3(-2.27, 14.07, 0), Vector3(-3.568, 13.57, 0), 0.082)
	m.pipe(m.awake, "lamp_warm", Vector3(-3.05, 14.11, 0), Vector3(-3.05, 14.37, 0), 0.12, 10)
	m.box(m.future, "lamp_cool", Vector3(-1.23, 12.05, 0.163), Vector3(1.23, 0.065, 0.035))
	m.pipe(m.frozen, "steel", Vector3(-2.2, 12.05, 0), Vector3(-2.06, 9.86, 0), 0.1)
	m.box(m.frozen, "snow", Vector3(-2.09, 10.66, 0), Vector3(0.38, 1.46, 0.53), Vector3(0, 0, 5))
	m.pipe(m.fixed, "steel", Vector3(0, 11.71, 0), Vector3(1.74, 12.04, 0), 0.09)
	m.pipe(m.fixed, "dark", Vector3(2.2, 12.05, -0.265), Vector3(2.2, 12.05, 0.265), 0.33, 10)
	m.pipe(m.fixed, "orange", Vector3(2.2, 12.05, 0.235), Vector3(2.2, 12.05, 0.325), 0.2)
	m.pipe(m.awake, "navy", Vector3(2.2, 12.05, 0), Vector3(3.05, 14.16, 0), 0.104)
	m.pipe(m.awake, "cream", Vector3(1.53, 12.91, 0), Vector3(3.48, 12.13, 0), 0.082)
	m.pipe(m.awake, "cream", Vector3(1.9, 13.49, 0), Vector3(3.524, 12.85, 0), 0.082)
	m.pipe(m.awake, "cream", Vector3(2.27, 14.07, 0), Vector3(3.568, 13.57, 0), 0.082)
	m.pipe(m.awake, "lamp_warm", Vector3(3.05, 14.11, 0), Vector3(3.05, 14.37, 0), 0.12, 10)
	m.box(m.future, "lamp_cool", Vector3(1.23, 12.05, 0.163), Vector3(1.23, 0.065, 0.035))
	m.pipe(m.frozen, "steel", Vector3(2.2, 12.05, 0), Vector3(2.06, 9.86, 0), 0.1)
	m.box(m.frozen, "snow", Vector3(2.09, 10.66, 0), Vector3(0.38, 1.46, 0.53), Vector3(0, 0, -5))
