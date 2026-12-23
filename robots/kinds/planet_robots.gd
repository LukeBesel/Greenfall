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
static var _ear_cache: Dictionary = {}

## Expressions: the eyes carry the mood (the owner's sheet). Same eye MeshInstances, the mesh
## swapped: open (the crescents), happy (^ ^ arcs after a nod: a job done, a hello), focus
## (narrower, lower crescents at work), sleepy (low flat arcs, lids half down, at rest).
const EXPRESSIONS: Array[String] = ["open", "happy", "focus", "sleepy"]
const HAPPY_S: float = 1.2      # how long a nod's happy eyes stay (RobotVisual.nod sets _happy_t)
const GLAD_M: float = 3.0       # someone this close turns up: now and then a glad look
const SWITCH_S: float = 0.3     # least time between two changes (happy may always cut in)
const SWAP_BLINK_S: float = 0.16  # the blink a change rides on
const REST_LID: float = 0.42    # RobotVisual's own lid squash at rest (animate(): lerp 1 -> 0.42)
const LOOK_YAW: float = 0.09    # the eyes turn this share of the head's yaw further, so they "look"
const LOOK_PITCH: float = 0.06
const LOOK_MAX: float = 0.09    # radians: a few mm on the visor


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
	var eyes: Array[MeshInstance3D] = []
	for s: float in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = _arc(w * 0.11, w * 0.03, 285.0)
		e.material_override = v._eye_mat
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e.position = Vector3(s * w * 0.205, 0, -w * 0.478)
		e.rotation_degrees = Vector3(0, -s * 22.0, 67.5 if s > 0.0 else -172.5)
		v._eye.add_child(e)
		# Every expression's shape for this eye, built once per head size (see express()).
		var shapes: Dictionary = {"open": e.mesh}
		for ex: String in EXPRESSIONS:
			if ex != "open":
				shapes[ex] = _eye_mesh(w, s, ex)
		e.set_meta("shapes", shapes)
		e.set_meta("roll", e.rotation.z)  # the open crescent's own roll; the other shapes stand upright
		eyes.append(e)
	v.set_meta("face_eyes", eyes)
	v.set_meta("face_expr", "open")
	v.set_meta("face_since", 9.0)
	v.set_meta("face_lock", 0.0)
	v.set_meta("face_w", w)
	# Bolt and Pixel greet the player with arches, including on a still
	# Locker turntable. They keep the job's focus, sleep and blink states.
	var idle := "happy" if v.theme_id in ["bolt", "pixel"] else "open"
	v.set_meta("face_idle", idle)
	if idle != "open":
		express(v, idle)
	# Fixed ear guards and their rim lights share one surface apiece. Only the eyes move
	# separately. Even the busiest crane rigs can wear a fitting without another draw.
	var ring_mat: StandardMaterial3D = v._glow(eye_col, energy * 0.45)
	if not _ear_cache.has(w):
		var disc := ProcMesh.cyl(w * 0.2, w * 0.22, w * 0.1, 16)
		disc.rings = 0
		var ring := _arc(w * 0.13, w * 0.016, 360.0)
		var guards: Array = []
		var rims: Array = []
		for s2: float in [-1.0, 1.0]:
			guards.append(ProcMesh.part(disc, ProcMesh.xf(Vector3(s2 * w * 0.47, -w * 0.02, w * 0.02), Vector3(0, 0, 90))))
			rims.append(ProcMesh.part(ring, ProcMesh.xf(Vector3(s2 * w * 0.525, -w * 0.02, w * 0.02), Vector3(0, 90, 0))))
		_ear_cache[w] = [ProcMesh.merge(guards), ProcMesh.merge(rims)]
	v._mi(head, _ear_cache[w][0], trim, Vector3.ZERO).name = "EarGuards"
	v._mi(head, _ear_cache[w][1], ring_mat, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


# --- Expressions -------------------------------------------------------------------------------

## Shows expression `ex` (one of EXPRESSIONS) on v's family face: swaps the eye meshes. `hold` > 0
## keeps it for that many seconds against the automatic choice (feel()). Returns false when v has
## no family face (nothing changes) or `ex` is unknown.
static func express(v: RobotVisual, ex: String, hold: float = 0.0) -> bool:
	var eyes: Array = _face_eyes(v)
	if eyes.is_empty() or not EXPRESSIONS.has(ex):
		return false
	for e: MeshInstance3D in eyes:
		var shapes: Dictionary = e.get_meta("shapes", {})
		if shapes.has(ex):
			e.mesh = shapes[ex]
			e.rotation.z = float(e.get_meta("roll", 0.0)) if ex == "open" else 0.0
	v.set_meta("face_expr", ex)
	v.set_meta("face_since", 0.0)
	if hold > 0.0:
		v.set_meta("face_lock", hold)
	return true


## The eyes' shapes at another detail: `mids` holds the middle meshes ({}: back to the full ones). The
## expression, blink and gaze stay as they are.
static func eye_detail(v: RobotVisual, mids: Dictionary) -> void:
	var w: String = "%04d" % roundi(float(v.get_meta("face_w", 0.0)) * 1000.0)
	for e: MeshInstance3D in _face_eyes(v):
		if not e.has_meta("shapes_full"):
			e.set_meta("shapes_full", e.get_meta("shapes"))
		var shapes: Dictionary = e.get_meta("shapes_full")
		if mids.has("eye_%s_open" % w):  # the later planets' robots have no lighter eyes yet
			shapes = {}
			for ex: String in EXPRESSIONS:
				shapes[ex] = mids["eye_%s_%s" % [w, ex] + ("" if ex == "open" else ("_l" if e.position.x < 0.0 else "_r"))]
		e.set_meta("shapes", shapes)
		e.mesh = shapes[expression(v)]


## The expression v's face shows now ("" without the family face).
static func expression(v: RobotVisual) -> String:
	return str(v.get_meta("face_expr", "open")) if not _face_eyes(v).is_empty() else ""


## Called at the end of RobotVisual.animate() every frame for a robot with the family face: picks
## the expression from the robot's own state (a nod's happy timer, rest, work), blinks into it and
## lets the eyes lead the head's looks a little.
static func feel(v: RobotVisual, working: bool, delta: float) -> void:
	var eyes: Array = _face_eyes(v)
	if eyes.is_empty():
		return
	v._happy_t = maxf(0.0, v._happy_t - delta)
	# Someone close turns up (Lumi, or a crewmate it looks at): every third time a glad look.
	var att: bool = v.attend != Vector3.ZERO
	if att and not bool(v.get_meta("face_att", false)) and v.is_inside_tree() and v.global_position.distance_to(v.attend) < GLAD_M:
		var n: int = int(v.get_meta("face_hellos", 0)) + 1
		v.set_meta("face_hellos", n)
		if n % 3 == 1:
			v._happy_t = maxf(v._happy_t, HAPPY_S)
	v.set_meta("face_att", att)
	var cur: String = str(v.get_meta("face_expr", "open"))
	var since: float = float(v.get_meta("face_since", 9.0)) + delta
	v.set_meta("face_since", since)
	var lock: float = float(v.get_meta("face_lock", 0.0))
	if lock > 0.0:
		v.set_meta("face_lock", maxf(0.0, lock - delta))
	else:
		var want := "focus" if working else str(v.get_meta("face_idle", "open"))
		if v._happy_t > 0.0:
			want = "happy"
		elif v._rest > 0.5:
			want = "sleepy"
		if want != cur and (since >= SWITCH_S or want == "happy") and express(v, want):
			cur = want
			v.set_meta("face_blink", SWAP_BLINK_S)
	var eye: Node3D = (eyes[0] as Node3D).get_parent() as Node3D
	# A change rides on a quick blink: the lids drop and open on the new shape (no hard pop).
	# feel() runs after RobotVisual's own blink, so this only ever closes the lids further.
	var bl: float = float(v.get_meta("face_blink", 0.0))
	if bl > 0.0:
		bl = maxf(0.0, bl - delta)
		v.set_meta("face_blink", bl)
		eye.scale.y = minf(eye.scale.y, lerpf(1.0, 0.12, bl / SWAP_BLINK_S))
	# RobotVisual squashes the eye node at rest (half-shut lids); the sleepy shape draws its own
	# lids, so its meshes undo that squash. Blinks still close it.
	var lid: float = 1.0 / lerpf(1.0, REST_LID, clampf(v._rest, 0.0, 1.0)) if cur == "sleepy" else 1.0
	for e: MeshInstance3D in eyes:
		e.scale.y = lid
	# The eyes look: they turn a little further than the head, so a glance reads from afar.
	var pitch: float = v._head.rotation.x if is_instance_valid(v._head) else 0.0
	var k: float = clampf(delta * 10.0, 0.0, 1.0)
	eye.rotation.y = lerpf(eye.rotation.y, clampf(v._head_yaw * LOOK_YAW, -LOOK_MAX, LOOK_MAX), k)
	eye.rotation.x = lerpf(eye.rotation.x, clampf(pitch * LOOK_PITCH, -LOOK_MAX * 0.5, LOOK_MAX * 0.5), k)


## v's face eyes, or [] (no family face, or v was rebuilt without one: the stale list is dropped).
static func _face_eyes(v: RobotVisual) -> Array:
	if not v.has_meta("face_eyes"):
		return []
	var eyes: Array = v.get_meta("face_eyes")
	for e: Variant in eyes:
		if not is_instance_valid(e) or not v.is_ancestor_of(e as Node):
			v.remove_meta("face_eyes")
			return []
	return eyes


## One eye's shape for expression `ex`: strokes drawn in the face plane (units of head width, x
## away from the nose, y up), mirrored for the left eye (s < 0). express() stands the eye upright
## (no roll) for these, so the sleepy lid scale in feel() is a true vertical.
static func _eye_mesh(w: float, s: float, ex: String) -> ArrayMesh:
	var key: String = "eye|%s|%.4f|%d" % [ex, w, int(s)]
	if _arc_cache.has(key):
		return _arc_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stroke: Dictionary in _eye_strokes(ex):
		var pts := PackedVector2Array()
		for p: Vector2 in stroke["pts"]:
			pts.append(Vector2(p.x * s, p.y) * w)
		_tube(st, pts, float(stroke["t"]) * w, bool(stroke.get("closed", false)))
	var mesh: ArrayMesh = st.commit()
	_arc_cache[key] = mesh
	return mesh


## The strokes of each expression (the open crescent is _arc(0.11, 0.03, 285) turned 67.5 deg:
## radius 0.11 w, tube 0.03 w, the gap at the outer top).
static func _eye_strokes(ex: String) -> Array:
	match ex:
		"happy":  # ^ : an arch, the gap at the bottom, sitting a little high and glad
			return [{"pts": _ell(12.0, 168.0, 0.11, 1.0, 1.05, Vector2(0.0, -0.04)), "t": 0.036}]
		"focus":  # the crescent, narrower and lower: eyes on the job
			return [{"pts": _ell(67.5, 352.5, 0.105, 0.94, 0.7, Vector2(0.0, -0.028)), "t": 0.03}]
		"sleepy":  # low flat arcs: lids half down
			return [{"pts": _ell(198.0, 342.0, 0.118, 1.0, 0.4, Vector2(0.0, -0.02)), "t": 0.032}]
	return []


## Points along an elliptic arc from `a0` to `a1` degrees (counter-clockwise), radius `r` scaled by
## (sx, sy), centred at `off`.
static func _ell(a0: float, a1: float, r: float, sx: float, sy: float, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = maxi(6, int(absf(a1 - a0) / 12.0))
	for i: int in n + 1:
		var a: float = deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		out.append(off + Vector2(cos(a) * r * sx, sin(a) * r * sy))
	return out


## A round glowing tube (radius `t`) along the polyline `pts` in the XY plane, bulging toward -Z
## like _arc's; mitred at the joints, round-capped at open ends.
static func _tube(st: SurfaceTool, pts: PackedVector2Array, t: float, closed: bool) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var m: int = 6
	var verts: Array[Vector3] = []
	var norms: Array[Vector3] = []
	for i: int in n:
		var has_in: bool = i > 0 or closed
		var has_out: bool = i < n - 1 or closed
		var tin: Vector2 = (pts[i] - pts[(i - 1 + n) % n]).normalized() if has_in else Vector2.ZERO
		var tout: Vector2 = (pts[(i + 1) % n] - pts[i]).normalized() if has_out else Vector2.ZERO
		var tan: Vector2 = (tin + tout).normalized()
		if tan == Vector2.ZERO:
			tan = tout if has_out else tin
		var nrm := Vector2(tan.y, -tan.x)
		var miter: float = 1.0
		if has_in and has_out:
			miter = 1.0 / maxf(0.6, nrm.dot(Vector2(tin.y, -tin.x)))
		var n3 := Vector3(nrm.x, nrm.y, 0.0)
		var c := Vector3(pts[i].x, pts[i].y, 0.0)
		for j: int in m:
			var b: float = TAU * float(j) / float(m)
			norms.append((n3 * cos(b) + Vector3(0, 0, -1) * sin(b)).normalized())
			verts.append(c + (n3 * cos(b) * miter + Vector3(0, 0, -1) * sin(b)) * t)
	var segs: int = n if closed else n - 1
	for i: int in segs:
		var i1: int = (i + 1) % n
		for j: int in m:
			var a0: int = i * m + j
			var a1: int = i * m + (j + 1) % m
			var b0: int = i1 * m + j
			var b1: int = i1 * m + (j + 1) % m
			for k: int in [a0, b0, a1, a1, b0, b1]:
				st.set_normal(norms[k])
				st.add_vertex(verts[k])
	if closed:
		return
	# Caps: wound like the side quads (the sign of a side triangle's face normal against its
	# vertex normal), facing out along the tube.
	var conv: float = signf((verts[m] - verts[0]).cross(verts[1] - verts[0]).dot(norms[0]))
	for end: int in [0, n - 1]:
		var out: Vector3 = Vector3(pts[1].x - pts[0].x, pts[1].y - pts[0].y, 0.0) * -1.0 if end == 0 else Vector3(pts[n - 1].x - pts[n - 2].x, pts[n - 1].y - pts[n - 2].y, 0.0)
		out = out.normalized()
		var cen := Vector3.ZERO
		for j: int in m:
			cen += verts[end * m + j]
		cen /= float(m)
		cen += out * t * 0.5  # a low dome, not a flat end
		for j: int in m:
			var p0: Vector3 = verts[end * m + j]
			var p1: Vector3 = verts[end * m + (j + 1) % m]
			var tri: Array[Vector3] = [cen, p0, p1]
			if signf((p0 - cen).cross(p1 - cen).dot(out)) != conv:
				tri = [cen, p1, p0]
			for q: Vector3 in tri:
				st.set_normal((q - cen + out * t * 0.5).normalized() if q != cen else out)
				st.add_vertex(q)
