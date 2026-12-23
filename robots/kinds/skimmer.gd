extends RefCounted
## Verdance's Skimmer in the family look: a cheerful little lake robot that skims floating trash
## off the water with a net and brings it to shore. Two rounded pontoons under a small deck, a
## paddle wheel between their sterns (Mk IV: an air-cushion skirt and a ducted fan instead), the
## big family head up front watching the water, a wire basket on the deck where the catch and the
## bales go (v.hopper_point), and a net-hoop arm on the starboard shoulder.
## Work cycle: the hoop swings out ahead, dips flat into the water, sweeps back along the surface,
## lifts out heavy, swings up over the deck, tips the catch into the basket, gives it a little
## shake and swings back out. Idle: the hoop rests up beside the head and drips; now and then it
## shakes the drips off.
## Warm coral red body, pale cream panels, dark mechanics; eyes and ear rings a soft coral glow.
## Mk I salvage: faded, one pontoon swapped for an old drum lashed on with rope, a patch plate, a
## wooden crate for a basket. Mk II restored: fresh paint. Mk III clean lacquer with a thin light
## line along the pontoons. Mk IV hover: a skirt over a warm glow on the water.

const WetSalvage := preload("res://robots/kinds/wet_salvage.gd")
const CORAL := Color(0.85, 0.36, 0.3)
const CREAM := Color(0.9, 0.85, 0.74)
const EYE := Color(1.0, 0.53, 0.47)
const HEAD_W: float = 0.5
## Pontoon centre x, size.
const PX: float = 0.3
const PONTOON := Vector3(0.24, 0.22, 1.06)
const NECK_Z: float = -0.25
const BASKET := Vector3(0.36, 0.15, 0.32)
const BASKET_Z: float = 0.14
const BOOM_L: float = 0.5
const HOOP_R: float = 0.13
## The hoop's centre past the wrist pin.
const HOOP_OFF: float = HOOP_R + 0.025
const CYCLE_S: float = 6.0
## The head leans this far forward while the wet catch swings over it.
const HEAD_DUCK_M: float = 0.075
## Work starts with the hoop going straight into the water beside the hull, mid-sweep.
const START_S: float = 1.75
## Rest pose: [yaw deg, lift deg, tilt deg, reach m]. Yaw + swings the boom forward, lift +
## raises it, tilt + turns the hoop up and over (180 = upside down, emptied toward the deck), reach
## is how far the telescopic pole is out (BOOM_L full).
const REST: Array = [-12.0, 68.0, 0.0, 0.42]

static var _rb_cache: Dictionary = {}
static var _merged: Dictionary = {}
static var _net_tex: Texture2D


static func _rb(size: Vector3, r: float, seg: int = 2) -> ArrayMesh:
	var key: String = "%s|%.3f|%d" % [size, r, seg]
	if not _rb_cache.has(key):
		_rb_cache[key] = ProcMesh.rounded_box(size, r, seg)
	return _rb_cache[key]


## A rounded box that is only merged into something else: it never goes to the graphics card, so
## merging it doesn't wait to read it back.
static func _rm(size: Vector3, r: float, seg: int = 2) -> Mesh:
	var key: String = "m|%s|%.3f|%d" % [size, r, seg]
	if not _rb_cache.has(key):
		_rb_cache[key] = MeshData.of(ProcMesh.rounded_arrays(size, r, seg))
	return _rb_cache[key]


## The merged parts of a look are the same for every Skimmer: they share one mesh.
static func _merge(v: RobotVisual, part: String, parts: Array) -> ArrayMesh:
	var key: String = "%s|%s" % [v.look, part]
	if not _merged.has(key):
		_merged[key] = ProcMesh.merge(parts)
	return _merged[key]


