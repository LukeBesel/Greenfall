extends RefCounted
## The Keeper: the robot that stays behind at a base on a planet the player has left. It keeps the
## crew running and sends the base's take home. A patient little lighthouse keeper: a slim, slightly
## tapered sage column on a three-wheel base with a cream stripe, a big round head with a dark visor
## and two warm lamp-gold eyes, and behind the head a mast with a dish that tracks the sky and a warm
## lamp under glass on top.
##   salvage  (Mk I)  faded sage, a patch plate over the service bay, cracked and taped lamp glass.
##   restored (Mk II) repainted, service panel back on, serial stencil.
##   modern   (Mk III) clean lacquer, a thin lamp-gold line on the cream stripe.
##   hover    (Mk IV) one soft warm pod instead of the wheels.
## Signature motion: the dish slews to a patch of sky, settles and holds as if sending (a faint
## pulse at its feed while working), the lamp breathes slowly, the head looks round the base now
## and then. Faces -Z, ground at y = 0, about 0.5 m wide and 1.6 m to the top of the lantern.

## Role colour: soft sage, two-tone with warm cream panels.
const SAGE := {"salvage": Color(0.47, 0.54, 0.43), "restored": Color(0.42, 0.58, 0.4),
	"modern": Color(0.41, 0.58, 0.4), "hover": Color(0.44, 0.61, 0.43)}
const CREAM := {"salvage": Color(0.78, 0.74, 0.63), "restored": Color(0.88, 0.85, 0.75),
	"modern": Color(0.92, 0.89, 0.82), "hover": Color(0.94, 0.92, 0.86)}
## Eyes and ear rings glow lamp gold, like the lantern.
const EYE := {"salvage": Color(1.0, 0.7, 0.3), "restored": Color(1.0, 0.76, 0.38),
	"modern": Color(1.0, 0.78, 0.4), "hover": Color(1.0, 0.78, 0.4)}
const LAMP := Color(1.0, 0.7, 0.36)
const LINE := Color(1.0, 0.8, 0.45)

## Column: a slightly tapered tower from the base to the shoulder dome.
const COL_Y0: float = 0.2
const COL_Y1: float = 0.86
const COL_R0: float = 0.2
const COL_R1: float = 0.155
## The big head (width) and its centre height; it turns on a neck node at the same height.
const HEAD_W: float = 0.5
const HEAD_Y: float = 1.18
## Mast behind the head, clear of it when it turns (x, z) and its heights.
const MAST_X: float = 0.06
const MAST_Z: float = 0.31
const DISH_AT := Vector3(0.3, 1.3, 0.31)
const LANTERN_Y: float = 1.45

const DISH_CYCLE: float = 9.0
## Personality: the idle look at the sky and the hello (seconds).
const QUIRK_S: float = 2.6
const HELLO_S: float = 1.2
const LOOK_CYCLE: float = 14.0


## Radius of the column at height y (it tapers like a lighthouse).
static func _col_r(y: float) -> float:
	return lerpf(COL_R0, COL_R1, clampf((y - COL_Y0) / (COL_Y1 - COL_Y0), 0.0, 1.0))


