class_name HubLandmarks
extends RefCounted
## [v6yard] The hubs' landmarks as art-kit models (docs/ART_KIT.md): chunky, bevelled, one draw
## call per material, automatic LODs, three states. One big readable gesture each, so a small child
## can say what it is: a tank on legs (water), a fan on a tower (wind), a portal with a hook
## (lifting), a mast with dishes (signal), a wheel with gondolas (fair), a tall chimney with tanks
## (fuel); and for the extra hubs a tower crane with a turning jib, the last bus at its stop, and a
## lighthouse. Every landmark has the same little console in front: that is where Lumi wakes it.
##
## Sizes, colours and spin speeds are data: data/landmarks.json, per kind and per planet
## (docs/ADJUSTING.md, "Yard machines and landmarks").
##
##   HubLandmarks.has(kind)                       a kit model exists for this StreetDressing kind
##   HubLandmarks.create(kind, level, seed, planet) -> HubLandmarkNode (origin on the ground, front +Z)
##   HubLandmarks.data_for(kind, state, seed, planet) -> Data (cached mesh, lights, top, solids, spin)
##   HubLandmarks.warm(kind, state, seed, planet)   the geometry a frame ahead of data_for (half the work each)
##   HubLandmarks.foot(kind, planet)              clear radius the model needs (metres)
## States follow the hub's level (data "states"): 1 broken and dark, 2 repaired and lit, 3+ restored.

const DATA: String = "res://data/landmarks.json"
const KINDS: Array[String] = ["water_tower", "windpump", "crane", "radio_mast", "ferris_wheel", "smokestack", "tower_crane", "old_bus", "lighthouse"]

static var _cfg: Dictionary = {}


## What a built landmark is: geometry and everything the scene needs to stand it up.
class Data:
	extends Resource
	var mesh: ArrayMesh
	var tris: int = 0
	var lights: Array[Dictionary] = []
	var top := Vector3.ZERO          # where the hub's beacon stands
	var solids: Array = []           # [centre, size] boxes (PROP colliders)
	var kiosk := Vector3.ZERO        # the wake console
	var spin_mesh: ArrayMesh         # the turning part (or null)
	var spin_at := Vector3.ZERO
	var spin_axis := Vector3.BACK
	var spin_speed: float = 0.0      # radians a second when awake
	var gondola_meshes: Array[ArrayMesh] = []
	var gondola_r: float = 0.0
	var gondola_n: int = 0
	var gondola_skip: Array[int] = []


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(DATA)
	return _cfg


static func reload() -> void:
	_cfg = {}


## The palette roles every landmark shares (data "language"): one shell colour, one graphite for
## structure, quiet rails and pipes, an ochre for warning marks. A kind adds only its accent.
static func language() -> Dictionary:
	var out: Dictionary = {}
	var l: Variant = cfg().get("language", {})
	if l is Dictionary:
		for k: String in l:
			if not k.begins_with("_"):
				out[k] = str((l as Dictionary)[k])
	return out


static func kinds() -> Array[String]:
	return KINDS


static func has(kind: String) -> bool:
	return KINDS.has(kind) and bool(kind_cfg(kind, "").get("kit", true))


## The settings of a kind: data "kinds".<kind>, then "planets".<planet>.<kind> on top.
static func kind_cfg(kind: String, planet: String) -> Dictionary:
	var out: Dictionary = {}
	var ks: Variant = cfg().get("kinds", {})
	if ks is Dictionary and (ks as Dictionary).get(kind) is Dictionary:
		out.merge((ks as Dictionary)[kind] as Dictionary, true)
	var ps: Variant = cfg().get("planets", {})
	if planet != "" and ps is Dictionary and (ps as Dictionary).get(planet) is Dictionary:
		var p: Dictionary = (ps as Dictionary)[planet]
		if p.get(kind) is Dictionary:
			out.merge(p[kind] as Dictionary, true)
	# Tidewell shares several default palettes. Keep its additions out of
	# the other planets’ cached meshes even at the same kind and seed.
	if planet == "tidewell":
		out["_tidewell"] = true
	return out


static func foot(kind: String, planet: String = "") -> float:
	return float(kind_cfg(kind, planet).get("foot", 4.5))


## broken / repaired / restored for a hub level (data "states").
static func state_for_level(level: int) -> String:
	var st: Variant = cfg().get("states", {})
	var best: String = "broken"
	if st is Dictionary:
		for l: int in range(1, level + 1):
			if (st as Dictionary).has(str(l)):
				best = str((st as Dictionary)[str(l)])
	elif level >= 3:
		best = "restored"
	elif level == 2:
		best = "repaired"
	return best


static func create(kind: String, level: int, seed_: int = 1, planet: String = "") -> HubLandmarkNode:
	var n := HubLandmarkNode.new()
	n.name = "Landmark"
	n.kind = kind
	n.planet = planet
	n.seed_i = seed_
	n.set_level(level)
	return n


## For tools: a landmark node in a given state (tools/machine_stats.gd, the lineup).
static func build(kind: String, state: String, seed_: int = 1, planet: String = "") -> HubLandmarkNode:
	var n := HubLandmarkNode.new()
	n.kind = kind
	n.planet = planet
	n.seed_i = seed_
	n.set_state(state)
	return n


## Built landmarks by key, and geometry waiting for its mesh (see warm()).
static var _built: Dictionary = {}
static var _pending: Dictionary = {}


static func _key(kind: String, state: String, seed_: int, c: Dictionary) -> String:
	return "%s:%s:%d:%d" % [kind, state, seed_, c.hash()]


## Step one of a build, for callers that spread the work over two frames (StreetDressing while a
## town builds): the geometry now, the mesh and its LODs at the next data_for(). Nothing to do if
## the landmark is already built.
static func warm(kind: String, state: String, seed_: int = 1, planet: String = "") -> void:
	var c: Dictionary = kind_cfg(kind, planet)
	var key: String = _key(kind, state, seed_, c)
	if not _built.has(key) and not _pending.has(key):
		_pending[key] = _geometry(kind, state, seed_, c)


static func data_for(kind: String, state: String, seed_: int = 1, planet: String = "") -> Data:
	var c: Dictionary = kind_cfg(kind, planet)
	var key: String = _key(kind, state, seed_, c)
	if not _built.has(key):
		var g: Array = _pending[key] if _pending.has(key) else _geometry(kind, state, seed_, c)
		_pending.erase(key)
		var b: KitMesh.Builder = g[0]
		var d: Data = g[1]
		d.tris = b.tri_count()
		d.mesh = b.commit(null, bool(cfg().get("lods", true)))
		d.lights = b.lights
		_built[key] = d
	return _built[key]


static func clear_cache() -> void:
	_built.clear()
	_pending.clear()


## [Builder, Data]: every part added, nothing committed yet.
static func _geometry(kind: String, state: String, seed_: int, c: Dictionary) -> Array:
	var pal: Dictionary = language()
	pal["main"] = str(c.get("main", pal.get("main", "cream")))
	pal["accent"] = str(c.get("accent", pal.get("accent", "teal")))
	var b := KitMesh.Builder.new(seed_ * 131 + KINDS.find(kind), pal, state)
	var d := Data.new()
	match kind:
		"water_tower":
			_water_tower(b, d, state, c)
		"windpump":
			_windpump(b, d, state, c, pal, seed_)
		"crane":
			_crane(b, d, state, c)
		"radio_mast":
			_radio_mast(b, d, state, c, pal, seed_)
		"ferris_wheel":
			_ferris(b, d, state, c, pal, seed_)
		"smokestack":
			_smokestack(b, d, state, c)
		"tower_crane":
			_tower_crane(b, d, state, c, pal, seed_)
		"old_bus":
			_old_bus(b, d, state, c)
		"lighthouse":
			_lighthouse(b, d, state, c)
	_kiosk(b, _x(d.kiosk), state)
	d.solids.append([d.kiosk + Vector3(0, 0.7, -0.1), Vector3(1.1, 1.4, 0.7)])
	if bool(c.get("_tidewell", false)):
		preload("res://planet/sites/hub_landmarks_tidewell.gd").raft(b, kind, seed_, state)
	return [b, d]


# --- Helpers -----------------------------------------------------------------------------------------

static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _yaw(a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)


## A closed tube ring: centre c, in the plane of u and v, radius r.
static func _ring(b: KitMesh.Builder, key: String, c: Vector3, u: Vector3, v: Vector3, r: float, tube_r: float, n: int = 28, sides: int = 6) -> void:
	var pts := PackedVector3Array()
	for i: int in n + 1:
		var a: float = TAU * i / n
		pts.append(c + (u * cos(a) + v * sin(a)) * r)
	b.tube(key, pts, tube_r, sides)


## A tapered band round a lathe body: y0..y1, radius r0 -> r1 (a touch proud of the body).
static func _band(b: KitMesh.Builder, key: String, y0: float, y1: float, r0: float, r1: float, sides: int = 20, t: Transform3D = Transform3D.IDENTITY) -> void:
	var p := PackedVector3Array([Vector3(0, y0, 0), Vector3(r0, y0, 1), Vector3(r1, y1, 1), Vector3(0, y1, 0)])
	b.add(key, KitMesh.lathe(p, sides), t)


## A round deck with a ring railing (posts, top and mid rails) at height y.
static func _deck(b: KitMesh.Builder, y: float, r: float, state: String, posts: int = 14) -> void:
	b.cyl("dark_steel", r, 0.18, _x(Vector3(0, y - 0.18, 0)), 0.04, 20)
	b.cyl("paint:accent", r + 0.05, 0.08, _x(Vector3(0, y - 0.24, 0)), 0.02, 20)
	var rr: float = r - 0.12
	for i: int in posts:
		if state == "broken" and i % 5 == 2:
			continue
		var a: float = TAU * i / posts
		b.rod("paint:rail", Vector3(cos(a) * rr, y, sin(a) * rr), Vector3(cos(a) * rr, y + 1.05, sin(a) * rr), 0.04, 6)
	_ring(b, "paint:rail", Vector3(0, y + 1.05, 0), Vector3.RIGHT, Vector3.BACK, rr, 0.045, 24)
	_ring(b, "paint:rail", Vector3(0, y + 0.55, 0), Vector3.RIGHT, Vector3.BACK, rr, 0.028, 24, 5)


## The wake console every landmark has: a slab, a graphite pedestal with a sloped shell-coloured
## desk, a small amber screen, one fat button (red asleep, green awake), a work lamp on a stalk.
## Front +Z of t.
static func _kiosk(b: KitMesh.Builder, t: Transform3D, state: String) -> void:
	b.box("concrete", Vector3(1.9, 0.16, 1.5), t * _x(Vector3(0, 0.08, 0)), 0.04)
	b.box("hazard", Vector3(1.92, 0.05, 0.14), t * _x(Vector3(0, 0.15, 0.7)), 0.015)
	b.box("paint:frame", Vector3(0.86, 0.9, 0.5), t * _x(Vector3(0, 0.61, -0.12)), 0.05)
	b.box("paint:main", Vector3(1.06, 0.26, 0.72), t * _x(Vector3(0, 1.17, -0.04), Vector3(22, 0, 0)), 0.07, 2)
	b.box("dark_steel", Vector3(0.56, 0.02, 0.34), t * _x(Vector3(-0.14, 1.325, 0.02), Vector3(22, 0, 0)), 0.006)
	b.box("trim:warm", Vector3(0.48, 0.02, 0.26), t * _x(Vector3(-0.14, 1.332, 0.02), Vector3(22, 0, 0)), 0.006)
	b.add("paint:red" if state == "broken" else "trim:green", KitMesh.bevel_cylinder(0.11, 0.07, 0.02, 12), t * _x(Vector3(0.34, 1.29, 0.1), Vector3(22, 0, 0)))
	b.decal("power", Vector2(0.22, 0.22), t * _x(Vector3(0.24, 0.72, 0.135)))
	b.box("dark_steel", Vector3(0.4, 0.3, 0.02), t * _x(Vector3(-0.16, 0.5, 0.135)), 0.006)
	b.rod("paint:frame", t * Vector3(-0.62, 0.16, -0.3), t * Vector3(-0.62, 2.3, -0.3), 0.05, 8)
	b.box("paint:frame", Vector3(0.28, 0.1, 0.44), t * _x(Vector3(-0.62, 2.33, -0.14)), 0.03)
	b.box("trim:warm", Vector3(0.2, 0.03, 0.32), t * _x(Vector3(-0.62, 2.27, -0.14)), 0.01)
	if state != "broken":
		b.lights.append({"pos": t * Vector3(-0.3, 2.0, 0.3), "color": KitMat.GLOW["warm"], "range": 6.0, "energy": 1.4})


