class_name WakeMoments
extends Node3D
## [fun-wakes] Every Verdance landmark's own few seconds when its base wakes, and the small thing it
## leaves behind: the Windpump coughs up a boot, the Gantry Crane sets down a piano, the Last Bus
## finds its way HOME... It plays in the world in front of the wake console; the camera and the
## controls stay the player's, and it says nothing on the message bar (the wake's own line is there).
##
## One node, a child of the landmark (HubLandmarkNode), so it lives and goes with the town:
##   WakeMoments.attach(landmark, site)   from StreetDressing, when the landmark is built
##   on_woke(site)                        from HubPurpose.woke (group "wake_moment"): plays it once
##   settle()                             the state it ends in; what a loaded or streamed-in base shows
## Everything that moves is a function of one time (_pose(t)), so quitting in the middle needs
## nothing saved: an awake base is simply shown settled. Sounds, puffs, words and lengths are in
## data/wake_moments.json; positions are the landmark's own metres (origin on the ground, front +Z).
## Dev: --wake-moment[=S] stands Lumi at this base's console, wakes it, and plays it again S seconds later (8).

const DATA: String = "res://data/wake_moments.json"
const GROUP: String = "wake_moment"
const FAR_M: float = 85.0      # the props are not drawn past this
const HIDE := Transform3D(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001), Vector3(0, -50, 0))

static var _cfg: Dictionary = {}

var lm: HubLandmarkNode
var id: String = ""
var cfg: Dictionary = {}
var t: float = -1.0            # seconds into the moment (-1: not playing)
var _p: Dictionary = {}        # the parts by name
var _clock: float = 0.0        # the idle movement's own time
var _near: bool = false
var _look_t: float = 0.0
var _solid: StaticBody3D       # goes solid once Lumi is not standing in it
var _sky: SkyDirector
var _dev_t: float = 0.0
var _dev_stood: bool = false
var _dev_ran: bool = false


static func all() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(DATA)
	return _cfg


## Gives a landmark its moment (null: this base has none).
static func attach(landmark: HubLandmarkNode, site: int, planet: String = "verdance") -> WakeMoments:
	if planet != "verdance" or landmark == null:
		return null
	var base: String = str(HubPlan.entry(planet, site).get("id", ""))
	var c: Variant = (all().get("moments", {}) as Dictionary).get(base)
	if not c is Dictionary:
		return null
	var m := WakeMoments.new()
	m.name = "WakeMoment"
	m.lm = landmark
	m.id = base
	m.cfg = c
	m.set_meta("site", site)
	landmark.add_child(m)
	return m


func _ready() -> void:
	add_to_group(GROUP)
	call("_make_" + id)
	for v: Node in find_children("*", "GeometryInstance3D", true, false):
		(v as GeometryInstance3D).visibility_range_end = FAR_M
	if lm.powered:
		settle()
	else:
		_pose(0.0)
	# Once a second: is Lumi near, how light is it. The movement runs only while it is worth it.
	var tm := Timer.new()
	tm.wait_time = 1.0
	tm.timeout.connect(_look)
	add_child(tm)
	tm.start()
	set_process(false)


func seconds() -> float:
	return float(cfg.get("seconds", 10.0))


func playing() -> bool:
	return t >= 0.0


## The base woke in play. Too far to see: it goes straight to how it ends.
func on_woke(site: int) -> void:
	if site != int(get_meta("site", -1)) or playing():
		return
	if not is_visible_in_tree() or Audio.listener_distance(global_position) > float(all().get("heard_m", 90.0)):
		settle()
		return
	play()


func play() -> void:
	print("[wake-moment] %s plays" % id)
	t = 0.0
	_pose(0.0)
	set_process(true)


## The landmark's level changed without a wake in play (an old save catching up).
func level_changed() -> void:
	if is_node_ready() and not playing() and lm.powered:
		settle()


func settle() -> void:
	t = -1.0
	lm.spin_k = 1.0
	set_process(false)
	_pose(seconds())
	_look()


func _process(delta: float) -> void:
	if playing():
		var was: float = t
		t += delta
		_fire(was, t)
		if t >= seconds():
			settle()
		else:
			_pose(t)
		return
	if not _near:
		set_process(false)
		return
	_clock += delta
	_idle()


## Sounds and puffs whose second lies in this step.
func _fire(from: float, to: float) -> void:
	if not Audio.film_quiet_now():
		for c: Array in cfg.get("cues", []):
			if float(c[0]) > from and float(c[0]) <= to:
				Audio.play_at(str(c[1]), global_position, float(c[2]), float(c[3]), 0.02, "", 16.0, FAR_M)
	for c: Array in cfg.get("puffs", []):
		if float(c[0]) > from and float(c[0]) <= to:
			Vfx.burst(str(c[1]), global_transform * _v(c[2]), Color.html(str(c[4])), float(c[3]))


func _look() -> void:
	if not is_inside_tree():
		return
	if DevHooks.has("wake-moment"):
		_dev()
	if playing() or not lm.powered:
		return
	_near = Audio.listener_distance(global_position) < float(all().get("near_m", 45.0))
	if has_method("_light_" + id):
		call("_light_" + id, _day())
	if _near and has_method("_idle_" + id) and not Settings.reduced_motion:
		set_process(true)
	if _solid and _solid.process_mode == Node.PROCESS_MODE_DISABLED:
		var lumi := get_tree().get_first_node_in_group("player") as Node3D
		if lumi == null or lumi.global_position.distance_to(_solid.global_position) > 2.2:
			_solid.process_mode = Node.PROCESS_MODE_INHERIT


## Dev: stands Lumi at the console of the base he is at and wakes it for free (the real wake); again
## every S seconds after that.
func _dev() -> void:
	var hp := get_tree().root.find_child("HubPurpose", true, false) as HubPurpose
	if hp == null or hp.site != int(get_meta("site")) or playing():
		return
	_dev_t += 1.0
	var lumi := hp.so.w.get("patch") as Node3D
	if _dev_t == 2.0 and lumi and not _dev_stood:
		_dev_stood = true
		lumi.global_position = global_transform * (lm.data.kiosk + Vector3(0, 0.4, 1.5))
		hp.so.cam.reset_frame(-global_basis.z.normalized())
		hp.so.cam.snap()
	if _dev_t < (6.0 if not _dev_ran else seconds() + DevHooks.get_f("wake-moment", 8.0)):
		return
	_dev_t = 0.0
	_dev_ran = true
	if lm.powered:
		play()
	else:
		hp.wake(int(get_meta("site")), true)


func _pose(s: float) -> void:
	call("_pose_" + id, s)


func _idle() -> void:
	call("_idle_" + id)


# --- Helpers -----------------------------------------------------------------------------------------

static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## 0 before a, 1 after b, soft in between.
static func _k(s: float, a: float, b: float) -> float:
	return smoothstep(a, b, s)


## A hop from a to b, h metres high.
static func _arc(a: Vector3, b: Vector3, h: float, k: float) -> Vector3:
	return a.lerp(b, k) + Vector3(0, 4.0 * h * k * (1.0 - k), 0)


