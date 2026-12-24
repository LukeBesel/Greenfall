extends Node
## Pooled juice: one-shot particle bursts, floating numbers, expanding rings.
## CPUParticles3D everywhere so it works on Forward+, Mobile and Compatibility.

const POOL_PER_KIND: int = 6
## [fx] Kinds that are drawn as a puff of dust (kind -> share of the dust burst's amount).
const CALMED: Dictionary = {"sparkle": 0.5, "big_sparkle": 0.9, "confetti": 0.9}
const TEXT_POOL: int = 24

var _pools: Dictionary = {}  # kind -> Array[CPUParticles3D]
var _pool_idx: Dictionary = {}
var _texts: Array[Label3D] = []
var _text_idx: int = 0
var _soft_tex: GradientTexture2D
var _star_tex: GradientTexture2D
var _dust_tex: GradientTexture2D  # [h4] thins out towards the rim, so a puff has no edge
var _root: Node3D


func _ready() -> void:
	_root = Node3D.new()
	_root.name = "VfxRoot"
	add_child(_root)
	_soft_tex = _radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.0)
	_star_tex = _radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.55)
	_dust_tex = _radial_texture(Color(1, 1, 1, 0.9), Color(1, 1, 1, 0), 0.0)
	_dust_tex.gradient.add_point(0.3, Color(1, 1, 1, 0.55))
	_dust_tex.gradient.add_point(0.6, Color(1, 1, 1, 0.16))
	for kind: String in ["dust", "sparkle", "steam", "confetti", "soil", "bits", "big_sparkle", "spark", "puff"]:  # [v7look] + spark; [v11jump] + puff
		_pools[kind] = []
		_pool_idx[kind] = 0
		for i: int in POOL_PER_KIND:
			var p: CPUParticles3D = _make(kind)
			_root.add_child(p)
			(_pools[kind] as Array).append(p)
	for i: int in TEXT_POOL:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = false
		l.pixel_size = 0.006
		l.font_size = 48
		l.outline_size = OUTLINE_PX
		l.outline_modulate = Color(0.05, 0.05, 0.06, 0.7)
		l.visible = false
		l.render_priority = 10
		l.outline_render_priority = 9
		_root.add_child(l)
		_texts.append(l)