static func _f(c: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = c.get(key, null)
	return float(v) if v is float or v is int else fallback


# --- Water tower (Landing Yard) --------------------------------------------------------------------
# A condenser tank: a sealed capsule on four tube legs, a crown of cooling fins that pulls water
# out of the air, one insulated riser down to a valve and a trough.

static func _water_tower(b: KitMesh.Builder, d: Data, state: String, c: Dictionary) -> void:
	var h: float = _f(c, "height", 11.0)       # deck height
	var r: float = _f(c, "radius", 3.2)        # tank radius
	var th: float = _f(c, "tank_height", 4.6)
	# Leave two channels for Lumi beside the trough. The old 0.988 m
	# gaps could admit the 1 m body on a diagonal and pin a loaded save.
	var pad_width := 1.0
	var trough_width := 1.65
	var s0: float = r * 0.84
	var s1: float = r * 0.62
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var at: Callable = func(i: int, y: float) -> Vector3:
		var cn: Vector2 = corners[i % 4]
		var w: float = lerpf(s0, s1, clampf(y / h, 0.0, 1.0))
		return Vector3(cn.x * w, y, cn.y * w)
	# Legs: four fat tubes on pads, two ring braces with collars at the joints. No lattice.
	for i: int in 4:
		var ft: Vector3 = at.call(i, 0.0)
		b.box("concrete", Vector3(pad_width, 0.5, pad_width), _x(ft + Vector3(0, 0.25, 0)), 0.08)
		b.box("paint:frame", Vector3(0.8, 0.12, 0.8), _x(ft + Vector3(0, 0.56, 0)), 0.03)
		b.rod("paint:frame", at.call(i, 0.5), at.call(i, h - 0.1), 0.24, 12)
		b.add("paint:main", KitMesh.bevel_cylinder(0.31, 0.5, 0.05, 12), _x((at.call(i, 0.62) as Vector3)))
		d.solids.append([ft + Vector3(0, 1.3, 0), Vector3(pad_width, 2.6, pad_width)])
	for lv: int in 2:
		var y: float = h * (0.42 if lv == 0 else 0.86)
		for i: int in 4:
			b.add("paint:main", KitMesh.bevel_cylinder(0.3, 0.44, 0.05, 12), _x((at.call(i, y - 0.22) as Vector3)))
			if state == "broken" and lv == 0 and i == 1:
				continue
			b.rod("paint:frame", at.call(i, y), at.call(i + 1, y), 0.13, 8)
	_deck(b, h, r + 0.85, state, 16)
	# The tank: a capsule (rounded below and above), three seams, one accent belt.
	var hb: float = minf(1.1, th * 0.3)
	var ht: float = minf(1.4, th * 0.35)
	var body := PackedVector3Array([Vector3(0, h + 0.02, 0)])
	for k: int in range(1, 7):
		var a: float = deg_to_rad(-90.0 + 90.0 * k / 6.0)
		body.append(Vector3(r * cos(a), h + 0.02 + hb + hb * sin(a), 0))
	for k: int in 7:
		var a: float = deg_to_rad(90.0 * k / 6.0)
		body.append(Vector3(maxf(r * cos(a), 0.0), h + th - ht + ht * sin(a), 0))
	b.add("paint:main", KitMesh.lathe(body, 28), Transform3D.IDENTITY)
	var y_lo: float = h + hb + 0.1
	var y_hi: float = h + th - ht - 0.1
	b.cyl("paint:accent", r + 0.06, 0.5, _x(Vector3(0, y_lo, 0)), 0.05, 28)
	for k: int in 2:
		b.cyl("paint:frame", r + 0.03, 0.06, _x(Vector3(0, lerpf(y_lo + 0.5, y_hi, (k + 1) / 2.0) - 0.06, 0)), 0.015, 28)
	# The crown: radial cooling fins round a vent cap. This is the part that makes the water.
	var fins: int = 20
	var fy: float = h + th - ht * 0.42
	for k: int in fins:
		if state == "broken" and k % 6 == 3:
			continue
		b.box("paint:frame", Vector3(0.07, 1.15, 0.85), _yaw(TAU * k / fins) * _x(Vector3(0, fy + 0.45, r * 0.7)), 0.02)
	_ring(b, "paint:frame", Vector3(0, fy + 1.02, 0), Vector3.RIGHT, Vector3.BACK, r * 0.7 + 0.36, 0.06, 28)
	var cap := PackedVector3Array([Vector3(0, h + th - 0.1, 0), Vector3(r * 0.5, h + th - 0.1, 1), Vector3(r * 0.5, h + th + 0.5, 1), Vector3(r * 0.36, h + th + 0.8, 0), Vector3(0, h + th + 0.86, 0)])
	b.add("paint:main", KitMesh.lathe(cap, 20), Transform3D.IDENTITY)
	b.cyl("paint:frame", 0.07, 2.2, _x(Vector3(0, h + th + 0.86, 0)), 0.02, 8)
	b.add("trim:red", KitMesh.bevel_cylinder(0.14, 0.22, 0.05, 10), _x(Vector3(0, h + th + 3.06, 0)))
	# Level gauge and name plate, on the front.
	var gt: Transform3D = _yaw(deg_to_rad(38.0))
	var fill: float = {"broken": 0.25, "repaired": 0.6}.get(state, 1.0)
	var gh: float = y_hi - y_lo - 0.9
	b.box("dark_steel", Vector3(0.34, gh + 0.3, 0.1), gt * _x(Vector3(0, (y_lo + y_hi) * 0.5 + 0.25, r + 0.03)), 0.03)
	b.box("trim:cool", Vector3(0.14, gh * fill, 0.05), gt * _x(Vector3(0, y_lo + 0.7 + gh * fill * 0.5, r + 0.09)), 0.015)
	b.box("paint:frame", Vector3(2.7, 0.86, 0.3), _x(Vector3(0, (y_lo + y_hi) * 0.5 + 0.3, r - 0.1)), 0.05)
	b.decal("label_water", Vector2(2.4, 0.6), _x(Vector3(0, (y_lo + y_hi) * 0.5 + 0.3, r + 0.065)))
	# The insulated riser down to a valve wheel and a trough: this is where the water comes out.
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(0, h + 0.1, 0), Vector3(0, 1.2, 0), Vector3(0, 1.2, 2.5), Vector3(0, 0.62, 2.5)]), 0.32, "paint:main")
	for k: int in 3:
		b.cyl("paint:frame", 0.37, 0.22, _x(Vector3(0, 2.6 + k * (h - 3.6) / 2.0, 0)), 0.04, 14)
	b.rod("dark_steel", Vector3(0, 1.45, 1.2), Vector3(0, 2.0, 1.2), 0.06, 8)
	b.add("paint:accent", KitMesh.bevel_cylinder(0.36, 0.08, 0.025, 14), _x(Vector3(0, 2.0, 1.2)))
	b.cyl("dark_steel", 0.08, 0.06, _x(Vector3(0, 2.08, 1.2)), 0.015, 8)
	b.box("concrete", Vector3(trough_width, 0.55, 1.5), _x(Vector3(0, 0.275, 2.7)), 0.09)
	b.box("dirt" if state == "broken" else "paint:water", Vector3(trough_width - 0.35, 0.04, 1.15), _x(Vector3(0, 0.555, 2.7)), 0.012)
	d.solids.append([Vector3(0, 0.65, 1.7), Vector3(1.0, 1.3, 3.6)])
	d.solids.append([Vector3(0, 0.3, 2.7), Vector3(trough_width, 0.6, 1.5)])
	KitProps.ladder(b, _yaw(PI) * _x(Vector3(0, 0, s1 + 0.15)), h - 0.2)
	for sx: float in [-1.0, 1.0]:
		b.box("paint:frame", Vector3(0.5, 0.18, 0.4), _x(Vector3(sx * 1.3, h - 0.42, s1 + 0.5), Vector3(25, 0, 0)), 0.05)
		b.box("trim:warm", Vector3(0.4, 0.04, 0.3), _x(Vector3(sx * 1.3, h - 0.53, s1 + 0.55), Vector3(25, 0, 0)), 0.012)
	if state != "broken":
		b.lights.append({"pos": Vector3(0, h - 1.4, s1 + 1.6), "color": KitMat.GLOW["warm"], "range": 13.0, "energy": 2.0})
	if state == "broken":
		for k: int in 4:
			b.box("rusty", Vector3(0.9, 0.7, 0.06), _yaw(1.1 + k * 1.7) * _x(Vector3(0, y_lo + 0.9 + (k % 3) * 0.7, r + 0.03), Vector3(0, 0, 8.0 * (k - 1.5))), 0.02)
		KitProps.debris(b, _x(Vector3(0, 0, -0.5)), s0 + 1.5, 10)
	elif state == "restored":
		for sx: float in [-1.0, 1.0]:
			KitProps.planter(b, _x(Vector3(sx * (s0 + 0.2), 0, s0 + 1.7)), 2.0, state)
	d.kiosk = Vector3(s0 + 1.9, 0, s0 + 1.2)
	d.top = Vector3(0, h + th + 3.6, 0)


# --- Windpump (Garden Row) -------------------------------------------------------------------------
# A wind-driven pump: a ducted rotor on a yaw head, four tube legs, one drive shaft down the
# middle to the pump at the foot, one pipe from the pump over the rim of the basin.

## A stretch of one rotor blade as a primitive: root near the origin, span along +Y, chord along X,
## swept back and twisted flatter towards the tip. f0..f1 is the part of the span (0 root, 1 tip).
static func _blade(wr: float, f0: float, f1: float, steps: int = 6) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var chords: Array[float] = [0.5, 0.8, 0.98, 1.04, 1.0, 0.88, 0.62]
	var rings: Array[PackedVector3Array] = []
	var mids: Array[Vector3] = []
	for i: int in steps + 1:
		var f: float = lerpf(f0, f1, float(i) / steps)
		var cf: float = f * (chords.size() - 1)
		var ci: int = mini(int(cf), chords.size() - 2)
		var chord: float = lerpf(chords[ci], chords[ci + 1], cf - ci) * wr / 3.0
		var pitch: float = deg_to_rad(lerpf(34.0, 14.0, f))
		var th: float = lerpf(0.12, 0.05, f)
		var mid := Vector3(-0.2 * wr * f * f, lerpf(0.1, 1.0, f) * wr, 0.0)
		var along := Vector3(cos(pitch), 0, sin(pitch)) * chord
		var up := Vector3(-sin(pitch), 0, cos(pitch)) * th * 0.5
		rings.append(PackedVector3Array([mid - along * 0.5, mid - along * 0.2 + up, mid + along * 0.18 + up, mid + along * 0.5, mid + along * 0.18 - up, mid - along * 0.2 - up]))
		mids.append(mid)
	# Faces: flat across the chord (crisp leading and trailing edges), smooth along the span.
	var quad_n: Callable = func(i: int, k: int) -> Vector3:
		var k1: int = (k + 1) % 6
		var n: Vector3 = (rings[i][k1] - rings[i][k]).cross(rings[i + 1][k] - rings[i][k]).normalized()
		return n if n.dot((rings[i][k] + rings[i][k1]) * 0.5 - mids[i]) >= 0.0 else -n
	var emit: Callable = func(pts: PackedVector3Array, nrm: PackedVector3Array) -> void:
		var base: int = v.size()
		for j: int in pts.size():
			v.append(pts[j])
			nn.append(nrm[j])
			cc.append(Color(0.35, 1.0, 0.5, 1.0))
			uv.append(Vector2(pts[j].x, pts[j].y))
		for j: int in range(1, pts.size() - 1):
			KitMesh._emit_tri(idx, base, base + j, base + j + 1, pts[0], pts[j], pts[j + 1], nrm[0])
	for i: int in steps:
		for k: int in 6:
			var k1: int = (k + 1) % 6
			var n0: Vector3 = quad_n.call(i, k)
			var na: Vector3 = (n0 + (quad_n.call(i - 1, k) as Vector3)).normalized() if i > 0 else n0
			var nb: Vector3 = (n0 + (quad_n.call(i + 1, k) as Vector3)).normalized() if i < steps - 1 else n0
			emit.call(PackedVector3Array([rings[i][k], rings[i][k1], rings[i + 1][k1], rings[i + 1][k]]), PackedVector3Array([na, na, nb, nb]))
	for e: int in 2:
		var cap: PackedVector3Array = rings[0] if e == 0 else rings[steps]
		var cn: Vector3 = Vector3.DOWN if e == 0 else Vector3.UP
		emit.call(cap, PackedVector3Array([cn, cn, cn, cn, cn, cn]))
	return [v, nn, cc, uv, idx]


static func _windpump(b: KitMesh.Builder, d: Data, state: String, c: Dictionary, pal: Dictionary, seed_: int) -> void:
	var h: float = _f(c, "height", 10.5)
	var wr: float = _f(c, "wheel_radius", 3.0)
	var s0: float = 1.9
	var s1: float = 0.42
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var at: Callable = func(i: int, y: float) -> Vector3:
		var cn: Vector2 = corners[i % 4]
		var w: float = lerpf(s0, s1, clampf(y / h, 0.0, 1.0))
		return Vector3(cn.x * w, y, cn.y * w)
	# Four tube legs on pads, one ring brace with collars, all meeting in the head collar.
	var yb: float = h * 0.46
	for i: int in 4:
		var ft: Vector3 = at.call(i, 0.0)
		b.box("concrete", Vector3(0.9, 0.4, 0.9), _x(ft + Vector3(0, 0.2, 0)), 0.07)
		b.box("paint:frame", Vector3(0.56, 0.1, 0.56), _x(ft + Vector3(0, 0.45, 0)), 0.025)
		b.rod("paint:frame", at.call(i, 0.4), at.call(i, h - 0.5), 0.17, 12)
		b.add("paint:main", KitMesh.bevel_cylinder(0.23, 0.42, 0.04, 12), _x((at.call(i, 0.5) as Vector3)))
		b.add("paint:main", KitMesh.bevel_cylinder(0.23, 0.4, 0.04, 12), _x((at.call(i, yb - 0.2) as Vector3)))
		d.solids.append([ft + Vector3(0, 1.1, 0), Vector3(0.7, 2.2, 0.7)])
		if state == "broken" and i == 2:
			continue
		b.rod("paint:frame", at.call(i, yb), at.call(i + 1, yb), 0.1, 8)
	b.cyl("paint:main", 0.78, 0.55, _x(Vector3(0, h - 0.85, 0)), 0.07, 18)
	b.cyl("paint:frame", 0.4, 0.4, _x(Vector3(0, h - 0.32, 0)), 0.04, 16)
	# The head: one sealed nacelle (gearbox inside) on the yaw bearing, a fin to face the wind.
	var ny: float = h + 0.55
	var nt: Transform3D = _x(Vector3(0, ny, 0), Vector3(90, 0, 0))
	var nac := PackedVector3Array([Vector3(0, -1.25, 0), Vector3(0.3, -1.2, 0), Vector3(0.5, -0.95, 0), Vector3(0.58, -0.45, 0), Vector3(0.58, 0.85, 0), Vector3(0.5, 1.18, 0), Vector3(0.36, 1.26, 1), Vector3(0, 1.26, 0)])
	b.add("paint:main", KitMesh.lathe(nac, 18), nt)
	_band(b, "paint:accent", -0.4, -0.08, 0.6, 0.6, 18, nt)
	_band(b, "paint:frame", 0.78, 0.84, 0.6, 0.6, 18, nt)
	b.rod("paint:frame", Vector3(0, ny + 0.1, -1.0), Vector3(0, ny + 0.3, -3.1), 0.09, 8)
	var fin: Transform3D = _x(Vector3(0, ny + 0.5, -3.5), Vector3(0, 0, 26 if state == "broken" else 0))
	b.box("paint:main", Vector3(0.09, 1.7, 1.5), fin, 0.035)
	b.box("paint:frame", Vector3(0.13, 1.74, 0.16), fin * _x(Vector3(0, 0, 0.72)), 0.03)
	# The duct round the rotor: a thin ring on three stator vanes. It keeps hands out of the blades.
	var hub := Vector3(0, ny, 1.42)
	var duct := PackedVector3Array([Vector3(wr + 0.1, -0.42, 1), Vector3(wr + 0.2, -0.36, 0), Vector3(wr + 0.2, 0.36, 0), Vector3(wr + 0.1, 0.42, 1), Vector3(wr + 0.1, -0.42, 1)])
	b.add("paint:main", KitMesh.lathe(duct, 36, 250.0 if state == "broken" else 360.0), _x(hub, Vector3(90, 0, 0)))
	for k: int in 3:
		var sv: Transform3D = _x(hub + Vector3(0, 0, -0.34), Vector3(0, 0, 120.0 * k))
		b.box("paint:frame", Vector3(0.09, wr - 0.3, 0.16), sv * _x(Vector3(0, 0.45 + (wr - 0.3) * 0.5, 0)), 0.025)
	# Service: a ladder up the back and a small perch under the nacelle, with the work lamp.
	KitProps.ladder(b, _yaw(PI) * _x(Vector3(0, 0, s0 + 0.12), Vector3(-8.0, 0, 0)), h - 1.75)
	var py: float = h - 1.55
	b.box("dark_steel", Vector3(1.7, 0.1, 1.0), _x(Vector3(0, py, -1.05)), 0.03)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(-0.8, py + 0.05, -0.6), Vector3(-0.8, py + 0.05, -1.5), 0.95, "paint:rail", state)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(0.8, py + 0.05, -0.6), Vector3(0.8, py + 0.05, -1.5), 0.95, "paint:rail", state)
	b.box("paint:frame", Vector3(0.44, 0.16, 0.36), _x(Vector3(0, h - 1.05, 0.72), Vector3(25, 0, 0)), 0.05)
	b.box("trim:warm", Vector3(0.34, 0.04, 0.26), _x(Vector3(0, h - 1.15, 0.76), Vector3(25, 0, 0)), 0.012)
	# The drive shaft down the middle (a steady bearing at the brace) to the pump at the foot.
	b.rod("paint:pipe", Vector3(0, 1.4, 0), Vector3(0, h - 0.8, 0), 0.1, 10)
	var bw: float = lerpf(s0, s1, yb / h)
	b.rod("paint:frame", Vector3(-bw, yb, 0), Vector3(bw, yb, 0), 0.07, 8)
	b.add("paint:main", KitMesh.bevel_cylinder(0.2, 0.34, 0.04, 12), _x(Vector3(0, yb - 0.17, 0)))
	b.cyl("paint:frame", 0.4, 0.24, _x(Vector3.ZERO), 0.04, 16)
	b.cyl("paint:main", 0.36, 1.1, _x(Vector3(0, 0.24, 0)), 0.06, 16)
	b.cyl("paint:frame", 0.4, 0.16, _x(Vector3(0, 1.34, 0)), 0.04, 16)
	# One pipe from the pump, past a valve wheel, over the rim of the basin.
	var tk := Vector3(4.5, 0, 1.2)
	var pd: Vector3 = tk.normalized()
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([pd * 0.3 + Vector3(0, 0.75, 0), pd * 2.3 + Vector3(0, 0.75, 0), pd * 2.3 + Vector3(0, 1.6, 0), pd * 3.35 + Vector3(0, 1.6, 0), pd * 3.35 + Vector3(0, 1.3, 0)]), 0.16, "paint:pipe")
	b.rod("dark_steel", pd * 1.25 + Vector3(0, 0.85, 0), pd * 1.25 + Vector3(0, 1.3, 0), 0.05, 8)
	b.add("paint:accent", KitMesh.bevel_cylinder(0.3, 0.07, 0.022, 14), _x(pd * 1.25 + Vector3(0, 1.3, 0)))
	b.cyl("paint:main", 1.7, 1.15, _x(tk), 0.07, 24)
	b.cyl("paint:accent", 1.74, 0.3, _x(tk + Vector3(0, 0.2, 0)), 0.04, 24)
	b.cyl("dark_steel", 1.6, 0.03, _x(tk + Vector3(0, 1.13, 0)), 0.01, 24)
	b.cyl("dirt" if state == "broken" else "paint:water", 1.52, 0.03, _x(tk + Vector3(0, 1.145, 0)), 0.01, 24)
	d.solids.append([tk + Vector3(0, 0.6, 0), Vector3(3.0, 1.2, 3.0)])
	d.solids.append([Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8)])
	# The seed store: a low sealed vault with a hatch (the story's reason to come here).
	var vt: Transform3D = _x(Vector3(-3.7, 0, 1.2))
	b.box("concrete", Vector3(3.0, 0.3, 2.8), vt * _x(Vector3(0, 0.15, 0)), 0.06)
	b.box("paint:main", Vector3(2.5, 1.7, 2.2), vt * _x(Vector3(0, 1.1, -0.1)), 0.42, 3)
	b.box("paint:frame", Vector3(2.56, 0.3, 2.26), vt * _x(Vector3(0, 0.45, -0.1)), 0.06)
	KitProps.hatch(b, vt * _x(Vector3(0, 0.3, 1.0)), Vector2(0.9, 1.2), state)
	b.box("paint:frame", Vector3(1.5, 0.46, 0.14), vt * _x(Vector3(0, 2.02, 0.5)), 0.03)
	b.decal("label_seeds", Vector2(1.28, 0.32), vt * _x(Vector3(0, 2.02, 0.57)))
	d.solids.append([vt.origin + Vector3(0, 1.0, -0.1), Vector3(2.6, 2.0, 2.3)])
	if state == "broken":
		for k: int in 3:
			b.box("rusty", Vector3(0.5, 0.05, 0.6), nt * _yaw(0.4 + k * 2.2) * _x(Vector3(0, 0.2 - k * 0.45, 0.57), Vector3(90, 0, 0)), 0.015)
		KitProps.debris(b, _x(Vector3(0, 0, 0.5)), 4.5, 10)
	else:
		for sx: float in [-1.0, 1.0]:
			KitProps.planter(b, _x(Vector3(sx * 1.4 - 3.7, 0, 3.2)), 1.6, state)
		b.lights.append({"pos": Vector3(0, h - 2.5, 1.5), "color": KitMat.GLOW["warm"], "range": 11.0, "energy": 1.6})
	d.kiosk = Vector3(0.2, 0, 3.6)
	d.top = Vector3(0, h + 0.55 + wr + 0.5, 1.3)
	# The rotor: its own mesh on the spin node (faces +Z, turns about Z).
	d.spin_at = hub
	d.spin_axis = Vector3.BACK
	d.spin_speed = _f(c, "spin", 0.9)
	var blades: int = clampi(int(_f(c, "blades", 5.0)), 3, 7)
	d.spin_mesh = KitMesh.cached("landmark:rotor:%s:%.2f:%d:%d:%d" % [state, wr, blades, pal.hash(), seed_], func() -> Resource:
		var w := KitMesh.Builder.new(seed_ + 5, pal, state)
		var cone := PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0.5, -0.2, 1), Vector3(0.52, 0.1, 0), Vector3(0.4, 0.5, 0), Vector3(0.18, 0.76, 0), Vector3(0, 0.82, 0)])
		w.add("paint:frame", KitMesh.lathe(cone, 16), _x(Vector3.ZERO, Vector3(90, 0, 0)))
		for i: int in blades:
			var bt: Transform3D = _x(Vector3.ZERO, Vector3(0, 0, 360.0 * i / blades))
			if state == "broken" and i % 3 == 1:  # torn off: a rusty stub is left
				w.add("rusty", _blade(wr, 0.0, 0.28, 2), bt)
				continue
			w.add("paint:main", _blade(wr, 0.0, 0.86, 6), bt)
			w.add("paint:accent", _blade(wr, 0.86, 1.0, 2), bt)
		return w.commit()) as ArrayMesh