## 1 by day, 0 at night.
func _day() -> float:
	if _sky == null and is_inside_tree():
		var found: Array[Node] = get_tree().root.find_children("*", "SkyDirector", true, false)
		_sky = found[0] as SkyDirector if not found.is_empty() else null
	return _sky.daylight if is_instance_valid(_sky) else 1.0


func _kit(seed_: int = 1, state: String = "repaired") -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, HubLandmarks.language(), state)


func _add(key: String, n: Node3D, at: Transform3D = Transform3D.IDENTITY, parent: Node3D = null) -> Node3D:
	n.name = key.to_pascal_case()
	n.transform = at
	(parent if parent else self).add_child(n)
	_p[key] = n
	return n


## A box Lumi can not walk through.
func _block(size: Vector3, at: Transform3D) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = PhysLayers.PROP
	sb.transform = at
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)
	return sb


## Words on a sign, never wider than w metres in any language.
func _words(text: String, w: float, h: float, col: Color, lit: bool = false) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.face("bold", 2)
	l.font_size = 72
	l.outline_size = 0
	l.modulate = col
	l.shaded = not lit
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	_write(l, text, w, h)
	return l


static func _write(l: Label3D, text: String, w: float, h: float, lines: int = 1) -> void:
	l.text = text
	if lines == 2 and " " in text:  # broken at the space nearest its middle
		var best: int = -1
		for i: int in text.length():
			if text[i] == " " and (best < 0 or absi(i * 2 - text.length()) < absi(best * 2 - text.length())):
				best = i
		l.text = text.substr(0, best) + "\n" + text.substr(best + 1)
		text = l.text.get_slice("\n", 0) if best * 2 > text.length() else l.text.get_slice("\n", 1)
	var ink: Vector2 = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
	l.pixel_size = minf(h / 72.0, w / maxf(ink.x, 1.0))


## Soft white puffs in one draw call (the steam puff's material); COLOR per puff.
func _puffs(n: int, size: float) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = Vfx._quad_material(Vfx._soft_tex, false)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 14, 18))
	return mi


## Light and water: vertex colours, seen from both sides, no shadow.
static func _sheen(shaded: bool, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if shaded else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_receive_shadows = true
	else:
		m.vertex_color_is_srgb = true
	return m


## A sheet from rows of points (every row as long), each point with its colour.
static func _sheet(rows: Array, cols: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: int in rows.size():
		for i: int in (rows[r] as Array).size():
			st.set_color(cols[r][i])
			st.set_normal(Vector3.UP)
			st.add_vertex(rows[r][i])
	var n: int = (rows[0] as Array).size()
	for r: int in rows.size() - 1:
		for i: int in n - 1:
			var a: int = r * n + i
			for k: int in [a, a + 1, a + n, a + 1, a + n + 1, a + n]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A falling stream, 1 m long from its origin down: scale it to the drop.
static func _stream(r: float) -> MeshInstance3D:
	var rows: Array = []
	var cols: Array = []
	for i: int in 5:
		var row: Array = []
		var c: Array = []
		var f: float = i / 4.0
		for k: int in 9:
			var a: float = TAU * k / 8.0
			row.append(Vector3(cos(a) * r * lerpf(1.0, 0.72, sin(f * PI)), -f, sin(a) * r * lerpf(1.0, 0.72, sin(f * PI))))
			c.append(Color(0.78, 0.92, 0.96, 0.62 if k % 2 == 0 else 0.4))
		rows.append(row)
		cols.append(c)
	return _sheet(rows, cols, _sheen(true))


## Real animals (fauna/fauna_models.gd), n of one kind: a standing and a flying look each.
func _flock(species: String, n: int) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/fauna.gdshader") as Shader
	var coats := PackedVector3Array()
	coats.resize(8)
	coats.fill(Vector3.ONE)
	mat.set_shader_parameter("coats", coats)
	for look: String in ["", "_fly"]:
		if look != "" and species == "duck":
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true  # without them the Compatibility renderer draws the animals black (fauna.gd _batch)
		mm.mesh = FaunaModels.mesh(species + look)
		mm.instance_count = n
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 16, 24))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add("flock" + look, mi)
		for i: int in n:
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_transform(i, HIDE)


## Bird i: k 0 not here yet, 0..1 on its way from `from`, 1 on its seat; down: its head (0 up, 1 at its toes).
func _bird(i: int, from: Vector3, seat: Vector3, face: Vector3, k: float, s: float, down: float = 0.0, big: float = 1.0) -> void:
	var fly: MultiMesh = (_p["flock_fly"] as MultiMeshInstance3D).multimesh
	var sit: MultiMesh = (_p["flock"] as MultiMeshInstance3D).multimesh
	var up: bool = k > 0.0 and k < 1.0
	if up:
		var rise: float = minf(0.8, from.distance_to(seat) * 0.4)
		var at: Vector3 = from.lerp(seat, k) + Vector3(0, sin(k * PI) * rise, 0)
		var nxt: Vector3 = from.lerp(seat, minf(k + 0.03, 1.0)) + Vector3(0, sin(minf(k + 0.03, 1.0) * PI) * rise, 0)
		var dir: Vector3 = nxt - at if nxt.distance_to(at) > 0.001 else seat - from
		dir.y *= 0.4
		fly.set_instance_transform(i, Transform3D(Basis.looking_at(dir).scaled(Vector3.ONE * big), at + Vector3(0, 0.12, 0)))
		fly.set_instance_custom_data(i, _gait(s * 24.0 + i, 0.9, 0.0))
	else:
		fly.set_instance_transform(i, HIDE)
	sit.set_instance_transform(i, Transform3D(Basis.looking_at(face).scaled(Vector3.ONE * big), seat) if k >= 1.0 else HIDE)
	sit.set_instance_custom_data(i, _gait(0.0, 0.0, down))


## The fauna shader's instance data: leg or wing phase, its amount, the head's pitch (down +) and turn.
static func _gait(phase: float, amount: float, down: float, turn: float = 0.0) -> Color:
	return Color(fposmod(phase, TAU), amount, floorf((clampf(turn, -1.5, 1.5) + 2.0) * 50.0) + (clampf(down, -0.9, 1.4) + 1.0) / 2.5 * 0.99, 0.0)


## Now and then a peck: 0 most of the time, a dip or two, different for every bird.
static func _peck(clock: float, i: int) -> float:
	var c: float = fposmod(clock * 0.31 + i * 0.37, 1.0)
	return maxf(0.0, sin(c * TAU * 4.0)) * (1.0 if c < 0.25 else 0.0)


# --- Windpump: it coughs, spits out a boot, then clean water and birds ----------------------------------

const SPOUT := Vector3(2.98, 1.02, 2.43)
const TROUGH := Vector3(2.38, 0.0, 2.92)
const BOOT := Vector3(1.95, 0.0, 4.0)


