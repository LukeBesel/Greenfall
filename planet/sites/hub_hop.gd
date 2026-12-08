class_name HubHop
extends Node3D
## [orbD] The rocket hop between hubs on the same globe: no scene change, and short.
## Lumi boards the ship on this hub's rocket_pad anchor. It lifts off low (CRUISE_ALT, so the
## ground under it stays detailed terrain and the far shell only shows at the horizon) and
## heads off toward the target. The view then fades out (sky-blue veil). While faded, the ship
## jumps to the far leg, the target's ground chunks settle and its site prefab is built. The view
## fades back in on the approach, and the ship lands on the target's rocket_pad; Lumi steps off
## beside it. Owner (Nov 8): keep it well under 10 s, blue sky, no high-altitude pastel map.
## Flight time is leg_s out + the fade + leg_s in (about 7 s plus however long the target
## takes to build behind the veil), whatever the distance, so Anvil's long hops cost the same.
## Use: var h := HubHop.new(); add_child(h); await h.hop_with(site_manager, lumi, cam, terrain, i, j)
## (or h.hop(globe, i, j) when the globe has lumi / cam / terrain / site_manager).
## [v6hubs] All timings and heights are data: data/planets.json <planet>.hub_defaults.hop (cfg()).
## Dev: --orbit-hop=N[,M] (planet/sites/orbit_sites.gd).

signal hopped(to_hub: int)

const CRUISE_ALT: float = 45.0
## Ground covered on each visible leg (m), and its time (s).
const LEG_M: float = 260.0
const LEG_S: float = 2.8
const FADE_S: float = 0.6
const VEIL := Color(0.66, 0.8, 0.95)

var ship: ShipModel
var flying: bool = false
var progress: float = 0.0
var _focus: Node3D
var _veil: ColorRect
## [v6hubs] A hop can be skipped (E / jump) once a leg has run SKIP_AFTER_S; the approach camera.
const SKIP_AFTER_S: float = 0.35
const APPROACH_PITCH: float = -0.16
const APPROACH_DIST: float = 20.0
var _skipped: bool = false
var _shot_done: Dictionary = {}
## Dev: where the flight's frames go (tools/shuttle_shots.gd), and at which leg fractions (--hop-marks=a,b,...).
var shot_prefix: String = ""


static func _marks() -> Array:
	if not DevHooks.has("hop-marks"):
		return [0.4, 0.8]
	var out: Array = []
	for m: String in DevHooks.get_s("hop-marks", "").split(",", false):
		out.append(float(m))
	return out
var _skip_hint: CanvasLayer


func _show_skip_hint(on: bool) -> void:
	if _skip_hint:
		_skip_hint.queue_free()
		_skip_hint = null
	if not on:
		return
	_skip_hint = CanvasLayer.new()
	_skip_hint.layer = 91
	add_child(_skip_hint)
	var l := PromptLabel.new(tr("{interact}  skip"), 13)
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)  # clear of the subtitle bar
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -24.0
	l.offset_top = 18.0
	l.modulate.a = 0.75
	_skip_hint.add_child(l)


## [v6hubs] A hop tunable from the planet's data (hub_defaults.hop in data/planets.json); the
## constants above are the defaults.
static func cfg(key: String, def: float) -> float:
	return float(HubPlan.hop_cfg(key, def))


static func leg_s() -> float:
	return cfg("leg_s", LEG_S)


static func fade_s() -> float:
	return cfg("fade_s", FADE_S)


static func cruise_alt() -> float:
	return cfg("cruise_alt_m", CRUISE_ALT)


## Seconds a hop is on screen (the build behind the veil comes on top).
static func duration(_dist_m: float = 0.0) -> float:
	return leg_s() * 2.0 + fade_s() * 2.0


## Altitude along a leg 0..1: out leg climbs to the cruise height, in leg descends from it.
static func leg_alt(t: float, outbound: bool) -> float:
	var k: float = smoothstep(0.0, 0.7, t) if outbound else 1.0 - smoothstep(0.3, 1.0, t)
	return cruise_alt() * k