func _radial_texture(inner: Color, outer: Color, hard: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	if hard > 0.0:
		g.add_point(hard, Color(1, 1, 1, 0.9))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _quad_material(tex: Texture2D, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	# BILLBOARD_ENABLED + keep_scale rather than BILLBOARD_PARTICLES: particles that are not emitted yet
	# (one-shot bursts, explosiveness < 1) carry a zero scale, which the particle billboard ignores, so
	# they drew as a dark disc at the emitter. None of these effects use per-particle rotation.
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	return m


func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	return g


func _make(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	p.mesh = q
	p.color_ramp = _fade_ramp()
	var curve := Curve.new()
	match kind:
		"dust":
			q.material = _quad_material(_dust_tex, false)
			q.size = Vector2(0.38, 0.38)  # the thin rim hardly shows: a puff reads as big as before
			p.amount = 10
			p.lifetime = 0.7
			p.direction = Vector3(0, 1, 0)
			p.spread = 70.0
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.6
			p.gravity = Vector3(0, 0.4, 0)
			p.damping_min = 2.0
			p.damping_max = 3.0
			p.scale_amount_min = 0.8
			p.scale_amount_max = 1.6
			curve.add_point(Vector2(0, 0.5))
			curve.add_point(Vector2(1, 1.6))
		"puff":  # [v11jump] Lumi's hop: a small soft ring of thruster haze that spreads low and is gone
			q.material = _quad_material(_dust_tex, false)
			q.size = Vector2(0.24, 0.24)
			p.amount = 9
			p.lifetime = 0.38
			p.direction = Vector3(0, 1, 0)
			p.spread = 86.0
			p.flatness = 0.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.2
			p.gravity = Vector3(0, 0.3, 0)
			p.damping_min = 5.0
			p.damping_max = 7.0
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.2
			curve.add_point(Vector2(0, 0.5))
			curve.add_point(Vector2(1, 1.5))
		"steam":
			q.material = _quad_material(_dust_tex, false)
			q.size = Vector2(0.45, 0.45)
			p.amount = 14
			p.lifetime = 1.0
			p.explosiveness = 0.6
			p.direction = Vector3(0, 1, 0)
			p.spread = 25.0
			p.initial_velocity_min = 1.5
			p.initial_velocity_max = 3.0
			p.gravity = Vector3(0, 0.6, 0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			curve.add_point(Vector2(0, 0.4))
			curve.add_point(Vector2(1, 2.0))
		"sparkle", "big_sparkle":
			q.material = _quad_material(_star_tex, true)
			q.size = Vector2(0.18, 0.18) if kind == "sparkle" else Vector2(0.32, 0.32)
			p.amount = 16 if kind == "sparkle" else 48
			p.lifetime = 0.9 if kind == "sparkle" else 1.4
			p.direction = Vector3(0, 1, 0)
			p.spread = 180.0
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 3.0 if kind == "sparkle" else 6.0
			p.gravity = Vector3(0, -1.5, 0)
			p.damping_min = 1.0
			p.damping_max = 2.0
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.0))
		"spark":  # [v7look] electric sparks (the crashed pod's torn panel): small soft points that
			# spit out and fall fast and die quickly; the star "sparkle" read as hard dots hanging round it.
			q.material = _quad_material(_soft_tex, true)
			q.size = Vector2(0.06, 0.06)
			p.amount = 10
			p.lifetime = 0.38
			p.explosiveness = 0.9
			p.direction = Vector3(0, 1, 0)
			p.spread = 75.0
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.6
			p.gravity = Vector3(0, -7.0, 0)
			p.damping_min = 0.5
			p.damping_max = 1.0
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.2))
		"confetti":
			q.material = _quad_material(_soft_tex, false)
			q.size = Vector2(0.12, 0.08)
			p.amount = 40
			p.lifetime = 1.6
			p.direction = Vector3(0, 1, 0)
			p.spread = 50.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 7.0
			p.gravity = Vector3(0, -6.0, 0)
			p.angular_velocity_min = -400.0
			p.angular_velocity_max = 400.0
			p.hue_variation_min = -1.0
			p.hue_variation_max = 1.0
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.8))
		"soil":
			q.material = _quad_material(_soft_tex, false)
			q.size = Vector2(0.14, 0.14)
			p.amount = 18
			p.lifetime = 0.8
			p.direction = Vector3(0, 1, 0)
			p.spread = 40.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.0
			p.gravity = Vector3(0, -9.0, 0)
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.6))
		"bits":
			var bm := BoxMesh.new()
			bm.size = Vector3(0.07, 0.07, 0.07)
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			bm.material = mat
			p.mesh = bm
			p.amount = 12
			p.lifetime = 0.7
			p.direction = Vector3(0, 1, 0)
			p.spread = 60.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.0
			p.gravity = Vector3(0, -12.0, 0)
			p.angular_velocity_min = -360.0
			p.angular_velocity_max = 360.0
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = curve
	p.set_meta("g", p.gravity)
	return p


## The share of a burst's bits that fly with Reduced motion (applied here, once for every caller).
const STILL_SHARE: float = 0.4
## [h4] A puff born on the ground was cut in half by it, a hard flat edge under every scoop: it starts
## about its own radius higher.
const LIFTED := {"dust": 0.2, "puff": 0.1}


