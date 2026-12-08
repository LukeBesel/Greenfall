extends RefCounted
## The Keeper: the robot that stays behind at a base on a planet the player has left. It keeps the
## crew running and sends the base's take home. Built like a small lighthouse keeper: a tall, slim,
## slightly tapered column on a three-wheel base, a visor head with two eyes, and behind it a mast
## with a dish that tracks the sky and a warm lamp under glass on top.
##   salvage  (Mk I)  faded, a patch plate over the service bay, cracked and taped lamp glass.
##   restored (Mk II) repainted, service panel back on, serial stencil.
##   modern   (Mk III) clean lacquer, a thin light line in the sage band.
##   hover    (Mk IV) one soft warm pod instead of the wheels.
## Signature motion: the dish slews to a patch of sky, settles and holds as if sending (a faint
## pulse at its feed while working), the lamp breathes slowly, the head looks round the base now
## and then. Faces -Z, ground at y = 0, about 0.5 m wide and 1.6 m to the top of the lantern.

const SHELL := {"salvage": Color(0.74, 0.715, 0.65), "restored": Color(0.86, 0.845, 0.79),
	"modern": Color(0.92, 0.91, 0.88), "hover": Color(0.95, 0.945, 0.925)}
const SAGE := {"salvage": Color(0.5, 0.57, 0.48), "restored": Color(0.42, 0.58, 0.4),
	"modern": Color(0.42, 0.58, 0.4), "hover": Color(0.45, 0.61, 0.43)}
const EYE := {"salvage": Color(1.0, 0.55, 0.12), "restored": Color(1.0, 0.72, 0.25),
	"modern": Color(0.62, 1.0, 0.58), "hover": Color(1.0, 0.8, 0.5)}
const LAMP := Color(1.0, 0.7, 0.36)
const LINE := Color(0.62, 1.0, 0.58)

## Column: a slightly tapered tower from the base to the shoulder dome.
const COL_Y0: float = 0.2
const COL_Y1: float = 1.0
const COL_R0: float = 0.195
const COL_R1: float = 0.148
## Mast behind the head (x, z) and its heights.
const MAST_Z: float = 0.225
const DISH_AT := Vector3(0.19, 1.43, 0.225)
const LANTERN_Y: float = 1.47
const NECK_Y: float = 1.19

const DISH_CYCLE: float = 9.0
const LOOK_CYCLE: float = 14.0


## Radius of the column at height y (it tapers like a lighthouse).
static func _col_r(y: float) -> float:
	return lerpf(COL_R0, COL_R1, clampf((y - COL_Y0) / (COL_Y1 - COL_Y0), 0.0, 1.0))