func hop(globe: Node3D, from_i: int, to_i: int) -> bool:
	return await hop_with(globe.get("site_manager"), globe.get("lumi"), globe.get("cam"), globe.get("terrain"), from_i, to_i)


func hop_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, from_i: int, to_i: int) -> bool:
	if flying or from_i == to_i:
		return false
	if sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	var a: Transform3D = sm.pad_xf(from_i)
	var b0: Transform3D = sm.pad_xf(to_i)
	var dir_a: Vector3 = a.origin.normalized()
	var dir_b: Vector3 = b0.origin.normalized()
	var ang: float = dir_a.angle_to(dir_b)
	var axis: Vector3 = dir_a.cross(dir_b).normalized() if ang > 0.0001 else SphereGrid.frame(dir_a).x
	var leg_ang: float = minf(cfg("leg_m", LEG_M) / terrain.R, ang * 0.45)
	ship = _take_parked()  # [v2map] the parked rocket lifts off (no twin left on the pad)
	ship.global_transform = a
	_focus = Node3D.new()
	_focus.name = "HopFocus"
	add_child(_focus)
	var old_dist: float = cam.distance
	var old_max: float = cam.max_distance
	cam.target = _focus
	cam.max_distance = 40.0
	cam.distance = 16.0
	lumi.visible = false
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	Audio.play("whoosh", 0.7, -4.0)
	# [v6hubs] No toast: the arrival shows the town's name. E / jump skips a leg (hint on screen).
	_skipped = false
	_show_skip_hint(true)
	var hud: Variant = get_parent().get("hud") if get_parent() else null  # a clean screen for the flight
	var hud_was: bool = hud is CanvasLayer and (hud as CanvasLayer).visible
	if hud_was:
		(hud as CanvasLayer).visible = false
	var old_pitch: float = cam.pitch
	var out_fwd: Vector3 = axis.cross(dir_a).normalized()
	cam.reset_frame(out_fwd)
	# Out leg: lift off and head toward the target.
	_pad_basis = a.basis.orthonormalized()
	await _leg(dir_a, axis, 0.0, leg_ang, true, terrain, lumi, a.origin)
	await _fade(1.0)
	# Behind the veil: carry Lumi to the far leg, settle the ground there, build the site.
	var start_in: float = ang - leg_ang
	var d_in: Vector3 = dir_a.rotated(axis, start_in)
	lumi.global_position = terrain.ground(d_in) + d_in * cruise_alt()
	var g: Node = sm.globe
	if g and g.has_method("update_centres"):
		g.call("update_centres")
	var st: Variant = g.get("streamer") if g else null
	if st is SphereStreamer:
		(st as SphereStreamer).settle(6000)
	var p: SitePrefab = sm.build_hub(to_i)
	if not p.is_built:
		await p.rebuilt
	for hf: Node in get_tree().get_nodes_in_group("hub_frame"):  # [v5load] the hub's systems too, while the veil hides the frame
		(hf as HubFrame).switch_to(to_i)
	b0 = sm.pad_xf(to_i)
	# [v6hubs] The approach: the camera sits behind the ship, looking down its path at the new town.
	var in_fwd: Vector3 = axis.cross(d_in).normalized()
	_focus.global_position = lumi.global_position
	cam.reset_frame(in_fwd)
	cam.pitch = cfg("approach_pitch", APPROACH_PITCH)
	cam.distance = cfg("approach_dist_m", APPROACH_DIST)
	cam.snap()
	if _skipped:  # skipped on the way out: straight to the landing
		_skipped = false
	else:
		await _fade(0.0, false)
		# In leg: approach low and land on the pad.
		_pad_basis = b0.basis.orthonormalized()
		await _leg(dir_a, axis, start_in, ang, false, terrain, lumi, b0.origin)
		if _skipped:
			await _fade(1.0)
	_show_skip_hint(false)
	cam.pitch = old_pitch
	if hud_was and is_instance_valid(hud):
		(hud as CanvasLayer).visible = true
	var b: Transform3D = sm.pad_xf(to_i)
	ship.global_transform = b
	ship.set_lift(0.0)
	_touch_down(b)
	var step: Vector3 = b * Vector3(4.5, 0, 3.0)
	var north: Vector3 = -SphereGrid.frame(step.normalized()).z
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = true
	lumi.place_on_sphere(terrain.ground(step.normalized()), north)
	cam.target = lumi
	cam.distance = old_dist
	cam.max_distance = old_max
	cam.reset_frame(north)
	cam.snap()
	_focus.queue_free()
	Audio.play("thud", 1.0, -6.0)
	flying = false
	hopped.emit(to_i)
	_fade(0.0, true)  # [v6hubs] lifts whatever veil is left (a skipped approach lands behind it)
	var keep: ShipModel = ship  # parked on the pad until the next hop
	ship = null
	keep.name = "ParkedShip"
	for c: Node in get_children():
		if c is ShipModel and c != keep:
			c.queue_free()
	return true