static func _plain(c: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


static func _stained(v: RobotVisual, c: Color, cov: float, rust: float, grime: float, fade: float, floor_y: float, band: float) -> Material:
	var m: ShaderMaterial = v._worn(c, cov, rust, grime, fade)
	m.set_shader_parameter("grime_floor", floor_y)
	m.set_shader_parameter("grime_height", band)
	return m


## A knotted net: dark cord on a square mesh, holes cut out (alpha scissor), both sides drawn.
static func _net(c: Color, scale: Vector2) -> StandardMaterial3D:
	if _net_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		for i: int in 16:
			for k: int in 2:
				img.set_pixel(i, k, Color.WHITE)
				img.set_pixel(k, i, Color.WHITE)
		img.generate_mipmaps()
		_net_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _net_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	m.uv1_scale = Vector3(scale.x, scale.y, 1.0)
	return m


static func build(v: RobotVisual) -> void:
	var lk: String = v.look
	var hov: bool = v.hover
	var body: Material  # the role colour
	var hull: Material  # pontoon sides, stained toward the waterline
	var pale: Material
	var dark: Material
	var bottom: Material
	var hoop_mat: Material
	var pole: Material
	var strip: bool = lk == "modern"
	match lk:
		"salvage":
			body = v._worn(RobotVisual.scrap(CORAL), 0.51, 1.0, 0.8, 0.15)
			hull = _stained(v, RobotVisual.scrap(CREAM.darkened(0.45)), 0.52, 1.0, 0.95, 0.15, -0.07, 0.14)
			pale = v._worn(RobotVisual.IRON, 0.5, 1.0, 0.8, 0.2)
			dark = v._worn(Color(0.17, 0.17, 0.18), 0.6, 0.75, 0.6, 0.2)
			bottom = v._worn(Color(0.2, 0.2, 0.16), 0.55, 0.85, 0.95, 0.2)
			hoop_mat = v._worn(Color(0.42, 0.4, 0.37), 0.3, 0.9, 0.5, 0.2)
			pole = hoop_mat
		"restored":
			body = v._worn(CORAL, 0.56, 0.7, 0.45, 0.05)
			hull = _stained(v, CORAL, 0.58, 0.7, 0.7, 0.05, -0.07, 0.12)
			pale = v._worn(CREAM, 0.57, 0.7, 0.45, 0.05)
			dark = v._worn(Color(0.15, 0.155, 0.165), 0.92, 0.3, 0.4, 0.0)
			bottom = v._worn(Color(0.13, 0.14, 0.13), 0.9, 0.4, 0.8, 0.0)
			hoop_mat = pale
			pole = dark
		"modern":
			body = v._gloss(CORAL, 0.3, 0.05, 0.6)
			hull = body
			pale = v._gloss(CREAM.lightened(0.12), 0.32, 0.0, 0.5)
			dark = v._gloss(Color(0.08, 0.085, 0.09), 0.38, 0.4, 0.3)
			bottom = v._gloss(Color(0.11, 0.12, 0.12), 0.55, 0.0, 0.2)
			hoop_mat = pale
			pole = dark
		_:
			body = v._gloss(CORAL, 0.22, 0.1, 0.9)
			hull = body
			pale = v._gloss(CREAM.lightened(0.16), 0.2, 0.05, 0.9)
			dark = v._gloss(Color(0.06, 0.065, 0.07), 0.22, 0.3, 0.8)
			bottom = dark
			hoop_mat = pale
			pole = dark
	v.theme_paint(body, pale, hull)
	var b: Node3D = v._body
	var deck: float
	var darks: Array = []  # static dark parts, merged into one mesh
	var corals: Array = []  # static role-colour parts on the deck, merged
	if hov:
		deck = _hover_hull(v, b, body, pale, dark)
	else:
		deck = _pontoons(v, b, hull, pale, bottom, dark, lk, darks)
	# The tub between the pontoons and the deck plate on top.
	var tub_y: float = deck - 0.095
	corals.append(ProcMesh.part(_rm(Vector3(0.58, 0.16, 0.8), 0.06, 2), ProcMesh.xf(Vector3(0, tub_y, -0.07))))
	v._mi(b, _rb(Vector3(0.5, 0.025, 0.72), 0.012, 1), pale, Vector3(0, deck - 0.012, -0.07))
	# A chunky little torso up front with a cream chest plate, the neck, and the head on top,
	# watching the water.
	corals.append(ProcMesh.part(_rm(Vector3(0.36, 0.13, 0.3), 0.055, 2), ProcMesh.xf(Vector3(0, deck + 0.06, NECK_Z + 0.01))))
	v._mi(b, _rb(Vector3(0.22, 0.075, 0.03), 0.02, 1), pale, Vector3(0, deck + 0.065, NECK_Z - 0.135))
	darks.append(ProcMesh.part(ProcMesh.cyl(0.07, 0.085, 0.06, 12), ProcMesh.xf(Vector3(0, deck + 0.14, NECK_Z))))
	var neck: Node3D = v._node(b, Vector3(0, deck + 0.12, NECK_Z))
	var tip_mat: Material = v._glow(EYE, 0.9) if lk != "salvage" else pale
	PlanetRobots.face(v, neck, Vector3(0, 0.22, 0), HEAD_W, body, pale, EYE, {"antenna": true, "tip": tip_mat, "energy": 0.85})
	if lk == "salvage":
		# A riveted patch on the crown where something once hit it.
		v._mi(v._head, _rb(Vector3(0.12, 0.012, 0.1), 0.005, 1), v._worn(Color(0.5, 0.33, 0.24), 0.5, 0.85, 0.5, 0.3), Vector3(-0.1, 0.19, 0.03), Vector3(8, 15, 18))
	# Basket on the deck behind the head: the catch and the bales go in it.
	_basket(v, b, deck, dark, lk, darks)
	v.hopper_point = Vector3(0, deck + 0.01, BASKET_Z)
	# Stern: paddle wheel between the pontoons, or (Mk IV) a ducted fan on the deck.
	if hov:
		_fan(v, b, deck, dark, pale, darks)
	else:
		_paddle(v, b, deck, pale, lk, darks, corals)
	if strip:
		# The thin light line: along the top of each pontoon's outer face.
		var ls: Array = []
		for s: float in [-1.0, 1.0]:
			ls.append(ProcMesh.part(ProcMesh.box(Vector3(0.004, 0.012, 0.78)), ProcMesh.xf(Vector3(s * (PX + PONTOON.x * 0.5 + 0.0075), 0.14, -0.01))))
		v._mi(b, _merge(v, "lights", ls), v._glow(EYE, 1.3), Vector3.ZERO)
	if lk in ["salvage", "restored"]:
		v._stencil(b, "SKM-%d" % (1 if lk == "salvage" else 2), Vector3(PX + PONTOON.x * 0.5 + 0.004, 0.075, 0.2), Vector3(0, 90, 0), 30, Color(0.95, 0.92, 0.84, 0.85))
	# Net arm on the starboard shoulder.
	var sh := Vector3(0.31, deck + 0.05, -0.02)
	darks.append(ProcMesh.part(ProcMesh.cyl(0.07, 0.08, 0.05, 12), ProcMesh.xf(sh + Vector3(0, -0.025, 0))))
	v._mi(b, _merge(v, "darks", darks), dark, Vector3.ZERO)
	v._mi(b, _merge(v, "corals", corals), body, Vector3.ZERO)
	_arm(v, b, sh, body, dark, pole, hoop_mat, lk)
	# Drips off the net (a few beads of water falling back into the lake).
	var drip_mat := _plain(Color(0.78, 0.86, 0.9), 0.05, 0.0)
	drip_mat.metallic_specular = 1.0
	var drips: Array[Node3D] = []
	for i: int in 2:
		var dn := v._mi(b, ProcMesh.sphere(0.009, 6, 3), drip_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1.7, 1))
		dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dn.visible = false
		dn.set_meta("vy", 0.0)
		drips.append(dn)
	var dip: float = -rad_to_deg(asin(clampf((sh.y + 0.05 - 0.06) / BOOM_L, 0.0, 0.95)))
	var d: Dictionary = v.get_meta("sk")
	d["neck"] = neck
	d["neck_y"] = neck.position.y
	d["drips"] = drips
	d["drip_t"] = 1.0
	d["wet"] = 0.0
	d["shake_t"] = 9.0 + fmod(v._seed * 3.7, 8.0)
	d["shake"] = -1.0
	d["t"] = 0.0
	d["pose"] = REST.duplicate()
	d["keys"] = _keys(dip)
	d["heel"] = 0.0
	d["deck"] = deck
	_pose(v, REST)
	_pair(v, d)
	v.emitter_point = _hoop_at(sh, [40.0, dip, 0.0, BOOM_L])
	v.nozzle_point = v.emitter_point
	v.fork_point = Vector3(0, deck, -0.62)