# --- Gantry crane (Gantry Works) -------------------------------------------------------------------
# A cargo gantry: two blade legs on rail bogies, one closed box girder with the trolley rail under
# it, an enclosed trolley whose spreader carries a cargo cassette, a sensor pod that watches the lift.

static func _crane(b: KitMesh.Builder, d: Data, state: String, c: Dictionary) -> void:
	var span: float = _f(c, "span", 15.0)
	var ch: float = _f(c, "height", 12.0)  # underside of the girder
	var hx: float = span * 0.5
	var run: float = _f(c, "run", 7.6)
	var gy: float = ch + 0.95
	var leg_y: float = 1.75                 # top of the sill beam
	for s: float in [-1.0, 1.0]:
		var x: float = s * hx
		# The track: a concrete strip, one rail, a buffer stop at each end.
		b.box("concrete", Vector3(1.5, 0.3, run + 0.8), _x(Vector3(x, 0.15, 0)), 0.06)
		b.box("paint:rail", Vector3(0.2, 0.16, run + 0.4), _x(Vector3(x, 0.38, 0)), 0.04)
		for z: float in [-run * 0.5 - 0.1, run * 0.5 + 0.1]:
			b.box("hazard", Vector3(0.7, 0.5, 0.26), _x(Vector3(x, 0.55, z)), 0.06)
		# Two enclosed bogies under one sill beam.
		for z: float in [-1.95, 1.95]:
			b.box("dark_steel", Vector3(1.0, 0.66, 1.6), _x(Vector3(x, 0.84, z)), 0.12)
			for wz: float in [-0.42, 0.42]:
				b.add("paint:rail", KitMesh.bevel_cylinder(0.3, 1.1, 0.05, 16), _x(Vector3(x - 0.55, 0.76, z + wz), Vector3(0, 0, -90)))
		b.box("paint:frame", Vector3(0.9, 0.62, 5.7), _x(Vector3(x, leg_y - 0.31, 0)), 0.1)
		# The leg: one closed blade from sill to girder, collars where its sections join.
		b.box("paint:frame", Vector3(0.8, ch + 0.2 - leg_y, 2.0), _x(Vector3(x, (ch + 0.2 + leg_y) * 0.5, 0)), 0.1)
		for cy: float in [leg_y + 0.25, (ch + leg_y) * 0.5, ch - 0.25]:
			b.box("paint:main", Vector3(0.92, 0.44, 2.12), _x(Vector3(x, cy, 0)), 0.07)
		d.solids.append([Vector3(x, 1.3, 0), Vector3(1.5, 2.6, run + 1.0)])
	# The service ladder climbs the left leg's front and steps onto the girder.
	KitProps.ladder(b, _x(Vector3(-hx, leg_y, 1.0)), ch + 1.75 - leg_y)
	# The girder: one closed box, two seams, graphite end caps, the trolley rail slung under it.
	b.box("paint:main", Vector3(span + 2.6, 1.6, 1.5), _x(Vector3(0, gy, 0)), 0.16, 2)
	for s: float in [-1.0, 1.0]:
		b.box("paint:frame", Vector3(0.07, 1.5, 1.53), _x(Vector3(s * hx * 0.36, gy, 0)), 0.01)
		b.box("paint:frame", Vector3(0.5, 1.7, 1.6), _x(Vector3(s * (hx + 1.15), gy, 0)), 0.14, 2)
		b.box("hazard", Vector3(0.22, 0.42, 0.9), _x(Vector3(s * (hx - 0.62), ch - 0.14, 0)), 0.05)  # trolley end stops
	b.box("paint:frame", Vector3(span - 0.8, 0.26, 0.8), _x(Vector3(0, ch + 0.04, 0)), 0.05)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(-hx, ch + 1.75, -0.58), Vector3(hx, ch + 1.75, -0.58), 1.0, "paint:rail", state)
	b.rod("paint:frame", Vector3(hx + 0.6, ch + 1.7, 0), Vector3(hx + 0.6, ch + 2.5, 0), 0.05, 8)
	b.add("trim:red", KitMesh.bevel_cylinder(0.13, 0.2, 0.04, 10), _x(Vector3(hx + 0.6, ch + 2.5, 0)))
	b.box("paint:frame", Vector3(2.7, 0.86, 0.3), _x(Vector3(-hx * 0.68, gy, 0.63)), 0.05)
	b.decal("label_dock", Vector2(2.4, 0.6), _x(Vector3(-hx * 0.68, gy, 0.795)))
	# The sensor pod under the girder by the left leg: it watches the load instead of a driver.
	var pod := Vector3(-hx + 1.75, ch - 0.86, 0.0)
	b.box("paint:main", Vector3(1.5, 1.34, 1.7), _x(pod), 0.22, 2)
	b.box("dark_steel", Vector3(1.2, 0.5, 0.1), _x(pod + Vector3(0, -0.1, 0.83)), 0.04)
	b.box("glass", Vector3(1.06, 0.38, 0.1), _x(pod + Vector3(0, -0.1, 0.86)), 0.03)
	b.box("trim:cool", Vector3(0.3, 0.1, 0.04), _x(pod + Vector3(0.36, 0.36, 0.86)), 0.01)
	# The trolley (the one accent), its four hoist cables and the spreader that grips the load.
	var tx: float = hx * 0.28
	var lifted: bool = state != "broken"
	b.box("paint:accent", Vector3(2.3, 0.82, 1.9), _x(Vector3(tx, ch - 0.5, 0)), 0.16, 2)
	b.box("dark_steel", Vector3(1.6, 0.26, 1.1), _x(Vector3(tx, ch - 1.0, 0)), 0.05)
	var sy: float = ch * 0.5 if lifted else ch * 0.62
	var st: Transform3D = _x(Vector3(tx, sy, 0)) if lifted else _x(Vector3(tx, sy, 0), Vector3(0, 0, 7))
	for sx: float in [-0.55, 0.55]:
		for sz: float in [-0.2, 0.2]:
			if not lifted and sx > 0.0 and sz > 0.0:
				continue
			b.rod("steel", Vector3(tx + sx, ch - 1.1, sz), st * Vector3(sx, 0.5, sz), 0.035, 6)
	b.box("paint:accent", Vector3(1.6, 0.5, 0.8), st * _x(Vector3(0, 0.4, 0)), 0.1)
	b.box("paint:frame", Vector3(3.5, 0.36, 0.5), st * _x(Vector3.ZERO), 0.07)
	for sx: float in [-1.5, 1.5]:
		b.box("paint:frame", Vector3(0.44, 0.3, 2.3), st * _x(Vector3(sx, 0, 0)), 0.06)
		for sz: float in [-1.0, 1.0]:
			if not lifted and sx < 0.0 and sz > 0.0:
				continue
			b.rod("dark_steel", st * Vector3(sx, 0, sz), st * Vector3(sx, -0.86, sz), 0.07, 8)
			b.box("hazard", Vector3(0.24, 0.16, 0.24), st * _x(Vector3(sx, -0.8, sz)), 0.04)  # the grips pinch
	# The load: a sealed cargo cassette on skids. Broken, it lies where it was dropped.
	# A slight skew still reads as a drop. Leave a walkable lane along
	# the right rail, including the projecting corner of the cassette.
	var drop := Vector3(tx - 0.1, 0, 0.4)
	var lt: Transform3D = _x(Vector3(tx, sy - 1.72, 0)) if lifted else _x(drop, Vector3(0, 8, 0))
	b.box("paint:main", Vector3(4.2, 0.7, 2.4), lt * _x(Vector3(0, 0.47, 0)), 0.1, 2)
	for sz: float in [-0.8, 0.8]:
		b.box("paint:frame", Vector3(4.0, 0.14, 0.34), lt * _x(Vector3(0, 0.07, sz)), 0.03)
	for sx: float in [-1.5, 1.5]:
		b.box("paint:frame", Vector3(0.44, 0.78, 2.46), lt * _x(Vector3(sx, 0.47, 0)), 0.05)
	if not lifted:
		d.solids.append([drop + Vector3.UP * 0.45, Vector3(4.5, 0.9, 2.96)])
		KitProps.debris(b, _x(Vector3(-2.0, 0, 0.5)), 5.0, 12)
		for k: int in 3:
			b.box("rusty", Vector3(1.3 - k * 0.2, 0.8, 0.06), _x(Vector3(-0.6 + k * 2.3, gy + 0.1 - (k % 2) * 0.3, 0.75), Vector3(0, 0, 5.0 * (k - 1))), 0.02)
	# Work lamps under the girder, aimed at the load.
	for sx: float in [-1.0, 1.0]:
		b.box("paint:frame", Vector3(0.6, 0.22, 0.5), _x(Vector3(sx * hx * 0.6, ch + 0.0, 0.72), Vector3(30, 0, 0)), 0.06)
		b.box("trim:warm", Vector3(0.48, 0.04, 0.38), _x(Vector3(sx * hx * 0.6, ch - 0.12, 0.79), Vector3(30, 0, 0)), 0.012)
		if state != "broken":
			b.lights.append({"pos": Vector3(sx * hx * 0.55, ch - 1.5, 1.6), "color": KitMat.GLOW["warm"], "range": 15.0, "energy": 2.0})
	if state == "restored":
		KitProps.crate_stack(b, _x(Vector3(-hx + 2.4, 0, 2.6)), 4, state)
	d.kiosk = Vector3(hx - 2.76, 0, run * 0.5 + 0.2)
	d.top = Vector3(0, ch + 2.2, 0)


# --- Signal mast (Signal Heights) ------------------------------------------------------------------
# A slim monopole on a tripod: three sector panels and one dish above a service deck, a turning
# scanner on the tip, the equipment cabin at the foot with one conduit into the mast.