## Interplanet departure from hub i's pad: lift off, head out low, then the veil covers the
## screen and stays (the caller switches worlds). The ship is left in place for the scene change.
func depart_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, from_i: int) -> bool:
	if flying or sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	var a: Transform3D = sm.pad_xf(from_i)
	var dir_a: Vector3 = a.origin.normalized()
	var axis: Vector3 = SphereGrid.frame(dir_a).x
	_board(a, lumi, cam)
	Audio.play("whoosh", 0.6, -2.0)
	_pad_basis = a.basis.orthonormalized()
	await _leg(dir_a, axis, 0.0, cfg("leg_m", LEG_M) / terrain.R, true, terrain, lumi, a.origin)
	await _fade(1.0)
	flying = false
	return true


## Interplanet arrival on hub i's pad (the new globe's start site): the veil lifts on a low
## approach and the ship lands; Lumi steps off beside it.
func arrive_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, to_i: int) -> bool:
	if flying or sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	var b0: Transform3D = sm.pad_xf(to_i)
	var dir_b: Vector3 = b0.origin.normalized()
	var axis: Vector3 = SphereGrid.frame(dir_b).x
	var a0: float = -cfg("leg_m", LEG_M) / terrain.R
	var dir_a: Vector3 = dir_b.rotated(axis, a0)
	_board(Transform3D(SphereGrid.frame(dir_a), terrain.ground(dir_a) + dir_a * cruise_alt()), lumi, cam)
	_veil_now(1.0)
	await _fade(0.0, true)
	_pad_basis = b0.basis.orthonormalized()
	await _leg(dir_a, axis, 0.0, -a0, false, terrain, lumi, b0.origin)
	_step_off(sm, lumi, cam, terrain, to_i)
	flying = false
	hopped.emit(to_i)
	return true


func _board(at: Transform3D, lumi: Patch, cam: SphereCam) -> void:
	ship = _take_parked()  # [v2map]
	ship.global_transform = at
	_focus = Node3D.new()
	_focus.name = "HopFocus"
	add_child(_focus)
	_saved_cam = [cam.distance, cam.max_distance]
	cam.target = _focus
	cam.max_distance = 40.0
	cam.distance = 16.0
	lumi.visible = false
	lumi.process_mode = Node.PROCESS_MODE_DISABLED


var _saved_cam: Array = [6.2, 26.0]