func _make_garden_row() -> void:
	var out: Vector3 = (TROUGH - SPOUT) * Vector3(1, 0, 1)
	var yaw: float = rad_to_deg(atan2(out.x, out.z))
	var b: KitMesh.Builder = _kit(3)
	# An overflow spout through the basin's rim, and a stone trough under it.
	var o: Vector3 = out.normalized()
	b.rod("paint:pipe", SPOUT - o * 0.35 + Vector3(0, 0.02, 0), SPOUT + o * 0.42, 0.13, 12)
	b.add("paint:main", KitMesh.bevel_cylinder(0.18, 0.12, 0.03, 12), KitMesh.look_y(SPOUT + o * 0.32, o))
	var tr_: Transform3D = _x(TROUGH, Vector3(0, yaw, 0))
	b.box("concrete", Vector3(1.7, 0.14, 0.8), tr_ * _x(Vector3(0, 0.07, 0)), 0.04)
	for sz: float in [-0.34, 0.34]:
		b.box("concrete", Vector3(1.7, 0.42, 0.12), tr_ * _x(Vector3(0, 0.3, sz)), 0.04)
	for sx: float in [-0.79, 0.79]:
		b.box("concrete", Vector3(0.12, 0.42, 0.8), tr_ * _x(Vector3(sx, 0.3, 0)), 0.04)
	_add("trough", KitMesh.instance(b))
	_block(Vector3(1.7, 0.5, 0.8), tr_ * _x(Vector3(0, 0.25, 0)))
	var w: KitMesh.Builder = _kit(4)
	w.box("paint:water", Vector3(1.5, 0.03, 0.6), Transform3D.IDENTITY, 0.01)
	_add("water", KitMesh.instance(w), tr_ * _x(Vector3(0, 0.15, 0)))
	_add("stream", _stream(0.085), _x(SPOUT + o * 0.42))
	# The boot: 300 years in a pipe. A flower likes it.
	var g: KitMesh.Builder = _kit(5)
	g.box("paint:#5b3a24", Vector3(0.24, 0.17, 0.52), _x(Vector3(0, 0.12, 0.1)), 0.075, 3)
	g.add("paint:#5b3a24", KitMesh.lathe(PackedVector3Array([Vector3(0.115, 0.1, 0), Vector3(0.12, 0.3, 0), Vector3(0.145, 0.5, 0), Vector3(0.16, 0.52, 0), Vector3(0.13, 0.53, 0), Vector3(0.12, 0.4, 0), Vector3(0, 0.38, 0)]), 14), _x(Vector3(0, 0, -0.06)))
	g.box("paint:#241a14", Vector3(0.26, 0.05, 0.56), _x(Vector3(0, 0.025, 0.1)), 0.02)
	g.box("paint:#241a14", Vector3(0.2, 0.08, 0.16), _x(Vector3(0, 0.05, -0.1)), 0.02)
	for k: int in 3:
		g.rod("paint:#d9c9a0", Vector3(-0.07, 0.24 + k * 0.08, 0.07 - k * 0.012), Vector3(0.07, 0.26 + k * 0.08, 0.07 - k * 0.012), 0.012, 5)
	_add("boot", KitMesh.instance(g))
	var f: KitMesh.Builder = _kit(6)
	f.tube("paint:#4d7a3a", PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0.2, 0.01), Vector3(0.0, 0.36, 0.05)]), 0.014, 6)
	var head: Transform3D = _x(Vector3(0, 0.37, 0.06), Vector3(38, 0, 0))
	for k: int in 7:
		f.box("paint:#e7a02c", Vector3(0.05, 0.018, 0.11), head * _x(Vector3.ZERO, Vector3(0, k * 360.0 / 7.0, 0)) * _x(Vector3(0, 0, 0.075), Vector3(-14, 0, 0)), 0.008)
	f.cyl("paint:#5a3216", 0.04, 0.03, head * _x(Vector3(0, -0.005, 0)), 0.01, 10)
	for sx: float in [-1.0, 1.0]:
		f.box("paint:#4d7a3a", Vector3(0.12, 0.012, 0.045), _x(Vector3(sx * 0.06, 0.16, 0.01), Vector3(0, 20, sx * 28.0)), 0.005)
	_add("flower", KitMesh.instance(f), _x(Vector3(0, 0.36, -0.06)), _p["boot"])
	_flock("songbird", 3)


func _pose_garden_row(s: float) -> void:
	var awake: bool = playing() or lm.powered
	var boot: Node3D = _p["boot"]
	boot.visible = awake and s >= 2.7
	var mouth: Vector3 = SPOUT + (TROUGH - SPOUT).normalized() * 0.5
	var fly: float = clampf((s - 2.7) / 1.05, 0.0, 1.0)
	var hop: float = clampf((s - 3.75) / 0.4, 0.0, 1.0)
	boot.position = _arc(mouth, BOOT + Vector3(0.1, 0, -0.3), 2.3, fly) if fly < 1.0 else _arc(BOOT + Vector3(0.1, 0, -0.3), BOOT, 0.22, hop)
	boot.basis = Basis.from_euler(Vector3(-TAU * 2.0 * fly - 0.5 * sin(hop * PI), deg_to_rad(25.0), 0.0))
	(_p["flower"] as Node3D).scale = Vector3.ONE * maxf(0.001, _k(s, 9.6, 11.2))
	# First a rusty dribble, then the real thing.
	var run: float = _k(s, 4.6, 5.6) if awake else 0.0
	var st: Node3D = _p["stream"]
	st.visible = run > 0.0
	st.scale = Vector3(lerpf(0.35, 1.0, _k(s, 5.4, 6.4)), maxf(0.02, (st.position.y - 0.4) * run), lerpf(0.35, 1.0, _k(s, 5.4, 6.4)))
	(_p["water"] as Node3D).position.y = lerpf(0.15, 0.4, _k(s, 5.0, 7.4)) if awake else 0.15
	_birds_garden_row(s, _clock)


func _birds_garden_row(s: float, clock: float) -> void:
	var side: Vector3 = (TROUGH - SPOUT).cross(Vector3.UP).normalized()
	var toward: Vector3 = (TROUGH - SPOUT).normalized() * 0.34
	var seats: Array[Vector3] = [TROUGH + toward + side * 0.45, TROUGH + toward - side * 0.1, TROUGH - side * 0.8]
	for i: int in 3:
		var seat: Vector3 = seats[i] + Vector3(0, 0.51, 0)
		var k: float = clampf((s - 6.7 - i * 0.6) / 1.5, 0.0, 1.0) if playing() or lm.powered else 0.0
		var face: Vector3 = (TROUGH - seats[i]) * Vector3(1, 0, 1) + side * 0.12 * (i - 1)
		_bird(i, Vector3(-4.0 + i * 1.5, 7.5, -3.0 + i), seat, face, 1.0 - pow(1.0 - k, 1.6), s, 1.2 * _peck(clock + maxf(s - 8.5, 0.0), i), 1.25)


func _idle_garden_row() -> void:
	_birds_garden_row(seconds(), _clock)


# --- Gantry Crane: what hung there was a piano ---------------------------------------------------------

const PIANO := Vector3(-1.2, 0.0, 2.1)