static func _radio_mast(b: KitMesh.Builder, d: Data, state: String, c: Dictionary, pal: Dictionary, seed_: int) -> void:
	var h: float = _f(c, "height", 26.0)
	var r0: float = 0.78
	var r1: float = 0.34
	var rad: Callable = func(y: float) -> float: return lerpf(r0, r1, clampf((y - 2.4) / (h - 2.4), 0.0, 1.0))
	b.cyl("concrete", 1.7, 0.5, _x(Vector3.ZERO, Vector3(0, 22.5, 0)), 0.08, 8)
	b.cyl("paint:frame", 1.25, 0.34, _x(Vector3(0, 0.5, 0)), 0.05, 18)
	var body := PackedVector3Array([Vector3(0, 0.8, 0), Vector3(1.08, 0.8, 1), Vector3(1.08, 1.25, 1), Vector3(r0, 2.4, 0), Vector3(r1, h, 0), Vector3(r1 + 0.08, h + 0.1, 1), Vector3(r1 + 0.08, h + 0.35, 1), Vector3(0, h + 0.35, 0)])
	b.add("paint:main", KitMesh.lathe(body, 18), Transform3D.IDENTITY)
	d.solids.append([Vector3(0, 2.0, 0), Vector3(3.4, 4.0, 3.4)])
	# The service deck on three brackets, and the ladder to it (it starts above reach).
	var dk: float = h * 0.66
	var dr: float = (rad.call(dk) as float) + 1.3
	for a: float in [1.5, 3.6, 5.7]:
		b.rod("paint:frame", _yaw(a) * Vector3(0, dk - 1.4, (rad.call(dk - 1.4) as float) - 0.05), _yaw(a) * Vector3(0, dk - 0.2, dr - 0.35), 0.1, 8)
	_deck(b, dk, dr, state, 12)
	b.cyl("paint:frame", (rad.call(dk - 1.6) as float) + 0.07, 0.3, _x(Vector3(0, dk - 1.65, 0)), 0.04, 18)
	KitProps.ladder(b, _yaw(deg_to_rad(-10.0)) * _x(Vector3(0, 2.4, r0 + 0.08), Vector3(-1.1, 0, 0)), dk - 2.5)
	b.box("paint:frame", Vector3(0.44, 0.16, 0.36), _yaw(0.5) * _x(Vector3(0, dk + 2.3, (rad.call(dk + 2.3) as float) + 0.2), Vector3(25, 0, 0)), 0.05)
	b.box("trim:warm", Vector3(0.34, 0.04, 0.26), _yaw(0.5) * _x(Vector3(0, dk + 2.2, (rad.call(dk + 2.3) as float) + 0.24), Vector3(25, 0, 0)), 0.012)
	# Three sector panels near the tip and one dish just above the deck, each on its own arm.
	var py: float = h - 3.3
	for k: int in 3:
		var t: Transform3D = _yaw(TAU * k / 3.0 + 0.5)
		var rr: float = rad.call(py)
		for oy: float in [-0.8, 0.8]:
			b.box("paint:frame", Vector3(0.14, 0.14, 0.6), t * _x(Vector3(0, py + oy, rr + 0.2)), 0.03)
		if state == "broken" and k == 1:
			continue
		var tilt := Vector3(0, 0, 20) if state == "broken" and k == 2 else Vector3.ZERO
		b.box("paint:frame", Vector3(0.2, 2.3, 0.1), t * _x(Vector3(0, py, rr + 0.5), tilt), 0.03)
		b.box("paint:main", Vector3(0.5, 2.8, 0.18), t * _x(Vector3(0, py, rr + 0.62), tilt), 0.06, 2)
	var dy: float = dk + 3.6
	var dt: Transform3D = _yaw(0.95)
	b.box("paint:frame", Vector3(0.22, 0.22, 1.0), dt * _x(Vector3(0, dy, (rad.call(dy) as float) + 0.4)), 0.05)
	b.cyl("paint:frame", 0.26, 0.4, dt * _x(Vector3(0, dy - 0.2, (rad.call(dy) as float) + 0.9)), 0.05, 12)
	KitProps.dish(b, dt * _x(Vector3(0, dy + 0.1, (rad.call(dy) as float) + 0.95)), 1.35, state, false)
	_band(b, "paint:accent", h - 6.6, h - 5.6, (rad.call(h - 6.6) as float) + 0.03, (rad.call(h - 5.6) as float) + 0.03, 18)
	# The tripod: three tube legs from the anchor blocks to one collar on the mast.
	var jy: float = h * 0.4
	b.cyl("paint:frame", (rad.call(jy) as float) + 0.16, 1.1, _x(Vector3(0, jy - 0.55, 0)), 0.06, 18)
	# The equipment cabin at the foot: door, vent, a signal-strength readout, one conduit to the mast.
	var ht: Transform3D = _x(Vector3(4.9, 0, -0.6))
	b.box("concrete", Vector3(3.2, 0.3, 2.8), ht * _x(Vector3(0, 0.15, 0)), 0.06)
	b.box("paint:main", Vector3(2.7, 2.3, 2.3), ht * _x(Vector3(0, 1.45, 0)), 0.22, 2)
	b.box("paint:frame", Vector3(2.76, 0.3, 2.36), ht * _x(Vector3(0, 0.45, 0)), 0.06)
	b.box("paint:frame", Vector3(2.3, 0.14, 1.9), ht * _x(Vector3(0, 2.64, 0)), 0.04)
	KitProps.hatch(b, ht * _x(Vector3(0.5, 0.3, 1.15)), Vector2(0.85, 1.75), state)
	KitProps.vent(b, ht * _x(Vector3(-0.75, 0.75, 1.15)), Vector2(0.7, 0.5), "paint:frame")
	b.box("dark_steel", Vector3(0.6, 0.42, 0.05), ht * _x(Vector3(-0.75, 1.85, 1.16)), 0.012)
	for k: int in 3:
		var bh: float = 0.08 + 0.08 * k
		b.box("trim:cool", Vector3(0.09, bh, 0.03), ht * _x(Vector3(-0.91 + k * 0.16, 1.71 + bh * 0.5, 1.19)), 0.008)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(4.0, 2.7, -0.6), Vector3(4.0, 3.5, -0.6), Vector3((rad.call(3.5) as float) - 0.05, 3.5, -0.1)]), 0.11, "paint:pipe")
	d.solids.append([ht.origin + Vector3(0, 1.4, 0), Vector3(2.9, 2.8, 2.5)])
	for k: int in 3:
		var ga: float = TAU * k / 3.0 + 2.6
		var gd := Vector3(cos(ga), 0, sin(ga))
		var an: Vector3 = gd * 6.0
		b.box("concrete", Vector3(1.1, 0.7, 1.1), _x(an + Vector3(0, 0.35, 0), Vector3(0, rad_to_deg(-ga), 0)), 0.08)
		b.box("paint:frame", Vector3(0.7, 0.12, 0.7), _x(an + Vector3(0, 0.74, 0), Vector3(0, rad_to_deg(-ga), 0)), 0.03)
		var foot: Vector3 = an + Vector3(0, 0.76, 0)
		var head: Vector3 = gd * ((rad.call(jy) as float) + 0.05) + Vector3(0, jy, 0)
		var ld: Vector3 = (head - foot).normalized()
		b.rod("paint:frame", foot, head, 0.2, 12)
		b.add("paint:main", KitMesh.bevel_cylinder(0.27, 0.5, 0.05, 12), KitMesh.look_y(foot + ld * 0.25, ld))
		b.add("paint:main", KitMesh.bevel_cylinder(0.27, 0.5, 0.05, 12), KitMesh.look_y(head - ld * 1.3, ld))
		d.solids.append([an + Vector3(0, 0.4, 0), Vector3(1.1, 0.8, 1.1)])
	if state == "broken":
		for k: int in 3:
			var ry: float = 5.0 + k * 6.5
			b.box("rusty", Vector3(0.5, 1.1, 0.06), _yaw(0.3 + k * 2.3) * _x(Vector3(0, ry, (rad.call(ry) as float) + 0.01)), 0.02)
		KitProps.debris(b, _x(Vector3(0, 0, 3.0)), 3.5, 10)
	else:
		b.lights.append({"pos": _yaw(0.5) * Vector3(0, dk + 1.5, dr), "color": KitMat.GLOW["warm"], "range": 10.0, "energy": 1.1})
		if state == "restored":
			KitProps.planter(b, _x(Vector3(-3.3, 0, 2.6), Vector3(0, 30, 0)), 2.0, state)
	d.kiosk = Vector3(0.6, 0, 4.4)
	d.top = Vector3(0, h + 2.1, 0)
	# The scanner on the tip: a flat bar that turns when the mast is awake, the warning light above it.
	d.spin_at = Vector3(0, h + 0.35, 0)
	d.spin_axis = Vector3.UP
	d.spin_speed = _f(c, "spin", 0.7)
	d.spin_mesh = KitMesh.cached("landmark:scanner:%s:%d" % [state, pal.hash()], func() -> Resource:
		var w := KitMesh.Builder.new(seed_ + 9, pal, state)
		w.cyl("paint:frame", 0.2, 0.5, Transform3D.IDENTITY, 0.04, 12)
		var bar: Transform3D = _x(Vector3(0, 0.78, 0.06), Vector3(-8, 0, 16 if state == "broken" else 0))
		w.box("paint:frame", Vector3(0.3, 0.3, 0.3), _x(Vector3(0, 0.62, -0.06)), 0.05)
		w.box("paint:accent", Vector3(2.2, 0.56, 0.16), bar, 0.06, 2)
		w.cyl("paint:frame", 0.07, 0.42, _x(Vector3(0, 1.0, -0.06)), 0.02, 8)
		w.add("trim:red", KitMesh.bevel_cylinder(0.15, 0.24, 0.05, 10), _x(Vector3(0, 1.4, -0.06)))
		return w.commit()) as ArrayMesh


# --- Big wheel (Fairground) ------------------------------------------------------------------------
# A fairground wheel: two latticed rims tied together, twelve pairs of tube spokes and crossed
# tension rods to the hub flanges, carried by two braced A-frames. Twelve round cabins with a roof
# and a window band ride outside the rims on forks, each turning on its own axle so it stays level. You board from a raised deck under the lowest cabin; the drive sits on the rear
# bearing and takes its power from the cabinet at the foot.