func _step_off(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, to_i: int) -> void:
	var b: Transform3D = sm.pad_xf(to_i)
	ship.global_transform = b
	ship.set_lift(0.0)
	_touch_down(b)
	var step: Vector3 = b * Vector3(4.5, 0, 3.0)
	var north: Vector3 = -SphereGrid.frame(step.normalized()).z
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = true
	lumi.place_on_sphere(terrain.ground(step.normalized()), north)
	cam.target = lumi
	cam.distance = float(_saved_cam[0])
	cam.max_distance = float(_saved_cam[1])
	cam.reset_frame(north)
	cam.snap()
	if _focus:
		_focus.queue_free()
		_focus = null
	Audio.play("thud", 1.0, -6.0)
	var keep: ShipModel = ship  # parked on the pad until the next hop
	ship = null
	keep.name = "ParkedShip"
	for c: Node in get_children():
		if c is ShipModel and c != keep:
			c.queue_free()


## [v2map] The rocket parked on a pad (planet/sites/orbit_sites.gd shows it once unlocked), or null.
func parked() -> ShipModel:
	var n: Node = get_node_or_null("ParkedShip")
	return n as ShipModel if n and not n.is_queued_for_deletion() else null


## [v2map] Parks a rocket of this tier on a pad transform; returns it.
func park(xf: Transform3D, tier: int = 1) -> ShipModel:
	var s: ShipModel = parked()
	if s == null:
		s = ShipModel.new()
		s.name = "ParkedShip"
		add_child(s)
		s.build(clampi(tier, 1, 7))
	s.global_transform = xf
	s.set_lift(0.0)
	return s


# --- The parked rocket is solid [v15qa] ----------------------------------------------------------
## QA V15: the parked rocket was meshes only, so Lumi walked into its engines and through its
## hull on every pad. Parked, it carries one static body (PROP) made of the triangles of its
## solid parts; it goes when the rocket is hidden or takes off. Triangles further than
## SOLID_REACH_M from the ship's middle are left out: Lumi steps out 5.4 m from the pad's middle
## after a flight, and the biggest ship's wing tips reach past that.
const SOLID_NAME: String = "ShipSolid"
const SOLID_REACH_M: float = 4.6
static var _solid_shapes: Dictionary = {}  # tier -> ConcavePolygonShape3D (built once a tier)


static func solid_shape(s: ShipModel) -> ConcavePolygonShape3D:
	if _solid_shapes.has(s.tier):
		return _solid_shapes[s.tier]
	var faces := PackedVector3Array()
	var inv: Transform3D = s.global_transform.affine_inverse() if s.is_inside_tree() else Transform3D.IDENTITY
	for n: Node in s.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or mi.get_aabb().get_longest_axis_size() < 0.6:
			continue  # (lamps, marks, bolts)
		var mat: Material = mi.get_active_material(0)
		if mat is BaseMaterial3D and ((mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or (mat as BaseMaterial3D).blend_mode != BaseMaterial3D.BLEND_MODE_MIX):
			continue  # (glows, plumes, banners' light)
		var xf: Transform3D = inv * mi.global_transform if s.is_inside_tree() else _xf_to(s, mi)
		var f: PackedVector3Array = mi.mesh.get_faces()
		for i: int in range(0, f.size() - 2, 3):
			var a: Vector3 = xf * f[i]
			var b: Vector3 = xf * f[i + 1]
			var c: Vector3 = xf * f[i + 2]
			if maxf(a.x * a.x + a.z * a.z, maxf(b.x * b.x + b.z * b.z, c.x * c.x + c.z * c.z)) > SOLID_REACH_M * SOLID_REACH_M:
				continue
			faces.append(a)
			faces.append(b)
			faces.append(c)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	_solid_shapes[s.tier] = shape
	return shape


static func _xf_to(root: Node3D, n: Node3D) -> Transform3D:
	var xf: Transform3D = n.transform
	var p: Node = n.get_parent()
	while p != null and p != root and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## Turns the ship's body on or off. Returns true when this call turned it on.
static func set_solid(s: ShipModel, on: bool) -> bool:
	if s == null or not is_instance_valid(s):
		return false
	var body: StaticBody3D = s.get_node_or_null(SOLID_NAME) as StaticBody3D
	if not on:
		if body:
			(body.get_child(0) as CollisionShape3D).disabled = true
		return false
	if body == null:
		body = StaticBody3D.new()
		body.name = SOLID_NAME
		body.collision_layer = PhysLayers.PROP
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = solid_shape(s)
		cs.disabled = true
		body.add_child(cs)
		s.add_child(body)
	var cs2: CollisionShape3D = body.get_child(0)
	if not cs2.disabled:
		return false
	cs2.disabled = false
	return true


## [v2map] The ship for a flight: the parked one if there is one, else a new one.
func _take_parked() -> ShipModel:
	var s: ShipModel = parked()
	set_solid(s, false)  # [v15qa] in the air it is not a wall
	if s == null:
		s = ShipModel.new()
		add_child(s)
		s.build(clampi(int(GameState.flags.get("rocket_tier", 1)), 1, 7))
	s.name = "HopShip"
	s.visible = true
	return s


## Drops the veil at once (a cinematic takes over the screen).
func clear_veil() -> void:
	if _veil:
		_veil.get_parent().queue_free()
		_veil = null


func _veil_now(a: float) -> void:
	if _veil == null:
		var cl := CanvasLayer.new()
		cl.layer = 90
		add_child(cl)
		_veil = ColorRect.new()
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_veil)
	_veil.color = Color(VEIL.r, VEIL.g, VEIL.b, a)


