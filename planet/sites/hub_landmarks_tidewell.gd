extends RefCounted
## Added to the existing builders in landmark-local metres. Never write
## to the wake console, collision data, moving mesh or light list.
## On a raft the site's order is the seed. A native rig has its own frame.


class Mount:
	var fixed: KitMesh.Builder
	var ruin: KitMesh.Builder
	var awake: KitMesh.Builder
	var future: KitMesh.Builder
	var frame := Transform3D.IDENTITY

	func box(b: KitMesh.Builder, finish: String, p: Vector3, size: Vector3, tilt: Vector3 = Vector3.ZERO) -> void:
		if b != null:
			b.box(_key(finish), size, frame * KitMesh.xf(p, tilt))

	func pipe(b: KitMesh.Builder, finish: String, a: Vector3, c: Vector3, radius: float, sides: int = 8) -> void:
		if b != null:
			b.rod(_key(finish), frame * a, frame * c, radius, sides)

	func sleeve(b: KitMesh.Builder, finish: String, a: Vector3, c: Vector3, r0: float, r1: float) -> void:
		if b == null:
			return
		var h: float = a.distance_to(c)
		var xf := frame * KitMesh.look_y(a, c - a)
		var profile := PackedVector3Array([
			Vector3(r0, 0, 1), Vector3(r1, h, 1), Vector3(r1 - 0.022, h, 1),
			Vector3(r0 - 0.022, 0, 1), Vector3(r0, 0, 1)])
		b.add(_key(finish), KitMesh.lathe(profile, 12), xf)

	func _key(finish: String) -> String:
		match finish:
			"steel": return "steel"
			"dark": return "dark_steel"
			"dark_rubber": return "rubber"
			"ledger": return "paint:#e1a539"
			"rope": return "paint:#987453"
			"lamp_warm": return "trim:warm"
			"lamp_cool": return "trim:cool"
			"lamp_red": return "trim:red"
			"hazard": return "hazard"
		return "paint:" + finish


## Shared rafts build one phase at a time. Markers that light only
## after wake use awake. The final refit also gets the future parts.
static func raft(b: KitMesh.Builder, kind: String, order: int, state: String) -> void:
	var m := Mount.new()
	m.fixed = b
	if state == "broken":
		m.ruin = b
	else:
		m.awake = b
		if state == "restored":
			m.future = b
	match [order, kind]:
		[1, "lighthouse"]:
			_saltpan_landing(m)
		[2, "windpump"]:
			_north_quay(m)
		[5, "radio_mast"]:
			_coral_reach(m)
		[6, "lighthouse"]:
			_bell_moorings(m)
		[7, "windpump"]:
			_pims_hill(m)
		[9, "radio_mast"]:
			_kelp_shallows(m)
		[10, "lighthouse"]:
			_tern_rocks(m)


## Native ships and rigs already have all four phase builders. Call at
## the end of their assembly with the crane base or the funnel datum.
static func native_fit(hub_id: String, frame: Transform3D, fixed: KitMesh.Builder,
		ruin: KitMesh.Builder, awake: KitMesh.Builder, future: KitMesh.Builder) -> void:
	var m := Mount.new()
	m.frame = frame
	m.fixed = fixed
	m.ruin = ruin
	m.awake = awake
	m.future = future
	match hub_id:
		"corran_rig":
			_corran_rig(m)
		"ore_barge":
			_ore_barge(m)
		"ferry_dock":
			_ferry_dock(m)
		"sunk_pier":
			_sunk_pier(m)
		"far_rig":
			_far_rig(m)


## Pan Light. Salt dries in three shallow pans. A patinated riser feeds them from below.
static func _saltpan_landing(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(-0.473, 11.78, 0), Vector3(-0.473, 12.13, 0), 0.559, 15)
	m.pipe(m.fixed, "dark", Vector3(-0.473, 7.55, 0), Vector3(-0.473, 7.91, 0), 0.631, 15)
	m.pipe(m.fixed, "steel", Vector3(-0.41, 7.74, -0.4), Vector3(-3.22, 9.01, -0.63), 0.105, 6)
	m.pipe(m.fixed, "steel", Vector3(-0.41, 7.74, 0.4), Vector3(-3.22, 9.01, 0.63), 0.105, 6)
	m.pipe(m.fixed, "#248576", Vector3(-0.4, 11.94, 0), Vector3(-3.04, 11.94, 0), 0.161)
	m.pipe(m.fixed, "#248576", Vector3(-3.05, 8.79, 0), Vector3(-3.05, 12.08, 0), 0.173, 10)
	m.box(m.fixed, "#296b68", Vector3(-2.39, 9, 0), Vector3(2.74, 0.32, 1.56))
	m.box(m.fixed, "steel", Vector3(-2.39, 9.136, 0), Vector3(2.82, 0.109, 1.66))
	m.box(m.awake, "#dce6df", Vector3(-2.39, 9.21, 0), Vector3(2.63, 0.074, 1.47))
	m.pipe(m.fixed, "steel", Vector3(-1.12, 8.9, -0.48), Vector3(-0.24, 8.94, -0.2), 0.081)
	m.box(m.fixed, "#296b68", Vector3(-2.482, 10.08, 0), Vector3(2.936, 0.32, 1.56))
	m.box(m.fixed, "steel", Vector3(-2.482, 10.216, 0), Vector3(3.016, 0.109, 1.66))
	m.box(m.awake, "#dce6df", Vector3(-2.482, 10.29, 0), Vector3(2.826, 0.074, 1.47))
	m.pipe(m.fixed, "steel", Vector3(-1.12, 9.98, -0.48), Vector3(-0.24, 10.02, -0.2), 0.081)
	m.box(m.fixed, "#296b68", Vector3(-2.574, 11.16, 0), Vector3(3.132, 0.32, 1.56))
	m.box(m.fixed, "steel", Vector3(-2.574, 11.296, 0), Vector3(3.212, 0.109, 1.66))
	m.box(m.awake, "#dce6df", Vector3(-2.574, 11.37, 0), Vector3(3.022, 0.074, 1.47))
	m.pipe(m.fixed, "steel", Vector3(-1.12, 11.06, -0.48), Vector3(-0.24, 11.1, -0.2), 0.081)
	m.box(m.ruin, "#945032", Vector3(-2.91, 9.4, 0.25), Vector3(1.02, 0.59, 0.064), Vector3(18, 0, -7))
	m.box(m.ruin, "dark", Vector3(-2.86, 11.47, -0.12), Vector3(2, 0.26, 0.9), Vector3(0, 0, 5))
	m.pipe(m.fixed, "ledger", Vector3(-3.05, 11.96, 0), Vector3(-3.05, 12.29, 0), 0.254, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(-3.05, 12.22, 0), Vector3(-3.05, 12.53, 0), 0.213, 10)
	m.pipe(m.future, "#ebe7d7", Vector3(-0.87, 11.94, 0), Vector3(-2.56, 11.94, 0), 0.207, 10)