static func _ferris(b: KitMesh.Builder, d: Data, state: String, c: Dictionary, pal: Dictionary, seed_: int) -> void:
	var r: float = _f(c, "radius", 8.5)
	var n: int = int(_f(c, "gondolas", 12.0))
	var broken: bool = state == "broken"
	var hy: float = r + 3.1
	var hz: float = 1.9
	var cab_r: float = 0.9                     # cabin drum radius
	var gr: float = r - 0.45                   # cabin axles (the cabins' tops stay under d.top)
	var rim: float = gr - cab_r - 0.3          # rim centre line: clear of the turning cabins
	# The base slab, with the old steps up at the back.
	b.box("concrete", Vector3(13.0, 0.5, 5.4), _x(Vector3(0, 0.25, 0)), 0.1)
	KitProps.stairs(b, _yaw(PI) * _x(Vector3(0, 0, -3.5)), 0.5, 0.8, 1.8, "paint:rail", state)
	d.solids.append([Vector3(0, 0.25, 0), Vector3(13.0, 0.5, 5.4)])
	# Legs: two pairs of fat tubes up to the bearing housings, collars at foot and head.
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var ft := Vector3(sx * 4.8, 0.5, sz * (hz + 0.5))
			var head := Vector3(sx * 0.25, hy, sz * hz)
			b.box("paint:frame", Vector3(1.05, 0.16, 1.05), _x(ft + Vector3(0, 0.08, 0)), 0.04)
			b.rod("paint:frame", ft + Vector3(0, 0.1, 0), head, 0.25, 14)
			b.add("paint:main", KitMesh.bevel_cylinder(0.31, 0.5, 0.04, 14), KitMesh.look_y(ft.lerp(head, 0.03), head - ft))
			# Bolted flanges where the leg's sections meet, gussets and anchor bolts at the foot.
			for t: float in [0.36, 0.68]:
				b.add("paint:frame", KitMesh.bevel_cylinder(0.36, 0.05, 0.012, 14), KitMesh.look_y(ft.lerp(head, t), head - ft))
				b.add("paint:frame", KitMesh.bevel_cylinder(0.36, 0.05, 0.012, 14), KitMesh.look_y(ft.lerp(head, t + 0.0065), head - ft))
			for q: int in 4:
				var qa: float = TAU * (q + 0.5) / 4.0
				b.add("dark_steel", KitMesh.bevel_cylinder(0.045, 0.12, 0.012, 6), _x(ft + Vector3(cos(qa) * 0.58, 0.16, sin(qa) * 0.58)))
				b.box("paint:frame", Vector3(0.38, 0.4, 0.035), Transform3D(Basis(Vector3.UP, qa), ft + Vector3(cos(qa) * 0.3, 0.32, -sin(qa) * 0.3)), 0.008)
			d.solids.append([ft + Vector3(0, 1.0, 0), Vector3(1.0, 2.0, 1.0)])
		# The A-frame's bracing, clear above the heads on the boarding deck.
		var fl := Vector3(-4.8, 0.5, sz * (hz + 0.5))
		var fr := Vector3(4.8, 0.5, sz * (hz + 0.5))
		var hl := Vector3(-0.25, hy, sz * hz)
		var hr := Vector3(0.25, hy, sz * hz)
		for t: float in [0.47, 0.76]:
			b.rod("paint:frame", fl.lerp(hl, t), fr.lerp(hr, t), 0.1, 10)
		b.rod("paint:frame", fl.lerp(hl, 0.47), fr.lerp(hr, 0.76), 0.055, 8)
		if not (broken and sz < 0.0):
			b.rod("paint:frame", fr.lerp(hr, 0.47), fl.lerp(hl, 0.76), 0.055, 8)
		b.add("paint:main", KitMesh.bevel_cylinder(1.0, 0.75, 0.1, 20), _x(Vector3(0, hy, sz * (hz - 0.375)), Vector3(sz * 90.0, 0, 0)))
	b.rod("dark_steel", Vector3(0, hy, -hz), Vector3(0, hy, hz), 0.4, 14)
	b.add("paint:frame", KitMesh.bevel_cylinder(0.66, 0.08, 0.03, 20), _x(Vector3(0, hy, hz + 0.375), Vector3(90, 0, 0)))
	b.add("paint:accent", KitMesh.bevel_cylinder(0.4, 0.08, 0.03, 20), _x(Vector3(0, hy, hz + 0.455), Vector3(90, 0, 0)))
	# The drive: a motor on the rear bearing, fed by a conduit up the leg from the power cabinet.
	b.add("paint:frame", KitMesh.bevel_cylinder(0.62, 0.95, 0.08, 16), _x(Vector3(0, hy, -hz - 0.375), Vector3(-90, 0, 0)))
	var leg0 := Vector3(4.8, 0.5, -hz - 0.5)
	var leg1 := Vector3(0.25, hy, -hz)
	var off := Vector3(0.1, 0, -0.46)
	if not broken:
		b.tube("paint:pipe", PackedVector3Array([Vector3(3.3, 2.1, -2.45), Vector3(3.3, 2.5, -2.86), leg0.lerp(leg1, 0.26) + off, leg0.lerp(leg1, 0.93) + off, Vector3(0.45, hy - 0.2, -hz - 0.9)]), 0.09, 8, 0.3)
		for k: int in 3:
			b.box("paint:frame", Vector3(0.3, 0.14, 0.6), _x(leg0.lerp(leg1, 0.34 + k * 0.25) + off * 0.5), 0.03)
	b.box("paint:frame", Vector3(2.0, 0.2, 1.4), _x(Vector3(2.6, 0.6, -2.0)), 0.04)
	b.box("paint:main", Vector3(1.9, 1.34, 1.3), _x(Vector3(2.6, 1.37, -2.0)), 0.12, 2)
	b.box("paint:frame", Vector3(2.0, 0.12, 1.4), _x(Vector3(2.6, 2.09, -2.0)), 0.04)
	b.box("paint:frame", Vector3(0.04, 1.1, 0.03), _x(Vector3(2.6, 1.37, -2.655)), 0.008)   # door seam
	b.box("paint:frame", Vector3(0.7, 0.3, 0.04), _x(Vector3(3.0, 1.0, -2.65)), 0.01)        # louvre
	b.decal("label_power", Vector2(0.9, 0.225), _x(Vector3(2.6, 1.8, -2.655), Vector3(0, 180, 0)))
	d.solids.append([Vector3(2.6, 1.3, -2.0), Vector3(2.0, 1.7, 1.4)])
	# A caged ladder up the front left leg to the bearing.
	var la := Vector3(-4.8, 0.5, hz + 0.5)
	var lb := Vector3(-0.25, hy, hz)
	var along: Vector3 = (lb - la).normalized()
	var out: Vector3 = Vector3(0, 0, 1)
	var wide: Vector3 = along.cross(out).normalized() * 0.2
	var l0: Vector3 = la.lerp(lb, 0.06) + out * 0.42
	var l1: Vector3 = la.lerp(lb, 0.95) + out * 0.42
	for sw: float in [-1.0, 1.0]:
		b.rod("paint:rail", l0 + wide * sw, l1 + wide * sw, 0.026, 6)
	var rungs: int = int(l0.distance_to(l1) / 0.36)
	for k: int in rungs:
		if broken and (k % 9 == 4 or k % 13 == 7):
			continue
		var m: Vector3 = l0.lerp(l1, (k + 0.5) / rungs)
		b.rod("paint:rail", m - wide, m + wide, 0.016, 5)
	for k: int in 5:
		var m: Vector3 = l0.lerp(l1, 0.05 + k * 0.22)
		b.rod("paint:rail", m, m - out * 0.24, 0.03, 6)
	# The boarding deck under the lowest cabin: two posts, a railing, steps down to the slab.
	var dk: float = hy - gr - cab_r + 0.05
	for sx: float in [-1.0, 1.0]:
		b.rod("paint:frame", Vector3(sx * 1.6, 0.5, 1.8), Vector3(sx * 1.6, dk - 0.1, 1.8), 0.16, 10)
		b.add("paint:main", KitMesh.bevel_cylinder(0.22, 0.3, 0.04, 10), _x(Vector3(sx * 1.6, 0.5, 1.8)))
		b.box("paint:frame", Vector3(0.24, 0.2, 1.3), _x(Vector3(sx * 1.6, dk - 0.2, 1.8)), 0.04)
	b.box("dark_steel", Vector3(5.0, 0.12, 1.4), _x(Vector3(0, dk - 0.06, 1.8)), 0.03)
	b.box("hazard", Vector3(5.0, 0.13, 0.12), _x(Vector3(0, dk - 0.06, 1.14)), 0.02)   # the edge by the moving cabins
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(-2.45, dk, 2.45), Vector3(2.45, dk, 2.45), 1.0, "paint:rail", state)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(2.45, dk, 2.45), Vector3(2.45, dk, 1.25), 1.0, "paint:rail", state)
	KitProps.stairs(b, _x(Vector3(-2.5 - (dk - 0.5) * 1.45, 0.5, 1.55), Vector3(0, 90, 0)), dk - 0.5, (dk - 0.5) * 1.45, 0.7, "paint:rail", state)
	# The gate cabin beside the slab: a shell box with a window band under a flat canopy.
	var booth: Transform3D = _x(Vector3(-7.6, 0.0, 1.2))
	b.box("concrete", Vector3(2.3, 0.16, 2.2), booth * _x(Vector3(0, 0.08, 0.1)), 0.04)
	b.box("paint:main", Vector3(1.6, 1.9, 1.4), booth * _x(Vector3(0, 1.1, 0)), 0.14, 2)
	b.box("dark_steel", Vector3(1.64, 0.62, 1.2), booth * _x(Vector3(0, 1.4, 0.12)), 0.03)
	b.box("glass", Vector3(1.66, 0.5, 1.08), booth * _x(Vector3(0, 1.4, 0.14)), 0.02)
	b.box("paint:accent", Vector3(1.3, 0.08, 0.3), booth * _x(Vector3(0, 1.02, 0.8)), 0.03)   # the counter
	b.box("paint:frame", Vector3(2.0, 0.14, 2.1), booth * _x(Vector3(0, 2.12, 0.25)), 0.05)
	d.solids.append([booth.origin + Vector3(0, 1.0, 0), Vector3(1.7, 2.0, 1.5)])
	if broken:
		# A cabin that came down, rust on the housings, scrap on the slab.
		var fall: Transform3D = _x(Vector3(3.9, 1.2, 0.2), Vector3(0, 15, 80))
		for part: Array in [["paint:main", [0.5, -0.86, 0.6, -0.74, 0.7, -0.55, 0.76, -0.14]], ["paint:frame", [0.0, -0.9, 0.46, -0.9, 0.5, -0.84]],
				["paint:frame", [0.76, -0.14, 0.8, -0.13, 0.8, -0.08, 0.7, -0.07]], ["dark_steel", [0.7, -0.07, 0.62, -0.5, 0.0, -0.55]],
				["paint:frame", [0.69, 0.4, 0.84, 0.4, 0.86, 0.43, 0.84, 0.47]], ["paint:accent", [0.84, 0.47, 0.62, 0.6, 0.34, 0.69, 0.0, 0.74]]]:
			var pts := PackedVector3Array()
			for q: int in (part[1] as Array).size() / 2:
				pts.append(Vector3(part[1][q * 2], part[1][q * 2 + 1], 0))
			b.add(part[0], KitMesh.lathe(pts, 18), fall)
		for q: int in 10:
			var qa: float = TAU * q / 10.0
			b.rod("paint:frame", fall * Vector3(cos(qa) * 0.725, -0.1, sin(qa) * 0.725), fall * Vector3(cos(qa) * 0.705, 0.42, sin(qa) * 0.705), 0.026, 5)
		b.box("rusty", Vector3(0.8, 0.6, 0.06), _x(Vector3(0.3, hy - 0.2, hz + 0.36), Vector3(0, 0, -10)), 0.02)
		b.box("rusty", Vector3(0.06, 0.7, 0.8), booth * _x(Vector3(0.8, 0.8, -0.1), Vector3(6, 0, 0)), 0.02)
		KitProps.debris(b, _x(Vector3(1.5, 0.5, -0.3)), 3.5, 10)
	else:
		for sx: float in [-1.0, 1.0]:
			KitProps.lamp_post(b, _x(Vector3(sx * 6.1, 0.5, 2.3), Vector3(0, 180, 0)), 4.2, state)
	d.kiosk = Vector3(-2.2, 0, 3.7)
	d.top = Vector3(0, hy + r + 0.6, 0)
	# The wheel: a hub drum, six blade spokes, the rim, and a fork out to every cabin axle.
	d.spin_at = Vector3(0, hy, 0)
	d.spin_axis = Vector3.BACK
	d.spin_speed = _f(c, "spin", 0.12)
	d.spin_mesh = KitMesh.cached("landmark:wheel:%s:%.2f:%d:%d" % [state, r, n, pal.hash()], func() -> Resource:
		var w := KitMesh.Builder.new(seed_ + 3, pal, state)
		var ring: Callable = func(k: String, rad: float, z: float, thick: float, sides: int) -> void:
			var sec := PackedVector3Array()
			for q: int in sides + 1:
				var qa: float = -TAU * q / sides
				sec.append(Vector3(rad + cos(qa) * thick, sin(qa) * thick, 0))
			w.add(k, KitMesh.lathe(sec, 66), _x(Vector3(0, 0, z), Vector3(90, 0, 0)))
		var at: Callable = func(rad: float, step: float, z: float) -> Vector3:
			var a: float = TAU * step / 48.0
			return Vector3(cos(a) * rad, sin(a) * rad, z)
		var r_out: float = rim + 0.16
		var r_in: float = rim - 0.5
		var rz: float = 0.62
		var lost: Array[int] = []  # lattice bars that fell out
		if state == "broken":
			lost = [6, 7, 19, 31, 32, 33, 40]
		for sz: float in [-1.0, 1.0]:
			ring.call("paint:main", r_out, sz * rz, 0.085, 6)
			ring.call("paint:main", r_in, sz * rz, 0.07, 6)
			for i: int in 48:
				if lost.has(i):
					continue
				var up: bool = i % 2 == 0
				_bar(w, "paint:frame", at.call(r_in if up else r_out, i, sz * rz), at.call(r_out if up else r_in, i + 1, sz * rz), 0.036, 5)
			# The hub flange with its bolts, and a spoke with its crossed tension rods to every cabin bay.
			w.add("paint:main", KitMesh.bevel_cylinder(1.12, 0.09, 0.025, 28), _x(Vector3(0, 0, sz * 0.62 - 0.045), Vector3(90, 0, 0)))
			for i: int in 12:
				var a: float = TAU * i / 12.0
				var dir := Vector3(cos(a), sin(a), 0)
				var side := Vector3(-sin(a), cos(a), 0)
				var z := Vector3(0, 0, sz * rz)
				_bar(w, "paint:frame", dir * 0.95 + z, dir * r_in + z, 0.062, 8)
				w.box("paint:main", Vector3(0.34, 0.26, 0.05), Transform3D(Basis(Vector3.BACK, a), dir * 0.92 + z * 1.1), 0.01)
				w.box("paint:main", Vector3(0.3, 0.42, 0.04), Transform3D(Basis(Vector3.BACK, a), dir * (r_in - 0.02) + z), 0.01)
				if not (state == "broken" and i % 5 == 3):
					_bar(w, "dark_steel", dir * 0.9 + side * 0.3 + z, at.call(r_in, i * 4 + 2, sz * rz), 0.02, 5)
				if not (state == "broken" and i % 4 == 1):
					_bar(w, "dark_steel", dir * 0.9 - side * 0.3 + z, at.call(r_in, i * 4 - 2, sz * rz), 0.02, 5)
				w.add("dark_steel", KitMesh.bolt(0.055, 0.05), _x(Vector3(cos(a + 0.26) * 0.66, sin(a + 0.26) * 0.66, sz * 0.67), Vector3(sz * 90.0, 0, 0)))
			# Lamps round the outer chord, one at every second lattice joint.
			for i: int in range(0, 48, 2):
				if state == "broken" and i % 7 < 3:
					continue
				var a: float = TAU * i / 48.0
				w.box("trim:warm", Vector3(0.1, 0.17, 0.08), Transform3D(Basis(Vector3.BACK, a), at.call(r_out, i, sz * (rz + 0.1))), 0.02)
		# Ties between the two rims, square and diagonal by turns.
		for i: int in 24:
			if lost.has(i * 2):
				continue
			_bar(w, "paint:frame", at.call(r_out, i * 2, -rz), at.call(r_out, i * 2, rz), 0.045, 6)
			_bar(w, "paint:frame", at.call(r_in, i * 2, -rz), at.call(r_in, i * 2, rz), 0.038, 5)
			var flip: float = 1.0 if i % 2 == 0 else -1.0
			_bar(w, "paint:frame", at.call(r_out, i * 2, -rz * flip), at.call(r_out, i * 2 + 2, rz * flip), 0.026, 5)
		w.add("paint:frame", KitMesh.bevel_cylinder(0.72, 1.3, 0.06, 24), _x(Vector3(0, 0, -0.65), Vector3(90, 0, 0)))
		for i: int in n:
			if state == "broken" and [2, 7, 8].has(i):
				continue
			var a2: float = TAU * i / n
			var dir2 := Vector3(cos(a2), sin(a2), 0)
			for sz: float in [-1.0, 1.0]:
				# A fork leg of two tubes from the rim's chords, out round the cabin to its axle.
				var pin: Vector3 = dir2 * gr + Vector3(0, 0, sz * 1.1)
				var across := Vector3(-sin(a2), cos(a2), 0) * 0.42
				_bar(w, "paint:frame", dir2 * r_out + across + Vector3(0, 0, sz * rz), pin, 0.055, 7)
				_bar(w, "paint:frame", dir2 * r_out - across + Vector3(0, 0, sz * rz), pin, 0.055, 7)
				_bar(w, "paint:frame", dir2 * r_in + Vector3(0, 0, sz * rz), pin, 0.04, 6)
				w.add("paint:main", _cap(0.16, 0.22), _x(dir2 * gr + Vector3(0, 0, sz * 0.99), Vector3(sz * 90.0, 0, 0)))
		return w.commit()) as ArrayMesh
	# Cabins (origin on the axle): a round tub, a window band between posts and a shallow roof. Two
	# quiet tones on the tub, drawn as two MultiMeshes.
	d.gondola_r = gr
	d.gondola_n = n
	if broken:
		d.gondola_skip = [2, 7, 8]
	for key: String in ["gondola_a", "gondola_b"]:
		var gc: String = str(c.get(key, pal.get("main", "cream") if key == "gondola_a" else pal.get("accent", "teal")))
		if broken:  # sun-faded while the wheel sleeps
			gc = "#" + KitMat.color(gc).lerp(Color(0.5, 0.47, 0.42), 0.55).to_html(false)
		d.gondola_meshes.append(KitMesh.cached("landmark:cabin:%s:%s:%d" % [state, gc, pal.hash()], func() -> Resource:
			var g := KitMesh.Builder.new(seed_ + 11, pal, state)
			var lathe: Callable = func(k: String, pts: Array) -> void:
				var p := PackedVector3Array()
				for q: Vector2 in pts:
					p.append(Vector3(q.x, q.y, 0))
				g.add(k, KitMesh.lathe(p, 18))
			lathe.call("paint:frame", [Vector2(0.0, -0.9), Vector2(0.44, -0.9), Vector2(0.5, -0.86), Vector2(0.5, -0.8)])
			lathe.call("paint:" + gc, [Vector2(0.5, -0.82), Vector2(0.6, -0.74), Vector2(0.7, -0.55), Vector2(0.75, -0.34)])
			lathe.call("paint:frame", [Vector2(0.75, -0.34), Vector2(0.775, -0.33), Vector2(0.775, -0.29), Vector2(0.75, -0.28)])
			lathe.call("paint:main", [Vector2(0.75, -0.28), Vector2(0.76, -0.14)])
			lathe.call("paint:frame", [Vector2(0.76, -0.14), Vector2(0.8, -0.13), Vector2(0.8, -0.08), Vector2(0.71, -0.07)])
			lathe.call("glass", [Vector2(0.71, -0.08), Vector2(0.69, 0.42)])
			lathe.call("paint:frame", [Vector2(0.69, 0.4), Vector2(0.84, 0.4), Vector2(0.86, 0.43), Vector2(0.84, 0.47)])
			lathe.call("paint:" + gc, [Vector2(0.84, 0.47), Vector2(0.62, 0.6), Vector2(0.34, 0.69), Vector2(0.13, 0.72)])
			lathe.call("paint:frame", [Vector2(0.13, 0.7), Vector2(0.13, 0.78), Vector2(0.09, 0.82), Vector2(0.0, 0.83)])
			for q: int in 10:  # the window posts
				var qa: float = TAU * q / 10.0
				_bar(g, "paint:frame", Vector3(cos(qa) * 0.725, -0.1, sin(qa) * 0.725), Vector3(cos(qa) * 0.705, 0.42, sin(qa) * 0.705), 0.026, 4)
			# The door toward +Z's right hand: its two shut lines, hinges and handle.
			for sd: float in [-1.0, 1.0]:
				var qa: float = PI * 0.5 + sd * 0.31
				_bar(g, "dark_steel", Vector3(cos(qa) * 0.585, -0.76, sin(qa) * 0.585), Vector3(cos(qa) * 0.757, -0.33, sin(qa) * 0.757), 0.013, 4)
				_bar(g, "dark_steel", Vector3(cos(qa) * 0.757, -0.3, sin(qa) * 0.757), Vector3(cos(qa) * 0.765, -0.14, sin(qa) * 0.765), 0.013, 4)
			g.box("dark_steel", Vector3(0.14, 0.035, 0.05), _x(Vector3(-0.13, -0.21, 0.765)), 0.01)
			for sz: float in [-1.0, 1.0]:
				# The hanger down each end from the axle's bearing to the tub, and up to the roof.
				g.box("paint:frame", Vector3(0.15, 0.86, 0.05), _x(Vector3(0, 0.02, sz * 0.83)), 0.012)
				g.add("paint:frame", _cap(0.14, 0.16), _x(Vector3(0, 0, sz * 0.83), Vector3(sz * 90.0, 0, 0)))
				g.box("dark_steel", Vector3(0.95, 0.05, 0.26), _x(Vector3(0, -0.36, sz * 0.42)), 0.02)  # the benches
			lathe.call("trim:warm", [Vector2(0.862, 0.415), Vector2(0.872, 0.43), Vector2(0.862, 0.445)])  # the cabin light, under the eave
			return g.commit()) as ArrayMesh)


## A strut whose ends are buried in other parts: a tube without caps, half a rod's triangles.
static func _bar(b: KitMesh.Builder, key: String, a: Vector3, e: Vector3, radius: float, sides: int) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(radius, 0, 1), Vector3(radius, a.distance_to(e), 1)]), sides), KitMesh.look_y(a, e - a))


## A bearing cap standing on y = 0, chamfered at the outer edge and open underneath.
static func _cap(radius: float, height: float) -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(radius, 0, 1), Vector3(radius, height * 0.8, 1), Vector3(radius * 0.8, height, 1), Vector3(0, height, 1)]), 12)


# --- Tall stack (Stack Works) ----------------------------------------------------------------------
# A process stack: a tapered shell in three long sections on a graphite plenum, a sampling deck at
# the upper joint, a scrubber unit with one fat insulated duct, two capsule fuel tanks at its foot.