func _make_gantry_works() -> void:
	var b: KitMesh.Builder = _kit(7)
	var wood: String = "paint:#4a2a1c"
	b.box(wood, Vector3(1.62, 1.3, 0.42), _x(Vector3(0, 0.73, -0.16)), 0.03)
	b.box(wood, Vector3(1.72, 0.06, 0.5), _x(Vector3(0, 1.4, -0.14)), 0.02)
	for sx: float in [-0.78, 0.78]:
		b.box(wood, Vector3(0.1, 0.2, 0.42), _x(Vector3(sx, 0.74, 0.2)), 0.025)
		b.box(wood, Vector3(0.1, 0.62, 0.1), _x(Vector3(sx, 0.34, 0.33)), 0.03)
		b.box(wood, Vector3(0.12, 0.08, 0.66), _x(Vector3(sx, 0.07, 0.07)), 0.02)
	b.box(wood, Vector3(1.56, 0.08, 0.4), _x(Vector3(0, 0.66, 0.2)), 0.02)
	# The keys: one white board with dark gaps, the blacks in twos and threes.
	b.box("paint:#e9e2cd", Vector3(1.44, 0.05, 0.24), _x(Vector3(0, 0.72, 0.26)), 0.01)
	for k: int in 28:
		var x: float = -0.72 + 1.44 * k / 28.0
		if k > 0:
			b.box("paint:#6b6250", Vector3(0.006, 0.006, 0.24), _x(Vector3(x, 0.746, 0.262)), 0.0)
			if not [0, 3].has(k % 7):
				b.box("paint:#15130f", Vector3(0.028, 0.04, 0.14), _x(Vector3(x, 0.76, 0.21)), 0.006)
	b.box(wood, Vector3(1.46, 0.3, 0.03), _x(Vector3(0, 1.0, 0.075), Vector3(-10, 0, 0)), 0.01)
	b.box("paint:#d8cda9", Vector3(0.42, 0.3, 0.012), _x(Vector3(0.02, 1.04, 0.115), Vector3(-10, 0, 0)), 0.002)
	for sx: float in [-0.12, 0.12]:
		b.box("paint:#c98a2b", Vector3(0.09, 0.03, 0.14), _x(Vector3(sx, 0.09, 0.2)), 0.012)
	_add("piano", KitMesh.instance(b))
	# The bundle it hung in: canvas over it, two ropes round it.
	var c: KitMesh.Builder = _kit(8)
	c.box("paint:#8b7d5e", Vector3(1.86, 1.52, 0.98), _x(Vector3(0, 0.76, 0.02)), 0.14, 3)
	_add("canvas", KitMesh.instance(c))
	var h: KitMesh.Builder = _kit(9)
	h.box("paint:#8b7d5e", Vector3(1.75, 0.2, 0.62), _x(Vector3(0, 0.08, 0)), 0.09, 3)
	h.box("paint:#7a6d52", Vector3(1.1, 0.24, 0.42), _x(Vector3(0.22, 0.14, 0.05), Vector3(0, 14, 5)), 0.11, 3)
	_add("heap", KitMesh.instance(h))
	var r: KitMesh.Builder = _kit(10)
	for sx: float in [-0.5, 0.5]:
		r.box("paint:#c9b48a", Vector3(0.06, 1.56, 1.02), _x(Vector3(sx, 0.77, 0.02)), 0.02)
	r.rod("paint:#c9b48a", Vector3(-0.5, 1.54, 0.02), Vector3(0, 2.25, 0.02), 0.035, 6)
	r.rod("paint:#c9b48a", Vector3(0.5, 1.54, 0.02), Vector3(0, 2.25, 0.02), 0.035, 6)
	r.add("dark_steel", KitMesh.bevel_cylinder(0.12, 0.2, 0.03, 10), _x(Vector3(0, 2.2, 0.02)))
	_add("ropes", KitMesh.instance(r))
	var line: KitMesh.Builder = _kit(11)
	line.rod("paint:#c9b48a", Vector3.ZERO, Vector3(0, 1, 0), 0.035, 6)
	_add("line", KitMesh.instance(line))
	_solid = _block(Vector3(1.75, 1.45, 0.85), _x(PIANO + Vector3(0, 0.72, 0)))
	_solid.process_mode = Node.PROCESS_MODE_DISABLED
	_flock("pigeon", 1)


func _pose_gantry_works(s: float) -> void:
	var y: float = 6.2 * (1.0 - _k(s, 0.8, 5.1))
	var calm: float = 0.0 if Settings.reduced_motion else 1.0
	var sway: float = calm * sin(s * 1.9) * 0.035 * minf(y, 1.0)
	var at := Transform3D(Basis.from_euler(Vector3(0, 0.12 + sway * 3.0, sway)), PIANO + Vector3(0, y, 0))
	var bare: float = _k(s, 5.9, 6.7)
	(_p["piano"] as Node3D).transform = at
	(_p["piano"] as Node3D).visible = s > 5.0
	var canvas: Node3D = _p["canvas"]
	canvas.transform = at.translated_local(Vector3(0, 0, -0.75 * bare)).scaled_local(Vector3(1.0, maxf(0.1, 1.0 - bare), 1.0))
	canvas.visible = bare < 1.0
	(_p["heap"] as Node3D).transform = _x(PIANO + Vector3(-0.1, 0, -0.8), Vector3(0, 9, 0))
	(_p["heap"] as Node3D).visible = bare >= 1.0
	# The ropes let go and are drawn up to the girder.
	var up: float = 9.0 * _k(s, 6.0, 9.0)
	(_p["ropes"] as Node3D).transform = at.translated_local(Vector3(0, up, 0))
	(_p["ropes"] as Node3D).visible = s < 5.7
	var line: Node3D = _p["line"]
	line.position = at.origin + Vector3(0, 2.3 + up, 0)
	line.scale = Vector3(1, maxf(0.01, 11.0 - line.position.y), 1)
	line.visible = line.position.y < 10.9
	_bird_gantry_works(s, _clock)


## A small bird comes down on the keys: that is the note. It moves up to the lid, and tries one more.
func _bird_gantry_works(s: float, clock: float) -> void:
	var tilt := Basis(Vector3.UP, 0.12)
	var keys: Vector3 = PIANO + tilt * Vector3(0.3, 0.77, 0.24)
	var keys2: Vector3 = PIANO + tilt * Vector3(-0.18, 0.77, 0.24)
	var lid: Vector3 = PIANO + tilt * Vector3(0.55, 1.43, -0.05)
	var face := Vector3(0.7, 0, 1.0)
	if s < 8.7:
		_bird(0, Vector3(5.0, 6.5, -4.0), keys, face, clampf((s - 7.0) / 1.7, 0.0, 1.0), s, 0.0, 1.35)
	elif s < 10.6:
		_bird(0, keys, keys2, face, maxf(0.0001, clampf((s - 10.2) / 0.4, 0.0, 1.0)) if s > 10.2 else 0.0, s, 0.0, 1.35)
		if s <= 10.2:
			_bird(0, keys, keys, face, 1.0, s, 1.3 * _k(s, 8.7, 8.9) * (1.0 - _k(s, 9.5, 9.8)), 1.35)
	elif s < seconds():
		_bird(0, keys2, lid, face, clampf((s - 11.2) / 0.6, 0.0001, 1.0) if s > 11.2 else 0.0, s, 0.0, 1.35)
		if s <= 11.2:
			_bird(0, keys2, keys2, face, 1.0, s, 0.0, 1.35)
	else:
		_bird(0, keys2, lid, face, 1.0 if lm.powered else 0.0, s, 0.7 * _peck(clock, 0), 1.35)