## Quay Pump. The quay pump carries a pair of pressure accumulators beside the riser.
static func _north_quay(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(2.35, 4.83, 0.185), Vector3(2.53, 0.19, 1.56))
	m.pipe(m.fixed, "steel", Vector3(1.452, 3.28, -1.452), Vector3(3.38, 4.82, -0.423), 0.097, 6)
	m.pipe(m.fixed, "steel", Vector3(1.452, 3.28, 1.452), Vector3(3.38, 4.82, 0.783), 0.097, 6)
	m.pipe(m.fixed, "#227476", Vector3(2.065, 4.905, 0.15), Vector3(2.065, 8.7, 0.15), 0.451, 12)
	m.sleeve(m.fixed, "steel", Vector3(2.065, 8.545, 0.15), Vector3(2.065, 8.83, 0.15), 0.46, 0.185)
	m.pipe(m.fixed, "dark", Vector3(2.065, 8.74, 0.15), Vector3(2.065, 9.075, 0.15), 0.167, 10)
	m.pipe(m.fixed, "steel", Vector3(2.065, 5.23, 0.15), Vector3(2.065, 5.341, 0.15), 0.475, 12)
	m.pipe(m.fixed, "steel", Vector3(2.065, 8.22, 0.15), Vector3(2.065, 8.331, 0.15), 0.475, 12)
	m.box(m.awake, "#e2e1d1", Vector3(2.065, 5.98, 0.613), Vector3(0.25, 0.59, 0.062))
	m.pipe(m.fixed, "#a1482d", Vector3(3.071, 4.905, 0.15), Vector3(3.071, 7.83, 0.15), 0.451, 12)
	m.sleeve(m.fixed, "steel", Vector3(3.071, 7.675, 0.15), Vector3(3.071, 7.96, 0.15), 0.46, 0.185)
	m.pipe(m.fixed, "dark", Vector3(3.071, 7.87, 0.15), Vector3(3.071, 8.205, 0.15), 0.167, 10)
	m.pipe(m.fixed, "steel", Vector3(3.071, 5.23, 0.15), Vector3(3.071, 5.341, 0.15), 0.475, 12)
	m.pipe(m.fixed, "steel", Vector3(3.071, 7.35, 0.15), Vector3(3.071, 7.461, 0.15), 0.475, 12)
	m.box(m.awake, "#e2e1d1", Vector3(3.071, 5.98, 0.613), Vector3(0.25, 0.59, 0.062))
	m.pipe(m.fixed, "ledger", Vector3(1.01, 6.73, 0.083), Vector3(3.42, 6.73, 0.083), 0.115)
	m.pipe(m.fixed, "ledger", Vector3(1.06, 6.73, -0.004), Vector3(1.06, 4.79, 0), 0.115)
	m.pipe(m.fixed, "dark", Vector3(1.99, 6.71, 0.4715), Vector3(1.99, 6.71, 0.9285), 0.393, 14)
	m.pipe(m.fixed, "cream", Vector3(1.99, 6.71, 0.8985), Vector3(1.99, 6.71, 0.9675), 0.314, 14)
	m.box(m.fixed, "dark", Vector3(2.043, 6.831, 0.978), Vector3(0.048, 0.321, 0.046), Vector3(0, 0, -26))
	m.pipe(m.ruin, "rope", Vector3(2.06, 9.01, 0.16), Vector3(3.5, 7.34, 0.07), 0.044, 5)
	m.box(m.ruin, "#88442f", Vector3(3.07, 6.18, 0.6), Vector3(0.43, 0.72, 0.077), Vector3(0, 0, 19))
	m.pipe(m.awake, "lamp_warm", Vector3(2.065, 9, 0.15), Vector3(2.065, 9.244, 0.15), 0.142, 10)
	m.pipe(m.future, "cream", Vector3(3.071, 4.953, 0.15), Vector3(3.071, 5.122, 0.15), 0.481, 12)