## One-shot burst of a kind at a world position.
func burst(kind: String, pos: Vector3, color: Color = Color.WHITE, amount_scale: float = 1.0) -> void:
	if not _pools.has(kind):
		return
	# [fx] docs/ART_DIRECTION.md section 8: "No sparkles, stars, confetti". Some eighty callers
	# across the game ask for them; here each becomes one small low puff of warm dust, so a find, a
	# build or a level still has its moment and nothing glitters.
	if kind in CALMED:
		amount_scale = minf(amount_scale, 1.0) * float(CALMED[kind])
		kind = "dust"
		color = FxPalette.dust(0.4)
	var list: Array = _pools[kind]
	var idx: int = _pool_idx[kind]
	_pool_idx[kind] = (idx + 1) % list.size()
	var p: CPUParticles3D = list[idx]
	p.global_position = pos
	# [v11jump] On the globe "up" is away from the planet's centre: the burst rose and fell along
	# the world's Y, which is sideways or down anywhere far from the start.
	var u: Vector3 = OrbitUp.up(pos)
	var bz: Basis = Basis.IDENTITY
	if u.dot(Vector3.UP) < -0.9999:
		bz = Basis(Vector3.RIGHT, PI)
	elif u.dot(Vector3.UP) < 0.9999:
		bz = Basis(Quaternion(Vector3.UP, u))
	p.global_basis = bz
	if kind in LIFTED:
		p.global_position = pos + u * float(LIFTED[kind])
	p.gravity = bz * (p.get_meta("g", p.gravity) as Vector3)
	p.color = color
	if Settings.reduced_motion:
		amount_scale *= STILL_SHARE
	p.amount = maxi(1, int(_base_amount(kind) * amount_scale * Settings.particle_scale()))  # [deck] fewer on Low
	p.restart()
	p.emitting = true


func _base_amount(kind: String) -> int:
	match kind:
		"dust": return 10
		"steam": return 14
		"puff": return 9
		"sparkle": return 16
		"spark": return 10
		"big_sparkle": return 48
		"confetti": return 40
		"soil": return 18
		"bits": return 12
	return 10


## The dark edge round floating words, in the label's own 48 px letters. It was 8, a hair at 720p: yellow words
## over a littered street could not be read. A sentence, small and longer, gets a wider one.
const OUTLINE_PX: int = 14
const LINE_OUTLINE_PX: int = 24


## Floating text that drifts up and fades. size ~1 normal, 2 for big events.
func float_text(pos: Vector3, text: String, color: Color = Color.WHITE, size: float = 1.0, rise: float = 1.4) -> void:
	# [v9d] One floating line per spot: the same words already up are not drawn again, and another
	# line starting near a visible one stacks above it instead of on top of it.
	var lift: float = 0.0
	for o: Label3D in _texts:
		if not o.visible or o.modulate.a <= 0.05:
			continue
		if o.text == text and o.global_position.distance_to(pos) < 4.0:
			return
		if o.global_position.distance_to(pos + OrbitUp.up(pos) * lift) < 0.55 * Settings.text_factor() * maxf(size, o.scale.x):
			lift += 0.55 * Settings.text_factor() * maxf(size, o.scale.x)
	pos += OrbitUp.up(pos) * lift
	var l: Label3D = _texts[_text_idx]
	_text_idx = (_text_idx + 1) % _texts.size()
	var tw_old: Variant = l.get_meta("tween") if l.has_meta("tween") else null
	if tw_old is Tween and (tw_old as Tween).is_valid():
		(tw_old as Tween).kill()
	l.text = text
	l.modulate = color
	l.outline_modulate.a = 0.85
	pos = _clear_of_hud(pos, rise)
	l.global_position = pos
	l.scale = Vector3.ONE * size
	l.pixel_size = 0.006 * Settings.text_factor()
	var steady: bool = _hold_on_screen(l, pos, size)
	l.outline_size = LINE_OUTLINE_PX if steady else OUTLINE_PX
	l.outline_modulate.a = 1.0 if steady else 0.85
	l.modulate.a = 0.0
	l.visible = true
	var tw: Tween = create_tween()
	l.set_meta("tween", tw)
	tw.set_parallel(true)
	tw.tween_property(l, "modulate:a", color.a, 0.12)
	if steady:
		tw.tween_method(_place_line.bind(l), 0.0, 1.0, LINE_S)
	else:
		tw.tween_property(l, "global_position", pos + OrbitUp.up(pos) * rise, 1.6)  # [v1guide] rises along the local up on the globe.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var stay: float = LINE_S - 0.5 if steady else 1.1
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(stay)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(stay)
	tw.chain().tween_callback(func() -> void: l.visible = false)