static func build(v: RobotVisual) -> void:
	var lk: Dictionary = RobotVisual.WORKER_LOOKS[v.look]
	var salv: bool = v.look == "salvage"
	var lit: bool = v.look in ["modern", "hover"]
	var shell: Material = v._hero(SHELL[v.look], 3.0, lk, 0.0, 0.36)
	var sage: Material = v._hero(SAGE[v.look], 11.0, lk, 0.0, 0.38, -0.02)
	var trim: ShaderMaterial = v._hero(Color(0.16, 0.17, 0.19), 7.0, lk, 0.35, 0.42, 0.05)
	var dark: ShaderMaterial = v._hero(Color(0.1, 0.105, 0.115), 5.0, lk, 0.85, 0.3, 0.1)
	for dm: ShaderMaterial in [trim, dark]:
		dm.set_shader_parameter("chip_color", Color(0.2, 0.19, 0.185))
		dm.set_shader_parameter("rust_amount", float(lk["rust"]) * 0.4)
		dm.set_shader_parameter("paint_coverage", clampf(float(lk["cover"]) + 0.14, 0.0, 0.98))
		dm.set_shader_parameter("dust", float(lk["dust"]) * 0.6)
	# Repainted and newer Keepers keep their shells cleaner than the field crew's.
	if not salv:
		var sp: float = {"restored": 0.35, "modern": 0.2, "hover": 0.15}[v.look]
		for pm: ShaderMaterial in [shell as ShaderMaterial, sage as ShaderMaterial]:
			pm.set_shader_parameter("specks", sp)
	var glass_dark: StandardMaterial3D = Mats.glass(Color(0.015, 0.02, 0.028, 1.0), 0.07)
	glass_dark.clearcoat_enabled = true
	glass_dark.clearcoat = 0.8
	# Mk IV rides a little higher on its pod; everything hangs under one root so the lift is one number.
	var b: Node3D = v._node(v._body, Vector3(0, 0.05 if v.hover else 0.0, 0))
	var kp: Dictionary = {}

	# --- Base: three small wheels in forks under a round dark plinth (Mk IV: one soft pod).
	if v.hover:
		# One soft pod under a closed foot: a pale lozenge with a warm belt of light.
		v._mi(b, ProcMesh.cyl(0.196, 0.13, 0.07, 20), trim, Vector3(0, 0.185, 0))
		v._mi(b, ProcMesh.sphere(0.14, 20, 8), shell, Vector3(0, 0.07, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		var pod_mat: StandardMaterial3D = Mats.lamp(LAMP, 1.6)
		v._mi(b, ProcMesh.torus(0.115, 0.152, 20, 4), pod_mat, Vector3(0, 0.055, 0), Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		kp["pod"] = pod_mat
	else:
		v._mi(b, ProcMesh.cyl(0.19, 0.215, 0.12, 18), dark, Vector3(0, 0.155, 0))
		var tyre: Material = Mats.rubber()
		var hub: Material = Mats.metal("steel") if not lit else trim
		var wr: float = 0.068
		for i: int in 3:
			var a: float = TAU * float(i) / 3.0
			var p := Vector3(sin(a) * 0.23, wr, -cos(a) * 0.23)
			# Caster fork under the plinth's rim; the wheels trail straight in the drive direction.
			v._mi(b, v._rbox(Vector3(0.07, 0.07, 0.12), 0.02, 1), trim, Vector3(p.x, 0.135, p.z))
			var w := v._node(b, p)
			w.set_meta("r", wr)
			var wm: Node3D = v._node(w, Vector3.ZERO)
			v._mi(wm, ProcMesh.cyl(wr, wr, 0.045, 14), tyre, Vector3.ZERO, Vector3(0, 0, 90))
			v._mi(wm, ProcMesh.cyl(wr * 0.5, wr * 0.5, 0.05, 8), hub, Vector3.ZERO, Vector3(0, 0, 90))
			v._wheels.append(wm)
			wm.set_meta("r", wr)

	# --- Column: pale tapered tower, one sage band, a service panel low and a display window high.
	var col_h: float = COL_Y1 - COL_Y0
	v._mi(b, ProcMesh.cyl(COL_R1, COL_R0, col_h, 20), shell, Vector3(0, (COL_Y0 + COL_Y1) * 0.5, 0))
	# Shoulder: a dark gallery ring like a lighthouse's, then a low dome.
	v._mi(b, ProcMesh.cyl(COL_R1 + 0.018, COL_R1 + 0.022, 0.036, 20), trim, Vector3(0, COL_Y1, 0))
	v._mi(b, ProcMesh.hemisphere(COL_R1 + 0.004, 18, 5), shell, Vector3(0, COL_Y1 + 0.018, 0), Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
	var band_y: float = 0.6
	v._mi(b, ProcMesh.cyl(_col_r(band_y + 0.035) + 0.005, _col_r(band_y - 0.035) + 0.005, 0.07, 20), sage, Vector3(0, band_y, 0))
	if lit:
		v._mi(b, ProcMesh.cyl(_col_r(band_y) + 0.007, _col_r(band_y) + 0.007, 0.008, 20), Mats.lamp(LINE, 1.3), Vector3(0, band_y, 0))
	# Service panel: the bay the Keeper opens to fix the crew's parts.
	var py: float = 0.37
	var pz: float = -_col_r(py) + 0.008
	if salv:
		# Mk I: the cover is gone, a plate off another machine is bolted over the bay.
		var plate: Material = v._hero(Color(0.36, 0.44, 0.48), 23.0, lk, 0.0, 0.5, -0.1)
		v._mi(b, v._rbox(Vector3(0.19, 0.16, 0.05), 0.01, 1), plate, Vector3(0.012, py - 0.01, pz - 0.022), Vector3(0, 0, 5))
		for c: Vector2 in [Vector2(-0.07, 0.058), Vector2(0.09, -0.06)]:
			v._mi(b, ProcMesh.cyl(0.01, 0.01, 0.01, 6), dark, Vector3(c.x + 0.012, py - 0.01 + c.y, pz - 0.048), Vector3(90, 0, 0))
	else:
		# Framed cover with a latch: the bay the Keeper opens to fix the crew's parts.
		v._mi(b, v._rbox(Vector3(0.18, 0.155, 0.05), 0.024, 1), trim, Vector3(0, py, pz - 0.018))
		v._mi(b, v._rbox(Vector3(0.152, 0.127, 0.05), 0.018, 2), shell, Vector3(0, py, pz - 0.024))
		v._mi(b, v._rbox(Vector3(0.045, 0.016, 0.014), 0.006, 1), trim, Vector3(0, py + 0.038, pz - 0.05))
	# Display window: a dark pane with the take's send meter.
	var dy: float = 0.82
	var dz: float = -_col_r(dy)
	v._mi(b, v._rbox(Vector3(0.16, 0.11, 0.05), 0.025, 1), trim, Vector3(0, dy, dz + 0.012))
	v._mi(b, v._rbox(Vector3(0.13, 0.08, 0.01), 0.014, 1), glass_dark, Vector3(0, dy, dz - 0.012))
	var readout: Color = (SAGE["modern"] as Color).lightened(0.4)
	var bar := v._node(b, Vector3(-0.05, dy - 0.012, dz - 0.018))
	v._mi(bar, ProcMesh.box(Vector3(0.1, 0.014, 0.004)), Mats.lamp(readout, 1.5 if not salv else 0.9), Vector3(0.05, 0, 0))
	bar.scale.x = 0.4
	kp["bar"] = bar
	if look_has_stencil(v.look):
		v._stencil(b, "KPR-%d" % (1 if salv else 2), Vector3(_col_r(0.68) + 0.004, 0.68, 0.0), Vector3(0, 90, 0), 30, Color(0.25, 0.27, 0.25, 0.85))

	# --- Neck and head: a rounded head with a dark visor and two eyes. The neck turns it to look
	# round the base; RobotVisual's own glance moves _head a little on top.
	v._mi(b, ProcMesh.cyl(0.055, 0.07, 0.12, 12), trim, Vector3(0, NECK_Y - 0.06, 0))
	var neck := v._node(b, Vector3(0, NECK_Y, 0))
	v._head = v._node(neck, Vector3.ZERO)
	var inner := v._node(v._head, Vector3.ZERO)
	var hc := Vector3(0, 0.105, -0.02)
	v._mi(inner, v._rbox(Vector3(0.29, 0.2, 0.22), 0.08, 3), shell, hc)
	v._mi(inner, v._rbox(Vector3(0.235, 0.09, 0.04), 0.035, 2), glass_dark, hc + Vector3(0, -0.008, -0.098))
	for x: float in [-0.148, 0.148]:
		v._mi(inner, ProcMesh.cyl(0.048, 0.048, 0.02, 14), trim, hc + Vector3(x, -0.012, 0.005), Vector3(0, 0, 90))
	v._eye = v._node(inner, hc + Vector3(0, -0.008, -0.12))
	v._eye_mat = v._glow(EYE[v.look], 2.2 if salv else 3.0)
	for x: float in [-0.052, 0.052]:
		v._mi(v._eye, ProcMesh.cyl(0.023, 0.023, 0.006, 14), v._eye_mat, Vector3(x, 0, 0), Vector3(90, 0, 0))
	kp["neck"] = neck
	kp["inner"] = inner

	# --- Mast: clamped to the column's back, the dish on a short arm, the lantern on top.
	v._mi(b, v._rbox(Vector3(0.07, 0.16, 0.09), 0.02, 1), trim, Vector3(0, 0.9, _col_r(0.9) + 0.03))
	v._rod(b, Vector3(0, 0.84, MAST_Z), Vector3(0, LANTERN_Y, MAST_Z), 0.017, dark)
	if salv:
		# Old splice on the mast: a wrap of tape.
		v._mi(b, ProcMesh.cyl(0.021, 0.021, 0.05, 8), Mats.rubber(Color(0.2, 0.2, 0.19)), Vector3(0, 1.12, MAST_Z))
	v._rod(b, Vector3(0, DISH_AT.y, MAST_Z), DISH_AT + Vector3(-0.02, 0, 0), 0.011, dark)
	var az := v._node(b, DISH_AT)
	v._mi(az, ProcMesh.cyl(0.02, 0.02, 0.045, 10), trim, Vector3.ZERO)
	var el := v._node(az, Vector3(0, 0.025, 0))
	v._mi(el, ProcMesh.cyl(0.1, 0.024, 0.04, 16), shell, Vector3(0, 0.022, 0))
	v._mi(el, ProcMesh.torus(0.096, 0.109, 16, 4), sage, Vector3(0, 0.042, 0))
	v._rod(el, Vector3(0, 0.03, 0), Vector3(0, 0.1, 0), 0.006, dark, 6)
	var feed: StandardMaterial3D = Mats.lamp(Color(1.0, 0.85, 0.6), 0.3)
	v._mi(el, ProcMesh.sphere(0.012, 8, 4), feed, Vector3(0, 0.104, 0))
	kp["az"] = az
	kp["el"] = el
	kp["feed"] = feed
	# Lantern: a warm lamp behind glass under a little cap, like a lighthouse's.
	var ly: float = LANTERN_Y
	v._mi(b, ProcMesh.cyl(0.056, 0.06, 0.026, 14), trim, Vector3(0, ly + 0.013, MAST_Z))
	var lamp_e: float = 1.6 if salv else 2.3
	var lamp: StandardMaterial3D = Mats.lamp(LAMP, lamp_e)
	v._mi(b, ProcMesh.sphere(0.032, 10, 5), lamp, Vector3(0, ly + 0.07, MAST_Z))
	for i: int in 3:
		var ba: float = TAU * float(i) / 3.0 + 0.5
		v._mi(b, ProcMesh.box(Vector3(0.008, 0.094, 0.008)), dark, Vector3(sin(ba) * 0.051, ly + 0.072, MAST_Z - cos(ba) * 0.051), Vector3(0, -rad_to_deg(ba), 0))
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color(1.0, 0.93, 0.82, 0.42 if salv else 0.28)
	gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gl.roughness = 0.35 if salv else 0.08
	gl.clearcoat_enabled = true
	gl.clearcoat = 0.8
	var glass := v._mi(b, ProcMesh.cyl(0.05, 0.05, 0.09, 14), gl, Vector3(0, ly + 0.071, MAST_Z))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v._mi(b, ProcMesh.cyl(0.018, 0.066, 0.042, 14), shell if not salv else trim, Vector3(0, ly + 0.137, MAST_Z))
	if salv:
		# Cracked pane, taped.
		v._mi(b, ProcMesh.box(Vector3(0.003, 0.08, 0.003)), Mats.rubber(Color(0.05, 0.05, 0.05)), Vector3(0.012, ly + 0.068, MAST_Z - 0.051), Vector3(0, 0, 28))
		v._mi(b, ProcMesh.box(Vector3(0.04, 0.02, 0.004)), v._hero(Color(0.82, 0.78, 0.66), 31.0, lk, 0.0, 0.8), Vector3(-0.02, ly + 0.085, MAST_Z - 0.048), Vector3(0, -25, -12))
	var light := OmniLight3D.new()
	light.light_color = LAMP
	light.light_energy = 0.4
	light.omni_range = 0.9
	light.shadow_enabled = false
	light.position = Vector3(0, ly + 0.07, MAST_Z)
	b.add_child(light)
	kp["lamp"] = lamp
	kp["lamp_e"] = lamp_e
	kp["light"] = light
	v._body.set_meta("kp", kp)
	_bake_vertex_wear(b)

	v.hopper_point = Vector3(0, 0.25, 0.2)
	v.back_point = Vector3(0, 0.7, 0.22)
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
	var az: Node3D = kp["az"]
	var el: Node3D = kp["el"]
	az.rotation.y = lerp_angle(from.x, to.x, s)
	el.rotation.x = lerpf(from.y, to.y, s) - settle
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
	var lamp: StandardMaterial3D = kp["lamp"]
	lamp.emission_energy_multiplier = float(kp["lamp_e"]) * breath
	(kp["light"] as OmniLight3D).light_energy = 0.4 * breath
	if kp.has("pod"):
		(kp["pod"] as StandardMaterial3D).emission_energy_multiplier = 1.6 * (0.8 + 0.2 * breath)
	# Head: now and then a slow look round the base, held, then back; faces ahead when moving.
	var m: float = floorf((t + 3.0) / LOOK_CYCLE)
	var q: float = t + 3.0 - m * LOOK_CYCLE
	var side: float = 1.0 if _h(m, v._seed + 3.0) > 0.5 else -1.0
	var amt: float = side * lerpf(0.6, 1.05, _h(m + 5.0, v._seed))
	amt *= clampf(1.0 - speed, 0.0, 1.0) * (0.4 if working else 1.0)
	var turn: float = smoothstep(8.0, 10.2, q) * (1.0 - smoothstep(12.0, 13.8, q)) * amt
	var neck: Node3D = kp["neck"]
	neck.rotation.y = lerpf(neck.rotation.y, turn, k)
	# Soften RobotVisual's constant glance: keep a little of it as life.
	if v._head:
		(kp["inner"] as Node3D).rotation.y = -0.7 * v._head.rotation.y
	# A tall body leans a touch into the drive.
	if not v.hover:
		b.rotation.x = lerpf(b.rotation.x, -clampf(speed * 0.025, 0.0, 0.04), clampf(delta * 2.0, 0.0, 1.0))