## Bucket Crane. A pair of dredge jaws hang from the original bucket crane block.
static func _corran_rig(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(-12, 5.29, -7), Vector3(-12, 6.26, -7), 0.174, 10)
	m.box(m.fixed, "navy", Vector3(-12, 5.47, -7), Vector3(1.47, 0.416, 0.912))
	m.box(m.fixed, "ledger", Vector3(-12.957, 4.377, -7), Vector3(0.385, 1.86, 1.66), Vector3(0, 0, -23))
	m.box(m.fixed, "dark", Vector3(-12.901, 3.302, -7), Vector3(1.268, 0.28, 1.69), Vector3(0, 0, -27))
	m.pipe(m.fixed, "steel", Vector3(-12.348, 5.93, -7.315), Vector3(-13.312, 3.57, -7.805), 0.103, 6)
	m.pipe(m.fixed, "dark", Vector3(-12.606, 5.174, -7.901), Vector3(-12.606, 5.174, -7.761), 0.329, 14)
	m.pipe(m.fixed, "orange", Vector3(-12.606, 5.174, -7.959), Vector3(-12.606, 5.174, -7.831), 0.171)
	m.box(m.fixed, "steel", Vector3(-12.33, 3.032, -7.598), Vector3(0.473, 0.25, 0.275), Vector3(0, 0, -22))
	m.pipe(m.fixed, "steel", Vector3(-12.348, 5.93, -6.685), Vector3(-13.312, 3.57, -6.195), 0.103, 6)
	m.pipe(m.fixed, "dark", Vector3(-12.606, 5.174, -6.239), Vector3(-12.606, 5.174, -6.099), 0.329, 14)
	m.pipe(m.fixed, "orange", Vector3(-12.606, 5.174, -6.169), Vector3(-12.606, 5.174, -6.041), 0.171)
	m.box(m.fixed, "steel", Vector3(-12.33, 3.032, -6.402), Vector3(0.473, 0.25, 0.275), Vector3(0, 0, -22))
	m.pipe(m.fixed, "steel", Vector3(-12.606, 5.174, -7.938), Vector3(-12.606, 5.174, -6.062), 0.198, 14)
	m.box(m.ruin, "#874f31", Vector3(-12.98, 4.22, -6.173), Vector3(0.393, 0.78, 0.089), Vector3(0, 0, -23))
	m.box(m.awake, "hazard", Vector3(-12.985, 4.22, -6.163), Vector3(0.364, 0.895, 0.067), Vector3(0, 0, -23))
	m.box(m.fixed, "ledger", Vector3(-11.043, 4.377, -7), Vector3(0.385, 1.86, 1.66), Vector3(0, 0, 23))
	m.box(m.fixed, "dark", Vector3(-11.099, 3.302, -7), Vector3(1.268, 0.28, 1.69), Vector3(0, 0, 27))
	m.pipe(m.fixed, "steel", Vector3(-11.652, 5.93, -7.315), Vector3(-10.688, 3.57, -7.805), 0.103, 6)
	m.pipe(m.fixed, "dark", Vector3(-11.394, 5.174, -7.901), Vector3(-11.394, 5.174, -7.761), 0.329, 14)
	m.pipe(m.fixed, "orange", Vector3(-11.394, 5.174, -7.959), Vector3(-11.394, 5.174, -7.831), 0.171)
	m.box(m.fixed, "steel", Vector3(-11.67, 3.032, -7.598), Vector3(0.473, 0.25, 0.275), Vector3(0, 0, 22))
	m.pipe(m.fixed, "steel", Vector3(-11.652, 5.93, -6.685), Vector3(-10.688, 3.57, -6.195), 0.103, 6)
	m.pipe(m.fixed, "dark", Vector3(-11.394, 5.174, -6.239), Vector3(-11.394, 5.174, -6.099), 0.329, 14)
	m.pipe(m.fixed, "orange", Vector3(-11.394, 5.174, -6.169), Vector3(-11.394, 5.174, -6.041), 0.171)
	m.box(m.fixed, "steel", Vector3(-11.67, 3.032, -6.402), Vector3(0.473, 0.25, 0.275), Vector3(0, 0, 22))
	m.pipe(m.fixed, "steel", Vector3(-11.394, 5.174, -7.938), Vector3(-11.394, 5.174, -6.062), 0.198, 14)
	m.box(m.ruin, "#874f31", Vector3(-11.02, 4.22, -6.173), Vector3(0.393, 0.78, 0.089), Vector3(0, 0, 23))
	m.box(m.awake, "hazard", Vector3(-11.015, 4.22, -6.163), Vector3(0.364, 0.895, 0.067), Vector3(0, 0, 23))
	m.box(m.future, "cream", Vector3(-12, 5.645, -7), Vector3(1.552, 0.232, 0.952))
	m.box(m.awake, "lamp_warm", Vector3(-12, 5.423, -6.534), Vector3(0.574, 0.108, 0.058))
	m.box(m.fixed, "dark", Vector3(-12, 5.92, -7), Vector3(1.02, 0.212, 0.853))


## Barge Stack. A high spark arrestor with a raked rain cap keeps cinders off the ore deck.
static func _ore_barge(m: Mount) -> void:
	m.sleeve(m.fixed, "dark", Vector3(0, 9.57, -0.6998), Vector3(0, 10.31, -0.8149), 1.06, 1.52)
	m.pipe(m.fixed, "navy", Vector3(0, 10.2, -0.7978), Vector3(0, 10.48, -0.8413), 1.59, 16)
	m.pipe(m.fixed, "dark", Vector3(0, 10.46, -0.8382), Vector3(0, 12.03, -1.0825), 1.264, 14)
	m.sleeve(m.fixed, "#bea684", Vector3(0, 10.7, -0.8756), Vector3(0, 10.88, -0.9036), 1.486, 1.241)
	m.sleeve(m.fixed, "#bea684", Vector3(0, 11.08, -0.9347), Vector3(0, 11.26, -0.9627), 1.486, 1.241)
	m.sleeve(m.fixed, "#bea684", Vector3(0, 11.46, -0.9938), Vector3(0, 11.64, -1.0218), 1.486, 1.241)
	m.sleeve(m.fixed, "#bea684", Vector3(0, 11.84, -1.0529), Vector3(0, 12.02, -1.0809), 1.486, 1.241)
	m.pipe(m.fixed, "#a5392a", Vector3(-1, 10.26, -1.795), Vector3(-1, 12.07, -2.091), 0.09, 6)
	m.pipe(m.fixed, "#a5392a", Vector3(-1, 10.26, 0.175), Vector3(-1, 12.07, -0.121), 0.09, 6)
	m.pipe(m.fixed, "#a5392a", Vector3(1, 10.26, -1.795), Vector3(1, 12.07, -2.091), 0.09, 6)
	m.pipe(m.fixed, "#a5392a", Vector3(1, 10.26, 0.175), Vector3(1, 12.07, -0.121), 0.09, 6)
	m.pipe(m.fixed, "#9b3024", Vector3(0, 11.95, -1.07), Vector3(0, 12.22, -1.112), 1.59, 16)
	m.sleeve(m.fixed, "steel", Vector3(0, 12.18, -1.1058), Vector3(0, 12.751, -1.1946), 1.581, 0.41)
	m.pipe(m.fixed, "dark", Vector3(0, 12.71, -1.1882), Vector3(0, 12.845, -1.2092), 0.48, 12)
	m.box(m.ruin, "#855535", Vector3(-0.55, 11.29, 0.5), Vector3(0.66, 0.91, 0.13), Vector3(-12, 0, -14))
	m.box(m.awake, "cream", Vector3(0, 11.146, 0.595), Vector3(0.835, 0.441, 0.109), Vector3(-9, 0, 0))
	m.box(m.awake, "lamp_warm", Vector3(0, 11.146, 0.654), Vector3(0.56, 0.104, 0.05), Vector3(-9, 0, 0))
	m.pipe(m.future, "cream", Vector3(0, 10.385, -0.8266), Vector3(0, 10.501, -0.8446), 1.625, 16)
	m.box(m.fixed, "dark", Vector3(-0.12, 11.11, 0.463), Vector3(0.736, 1.86, 0.234), Vector3(-8.84, 0, 0))