## [h4] A whole sentence over Lumi ("Your chest is full. Bring it to the bin.") hung in the world: a
## few steps on it was a metre-high word running off the screen, or too small to read from afar. A
## sentence now keeps one reading size and its place on the screen while it shows; short rewards
## ("+8 cubes") and words that belong to a thing stay in the world.
const LINE_S: float = 2.4
const LINE_MIN_PX: float = 600.0   # wider than this in the label's own 48 px letters = a sentence
const LINE_WRAP_PX: float = 1300.0
const LINE_EM: float = 0.026       # letter size as a part of the screen's height (28 px at 1080p)
const LINE_RISE: float = 0.03


func _hold_on_screen(l: Label3D, pos: Vector3, size: float) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	var font: Font = l.font if l.font else ThemeDB.fallback_font
	var wide: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	var steady: bool = cam != null and size <= 0.6 and wide > LINE_MIN_PX and not cam.is_position_behind(pos)
	l.fixed_size = steady
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if steady and wide > LINE_WRAP_PX else TextServer.AUTOWRAP_OFF
	l.width = LINE_WRAP_PX
	if not steady:
		return false
	var view: Vector2 = get_viewport().get_visible_rect().size
	var em: float = LINE_EM * Settings.text_factor()  # [a11y] Text size
	l.scale = Vector3.ONE * em * 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / (l.font_size * l.pixel_size)
	var half: float = minf(wide, LINE_WRAP_PX) * 0.5 * em * view.y / l.font_size + 24.0
	var at: Vector2 = cam.unproject_position(pos)
	at.x = clampf(at.x, minf(half, view.x * 0.5), maxf(view.x - half, view.x * 0.5))
	# The gold marker often floats just there: the words go under it.
	for n: Node in get_tree().get_nodes_in_group("guide_badge"):
		var b := n as Control
		if b.is_visible_in_tree() and absf(b.position.x - at.x) < half + 20.0 and absf(b.position.y - at.y) < view.y * 0.06:
			at.y = b.position.y + view.y * 0.075
	at.y = _free_line(l, at, half, view, em)
	l.set_meta("line_at", at / view)
	l.set_meta("line_half", half)
	_place_line(0.0, l)
	return true


## The height for a sentence on the screen, clear of the ones already there. "Your chest is full" and
## "Nothing here fits" start 10 cm apart in the world: they were printed on each other.
func _free_line(l: Label3D, want: Vector2, half: float, view: Vector2, em: float) -> float:
	var y := want.y
	var tall := view.y
	for step: int in _texts.size():
		var hit := false
		for o: Label3D in _texts:
			if o == l or not o.visible or not o.fixed_size or not o.has_meta("line_half"):
				continue
			var at: Vector2 = o.get_meta("line_at")
			if absf(at.x * view.x - want.x) >= half + float(o.get_meta("line_half")):
				continue  # side by side
			var rows: float = 2.0 if o.autowrap_mode != TextServer.AUTOWRAP_OFF or l.autowrap_mode != TextServer.AUTOWRAP_OFF else 1.0
			# The older one has risen by up to LINE_RISE since: room for that as well.
			var room: float = tall * (em * 1.35 * rows + LINE_RISE)
			if absf(at.y * tall - y) < room - 0.5:
				y = at.y * tall + room
				hit = true
		if not hit:
			break
	return y


## Runs only while a sentence shows (its own tween calls it).
func _place_line(t: float, l: Label3D) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	var at: Vector2 = l.get_meta("line_at", Vector2(0.5, 0.4))
	at.y -= LINE_RISE * t
	l.global_position = cam.project_position(at * get_viewport().get_visible_rect().size, 5.0)