func _idle_gantry_works() -> void:
	_bird_gantry_works(seconds(), _clock)


# --- Signal Mast: every loudspeaker asks "hello?" -------------------------------------------------------

const HELLO_S: Array[float] = [0.7, 2.0, 3.3, 5.3]
const LAMPS: int = 12


func _make_signal_heights() -> void:
	# Three old street loudspeakers and one very small one by the console.
	var at: Array = [_x(Vector3(-2.5, 3.1, 2.7), Vector3(0, 28, 0)), _x(Vector3(3.75, 3.1, 0.5), Vector3(0, -10, 0)), _x(Vector3(0.0, 4.6, 1.0), Vector3(12, 4, 0)), _x(Vector3(2.1, 0.62, 3.5), Vector3(-14, -14, 0))]
	var big: Array[float] = [1.0, 1.0, 1.5, 0.45]
	var b: KitMesh.Builder = _kit(12)
	b.rod("paint:frame", Vector3(-2.5, 0, 2.62), Vector3(-2.5, 3.1, 2.62), 0.07, 10)
	b.box("concrete", Vector3(0.6, 0.14, 0.6), _x(Vector3(-2.5, 0.07, 2.62)), 0.04)
	b.rod("paint:frame", Vector3(3.75, 2.5, 0.42), Vector3(3.75, 3.1, 0.42), 0.05, 8)
	b.rod("paint:frame", Vector3(2.1, 0, 3.46), Vector3(2.1, 0.6, 3.46), 0.03, 8)
	b.cyl("concrete", 0.16, 0.06, _x(Vector3(2.1, 0, 3.46)), 0.02, 12)
	_add("stands", KitMesh.instance(b))
	_block(Vector3(0.4, 3.2, 0.4), _x(Vector3(-2.5, 1.6, 2.62)))
	var horn: KitMesh.Builder = _kit(13)
	horn.add("paint:main", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.09, 0.14, 0), Vector3(0.18, 0.34, 0), Vector3(0.36, 0.5, 0), Vector3(0.4, 0.51, 0), Vector3(0.36, 0.48, 0), Vector3(0.17, 0.3, 0), Vector3(0, 0.2, 0)]), 18), _x(Vector3.ZERO, Vector3(90, 0, 0)))
	horn.add("paint:accent", KitMesh.bevel_cylinder(0.15, 0.22, 0.03, 14), _x(Vector3(0, 0, -0.14), Vector3(90, 0, 0)))
	horn.add("dark_steel", KitMesh.bevel_cylinder(0.075, 0.2, 0.02, 10), _x(Vector3(0, 0, 0.12), Vector3(90, 0, 0)))
	var mesh: ArrayMesh = horn.commit()
	for i: int in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		KitMat.apply(mi, "repaired", true)
		_add("horn%d" % i, mi, (at[i] as Transform3D).scaled_local(Vector3.ONE * big[i]))
		var l: Label3D = _words(tr(str((cfg["hello"] as Array)[i])), 3.0, 0.72 if i < 3 else 0.5, Color(1.0, 0.95, 0.82), true)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.outline_size = 10
		l.outline_modulate = Color(0.1, 0.1, 0.12, 0.8)
		_add("say%d" % i, l, _x((at[i] as Transform3D).origin + Vector3(0, 0.65 * big[i] + 0.25, 0.2)))
	# Lamps up the mast (its radius follows hub_landmarks.gd _radio_mast).
	var h: float = lm.data.top.y - 2.1
	for i: int in LAMPS:
		var y: float = lerpf(3.0, h - 0.8, float(i) / (LAMPS - 1))
		var r: float = lerpf(0.78, 0.34, clampf((y - 2.4) / (h - 2.4), 0.0, 1.0)) + 0.06
		var bulb := MeshInstance3D.new()
		bulb.mesh = ProcMesh.sphere(0.2, 12, 6)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add("lamp%d" % i, bulb, _x(Vector3(sin(0.42) * r, y, cos(0.42) * r)))
	_lamps(0)


func _lamps(lit: int, skip: int = -1) -> void:
	var on: Material = KitMat.for_key("trim:green", "repaired", true)
	var off: Material = KitMat.for_key("trim:green", "repaired", false)
	for i: int in LAMPS:
		(_p["lamp%d" % i] as MeshInstance3D).material_override = on if i < lit and i != skip else off


func _pose_signal_heights(s: float) -> void:
	for i: int in 4:
		var u: float = s - HELLO_S[i]
		var talk: float = clampf(1.0 - absf(u - 0.35) / 0.35, 0.0, 1.0) if playing() else 0.0
		var base: float = [1.0, 1.0, 1.5, 0.45][i]
		var beat: float = 0.0 if Settings.reduced_motion else 0.09 * talk * absf(sin(u * 14.0))
		(_p["horn%d" % i] as Node3D).scale = Vector3.ONE * base * (1.0 + beat)
		var l: Label3D = _p["say%d" % i]
		var show_k: float = clampf(minf(u * 6.0, (1.9 - u) * 3.0), 0.0, 1.0) if playing() else 0.0
		l.visible = show_k > 0.0
		l.modulate.a = show_k
		l.outline_modulate.a = show_k * 0.8
	_lamps(int(clampf((s - 6.6) / 2.2, 0.0, 1.0) * LAMPS) if playing() or lm.powered else 0)


## One lamp's gap runs up the mast now and then, like a thought.
func _idle_signal_heights() -> void:
	var c: float = fposmod(_clock, 7.0)
	var step: int = int(c / 0.16) if c < LAMPS * 0.16 else -1
	if step != int(_p.get("step", -2)):
		_p["step"] = step
		_lamps(LAMPS, step)


# --- Big Wheel: somebody has been waiting to get off -----------------------------------------------------

const WHEEL_STOP: float = 4.4
const GNOME := Vector3(1.65, 0.0, 3.6)


func _make_fairground() -> void:
	var g: Node3D = EggProps.gnome(0)
	g.scale *= 1.2
	# A beard as long as the wait.
	var b: KitMesh.Builder = _kit(15)
	for k: int in 3:
		var x: float = (k - 1) * 0.035
		b.tube("paint:#efece2", PackedVector3Array([Vector3(x, 0.29, 0.07), Vector3(x * 1.3, 0.16, 0.13), Vector3(x * 1.3, 0.045, 0.2), Vector3(x * 1.2 + 0.03, 0.03, 0.42), Vector3(x + 0.12, 0.03, 0.62), Vector3(x * 0.4 + 0.24, 0.03, 0.78)]), 0.034, 8, 0.1)
	b.box("paint:red", Vector3(0.14, 0.03, 0.03), _x(Vector3(0.13, 0.055, 0.62), Vector3(0, 35, 0)), 0.01)
	g.add_child(KitMesh.instance(b))
	_add("gnome", g)
	_p["size"] = g.scale