## Reef Beacon. A red can and a green cone show the channel past the reef.
static func _coral_reach(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(0, 12, 0), Vector3(0, 12.355, 0), 0.702, 14)
	m.pipe(m.fixed, "dark", Vector3(0, 13.415, 0), Vector3(0, 13.863, 0), 0.664, 14)
	m.pipe(m.fixed, "steel", Vector3(-0.41, 12.12, 0), Vector3(-3.408, 13.59, 0), 0.138)
	m.pipe(m.fixed, "navy", Vector3(0, 13.63, 0), Vector3(-3.82, 13.63, 0), 0.188)
	m.pipe(m.fixed, "steel", Vector3(-3.32, 13.44, 0), Vector3(-3.32, 14.316, 0), 0.17)
	m.pipe(m.fixed, "dark", Vector3(-3.32, 14.12, 0), Vector3(-3.32, 14.32, 0), 1.034, 12)
	m.pipe(m.fixed, "steel", Vector3(0.41, 12.12, 0), Vector3(3.408, 13.59, 0), 0.138)
	m.pipe(m.fixed, "navy", Vector3(0, 13.63, 0), Vector3(3.82, 13.63, 0), 0.188)
	m.pipe(m.fixed, "steel", Vector3(3.32, 13.44, 0), Vector3(3.32, 14.316, 0), 0.17)
	m.pipe(m.fixed, "dark", Vector3(3.32, 14.12, 0), Vector3(3.32, 14.32, 0), 1.034, 12)
	m.pipe(m.fixed, "#be352d", Vector3(-3.32, 14.29, 0), Vector3(-3.32, 15.924, 0), 0.834, 12)
	m.pipe(m.fixed, "cream", Vector3(-3.32, 14.518, 0), Vector3(-3.32, 14.826, 0), 0.855, 12)
	m.pipe(m.fixed, "#7f2821", Vector3(-3.32, 15.84, 0), Vector3(-3.32, 16.001, 0), 0.904, 12)
	m.sleeve(m.fixed, "#168159", Vector3(3.32, 14.29, 0), Vector3(3.32, 16.012, 0), 0.983, 0.15)
	m.pipe(m.fixed, "steel", Vector3(3.32, 14.28, 0), Vector3(3.32, 15.988, 0), 0.16, 10)
	m.box(m.ruin, "#90532d", Vector3(-3.46, 15.37, 0.798), Vector3(0.68, 0.82, 0.162), Vector3(0, 0, -16))
	m.pipe(m.ruin, "rope", Vector3(4.05, 14.201, 0.16), Vector3(3.23, 12.34, 0.134), 0.062, 5)
	m.pipe(m.awake, "lamp_red", Vector3(-3.32, 15.955, 0), Vector3(-3.32, 16.31, 0), 0.169)
	m.pipe(m.awake, "lamp_cool", Vector3(3.32, 15.955, 0), Vector3(3.32, 16.31, 0), 0.169)
	m.pipe(m.future, "cream", Vector3(0, 13.51, 0), Vector3(0, 13.75, 0), 0.73, 10)


## Bell Buoy. A bronze fog bell hangs under its own gallows, well below the turning optic.
static func _bell_moorings(m: Mount) -> void:
	m.pipe(m.fixed, "navy", Vector3(-0.473, 11.84, 0), Vector3(-0.473, 12.159, 0), 0.559, 16)
	m.pipe(m.fixed, "navy", Vector3(-0.473, 8.12, 0), Vector3(-0.473, 8.57, 0), 0.631, 16)
	m.box(m.fixed, "#973e32", Vector3(-2.19, 12.026, 0), Vector3(3.93, 0.393, 0.532))
	m.pipe(m.fixed, "steel", Vector3(-0.62, 8.27, -0.54), Vector3(-1.71, 12, -0.164), 0.119, 6)
	m.pipe(m.fixed, "dark", Vector3(-0.37, 12.956, -0.23), Vector3(-3.89, 12.179, -0.155), 0.062, 6)
	m.pipe(m.fixed, "steel", Vector3(-0.62, 8.27, 0.54), Vector3(-1.71, 12, 0.164), 0.119, 6)
	m.pipe(m.fixed, "dark", Vector3(-0.37, 12.956, 0.23), Vector3(-3.89, 12.179, 0.155), 0.062, 6)
	m.pipe(m.fixed, "steel", Vector3(-0.473, 12.854, 0), Vector3(-0.473, 13.1, 0), 0.559, 10)
	m.box(m.fixed, "dark", Vector3(-3.04, 11.633, 0), Vector3(0.475, 0.572, 0.536))
	m.pipe(m.fixed, "steel", Vector3(-3.04, 11.562, -0.3455), Vector3(-3.04, 11.562, 0.3675), 0.286, 10)
	m.pipe(m.fixed, "ledger", Vector3(-3.04, 11.562, 0.3035), Vector3(-3.04, 11.562, 0.4525), 0.172, 10)
	m.pipe(m.fixed, "dark", Vector3(-3.04, 11.111, 0), Vector3(-3.04, 11.47, 0), 0.169, 10)
	m.pipe(m.fixed, "#c28f4a", Vector3(-3.04, 10.966, 0), Vector3(-3.04, 11.229, 0), 0.554, 12)
	m.sleeve(m.fixed, "#ad7038", Vector3(-3.04, 9.79, 0), Vector3(-3.04, 11.065, 0), 0.874, 0.51)
	m.sleeve(m.fixed, "#c08a46", Vector3(-3.04, 9.38, 0), Vector3(-3.04, 9.839, 0), 1.18, 0.852)
	m.sleeve(m.fixed, "#704127", Vector3(-3.04, 9.31, 0), Vector3(-3.04, 9.453, 0), 1.197, 1.173)
	m.pipe(m.fixed, "steel", Vector3(-3.04, 9.14, 0), Vector3(-3.04, 11.105, 0), 0.084)
	m.pipe(m.fixed, "dark", Vector3(-3.04, 8.834, 0), Vector3(-3.04, 9.262, 0), 0.226, 10)
	m.box(m.ruin, "#326757", Vector3(-3.135, 10.114, 0.724), Vector3(0.46, 0.67, 0.112), Vector3(-16, 0, -18))
	m.pipe(m.ruin, "rope", Vector3(-3.04, 9.14, 0), Vector3(-2.527, 7.414, 0.16), 0.04, 5)
	m.pipe(m.awake, "rope", Vector3(-3.04, 8.94, 0), Vector3(-1.09, 8.02, -0.01), 0.04, 5)
	m.pipe(m.awake, "steel", Vector3(-1.165, 7.954, -0.01), Vector3(-0.58, 8.459, 0), 0.081)
	m.box(m.awake, "lamp_warm", Vector3(-3.956, 12.065, 0.26), Vector3(0.153, 0.164, 0.106))
	m.box(m.future, "cream", Vector3(-2.692, 12.22, 0), Vector3(2.15, 0.103, 0.55))