## [vqa] Floating text keeps out of the HUD bands: if it would start in the bottom 30% of the
## screen (hotbar, level bar, prompt, notifications) or end in the top 16% (currency, district,
## checklist), it is moved along the camera's up axis into the clear middle.
func _clear_of_hud(pos: Vector3, rise: float) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null or cam.is_position_behind(pos):
		return pos
	var h: float = get_viewport().get_visible_rect().size.y
	var y0: float = cam.unproject_position(pos).y
	var y1: float = cam.unproject_position(pos + Vector3(0, rise, 0)).y
	var shift_px: float = 0.0
	if y0 > h * 0.7:
		shift_px = y0 - h * 0.7
	elif y1 < h * 0.16:
		shift_px = y1 - h * 0.16
	if absf(shift_px) < 1.0:
		return pos
	var dist: float = cam.global_position.distance_to(pos)
	var m_per_px: float = 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5) / maxf(h, 1.0)
	return pos + cam.global_basis.y * shift_px * m_per_px


## Expanding flat ring on the ground (hex flips, cash-ins).
func ring(pos: Vector3, radius: float, color: Color, duration: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	# [fx] A thin line whatever its size (the band was a tenth of the radius: a metre wide round a
	# hex), and never fully opaque: a ring marks a spot, it does not flash over the scene.
	t.inner_radius = 1.0 - clampf(0.05 / maxf(radius, 0.3), 0.006, 0.1)
	t.outer_radius = 1.0
	t.rings = 48
	t.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	color.a = minf(color.a, 0.45)
	m.albedo_color = color
	t.material = m
	mi.mesh = t
	_root.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.05, 0)
	if JunkCube.planet_radius > 0.0:  # [orbB] round planet: lie flat on the local ground
		mi.quaternion = Quaternion(SphereGrid.frame(pos.normalized()))
		mi.global_position = pos + pos.normalized() * 0.05
	mi.scale = Vector3(0.2, 0.05, 0.2)
	var tw: Tween = create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.05, radius), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


## [first] Ground-reveal sweep: a ring of soft dust (and optional glints) riding an expanding front
## from `center` out to `max_r` at `speed` m/s, in step with the ground shader's reveal ripple.
func sweep(center: Vector3, max_r: float, speed: float, color: Color, glints: bool = false) -> void:
	var dur: float = maxf(0.2, max_r / maxf(speed, 0.1))
	for layer: int in (2 if glints else 1):
		var p := CPUParticles3D.new()
		p.local_coords = false
		p.one_shot = false
		p.explosiveness = 0.0
		var q := QuadMesh.new()
		p.mesh = q
		p.color_ramp = _fade_ramp()
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_height = 0.05
		p.emission_ring_radius = 0.6
		p.emission_ring_inner_radius = 0.2
		p.direction = Vector3(0, 1, 0)
		var curve := Curve.new()
		if layer == 0:
			q.size = Vector2(0.55, 0.55)
			q.material = _quad_material(_soft_tex, false)
			p.amount = maxi(8, int(36.0 * Settings.particle_scale()))  # [fx] a low line of dust (60)
			p.lifetime = 1.1
			p.spread = 50.0
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 0.9
			p.gravity = Vector3(0, 0.15, 0)
			p.damping_min = 1.0
			p.damping_max = 1.6
			p.color = color
			curve.add_point(Vector2(0, 0.6))
			curve.add_point(Vector2(1, 1.8))
		else:
			q.size = Vector2(0.12, 0.12)
			q.material = _quad_material(_star_tex, true)
			p.amount = maxi(6, int(40.0 * Settings.particle_scale()))
			p.lifetime = 1.6
			p.spread = 15.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 1.3
			p.gravity = Vector3(0, 0.2, 0)
			p.damping_min = 0.6
			p.damping_max = 1.0
			p.color = Color(1.0, 0.95, 0.75, 0.9)
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.2))
		p.scale_amount_curve = curve
		_root.add_child(p)
		# [fx] On the globe the ring lies on the local ground (it lay in the world's XZ plane).
		var u: Vector3 = OrbitUp.up(center)
		var bz: Basis = Basis.IDENTITY
		if u.dot(Vector3.UP) < -0.9999:
			bz = Basis(Vector3.RIGHT, PI)
		elif u.dot(Vector3.UP) < 0.9999:
			bz = Basis(Quaternion(Vector3.UP, u))
		p.global_basis = bz
		p.gravity = bz * p.gravity
		p.global_position = center + u * 0.08
		p.emitting = true
		var tw: Tween = create_tween()
		tw.tween_property(p, "emission_ring_radius", max_r, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "emission_ring_inner_radius", max_r - 0.5, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: p.emitting = false)
		tw.tween_interval(p.lifetime + 0.1)
		tw.tween_callback(p.queue_free)