func _pose_fairground(s: float) -> void:
	var gn: Node3D = _p["gnome"]
	gn.visible = playing() or lm.powered
	var step: float = TAU / maxf(1.0, lm.data.gondola_n)
	if playing():
		# The wheel brings the ninth cabin down to the deck, waits, then goes on turning by itself.
		lm.spin_k = _k(s, 8.6, 11.0)
		if s < 8.6:
			lm.turn_to(step * _k(s, 0.3, WHEEL_STOP))
	var a: float = step * 8.0 + step * _k(s, 0.3, WHEEL_STOP)
	var cab: Vector3 = lm.data.spin_at + Vector3(cos(a), sin(a), 0) * lm.data.gondola_r + Vector3(0, -0.6, 0.15)
	var deck := Vector3(0.1, lm.data.spin_at.y - lm.data.gondola_r - 0.85, 1.75)
	var rail: Vector3 = deck + Vector3(0.15, 1.05, 0.7)
	var out: float = clampf((s - 5.8) / 0.6, 0.0, 1.0)
	var climb: float = clampf((s - 6.7) / 0.35, 0.0, 1.0)
	var jump: float = clampf((s - 7.3) / 0.7, 0.0, 1.0)
	gn.position = cab
	if out > 0.0:
		gn.position = _arc(cab, deck, 0.25, out)
	if climb > 0.0:
		gn.position = _arc(deck, rail, 0.3, climb)
	if jump > 0.0:
		gn.position = _arc(rail, GNOME, 0.35, jump * jump)
	# It stretches, bows to Lumi, and stays.
	var bow: float = _k(s, 8.7, 9.2) * (1.0 - _k(s, 9.7, 10.3))
	var squash: float = 0.0 if Settings.reduced_motion else sin(clampf((s - 8.0) / 0.35, 0.0, 1.0) * PI) * 0.25
	gn.basis = Basis.from_euler(Vector3(bow * 0.6, -0.55, 0)).scaled_local((_p["size"] as Vector3) * Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5))


# --- Tall Stack: one perfect ring, and a smaller one through it -------------------------------------------

const RING_N: int = 30


func _make_stack_works() -> void:
	_add("rings", _puffs(RING_N * 2 - 10, 1.0))


func _pose_stack_works(s: float) -> void:
	_rings(s if playing() else -1.0)


## The rings leave the scrubber's louvre, float out over the console and hang there facing Lumi.
func _rings(s: float) -> void:
	var mi: MultiMeshInstance3D = _p["rings"]
	mi.visible = s > 2.5 and s < 10.6
	if not mi.visible:
		return
	var from := Vector3(5.95, 1.8, 2.0)
	var hang := Vector3(6.3, 5.0, 2.6)  # clear of the white walls: a ring needs sky behind it
	var eye := Vector3(1.0, 2.6, 9.5)
	var tone: float = lerpf(0.4, 1.0, _day())
	var n: int = 0
	for ring: int in 2:
		var u: float = s - (2.6 if ring == 0 else 5.4)
		var k: float = 1.0 - exp(-maxf(u, 0.0) * (0.85 if ring == 0 else 0.6))
		var c: Vector3 = from.lerp(hang, k) if ring == 0 else from.lerp(hang, minf(u / 1.7, 1.0)) + (Vector3(-0.5, 0.55, 1.0) * maxf(u - 1.7, 0.0) * 0.8)
		var r: float = lerpf(0.3, 1.5, k) if ring == 0 else lerpf(0.16, 0.62, k)
		var a: float = clampf(u * 4.0, 0.0, 1.0) * (1.0 - _k(s, 8.2, 10.4))
		var face: Vector3 = (eye - c).normalized()
		var right: Vector3 = Vector3.UP.cross(face).normalized()
		var up: Vector3 = face.cross(right)
		var count: int = RING_N if ring == 0 else RING_N - 10
		for i: int in count:
			var w: float = TAU * i / count
			var wob: float = 1.0 + 0.03 * sin(w * 3.0 + s * 1.4)
			var at: Vector3 = c + (right * cos(w) + up * sin(w)) * r * wob
			mi.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * (0.32 + r * 0.4)), at))
			mi.multimesh.set_instance_color(n, Color(tone, tone, tone * 0.98, a * 0.85) if u > 0.0 else Color(1, 1, 1, 0))
			n += 1


## Now and then another pair, quietly.
func _idle_stack_works() -> void:
	var gap: float = float(cfg.get("again", 24.0))
	_rings(fposmod(_clock, gap + seconds()) - gap)


# --- Last Bus: it looks for the right sign -----------------------------------------------------------------

const FLIP_S: Array[float] = [0.8, 2.0, 3.2, 4.4, 5.9]
const DOOR := Vector3(1.75, 1.76, 0.71)


func _make_bus_depot() -> void:
	var b: KitMesh.Builder = _kit(16)
	b.box("paint:frame", Vector3(3.5, 0.62, 0.16), _x(Vector3(1.95, 3.42, 0.5)), 0.05)
	b.box("paint:#10151a", Vector3(3.3, 0.46, 0.05), _x(Vector3(1.95, 3.42, 0.575)), 0.015)
	for sx: float in [0.7, 3.1]:
		b.box("paint:frame", Vector3(0.12, 0.3, 0.12), _x(Vector3(sx, 3.1, 0.44)), 0.03)
	_add("board", KitMesh.instance(b))
	_add("words", _words("", 3.1, 0.36, Color(1.0, 0.72, 0.3), true), _x(Vector3(1.95, 3.41, 0.606)))
	# Its own door leaf over the painted one, and the warm dark behind it.
	var d: KitMesh.Builder = _kit(17)
	d.box("paint:main", Vector3(1.26, 1.6, 0.06), Transform3D.IDENTITY, 0.025)
	d.box("paint:#193748", Vector3(0.98, 0.68, 0.06), _x(Vector3(0, 0.4, 0.012)), 0.02)
	d.box("paint:accent", Vector3(1.26, 0.16, 0.06), _x(Vector3(0, -0.22, 0.008)), 0.02)
	_add("door", KitMesh.instance(d), _x(DOOR))
	var i: KitMesh.Builder = _kit(18)
	i.box("paint:#2a2018", Vector3(1.2, 1.54, 0.02), Transform3D.IDENTITY, 0.0)
	i.box("trim:warm", Vector3(0.9, 0.05, 0.02), _x(Vector3(0, 0.62, 0.008)), 0.0)
	i.box("paint:#7a4a30", Vector3(0.5, 0.5, 0.02), _x(Vector3(0.25, -0.5, 0.006)), 0.0)
	_add("inside", KitMesh.instance(i), _x(DOOR + Vector3(0, 0, -0.012)))
	_flock("duck", 1)


func _pose_bus_depot(s: float) -> void:
	var awake: bool = playing() or lm.powered
	var w: Label3D = _p["words"]
	var stops: Array = cfg["stops"]
	var n: int = -1
	for i: int in FLIP_S.size():
		if s >= FLIP_S[i]:
			n = i
	w.visible = awake and n >= 0
	if n >= 0:
		if int(_p.get("stop", -1)) != n:
			_p["stop"] = n
			_write(w, tr(str(stops[n])), 3.1, 0.36)
		# A split flap: it closes, and opens on the next one.
		var u: float = s - FLIP_S[n]
		var next: float = FLIP_S[n + 1] - s if n + 1 < FLIP_S.size() else 9.0
		w.scale.y = maxf(0.03, minf(smoothstep(0.0, 0.18, u), smoothstep(0.0, 0.14, next)))
	var open: float = _k(s, 6.8, 7.6) * (1.0 - _k(s, 10.7, 11.5))
	(_p["door"] as Node3D).visible = open > 0.0
	(_p["inside"] as Node3D).visible = open > 0.0
	(_p["door"] as Node3D).position = DOOR + Vector3(-1.3 * open, 0, 0.02)
	_duck_bus_depot(s if awake else 0.0, _clock)