## The middle mesh of every part build() made (assets/helpers/skimmer_mid.glb), in the order it made them.
const MID_HULL := {
	"restored": ["pontoon", "keel", "band", "deck", "chest", "walls", "frame", "body"],
	"salvage": ["pontoon_one", "keel_one", "band_one", "drum", "lashings", "patch", "deck", "chest", "crate", "frame_crate", "body"],
	"modern": ["pontoon", "keel", "band", "deck", "chest", "walls", "lights", "frame", "body"],
	"hover": ["skirt", "cushion", "piping", "line", "", "deck", "chest", "walls_high", "duct", "frame_high", "body_high"],
}


static func _pair(v: RobotVisual, d: Dictionary) -> void:
	var name_of := func(p: String) -> String: return "skp_" + p if p != "" else ""
	var on := func(n: Node) -> Array: return n.get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D)
	v._pair_mids(on.call(v._body), ((MID_HULL[v.look] as Array) + ["wet", "drip", "drip"]).map(name_of))
	var face: Array = ["r3_face_0_500_0_vc", "r3_face_0_500_1", "r3_face_0_500_3_vc", "r3_face_0_500_4", "skp_aerial", "skp_lamp"]
	v._pair_mids(on.call(v._head), face + (["skp_crown"] if v.look == "salvage" else []))
	v._pair_mids(on.call(d["yaw"]), ["skp_turret"])
	v._pair_mids(on.call(d["lift"]), ["skp_spindle", "skp_sleeve"])
	v._pair_mids(on.call(d["slide"]), ["skp_slide"])
	v._pair_mids(on.call(d["hoop"]), ["skp_rim_oval", "skp_corks_oval", "skp_bag"] if v.look == "salvage" else ["skp_rim", "skp_corks", "skp_bag"])
	v._pair_mids(on.call(v._rings[0] if v.hover else v._wheels[0]), ["skp_fan" if v.hover else "skp_paddle"])


