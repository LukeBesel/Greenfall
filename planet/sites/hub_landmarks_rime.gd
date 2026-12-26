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

	func box(b: KitMesh.Builder, finish: String, p: Vector3, size: Vector3, tilt: Vector3 = Vector3.ZERO) -> void:
		TideProps.box(b, origin, axes, p, size, TideProps.m(null, finish), tilt)

	func pipe(b: KitMesh.Builder, finish: String, a: Vector3, c: Vector3, radius: float, sides: int = 8) -> void:
		TideProps.pipe(b, origin, axes, a, c, radius, TideProps.m(null, finish), sides)

	# Open on both ends. The inside has its own normals so the mouth
	# stays legible looking into the wind, without a two-sided material.
	func sleeve(b: KitMesh.Builder, finish: String, a: Vector3, c: Vector3, r0: float, r1: float) -> void:
		var h: float = a.distance_to(c)
		var xf := KitMesh.look_y(origin + axes * a, axes * (c - a))
		var key: String = TideProps.m(null, finish)
		var outer := PackedVector3Array([Vector3(r0, 0, 0), Vector3(r1, h, 0)])
		var inner := PackedVector3Array([Vector3(r1 - 0.022, h, 0), Vector3(r0 - 0.022, 0, 0)])
		b.add(key, KitMesh.lathe(outer, 12), xf)
		b.add(key, KitMesh.lathe(inner, 12), xf)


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
		"hub_springs":
			_springs(m)
		"hub_derrick":
			m.axes = Basis(Vector3.UP, RimeBases.Y(site, 0.4)) * Basis(Vector3.FORWARD, deg_to_rad(2.5))
			_derrick(m)
		"hub_lake":
			m.axes = Basis.IDENTITY
			_lake(m)
		"hub_melt":
			_melt(m)
		"hub_borehole":
			var winder: Vector3 = RimeBases.L(site, -17.0, -6.0) - p
			m.axes = Basis(Vector3.UP, atan2(winder.x, winder.z))
			_borehole(m)
		"hub_glasshouse":
			_glasshouse(m)
		"hub_depot":
			# The wake point belongs to the pennant pole beside the ramp.
			var deck: Vector3 = p + Basis(Vector3.UP, RimeBases.Y(site, 0.0)) * Vector3(2.9, 0, 2.6)
			deck.y = site.ground_y(deck.x, deck.z) + 1.58
			m.origin = deck
			m.axes = Basis(Vector3.UP, RimeBases.Y(site, PI))
			_depot(m)
		"hub_relay":
			_relay(m)
		"hub_coldstore":
			_coldstore(m)
		"hub_mess":
			_mess(m)
		"hub_halt":
			# The road sign is 2.9 metres behind the cab on the plinth.
			var plinth := p + Vector3(0, 0, 2.9)
			plinth.y = site.ground_y(plinth.x, plinth.z) + 2.56
			m.origin = plinth
			m.axes = Basis(Vector3.UP, PI * 0.5)
			_halt(m)
		"hub_shaft":
			m.axes = Basis.IDENTITY
			_shaft(m)
		"hub_ferry":
			m.axes = Basis.IDENTITY
			_ferry(m)
		"hub_weather":
			m.axes = Basis.IDENTITY
			_weather(m)
		"hub_bend":
			m.axes = Basis.IDENTITY
			_bend(m)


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


## Spring Tank. The insulated overflow and steam trap sit outside the drum.
static func _springs(m: Mount) -> void:
	m.pipe(m.fixed, "red", Vector3(-2.63, 7.74, 0), Vector3(-2.63, 12.83, 0), 0.31, 10)
	m.pipe(m.fixed, "steel", Vector3(-2.63, 8.28, 0), Vector3(-2.63, 8.44, 0), 0.39, 10)
	m.pipe(m.fixed, "steel", Vector3(-2.63, 10.68, 0), Vector3(-2.63, 10.84, 0), 0.39, 10)
	m.pipe(m.fixed, "steel", Vector3(-2.63, 12.58, 0), Vector3(-2.63, 12.74, 0), 0.39, 10)
	m.box(m.fixed, "navy", Vector3(-2.21, 10.21, 0), Vector3(1.22, 0.25, 0.53))
	m.box(m.fixed, "navy", Vector3(-2.21, 8.62, 0), Vector3(1.22, 0.28, 0.64))
	m.pipe(m.fixed, "cream", Vector3(-2.64, 12.55, 0), Vector3(-2.14, 13.28, 0), 0.31)
	m.pipe(m.fixed, "cream", Vector3(-2.24, 13.15, 0), Vector3(-1.48, 13.15, 0), 0.31)
	m.pipe(m.fixed, "steel", Vector3(-1.55, 13.22, 0), Vector3(-1.55, 11.77, 0), 0.26)
	m.pipe(m.fixed, "navy", Vector3(2.49, 6.18, 0), Vector3(2.49, 7.59, 0), 0.28, 10)
	m.pipe(m.fixed, "navy", Vector3(2.49, 6.3, 0), Vector3(1.84, 5.65, 0), 0.29)
	m.pipe(m.fixed, "steel", Vector3(1.9, 5.73, 0), Vector3(0, 5.73, 0), 0.26)
	m.box(m.fixed, "steel", Vector3(-2.59, 7.67, 0), Vector3(0.91, 0.23, 0.85))
	m.pipe(m.fixed, "orange", Vector3(-2.72, 7.59, 0), Vector3(-1.26, 6.43, 0), 0.11)
	m.box(m.fixed, "steel", Vector3(2.59, 7.67, 0), Vector3(0.91, 0.23, 0.85))
	m.pipe(m.fixed, "orange", Vector3(2.72, 7.59, 0), Vector3(1.26, 6.43, 0), 0.11)
	m.pipe(m.fixed, "navy", Vector3(-2.63, 9.36, 0.11), Vector3(-2.63, 9.36, 0.47), 0.49, 14)
	m.pipe(m.fixed, "cream", Vector3(-2.63, 9.36, 0.45), Vector3(-2.63, 9.36, 0.53), 0.405, 14)
	m.box(m.frozen, "dark", Vector3(-2.64, 9.32, 0.55), Vector3(0.27, 0.055, 0.042), Vector3(0, 0, 21))
	m.box(m.frozen, "snow", Vector3(-2.27, 13.43, 0), Vector3(1.28, 0.21, 0.75), Vector3(0, 0, 6))
	m.box(m.awake, "red", Vector3(-2.55, 9.46, 0.55), Vector3(0.34, 0.064, 0.04), Vector3(0, 0, 43))
	m.pipe(m.awake, "lamp_warm", Vector3(-2.63, 11.24, 0), Vector3(-2.63, 11.72, 0), 0.33, 10)
	m.box(m.future, "cream", Vector3(-2.62, 10.43, 0.22), Vector3(0.74, 0.66, 0.34))
	m.box(m.future, "lamp_cool", Vector3(-2.62, 10.44, 0.4), Vector3(0.43, 0.09, 0.04))