## One duck gets off. It has been on since the last stop.
func _duck_bus_depot(s: float, clock: float) -> void:
	var mm: MultiMesh = (_p["flock"] as MultiMeshInstance3D).multimesh
	if s < 7.2:
		mm.set_instance_transform(0, HIDE)
		return
	var step := Vector3(1.75, 0.95, 0.72)
	var ground := Vector3(2.75, 0.0, 1.65)
	var turn_at := Vector3(0.12, 0.0, 2.1)
	var stay := Vector3(0.12, 0.0, 4.3)
	var hop: float = clampf((s - 8.1) / 0.5, 0.0, 1.0)
	var walk: float = clampf((s - 8.9) / 1.3, 0.0, 1.0)
	var walk2: float = clampf((s - 10.2) / 1.1, 0.0, 1.0)
	var at: Vector3 = _arc(step, ground, 0.2, hop).lerp(turn_at, walk).lerp(stay, walk2)
	var going: bool = walk > 0.0 and walk2 < 1.0
	var face := Vector3(0.7, 0, 1.0)
	if going:
		face = (turn_at - ground).normalized().slerp((stay - turn_at).normalized(), _k(s, 10.0, 10.4))
	var waddle: float = 0.0 if not going else sin(s * 15.0) * 0.12
	var turn: float = 0.0 if s < seconds() else 0.7 * smoothstep(-0.2, 0.2, sin(clock * 0.5)) - 0.35
	mm.set_instance_transform(0, Transform3D(Basis.looking_at(face) * Basis(Vector3.BACK, waddle) * Basis.from_scale(Vector3.ONE * 1.5), at))
	mm.set_instance_custom_data(0, _gait(s * 15.0, 0.5 if going else 0.0, 0.0, turn))


func _idle_bus_depot() -> void:
	_duck_bus_depot(seconds(), _clock)


# --- Tower Crane: back after lunch ---------------------------------------------------------------------------

const SIGN := Vector3(3.9, 0.0, 1.9)
const SIGN_R: float = 4.34     # the same spot in the crane's own turn
const SIGN_A: float = -0.4533


func _make_crane_court() -> void:
	# The jib's second trolley and its line turn with the crane.
	var j: KitMesh.Builder = _kit(19)
	j.box("paint:accent", Vector3(0.8, 0.4, 0.9), Transform3D.IDENTITY, 0.08, 2)
	_add("trolley", KitMesh.instance(j), _x(Vector3(SIGN_R, 1.75, 0)), lm.get_node_or_null("Spin") as Node3D)
	var l: KitMesh.Builder = _kit(20)
	l.rod("dark_steel", Vector3.ZERO, Vector3(0, -1, 0), 0.035, 6)
	_add("line", KitMesh.instance(l), _x(Vector3(SIGN_R, 1.6, 0)), lm.get_node_or_null("Spin") as Node3D)
	var h: KitMesh.Builder = _kit(21)
	h.box("paint:accent", Vector3(0.36, 0.34, 0.3), _x(Vector3(0, 0.42, 0)), 0.06, 2)
	h.tube("dark_steel", PackedVector3Array([Vector3(0, 0.28, 0), Vector3(0, 0.1, 0), Vector3(0.12, 0.0, 0), Vector3(0.18, 0.12, 0)]), 0.04, 8, 0.05)
	_add("hook", KitMesh.instance(h), Transform3D.IDENTITY, lm.get_node_or_null("Spin") as Node3D)
	# A folding board, one word on each side.
	var b: KitMesh.Builder = _kit(22, "restored")
	for sz: float in [-1.0, 1.0]:
		var face: Transform3D = _x(Vector3(0, 0.78, sz * 0.2), Vector3(sz * -13.0, 0, 0))
		b.box("paint:#d9a441", Vector3(1.7, 1.42, 0.06), face, 0.03)
		b.box("paint:#efe6cf", Vector3(1.54, 1.12, 0.03), face * _x(Vector3(0, 0.06, sz * 0.025)), 0.01)
		for sx: float in [-0.76, 0.76]:
			b.box("paint:#d9a441", Vector3(0.1, 0.2, 0.06), face * _x(Vector3(sx, -0.74, 0)), 0.02)
	b.rod("dark_steel", Vector3(-0.7, 1.47, 0), Vector3(0.7, 1.47, 0), 0.03, 8)
	b.tube("dark_steel", PackedVector3Array([Vector3(-0.3, 1.47, 0), Vector3(0, 1.86, 0), Vector3(0.3, 1.47, 0)]), 0.022, 6, 0.1)
	var board: Node3D = _add("sign", KitMesh.instance(b))
	for k: int in 2:
		var w: Label3D = _words(tr(str(cfg["front" if k == 0 else "back"])), 1.4, 0.44, Color(0.16, 0.17, 0.17))
		_write(w, w.text, 1.4, 0.44, 2)
		var sz: float = 1.0 if k == 0 else -1.0
		_add("words%d" % k, w, _x(Vector3(0, 0.78, sz * 0.2), Vector3(sz * -13.0, 0, 0)) * _x(Vector3(0, 0.06, sz * 0.045), Vector3(0, 0.0 if k == 0 else 180.0, 0)), board)


func _pose_crane_court(s: float) -> void:
	var awake: bool = playing() or lm.powered
	if playing():
		lm.spin_k = _k(s, 10.5, 13.0)
		if s < 10.5:
			lm.turn_to(SIGN_A * _k(s, 0.3, 3.6))
	var high: float = lm.data.spin_at.y + 1.0
	var y: float = lerpf(high - 3.0, 1.35, _k(s, 0.3, 3.9))
	y = lerpf(y, 0.0, _k(s, 8.2, 9.0))
	var turn: float = SIGN_A * _k(s, 0.3, 3.6)
	var spin: float = PI * _k(s, 6.2, 7.6)
	if not Settings.reduced_motion:
		spin += sin((s - 7.6) * 4.5) * 0.16 * exp(-(s - 7.6) * 1.6) * (1.0 - _k(s, 8.4, 9.0)) if s > 7.6 else sin(s * 2.1) * 0.08 * (1.0 - _k(s, 5.4, 6.2))
	var board: Node3D = _p["sign"]
	board.visible = awake
	board.transform = Transform3D(Basis(Vector3.UP, -0.42 + spin).scaled(Vector3.ONE * 1.2), Vector3(cos(turn) * SIGN_R, y, -sin(turn) * SIGN_R))
	# The hook lets go once the board stands, and goes home.
	var hook: Node3D = _p["hook"]
	var hy: float = (y + 2.23) if s < 9.6 else lerpf(2.23, high - 1.2, _k(s, 9.6, 13.0))
	var from: float = 1.6 + lm.data.spin_at.y
	hook.position = Vector3(SIGN_R, hy - lm.data.spin_at.y, 0)
	var line: Node3D = _p["line"]
	line.scale = Vector3(1, maxf(0.05, from - hy - 0.55), 1)
	for key: String in ["hook", "line", "trolley"]:
		(_p[key] as Node3D).visible = awake