## The crew's fittings (assets/helpers/skimmer.glb, the shared crew atlas) over the painted body, and
## its own far mesh. After RobotFarProxy.build, which makes the far mesh from the body alone.
static func fittings(v: RobotVisual) -> void:
	RobotVisual._load_wparts()
	var d: Dictionary = v.get_meta("sk")
	var kit: String = v.look if v.look in ["salvage", "hover"] else "restored"
	v._wpart(v._body, "sk_" + kit, Vector3.ZERO, false)
	v._wpart(v._head, "sk_head", Vector3.ZERO, false)
	v._wpart(d["lift"], "sk_lift", Vector3.ZERO, false)
	v._wpart(d["hoop"], "sk_hoop", Vector3.ZERO, false)
	if v._far == null or not v._theme.is_empty() or v.look == "salvage":
		return  # a painted or a scrap robot keeps the far mesh that was made in its own colours
	var paint: Material = v._far.mesh.surface_get_material(0)
	v._far.mesh = RobotVisual._wparts["sk_far_" + kit]
	v._far.set_surface_override_material(0, paint)
	v._far.set_surface_override_material(1, v._eye_mat)


## Two rounded pontoons: role colour, a cream rub strip, dark bottom paint up to the waterline.
## Mk I: the port one is an old drum lashed on with rope. Returns the deck top height.
static func _pontoons(v: RobotVisual, b: Node3D, hull: Material, pale: Material, bottom: Material, dark: Material, lk: String, darks: Array) -> float:
	var deck: float = 0.295
	var cy: float = 0.07
	var hulls: Array = []
	var bots: Array = []
	var bands: Array = []
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * PX, cy, 0)
		if lk == "salvage" and s < 0.0:
			continue
		bands.append(ProcMesh.part(_rm(Vector3(PONTOON.x + 0.012, 0.04, PONTOON.z - 0.1), 0.02, 1), ProcMesh.xf(c + Vector3(0, 0.07, -0.01))))
		hulls.append(ProcMesh.part(_rm(PONTOON, 0.1, 2), ProcMesh.xf(c)))
		bots.append(ProcMesh.part(_rm(Vector3(PONTOON.x + 0.008, 0.1, PONTOON.z + 0.008), 0.06, 1), ProcMesh.xf(c + Vector3(0, -0.065, 0))))
	if not hulls.is_empty():
		v._mi(b, _merge(v, "hulls", hulls), hull, Vector3.ZERO)
	v._mi(b, _merge(v, "bots", bots), bottom, Vector3.ZERO)
	v._mi(b, _merge(v, "bands", bands), pale, Vector3.ZERO)
	if lk == "salvage":
		# Port: a sun-bleached plastic drum with ribs, lashed on with rope; starboard: a patch plate.
		var drum: Material = v._worn(Color(0.6, 0.68, 0.72), 0.78, 0.3, 0.6, 0.5)
		var dparts: Array = [ProcMesh.part(ProcMesh.cyl(0.118, 0.118, 0.96, 14), ProcMesh.xf(Vector3(-PX, cy + 0.01, 0.0), Vector3(90, 0, 0)))]
		for z2: float in [-0.48, 0.48]:
			dparts.append(ProcMesh.part(ProcMesh.cyl(0.1, 0.112, 0.04, 14), ProcMesh.xf(Vector3(-PX, cy + 0.01, z2), Vector3(90, 0, 0))))
		for z3: float in [-0.2, 0.2]:
			dparts.append(ProcMesh.part(ProcMesh.torus(0.112, 0.126, 14, 3), ProcMesh.xf(Vector3(-PX, cy + 0.01, z3), Vector3(90, 0, 0))))
		v._mi(b, _merge(v, "dparts", dparts), drum, Vector3.ZERO)
		var rope: Array = []
		for z4: float in [-0.33, 0.33]:
			rope.append(ProcMesh.part(ProcMesh.torus(0.118, 0.134, 14, 4), ProcMesh.xf(Vector3(-PX, cy + 0.01, z4), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.0))))
		# A coil of spare rope on the bow.
		rope.append(ProcMesh.part(ProcMesh.torus(0.035, 0.065, 14, 4), ProcMesh.xf(Vector3(0.17, deck + 0.012, -0.43), Vector3(0, 0, 0), Vector3(1.0, 0.7, 1.0))))
		rope.append(ProcMesh.part(ProcMesh.torus(0.03, 0.058, 14, 4), ProcMesh.xf(Vector3(0.17, deck + 0.032, -0.43), Vector3(0, 0, 0), Vector3(1.0, 0.7, 1.0))))
		v._mi(b, _merge(v, "rope", rope), _plain(Color(0.6, 0.5, 0.34), 0.95), Vector3.ZERO)
		v._mi(b, ProcMesh.box(Vector3(0.012, 0.1, 0.22)), v._worn(Color(0.48, 0.32, 0.22), 0.55, 0.85, 0.5, 0.4), Vector3(PX + PONTOON.x * 0.5 + 0.004, cy + 0.03, -0.18), Vector3(4, 0, 0))
	return deck