static func _smokestack(b: KitMesh.Builder, d: Data, state: String, c: Dictionary) -> void:
	var h: float = _f(c, "height", 26.0)
	var r0: float = 2.0
	var r1: float = 1.3
	var y0: float = 2.8
	var rad: Callable = func(y: float) -> float: return lerpf(r0, r1, clampf((y - y0) / (h - y0), 0.0, 1.0))
	b.cyl("concrete", 3.0, 0.8, _x(Vector3.ZERO, Vector3(0, 22.5, 0)), 0.12, 8)
	# The plenum drum the duct and the fuel lines feed, then the shell and its open rim.
	var drum := PackedVector3Array([Vector3(0, 0.8, 0), Vector3(2.3, 0.8, 0), Vector3(2.3, 2.3, 0), Vector3(r0 + 0.04, y0 + 0.1, 0), Vector3(0, y0 + 0.1, 0)])
	b.add("paint:frame", KitMesh.lathe(drum, 24), Transform3D.IDENTITY)
	var body := PackedVector3Array([Vector3(0, y0, 0), Vector3(r0, y0, 0), Vector3(r1, h, 0), Vector3(0, h, 0)])
	b.add("paint:main", KitMesh.lathe(body, 28), Transform3D.IDENTITY)
	var rim := PackedVector3Array([Vector3(0, h - 0.5, 0), Vector3(r1 + 0.08, h - 0.5, 0), Vector3(r1 + 0.14, h + 0.6, 0), Vector3(r1 - 0.14, h + 0.6, 0), Vector3(r1 - 0.14, h + 0.05, 0), Vector3(0, h + 0.05, 0)])
	b.add("paint:frame", KitMesh.lathe(rim, 28), Transform3D.IDENTITY)
	b.cyl("dark_steel", r1 - 0.15, 0.05, _x(Vector3(0, h + 0.03, 0)), 0.01, 20)
	# Collar rings where the three sections are bolted together; the deck sits on the upper one.
	var j1: float = y0 + (h - y0) / 3.0
	var dk: float = y0 + (h - y0) * 2.0 / 3.0
	for y: float in [y0 + 0.3, j1, dk - 0.5]:
		b.cyl("paint:frame", (rad.call(y) as float) + 0.09, 0.4, _x(Vector3(0, y - 0.2, 0)), 0.04, 28)
	# The one accent: a belt under the rim.
	var belt := PackedVector3Array([Vector3(0, h - 3.6, 0), Vector3((rad.call(h - 3.6) as float) + 0.04, h - 3.6, 0), Vector3((rad.call(h - 2.1) as float) + 0.04, h - 2.1, 0), Vector3(0, h - 2.1, 0)])
	b.add("paint:accent", KitMesh.lathe(belt, 28), Transform3D.IDENTITY)
	_deck(b, dk, (rad.call(dk) as float) + 1.2, state, 14)
	# The ladder from the footing up to the deck, and the analyser it is there for.
	var la: float = deg_to_rad(-14.0)
	var lean: float = rad_to_deg(atan2(2.42 - (rad.call(dk) as float) - 0.12, dk - 0.8))
	KitProps.ladder(b, _yaw(la) * _x(Vector3(0, 0.8, 2.42), Vector3(-lean, 0, 0)), dk - 0.9)
	var an: Transform3D = _yaw(deg_to_rad(28.0)) * _x(Vector3(0, dk, (rad.call(dk) as float) + 0.3))
	b.box("paint:frame", Vector3(0.8, 1.0, 0.56), an * _x(Vector3(0, 0.5, 0)), 0.06)
	b.box("dark_steel", Vector3(0.5, 0.26, 0.04), an * _x(Vector3(0, 0.68, 0.285)), 0.01)
	b.box("trim:cool", Vector3(0.4, 0.16, 0.04), an * _x(Vector3(0, 0.68, 0.295)), 0.01)
	b.rod("paint:pipe", an * Vector3(0, 1.0, 0), an * Vector3(0, 1.5, 0), 0.06, 8)
	b.rod("paint:pipe", an * Vector3(0, 1.5, 0), an * Vector3(0, 1.5, -0.4), 0.06, 8)
	# The one warning light, on a stub at the rim.
	b.rod("paint:frame", Vector3(0, h + 0.5, r1), Vector3(0, h + 1.2, r1), 0.05, 8)
	b.add("trim:red", KitMesh.bevel_cylinder(0.15, 0.24, 0.04, 10), _x(Vector3(0, h + 1.2, r1)))
	d.solids.append([Vector3(0, 2.2, 0), Vector3(4.7, 4.4, 4.7)])
	# The scrubber unit on the right: one sealed housing, a service door, an intake louvre, and
	# the fat insulated duct that carries its gas into the stack.
	var hs: Transform3D = _x(Vector3(5.0, 0, -0.2))
	b.box("concrete", Vector3(4.6, 0.3, 4.2), hs * _x(Vector3(0, 0.15, 0)), 0.06)
	b.box("paint:frame", Vector3(4.0, 0.8, 3.6), hs * _x(Vector3(0, 0.7, 0)), 0.06)
	b.box("paint:main", Vector3(4.06, 2.7, 3.66), hs * _x(Vector3(0, 2.4, 0)), 0.24, 2)
	KitProps.hatch(b, hs * _x(Vector3(-0.9, 0.3, 1.86)), Vector2(1.1, 2.0), state, "paint:frame")
	KitProps.vent(b, hs * _x(Vector3(0.95, 1.75, 1.86)), Vector2(1.3, 1.0), "paint:frame")
	b.cyl("paint:frame", 0.86, 0.34, _x(Vector3(4.4, 3.7, -0.2)), 0.06, 20)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(4.4, 3.9, -0.2), Vector3(4.4, 6.2, -0.2), Vector3(1.5, 6.2, -0.2)]), 0.62, "paint:main")
	b.cyl("paint:frame", 0.9, 0.34, _x(Vector3(2.32, 6.2, -0.2), Vector3(0, 0, 90)), 0.05, 20)
	d.solids.append([hs.origin + Vector3(0, 2.0, 0), Vector3(4.2, 4.0, 3.9)])
	# The fuel tanks on the left, piped into the plenum: sealed capsules, still full.
	var fill: float = 1.0 if state == "restored" else 0.9
	for tk: Array in [[Vector3(-4.6, 0, 1.2), 1.5, 3.9], [Vector3(-4.9, 0, -2.6), 1.2, 3.1]]:
		var tp: Vector3 = tk[0]
		var tr: float = tk[1]
		var th: float = tk[2]
		var cr: float = tr * 0.55
		b.cyl("paint:frame", tr * 0.8, 0.5 + cr * 0.5, _x(tp), 0.05, 20)
		var cap := PackedVector3Array([Vector3(0, 0.5, 0)])
		for k: int in range(1, 7):
			var a: float = deg_to_rad(-90.0 + 90.0 * k / 6.0)
			cap.append(Vector3(tr * cos(a), 0.5 + cr + cr * sin(a), 0))
		for k: int in 7:
			var a: float = deg_to_rad(90.0 * k / 6.0)
			cap.append(Vector3(maxf(tr * cos(a), 0.0), 0.5 + th - cr + cr * sin(a), 0))
		b.add("paint:main", KitMesh.lathe(cap, 24), _x(tp))
		b.cyl("paint:frame", tr + 0.03, 0.07, _x(tp + Vector3(0, 0.5 + th * 0.5, 0)), 0.015, 24)
		b.cyl("dark_steel", 0.3, 0.2, _x(tp + Vector3(0, 0.5 + th - 0.05, 0)), 0.04, 14)
		# Sight gauge with a float mark.
		var gh: float = th - cr * 2.0 - 0.3
		b.box("dark_steel", Vector3(0.26, gh + 0.16, 0.1), _x(tp + Vector3(0, 0.5 + th * 0.5, tr + 0.02)), 0.03)
		b.box("glass", Vector3(0.12, gh, 0.04), _x(tp + Vector3(0, 0.5 + th * 0.5, tr + 0.07)), 0.012)
		b.box("paint:accent", Vector3(0.2, 0.08, 0.05), _x(tp + Vector3(0, 0.5 + th * 0.5 + gh * (fill - 0.5) * 0.9, tr + 0.085)), 0.012)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-3.1, 1.3, 1.2), Vector3(-2.3, 1.3, 1.2)]), 0.16, "paint:pipe")
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-3.9, 1.0, -2.2), Vector3(-2.8, 1.0, -2.2), Vector3(-2.8, 1.0, -0.6), Vector3(-2.2, 1.0, -0.6)]), 0.13, "paint:pipe")
	d.solids.append([Vector3(-4.6, 2.2, 1.2), Vector3(3.0, 4.4, 3.0)])
	d.solids.append([Vector3(-4.9, 1.8, -2.6), Vector3(2.4, 3.6, 2.4)])
	if state == "broken":
		for k: int in 4:
			var py: float = 5.0 + k * 3.4
			b.box("rusty", Vector3(1.0, 1.3, 0.06), _yaw(0.5 + k * 1.3) * _x(Vector3(0, py, (rad.call(py) as float) + 0.02), Vector3(-1.7, 0, 7.0 * (k - 1.5))), 0.02)
		b.box("rusty", Vector3(1.2, 0.9, 0.06), hs * _x(Vector3(1.1, 3.1, 1.83), Vector3(0, 0, 4)), 0.02)
		KitProps.debris(b, _x(Vector3(0, 0, 3.6)), 4.0, 12)
		KitProps.barrel(b, _x(Vector3(-2.2, 0, 3.4)), "paint:barrel", true)
	else:
		for k: int in 3:
			KitProps.barrel(b, _x(Vector3(-2.4 + k * 0.7, 0, 3.3 + (k % 2) * 0.3)))
		b.lights.append({"pos": Vector3(0, h + 1.5, 0), "color": KitMat.GLOW["red"], "range": 10.0, "energy": 1.2})
		if state == "restored":
			KitProps.planter(b, _x(Vector3(6.0, 0, 2.7)), 2.0, state)
	d.kiosk = Vector3(1.0, 0, 4.6)
	d.top = Vector3(0, h + 1.3, 0)


# --- Tower crane (Crane Court) ---------------------------------------------------------------------
# A slewing crane: a closed tube mast in bolted sections, a slewing ring, and on it the turning
# part: machinery housing, one box jib with its trolley and hook, a counterweight, a king post
# whose two ties hold the jib up.

static func _tower_crane(b: KitMesh.Builder, d: Data, state: String, c: Dictionary, pal: Dictionary, seed_: int) -> void:
	var h: float = _f(c, "height", 20.0)
	var jib: float = _f(c, "jib", 13.0)
	var mr: float = 0.62                    # mast radius
	b.box("concrete", Vector3(4.2, 0.8, 4.2), _x(Vector3(0, 0.4, 0)), 0.1)
	# The mast: a base flange, a tube in three sections with a collar at each joint, a cone that
	# spreads the load into the slewing ring.
	b.cyl("paint:frame", 1.3, 0.4, _x(Vector3(0, 0.8, 0)), 0.07, 24)
	b.cyl("paint:frame", mr, h - 1.1, _x(Vector3(0, 1.1, 0)), 0.02, 24)
	for k: int in 3:
		var cy: float = 1.2 + (h - 2.4) * k / 3.0
		b.add("paint:main", KitMesh.bevel_cylinder(mr + 0.09, 0.56, 0.05, 24), _x(Vector3(0, cy, 0)))
	b.add("paint:frame", KitMesh.lathe(PackedVector3Array([Vector3(0, h - 1.4, 0), Vector3(mr, h - 1.4, 0), Vector3(1.2, h, 0), Vector3(0, h, 0)]), 24), Transform3D.IDENTITY)
	b.cyl("dark_steel", 1.3, 0.4, _x(Vector3(0, h, 0)), 0.08, 24)
	b.cyl("hazard", 1.33, 0.1, _x(Vector3(0, h + 0.15, 0)), 0.02, 24)  # the ring turns
	# The drive cabinet on the footing and its conduit up the mast.
	b.box("paint:main", Vector3(1.3, 1.5, 0.9), _x(Vector3(1.3, 1.55, -1.25)), 0.12, 2)
	KitProps.vent(b, _x(Vector3(1.3, 1.25, -0.78)), Vector2(0.9, 0.6), "paint:frame")
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(1.3, 2.3, -1.25), Vector3(1.3, 2.9, -1.25), Vector3(0.5, 2.9, -0.5), Vector3(0.5, h - 1.2, -0.5)]), 0.07, "paint:pipe", false)
	KitProps.ladder(b, _yaw(deg_to_rad(-40.0)) * _x(Vector3(0, 0.8, mr)), h - 2.7)
	b.box("paint:frame", Vector3(0.5, 0.18, 0.4), _x(Vector3(0, h - 2.2, mr + 0.28), Vector3(25, 0, 0)), 0.05)
	b.box("trim:warm", Vector3(0.4, 0.04, 0.3), _x(Vector3(0, h - 2.31, mr + 0.33), Vector3(25, 0, 0)), 0.012)
	d.solids.append([Vector3(0, 1.6, 0), Vector3(4.2, 3.2, 4.2)])
	if state == "broken":
		b.box("rusty", Vector3(0.9, 0.7, 0.06), _x(Vector3(1.3, 1.7, -0.79), Vector3(0, 0, 6)), 0.02)
		KitProps.debris(b, _x(Vector3(0, 0, 3.2)), 3.0, 10)
		KitProps.crate_stack(b, _x(Vector3(-3.2, 0, 2.6)), 3, state)
	else:
		KitProps.crate_stack(b, _x(Vector3(-3.2, 0, 2.6)), 4, state)
		b.lights.append({"pos": Vector3(0, h - 2.0, 2.0), "color": KitMat.GLOW["warm"], "range": 14.0, "energy": 1.6})
	d.kiosk = Vector3(1.6, 0, 3.6)
	d.top = Vector3(0, h + 5.4, 0)
	# Everything above the slewing ring turns slowly once the hub is awake: housing, king post, jib, hook.
	d.spin_at = Vector3(0, h + 0.4, 0)
	d.spin_axis = Vector3.UP
	d.spin_speed = _f(c, "spin", 0.06)
	d.spin_mesh = KitMesh.cached("landmark:jib:%s:%.1f:%d" % [state, jib, pal.hash()], func() -> Resource:
		var j := KitMesh.Builder.new(seed_ + 21, pal, state)
		var broken: bool = state == "broken"
		var by: float = 2.5                 # centre line of the jib beam
		var cj: float = jib * 0.42          # counter-jib length
		var jh: float = jib * 0.45          # where the jib's two sections join
		var ol: float = jib - jh
		# Turntable and machinery housing (slewing motor and hoist winch), a sensor window toward the hook,
		# a service door on the side.
		j.cyl("paint:frame", 1.2, 0.36, Transform3D.IDENTITY, 0.06, 24)
		j.box("paint:main", Vector3(3.3, 1.72, 2.0), _x(Vector3(-0.45, 1.2, 0)), 0.22, 2)
		j.box("dark_steel", Vector3(0.1, 0.5, 1.5), _x(Vector3(1.2, 1.3, 0)), 0.04)
		j.box("glass", Vector3(0.1, 0.38, 1.36), _x(Vector3(1.23, 1.3, 0)), 0.03)
		j.box("paint:frame", Vector3(1.1, 1.0, 0.08), _x(Vector3(-1.2, 1.2, 1.0)), 0.03)  # service door
		j.box("dark_steel", Vector3(0.08, 0.3, 0.06), _x(Vector3(-0.78, 1.2, 1.05)), 0.02)
		if broken:
			j.box("rusty", Vector3(1.0, 0.8, 0.06), _x(Vector3(0.3, 1.3, 1.01), Vector3(0, 0, -6)), 0.02)
		# The jib: one closed box beam, counter-jib and root in one piece, the outer section bolted on.
		# Broken, the outer tie has snapped and that section hangs.
		var ot: Transform3D = _x(Vector3(jh, by, 0), Vector3(0, 0, -rad_to_deg(atan2(1.6, ol)) if broken else 0.0))
		j.box("paint:main", Vector3(cj + jh, 0.9, 0.8), _x(Vector3((jh - cj) * 0.5, by, 0)), 0.1, 2)
		j.box("paint:main", Vector3(ol, 0.74, 0.68), ot * _x(Vector3(ol * 0.5, 0.0, 0)), 0.1, 2)
		j.box("paint:frame", Vector3(0.4, 1.02, 0.92), _x(Vector3(jh, by, 0)), 0.06)
		j.box("paint:frame", Vector3(0.3, 1.0, 0.9), _x(Vector3(-cj + 0.1, by, 0)), 0.06)
		# The trolley rail under the beam, an end stop at each end.
		j.box("paint:frame", Vector3(jh - 1.5, 0.16, 0.4), _x(Vector3((jh + 1.5) * 0.5, by - 0.5, 0)), 0.03)
		j.box("paint:frame", Vector3(ol - 0.2, 0.16, 0.4), ot * _x(Vector3(ol * 0.5 - 0.1, -0.42, 0)), 0.03)
		j.box("hazard", Vector3(0.2, 0.4, 0.74), _x(Vector3(1.6, by - 0.6, 0)), 0.05)
		j.box("hazard", Vector3(0.2, 0.4, 0.74), ot * _x(Vector3(ol - 0.14, -0.5, 0)), 0.05)
		# Counterweight slabs hung in a cradle under the counter-jib.
		for k: int in 2:
			j.box("concrete", Vector3(0.95, 1.5, 1.3), _x(Vector3(-cj + 0.8 + k * 1.1, by - 1.2, 0)), 0.08)
		j.box("paint:frame", Vector3(2.4, 0.16, 1.4), _x(Vector3(-cj + 1.35, by - 2.0, 0)), 0.04)
		# King post and the two ties that carry the jib; the warning light on top.
		var apex := Vector3(0, 4.85, 0)
		j.cyl("paint:frame", 0.2, apex.y - by - 0.4, _x(Vector3(0, by + 0.4, 0)), 0.03, 12)
		j.add("paint:main", KitMesh.bevel_cylinder(0.29, 0.34, 0.05, 12), _x(Vector3(0, by + 0.42, 0)))
		j.add("trim:red", KitMesh.bevel_cylinder(0.16, 0.26, 0.05, 10), _x(apex))
		var tie_a := Vector3(-cj + 0.7, by + 0.5, 0)
		var tie_b: Vector3 = ot * Vector3(ol * 0.55, 0.42, 0)
		j.rod("dark_steel", apex - Vector3(0, 0.15, 0), tie_a, 0.06, 8)
		j.box("paint:frame", Vector3(0.4, 0.2, 0.3), _x(tie_a - Vector3(0, 0.06, 0)), 0.04)
		j.box("paint:frame", Vector3(0.4, 0.2, 0.3), ot * _x(Vector3(ol * 0.55, 0.4, 0)), 0.04)
		if not broken:
			j.rod("dark_steel", apex - Vector3(0, 0.15, 0), tie_b, 0.06, 8)
		# Trolley (the accent), cables, hook block, hook.
		var tu: float = jib * 0.62 - jh
		j.box("paint:accent", Vector3(1.3, 0.56, 1.1), ot * _x(Vector3(tu, -0.78, 0)), 0.1, 2)
		var tp: Vector3 = ot * Vector3(tu, -1.0, 0)
		var hook_y: float = tp.y - 6.4
		for sz: float in [-0.22, 0.22]:
			j.rod("dark_steel", tp + Vector3(0, 0, sz), Vector3(tp.x, hook_y + 0.6, sz), 0.04, 6)
		j.box("paint:accent", Vector3(0.6, 0.78, 0.86), _x(Vector3(tp.x, hook_y + 0.3, 0)), 0.1, 2)
		j.add("dark_steel", KitMesh.bevel_cylinder(0.26, 0.7, 0.04, 14), _x(Vector3(tp.x - 0.35, hook_y + 0.36, 0), Vector3(0, 0, -90)))
		j.tube("dark_steel", PackedVector3Array([Vector3(tp.x, hook_y, 0), Vector3(tp.x, hook_y - 0.55, 0), Vector3(tp.x, hook_y - 0.85, 0.3), Vector3(tp.x, hook_y - 0.6, 0.55), Vector3(tp.x, hook_y - 0.35, 0.5)]), 0.1, 8, 0.2)
		return j.commit()) as ArrayMesh