# --- Hill Tank: it is full, and it shows ------------------------------------------------------------------------

const OVERFLOW := Vector3(0.45, 9.9, 3.05)


func _make_tank_hill() -> void:
	var b: KitMesh.Builder = _kit(23)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([OVERFLOW + Vector3(0, 0.9, -1.2), OVERFLOW + Vector3(0, 0.9, 0), OVERFLOW]), 0.13, "paint:pipe")
	_add("pipe", KitMesh.instance(b))
	_add("stream", _stream(0.13), _x(OVERFLOW))
	_add("duck", EggProps.model("rubber_duck_toy", Vector3.ZERO, 0.0, 1.9))
	# The rainbow: seven soft bands on half a circle, faint at both feet.
	var tones: Array[Color] = [Color(0.9, 0.25, 0.22, 0.0), Color(0.95, 0.35, 0.25), Color(0.98, 0.6, 0.25), Color(0.98, 0.88, 0.35), Color(0.4, 0.8, 0.42), Color(0.32, 0.62, 0.92), Color(0.5, 0.4, 0.85), Color(0.55, 0.35, 0.8, 0.0)]
	var rows: Array = []
	var cols: Array = []
	for i: int in 33:
		var a: float = PI * i / 32.0
		var row: Array = []
		var c: Array = []
		for k: int in tones.size():
			row.append(Vector3(cos(a), sin(a), 0) * (4.3 - k * 0.115))
			var tone: Color = tones[k]
			tone.a *= 0.55 * smoothstep(0.0, 0.5, sin(a))
			c.append(tone)
		rows.append(row)
		cols.append(c)
	_add("rainbow", _sheet(rows, cols, _sheen(false)), _x(Vector3(-0.5, -0.1, 3.0), Vector3(0, 32, 0)))


func _pose_tank_hill(s: float) -> void:
	var awake: bool = playing() or lm.powered
	var run: float = clampf((s - 1.1) / 0.9, 0.0, 1.0)
	var st: Node3D = _p["stream"]
	st.visible = awake and run > 0.0
	# A gush first, then a thread of water that stays.
	var thick: float = lerpf(0.4, 1.0, _k(s, 1.1, 2.2)) * lerpf(1.0, 0.42, _k(s, 5.5, 8.0))
	st.scale = Vector3(thick, maxf(0.02, (OVERFLOW.y - 0.58) * run * run), thick)
	# Something was blocking it.
	var duck: Node3D = _p["duck"]
	duck.visible = awake and s > 2.35
	var fall: float = clampf((s - 2.35) / 1.25, 0.0, 1.0)
	var afloat := Vector3(0.42, 0.56, 3.1)
	duck.position = OVERFLOW.lerp(afloat, fall * fall)
	duck.rotation = Vector3(0, 0.5, 0) + Vector3(fall * 9.0, 0, fall * 5.0) * (1.0 - _k(s, 3.45, 3.6))
	if s > 3.6:
		var u: float = s - 3.6
		var drift: float = _k(s, 3.8, 7.0)
		duck.position = afloat.lerp(Vector3(-0.42, 0.56, 2.85), drift)
		duck.rotation = Vector3(0, 0.5 + 0.7 * drift, 0)
		if not Settings.reduced_motion:
			duck.position.y += sin(u * 6.0) * 0.11 * exp(-u * 1.3)
	_arch(_k(s, 4.2, 6.6) if awake else 0.0)


func _arch(k: float) -> void:
	var r: GeometryInstance3D = _p["rainbow"]
	k *= lerpf(0.12, 1.0, _day())
	r.visible = k > 0.02
	(r.material_override as StandardMaterial3D).albedo_color.a = k


## The rainbow that stays is a faint one, and only by day.
func _light_tank_hill(day: float) -> void:
	_arch(0.42 * smoothstep(0.3, 0.8, day))


func _idle_tank_hill() -> void:
	var duck: Node3D = _p["duck"]
	duck.position = Vector3(-0.42 + 0.05 * sin(_clock * 0.4), 0.56 + 0.012 * sin(_clock * 1.7), 2.85)
	duck.rotation = Vector3(0.04 * sin(_clock * 1.3), 1.2 + 0.5 * sin(_clock * 0.23), 0.05 * sin(_clock * 1.7))


# --- Lighthouse: it says good evening, and is answered -------------------------------------------------------------

const SEAT := Vector3(-3.6, 2.22, 1.1)


func _make_lake_light() -> void:
	# Two beams on the optic, so they turn with its lenses.
	var rows: Array = []
	var cols: Array = []
	for i: int in 9:
		var f: float = i / 8.0
		var row: Array = []
		var c: Array = []
		for k: int in 17:
			var a: float = TAU * k / 16.0
			row.append(Vector3(cos(a) * lerpf(0.8, 4.2, f), sin(a) * lerpf(0.8, 4.2, f), f * 46.0))
			c.append(Color(1.0, 0.86, 0.58, 0.2 * pow(1.0 - f, 1.5)))
		rows.append(row)
		cols.append(c)
	var mat: StandardMaterial3D = _sheen(false, true)
	for k: int in 2:
		var beam: MeshInstance3D = _sheet(rows, cols, mat)
		_add("beam%d" % k, beam, Transform3D(Basis(Vector3.UP, PI * k - 0.5) * Basis(Vector3.RIGHT, 0.17), Vector3(0, 1.3, 0)), lm.get_node_or_null("Spin") as Node3D)
	_flock("gull", 1)


func _pose_lake_light(s: float) -> void:
	var awake: bool = playing() or lm.powered
	if playing():
		# One slow, whole turn over the yard and the lake, then its own pace again.
		var turn: float = TAU * _k(s, 0.8, 9.6)
		lm.spin_k = _k(s, 9.2, 11.0)
		if s < 9.4:
			lm.turn_to(turn)
		_beams(_k(s, 0.5, 1.6))
	elif not awake:
		_beams(0.0)
	_bird(0, Vector3(-16.0, 9.0, -9.0), SEAT, Vector3(0.6, 0, 1.0), clampf((s - 9.0) / 2.6, 0.0, 1.0) if awake else 0.0, s * 0.45, 0.6 * _peck(_clock, 0) if s >= seconds() else 0.0, 1.0)


func _beams(k: float) -> void:
	for i: int in 2:
		var b: GeometryInstance3D = _p["beam%d" % i]
		b.visible = k > 0.02
		(b.material_override as StandardMaterial3D).albedo_color.a = k


## By day the beams rest; at dusk they are back.
func _light_lake_light(day: float) -> void:
	_beams(0.8 * (1.0 - smoothstep(0.2, 0.7, day)))


func _idle_lake_light() -> void:
	_bird(0, SEAT, SEAT, Vector3(0.6, 0, 1.0).rotated(Vector3.UP, 0.5 * sin(_clock * 0.3)), 1.0, _clock, 0.6 * _peck(_clock, 0), 1.0)
