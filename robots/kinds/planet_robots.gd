class_name PlanetRobots
extends RefCounted
## [planets] Robots made for one planet each, and the Keeper that stays behind on a planet the
## player has left. Verdance's crew (Scoopie, Haul Bug, Skimmer...) is built from the Blender
## parts in RobotVisual; these are procedural bodies, one script each under robots/kinds/, in the
## same family: a pale shell, the type's own accent, dark mechanics, a visor with two eyes, a
## glow ring that lights the ground under it.
##
## A body script is a RefCounted with
##   static func build(v: RobotVisual) -> void            builds under v._body for v.look
##   static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void
## build() uses RobotVisual's helpers (_mi, _node, _rod, _wheel, _hero-like materials) and fills
## the nodes RobotVisual's generic animate() already moves: _wheels (spin), _head (glance),
## _eye (blink), _arm (work swing), _floaters, _rings. Its own animate() adds the type's signature
## motion (a drum turning, a blade lowering, a grab opening) on top.
##
## Which planet builds which type: data/robots.json "planet". On every other planet the workbench
## leaves the type out, unless robots of it are already in the fleet.

const BODIES: Dictionary = {
	"frost_plow": "res://robots/kinds/frost_plow.gd",
	"sand_sifter": "res://robots/kinds/sand_sifter.gd",
	"dredger": "res://robots/kinds/dredger.gd",
	"scrap_cutter": "res://robots/kinds/scrap_cutter.gd",
	"keeper": "res://robots/kinds/keeper.gd",
	# Verdance types rebuilt in the family look: when the script exists it replaces RobotVisual's own body.
	"skimmer": "res://robots/kinds/skimmer.gd",
}

## Types whose body floats on water (bobs, holds its height): RobotVisual.floats.
const FLOATS: Array[String] = ["dredger"]

## The robot that stays behind. Not a workbench type: progression posts one at each base of a
## planet the player leaves (see docs/ROBOTS_LATER_PLANETS.md).
const KEEPER := "keeper"

static var _cache: Dictionary = {}