## [v10base] The basis of a ship flying nose first (+Z) along `fwd`, `up` overhead.
static func nose_along(fwd: Vector3, up: Vector3) -> Basis:
	var z: Vector3 = (fwd - up * fwd.dot(up)).normalized()
	var x: Vector3 = up.cross(z).normalized()
	return Basis(x, up, z).orthonormalized()


## How the ship stands on the pad this leg leaves from or lands on (Basis() = none: no turn).
var _pad_basis: Basis = Basis()
## The least (nose direction . direction of travel) seen in flight: 1 = nose first, -1 = tail first (checks).
var nose_dot_min: float = 1.0


## One visible leg along the great circle from angle a0 to a1 (radians around `axis` from dir_a).
## The out leg ends in the air; the in leg ends on `land_at`.
func _leg(dir_a: Vector3, axis: Vector3, a0: float, a1: float, outbound: bool, terrain: SphereTerrain, lumi: Node3D, land_at: Vector3) -> void:
	var t: float = 0.0
	var prev: Vector3 = ship.global_position
	var leg_t: float = leg_s()
	var skip_t: float = cfg("skip_after_s", SKIP_AFTER_S)
	while t < leg_t:
		t += get_process_delta_time()
		if t > skip_t and _skip_hint != null and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept") or DevHooks.has("hop-skip")):
			_skipped = true  # [v6hubs] the veil covers the rest
			return
		var k: float = clampf(t / leg_t, 0.0, 1.0)
		progress = k * 0.5 + (0.0 if outbound else 0.5)
		var e: float = smoothstep(0.15, 1.0, k) if outbound else smoothstep(0.0, 0.85, k)
		var d: Vector3 = dir_a.rotated(axis, lerpf(a0, a1, e))
		var pos: Vector3 = terrain.ground(d) + d * leg_alt(k, outbound)
		if not outbound and k >= 1.0:
			pos = land_at
		var fwd: Vector3 = pos - prev
		fwd -= d * fwd.dot(d)
		if fwd.length() < 0.001:
			fwd = axis.cross(d)
		# [v10base] Owner playtest 3 #100 ("The animation flew the ship backwords"): the ship's nose is
		# +Z (ShipModel), and looking_at points -Z down the path. nose_along leads with the nose; near
		# the pad the ship turns between how it stands parked and its heading while it hovers.
		var fly: Basis = nose_along(fwd, d)
		var turn: float = smoothstep(0.02, 0.3, k) if outbound else 1.0 - smoothstep(0.72, 0.98, k)
		ship.global_transform = Transform3D(_pad_basis.slerp(fly, turn).orthonormalized() if _pad_basis != Basis() else fly, pos)
		if turn > 0.99:
			nose_dot_min = minf(nose_dot_min, ship.global_basis.z.normalized().dot(fwd.normalized()))
		ship.set_lift(smoothstep(0.0, 0.25, k) if outbound else 1.0 - smoothstep(0.7, 1.0, k))
		_fly_look(pos, land_at, k, outbound)  # [art5] look only: gear, main engines, the ground effects
		_focus.global_position = pos + d * 2.0
		lumi.global_position = pos
		prev = pos
		if DevHooks.has("hop-shots") or shot_prefix != "":  # dev: --hop-shots=PREFIX saves the flight's key frames
			for mark: float in _marks():
				var key: String = ("%s_%02d" if DevHooks.has("hop-marks") else "%s_%d") % ["out" if outbound else "in", int(round(mark * (100.0 if DevHooks.has("hop-marks") else 10.0)))]
				if k >= mark and not _shot_done.has(key):
					_shot_done[key] = true
					await RenderingServer.frame_post_draw
					DevHooks.save_viewport("%s_%s.png" % [shot_prefix if shot_prefix != "" else DevHooks.get_s("hop-shots", "screenshots/hop"), key])
		await get_tree().process_frame