## Mk IV: one broad hull on a soft air-cushion skirt over a warm-to-coral glow on the water.
## Returns the deck top height.
static func _hover_hull(v: RobotVisual, b: Node3D, body: Material, pale: Material, dk: Material) -> float:
	var deck: float = 0.345
	v._mi(b, _rb(Vector3(0.84, 0.15, 1.02), 0.07, 2), Mats.rubber(Color(0.12, 0.11, 0.1)), Vector3(0, 0.11, 0.0))
	v._mi(b, _rb(Vector3(0.9, 0.16, 1.1), 0.075, 2), body, Vector3(0, 0.24, 0.0))
	v._mi(b, _rb(Vector3(0.915, 0.035, 1.115), 0.017, 1), pale, Vector3(0, 0.215, 0.0))
	# A thin glow line round the bottom of the skirt and the cushion's light on the water.
	v._mi(b, _rb(Vector3(0.8, 0.01, 0.98), 0.005, 1), v._glow(EYE, 0.7), Vector3(0, 0.032, 0))
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.68, 0.42, 0.7))
	g.add_point(0.55, Color(1.0, 0.5, 0.42, 0.3))
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.5, 0.45, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var gm: StandardMaterial3D = v._additive(Color(1, 1, 1, 1))
	gm.albedo_texture = gt
	var q := PlaneMesh.new()
	q.size = Vector2(1.45, 1.7)
	var pool := v._mi(b, q, gm, Vector3(0, 0.014, 0))
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return deck


## The basket: a dark frame with net sides (Mk I: a wooden crate). Bales stack in it.
static func _basket(v: RobotVisual, b: Node3D, deck: float, dark: Material, lk: String, darks: Array) -> void:
	var c := Vector3(0, deck, BASKET_Z)
	var hx: float = BASKET.x * 0.5
	var hz: float = BASKET.z * 0.5
	var h: float = BASKET.y
	if lk == "salvage":
		var slats: Array = []
		for y: float in [0.03, 0.1]:
			for s: float in [-1.0, 1.0]:
				slats.append(ProcMesh.part(ProcMesh.box(Vector3(0.02, 0.055, BASKET.z)), ProcMesh.xf(c + Vector3(s * hx, y, 0), Vector3(0, 0, s * 2.0))))
				slats.append(ProcMesh.part(ProcMesh.box(Vector3(BASKET.x, 0.055, 0.02)), ProcMesh.xf(c + Vector3(0, y, s * hz))))
		for s2: float in [-1.0, 1.0]:
			for s3: float in [-1.0, 1.0]:
				slats.append(ProcMesh.part(ProcMesh.box(Vector3(0.035, h, 0.035)), ProcMesh.xf(c + Vector3(s2 * (hx - 0.005), h * 0.5, s3 * (hz - 0.005)))))
		v._mi(b, _merge(v, "slats", slats), v._wood(0.45), Vector3.ZERO)
		return
	for s2: float in [-1.0, 1.0]:
		for s3: float in [-1.0, 1.0]:
			darks.append(ProcMesh.part(ProcMesh.box(Vector3(0.024, h, 0.024)), ProcMesh.xf(c + Vector3(s2 * hx, h * 0.5, s3 * hz))))
		darks.append(ProcMesh.part(ProcMesh.box(Vector3(0.018, 0.018, BASKET.z)), ProcMesh.xf(c + Vector3(s2 * hx, h, 0))))
		darks.append(ProcMesh.part(ProcMesh.box(Vector3(BASKET.x, 0.018, 0.018)), ProcMesh.xf(c + Vector3(0, h, s2 * hz))))
	darks.append(ProcMesh.part(ProcMesh.box(Vector3(BASKET.x, 0.01, BASKET.z)), ProcMesh.xf(c + Vector3(0, 0.005, 0))))
	var walls: Array = []
	for s: float in [-1.0, 1.0]:
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(0.002, h, BASKET.z)), ProcMesh.xf(c + Vector3(s * hx, h * 0.5, 0))))
		walls.append(ProcMesh.part(ProcMesh.box(Vector3(BASKET.x, h, 0.002)), ProcMesh.xf(c + Vector3(0, h * 0.5, s * hz))))
	var wm := v._mi(b, _merge(v, "walls", walls), _net(Color(0.16, 0.2, 0.19), Vector2(14, 6)), Vector3.ZERO)
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A stern paddle wheel between the pontoons under a little cover deck. Spins as it moves.
static func _paddle(v: RobotVisual, b: Node3D, deck: float, pale: Material, lk: String, darks: Array, corals: Array) -> void:
	var c := Vector3(0, 0.095, 0.47)
	var r: float = 0.13
	corals.append(ProcMesh.part(_rm(Vector3(0.38, 0.05, 0.3), 0.022, 1), ProcMesh.xf(Vector3(0, deck - 0.045, c.z - 0.01))))
	for s: float in [-1.0, 1.0]:
		darks.append(ProcMesh.part(ProcMesh.cyl(0.035, 0.035, 0.05, 10), ProcMesh.xf(Vector3(s * 0.165, c.y, c.z), Vector3(0, 0, 90))))
	var wheel := v._node(b, c)
	wheel.set_meta("r", r)
	v._wheels.append(wheel)
	var parts: Array = [ProcMesh.part(ProcMesh.cyl(0.04, 0.04, 0.29, 10), ProcMesh.xf(Vector3.ZERO, Vector3(0, 0, 90)))]
	for k: int in 6:
		var a: float = k * TAU / 6.0
		parts.append(ProcMesh.part(ProcMesh.box(Vector3(0.27, 0.1, 0.014)), ProcMesh.xf(Vector3(0, sin(a), cos(a)) * (r - 0.05), Vector3(rad_to_deg(-a) + 90.0, 0, 0))))
	v._mi(wheel, _merge(v, "paddle", parts), v._wood(0.5) if lk == "salvage" else pale, Vector3.ZERO)