# --- The last bus (Bus Depot) ----------------------------------------------------------------------
# The last transit pod at its stop: a low capsule with one window band right round, riding a
# guide rail on two enclosed bogies. It runs both ways, so both ends are the same. One sliding
# door on the hub's side. The stop is a canopy on two posts with a bench and a sign.

static func _old_bus(b: KitMesh.Builder, d: Data, state: String, c: Dictionary) -> void:
	var ln: float = _f(c, "length", 9.0)
	var broken: bool = state == "broken"
	var bt: Transform3D = _x(Vector3(0, 0.0, -0.6), Vector3(0, 0, -2.5) if broken else Vector3.ZERO)
	var rad: float = 1.25                      # half the body's width, and the round of its ends
	var rb: float = 0.45                       # the round of its roof and belly
	var y0: float = 0.8
	var y1: float = 3.1
	var xs: float = (ln - 0.6) * 0.5 - rad     # where the straight middle meets the round ends
	# The guide rail on the ground, a buffer at each end.
	b.box("concrete", Vector3(ln + 0.3, 0.28, 0.8), _x(Vector3(0, 0.14, -0.6)), 0.05)
	b.box("dark_steel", Vector3(ln + 0.3, 0.1, 0.34), _x(Vector3(0, 0.32, -0.6)), 0.03)
	for sx: float in [-1.0, 1.0]:
		b.box("paint:frame", Vector3(0.34, 0.75, 1.1), _x(Vector3(sx * (ln * 0.5 - 0.03), 0.5, -0.6)), 0.06)
		b.box("hazard", Vector3(0.05, 0.4, 0.9), _x(Vector3(sx * (ln * 0.5 - 0.215), 0.6, -0.6)), 0.012)
		# The bogies: closed boxes that grip the rail.
		b.box("paint:frame", Vector3(1.9, 0.56, 1.9), bt * _x(Vector3(sx * 2.5, 0.6, 0)), 0.12, 2)
		b.box("paint:main", Vector3(0.5, 0.2, 1.94), bt * _x(Vector3(sx * 2.5, 0.62, 0)), 0.04)
	b.box("dark_steel", Vector3(xs * 2.0, 0.3, 1.4), bt * _x(Vector3(0, 0.8, 0)), 0.05)
	# Body: a straight middle and two half-round ends with the same section.
	var prof := PackedVector3Array([Vector3(0, y0, 0)])
	prof.append_array(KitMesh.arc(Vector2(rad - rb, y0 + rb), rb, -90, 0, 5, 0.0))
	prof.append_array(KitMesh.arc(Vector2(rad - rb, y1 - rb), rb, 0, 90, 5, 0.0))
	prof.append(Vector3(0, y1, 0))
	var mid: Array = KitMesh.bevel_box(Vector3(xs * 2.0 + rb * 2.0, y1 - y0, rad * 2.0), rb, 5).duplicate()
	var wear: PackedColorArray = (mid[2] as PackedColorArray).duplicate()
	for i: int in wear.size():  # the big rounds are shell, not edges: they wear like the flat faces
		wear[i].r = 0.0
	mid[2] = wear
	b.add("paint:main", mid, bt * _x(Vector3(0, (y0 + y1) * 0.5, 0)))
	# The window band and the accent stripe run right round; both sit a touch proud of the shell.
	var bands: Array = [["dark_steel", 1.76, 2.56, 0.012], ["paint:#193748", 1.82, 2.5, 0.024], ["paint:#396074", 2.35, 2.5, 0.03], ["paint:accent", 1.46, 1.62, 0.014]]
	for sx: float in [-1.0, 1.0]:
		var et: Transform3D = bt * _x(Vector3(sx * xs, 0, 0), Vector3(0, sx * 90.0, 0))
		b.add("paint:main", KitMesh.lathe(prof, 16, 180.0), et)
		for bd: Array in bands:
			var rr: float = rad + float(bd[3])
			b.add(str(bd[0]), KitMesh.lathe(PackedVector3Array([Vector3(rr, bd[1], 0), Vector3(rr, bd[2], 0)]), 16, 180.0), et)
		b.box("paint:frame", Vector3(0.25, 0.22, 1.3), bt * _x(Vector3(sx * (xs + 1.15), 0.98, 0)), 0.06)   # coupling bar
		# Running lamps low on each end.
		for sz: float in [-0.6, 0.6]:
			b.add("trim:warm", KitMesh.bevel_cylinder(0.12, 0.12, 0.03, 12), bt * _x(Vector3(sx * (xs + 1.0), 1.15, sz), Vector3(0, 0, -sx * 90.0)))
	for bd: Array in bands:
		b.box(str(bd[0]), Vector3(xs * 2.0, float(bd[2]) - float(bd[1]), (rad + float(bd[3])) * 2.0), bt * _x(Vector3(0, (float(bd[1]) + float(bd[2])) * 0.5, 0)), 0.006)
	for k: int in 4:  # window posts
		var px: float = -xs + 0.1 + k * 1.3
		b.box("paint:main", Vector3(0.14, 0.86, rad * 2.0 + 0.08), bt * _x(Vector3(px, 2.16, 0)), 0.02)
		if broken and k % 2 == 1:
			b.box("rusty", Vector3(1.1, 0.66, 0.05), bt * _x(Vector3(px + 0.65, 2.16, rad + 0.03), Vector3(0, 0, 3)), 0.02)
	# The roof unit: cooling for the cabin.
	b.box("paint:main", Vector3(2.6, 0.24, 1.2), bt * _x(Vector3(-0.8, y1 + 0.06, 0)), 0.09, 2)
	b.box("paint:frame", Vector3(1.6, 0.1, 1.24), bt * _x(Vector3(-0.8, y1 + 0.06, 0)), 0.02)
	# The sliding door on the hub's side (+Z), its track above and a step below. Broken: stuck half open.
	var dx: float = 1.75
	var slide: float = -0.6 if broken else 0.0
	b.box("paint:frame", Vector3(1.44, 1.74, 0.1), bt * _x(Vector3(dx, 1.76, rad - 0.01)), 0.03)
	b.box("dark_steel", Vector3(1.26, 1.6, 0.1), bt * _x(Vector3(dx, 1.76, rad + 0.0)), 0.02)
	var dt: Transform3D = bt * _x(Vector3(dx + slide, 1.76, rad + (0.09 if broken else 0.03)))
	b.box("paint:main", Vector3(1.26, 1.6, 0.1), dt, 0.04)
	b.box("paint:#193748", Vector3(0.98, 0.68, 0.1), dt * _x(Vector3(0, 0.4, 0.012)), 0.03)
	b.box("paint:accent", Vector3(1.26, 0.16, 0.1), dt * _x(Vector3(0, -0.22, 0.008)), 0.02)
	b.box("paint:frame", Vector3(3.1, 0.1, 0.1), bt * _x(Vector3(dx - 0.8, 2.7, rad + 0.01)), 0.02)
	b.box("trim:cool", Vector3(0.5, 0.05, 0.02), bt * _x(Vector3(dx, 2.7, rad + 0.065)), 0.008)   # door state
	b.box("paint:frame", Vector3(1.3, 0.08, 0.4), bt * _x(Vector3(dx, 0.86, rad - 0.1)), 0.02)
	if broken:
		for k: int in 3:
			b.box("rusty", Vector3(1.0, 0.5, 0.05), bt * _x(Vector3(-2.6 + k * 1.9, 1.15 - (k % 2) * 0.1, rad - 0.02), Vector3(-12, 0, 5.0 * (k - 1))), 0.02)
	d.solids.append([Vector3(0, 1.6, -0.6), Vector3(ln + 0.3, 3.2, 2.7)])
	# The stop: a canopy on two posts, a wind screen, a bench, a lamp under the roof.
	var st: Transform3D = _x(Vector3(-ln * 0.5 + 2.0, 0, 2.9))
	b.box("concrete", Vector3(3.6, 0.16, 1.8), st * _x(Vector3(0, 0.08, 0)), 0.04)
	for sx: float in [-1.35, 1.35]:
		b.rod("paint:frame", st * Vector3(sx, 0.16, -0.7), st * Vector3(sx, 2.72, -0.7), 0.1, 10)
		b.add("paint:main", KitMesh.bevel_cylinder(0.15, 0.26, 0.03, 10), st * _x(Vector3(sx, 0.16, -0.7)))
		b.box("paint:frame", Vector3(0.14, 0.2, 1.9), st * _x(Vector3(sx, 2.72, 0.0), Vector3(-5, 0, 0)), 0.04)
	b.box("paint:main", Vector3(3.8, 0.12, 2.1), st * _x(Vector3(0, 2.87, 0.0), Vector3(-5, 0, 0)), 0.05)
	if not broken:
		b.box("glasshouse", Vector3(2.5, 1.5, 0.05), st * _x(Vector3(0, 1.5, -0.7)), 0.02)
	b.box("paint:main", Vector3(2.4, 0.1, 0.5), st * _x(Vector3(0, 0.62, -0.3)), 0.03)
	for sx: float in [-0.9, 0.9]:
		b.box("paint:frame", Vector3(0.1, 0.44, 0.4), st * _x(Vector3(sx, 0.38, -0.3)), 0.02)
	b.box("trim:warm", Vector3(1.6, 0.04, 0.12), st * _x(Vector3(0, 2.76, 0.1), Vector3(-5, 0, 0)), 0.012)
	# The stop sign: a plate with a little pod on it. Broken: the pole leans.
	var sg: Transform3D = st * _x(Vector3(2.3, 0, 0.5), Vector3(0, 0, -9.0) if broken else Vector3.ZERO)
	b.rod("paint:frame", sg * Vector3(0, 0, 0), sg * Vector3(0, 2.7, 0), 0.07, 8)
	b.add("paint:main", KitMesh.bevel_cylinder(0.11, 0.22, 0.03, 10), sg * _x(Vector3(0, 0.0, 0)))
	b.box("paint:accent", Vector3(0.8, 0.8, 0.08), sg * _x(Vector3(0, 3.05, 0)), 0.03)
	b.box("paint:main", Vector3(0.54, 0.24, 0.03), sg * _x(Vector3(0, 3.1, 0.04)), 0.1)
	b.box("paint:frame", Vector3(0.4, 0.07, 0.03), sg * _x(Vector3(0, 3.14, 0.046)), 0.01)
	b.box("paint:main", Vector3(0.62, 0.04, 0.03), sg * _x(Vector3(0, 2.9, 0.04)), 0.01)
	d.solids.append([st.origin + Vector3(0, 1.3, -0.7), Vector3(3.4, 2.6, 0.3)])
	if broken:
		KitProps.debris(b, _x(Vector3(1.5, 0, 2.6)), 3.5, 10)
	else:
		KitProps.planter(b, _x(Vector3(ln * 0.5 - 0.6, 0, 2.9)), 2.0, state)
		b.lights.append({"pos": st * Vector3(0, 2.2, 0.2), "color": KitMat.GLOW["warm"], "range": 8.0, "energy": 1.6})
	d.kiosk = Vector3(1.3, 0, 3.4)
	d.top = Vector3(0, 3.9, -0.6)


## The three-lobed shell section of the beacon mast as one skin: rings of Vector3(corner distance,
## y, corner radius), bottom to top. Corners point back, front-left and front-right; the flat
## faces between them look front (+Z), back-left and back-right.
static func _trefoil(rings: PackedVector3Array, steps: int = 6) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var n: int = rings.size()
	var per: int = 3 * (steps + 1) + 1
	for i: int in n:
		var lo: Vector3 = rings[maxi(i - 1, 0)]
		var hi: Vector3 = rings[mini(i + 1, n - 1)]
		var dy: float = maxf(hi.y - lo.y, 0.0001)
		var g: Vector3 = rings[i]
		var ao: float = lerpf(0.5, 1.0, clampf((g.y - rings[0].y) / 1.2, 0.0, 1.0))
		var run: float = 0.0
		var last := Vector3.ZERO
		for j: int in per:
			@warning_ignore("integer_division")
			var ca: float = deg_to_rad(60.0 + 120.0 * ((j / (steps + 1)) % 3))
			var fa: float = ca + deg_to_rad(-60.0 + 120.0 * (j % (steps + 1)) / steps)
			var cdir := Vector3(sin(ca), 0, cos(ca))
			var dir := Vector3(sin(fa), 0, cos(fa))
			var p: Vector3 = cdir * g.x + dir * g.z + Vector3(0, g.y, 0)
			if j > 0:
				run += p.distance_to(last)
			last = p
			v.append(p)
			nn.append(Vector3(dir.x, -((hi.x - lo.x) / dy * cdir.dot(dir) + (hi.z - lo.z) / dy), dir.z).normalized())
			cc.append(Color(0.0, ao, 0.5, 1.0))
			uv.append(Vector2(run, g.y))
	for i: int in n - 1:
		for j: int in per - 1:
			var a: int = i * per + j
			var e: int = a + per
			KitMesh._emit_tri(idx, a, a + 1, e + 1, v[a], v[a + 1], v[e + 1], nn[a])
			KitMesh._emit_tri(idx, a, e + 1, e, v[a], v[e + 1], v[e], nn[a])
	return [v, nn, cc, uv, idx]