## [art5] The flight's look (never its path): the main engines burn on the way, the gear hangs
## and folds once clear of the pad and comes down before the landing, and the lift engines blow
## dust along the ground near the pad (art/shuttle_fx.gd, laid out on the pad's local up).
func _fly_look(pos: Vector3, pad: Vector3, k: float, outbound: bool) -> void:
	var up: Vector3 = pad.normalized()
	var alt: float = maxf((pos - pad).dot(up), 0.0)
	var off: float = (pos - pad - up * alt).length()
	ship.plume.power = smoothstep(0.22, 0.5, k) if outbound else 1.0 - smoothstep(0.3, 0.62, k)
	# The lift engines carry the ship whenever it is slow: full from the first moment of a launch
	# and until the feet are down on a landing, eased back while the main engines push it along.
	ship.set_lift(smoothstep(0.0, 0.035, k) * (1.0 - 0.6 * smoothstep(0.35, 0.7, k)) if outbound else 0.4 + 0.6 * smoothstep(0.35, 0.62, k))
	ship.set_legs(1.0 - smoothstep(0.1, 0.32, k) if outbound else smoothstep(0.42, 0.7, k))
	ship.set_airborne(alt > 0.04)
	if fx == null:
		fx = ShuttleFx.new()
		add_child(fx)
	if not _marked and outbound:  # lift-off: a puff and a scorch where it stood
		_marked = true
		fx.tint(ShipStyle.glow_color())
		fx.mark(Transform3D(_pad_basis if _pad_basis != Basis() else SphereGrid.frame(up), pad), 0.7)
	fx.fly(pos, pos - up * alt, up, alt + off * 0.25, ship.lift)


## [art5] The ship is down on the pad at `xf`: the gear takes the weight, the engines stop, the pad is scorched.
func _touch_down(xf: Transform3D) -> void:
	_marked = false
	ship.plume.power = 0.0
	ship.set_legs(1.0)
	ship.set_airborne(false, 0.9)
	if fx:
		fx.stop()
		fx.mark(xf, 1.0)


## [art5] The ground effects of a flight (built on the first one, reused after).
var fx: ShuttleFx
var _marked: bool = false


## Sky-blue veil over the screen (a = 0 clear, 1 covered).
func _fade(to: float, free_after: bool = false) -> void:
	if _veil == null:
		var cl := CanvasLayer.new()
		cl.layer = 90
		add_child(cl)
		_veil = ColorRect.new()
		_veil.color = Color(VEIL.r, VEIL.g, VEIL.b, 0.0)
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_veil)
	var tw := create_tween()
	tw.tween_property(_veil, "color:a", to, fade_s())
	await tw.finished
	if free_after and _veil:
		_veil.get_parent().queue_free()
		_veil = null
