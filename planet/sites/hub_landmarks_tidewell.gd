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


## Pan Light. Salt dries in three shallow pans. A patinated riser feeds them from below.
static func _saltpan_landing(m: Mount) -> void:
	m.pipe(m.fixed, "dark", Vector3(0, 11.78, 0), Vector3(0, 12.13, 0), 0.828, 15)
	m.pipe(m.fixed, "dark", Vector3(0, 7.55, 0), Vector3(0, 7.91, 0), 0.92, 15)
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