## The body script for `type_id`, or null when RobotVisual's own models build it.
static func body(type_id: String) -> Script:
	if not BODIES.has(type_id):
		return null
	if not _cache.has(type_id):
		var path: String = BODIES[type_id]
		_cache[type_id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[type_id]


static func floats(type_id: String) -> bool:
	return type_id in FLOATS


## The planet a type is made for ("" = every planet).
static func planet_of(type_id: String) -> String:
	return str(Economy.robots.get(type_id, {}).get("planet", ""))


## Every workbench type made for `planet_id`.
static func types_for(planet_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in Economy.robot_order:
		if planet_of(id) == planet_id:
			out.append(id)
	return out


## The planet the player stands on (Verdance before any globe is up).
static func here() -> String:
	return PlanetCfg.current if PlanetCfg.current != "" else "verdance"


## May the workbench here offer `type_id`? Types without a planet: always. A planet's own type:
## on that planet, or anywhere once robots of it are in the fleet (`owned` > 0).
static func allowed_here(type_id: String, owned: int = 0, planet_id: String = "") -> bool:
	var p: String = planet_of(type_id)
	if p == "" or owned > 0:
		return true
	return p == (planet_id if planet_id != "" else here())


# --- The family face -------------------------------------------------------------------------
## Lucas's robot look (8 Dec, /mnt/project-files/style/vibe_robots.png): a chunky round head, a big
## dark glass visor, two glowing crescent eyes in the robot's own colour, ear discs with a thin
## lit ring. Every later-planet robot wears this face so the crew reads as characters, not vehicles.

static var _arc_cache: Dictionary = {}


## Builds the head at `at` under `parent` (head width `w` m; it faces -Z) and wires v._head, v._eye
## and v._eye_mat so RobotVisual's animate() glances and blinks it. `shell` paints the head;
## `trim` the ear discs. opts: "antenna" (bool, default true), "tip" (Material for the antenna tip),
## "squash" (head height / width, default 0.8), "energy" (eye glow, default 2.8).
## Returns the head node.
static func face(v: RobotVisual, parent: Node3D, at: Vector3, w: float, shell: Material, trim: Material, eye_col: Color, opts: Dictionary = {}) -> Node3D:
	var squash: float = float(opts.get("squash", 0.8))
	var head: Node3D = v._node(parent, at)
	v._head = head
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 22
	sph.rings = 11
	v._mi(head, sph, shell, Vector3.ZERO, Vector3.ZERO, Vector3(w, w * squash, w * 0.86))
	# The visor: dark glass bulging out of the front.
	var vis_mat: StandardMaterial3D = Mats.glass(Color(0.012, 0.016, 0.022, 1.0), 0.06)
	vis_mat.clearcoat_enabled = true
	vis_mat.clearcoat = 1.0
	vis_mat.clearcoat_roughness = 0.05
	vis_mat.metallic_specular = 0.9
	v._mi(head, sph, vis_mat, Vector3(0, -w * 0.015, -w * 0.2), Vector3.ZERO, Vector3(w * 0.92, w * squash * 0.76, w * 0.62))
	# Eyes: two crescents on the glass, the gap toward the outer top (a friendly look).
	var energy: float = float(opts.get("energy", 1.5)) * (0.75 if v.look == "salvage" else 1.0)
	v._eye_mat = v._glow(eye_col, energy)
	v._eye = v._node(head, Vector3(0, w * 0.02, 0))
	for s: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = _arc(w * 0.11, w * 0.03, 285.0)
		e.material_override = v._eye_mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = Vector3(s * w * 0.205, 0, -w * 0.478)
		e.rotation_degrees = Vector3(0, -s * 22.0, 67.5 if s > 0.0 else -172.5)
		v._eye.add_child(e)
	# Ear discs with a thin lit ring, dimmer than the eyes.
	var ring_mat: StandardMaterial3D = v._glow(eye_col, energy * 0.45)
	var disc := CylinderMesh.new()
	disc.top_radius = w * 0.2
	disc.bottom_radius = w * 0.22
	disc.height = w * 0.1
	disc.radial_segments = 16
	for s2: float in [-1.0, 1.0]:
		v._mi(head, disc, trim, Vector3(s2 * w * 0.47, -w * 0.02, w * 0.02), Vector3(0, 0, 90))
		var r := MeshInstance3D.new()
		r.mesh = _arc(w * 0.13, w * 0.016, 360.0)
		r.material_override = ring_mat
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.position = Vector3(s2 * w * 0.525, -w * 0.02, w * 0.02)
		r.rotation_degrees = Vector3(0, 90, 0)
		head.add_child(r)
	if bool(opts.get("antenna", true)):
		var dark: Material = Mats.metal("dark_steel")
		var base := Vector3(w * 0.16, w * squash * 0.46, w * 0.08)
		var tip := base + Vector3(w * 0.1, w * 0.34, w * 0.12)
		v._rod(head, base, tip, w * 0.018, dark)
		var tm: Material = opts.get("tip", trim)
		var cap := CapsuleMesh.new()
		cap.radius = w * 0.035
		cap.height = w * 0.16
		cap.radial_segments = 8
		cap.rings = 2
		v._mi(head, cap, tm, tip + Vector3(w * 0.04, 0, w * 0.03), Vector3(0, 0, -70))
	return head


## A glowing arc (a torus segment) in the XY plane, facing -Z: radius `r`, tube `t`, `deg` degrees
## starting at angle 0 (+X) counter-clockwise.
static func _arc(r: float, t: float, deg: float) -> ArrayMesh:
	var key: String = "%.4f|%.4f|%.1f" % [r, t, deg]
	if _arc_cache.has(key):
		return _arc_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = maxi(6, int(deg / 17.0))
	var m: int = 6
	var closed: bool = deg >= 359.0
	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	for i: int in n + 1:
		var a: float = deg_to_rad(deg) * float(i) / float(n)
		var c := Vector3(cos(a), sin(a), 0.0)
		for j: int in m:
			var b: float = TAU * float(j) / float(m)
			var nn: Vector3 = c * cos(b) + Vector3(0, 0, -1) * sin(b)
			verts.append(c * r + nn * t)
			norms.append(nn)
	for i: int in n:
		for j: int in m:
			var a0: int = i * m + j
			var a1: int = i * m + (j + 1) % m
			var b0: int = (i + 1) * m + j
			var b1: int = (i + 1) * m + (j + 1) % m
			for k: int in [a0, b0, a1, a1, b0, b1]:
				st.set_normal(norms[k])
				st.add_vertex(verts[k])
	if not closed:  # round the two ends with small caps
		for e: int in [0, n]:
			var cen := Vector3.ZERO
			for j: int in m:
				cen += verts[e * m + j]
			cen /= float(m)
			for j: int in m:
				for k2: Vector3 in [cen, verts[e * m + j], verts[e * m + (j + 1) % m]]:
					st.set_normal((k2 - cen).normalized() if k2 != cen else Vector3(0, 0, -1))
					st.add_vertex(k2)
	var mesh: ArrayMesh = st.commit()
	_arc_cache[key] = mesh
	return mesh