## Hill Pump. Two banks of adjustable louvers vent crosswinds above the hill. A bent shutter hangs in the broken bank.
static func _pims_hill(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(-1.25, 4.61, -1.25), Vector3(-3.61, 7.22, -0.5), 0.092, 6)
	m.pipe(m.fixed, "steel", Vector3(-0.884, 7.22, -0.884), Vector3(-3.97, 7.22, -0.444), 0.118, 6)
	m.pipe(m.fixed, "navy", Vector3(-1.15, 5.24, -1.15), Vector3(-3.91, 5.24, -0.43), 0.138, 6)
	m.pipe(m.fixed, "orange", Vector3(-1.58, 5.14, -0.484), Vector3(-1.58, 7.413, -0.484), 0.102, 6)
	m.pipe(m.fixed, "orange", Vector3(-3.83, 5.14, -0.484), Vector3(-3.83, 7.413, -0.484), 0.102, 6)
	m.pipe(m.fixed, "steel", Vector3(-1.58, 5.24, -0.445), Vector3(-1.58, 5.24, -1.106), 0.112, 6)
	m.pipe(m.fixed, "steel", Vector3(-1.58, 7.22, -0.445), Vector3(-1.58, 7.22, -1.106), 0.112, 6)
	m.box(m.fixed, "cream", Vector3(-2.71, 5.534, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.fixed, "#116e6d", Vector3(-2.71, 6.003, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.fixed, "cream", Vector3(-2.71, 6.472, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.fixed, "#116e6d", Vector3(-2.71, 6.941, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.pipe(m.fixed, "navy", Vector3(-3.83, 7.22, -0.566), Vector3(-3.83, 7.22, -0.174), 0.194, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(-3.83, 7.22, -0.206), Vector3(-3.83, 7.22, -0.122), 0.102)
	m.box(m.future, "cream", Vector3(-2.711, 7.45, -0.461), Vector3(2.531, 0.117, 0.34))
	m.pipe(m.fixed, "dark", Vector3(1.25, 4.61, -1.25), Vector3(3.61, 7.22, -0.5), 0.092, 6)
	m.pipe(m.fixed, "steel", Vector3(0.884, 7.22, -0.884), Vector3(3.97, 7.22, -0.444), 0.118, 6)
	m.pipe(m.fixed, "navy", Vector3(1.15, 5.24, -1.15), Vector3(3.91, 5.24, -0.43), 0.138, 6)
	m.pipe(m.fixed, "orange", Vector3(1.58, 5.14, -0.484), Vector3(1.58, 7.413, -0.484), 0.102, 6)
	m.pipe(m.fixed, "orange", Vector3(3.83, 5.14, -0.484), Vector3(3.83, 7.413, -0.484), 0.102, 6)
	m.pipe(m.fixed, "steel", Vector3(1.58, 5.24, -0.445), Vector3(1.58, 5.24, -1.106), 0.112, 6)
	m.pipe(m.fixed, "steel", Vector3(1.58, 7.22, -0.445), Vector3(1.58, 7.22, -1.106), 0.112, 6)
	m.box(m.fixed, "cream", Vector3(2.71, 5.534, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.fixed, "#116e6d", Vector3(2.71, 6.003, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.awake, "cream", Vector3(2.71, 6.472, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.box(m.fixed, "#116e6d", Vector3(2.71, 6.941, -0.44), Vector3(2.329, 0.128, 0.752), Vector3(31, 0, 0))
	m.pipe(m.fixed, "navy", Vector3(3.83, 7.22, -0.566), Vector3(3.83, 7.22, -0.174), 0.194, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(3.83, 7.22, -0.206), Vector3(3.83, 7.22, -0.122), 0.102)
	m.box(m.future, "cream", Vector3(2.711, 7.45, -0.461), Vector3(2.531, 0.117, 0.34))
	m.box(m.ruin, "#974830", Vector3(1.946, 6.386, -0.437), Vector3(0.833, 0.127, 0.749), Vector3(28, 0, -13))


## Ferry Crane. A sheave frame and a twin-flange drum lift the ferry ramp.
static func _ferry_dock(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(1.07, 3.562, -0.95), Vector3(3.95, 0.294, 1.414), Vector3(0, -20, 0))
	m.pipe(m.fixed, "dark", Vector3(0, 2.41, 0), Vector3(2.392, 3.558, -0.473), 0.16, 6)
	m.pipe(m.fixed, "#c36832", Vector3(0.78, 3.519, -1.496), Vector3(1.96, 7.589, -1.118), 0.119, 6)
	m.pipe(m.fixed, "ledger", Vector3(2.66, 3.514, -0.82), Vector3(1.96, 7.589, -1.118), 0.102)
	m.pipe(m.fixed, "red", Vector3(1.96, 7.589, -1.2975), Vector3(1.96, 7.589, -1.1665), 0.482, 12)
	m.pipe(m.fixed, "steel", Vector3(2.09, 4.419, -1.062), Vector3(2.09, 4.419, -0.94), 0.641, 14)
	m.box(m.fixed, "navy", Vector3(2.09, 3.994, -1.131), Vector3(0.33, 0.921, 0.164))
	m.pipe(m.fixed, "dark", Vector3(-6.497, 9.12, 3.72), Vector3(1.959, 7.951, -1.076), 0.042, 5)
	m.pipe(m.fixed, "#c36832", Vector3(0.78, 3.519, -0.484), Vector3(1.96, 7.589, -0.598), 0.119, 6)
	m.pipe(m.fixed, "ledger", Vector3(2.66, 3.514, 0.208), Vector3(1.96, 7.589, -0.598), 0.102)
	m.pipe(m.fixed, "red", Vector3(1.96, 7.589, -0.5495), Vector3(1.96, 7.589, -0.4185), 0.482, 12)
	m.pipe(m.fixed, "steel", Vector3(2.09, 4.419, -0.21), Vector3(2.09, 4.419, -0.088), 0.641, 14)
	m.box(m.fixed, "navy", Vector3(2.09, 3.994, -0.019), Vector3(0.33, 0.921, 0.164))
	m.pipe(m.fixed, "dark", Vector3(-6.497, 9.12, 4.28), Vector3(1.959, 7.951, -0.64), 0.042, 5)
	m.pipe(m.fixed, "dark", Vector3(1.96, 7.589, -1.223), Vector3(1.96, 7.589, -0.493), 0.412, 12)
	m.pipe(m.fixed, "steel", Vector3(1.96, 7.589, -1.3915), Vector3(1.96, 7.589, -0.3245), 0.151)
	m.pipe(m.fixed, "rope", Vector3(2.09, 4.419, -1.012), Vector3(2.09, 4.419, -0.138), 0.537, 14)
	m.pipe(m.fixed, "rope", Vector3(2.309, 7.588, -0.858), Vector3(2.558, 4.504, -0.543), 0.061, 6)
	m.pipe(m.fixed, "navy", Vector3(-6.494, 9.052, 3.5615), Vector3(-6.494, 9.052, 4.4385), 0.35, 12)
	m.pipe(m.fixed, "ledger", Vector3(-6.494, 9.052, 3.5025), Vector3(-6.494, 9.052, 4.4975), 0.2, 10)
	m.pipe(m.ruin, "#833f24", Vector3(2.09, 4.419, -0.1255), Vector3(2.09, 4.419, 0.0375), 0.378, 10)
	m.pipe(m.awake, "cream", Vector3(2.09, 4.419, -0.119), Vector3(2.09, 4.419, 0.031), 0.356, 12)
	m.pipe(m.awake, "lamp_warm", Vector3(2.09, 4.586, -0.001), Vector3(2.09, 4.586, 0.087), 0.123, 10)
	m.box(m.future, "cream", Vector3(1.498, 3.561, -0.043), Vector3(2.685, 0.154, 0.133), Vector3(0, -20, 0))


## Kelp Mast. Longline samples hang from the kelp boom. The drying frames return when the mast wakes.
static func _kelp_shallows(m: Mount) -> void:
	m.pipe(m.fixed, "navy", Vector3(0, 13.041, 0), Vector3(0, 13.641, 0), 0.775, 10)
	m.pipe(m.fixed, "dark", Vector3(0, 15.125, 0), Vector3(0, 15.487, 0), 0.673, 10)
	m.pipe(m.fixed, "ledger", Vector3(-0.136, 13.372, 0), Vector3(-6.581, 13.372, 0), 0.162)
	m.pipe(m.fixed, "steel", Vector3(-0.193, 15.349, 0), Vector3(-6.392, 13.404, 0), 0.092, 6)
	m.pipe(m.fixed, "steel", Vector3(-1.29, 13.397, 0), Vector3(-1.29, 14.968, 0), 0.11, 6)
	m.pipe(m.fixed, "dark", Vector3(-1.29, 14.912, 0), Vector3(-3.482, 13.386, 0), 0.077, 6)
	m.pipe(m.fixed, "navy", Vector3(-6.39, 13.385, -0.241), Vector3(-6.39, 13.385, 0.241), 0.331, 12)
	m.pipe(m.fixed, "cream", Vector3(-6.39, 13.385, -0.2805), Vector3(-6.39, 13.385, 0.2805), 0.197, 10)
	m.pipe(m.fixed, "rope", Vector3(-2.07, 12.728, 0), Vector3(-2.07, 13.328, 0), 0.054, 5)
	m.pipe(m.fixed, "cream", Vector3(-2.07, 12.844, 0), Vector3(-2.07, 13.126, 0), 0.183)
	m.pipe(m.fixed, "steel", Vector3(-2.457, 12.739, 0), Vector3(-1.684, 12.739, 0), 0.061, 6)
	m.box(m.fixed, "#717e36", Vector3(-2.2736, 12.3177, -0.031), Vector3(0.294, 0.8575, 0.113), Vector3(0, 0, -1.82))
	m.box(m.fixed, "#717e36", Vector3(-2.2273, 11.6228, -0.031), Vector3(0.184, 0.6906, 0.085), Vector3(0, 0, 10))
	m.box(m.fixed, "#395e44", Vector3(-1.869, 12.3981, 0.031), Vector3(0.294, 0.6923, 0.113), Vector3(0, 0, 1.82))
	m.box(m.fixed, "#395e44", Vector3(-1.9064, 11.8371, 0.031), Vector3(0.184, 0.5576, 0.085), Vector3(0, 0, -10))
	m.pipe(m.fixed, "rope", Vector3(-3.31, 12.728, 0), Vector3(-3.31, 13.328, 0), 0.054, 5)
	m.pipe(m.fixed, "#a4472c", Vector3(-3.31, 12.844, 0), Vector3(-3.31, 13.126, 0), 0.183)
	m.pipe(m.fixed, "steel", Vector3(-3.697, 12.739, 0), Vector3(-2.924, 12.739, 0), 0.061, 6)
	m.box(m.fixed, "#717e36", Vector3(-3.5398, 12.1249, -0.031), Vector3(0.294, 1.2538, 0.113), Vector3(0, 0, -3.64))
	m.box(m.fixed, "#717e36", Vector3(-3.4919, 11.1088, -0.031), Vector3(0.184, 1.0098, 0.085), Vector3(0, 0, 10))
	m.box(m.fixed, "#395e44", Vector3(-3.0879, 12.2425, 0.031), Vector3(0.294, 1.0122, 0.113), Vector3(0, 0, 3.64))
	m.box(m.fixed, "#395e44", Vector3(-3.1265, 11.4221, 0.031), Vector3(0.184, 0.8152, 0.085), Vector3(0, 0, -10))
	m.pipe(m.fixed, "rope", Vector3(-4.55, 12.728, 0), Vector3(-4.55, 13.328, 0), 0.054, 5)
	m.pipe(m.fixed, "cream", Vector3(-4.55, 12.844, 0), Vector3(-4.55, 13.126, 0), 0.183)
	m.pipe(m.awake, "steel", Vector3(-4.937, 12.739, 0), Vector3(-4.164, 12.739, 0), 0.061, 6)
	m.box(m.awake, "#717e36", Vector3(-4.8117, 12.0016, -0.031), Vector3(0.294, 1.5072, 0.113), Vector3(0, 0, -5.46))
	m.box(m.awake, "#717e36", Vector3(-4.778, 10.7802, -0.031), Vector3(0.184, 1.2138, 0.085), Vector3(0, 0, 10))
	m.box(m.awake, "#395e44", Vector3(-4.3021, 12.1429, 0.031), Vector3(0.294, 1.2168, 0.113), Vector3(0, 0, 5.46))
	m.box(m.awake, "#395e44", Vector3(-4.3293, 11.1568, 0.031), Vector3(0.184, 0.98, 0.085), Vector3(0, 0, -10))
	m.pipe(m.fixed, "rope", Vector3(-5.79, 12.728, 0), Vector3(-5.79, 13.328, 0), 0.054, 5)
	m.pipe(m.fixed, "#a4472c", Vector3(-5.79, 12.844, 0), Vector3(-5.79, 13.126, 0), 0.183)
	m.pipe(m.fixed, "steel", Vector3(-6.177, 12.739, 0), Vector3(-5.404, 12.739, 0), 0.061, 6)
	m.box(m.fixed, "#717e36", Vector3(-6.036, 12.3051, -0.031), Vector3(0.294, 0.8835, 0.113), Vector3(0, 0, -7.28))
	m.box(m.fixed, "#717e36", Vector3(-6.0302, 11.5891, -0.031), Vector3(0.184, 0.7116, 0.085), Vector3(0, 0, 10))
	m.box(m.fixed, "#395e44", Vector3(-5.5548, 12.3879, 0.031), Vector3(0.294, 0.7133, 0.113), Vector3(0, 0, 7.28))
	m.box(m.fixed, "#395e44", Vector3(-5.5595, 11.8099, 0.031), Vector3(0.184, 0.5745, 0.085), Vector3(0, 0, -10))
	m.pipe(m.ruin, "rope", Vector3(-4.55, 12.787, 0), Vector3(-4.841, 11.062, 0.13), 0.042, 5)
	m.pipe(m.awake, "lamp_warm", Vector3(-6.39, 13.385, 0.24), Vector3(-6.39, 13.385, 0.36), 0.121)
	m.pipe(m.future, "cream", Vector3(-4.26, 13.364, 0), Vector3(-1.371, 13.364, 0), 0.193)


## Tern Light. Two swept dayboards guide the boats under Tern Light. The port board has lost its outer slat.
static func _tern_rocks(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(0, 11.673, 0.41), Vector3(1.788, 0.39, 0.492))
	m.box(m.fixed, "steel", Vector3(0, 12.996, 0.44), Vector3(1.241, 0.282, 0.417))
	m.pipe(m.fixed, "steel", Vector3(-0.26, 13, 0.53), Vector3(-3.83, 13.441, 0.76), 0.092, 6)
	m.pipe(m.fixed, "navy", Vector3(-0.27, 11.621, 0.532), Vector3(-3.858, 13.435, 0.76), 0.143, 6)
	m.pipe(m.fixed, "steel", Vector3(-1.378, 12.173, 0.68), Vector3(-1.378, 13.133, 0.68), 0.084)
	m.box(m.fixed, "#b03c29", Vector3(-1.64, 12.614, 0.789), Vector3(1.809, 0.527, 0.131), Vector3(0, 0, -19))
	m.box(m.fixed, "cream", Vector3(-1.855, 12.695, 0.859), Vector3(0.259, 0.55, 0.064), Vector3(0, 0, -19))
	m.box(m.awake, "cream", Vector3(-3.144, 13.133, 0.842), Vector3(1.325, 0.386, 0.144), Vector3(0, 0, -19))
	m.box(m.fixed, "#aa3022", Vector3(-3.727, 13.366, 0.767), Vector3(0.249, 0.542, 0.223), Vector3(0, 0, -19))
	m.pipe(m.fixed, "navy", Vector3(-0.827, 11.803, 0.554), Vector3(-0.827, 11.803, 0.83), 0.203, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(-0.827, 11.803, 0.799), Vector3(-0.827, 11.803, 0.891), 0.117, 10)
	m.pipe(m.future, "cream", Vector3(-0.49, 13.124, 0.53), Vector3(-3.769, 13.535, 0.776), 0.07, 6)
	m.pipe(m.fixed, "steel", Vector3(0.26, 13, 0.53), Vector3(3.83, 13.441, 0.76), 0.092, 6)
	m.pipe(m.fixed, "navy", Vector3(0.27, 11.621, 0.532), Vector3(3.858, 13.435, 0.76), 0.143, 6)
	m.pipe(m.fixed, "steel", Vector3(1.378, 12.173, 0.68), Vector3(1.378, 13.133, 0.68), 0.084)
	m.box(m.fixed, "#b03c29", Vector3(1.64, 12.614, 0.789), Vector3(1.809, 0.527, 0.131), Vector3(0, 0, 19))
	m.box(m.fixed, "cream", Vector3(1.855, 12.695, 0.859), Vector3(0.259, 0.55, 0.064), Vector3(0, 0, 19))
	m.box(m.fixed, "cream", Vector3(3.144, 13.133, 0.842), Vector3(1.325, 0.386, 0.144), Vector3(0, 0, 19))
	m.box(m.fixed, "#aa3022", Vector3(3.727, 13.366, 0.767), Vector3(0.249, 0.542, 0.223), Vector3(0, 0, 19))
	m.pipe(m.fixed, "navy", Vector3(0.827, 11.803, 0.554), Vector3(0.827, 11.803, 0.83), 0.203, 10)
	m.pipe(m.awake, "lamp_warm", Vector3(0.827, 11.803, 0.799), Vector3(0.827, 11.803, 0.891), 0.117, 10)
	m.pipe(m.future, "cream", Vector3(0.49, 13.124, 0.53), Vector3(3.769, 13.535, 0.776), 0.07, 6)
	m.box(m.ruin, "#804229", Vector3(-2.634, 12.624, 0.86), Vector3(0.243, 0.95, 0.17), Vector3(0, 0, -18))


## Pier Stack. Gooseneck vents on the pier stack turn the intake mouths away from the bridge.
static func _sunk_pier(m: Mount) -> void:
	m.pipe(m.fixed, "steel", Vector3(-0.642, 7.555, -0.36), Vector3(-1.877, 7.555, -0.36), 0.38, 10)
	m.pipe(m.fixed, "#297677", Vector3(-1.643, 7.48, -0.36), Vector3(-2.185, 8.014, -0.36), 0.396, 10)
	m.pipe(m.fixed, "#297677", Vector3(-2.185, 7.908, -0.36), Vector3(-2.185, 10.545, -0.36), 0.391, 12)
	m.pipe(m.fixed, "cream", Vector3(-2.185, 9.757, -0.36), Vector3(-2.185, 10.103, -0.36), 0.428, 12)
	m.pipe(m.fixed, "steel", Vector3(-2.185, 10.374, -0.343), Vector3(-2.185, 10.731, -0.773), 0.409, 12)
	m.pipe(m.fixed, "dark", Vector3(-2.185, 10.731, -1.199), Vector3(-2.185, 10.731, -0.665), 0.378, 12)
	m.sleeve(m.fixed, "#a43924", Vector3(-2.185, 10.731, -0.946), Vector3(-2.185, 10.731, -1.871), 0.352, 0.788)
	m.pipe(m.fixed, "navy", Vector3(-2.185, 10.731, -1.6725), Vector3(-2.185, 10.731, -1.5855), 0.68, 12)
	m.sleeve(m.fixed, "cream", Vector3(-2.185, 10.731, -1.824), Vector3(-2.185, 10.731, -1.955), 0.768, 0.8)
	m.box(m.fixed, "steel", Vector3(-2.379, 10.731, -1.719), Vector3(0.056, 1.36, 0.077))
	m.box(m.fixed, "steel", Vector3(-1.991, 10.731, -1.719), Vector3(0.056, 1.36, 0.077))
	m.pipe(m.fixed, "steel", Vector3(-0.731, 8.74, -0.572), Vector3(-2.185, 8.74, -0.493), 0.089, 6)
	m.pipe(m.future, "cream", Vector3(-2.185, 8.653, -0.36), Vector3(-2.185, 8.815, -0.36), 0.456, 12)
	m.pipe(m.fixed, "steel", Vector3(0.642, 7.555, -0.36), Vector3(1.877, 7.555, -0.36), 0.38, 10)
	m.pipe(m.fixed, "#297677", Vector3(1.643, 7.48, -0.36), Vector3(2.185, 8.014, -0.36), 0.396, 10)
	m.pipe(m.fixed, "#297677", Vector3(2.185, 7.908, -0.36), Vector3(2.185, 11.449, -0.36), 0.391, 12)
	m.pipe(m.fixed, "cream", Vector3(2.185, 10.661, -0.36), Vector3(2.185, 11.007, -0.36), 0.428, 12)
	m.pipe(m.fixed, "steel", Vector3(2.185, 11.278, -0.343), Vector3(2.185, 11.635, -0.773), 0.409, 12)
	m.pipe(m.fixed, "dark", Vector3(2.185, 11.635, -1.199), Vector3(2.185, 11.635, -0.665), 0.378, 12)
	m.sleeve(m.fixed, "#a43924", Vector3(2.185, 11.635, -0.946), Vector3(2.185, 11.635, -1.871), 0.352, 0.788)
	m.pipe(m.fixed, "navy", Vector3(2.185, 11.635, -1.6725), Vector3(2.185, 11.635, -1.5855), 0.68, 12)
	m.sleeve(m.fixed, "cream", Vector3(2.185, 11.635, -1.824), Vector3(2.185, 11.635, -1.955), 0.768, 0.8)
	m.box(m.fixed, "steel", Vector3(1.991, 11.635, -1.719), Vector3(0.056, 1.36, 0.077))
	m.box(m.fixed, "steel", Vector3(2.379, 11.635, -1.719), Vector3(0.056, 1.36, 0.077))
	m.pipe(m.fixed, "steel", Vector3(0.731, 8.74, -0.572), Vector3(2.185, 8.74, -0.493), 0.089, 6)
	m.pipe(m.future, "cream", Vector3(2.185, 8.653, -0.36), Vector3(2.185, 8.815, -0.36), 0.456, 12)
	m.box(m.ruin, "#874c34", Vector3(2.184, 9.416, -0.731), Vector3(0.287, 0.696, 0.09), Vector3(0, 0, -9))
	m.pipe(m.awake, "ledger", Vector3(-1.91, 9.36, -0.551), Vector3(1.91, 9.36, -0.551), 0.082, 6)
	m.pipe(m.awake, "lamp_warm", Vector3(0, 9.113, -1.826), Vector3(0, 9.113, -1.716), 0.161)
	m.pipe(m.fixed, "dark", Vector3(0, 9.113, -1.745), Vector3(0, 9.113, -1.527), 0.268, 10)


## Far Crane. A fly jib and a light secondary hoist reach past the main block for supply boats.
static func _far_rig(m: Mount) -> void:
	m.box(m.fixed, "navy", Vector3(-12, 16.11, -7), Vector3(1.44, 1.25, 1.14), Vector3(0, -30, 0))
	m.pipe(m.fixed, "ledger", Vector3(-12, 16, -7.321), Vector3(-18.42, 17.56, -11.015), 0.113, 6)
	m.pipe(m.fixed, "ledger", Vector3(-12, 16, -6.679), Vector3(-18.42, 17.56, -10.565), 0.113, 6)
	m.pipe(m.fixed, "orange", Vector3(-11.8076, 16.8194, -6.8864), Vector3(-18.42, 17.975, -10.79), 0.104)
	m.pipe(m.fixed, "steel", Vector3(-12, 16, -7.321), Vector3(-13.284, 17.0774, -7.758), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-12, 16, -6.679), Vector3(-13.284, 17.0774, -7.758), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-13.284, 16.312, -8.0598), Vector3(-14.568, 17.3018, -8.516), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-13.284, 16.312, -7.4562), Vector3(-14.568, 17.3018, -8.516), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-14.568, 16.624, -8.7986), Vector3(-15.852, 17.5262, -9.274), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-14.568, 16.624, -8.2334), Vector3(-15.852, 17.5262, -9.274), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-15.852, 16.936, -9.5374), Vector3(-17.136, 17.7506, -10.032), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-15.852, 16.936, -9.0106), Vector3(-17.136, 17.7506, -10.032), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-17.136, 17.248, -10.2762), Vector3(-18.42, 17.975, -10.79), 0.065, 5)
	m.pipe(m.fixed, "steel", Vector3(-17.136, 17.248, -9.7878), Vector3(-18.42, 17.975, -10.79), 0.065, 5)
	m.pipe(m.fixed, "navy", Vector3(-12, 16, -7), Vector3(-11.3452, 18.7889, -6.6134), 0.153)
	m.pipe(m.fixed, "steel", Vector3(-11.3452, 18.7889, -6.6134), Vector3(-18.1632, 17.9936, -10.6384), 0.044, 5)
	m.pipe(m.fixed, "steel", Vector3(-11.3452, 18.7889, -6.6134), Vector3(-7.6403, 12.5649, -4.4309), 0.047, 5)
	m.pipe(m.fixed, "orange", Vector3(-18.42, 17.806, -11.151), Vector3(-18.42, 17.806, -10.429), 0.556, 12)
	m.pipe(m.fixed, "dark", Vector3(-18.42, 17.806, -11.21), Vector3(-18.42, 17.806, -10.37), 0.351, 12)
	m.pipe(m.fixed, "dark", Vector3(-18.62, 9.28, -10.79), Vector3(-18.62, 17.776, -10.79), 0.043, 5)
	m.pipe(m.fixed, "dark", Vector3(-18.17, 9.28, -10.79), Vector3(-18.17, 17.776, -10.79), 0.043, 5)
	m.box(m.fixed, "ledger", Vector3(-18.395, 9.251, -10.79), Vector3(0.788, 0.922, 0.582))
	m.box(m.fixed, "hazard", Vector3(-18.395, 9.251, -10.492), Vector3(0.772, 0.396, 0.066))
	m.pipe(m.fixed, "steel", Vector3(-18.395, 8.469, -10.79), Vector3(-18.395, 8.851, -10.79), 0.114, 6)
	m.pipe(m.fixed, "navy", Vector3(-18.395, 8.355, -10.932), Vector3(-18.395, 8.355, -10.648), 0.27, 10)
	m.pipe(m.ruin, "rope", Vector3(-14.7478, 17.3177, -8.6221), Vector3(-15.2678, 15.186, -8.6291), 0.071, 5)
	m.pipe(m.awake, "lamp_red", Vector3(-18.42, 17.806, -10.438), Vector3(-18.42, 17.806, -10.292), 0.144, 10)
	m.box(m.future, "cream", Vector3(-12, 16.554, -7), Vector3(1.49, 0.282, 1.193), Vector3(0, -30, 0))
