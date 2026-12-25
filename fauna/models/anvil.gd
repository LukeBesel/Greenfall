extends RefCounted
## Anvil's own animal meshes, sculpted in Blender (art/models/fauna/build_anvil.py). The goat and its kid are
## skinned (art/models/fauna/anvil_goat.glb, build_anvil_goat.py) and not in this list. The lizard with
## markings is built here, in code.

const M = preload("res://fauna/fauna_mesh.gd")

const IDS: Array[String] = ["kestrel", "kestrel_fly", "jackdaw", "jackdaw_fly", "works_bat", "lantern_moth", "anvil_hare"]
## Built as the planet loads, a few milliseconds each; not in art/models/fauna/built_anvil.res.
const LATE: Array[String] = ["lizard_marked"]


static func build(id: String) -> Mesh:
	return marked_lizard() if id == "lizard_marked" else null  # the others: art/models/fauna/<id>_parts.glb


# --- The sand lizard as it looks on Anvil -----------------------------------------------------------
# The shared one (FaunaModels.lizard) is one plain skin colour. Here it has slag-black saddles down its back,
# each with a rust-red edge, a ringed tail that ends in rust, a black stripe through the eye, a row of pale
# flecks along its side and a pale belly. Same size and same moving parts. The colours are strong on paper:
# the animals' shader takes out nearly half of their saturation and darkens this species (coat_gain).

const SLAG := Color(0.13, 0.12, 0.13, 0.0)  # alpha: how much of the animal's own coat colour lies over it
const RUST := Color(0.86, 0.32, 0.07, 0.0)
const ASH := Color(0.74, 0.68, 0.62, 0.35)
const FLECK := Color(0.97, 0.9, 0.74, 0.0)
const PALE := Color(0.88, 0.8, 0.66, 0.0)
const THROAT := Color(0.92, 0.55, 0.28, 0.0)
const SEGS: int = 12


static func marked_lizard() -> Mesh:
	var b := FaunaMesh.new()
	b.vary = 0.05
	# Body: shoulders and hips a little narrower than the middle.
	var body: Array = []
	for i: int in 25:
		var t: float = i / 24.0
		var full: float = 0.52 + 0.48 * pow(sin(PI * clampf(0.08 + 0.86 * t, 0.0, 1.0)), 0.8)
		body.append([Vector3(0, 0.034, lerpf(-0.078, 0.09, t)), 0.036 * full, 0.021 * full])
	b.loft(_closed(body), SEGS, _back)
	for x: float in [-1.0, 1.0]:
		b.rig(M.LEG_FL if x < 0.0 else M.LEG_FR, Vector3(0.025 * x, 0.03, -0.05))
		_leg(b, Vector3(0.025 * x, 0.03, -0.05), Vector3(0.06 * x, 0.025, -0.06), Vector3(0.07 * x, 0.004, -0.085), 0.009)
		b.rig(M.LEG_BL if x < 0.0 else M.LEG_BR, Vector3(0.025 * x, 0.03, 0.05))
		_leg(b, Vector3(0.025 * x, 0.03, 0.05), Vector3(0.065 * x, 0.025, 0.06), Vector3(0.075 * x, 0.004, 0.04), 0.01)
	b.rig(M.TAIL, Vector3(0, 0.03, 0.075))
	var tail: Array = []
	for i: int in 30:
		var t: float = i / 29.0
		var r: float = lerpf(0.0175, 0.002, pow(t, 0.75))
		tail.append([Vector3(0.012 * sin(t * TAU) * t, lerpf(0.032, 0.006, pow(t, 0.7)), lerpf(0.078, 0.32, t)), r, r * 0.9])
	b.loft(_closed(tail), 8, _tail)
	b.rig(M.HEAD, Vector3(0, 0.035, -0.07))
	var head: Array = []
	for one: Vector3 in [Vector3(-0.148, 0.005, 0.004), Vector3(-0.144, 0.012, 0.009), Vector3(-0.135, 0.017, 0.013), Vector3(-0.124, 0.022, 0.016),
			Vector3(-0.112, 0.0255, 0.018), Vector3(-0.1, 0.027, 0.0185), Vector3(-0.088, 0.0255, 0.018), Vector3(-0.076, 0.022, 0.0165), Vector3(-0.064, 0.019, 0.014)]:
		head.append([Vector3(0, 0.0385, one.x), one.y, one.z])
	b.loft(_closed(head), SEGS, _head)
	for x: float in [-1.0, 1.0]:
		b.eye(Vector3(0.0205 * x, 0.0465, -0.116), Vector3(0.0062, 0.0062, 0.0045), -62.0 * x, Color(0.8, 0.5, 0.14), true)
	return b.commit()


## With a last tiny ring at each end, so that no one looks into it.
static func _closed(rings: Array) -> Array:
	var a: Vector3 = rings[0][0]
	var z: Vector3 = rings[-1][0]
	return [[a - Vector3(0, 0, 0.002), 0.0004, 0.0004]] + rings + [[z + Vector3(0, 0, 0.002), 0.0004, 0.0004]]


static func _leg(b: FaunaMesh, hip: Vector3, knee: Vector3, foot: Vector3, r: float) -> void:
	b.limb(hip, knee, r, 0.007, ASH, ASH.a, 6)
	b.limb(knee, foot, 0.007, 0.005, SLAG, 0.0, 6)
	b.ell(knee, Vector3.ONE * 0.0078, RUST, 0.0, Vector3.ZERO, 6, 4)


## Five rings to a saddle: two black, one rust, two of the plain skin; lower down the sides it lies further
## back, so from above each one is an arrow.
static func _back(ring: int, up: float, side: float) -> Color:
	if up < -0.3:
		return PALE
	var k: int = posmod(ring - roundi(absf(side) * 1.4), 5)
	if up < 0.3:  # along the side
		return SLAG if k < 2 else (RUST if k == 2 else FLECK if k == 3 else ASH)
	return SLAG if k < 2 else (RUST if k == 2 else ASH)


static func _tail(ring: int, up: float, _side: float) -> Color:
	if ring >= 26:
		return RUST
	if up < -0.6 and ring < 14:
		return PALE
	var k: int = ring % 4
	return SLAG if k < 2 else (RUST if k == 2 else ASH)


static func _head(ring: int, up: float, side: float) -> Color:
	if up < -0.3:
		return THROAT
	if up < 0.4 and ring >= 3:  # through the eye and on to the neck
		return SLAG
	if ring < 3:
		return RUST
	return SLAG if ring in [6, 9] and absf(side) < 0.6 else ASH