## [first] A thin, tapered column of light that rises, holds and fades (arrivals: the first robot).
func pillar(pos: Vector3, color: Color, height: float = 6.0, duration: float = 1.6) -> void:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.12
	c.bottom_radius = 0.42
	c.height = 1.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 24
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color.lerp(Color.WHITE, 0.35), 0.0)
	c.material = m
	mi.mesh = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(1, 0.01, 1)
	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.scale = Vector3(1.0 - 0.3 * t, maxf(0.01, height * t), 1.0 - 0.3 * t)
		mi.global_position = pos + Vector3(0, height * t * 0.5, 0)
		m.albedo_color.a = 0.42 * t, 0.0, 1.0, duration * 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(duration * 0.25)
	tw.tween_property(m, "albedo_color:a", 0.0, duration * 0.45)
	tw.tween_callback(mi.queue_free)


# --- [v9b] Too heavy: a steady mark on the piece the scoop is aimed at but can't lift ------------

## A red-amber ring round the piece and "Needs Lift N" over it, kept while the scoop keeps finding
## it (call every pulse), gone HEAVY_HOLD_S after the last call. One at a time.
const HEAVY_HOLD_S: float = 3.0  # long enough to see, between pulses and a step aside
const HEAVY_COL: Color = FxPalette.DANGER  # signal red: too heavy (docs/ART_DIRECTION.md section 4)
var heavy_node: Node3D
var _heavy_label: Label3D
var _heavy_ring: MeshInstance3D
var _heavy_left: float = 0.0


func heavy_mark(pos: Vector3, radius: float, need: int) -> void:
	if heavy_node == null:
		heavy_node = Node3D.new()
		heavy_node.name = "HeavyMark"
		_root.add_child(heavy_node)
		_heavy_ring = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.86
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = true
		m.render_priority = 8
		m.albedo_color = Color(FxPalette.shown(HEAVY_COL), 0.9)
		t.material = m
		_heavy_ring.mesh = t
		heavy_node.add_child(_heavy_ring)
		_heavy_label = Label3D.new()
		_heavy_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_heavy_label.no_depth_test = true
		_heavy_label.pixel_size = 0.006
		_heavy_label.font_size = 44
		_heavy_label.outline_size = 10
		_heavy_label.outline_modulate = Color(0.05, 0.03, 0.02, 0.85)
		_heavy_label.modulate = FxPalette.shown(HEAVY_COL).lightened(0.25)
		_heavy_label.render_priority = 10
		_heavy_label.outline_render_priority = 9
		heavy_node.add_child(_heavy_label)
	var up: Vector3 = OrbitUp.up(pos)
	heavy_node.global_position = pos
	_heavy_ring.global_position = pos + up * 0.08
	if JunkCube.planet_radius > 0.0:
		_heavy_ring.quaternion = Quaternion(SphereGrid.frame(pos.normalized()))
	_heavy_ring.scale = Vector3(radius, 0.04, radius)
	_heavy_label.global_position = pos + up * (radius + 0.9)
	_heavy_label.pixel_size = 0.006 * Settings.text_factor()
	_heavy_label.text = TranslationServer.translate("Needs Lift %d") % need
	heavy_node.visible = true
	_heavy_left = HEAVY_HOLD_S


func _process(delta: float) -> void:
	if heavy_node == null or not heavy_node.visible:
		return
	_heavy_left -= delta
	var pulse: float = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
	(_heavy_ring.mesh as TorusMesh).material.set("albedo_color", Color(FxPalette.shown(HEAVY_COL), 0.9 * pulse))
	_heavy_label.modulate = FxPalette.shown(HEAVY_COL).lightened(0.25)  # follows the colour-blind mode
	if _heavy_left <= 0.0:
		heavy_node.visible = false