## Mk IV: a ducted fan on a strut at the stern.
static func _fan(v: RobotVisual, b: Node3D, deck: float, dk: Material, pale: Material, darks: Array) -> void:
	var c := Vector3(0, deck + 0.14, 0.47)
	v._mi(b, ProcMesh.torus(0.115, 0.15, 18, 6), dk, c, Vector3(90, 0, 0), Vector3(1, 1.5, 1))
	darks.append(ProcMesh.part(ProcMesh.box(Vector3(0.05, 0.1, 0.07)), ProcMesh.xf(c + Vector3(0, -0.15, 0))))
	var spin := v._ring(b, c, Vector3(90, 0, 0), 5.0)
	var blades: Array = [ProcMesh.part(ProcMesh.sphere(0.03, 8, 4))]
	for k: int in 5:
		blades.append(ProcMesh.part(ProcMesh.box(Vector3(0.045, 0.006, 0.07)), ProcMesh.xf(Vector3(sin(k * TAU / 5.0), 0, cos(k * TAU / 5.0)) * 0.06, Vector3(0, k * 72.0, 28))))
	v._mi(spin, _merge(v, "blades", blades), pale, Vector3.ZERO)


## The net arm: a turret on the shoulder (yaw), a boom (lift), a wrist that keeps the hoop level
## or tips it (tilt), the hoop with its net bag, and the catch that shows in the bag.
static func _arm(v: RobotVisual, b: Node3D, sh: Vector3, body: Material, dark: Material, pole: Material, hoop_mat: Material, lk: String) -> void:
	var yaw := v._node(b, sh)
	v._mi(yaw, _rb(Vector3(0.1, 0.09, 0.11), 0.03, 1), body, Vector3(0, 0.04, 0))
	var lift := v._node(yaw, Vector3(0, 0.05, 0))
	v._mi(lift, ProcMesh.cyl(0.032, 0.032, 0.13, 10), dark, Vector3.ZERO, Vector3(90, 0, 0))
	# The boom's sleeve in the role colour (the strong part of the arm); the telescopic pole slides
	# in and out of it.
	v._mi(lift, _rb(Vector3(0.25, 0.06, 0.06), 0.025, 1), body, Vector3(0.12, 0, 0))
	var slide := v._node(lift, Vector3.ZERO)
	var arm_parts: Array = [
		ProcMesh.part(ProcMesh.cyl(0.021, 0.021, BOOM_L - 0.2, 8), ProcMesh.xf(Vector3(0.2 + (BOOM_L - 0.2) * 0.5, 0, 0), Vector3(0, 0, 90))),
		ProcMesh.part(ProcMesh.sphere(0.026, 8, 4), ProcMesh.xf(Vector3(BOOM_L, 0, 0))),
	]
	v._mi(slide, _merge(v, "arm_parts", arm_parts), pole, Vector3.ZERO)
	var wrist := v._node(slide, Vector3(BOOM_L, 0, 0))
	var hc := Vector3(HOOP_OFF, 0, 0)
	var hoop := v._node(wrist, Vector3.ZERO)
	var ring_parts: Array = [
		ProcMesh.part(ProcMesh.torus(HOOP_R - 0.016, HOOP_R + 0.016, 20, 5), ProcMesh.xf(hc, Vector3.ZERO, Vector3(1.0, 1.0, 0.92 if lk == "salvage" else 1.0))),
		ProcMesh.part(ProcMesh.cyl(0.012, 0.012, 0.05, 6), ProcMesh.xf(Vector3(0.012, 0, 0), Vector3(0, 0, 90))),
	]
	v._mi(hoop, _merge(v, "ring_parts", ring_parts), hoop_mat, Vector3.ZERO)
	# The three cork floats are lashed to the rim. Open gaps between them leave the
	# wear on the original hoop visible, particularly on the salvaged net.
	var floats: Array = []
	var oval := 0.92 if lk == "salvage" else 1.0
	for angle: float in [-1.22, 0.0, 1.22]:
		var buoy := ProcMesh.xf(hc + Vector3(cos(angle), 0, -sin(angle) * oval) * HOOP_R, Vector3(0, rad_to_deg(angle), 0))
		floats.append(ProcMesh.part(_rm(Vector3(0.051, 0.047, 0.106), 0.018, 1), buoy, Color("#ff862d")))
		floats.append(ProcMesh.part(ProcMesh.box(Vector3(0.053, 0.049, 0.024)), buoy, Color("#ffefc9")))
	var cork := _plain(Color.WHITE, 0.47)
	cork.vertex_color_use_as_albedo = true
	cork.vertex_color_is_srgb = true
	v._mi(hoop, _merge(v, "floats", floats), cork, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bag := v._mi(hoop, ProcMesh.hemisphere(HOOP_R - 0.006, 12, 4), _net(Color(0.15, 0.19, 0.18), Vector2(10, 4)), hc, Vector3(180, 0, 0), Vector3(1.0, 0.95, 1.0 if lk != "salvage" else 0.92))
	bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var catch_ := WetSalvage.new()
	b.add_child(catch_)
	v._emitter = v._node(hoop, hc + Vector3(0, -0.06, 0))
	v.set_meta("sk", {"yaw": yaw, "lift": lift, "slide": slide, "wrist": wrist, "hoop": hoop, "catch": catch_, "sh": sh})


## Work keys: [phase, yaw deg, lift deg, tilt deg]; `dip` = the lift that puts the hoop flat on
## the water.
static func _keys(dip: float) -> Array:
	return [
		[0.0, 38.0, 8.0, 0.0, BOOM_L],  # out ahead, over the water
		[0.1, 44.0, dip, -4.0, BOOM_L],  # dip
		[0.36, -14.0, dip, 4.0, BOOM_L],  # sweep back along the surface
		[0.48, -8.0, 42.0, 18.0, 0.42],  # lift out, heavy, pole sliding in
		[0.6, 27.0, 140.0, 60.0, 0.26],  # up and over the deck
		[0.66, 27.0, 140.0, 165.0, 0.26],  # tip it into the basket
		[0.8, 27.0, 140.0, 165.0, 0.26],  # (a little shake, added on top)
		[0.88, 22.0, 105.0, 40.0, 0.36],  # right the hoop
		[1.0, 38.0, 8.0, 0.0, BOOM_L],
	]


static func _sample(keys: Array, ph: float) -> Array:
	for i: int in range(1, keys.size()):
		var k1: Array = keys[i]
		if ph <= float(k1[0]):
			var k0: Array = keys[i - 1]
			var u: float = smoothstep(float(k0[0]), float(k1[0]), ph)
			if i == 2:
				u = lerpf(u, (ph - float(k0[0])) / (float(k1[0]) - float(k0[0])), 0.6)  # the sweep is steady
			return [lerpf(k0[1], k1[1], u), lerpf(k0[2], k1[2], u), lerpf(k0[3], k1[3], u), lerpf(k0[4], k1[4], u)]
	var kl: Array = keys[keys.size() - 1]
	return [kl[1], kl[2], kl[3], kl[4]]


static func _pose(v: RobotVisual, p: Array) -> void:
	var d: Dictionary = v.get_meta("sk")
	(d["yaw"] as Node3D).rotation.y = deg_to_rad(float(p[0]))
	var lift_r: float = deg_to_rad(float(p[1]))
	(d["lift"] as Node3D).rotation.z = lift_r
	(d["wrist"] as Node3D).rotation.z = -lift_r + deg_to_rad(float(p[2]))
	(d["slide"] as Node3D).position.x = float(p[3]) - BOOM_L


## The hoop's centre in body space for a pose.
static func _hoop_at(sh: Vector3, p: Array) -> Vector3:
	var yw: float = deg_to_rad(float(p[0]))
	var l: float = deg_to_rad(float(p[1]))
	var t: float = deg_to_rad(float(p[2]))
	var r: float = float(p[3])
	var local := Vector3(r * cos(l) + HOOP_OFF * cos(t), 0.05 + r * sin(l) + HOOP_OFF * sin(t), 0)
	return sh + local.rotated(Vector3.UP, yw)


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	if not v.has_meta("sk"):
		return
	var d: Dictionary = v.get_meta("sk")
	var dt: float = clampf(delta, 0.0, 0.1)
	var pose: Array = d["pose"]
	var target: Array
	var ph: float = -1.0
	if working:
		d["t"] = (float(d["t"]) if float(d["t"]) > 0.0 else START_S) + dt
		ph = fmod(float(d["t"]), CYCLE_S) / CYCLE_S
		target = _sample(d["keys"], ph)
		d["wet"] = 1.0
	else:
		d["t"] = 0.0
		var rest_k: float = v._rest
		target = [REST[0], lerpf(REST[1], 52.0, rest_k), REST[2] - clampf(speed * 10.0, 0.0, 14.0), REST[3]]
		d["wet"] = maxf(float(d["wet"]) - dt / 25.0, 0.0)
	# The arm follows the keyed pose with a little weight.
	var k: float = 1.0 - exp(-dt * (7.0 if working else 3.0))
	for i: int in 4:
		pose[i] = lerpf(float(pose[i]), float(target[i]), k)
	var shown: Array = pose.duplicate()
	# The shake: after tipping the catch, and now and then at rest to shed the drips.
	var shake: float = 0.0
	if working and ph > 0.67 and ph < 0.79:
		shake = sin((ph - 0.67) / 0.12 * TAU * 2.0) * 11.0 * (1.0 - (ph - 0.67) / 0.12)
	elif not working:
		d["shake_t"] = float(d["shake_t"]) - dt
		if float(d["shake_t"]) <= 0.0 and float(d["shake"]) < 0.0 and speed < 0.1 and v._rest < 0.5:
			d["shake"] = 0.0
			d["shake_t"] = 14.0 + fmod(v._seed * 7.3 + v._t, 9.0)
		if float(d["shake"]) >= 0.0:
			var s: float = float(d["shake"])
			shake = sin(s / 0.7 * TAU * 2.5) * 9.0 * (1.0 - s / 0.7)
			if s < 0.05:
				d["drip_t"] = 0.0
			d["shake"] = s + dt if s + dt < 0.7 else -1.0
	shown[2] = float(shown[2]) + (0.0 if Settings.reduced_motion else shake)
	_pose(v, shown)
	var sh: Vector3 = d["sh"]
	var hoop_p: Vector3 = _hoop_at(sh, shown)
	# The catch: gathers in the bag on the sweep, drops into the basket when the hoop tips.
	var catch_: WetSalvage = d["catch"]
	if working and ph > 0.16 and ph < 0.655:
		var net: Transform3D = d["yaw"].transform * d["lift"].transform * d["slide"].transform * d["wrist"].transform
		catch_.carry(net.translated_local(Vector3(HOOP_OFF, -0.051, 0)), smoothstep(0.16, 0.34, ph))
	else:
		catch_.release(Vector3(0, float(d["deck"]) + 0.04, BASKET_Z), working and ph >= 0.655, dt)
	# Drips off the wet net: faster just after work, slow at rest, never while working.
	var drips: Array = d["drips"]
	if not working:
		d["drip_t"] = float(d["drip_t"]) - dt
		if float(d["drip_t"]) <= 0.0:
			for dn: Node3D in drips:
				if not dn.visible:
					var jit := Vector3(sin(v._t * 13.1) * 0.06, 0, cos(v._t * 9.7) * 0.06)
					dn.position = hoop_p + Vector3(0, -0.1, 0) + jit
					dn.set_meta("vy", 0.0)
					dn.visible = true
					break
			var wet: float = float(d["wet"])
			d["drip_t"] = lerpf(3.2, 0.7, wet) + fmod(v._t * 1.37, 1.0) * 0.8
	for dn2: Node3D in drips:
		if dn2.visible:
			var vy: float = float(dn2.get_meta("vy")) - 9.8 * dt
			dn2.set_meta("vy", vy)
			dn2.position.y += vy * dt
			if dn2.position.y < 0.0:
				dn2.visible = false
	# The head turns on its neck to watch the hoop at work (the generic glance and nod ride on
	# top); idle it looks ahead.
	var neck: Node3D = d["neck"]
	var kk: float = 1.0 - exp(-dt * 3.0)
	var ny: float = 0.0
	var nx: float = 0.0
	if working:
		var to: Vector3 = hoop_p - (neck.position + Vector3(0, 0.22, 0))
		ny = clampf(atan2(-to.x, -to.z), -1.25, 1.25)
		nx = clampf(atan2(to.y, Vector2(to.x, to.z).length()) + 0.25, -0.35, 0.3)
	neck.rotation.y = lerp_angle(neck.rotation.y, ny, kk)
	neck.rotation.x = lerpf(neck.rotation.x, nx, kk)
	# Afloat it does not hop when idle; the head gives a little bob on its neck instead.
	var bob: float = 0.0
	if v.idle and not working:
		var hp: float = fmod(v._idle_t + v._seed, 5.5)
		if hp < 0.45:
			var hop: float = sin(hp / 0.45 * PI)
			if not v.hover:
				v._body.position.y -= hop * 0.07
			bob = hop * 0.03
	neck.position.y = float(d["neck_y"]) + bob
	neck.position.z = NECK_Z - HEAD_DUCK_M * smoothstep(70.0, 100.0, float(shown[1]))
	# A net in the water or a full hoop out over the side heels it a touch to starboard.
	var out: float = clampf((hoop_p.x - 0.4) / 0.5, 0.0, 1.0) * (1.0 if working else 0.3)
	d["heel"] = lerpf(float(d["heel"]), out, 1.0 - exp(-dt * 2.0))
	v._body.rotation.z -= float(d["heel"]) * (0.035 if not v.hover else 0.02)