## Drill Derrick. A setback platform and a slotted fingerboard for standing pipe.
static func _derrick(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(-1.87, 22.26, 0), Vector3(7.3, 0.34, 3.74))
	m.box(m.fixed, "dark", Vector3(-3.47, 22.43, 0), Vector3(3.85, 0.18, 3.15))
	m.pipe(m.fixed, "orange", Vector3(-1.26, 18.05, -1.26), Vector3(-5.21, 22.22, -1.56), 0.18)
	m.pipe(m.fixed, "steel", Vector3(-5.17, 22.36, -1.64), Vector3(-0.78, 27.4, -0.78), 0.068)
	m.box(m.fixed, "ledger", Vector3(-3.3, 22.32, -1.83), Vector3(4.4, 0.51, 0.2))
	m.pipe(m.fixed, "navy", Vector3(-1.15, 20.14, -1.15), Vector3(-1.74, 22.29, -1.27), 0.12)
	m.box(m.awake, "lamp_warm", Vector3(-4.75, 22.28, -1.94), Vector3(0.91, 0.17, 0.04))
	m.pipe(m.fixed, "orange", Vector3(-1.26, 18.05, 1.26), Vector3(-5.21, 22.22, 1.56), 0.18)
	m.pipe(m.fixed, "steel", Vector3(-5.17, 22.36, 1.64), Vector3(-0.78, 27.4, 0.78), 0.068)
	m.box(m.fixed, "ledger", Vector3(-3.3, 22.32, 1.83), Vector3(4.4, 0.51, 0.2))
	m.pipe(m.fixed, "navy", Vector3(-1.15, 20.14, 1.15), Vector3(-1.74, 22.29, 1.27), 0.12)
	m.box(m.awake, "lamp_warm", Vector3(-4.75, 22.28, 1.94), Vector3(0.91, 0.17, 0.04))
	m.box(m.fixed, "steel", Vector3(-5.23, 22.99, -1.39), Vector3(0.118, 1.15, 0.15))
	m.pipe(m.fixed, "steel", Vector3(-5.23, 23.5, -1.38), Vector3(-5.23, 23.5, 0.65), 0.09)
	m.box(m.fixed, "red", Vector3(-5.23, 23.5, 0.73), Vector3(0.22, 0.22, 0.23))
	m.box(m.fixed, "steel", Vector3(-4.29, 22.99, -1.39), Vector3(0.118, 1.15, 0.15))
	m.pipe(m.fixed, "steel", Vector3(-4.29, 23.5, -1.38), Vector3(-4.29, 23.5, 0.65), 0.09)
	m.box(m.fixed, "red", Vector3(-4.29, 23.5, 0.73), Vector3(0.22, 0.22, 0.23))
	m.box(m.fixed, "steel", Vector3(-3.35, 22.99, -1.39), Vector3(0.118, 1.15, 0.15))
	m.pipe(m.fixed, "steel", Vector3(-3.35, 23.5, -1.38), Vector3(-3.35, 23.5, 0.65), 0.09)
	m.box(m.fixed, "red", Vector3(-3.35, 23.5, 0.73), Vector3(0.22, 0.22, 0.23))
	m.box(m.fixed, "steel", Vector3(-2.41, 22.99, -1.39), Vector3(0.118, 1.15, 0.15))
	m.pipe(m.fixed, "steel", Vector3(-2.41, 23.5, -1.38), Vector3(-2.41, 23.5, 0.65), 0.09)
	m.box(m.fixed, "red", Vector3(-2.41, 23.5, 0.73), Vector3(0.22, 0.22, 0.23))
	m.box(m.fixed, "navy", Vector3(-3.71, 23.47, -1.34), Vector3(3.55, 0.19, 0.25))
	m.box(m.frozen, "snow", Vector3(-3.78, 22.59, 0.74), Vector3(2.65, 0.28, 1.35), Vector3(0, 0, -3))
	m.box(m.frozen, "red", Vector3(-5.37, 21.73, 1.55), Vector3(0.34, 1.44, 0.24), Vector3(0, 0, -22))
	m.pipe(m.awake, "steel", Vector3(-4.8, 22.46, -0.56), Vector3(-4.8, 27.06, -0.56), 0.21, 10)
	m.pipe(m.awake, "ledger", Vector3(-4.8, 26.84, -0.56), Vector3(-4.8, 27.17, -0.56), 0.255, 10)
	m.pipe(m.awake, "steel", Vector3(-3.83, 22.46, -0.56), Vector3(-3.83, 26.7367, -0.56), 0.21, 10)
	m.pipe(m.awake, "ledger", Vector3(-3.83, 26.5167, -0.56), Vector3(-3.83, 26.8467, -0.56), 0.255, 10)
	m.pipe(m.awake, "steel", Vector3(-2.93, 22.46, -0.56), Vector3(-2.93, 26.4367, -0.56), 0.21, 10)
	m.pipe(m.awake, "ledger", Vector3(-2.93, 26.2167, -0.56), Vector3(-2.93, 26.5467, -0.56), 0.255, 10)
	m.box(m.future, "cream", Vector3(-5.47, 23.01, 0), Vector3(0.22, 1.47, 3.31))
	m.box(m.future, "lamp_cool", Vector3(-5.59, 23.49, 0), Vector3(0.05, 0.09, 3.12))


## Lantern Tower. The guard bends around the glass like a storm lantern handle.
static func _lake(m: Mount) -> void:
	m.pipe(m.fixed, "timber2", Vector3(-1.15, 11.61, 0), Vector3(-1.72, 12.45, 0), 0.134)
	m.pipe(m.fixed, "orange", Vector3(-1.72, 12.45, 0), Vector3(-1.65, 14.65, 0), 0.13)
	m.pipe(m.fixed, "orange", Vector3(-1.65, 14.65, 0), Vector3(-1.12, 15.5, 0), 0.126)
	m.pipe(m.fixed, "navy", Vector3(-1.7, 13.72, -0.205), Vector3(-1.7, 13.72, 0.205), 0.254, 14)
	m.pipe(m.fixed, "ledger", Vector3(-1.7, 13.72, 0.173), Vector3(-1.7, 13.72, 0.257), 0.16, 14)
	m.pipe(m.fixed, "steel", Vector3(-0.83, 13.73, 0), Vector3(-1.7, 13.72, 0), 0.087)
	m.box(m.frozen, "snow", Vector3(-1.71, 13.96, 0), Vector3(0.48, 0.18, 0.39))
	m.pipe(m.awake, "lamp_warm", Vector3(-1.695, 12.69, 0.093), Vector3(-1.66, 13.31, 0.093), 0.055)
	m.pipe(m.future, "cream", Vector3(-1.64, 14.67, -0.12), Vector3(-1.1, 15.51, -0.12), 0.108)
	m.pipe(m.fixed, "timber2", Vector3(1.15, 11.61, 0), Vector3(1.72, 12.45, 0), 0.134)
	m.pipe(m.fixed, "orange", Vector3(1.72, 12.45, 0), Vector3(1.65, 14.65, 0), 0.13)
	m.pipe(m.fixed, "orange", Vector3(1.65, 14.65, 0), Vector3(1.12, 15.5, 0), 0.126)
	m.pipe(m.fixed, "navy", Vector3(1.7, 13.72, -0.205), Vector3(1.7, 13.72, 0.205), 0.254, 14)
	m.pipe(m.fixed, "ledger", Vector3(1.7, 13.72, 0.173), Vector3(1.7, 13.72, 0.257), 0.16, 14)
	m.pipe(m.fixed, "steel", Vector3(0.83, 13.73, 0), Vector3(1.7, 13.72, 0), 0.087)
	m.box(m.frozen, "snow", Vector3(1.71, 13.96, 0), Vector3(0.48, 0.18, 0.39))
	m.pipe(m.awake, "lamp_warm", Vector3(1.695, 12.69, 0.093), Vector3(1.66, 13.31, 0.093), 0.055)
	m.pipe(m.future, "cream", Vector3(1.64, 14.67, -0.12), Vector3(1.1, 15.51, -0.12), 0.108)
	m.pipe(m.fixed, "navy", Vector3(-1.18, 15.5, 0), Vector3(1.18, 15.5, 0), 0.14)
	m.pipe(m.fixed, "ledger", Vector3(-0.44, 15.51, 0), Vector3(0.44, 15.51, 0), 0.2)
	m.box(m.fixed, "navy", Vector3(0, 10.12, 0), Vector3(2.18, 0.28, 2.13))
	m.box(m.awake, "lamp_warm", Vector3(0, 10.1, 1.071), Vector3(1.48, 0.077, 0.036))
	m.box(m.frozen, "timber2", Vector3(-0.27, 10.56, 1.081), Vector3(1.95, 0.23, 0.12), Vector3(0, 0, -24))