# --- Lighthouse (Lake Light) -----------------------------------------------------------------------
# A navigation beacon: a three-lobed composite shell mast that splays at the foot, and on it an
# open optic head. The lamp stands bare on its neck; a beam with a ring lens at each end turns
# round it, so the light sweeps. A cranked spine on the landward corner carries the visor over
# the lamp, the warning light and the weather arm. A climber car on a rail up one face is the service route,
# the sounder for fog sits on the front face, the power bank and the store stand at the foot.

static func _lighthouse(b: KitMesh.Builder, d: Data, state: String, c: Dictionary) -> void:
	var h: float = _f(c, "height", 16.0)
	var hm: float = h - 2.2  # top of the shell
	var broken: bool = state == "broken"
	# The section at height y: corner distance, corner radius; face = flat face, tip = corner.
	var cd: Callable = func(y: float) -> float:
		if y < 2.5:
			return 1.86
		if y < 8.5:
			return 0.56 + 1.3 * pow(1.0 - (y - 2.5) / 6.0, 2.8)
		return lerpf(0.56, 0.38, (y - 8.5) / (hm - 8.5))
	var cr: Callable = func(y: float) -> float: return lerpf(0.34, 0.27, clampf((y - 0.6) / (hm - 0.6), 0.0, 1.0))
	var face: Callable = func(y: float) -> float: return (cd.call(y) as float) * 0.5 + (cr.call(y) as float)
	var tip: Callable = func(y: float) -> float: return (cd.call(y) as float) + (cr.call(y) as float)
	var skin: Callable = func(y_a: float, y_b: float, n: int, out: float) -> Array:
		var rings := PackedVector3Array()
		for k: int in n + 1:
			var y: float = lerpf(y_a, y_b, float(k) / n)
			rings.append(Vector3(cd.call(y), y, (cr.call(y) as float) + out))
		return _trefoil(rings)
	b.cyl("concrete", 2.75, 0.6, _x(Vector3.ZERO, Vector3(0, 22.5, 0)), 0.1, 8)
	b.box("concrete", Vector3(1.6, 0.3, 0.6), _x(Vector3(0, 0.15, 2.7)), 0.05)
	b.add("paint:main", skin.call(0.6, hm, 40, 0.0), Transform3D.IDENTITY)
	b.add("paint:frame", skin.call(0.6, 1.1, 1, 0.05), Transform3D.IDENTITY)
	# The shell is three lengths: a collar at each joint, a seam down the middle of each panel.
	for jy: float in [2.5, 8.5, 11.4]:
		b.add("paint:frame", skin.call(jy - 0.07, jy + 0.07, 1, 0.022), Transform3D.IDENTITY)
	for fa: float in [0.0, -120.0]:
		var seam := PackedVector3Array()
		for k: int in 25:
			var y: float = lerpf(3.0 if fa == 0.0 else 1.1, hm - 0.3, k / 24.0)
			seam.append(_yaw(deg_to_rad(fa)) * Vector3(0, y, (face.call(y) as float) + 0.004))
		b.tube("paint:frame", seam, 0.022, 4)
	KitProps.hatch(b, _x(Vector3(0, 0.6, (face.call(1.0) as float) + 0.06)), Vector2(1.0, 1.9), state, "paint:frame")
	# The sounder on the front face: a horn panel on a standoff.
	var sy: float = h * 0.63
	var sz: float = face.call(sy)
	b.box("dark_steel", Vector3(0.5, 0.9, 0.24), _x(Vector3(0, sy, sz + 0.06)), 0.03)
	b.box("paint:frame", Vector3(0.9, 1.34, 0.3), _x(Vector3(0, sy, sz + 0.3), Vector3(0, 0, 8 if broken else 0)), 0.06)
	for k: int in 6:
		if broken and k % 4 == 1:
			continue
		@warning_ignore("integer_division")
		var hp := Vector3(-0.21 + 0.42 * (k % 2), sy - 0.4 + 0.4 * (k / 2), sz + 0.43)
		b.cyl("dark_steel", 0.16, 0.08, _x(hp, Vector3(90, 0, 0)), 0.02, 12)
		b.cyl("paint:pipe", 0.07, 0.1, _x(hp, Vector3(90, 0, 0)), 0.02, 8)
	# The service route: a rail up the back-right face and the climber car that rides it.
	var lf: Transform3D = _yaw(deg_to_rad(120.0))
	var rail_top: float = hm - 0.5
	for sx: float in [-0.2, 0.2]:
		var rail := PackedVector3Array()
		for k: int in 25:
			var y: float = lerpf(0.75, rail_top, k / 24.0)
			rail.append(lf * Vector3(sx, y, (face.call(y) as float) + 0.09))
		b.tube("paint:rail", rail, 0.035, 6)
	for k: int in 10:
		var y: float = lerpf(1.0, rail_top - 0.1, k / 9.0)
		b.box("dark_steel", Vector3(0.56, 0.08, 0.14), lf * _x(Vector3(0, y, (face.call(y) as float) + 0.05)), 0.015)
	b.box("hazard", Vector3(0.6, 0.1, 0.2), lf * _x(Vector3(0, rail_top, (face.call(rail_top) as float) + 0.09)), 0.02)
	var car_y: float = h * 0.55 if broken else 1.0
	var car: Transform3D = lf * _x(Vector3(0, car_y, (face.call(car_y + 0.5) as float) + 0.14), Vector3(0, 0, -7 if broken else 0))
	b.box("paint:frame", Vector3(0.62, 1.15, 0.12), car * _x(Vector3(0, 0.6, 0.02)), 0.03)
	b.box("paint:frame", Vector3(0.9, 0.1, 0.74), car * _x(Vector3(0, 0.05, 0.4)), 0.03)
	b.box("hazard", Vector3(0.92, 0.06, 0.06), car * _x(Vector3(0, 0.05, 0.78)), 0.015)
	KitProps.railing(b, car, Vector3(-0.42, 0.1, 0.08), Vector3(-0.42, 0.1, 0.74), 1.0, "paint:rail", state)
	KitProps.railing(b, car, Vector3(0.42, 0.1, 0.74), Vector3(0.42, 0.1, 0.08), 1.0, "paint:rail", state)
	KitProps.railing(b, car, Vector3(-0.42, 0.1, 0.74), Vector3(0.42, 0.1, 0.74), 1.0, "paint:rail", state)
	# The head: collar, turntable, and the bare lamp on a thin neck (warm once the hub is awake).
	b.add("paint:frame", skin.call(hm - 0.5, hm, 1, 0.03), Transform3D.IDENTITY)
	b.cyl("paint:frame", (face.call(hm) as float) + 0.1, 0.3, _x(Vector3(0, hm - 0.02, 0)), 0.05, 20)
	b.cyl("dark_steel", 0.4, 0.24, _x(Vector3(0, hm + 0.28, 0)), 0.04, 16)
	b.cyl("paint:frame", 0.2, 1.0, _x(Vector3(0, hm + 0.5, 0)), 0.03, 12)
	b.cyl("paint:frame", 0.58, 0.12, _x(Vector3(0, hm + 1.4, 0)), 0.03, 16)
	b.cyl("trim:warm", 0.5, 1.7, _x(Vector3(0, hm + 1.5, 0)), 0.08, 18)
	b.cyl("paint:frame", 0.58, 0.12, _x(Vector3(0, hm + 3.18, 0)), 0.03, 16)
	# The spine: a cranked arm off the landward corner that carries the visor over the lamp (its
	# sector is dark anyway), the warning light and the weather arm.
	var hy: float = hm + 3.9
	var sp: float = -2.0
	var s_a := Vector3(0, hm - 3.6, -(tip.call(hm - 3.6) as float) + 0.12)
	var s_b := Vector3(0, hm - 0.5, sp)
	b.box("paint:frame", Vector3(0.44, s_a.distance_to(s_b) + 0.3, 0.32), _x((s_a + s_b) * 0.5, Vector3(rad_to_deg(atan2(s_b.z - s_a.z, s_b.y - s_a.y)), 0, 0)), 0.06)
	b.cyl("paint:frame", 0.3, 0.6, _x(s_b + Vector3(0.3, 0, 0), Vector3(0, 0, 90)), 0.05, 14)
	b.box("paint:frame", Vector3(0.44, hy - s_b.y + 0.1, 0.32), _x(Vector3(0, (hy + s_b.y) * 0.5 + 0.05, sp)), 0.06)
	b.box("paint:frame", Vector3(0.26, 0.2, -sp - 0.3), _x(Vector3(0, hm - 0.1, (sp - 0.3) * 0.5)), 0.04)
	var ht: Transform3D = _x(Vector3(0, hy, sp), Vector3(14, 0, -8) if broken else Vector3(5, 0, 0))
	b.box("dark_steel", Vector3(2.0, 0.08, 4.1), ht * _x(Vector3(0, 0.02, 1.85)), 0.02)
	b.box("paint:accent", Vector3(2.2, 0.36, 4.3), ht * _x(Vector3(0, 0.22, 1.85)), 0.15, 2)
	b.box("paint:frame", Vector3(1.8, 0.12, 3.9), ht * _x(Vector3(0, 0.43, 1.85)), 0.04)
	b.box("paint:frame", Vector3(0.6, 0.3, 0.7), ht * _x(Vector3(0, 0.62, 0.05)), 0.06)
	b.rod("paint:frame", ht * Vector3(0, 0.7, 0), ht * Vector3(0, 1.05, 0), 0.05, 8)
	b.add("trim:red", KitMesh.bevel_cylinder(0.15, 0.24, 0.05, 10), ht * _x(Vector3(0, 1.05, 0)))
	# The weather arm off the spine: wind cups on a stub, a sensor box under the arm.
	var wy: float = hy - 0.6
	var w_end := Vector3(2.7, wy - (1.1 if broken else 0.0), sp)
	b.rod("paint:rail", Vector3(0.2, wy, sp), w_end, 0.05, 8)
	b.box("paint:main", Vector3(0.3, 0.36, 0.3), _x(Vector3(0.2, wy - 0.24, sp).lerp(w_end + Vector3(0, -0.24, 0), 0.55)), 0.05)
	if not broken:
		b.rod("paint:rail", w_end, w_end + Vector3(0, 0.6, 0), 0.035, 6)
		for k: int in 3:
			var wd: Vector3 = _yaw(TAU * k / 3.0) * Vector3(0, 0, 0.3)
			b.rod("paint:rail", w_end + Vector3(0, 0.6, 0), w_end + Vector3(0, 0.6, 0) + wd, 0.018, 5)
			b.cyl("paint:frame", 0.085, 0.12, _x(w_end + Vector3(0, 0.54, 0) + wd), 0.03, 8)
	d.solids.append([Vector3(0, 2.0, 0), Vector3(4.8, 4.0, 4.8)])
	# The keeper's store, and a power bank on a skid with its feed into the mast.
	var hs: Transform3D = _x(Vector3(-3.9, 0, 0.6))
	b.box("concrete", Vector3(2.8, 0.2, 2.4), hs * _x(Vector3(0, 0.1, 0)), 0.05)
	b.box("paint:main", Vector3(2.3, 1.9, 1.9), hs * _x(Vector3(0, 1.15, 0)), 0.2, 2)
	b.box("paint:frame", Vector3(2.36, 0.3, 1.96), hs * _x(Vector3(0, 0.35, 0)), 0.06)
	b.box("paint:frame", Vector3(1.9, 0.12, 1.5), hs * _x(Vector3(0, 2.14, 0)), 0.04)
	KitProps.hatch(b, hs * _x(Vector3(0, 0.2, 0.95)), Vector2(0.8, 1.5), state, "paint:frame")
	d.solids.append([hs.origin + Vector3(0, 1.2, 0), Vector3(2.5, 2.4, 2.1)])
	var bo: Transform3D = _x(Vector3(4.0, 0, 0.8), Vector3(0, 25, 0))
	b.box("paint:frame", Vector3(2.2, 0.16, 0.9), bo * _x(Vector3(0, 0.08, 0)), 0.04)
	b.box("paint:main", Vector3(2.1, 0.72, 0.96), bo * _x(Vector3(0, 0.52, 0)), 0.14, 2)
	for sx: float in [-0.35, 0.35]:
		b.box("paint:frame", Vector3(0.06, 0.74, 0.98), bo * _x(Vector3(sx, 0.52, 0)), 0.015)
	var feed: Vector3 = bo * Vector3(-0.95, 0.8, 0)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([feed, Vector3(feed.x, 0, feed.z).normalized() * 1.95 + Vector3(0, 0.9, 0)]), 0.09, "paint:pipe")
	d.solids.append([Vector3(3.8, 0.5, 0.8), Vector3(2.8, 1.0, 2.2)])
	if broken:
		for k: int in 4:
			var ry: float = 4.2 + k * 2.7
			b.box("rusty", Vector3(0.5, 0.9, 0.05), _yaw(deg_to_rad(-120.0 if k % 2 == 0 else 0.0)) * _x(Vector3(0.12 * (k - 1.5), ry, (face.call(ry) as float) + 0.005)), 0.02)
		KitProps.debris(b, _x(Vector3(0, 0, 3.6)), 3.0, 8)
	else:
		b.lights.append({"pos": Vector3(0, hm + 2.35, 0), "color": KitMat.GLOW["warm"], "range": 30.0, "energy": 3.0})
		b.lights.append({"pos": Vector3(0, 3.2, 2.9), "color": KitMat.GLOW["warm"], "range": 7.0, "energy": 1.2})
	d.kiosk = Vector3(1.6, 0, 4.2)
	d.top = Vector3(0, h + 4.0, 0)
	# The optic: a beam on the lamp's neck with an open ring lens standing at each end. It turns
	# round the lamp when the beacon is awake, so the two beams sweep.
	d.spin_at = Vector3(0, hm + 1.0, 0)
	d.spin_axis = Vector3.UP
	d.spin_speed = _f(c, "spin", 0.25)
	var pal: Dictionary = b.palette
	d.spin_mesh = KitMesh.cached("landmark:optic:%s:%d" % [state, pal.hash()], func() -> Resource:
		var w := KitMesh.Builder.new(9, pal, state)
		var arm: float = 1.35
		w.cyl("paint:frame", 0.4, 0.24, Transform3D.IDENTITY, 0.03, 16)
		w.box("paint:frame", Vector3(0.3, 0.16, arm * 2.0 + 0.2), _x(Vector3(0, 0.12, 0), Vector3(0, rad_to_deg(-0.5), 0)), 0.04)
		w.box("paint:main", Vector3(0.9, 0.2, 0.9), _x(Vector3(0, 0.12, 0), Vector3(0, 45, 0)), 0.05)
		for k: int in 2:
			var t: Transform3D = _yaw(PI * k - 0.5)
			if state == "broken" and k == 0:
				w.box("paint:frame", Vector3(0.24, 0.5, 0.12), t * _x(Vector3(0, 0.4, arm), Vector3(0, 0, 12)), 0.03)
				continue
			if state == "broken":
				t = t * _x(Vector3(0, 0, 0), Vector3(-9, 0, 0))
			var lc := Vector3(0, 1.3, arm)
			_ring(w, "paint:frame", t * lc, Vector3.RIGHT, Vector3.UP, 1.0, 0.075, 28, 8)
			_ring(w, "paint:pipe", t * lc, Vector3.RIGHT, Vector3.UP, 0.7, 0.045, 24, 6)
			_ring(w, "paint:pipe", t * lc, Vector3.RIGHT, Vector3.UP, 0.4, 0.045, 18, 6)
			for s: int in 4:
				var sa: float = TAU * s / 4.0 + PI * 0.25
				var sd := Vector3(cos(sa), sin(sa), 0)
				w.rod("paint:pipe", t * (lc + sd * 0.4), t * (lc + sd * 1.0), 0.025, 5)
			w.box("paint:frame", Vector3(0.3, 0.26, 0.22), t * _x(Vector3(0, 0.27, arm)), 0.04)
		return w.commit()) as ArrayMesh