## Several static parts with one material as one mesh: [[mesh, pos, rot_deg], ...].
static func _merged(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in parts:
		var rot: Vector3 = p[2] if p.size() > 2 else Vector3.ZERO
		var xf := Transform3D(Basis.from_euler(rot * (PI / 180.0)), p[1])
		st.append_from(p[0], 0, xf)
	return st.commit()


static func build(v: RobotVisual) -> void:
	var lk: Dictionary = RobotVisual.WORKER_LOOKS[v.look]
	var salv: bool = v.look == "salvage"
	var lit: bool = v.look in ["modern", "hover"]
	var sage: Material = v._hero(SAGE[v.look], 11.0, lk, 0.0, 0.38, -0.02)
	var cream: Material = v._hero(CREAM[v.look], 3.0, lk, 0.0, 0.36)
	v.theme_paint(sage, cream)
	var trim: ShaderMaterial = v._hero(Color(0.16, 0.17, 0.19), 7.0, lk, 0.35, 0.42, 0.05)
	var dark: ShaderMaterial = v._hero(Color(0.1, 0.105, 0.115), 5.0, lk, 0.85, 0.3, 0.1)
	for dm: ShaderMaterial in [trim, dark]:
		dm.set_shader_parameter("chip_color", Color(0.2, 0.19, 0.185))
		dm.set_shader_parameter("rust_amount", float(lk["rust"]) * 0.4)
		dm.set_shader_parameter("paint_coverage", clampf(float(lk["cover"]) + 0.14, 0.0, 0.98))
		dm.set_shader_parameter("dust", float(lk["dust"]) * 0.6)
	# Mk I is chipped and dusty more than rusted; repainted and newer Keepers stay cleaner.
	if salv:
		for pm: ShaderMaterial in [cream as ShaderMaterial, sage as ShaderMaterial]:
			pm.set_shader_parameter("rust_amount", float(lk["rust"]) * 0.45)
	else:
		var sp: float = {"restored": 0.35, "modern": 0.2, "hover": 0.15}[v.look]
		for pm: ShaderMaterial in [cream as ShaderMaterial, sage as ShaderMaterial]:
			pm.set_shader_parameter("specks", sp)
	var glass_dark: StandardMaterial3D = Mats.glass(Color(0.015, 0.02, 0.028, 1.0), 0.07)
	glass_dark.clearcoat_enabled = true
	glass_dark.clearcoat = 0.8
	# Mk IV rides a little higher on its pod; everything hangs under one root so the lift is one number.
	var b: Node3D = v._node(v._body, Vector3(0, 0.05 if v.hover else 0.0, 0))
	var kp: Dictionary = {}

	# --- Base: three small wheels in forks under a round dark plinth (Mk IV: one soft pod).
	if v.hover:
		# One soft pod under a closed foot: a dark lozenge with a warm belt of light.
		v._mi(b, ProcMesh.cyl(0.2, 0.13, 0.07, 20), trim, Vector3(0, 0.185, 0))
		v._mi(b, ProcMesh.sphere(0.14, 20, 8), dark, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		var pod_mat: StandardMaterial3D = Mats.lamp(Color(1.0, 0.64, 0.28), 0.95)
		v._mi(b, ProcMesh.torus(0.113, 0.157, 20, 5), pod_mat, Vector3(0, 0.045, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		kp["pod"] = pod_mat
		# A soft warm skirt of light under the pod.
		var skirt := v._mi(b, ProcMesh.cyl(0.11, 0.24, 0.06, 20), v._additive(Color(1.0, 0.7, 0.35, 0.35)), Vector3(0, -0.02, 0))
		skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		v._mi(b, ProcMesh.cyl(0.195, 0.22, 0.12, 18), dark, Vector3(0, 0.155, 0))
		var tyre: Material = Mats.rubber()
		var hub: Material = Mats.metal("steel") if not lit else trim
		var wr: float = 0.068
		var forks: Array = []
		for i: int in 3:
			var a: float = TAU * float(i) / 3.0
			var p := Vector3(sin(a) * 0.23, wr, -cos(a) * 0.23)
			# Caster fork under the plinth's rim; the wheels trail straight in the drive direction.
			forks.append([v._rbox(Vector3(0.07, 0.07, 0.12), 0.02, 1), Vector3(p.x, 0.135, p.z)])
			var w := v._node(b, p)
			w.set_meta("r", wr)
			var wm: Node3D = v._node(w, Vector3.ZERO)
			v._mi(wm, ProcMesh.cyl(wr, wr, 0.045, 14), tyre, Vector3.ZERO, Vector3(0, 0, 90))
			v._mi(wm, ProcMesh.cyl(wr * 0.5, wr * 0.5, 0.05, 8), hub, Vector3.ZERO, Vector3(0, 0, 90))
			v._wheels.append(wm)
			wm.set_meta("r", wr)
		v._mi(b, _merged(forks), trim, Vector3.ZERO)

	# --- Column: sage tapered tower, one cream lighthouse stripe, a service panel low and a display high.
	var col_h: float = COL_Y1 - COL_Y0
	v._mi(b, ProcMesh.cyl(COL_R1, COL_R0, col_h, 20), sage, Vector3(0, (COL_Y0 + COL_Y1) * 0.5, 0))
	# Shoulder: a dark gallery ring like a lighthouse's, then a low cream dome under the neck.
	v._mi(b, ProcMesh.cyl(COL_R1 + 0.018, COL_R1 + 0.022, 0.036, 20), trim, Vector3(0, COL_Y1, 0))
	v._mi(b, ProcMesh.hemisphere(COL_R1 + 0.004, 18, 5), cream, Vector3(0, COL_Y1 + 0.018, 0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
	var band_y: float = 0.56
	var band_h: float = 0.1
	v._mi(b, ProcMesh.cyl(_col_r(band_y + band_h * 0.5) + 0.005, _col_r(band_y - band_h * 0.5) + 0.005, band_h, 20), cream, Vector3(0, band_y, 0))
	if lit:
		v._mi(b, ProcMesh.cyl(_col_r(band_y) + 0.007, _col_r(band_y) + 0.007, 0.008, 20), Mats.lamp(LINE, 1.3), Vector3(0, band_y + band_h * 0.5 - 0.004, 0))
	# Service panel: the bay the Keeper opens to fix the crew's parts.
	var py: float = 0.34
	var pz: float = -_col_r(py) + 0.008
	if salv:
		# Mk I: the cover is gone, a plate off another machine is bolted over the bay.
		var plate: Material = v._hero(Color(0.36, 0.44, 0.48), 23.0, lk, 0.0, 0.5, -0.1)
		v._mi(b, v._rbox(Vector3(0.19, 0.16, 0.05), 0.01, 1), plate, Vector3(0.012, py - 0.01, pz - 0.022), Vector3(0, 0, 5))
		var bolts: Array = []
		for c: Vector2 in [Vector2(-0.07, 0.058), Vector2(0.09, -0.06)]:
			bolts.append([ProcMesh.cyl(0.01, 0.01, 0.01, 6), Vector3(c.x + 0.012, py - 0.01 + c.y, pz - 0.048), Vector3(90, 0, 0)])
		v._mi(b, _merged(bolts), dark, Vector3.ZERO)
	else:
		# Framed cream cover with a latch.
		v._mi(b, _merged([[v._rbox(Vector3(0.18, 0.155, 0.05), 0.024, 1), Vector3(0, py, pz - 0.018)],
			[v._rbox(Vector3(0.045, 0.016, 0.014), 0.006, 1), Vector3(0, py + 0.038, pz - 0.05)]]), trim, Vector3.ZERO)
		v._mi(b, v._rbox(Vector3(0.152, 0.127, 0.05), 0.018, 2), cream, Vector3(0, py, pz - 0.024))
	# Display window: a dark pane with the take's send meter.
	var dy: float = 0.74
	var dz: float = -_col_r(dy)
	v._mi(b, v._rbox(Vector3(0.16, 0.1, 0.05), 0.025, 1), trim, Vector3(0, dy, dz + 0.012))
	v._mi(b, v._rbox(Vector3(0.13, 0.07, 0.01), 0.014, 1), glass_dark, Vector3(0, dy, dz - 0.012))
	var bar := v._node(b, Vector3(-0.05, dy - 0.01, dz - 0.018))
	v._mi(bar, ProcMesh.box(Vector3(0.1, 0.014, 0.004)), Mats.lamp(LINE, 1.4 if not salv else 0.9), Vector3(0.05, 0, 0))
	bar.scale.x = 0.4
	kp["bar"] = bar
	if look_has_stencil(v.look):
		v._stencil(b, "KPR-%d" % (1 if salv else 2), Vector3(_col_r(0.42) + 0.004, 0.42, 0.0), Vector3(0, 90, 0), 30, Color(0.93, 0.9, 0.8, 0.8))

	# --- Neck and head: the family face, big and round on a short dark neck. The neck node turns
	# it to look round the base; RobotVisual's own glance moves the head a little on top.
	v._mi(b, ProcMesh.cyl(0.06, 0.078, 0.12, 12), trim, Vector3(0, COL_Y1 + 0.07, 0))
	var neck := v._node(b, Vector3(0, HEAD_Y, 0))
	PlanetRobots.face(v, neck, Vector3.ZERO, HEAD_W, sage, trim, EYE[v.look], {"antenna": false, "squash": 0.8, "energy": 1.05})
	kp["neck"] = neck

	# --- Mast: clamped to the column's back, the dish on a short arm, the lantern on top.
	var cz: float = _col_r(0.66)
	v._mi(b, v._rbox(Vector3(0.07, 0.12, MAST_Z - cz + 0.05), 0.02, 1), trim, Vector3(MAST_X, 0.66, (cz + MAST_Z) * 0.5))
	v._rod(b, Vector3(MAST_X, 0.6, MAST_Z), Vector3(MAST_X, LANTERN_Y, MAST_Z), 0.019, dark)
	if salv:
		# Old splice on the mast: a wrap of tape.
		v._mi(b, ProcMesh.cyl(0.023, 0.023, 0.05, 8), Mats.rubber(Color(0.2, 0.2, 0.19)), Vector3(MAST_X, 1.05, MAST_Z))
	v._rod(b, Vector3(MAST_X, DISH_AT.y, MAST_Z), DISH_AT + Vector3(-0.02, 0, 0), 0.012, dark)
	var az := v._node(b, DISH_AT)
	v._mi(az, ProcMesh.cyl(0.022, 0.022, 0.05, 10), trim, Vector3.ZERO)
	var el := v._node(az, Vector3(0, 0.028, 0))
	v._mi(el, ProcMesh.cyl(0.115, 0.026, 0.045, 16), cream, Vector3(0, 0.024, 0))
	v._mi(el, ProcMesh.torus(0.11, 0.124, 16, 4), trim, Vector3(0, 0.047, 0))
	v._rod(el, Vector3(0, 0.03, 0), Vector3(0, 0.11, 0), 0.006, dark, 6)
	var feed: StandardMaterial3D = Mats.lamp(Color(1.0, 0.85, 0.6), 0.3)
	v._mi(el, ProcMesh.sphere(0.013, 8, 4), feed, Vector3(0, 0.114, 0))
	kp["az"] = az
	kp["el"] = el
	kp["feed"] = feed
	# Lantern: a warm lamp behind glass under a little cap, like a lighthouse's.
	var ly: float = LANTERN_Y
	var lp := Vector3(MAST_X, ly, MAST_Z)
	v._mi(b, ProcMesh.cyl(0.064, 0.07, 0.028, 14), trim, lp + Vector3(0, 0.014, 0))
	var lamp_e: float = 0.85 if salv else 1.2
	var lamp: StandardMaterial3D = Mats.lamp(LAMP, lamp_e)
	v._mi(b, ProcMesh.sphere(0.038, 10, 5), lamp, lp + Vector3(0, 0.08, 0))
	var bars: Array = []
	for i: int in 3:
		var ba: float = TAU * float(i) / 3.0 + 0.5
		bars.append([ProcMesh.box(Vector3(0.009, 0.108, 0.009)), lp + Vector3(sin(ba) * 0.059, 0.082, -cos(ba) * 0.059), Vector3(0, -rad_to_deg(ba), 0)])
	v._mi(b, _merged(bars), dark, Vector3.ZERO)
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color(1.0, 0.93, 0.82, 0.42 if salv else 0.28)
	gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gl.roughness = 0.35 if salv else 0.08
	gl.clearcoat_enabled = true
	gl.clearcoat = 0.8
	var glass := v._mi(b, ProcMesh.cyl(0.058, 0.058, 0.104, 14), gl, lp + Vector3(0, 0.082, 0))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v._mi(b, ProcMesh.cyl(0.02, 0.076, 0.05, 14), sage if not salv else trim, lp + Vector3(0, 0.158, 0))
	if salv:
		# Cracked pane, taped.
		v._mi(b, ProcMesh.box(Vector3(0.003, 0.09, 0.003)), Mats.rubber(Color(0.05, 0.05, 0.05)), lp + Vector3(0.012, 0.078, -0.059), Vector3(0, 0, 28))
		v._mi(b, ProcMesh.box(Vector3(0.045, 0.022, 0.004)), v._hero(Color(0.82, 0.78, 0.66), 31.0, lk, 0.0, 0.8), lp + Vector3(-0.02, 0.096, -0.056), Vector3(0, -25, -12))
	var light := OmniLight3D.new()
	light.light_color = LAMP
	light.light_energy = 0.4
	light.omni_range = 0.9
	light.shadow_enabled = false
	light.position = lp + Vector3(0, 0.08, 0)
	b.add_child(light)
	kp["lamp"] = lamp
	kp["lamp_e"] = lamp_e
	kp["light"] = light
	v._body.set_meta("kp", kp)
	_bake_vertex_wear(b)

	v.hopper_point = Vector3(0, 0.25, 0.2)
	v.back_point = Vector3(0, 0.6, 0.22)
	v.fork_point = Vector3(0, 0.14, -0.32)
	v.emitter_point = Vector3(0, py, pz - 0.06) + b.position
	v.nozzle_point = Vector3(0, dy, dz - 0.03) + b.position
	v.hopper_point += b.position


## The hero paint reads wear masks from vertex colours (r AO, g edge, b cavity, a joint); the
## procedural meshes carry plain white, which reads as all edge and all cavity (rusted through).
## Give every painted mesh a calm mask: lit, a little edge, no cavity.
static func _bake_vertex_wear(root: Node3D) -> void:
	var done: Dictionary = {}
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var sm := mi.material_override as ShaderMaterial
		if sm == null or sm.shader != RobotVisual.HERO_PAINT or mi.mesh == null:
			continue
		var key: int = mi.mesh.get_instance_id()
		if not done.has(key):
			var arr: Array = mi.mesh.surface_get_arrays(0)
			var cols := PackedColorArray()
			cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
			cols.fill(Color(1.0, 0.14, 0.04, 1.0))
			arr[Mesh.ARRAY_COLOR] = cols
			var out := ArrayMesh.new()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			done[key] = out
		mi.mesh = done[key]


static func look_has_stencil(look: String) -> bool:
	return look in ["salvage", "restored"]


## Stable pseudo-random 0..1 for an integer step.
static func _h(n: float, s: float) -> float:
	var x: float = sin(n * 12.9898 + s * 78.233) * 43758.5453
	return x - floorf(x)


## The patch of sky the dish points at in step n: (yaw, tilt from upright).
static func _sky(n: float, s: float) -> Vector2:
	return Vector2(lerpf(-1.3, 1.3, _h(n, s)), -lerpf(0.5, 1.05, _h(n + 17.0, s)))


static func animate(v: RobotVisual, speed: float, working: bool, delta: float) -> void:
	var b: Node3D = v._body
	if b == null or not b.has_meta("kp"):
		return
	var kp: Dictionary = b.get_meta("kp")
	var t: float = v._t + v._seed * 7.0
	var k: float = clampf(delta * 3.0, 0.0, 1.0)
	# Dish: slew to the next patch of sky with a soft settle, then hold as if sending.
	var n: float = floorf(t / DISH_CYCLE)
	var ph: float = t - n * DISH_CYCLE
	var from: Vector2 = _sky(n - 1.0, v._seed)
	var to: Vector2 = _sky(n, v._seed)
	var s: float = smoothstep(0.0, 2.8, ph)
	var settle: float = sin(clampf((ph - 2.4) / 0.9, 0.0, 1.0) * PI) * 0.04
	# Personality. Quirk: a slow look up at the sky, the dish swinging up with the head, a moment
	# held, then down again with a small satisfied nod. Hello: the lamp brightens for a moment.
	# The Keeper sends often: the wait for its quirk only pauses while it sends.
	var qq: Vector2 = _quirk(v, speed, working, delta, QUIRK_S, true)
	var u: float = qq.x
	var hl: float = _hello(v, speed, working, delta, HELLO_S)
	var up: float = _env(u, 0.0, 0.42, 0.62, 0.92) * qq.y
	var dish_up: float = _env(u, 0.08, 0.46, 0.6, 0.94) * qq.y
	if u >= 0.7 and float(v.get_meta("qk_nod", -1.0)) != float(v.get_meta("qk_n", 0.0)):
		v.set_meta("qk_nod", float(v.get_meta("qk_n", 0.0)))
		v.nod(0.5)
	var az: Node3D = kp["az"]
	var el: Node3D = kp["el"]
	az.rotation.y = lerp_angle(lerp_angle(from.x, to.x, s), 0.0, dish_up)
	el.rotation.x = lerpf(lerpf(from.y, to.y, s) - settle, -0.32, dish_up)
	# Sending: while working, a faint pulse or two at the feed once the dish is still.
	var send: float = 0.0
	if working:
		send = exp(-pow(ph - 4.2, 2.0) / 0.12) + 0.7 * exp(-pow(ph - 5.6, 2.0) / 0.12)
	var feed: StandardMaterial3D = kp["feed"]
	feed.emission_energy_multiplier = lerpf(feed.emission_energy_multiplier, 0.3 + send * 1.6, clampf(delta * 10.0, 0.0, 1.0))
	# Send meter in the display: fills while the dish holds, empties as it moves on.
	var bar: Node3D = kp["bar"]
	var fill: float = 0.4 + 0.08 * sin(t * 0.3)
	if working:
		fill = clampf((ph - 3.0) / 4.5, 0.03, 1.0) if ph > 2.6 else 0.03
	bar.scale.x = lerpf(bar.scale.x, fill, clampf(delta * 4.0, 0.0, 1.0))
	# Lamp: a slow warm breath. Mk I's cracked lamp dips now and then.
	var breath: float = 0.72 + 0.28 * (0.5 + 0.5 * sin(v._t * 0.75 + v._seed))
	if v.look == "salvage":
		var c: float = fmod(t, 12.0)
		if c < 0.7:
			breath *= 0.75 + 0.25 * absf(sin(c * 19.0))
	breath *= 1.0 + 0.8 * _env(hl, 0.0, 0.2, 0.45, 1.0)
	var lamp: StandardMaterial3D = kp["lamp"]
	lamp.emission_energy_multiplier = float(kp["lamp_e"]) * breath
	(kp["light"] as OmniLight3D).light_energy = 0.4 * breath
	if kp.has("pod"):
		(kp["pod"] as StandardMaterial3D).emission_energy_multiplier = 0.95 * (0.8 + 0.2 * breath)
	# Head: now and then a slow look round the base, held, then back; faces ahead when moving.
	var m: float = floorf((t + 3.0) / LOOK_CYCLE)
	var q: float = t + 3.0 - m * LOOK_CYCLE
	var side: float = 1.0 if _h(m, v._seed + 3.0) > 0.5 else -1.0
	var amt: float = side * lerpf(0.6, 1.05, _h(m + 5.0, v._seed))
	amt *= clampf(1.0 - speed, 0.0, 1.0) * (0.4 if working else 1.0) * (1.0 - up)
	var turn: float = smoothstep(8.0, 10.2, q) * (1.0 - smoothstep(12.0, 13.8, q)) * amt
	var look_s: float = lerpf(float(kp.get("look", 0.0)), turn, k)
	kp["look"] = look_s
	# Soften RobotVisual's constant glance on the head: the neck takes back 70% of it.
	var neck: Node3D = kp["neck"]
	neck.rotation.y = look_s - (0.7 * v._head.rotation.y if v._head else 0.0)
	# A small patient tilt of the head into the look; the quirk lifts it to the sky.
	neck.rotation.z = -0.12 * look_s
	neck.rotation.x = 0.44 * up
	# A tall body leans a touch into the drive.
	if not v.hover:
		b.rotation.x = lerpf(b.rotation.x, -clampf(speed * 0.025, 0.0, 0.04), clampf(delta * 2.0, 0.0, 1.0))


# --- Personality: one rare idle quirk and a hello ---------------------------------------------
## State lives in metas on the visual (body scripts are static). The quirk plays when the robot has
## stood parked and awake (not working, not settled into rest, nobody to look at) for 10-20 s, a
## rhythm of its own from v._seed so a crew is never in step. The hello plays once per approach:
## Lumi (v.attend) stops close by a parked, awake robot; it starts with v.nod(0.6).

## Quirk progress (x: 0..1 while it plays, -1 otherwise) and its weight (y: fades it out if the
## robot gets busy halfway). `pause_on_work`: work only pauses the wait (the Keeper sends often).
static func _quirk(v: RobotVisual, speed: float, working: bool, delta: float, length: float, pause_on_work: bool = false) -> Vector2:
	var calm: bool = absf(speed) < 0.1 and not working and v._rest < 0.5 and v.attend == Vector3.ZERO
	var still: float = float(v.get_meta("qk_still", 0.0))
	if calm:
		still += delta
	elif not (pause_on_work and working and absf(speed) < 0.1):
		still = 0.0
	var n: float = float(v.get_meta("qk_n", 0.0))
	var next: float = float(v.get_meta("qk_next", 10.0 + 10.0 * _h(n, v._seed)))
	var qt: float = float(v.get_meta("qk_t", -1.0))
	var w: float = float(v.get_meta("qk_w", 0.0))
	if qt >= 0.0:
		qt += delta
		w = move_toward(w, 1.0 if calm else 0.0, delta * 3.0)
		if qt >= length or w <= 0.0:
			qt = -1.0
	elif calm and still >= next:
		qt = 0.0
		still = 0.0
		n += 1.0
		next = 10.0 + 10.0 * _h(n, v._seed)
		w = 1.0
	v.set_meta("qk_still", still)
	v.set_meta("qk_n", n)
	v.set_meta("qk_next", next)
	v.set_meta("qk_t", qt)
	v.set_meta("qk_w", w)
	return Vector2(qt / length if qt >= 0.0 else -1.0, w)


## Hello progress (0..1 while it plays, -1 otherwise). Lumi close: v.attend within 5 m and nearly
## still for half a second, by a parked, awake robot. Once, then not again until she has been out
## of sight for 6 s.
static func _hello(v: RobotVisual, speed: float, working: bool, delta: float, length: float) -> float:
	var a: Vector3 = v.attend
	var near: bool = false
	if a != Vector3.ZERO and v.is_inside_tree() and delta > 0.0:
		var prev: Vector3 = v.get_meta("hl_prev", Vector3.ZERO)
		near = v.global_position.distance_to(a) < 5.0 and prev.distance_to(a) < delta * 1.0
	v.set_meta("hl_prev", a)
	var hold: float = (float(v.get_meta("hl_hold", 0.0)) + delta) if near else 0.0
	var away: float = 0.0 if near else float(v.get_meta("hl_away", 0.0)) + delta
	var armed: bool = bool(v.get_meta("hl_armed", true)) or away > 6.0
	var ht: float = float(v.get_meta("hl_t", -1.0))
	if ht >= 0.0:
		ht = ht + delta if ht + delta < length else -1.0
	elif armed and hold > 0.5 and absf(speed) < 0.1 and not working and v._rest < 0.5:
		ht = 0.0
		armed = false
		v.nod(0.6)
	v.set_meta("hl_hold", hold)
	v.set_meta("hl_away", away)
	v.set_meta("hl_armed", armed)
	v.set_meta("hl_t", ht)
	return ht / length if ht >= 0.0 else -1.0


## 0 -> 1 over u in [a, b], back to 0 over [c, d] (0 when u < 0: not playing).
static func _env(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))