## Melt Stack. Staggered heat exchangers recover steam below the top outlet.
static func _melt(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(-0.36, 8.92, 0.21), Vector3(-1.37, 9.9, 0.21), 0.288)
	m.pipe(m.fixed, "orange", Vector3(-1.37, 9.66, 0.21), Vector3(-1.37, 14.94, 0.21), 0.385, 10)
	m.pipe(m.fixed, "dark", Vector3(-1.37, 14.68, 0.21), Vector3(-1.37, 15.08, 0.21), 0.499, 10)
	m.pipe(m.fixed, "ledger", Vector3(-1.37, 14.75, 0.21), Vector3(-1.37, 14.866, 0.21), 0.52, 10)
	m.box(m.fixed, "steel", Vector3(-0.8494, 10.16, 0.21), Vector3(1.32, 0.21, 0.23))
	m.pipe(m.fixed, "steel", Vector3(-1.37, 10.005, 0.21), Vector3(-1.37, 10.315, 0.21), 0.43, 10)
	m.box(m.fixed, "steel", Vector3(-0.8494, 13.94, 0.21), Vector3(1.32, 0.21, 0.23))
	m.pipe(m.fixed, "steel", Vector3(-1.37, 13.785, 0.21), Vector3(-1.37, 14.095, 0.21), 0.43, 10)
	m.pipe(m.frozen, "snow", Vector3(-1.37, 15.01, 0.21), Vector3(-1.37, 15.38, 0.21), 0.49, 10)
	m.pipe(m.awake, "cream", Vector3(-1.37, 15.01, 0.21), Vector3(-1.37, 15.26, 0.21), 0.405, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(-1.37, 15.25, 0.21), Vector3(-1.37, 15.39, 0.21), 0.426, 10)
	m.pipe(m.future, "cream", Vector3(-1.37, 12.54, 0.21), Vector3(-1.37, 10.3, 0.21), 0.417)
	m.pipe(m.fixed, "steel", Vector3(0.36, 5.06, -0.21), Vector3(1.37, 6.04, -0.21), 0.288)
	m.pipe(m.fixed, "orange", Vector3(1.37, 5.8, -0.21), Vector3(1.37, 10.44, -0.21), 0.385, 10)
	m.pipe(m.fixed, "dark", Vector3(1.37, 10.18, -0.21), Vector3(1.37, 10.58, -0.21), 0.499, 10)
	m.pipe(m.fixed, "ledger", Vector3(1.37, 10.25, -0.21), Vector3(1.37, 10.366, -0.21), 0.52, 10)
	m.box(m.fixed, "steel", Vector3(0.8494, 6.3, -0.21), Vector3(1.32, 0.21, 0.23))
	m.pipe(m.fixed, "steel", Vector3(1.37, 6.145, -0.21), Vector3(1.37, 6.455, -0.21), 0.43, 10)
	m.box(m.fixed, "steel", Vector3(0.8494, 9.44, -0.21), Vector3(1.32, 0.21, 0.23))
	m.pipe(m.fixed, "steel", Vector3(1.37, 9.285, -0.21), Vector3(1.37, 9.595, -0.21), 0.43, 10)
	m.pipe(m.frozen, "snow", Vector3(1.37, 10.51, -0.21), Vector3(1.37, 10.88, -0.21), 0.49, 10)
	m.pipe(m.awake, "cream", Vector3(1.37, 10.51, -0.21), Vector3(1.37, 10.76, -0.21), 0.405, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(1.37, 10.75, -0.21), Vector3(1.37, 10.89, -0.21), 0.426, 10)
	m.pipe(m.future, "cream", Vector3(1.37, 8.04, -0.21), Vector3(1.37, 6.44, -0.21), 0.417)
	m.pipe(m.fixed, "cream", Vector3(0, 7.9, 0), Vector3(0, 8.47, 0), 0.78, 10)
	m.box(m.fixed, "navy", Vector3(0, 8.18, 0.741), Vector3(0.89, 0.48, 0.168))
	m.box(m.awake, "lamp_cool", Vector3(0, 8.18, 0.83), Vector3(0.55, 0.096, 0.04))


## Headframe. Raised inspection cage on a boom beyond the live sheaves.
static func _borehole(m: Mount) -> void:
	m.box(m.fixed, "dark", Vector3(3.75, 17.22, 0.19), Vector3(4.17, 0.41, 1.63))
	m.box(m.fixed, "ledger", Vector3(3.91, 17.43, 0.19), Vector3(4.06, 0.31, 1.7))
	m.pipe(m.fixed, "steel", Vector3(1.96, 15.24, -0.33), Vector3(5.72, 17.27, -0.52), 0.19)
	m.pipe(m.fixed, "ledger", Vector3(3.27, 15.93, -0.312), Vector3(3.18, 17.21, -0.52), 0.125)
	m.box(m.fixed, "red", Vector3(5.63, 17.53, -0.52), Vector3(0.58, 0.52, 0.29))
	m.pipe(m.fixed, "dark", Vector3(5.53, 17.06, -0.52), Vector3(5.53, 13.67, -0.52), 0.048, 6)
	m.pipe(m.fixed, "steel", Vector3(4.54, 17.06, -0.52), Vector3(4.54, 13.67, -0.52), 0.048, 6)
	m.box(m.fixed, "navy", Vector3(5.05, 14.65, -0.52), Vector3(1.63, 0.72, 0.125))
	m.box(m.awake, "lamp_warm", Vector3(5.05, 14.67, -0.584), Vector3(0.95, 0.124, 0.054))
	m.box(m.fixed, "dark", Vector3(5.03, 15.71, -0.52), Vector3(1.65, 0.19, 0.19))
	m.pipe(m.fixed, "steel", Vector3(1.96, 15.24, 0.33), Vector3(5.72, 17.27, 0.88), 0.19)
	m.pipe(m.fixed, "ledger", Vector3(3.27, 15.93, 0.528), Vector3(3.18, 17.21, 0.88), 0.125)
	m.box(m.fixed, "red", Vector3(5.63, 17.53, 0.88), Vector3(0.58, 0.52, 0.29))
	m.pipe(m.fixed, "dark", Vector3(5.53, 17.06, 0.88), Vector3(5.53, 13.67, 0.88), 0.048, 6)
	m.pipe(m.fixed, "steel", Vector3(4.54, 17.06, 0.88), Vector3(4.54, 13.67, 0.88), 0.048, 6)
	m.box(m.fixed, "navy", Vector3(5.05, 14.65, 0.88), Vector3(1.63, 0.72, 0.125))
	m.box(m.awake, "lamp_warm", Vector3(5.05, 14.67, 0.944), Vector3(0.95, 0.124, 0.054))
	m.box(m.fixed, "dark", Vector3(5.03, 15.71, 0.88), Vector3(1.65, 0.19, 0.19))
	m.box(m.fixed, "steel", Vector3(5.04, 13.76, 0.19), Vector3(1.73, 0.26, 1.72))
	m.box(m.fixed, "orange", Vector3(5.04, 14.23, 0.18), Vector3(1.49, 0.78, 1.45))
	m.box(m.fixed, "hazard", Vector3(5.04, 13.94, 0.918), Vector3(1.38, 0.21, 0.038))
	m.box(m.frozen, "snow", Vector3(5.08, 14.58, 0.18), Vector3(1.41, 0.33, 1.34), Vector3(0, 0, 5))
	m.box(m.awake, "cream", Vector3(5.04, 15.91, 0.19), Vector3(1.83, 0.25, 1.76))
	m.box(m.future, "lamp_cool", Vector3(3.86, 17.46, 1.058), Vector3(3.15, 0.096, 0.048))


## Ridge Tank. Twin heat collectors thaw the greenhouse feed. The hatch stays open between them.
static func _glasshouse(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(-1.95, 8.12, -1.02), Vector3(-2.02, 10.13, 0.23), 0.102, 6)
	m.pipe(m.fixed, "steel", Vector3(-1.95, 8.12, 1.02), Vector3(-2.02, 10.13, 0.23), 0.102, 6)
	m.pipe(m.fixed, "dark", Vector3(-1.98, 8.32, -0.89), Vector3(-4.22, 10.13, 0.17), 0.08, 6)
	m.box(m.fixed, "steel", Vector3(-2.89, 10.17, 0.22), Vector3(3.59, 2, 0.17), Vector3(-24, 0, 0))
	m.box(m.fixed, "solar", Vector3(-2.89, 10.21, 0.31), Vector3(3.4, 1.8, 0.08), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(-3.74, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(-2.89, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(-2.04, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "steel", Vector3(-2.89, 10.23, 0.36), Vector3(3.42, 0.042, 0.05), Vector3(-24, 0, 0))
	m.pipe(m.fixed, "#98502e", Vector3(-1.04, 9.29, 0.73), Vector3(-4.73, 9.29, 0.73), 0.105)
	m.pipe(m.fixed, "#98502e", Vector3(-1.63, 8.13, 0.73), Vector3(-1.63, 9.32, 0.73), 0.098)
	m.box(m.frozen, "snow", Vector3(-2.89, 11.105, -0.175), Vector3(2.8, 0.14, 0.29), Vector3(-24, 0, 0))
	m.box(m.awake, "ledger", Vector3(-4.56, 9.29, 0.73), Vector3(0.18, 0.23, 0.24))
	m.box(m.future, "cream", Vector3(-4.71, 10.17, 0.22), Vector3(0.13, 2.02, 0.2), Vector3(-24, 0, 0))
	m.pipe(m.fixed, "steel", Vector3(1.95, 8.12, -1.02), Vector3(2.02, 10.13, 0.23), 0.102, 6)
	m.pipe(m.fixed, "steel", Vector3(1.95, 8.12, 1.02), Vector3(2.02, 10.13, 0.23), 0.102, 6)
	m.pipe(m.fixed, "dark", Vector3(1.98, 8.32, -0.89), Vector3(4.22, 10.13, 0.17), 0.08, 6)
	m.box(m.fixed, "steel", Vector3(2.89, 10.17, 0.22), Vector3(3.59, 2, 0.17), Vector3(-24, 0, 0))
	m.box(m.fixed, "solar", Vector3(2.89, 10.21, 0.31), Vector3(3.4, 1.8, 0.08), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(2.04, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(2.89, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "sky", Vector3(3.74, 10.23, 0.359), Vector3(0.043, 1.82, 0.038), Vector3(-24, 0, 0))
	m.box(m.fixed, "steel", Vector3(2.89, 10.23, 0.36), Vector3(3.42, 0.042, 0.05), Vector3(-24, 0, 0))
	m.pipe(m.fixed, "#98502e", Vector3(1.04, 9.29, 0.73), Vector3(4.73, 9.29, 0.73), 0.105)
	m.pipe(m.fixed, "#98502e", Vector3(1.63, 8.13, 0.73), Vector3(1.63, 9.32, 0.73), 0.098)
	m.box(m.frozen, "snow", Vector3(2.89, 11.105, -0.175), Vector3(2.8, 0.14, 0.29), Vector3(-24, 0, 0))
	m.box(m.awake, "ledger", Vector3(4.56, 9.29, 0.73), Vector3(0.18, 0.23, 0.24))
	m.box(m.future, "cream", Vector3(4.71, 10.17, 0.22), Vector3(0.13, 2.02, 0.2), Vector3(-24, 0, 0))


## Last Snowcat. Rear tiller with a toothed comb. The forward plough and service ramp stay clear.
static func _depot(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(-1.86, 0.59, -2.77), Vector3(1.86, 0.59, -2.77), 0.31, 12)
	m.box(m.fixed, "ledger", Vector3(0, 0.95, -2.76), Vector3(3.86, 0.17, 0.76))
	m.box(m.fixed, "orange", Vector3(0, 0.72, -3.15), Vector3(3.82, 0.49, 0.12), Vector3(11, 0, 0))
	m.box(m.frozen, "snow", Vector3(0.32, 1.065, -2.79), Vector3(2.72, 0.1, 0.6))
	m.box(m.future, "cream", Vector3(0, 0.96, -3.165), Vector3(3.65, 0.12, 0.14))
	m.box(m.fixed, "dark", Vector3(0, 0.56, -3.23), Vector3(3.69, 0.16, 0.17))
	m.pipe(m.fixed, "dark", Vector3(-0.47, 0.91, -1.92), Vector3(-1.4, 0.76, -2.74), 0.13, 6)
	m.pipe(m.fixed, "steel", Vector3(-0.49, 1.4, -1.9), Vector3(-0.65, 1.03, -2.75), 0.055, 6)
	m.box(m.fixed, "red", Vector3(-0.65, 1.055, -2.74), Vector3(0.19, 0.2, 0.23))
	m.box(m.fixed, "ledger", Vector3(-1.87, 0.65, -2.75), Vector3(0.13, 0.7, 0.65))
	m.pipe(m.fixed, "steel", Vector3(-1.91, 0.59, -2.77), Vector3(-1.98, 0.59, -2.77), 0.19)
	m.pipe(m.fixed, "orange", Vector3(-1.84, 0.97, -2.67), Vector3(-1.84, 1.88, -2.67), 0.042, 6)
	m.pipe(m.fixed, "red", Vector3(-1.84, 1.86, -2.67), Vector3(-1.84, 2.22, -2.67), 0.06, 6)
	m.pipe(m.awake, "lamp_warm", Vector3(-1.84, 1.95, -2.67), Vector3(-1.84, 2.06, -2.67), 0.071, 6)
	m.box(m.fixed, "steel", Vector3(-0.24, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(-0.7, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(-1.16, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(-1.62, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.pipe(m.fixed, "dark", Vector3(0.47, 0.91, -1.92), Vector3(1.4, 0.76, -2.74), 0.13, 6)
	m.pipe(m.fixed, "steel", Vector3(0.49, 1.4, -1.9), Vector3(0.65, 1.03, -2.75), 0.055, 6)
	m.box(m.fixed, "red", Vector3(0.65, 1.055, -2.74), Vector3(0.19, 0.2, 0.23))
	m.box(m.fixed, "ledger", Vector3(1.87, 0.65, -2.75), Vector3(0.13, 0.7, 0.65))
	m.pipe(m.fixed, "steel", Vector3(1.91, 0.59, -2.77), Vector3(1.98, 0.59, -2.77), 0.19)
	m.pipe(m.fixed, "orange", Vector3(1.84, 0.97, -2.67), Vector3(1.84, 1.88, -2.67), 0.042, 6)
	m.pipe(m.fixed, "red", Vector3(1.84, 1.86, -2.67), Vector3(1.84, 2.22, -2.67), 0.06, 6)
	m.pipe(m.awake, "lamp_warm", Vector3(1.84, 1.95, -2.67), Vector3(1.84, 2.06, -2.67), 0.071, 6)
	m.box(m.fixed, "steel", Vector3(0.24, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(0.7, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(1.16, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))
	m.box(m.fixed, "steel", Vector3(1.62, 0.42, -3.3), Vector3(0.14, 0.34, 0.15), Vector3(24, 0, 0))


## Relay Mast. A long-haul Yagi on a forked saddle, clear of the relay drums and the guy cables.
static func _relay(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(0, 22.17, 0), Vector3(0, 22.75, 0), 0.53, 10)
	m.pipe(m.fixed, "dark", Vector3(-2, 22.45, 0), Vector3(5.16, 22.45, 0), 0.14)
	m.pipe(m.fixed, "steel", Vector3(0.01, 21.62, 0), Vector3(3.69, 22.44, 0), 0.07, 6)
	m.pipe(m.fixed, "steel", Vector3(0, 21.52, 0), Vector3(0, 21.81, 0), 0.48, 10)
	m.box(m.fixed, "red", Vector3(-1.44, 22.45, 0), Vector3(1.04, 0.71, 0.67))
	m.box(m.fixed, "dark", Vector3(-1.7, 22.44, 0.35), Vector3(0.34, 0.5, 0.06))
	m.pipe(m.fixed, "ledger", Vector3(0.83, 20.83, 0), Vector3(0.83, 24.07, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(0.83, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "cream", Vector3(1.65, 20.984, 0), Vector3(1.65, 23.916, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(1.65, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "cream", Vector3(2.47, 21.138, 0), Vector3(2.47, 23.762, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(2.47, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "cream", Vector3(3.29, 21.292, 0), Vector3(3.29, 23.608, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(3.29, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "cream", Vector3(4.11, 21.446, 0), Vector3(4.11, 23.454, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(4.11, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "cream", Vector3(4.93, 21.6, 0), Vector3(4.93, 23.3, 0), 0.073, 6)
	m.box(m.fixed, "steel", Vector3(4.93, 22.45, 0), Vector3(0.23, 0.41, 0.34))
	m.pipe(m.fixed, "red", Vector3(-1.99, 20.94, 0), Vector3(-1.99, 23.96, 0), 0.1)
	m.box(m.fixed, "orange", Vector3(-2, 21, 0), Vector3(0.35, 0.2, 1.96))
	m.pipe(m.fixed, "cream", Vector3(-2, 21, -0.87), Vector3(-2, 23.9, -0.87), 0.07, 6)
	m.box(m.fixed, "orange", Vector3(-2, 23.9, 0), Vector3(0.35, 0.2, 1.96))
	m.pipe(m.fixed, "cream", Vector3(-2, 21, 0.87), Vector3(-2, 23.9, 0.87), 0.07, 6)
	m.box(m.frozen, "snow", Vector3(-1.54, 22.83, 0.017), Vector3(0.67, 0.18, 0.6))
	m.box(m.awake, "lamp_red", Vector3(5.16, 22.45, 0), Vector3(0.22, 0.22, 0.22))
	m.box(m.future, "cream", Vector3(-1.44, 22.45, -0.34), Vector3(1.07, 0.69, 0.12))


## Store Stack. Slatted cold-air intake. The exhaust and the ladder stay clear.
static func _coldstore(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(0, 12.14, 0), Vector3(0, 12.57, 0), 0.62, 10)
	m.pipe(m.fixed, "dark", Vector3(0, 14.78, 0), Vector3(0, 15.24, 0), 0.63, 10)
	m.pipe(m.fixed, "steel", Vector3(0, 14.2, 0), Vector3(1.65, 14.2, 0), 0.67, 12)
	m.pipe(m.fixed, "navy", Vector3(0.74, 14.2, 0), Vector3(0.92, 14.2, 0), 0.735, 12)
	m.pipe(m.fixed, "steel", Vector3(0.25, 12.38, -0.43), Vector3(2.72, 13.12, -0.65), 0.096, 6)
	m.box(m.fixed, "navy", Vector3(2.06, 14.04, -0.72), Vector3(1.79, 2.12, 0.15))
	m.pipe(m.fixed, "steel", Vector3(0.25, 12.38, 0.43), Vector3(2.72, 13.12, 0.65), 0.096, 6)
	m.box(m.fixed, "navy", Vector3(2.06, 14.04, 0.72), Vector3(1.79, 2.12, 0.15))
	m.box(m.fixed, "dark", Vector3(2.05, 14, 0), Vector3(1.68, 2.03, 1.38))
	m.box(m.fixed, "steel", Vector3(2.1, 12.98, 0), Vector3(1.98, 0.18, 1.61))
	m.box(m.fixed, "red", Vector3(2.26, 15.13, 0), Vector3(2.38, 0.22, 1.85), Vector3(0, 0, -4))
	m.box(m.frozen, "snow", Vector3(2.47, 15.29, 0.09), Vector3(1.66, 0.21, 1.48), Vector3(0, 0, -4))
	m.box(m.frozen, "snow", Vector3(3.318, 14.87, 0.62), Vector3(0.16, 0.66, 0.19))
	m.box(m.fixed, "cream", Vector3(3.03, 13.33, 0), Vector3(0.59, 0.105, 1.42), Vector3(0, 0, -23))
	m.box(m.fixed, "cream", Vector3(3.03, 13.67, 0), Vector3(0.59, 0.105, 1.42), Vector3(0, 0, -23))
	m.box(m.fixed, "cream", Vector3(3.03, 14.01, 0), Vector3(0.59, 0.105, 1.42), Vector3(0, 0, -23))
	m.box(m.fixed, "cream", Vector3(3.03, 14.35, 0), Vector3(0.59, 0.105, 1.42), Vector3(0, 0, -23))
	m.box(m.fixed, "cream", Vector3(3.03, 14.69, 0), Vector3(0.59, 0.105, 1.42), Vector3(0, 0, -23))
	m.box(m.fixed, "orange", Vector3(2.06, 14.04, 0.806), Vector3(1.17, 0.35, 0.056))
	m.box(m.awake, "lamp_cool", Vector3(2.06, 14.04, 0.83), Vector3(0.78, 0.098, 0.06))
	m.box(m.future, "cream", Vector3(2.08, 13.27, 0.81), Vector3(1.63, 0.2, 0.09))


## Hall Tank. The mess hall draws water in a copper pail under a timber davit.
static func _mess(m: Mount) -> void:
	m.box(m.fixed, "timber2", Vector3(3, 8.32, 0), Vector3(1.96, 0.25, 1.47))
	m.box(m.fixed, "timber", Vector3(2.65, 10.3, 0), Vector3(0.29, 4.2, 0.28))
	m.box(m.fixed, "timber2", Vector3(3.96, 12.25, 0), Vector3(3.42, 0.28, 0.28))
	m.pipe(m.fixed, "timber", Vector3(2.6, 10.5, 0), Vector3(4.42, 12.29, 0), 0.143, 4)
	m.box(m.fixed, "steel", Vector3(2.64, 8.67, 0), Vector3(0.36, 0.43, 0.36))
	m.pipe(m.fixed, "dark", Vector3(5.21, 12.24, -0.17), Vector3(5.21, 12.24, 0.17), 0.395, 14)
	m.pipe(m.fixed, "ledger", Vector3(5.21, 12.24, -0.1945), Vector3(5.21, 12.24, 0.1945), 0.294, 14)
	m.pipe(m.fixed, "steel", Vector3(5.21, 12.24, -0.225), Vector3(5.21, 12.24, 0.225), 0.096)
	m.pipe(m.fixed, "rope", Vector3(5.54, 9.16, 0), Vector3(5.54, 12.29, 0), 0.046, 6)
	m.pipe(m.fixed, "rope", Vector3(5.28, 12.58, 0), Vector3(3.64, 12.45, 0), 0.046, 5)
	m.pipe(m.fixed, "rope", Vector3(3.64, 12.45, 0), Vector3(2.69, 9.17, 0.21), 0.046, 5)
	m.pipe(m.fixed, "#98512f", Vector3(5.54, 7.48, 0), Vector3(5.54, 8.59, 0), 0.62, 14)
	m.pipe(m.fixed, "dark", Vector3(4.949, 8.46, 0), Vector3(5.54, 9.19, 0), 0.056, 6)
	m.pipe(m.fixed, "steel", Vector3(5.54, 7.55, 0), Vector3(5.54, 7.66, 0), 0.664, 14)
	m.pipe(m.fixed, "timber2", Vector3(2.88, 8.39, -0.48), Vector3(1.8, 8.91, -0.48), 0.089, 5)
	m.pipe(m.fixed, "dark", Vector3(6.131, 8.46, 0), Vector3(5.54, 9.19, 0), 0.056, 6)
	m.pipe(m.fixed, "steel", Vector3(5.54, 8.45, 0), Vector3(5.54, 8.56, 0), 0.664, 14)
	m.pipe(m.fixed, "timber2", Vector3(2.88, 8.39, 0.48), Vector3(1.8, 8.91, 0.48), 0.089, 5)
	m.box(m.frozen, "snow", Vector3(3.63, 12.45, 0), Vector3(1.8, 0.19, 0.35))
	m.pipe(m.frozen, "snow", Vector3(5.54, 8.59, 0), Vector3(5.54, 8.71, 0), 0.586, 12)
	m.box(m.awake, "dark", Vector3(3.24, 12.07, 0), Vector3(0.34, 0.2, 0.36))
	m.pipe(m.awake, "lamp_warm", Vector3(3.24, 11.48, 0), Vector3(3.24, 12.04, 0), 0.153, 6)
	m.box(m.future, "cream", Vector3(2.66, 11.9, 0), Vector3(0.4, 0.36, 0.36))
	m.pipe(m.fixed, "steel", Vector3(2.67, 9.17, -0.049), Vector3(2.67, 9.17, 0.341), 0.133)


## Road Snowcat. A recovery winch and reeved shear legs on the road train's cab.
static func _halt(m: Mount) -> void:
	m.box(m.fixed, "dark", Vector3(-0.89, 2.71, -0.7), Vector3(0.18, 0.22, 1.9))
	m.pipe(m.fixed, "orange", Vector3(-0.89, 2.73, -1.49), Vector3(-0.16, 4.19, -2.01), 0.082)
	m.pipe(m.fixed, "steel", Vector3(-0.89, 2.73, 0.14), Vector3(-0.16, 4.19, -2.01), 0.059, 6)
	m.box(m.fixed, "red", Vector3(-0.89, 2.82, -1.49), Vector3(0.28, 0.21, 0.3))
	m.box(m.fixed, "steel", Vector3(-0.89, 3, -0.7), Vector3(0.11, 0.63, 0.48))
	m.pipe(m.fixed, "navy", Vector3(-0.7, 3.1, -0.7), Vector3(-0.78, 3.1, -0.7), 0.402, 12)
	m.box(m.fixed, "dark", Vector3(0.89, 2.71, -0.7), Vector3(0.18, 0.22, 1.9))
	m.pipe(m.fixed, "orange", Vector3(0.89, 2.73, -1.49), Vector3(0.16, 4.19, -2.01), 0.082)
	m.pipe(m.fixed, "steel", Vector3(0.89, 2.73, 0.14), Vector3(0.16, 4.19, -2.01), 0.059, 6)
	m.box(m.fixed, "red", Vector3(0.89, 2.82, -1.49), Vector3(0.28, 0.21, 0.3))
	m.box(m.fixed, "steel", Vector3(0.89, 3, -0.7), Vector3(0.11, 0.63, 0.48))
	m.pipe(m.fixed, "navy", Vector3(0.7, 3.1, -0.7), Vector3(0.78, 3.1, -0.7), 0.402, 12)
	m.pipe(m.fixed, "steel", Vector3(-1.03, 3.1, -0.7), Vector3(1.03, 3.1, -0.7), 0.126)
	m.pipe(m.fixed, "rope", Vector3(-0.71, 3.1, -0.7), Vector3(0.71, 3.1, -0.7), 0.292, 14)
	m.pipe(m.fixed, "timber2", Vector3(-0.42, 3.1, -0.7), Vector3(-0.373, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "timber2", Vector3(-0.24, 3.1, -0.7), Vector3(-0.193, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "timber2", Vector3(-0.06, 3.1, -0.7), Vector3(-0.013, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "timber2", Vector3(0.12, 3.1, -0.7), Vector3(0.167, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "timber2", Vector3(0.3, 3.1, -0.7), Vector3(0.347, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "timber2", Vector3(0.48, 3.1, -0.7), Vector3(0.527, 3.1, -0.7), 0.301, 14)
	m.pipe(m.fixed, "rope", Vector3(0, 3.32, -0.56), Vector3(0, 4.31, -1.97), 0.036, 6)
	m.pipe(m.fixed, "dark", Vector3(-0.25, 4.19, -2.01), Vector3(0.25, 4.19, -2.01), 0.164, 10)
	m.pipe(m.fixed, "rope", Vector3(0, 3.12, -2.134), Vector3(0, 4.2, -2.134), 0.036, 6)
	m.box(m.fixed, "ledger", Vector3(0, 3.23, -2.134), Vector3(0.27, 0.37, 0.17))
	m.pipe(m.fixed, "steel", Vector3(0, 2.99, -2.194), Vector3(0, 2.99, -2.074), 0.126)
	m.box(m.frozen, "snow", Vector3(-0.31, 3.361, -0.713), Vector3(0.69, 0.123, 0.37))
	m.box(m.awake, "lamp_warm", Vector3(0, 3.24, -2.222), Vector3(0.152, 0.08, 0.021))
	m.box(m.future, "cream", Vector3(0, 2.805, -1.49), Vector3(1.63, 0.162, 0.173))


## North Headframe. A cage-position semaphore stands opposite the winding rope and the pit wheel.
static func _shaft(m: Mount) -> void:
	m.box(m.fixed, "timber2", Vector3(2.54, 11.126, -0.26), Vector3(1.68, 0.22, 1.24))
	m.box(m.fixed, "timber", Vector3(2.81, 12.84, -0.26), Vector3(0.28, 3.62, 0.29))
	m.pipe(m.fixed, "steel", Vector3(1.96, 11.14, -0.75), Vector3(2.81, 12.86, -0.26), 0.091, 6)
	m.pipe(m.fixed, "timber2", Vector3(1.59, 9.66, -0.75), Vector3(3.21, 11.12, -0.75), 0.134, 4)
	m.pipe(m.fixed, "steel", Vector3(1.96, 11.14, 0.23), Vector3(2.81, 12.86, -0.26), 0.091, 6)
	m.pipe(m.fixed, "timber2", Vector3(1.59, 9.66, 0.23), Vector3(3.21, 11.12, 0.23), 0.134, 4)
	m.box(m.fixed, "navy", Vector3(2.81, 11.43, -0.26), Vector3(0.39, 0.56, 0.38))
	m.pipe(m.fixed, "steel", Vector3(2.81, 14.39, -0.194), Vector3(2.81, 14.39, 0.126), 0.455, 14)
	m.box(m.fixed, "red", Vector3(4.145, 15.224, 0.15), Vector3(3.67, 0.57, 0.17), Vector3(0, 0, 32))
	m.box(m.fixed, "cream", Vector3(5.16, 15.859, 0.15), Vector3(0.38, 0.59, 0.193), Vector3(0, 0, 32))
	m.box(m.fixed, "white", Vector3(5.5, 16.071, 0.15), Vector3(0.095, 0.59, 0.193), Vector3(0, 0, 32))
	m.pipe(m.fixed, "dark", Vector3(2.81, 14.39, 0.175), Vector3(2.81, 14.39, 0.355), 0.34, 14)
	m.pipe(m.fixed, "ledger", Vector3(2.81, 14.39, 0.319), Vector3(2.81, 14.39, 0.415), 0.238, 14)
	m.box(m.fixed, "dark", Vector3(2.81, 13.24, -0.01), Vector3(0.66, 0.89, 0.48))
	m.pipe(m.fixed, "red", Vector3(2.81, 13.39, 0.1765), Vector3(2.81, 13.39, 0.3135), 0.2, 14)
	m.pipe(m.fixed, "steel", Vector3(2.81, 13.01, 0.18), Vector3(2.81, 13.01, 0.31), 0.16, 14)
	m.pipe(m.awake, "lamp_warm", Vector3(2.81, 13.01, 0.275), Vector3(2.81, 13.01, 0.355), 0.132, 14)
	m.box(m.frozen, "snow", Vector3(4.19, 15.651, 0.122), Vector3(2.85, 0.149, 0.24), Vector3(0, 0, 32))
	m.box(m.future, "cream", Vector3(2.81, 12.12, -0.26), Vector3(0.33, 0.85, 0.34))
	m.pipe(m.fixed, "timber2", Vector3(1.59, 9.66, -1.64), Vector3(1.59, 9.66, 1.64), 0.133, 5)


## Ferry Lantern. Twin foghorns and a diamond daymark face the ice crossing, away from the ladder.
static func _ferry(m: Mount) -> void:
	m.pipe(m.fixed, "navy", Vector3(-2.62, 7.16, -0.14), Vector3(2.62, 7.16, -0.14), 0.13)
	m.pipe(m.fixed, "steel", Vector3(0, 5.68, 0), Vector3(0, 6.05, 0), 0.73, 16)
	m.pipe(m.fixed, "steel", Vector3(-0.49, 5.86, -0.22), Vector3(-2.32, 7.18, -0.16), 0.074, 6)
	m.box(m.fixed, "navy", Vector3(-2.23, 7.37, -0.13), Vector3(0.53, 0.42, 0.56))
	m.pipe(m.fixed, "dark", Vector3(-2.4015, 7.69, -0.5278), Vector3(-2.077, 7.69, 0.4708), 0.289, 10)
	m.pipe(m.fixed, "ledger", Vector3(-2.4454, 7.69, -0.6629), Vector3(-2.3712, 7.69, -0.4346), 0.398, 14)
	m.pipe(m.fixed, "navy", Vector3(-2.4825, 7.69, -0.777), Vector3(-2.4374, 7.69, -0.6382), 0.492, 14)
	m.pipe(m.fixed, "cream", Vector3(-2.5166, 7.69, -0.8821), Vector3(-2.473, 7.69, -0.748), 0.627, 14)
	m.pipe(m.fixed, "dark", Vector3(-2.5219, 7.69, -0.8983), Vector3(-2.5098, 7.69, -0.8612), 0.515, 14)
	m.pipe(m.fixed, "steel", Vector3(-2.5296, 7.69, -0.922), Vector3(-2.5151, 7.69, -0.8773), 0.094)
	m.box(m.frozen, "snow", Vector3(-2.2733, 8.027, -0.1331), Vector3(0.43, 0.16, 0.64), Vector3(0, 18, 0))
	m.pipe(m.future, "cream", Vector3(-2.1341, 7.69, 0.2953), Vector3(-2.0849, 7.69, 0.4465), 0.317, 12)
	m.pipe(m.fixed, "steel", Vector3(0.49, 5.86, -0.22), Vector3(2.32, 7.18, -0.16), 0.074, 6)
	m.box(m.fixed, "navy", Vector3(2.23, 7.37, -0.13), Vector3(0.53, 0.42, 0.56))
	m.pipe(m.fixed, "dark", Vector3(2.4015, 7.69, -0.5278), Vector3(2.077, 7.69, 0.4708), 0.289, 10)
	m.pipe(m.fixed, "ledger", Vector3(2.4454, 7.69, -0.6629), Vector3(2.3712, 7.69, -0.4346), 0.3264, 14)
	m.pipe(m.fixed, "navy", Vector3(2.4825, 7.69, -0.777), Vector3(2.4374, 7.69, -0.6382), 0.4034, 14)
	m.pipe(m.fixed, "cream", Vector3(2.5166, 7.69, -0.8821), Vector3(2.473, 7.69, -0.748), 0.5141, 14)
	m.pipe(m.fixed, "dark", Vector3(2.5219, 7.69, -0.8983), Vector3(2.5098, 7.69, -0.8612), 0.4223, 14)
	m.pipe(m.fixed, "steel", Vector3(2.5296, 7.69, -0.922), Vector3(2.5151, 7.69, -0.8773), 0.0771)
	m.box(m.frozen, "snow", Vector3(2.2733, 8.027, -0.1331), Vector3(0.43, 0.16, 0.64), Vector3(0, -18, 0))
	m.pipe(m.future, "cream", Vector3(2.1341, 7.69, 0.2953), Vector3(2.0849, 7.69, 0.4465), 0.317, 12)
	m.box(m.fixed, "cream", Vector3(0, 5.31, -0.69), Vector3(2.04, 2.04, 0.17), Vector3(0, 0, 45))
	m.box(m.fixed, "red", Vector3(0, 5.31, -0.796), Vector3(1.78, 1.78, 0.09), Vector3(0, 0, 45))
	m.box(m.fixed, "cream", Vector3(0, 5.31, -0.852), Vector3(0.545, 1.69, 0.071))
	m.pipe(m.fixed, "navy", Vector3(0, 5.31, -0.9925), Vector3(0, 5.31, -0.8475), 0.28, 12)
	m.pipe(m.awake, "lamp_warm", Vector3(0, 5.31, -1.029), Vector3(0, 5.31, -0.961), 0.17, 12)


## Weather Mast. A five-panel windsock hangs limp in the ice, then fills when the station wakes.
static func _weather(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(0, 18.1, 0), Vector3(0, 18.56, 0), 0.37, 10)
	m.pipe(m.fixed, "dark", Vector3(0, 18.39, 0), Vector3(-1.07, 18.39, 0), 0.088)
	m.pipe(m.fixed, "steel", Vector3(-0.1431, 17.65, 0), Vector3(-0.95, 18.39, 0), 0.061, 6)
	m.pipe(m.fixed, "ledger", Vector3(-0.99, 18.39, 0), Vector3(-1.15, 18.39, 0), 0.15)
	m.pipe(m.frozen, "rope", Vector3(-1.07, 18.39, 0), Vector3(-1.425, 17.7, -0.576), 0.038, 5)
	m.pipe(m.frozen, "rope", Vector3(-1.07, 18.39, 0), Vector3(-1.425, 17.7, 0.576), 0.038, 5)
	m.sleeve(m.frozen, "orange", Vector3(-1.425, 17.7, 0), Vector3(-1.78, 17.01, 0), 0.58, 0.503)
	m.sleeve(m.frozen, "cream", Vector3(-1.78, 17.01, 0), Vector3(-2.135, 16.32, 0), 0.503, 0.426)
	m.sleeve(m.frozen, "orange", Vector3(-2.135, 16.32, 0), Vector3(-2.49, 15.63, 0), 0.426, 0.349)
	m.sleeve(m.frozen, "cream", Vector3(-2.49, 15.63, 0), Vector3(-2.845, 14.94, 0), 0.349, 0.272)
	m.sleeve(m.frozen, "orange", Vector3(-2.845, 14.94, 0), Vector3(-3.2, 14.25, 0), 0.272, 0.195)
	m.pipe(m.awake, "rope", Vector3(-1.07, 18.39, 0), Vector3(-1.9, 18.264, -0.576), 0.038, 5)
	m.pipe(m.awake, "rope", Vector3(-1.07, 18.39, 0), Vector3(-1.9, 18.264, 0.576), 0.038, 5)
	m.sleeve(m.awake, "orange", Vector3(-1.9, 18.264, 0), Vector3(-2.73, 18.138, 0), 0.58, 0.503)
	m.sleeve(m.awake, "cream", Vector3(-2.73, 18.138, 0), Vector3(-3.56, 18.012, 0), 0.503, 0.426)
	m.sleeve(m.awake, "orange", Vector3(-3.56, 18.012, 0), Vector3(-4.39, 17.886, 0), 0.426, 0.349)
	m.sleeve(m.awake, "cream", Vector3(-4.39, 17.886, 0), Vector3(-5.22, 17.76, 0), 0.349, 0.272)
	m.sleeve(m.awake, "orange", Vector3(-5.22, 17.76, 0), Vector3(-6.05, 17.634, 0), 0.272, 0.195)
	m.pipe(m.future, "cream", Vector3(0, 18.49, 0), Vector3(0, 18.65, 0), 0.394, 10)


## Pipe Derrick. The service balcony hangs off the back of the gin pole, outside the hoist line.
static func _bend(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(-2.665, 12.82, 0.165), Vector3(3.12, 0.23, 2.19))
	m.box(m.fixed, "steel", Vector3(-2.665, 12.945, 0.165), Vector3(3.15, 0.085, 2.21))
	m.box(m.fixed, "hazard", Vector3(-4.25, 12.839, 0.165), Vector3(0.09, 0.196, 2.17))
	m.pipe(m.fixed, "steel", Vector3(-0.46, 15.78, -0.385), Vector3(-4.061, 12.84, -0.862), 0.094, 6)
	m.pipe(m.fixed, "dark", Vector3(-0.42, 15.675, -0.43), Vector3(-1.23, 12.84, -0.862), 0.063, 6)
	m.pipe(m.fixed, "orange", Vector3(-4.07, 12.85, -0.862), Vector3(-4.07, 14.08, -0.862), 0.05, 6)
	m.pipe(m.fixed, "orange", Vector3(-1.29, 12.85, -0.862), Vector3(-1.29, 14.08, -0.862), 0.05, 6)
	m.pipe(m.fixed, "ledger", Vector3(-4.07, 14.04, -0.862), Vector3(-1.29, 14.04, -0.862), 0.064, 6)
	m.pipe(m.fixed, "steel", Vector3(-4.07, 13.515, -0.862), Vector3(-1.29, 13.515, -0.862), 0.037, 5)
	m.pipe(m.fixed, "steel", Vector3(-0.46, 15.78, 0.385), Vector3(-4.061, 12.84, 1.192), 0.094, 6)
	m.pipe(m.fixed, "dark", Vector3(-0.42, 15.675, 0.43), Vector3(-1.23, 12.84, 1.192), 0.063, 6)
	m.pipe(m.fixed, "orange", Vector3(-4.07, 12.85, 1.192), Vector3(-4.07, 14.08, 1.192), 0.05, 6)
	m.pipe(m.fixed, "orange", Vector3(-1.29, 12.85, 1.192), Vector3(-1.29, 14.08, 1.192), 0.05, 6)
	m.pipe(m.fixed, "ledger", Vector3(-4.07, 14.04, 1.192), Vector3(-1.29, 14.04, 1.192), 0.064, 6)
	m.pipe(m.fixed, "steel", Vector3(-4.07, 13.515, 1.192), Vector3(-1.29, 13.515, 1.192), 0.037, 5)
	m.pipe(m.fixed, "ledger", Vector3(-4.07, 14.04, -0.86), Vector3(-4.07, 14.04, 1.2), 0.059, 6)
	m.pipe(m.fixed, "ledger", Vector3(-4.07, 13.515, -0.86), Vector3(-4.07, 13.515, 1.2), 0.059, 6)
	m.box(m.fixed, "red", Vector3(-3.39, 13.413, 0.154), Vector3(0.72, 0.89, 1.2))
	m.box(m.fixed, "steel", Vector3(-3.39, 13.952, 0.154), Vector3(0.77, 0.243, 1.27), Vector3(0, 0, -14))
	m.box(m.frozen, "snow", Vector3(-3.39, 14.114, 0.154), Vector3(0.72, 0.18, 1.13), Vector3(0, 0, -14))
	m.box(m.frozen, "snow", Vector3(-2.57, 13.031, 0.69), Vector3(0.81, 0.16, 0.54))
	m.box(m.fixed, "dark", Vector3(-3.39, 12.665, 0.87), Vector3(0.67, 0.26, 0.48))
	m.box(m.awake, "lamp_warm", Vector3(-3.39, 12.585, 0.965), Vector3(0.55, 0.15, 0.47))
	m.box(m.future, "cream", Vector3(-2.59, 12.819, 1.273), Vector3(2.57, 0.15, 0.055))
