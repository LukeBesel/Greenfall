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
## The engines' run-up on the pad before the ship leaves it (s), and how the view sits for it.
const SPOOL_S: float = 2.0
const LAUNCH_PITCH: float = -0.13
const LAUNCH_DIST: float = 9.5
const CLIMB_DIST: float = 19.0
const LAND_DIST: float = 10.5
## [launch] The flight never passes through the town: before each leg the ground along its path
## is probed for colliders (the buildings' boxes) and the ship holds CLEAR_M over whatever is
## under or just ahead of it, climbing toward a roof at no more than CLIMB_SLOPE m per m. It
## rises straight up off the pad before it moves (RISE_K of the out leg) and comes down
## straight onto the pad from HOVER_M at the end of the in leg (land_s seconds plus a fifth of
## the leg).
const CLEAR_M: float = 7.0
const CLIMB_SLOPE: float = 0.7
const HOVER_M: float = 10.0
const RISE_K: float = 0.3
const LAND_S: float = 0.8
const PROBE_STEP_M: float = 4.0
const PROBE_SIDE_M: float = 4.5
## [launch] Getting in and out (owner, 8 Dec: "animation of him getting into rocket is bad"; it was
## a shrinking robot sailing through the air). Now he moves as he does in play: turns and glides
## over the ground to beside the cockpit, crouches, hops up and drops into the seat with a squash,
## and settles down behind the sill as the canopy shuts. Climbing out is the same, backwards.
const BOARD_SIDE_M: float = 1.5   # where he stands beside the cockpit to hop in (m out from the seat)
const BOARD_HOP_M: float = 0.75   # how far the hop rises over the straight line to the seat
const BOARD_SINK_M: float = 0.45  # how far he settles below the seat point once in
const BOARD_S: float = 1.45       # seconds of the climb, either way
const VEIL := Color(0.66, 0.8, 0.95)

var ship: ShipModel
var flying: bool = false
## [flow] The next hop is the first rocket's failed flight (story/crash_rocket.gd): the climb stalls
## on the way out, it comes down too fast and lands hard, a wreck. Set by OrbitSites.launch_crash.
var crash: bool = false
## [flow] Dev/tests: the crash flight's lowest point on the way down and how hard it landed.
var crash_impact: float = 0.0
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
## SaveManager writes no save while a hop of this group is flying (autoload/SaveManager.gd in_flight).
const FLIGHT_GROUP: StringName = &"hub_hop"


func _enter_tree() -> void:
	add_to_group(FLIGHT_GROUP)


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


static func spool_s() -> float:
	return cfg("spool_s", SPOOL_S)


static func land_s() -> float:
	return cfg("land_s", LAND_S)


static func fade_s() -> float:
	return cfg("fade_s", FADE_S)


static func cruise_alt() -> float:
	return cfg("cruise_alt_m", CRUISE_ALT)


## Seconds a hop is on screen (the build behind the veil comes on top).
static func duration(_dist_m: float = 0.0) -> float:
	return spool_s() + leg_s() * 2.0 + land_s() + fade_s() * 2.0


## Altitude along a leg 0..1: out leg climbs to the cruise height, in leg descends from it.
static func leg_alt(t: float, outbound: bool) -> float:
	var k: float = smoothstep(0.0, 0.7, t) if outbound else 1.0 - smoothstep(0.3, 1.0, t)
	return cruise_alt() * k


## Dev: --hop-frames=PREFIX (a rendered run, best with --fixed-fps) saves every frame of each
## flight, boarding to climbing out, as PREFIX_NNNN.png (frames under a full veil are left out).
var _frame_n: int = 0


func _ready() -> void:
	if DevHooks.has("hop-frames"):
		RenderingServer.frame_post_draw.connect(_dump_frame)


func _dump_frame() -> void:
	if not (flying or (_out_tw != null and _out_tw.is_valid())):
		return
	if _veil != null and _veil.color.a > 0.98:
		return
	DevHooks.save_viewport("%s_%04d.png" % [DevHooks.get_s("hop-frames", "screenshots/hop/f"), _frame_n])
	_frame_n += 1


func hop(globe: Node3D, from_i: int, to_i: int) -> bool:
	return await hop_with(globe.get("site_manager"), globe.get("lumi"), globe.get("cam"), globe.get("terrain"), from_i, to_i)


func hop_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, from_i: int, to_i: int) -> bool:
	if flying or from_i == to_i:
		return false
	if sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	_end_climb_out()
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
	_focus.global_position = a.origin + dir_a * 2.0
	cam.target = _focus
	cam.max_distance = 40.0
	lumi.visible = false
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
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
	# Out leg: the engines run up, then lift off and head toward the target.
	_pad_basis = a.basis.orthonormalized()
	await _spool(a, cam, lumi)
	if not _skipped:
		await _leg(dir_a, axis, 0.0, leg_ang, true, terrain, lumi, a.origin, cam)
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
		await _leg(dir_a, axis, start_in, ang, false, terrain, lumi, b0.origin, cam)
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
	if crash:  # [flow] down hard: the hull a wreck, smoke, a moment before Lumi climbs out
		await _crash_down(b, cam)
	var step: Vector3 = b * Vector3(4.5, 0, 3.0)
	var north: Vector3 = -SphereGrid.frame(step.normalized()).z
	cam.distance = old_dist
	# [arrival] Lumi steps off facing the base's landmark and showpiece, the rocket beside them in
	# the frame (BaseCharacter.arrival_heading): the arrival is the base's postcard. North when the
	# base has neither.
	var face: Vector3 = BaseCharacter.arrival_heading(sm, to_i, terrain.ground(step.normalized()), north, cam)
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = true
	lumi.place_on_sphere(terrain.ground(step.normalized()), face)
	cam.target = lumi
	cam.max_distance = old_max
	cam.reset_frame(face)
	cam.snap()
	_focus.queue_free()
	print("[hop] least clearance over the town %.1f m" % clear_min)
	Audio.play("thud", 1.0, -6.0)
	flying = false
	hopped.emit(to_i)
	_fade(0.0, true)  # [v6hubs] lifts whatever veil is left (a skipped approach lands behind it)
	var keep: ShipModel = ship  # parked on the pad until the next hop
	ship = null
	keep.name = "ParkedShip"
	_climb_out(lumi, keep)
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
	_end_climb_out()
	var a: Transform3D = sm.pad_xf(from_i)
	var dir_a: Vector3 = a.origin.normalized()
	var axis: Vector3 = SphereGrid.frame(dir_a).x
	_board(a, lumi, cam)
	_pad_basis = a.basis.orthonormalized()
	await _spool(a, cam, lumi)
	if not _skipped:
		await _leg(dir_a, axis, 0.0, cfg("leg_m", LEG_M) / terrain.R, true, terrain, lumi, a.origin, cam)
	_skipped = false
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
	await _leg(dir_a, axis, 0.0, -a0, false, terrain, lumi, b0.origin, cam)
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
	_focus.global_position = at.origin + at.origin.normalized() * 2.0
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
	cam.distance = float(_saved_cam[0])
	var face: Vector3 = BaseCharacter.arrival_heading(sm, to_i, terrain.ground(step.normalized()), north, cam)  # [arrival]
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = true
	lumi.place_on_sphere(terrain.ground(step.normalized()), face)
	cam.target = lumi
	cam.max_distance = float(_saved_cam[1])
	cam.reset_frame(face)
	cam.snap()
	if _focus:
		_focus.queue_free()
		_focus = null
	Audio.play("thud", 1.0, -6.0)
	var keep: ShipModel = ship  # parked on the pad until the next hop
	ship = null
	keep.name = "ParkedShip"
	_climb_out(lumi, keep)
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
## [launch] The least clearance over what stands under the ship seen in flight, away from the
## pads (m; checks: never below zero, or it flew through something).
var clear_min: float = INF
var _probe_h: PackedFloat32Array = PackedFloat32Array()
var _probe_req: PackedFloat32Array = PackedFloat32Array()


## One visible leg along the great circle from angle a0 to a1 (radians around `axis` from dir_a).
## The out leg ends in the air; the in leg ends on `land_at`.
func _leg(dir_a: Vector3, axis: Vector3, a0: float, a1: float, outbound: bool, terrain: SphereTerrain, lumi: Node3D, land_at: Vector3, cam: SphereCam = null) -> void:
	var t: float = 0.0
	var prev: Vector3 = ship.global_position
	var leg_t: float = leg_s() + (0.0 if outbound else land_s())
	var land_k: float = 1.0 - (land_s() + 0.2 * leg_s()) / leg_t  # in leg: over the pad from here on
	var dist0: float = cam.distance if cam else 0.0
	await _probe(dir_a, axis, a0, a1, terrain, lumi)
	var span: float = absf(a1 - a0) * terrain.R
	var r0: float = maxf(_req(0.0), HOVER_M * 0.8)  # how high the ship rises before it moves off
	var hover: float = maxf(_req(1.0), HOVER_M)     # the height it comes down from onto the pad
	_lift0 = ship.lift if outbound else 0.0
	_cues.clear()
	if outbound:  # the ship leaves the pad: one burn for the whole leg, never retriggered
		Audio.play("thud", 0.6, -7.0, 0.0, "hop")
		Audio.play("roar", 1.0, -6.0, 0.03, "hop")
		_feel(cam, 0.3, 0.25, 0.6, 0.9)
	else:
		Audio.play("roar", 0.85, -11.0, 0.03, "hop")
	var skip_t: float = cfg("skip_after_s", SKIP_AFTER_S)
	while t < leg_t:
		if not can_process():  # the pause menu: the flight waits under it (it flew on and landed unseen)
			await get_tree().process_frame
			continue
		t += get_process_delta_time()
		if t > skip_t and _skip_hint != null and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept") or DevHooks.has("hop-skip")):
			_skipped = true  # [v6hubs] the veil covers the rest
			return
		var k: float = clampf(t / leg_t, 0.0, 1.0)
		progress = k * 0.5 + (0.0 if outbound else 0.5)
		var e: float = smoothstep(RISE_K, 1.0, k) if outbound else smoothstep(0.0, land_k, k)
		var d: Vector3 = dir_a.rotated(axis, lerpf(a0, a1, e))
		var alt: float
		if outbound:
			alt = r0 * smoothstep(0.0, RISE_K, k) if k < RISE_K else maxf(maxf(_req(e), r0), leg_alt(k, true))
		elif k < land_k:
			alt = maxf(maxf(_req(e), hover), cruise_alt() * (1.0 - smoothstep(0.15, land_k, k)))
		else:
			alt = hover * (1.0 - smoothstep(land_k, 1.0, k))  # straight down, easing onto the gear
		if crash:
			alt = _crash_alt(alt, k, outbound, land_k, e)
		var pos: Vector3 = terrain.ground(d) + d * alt
		if e * span > 8.0 and (outbound or (1.0 - e) * span > 8.0):  # away from the pads: the clearance kept
			clear_min = minf(clear_min, alt - _under(e))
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
		var turn: float = smoothstep(0.05, RISE_K + 0.05, k) if outbound else 1.0 - smoothstep(land_k, land_k + (1.0 - land_k) * 0.75, k)
		var bas: Basis = _pad_basis.slerp(fly, turn).orthonormalized() if _pad_basis != Basis() else fly
		if crash and k > (0.5 if outbound else 0.0):  # [flow] the stall: nose down, rolling on the way in
			var sway: float = smoothstep(0.5, 1.0, k) if outbound else 1.0 - smoothstep(land_k + (1.0 - land_k) * 0.5, 1.0, k)
			bas = bas.rotated(bas.x.normalized(), 0.22 * sway).rotated(bas.z.normalized(), 0.16 * sway * sin(t * 5.3))
		ship.global_transform = Transform3D(bas.orthonormalized(), pos)
		if turn > 0.99:
			nose_dot_min = minf(nose_dot_min, ship.global_basis.z.normalized().dot(fwd.normalized()))
		_fly_look(pos, land_at, k, outbound, land_k)  # [art5] look only: gear, main engines, the ground effects
		if crash:
			_crash_look(k, outbound, land_k, cam)
		_cue("mains", outbound and k >= RISE_K - 0.04, "whoosh", 0.6, -8.0)
		_cue("gear", k >= (0.12 if outbound else land_k), "servo", 0.9, -13.0)
		if cam and outbound:  # the view opens out as the ship climbs away from it
			cam.distance = lerpf(dist0, maxf(dist0, CLIMB_DIST), smoothstep(0.05, 0.9, k))
		elif cam:  # and closes in for the touchdown, so the landing is seen, not a dot among roofs
			cam.distance = lerpf(dist0, minf(dist0, LAND_DIST), smoothstep(land_k - 0.2, land_k + 0.2, k))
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


## [flow] The crash flight's height: the out leg climbs as usual, then the engines lose the fight
## with Verdance's pull and the climb flattens and sags; the in leg comes in lower, sinks the whole
## way and drops the last metres onto the pad (no hover). Never under what the town needs (_req)
## until the pad is close.
func _crash_alt(alt: float, k: float, outbound: bool, land_k: float, e: float) -> float:
	if outbound:
		if k < 0.45:
			return alt
		return maxf(_req(e), alt * (1.0 - 0.38 * smoothstep(0.45, 1.0, k)))
	var top: float = cruise_alt() * 0.62
	var down: float = top * (1.0 - k * k)  # sinking faster and faster
	if k < land_k:
		return maxf(_req(e), minf(alt, down))
	return minf(alt, down)


## [flow] The crash flight's look and sound: the main engines cough and fade on the climb, WREN's
## two short lines (data/crash_rocket.json flight.lines), a strain in the hull, a shake that grows.
func _crash_look(k: float, outbound: bool, land_k: float, cam: SphereCam) -> void:
	var cough: float = 0.55 + 0.45 * absf(sin(k * 41.0) * sin(k * 17.0))
	if outbound and k > 0.45:
		ship.plume.power *= lerpf(1.0, cough * 0.6, smoothstep(0.45, 0.8, k))
	elif not outbound:
		ship.plume.power = maxf(ship.plume.power, 0.25) * cough
	var lines: Array = (CrashRocket.cfg().get("flight", {}) as Dictionary).get("lines", [])
	var w: Variant = get_parent().get("wren") if get_parent() else null
	if outbound and k >= 0.4 and not _cues.has("crash_line_0"):
		_cues["crash_line_0"] = true
		Audio.play("groan", 0.7, -9.0, 0.03, "hop")
		if w is Wren and lines.size() > 0:
			(w as Wren).speak(tr(str(lines[0])), (w as Wren).stage(), true)
	if not outbound and not _cues.has("crash_line_1"):
		_cues["crash_line_1"] = true
		Audio.play("groan", 0.55, -7.0, 0.03, "hop")
		if w is Wren and lines.size() > 1:
			(w as Wren).speak(tr(str(lines[1])), (w as Wren).stage(), true)
	if cam and ((outbound and k > 0.5) or not outbound) and int(k * 60.0) % 6 == 0:
		cam.add_trauma(0.05 if outbound else 0.08)
	_cue("crash_cough", outbound and k >= 0.6, "thunk", 0.6, -10.0)


## [flow] The crash landing: a hard hit (shake, rumble, crunch), the hull becomes the wreck in place
## (ShipModel.COND_WRECK: bent gear, scorch, smoke), dust on the pad, then a short still beat.
func _crash_down(xf: Transform3D, cam: SphereCam) -> void:
	crash_impact = 1.0
	Audio.play("crunch", 0.75, -2.0, 0.03, "hop")
	Audio.play("thud", 0.6, -3.0, 0.03, "hop")
	Audio.play("clunk", 0.7, -6.0, 0.03, "hop")
	_feel(cam, 0.85, 0.9, 1.0, 0.6)
	var lk: Array = CrashRocket.look()
	ship.set_look(ship.tier, lk[0], ShipModel.COND_WRECK)
	ship.set_airborne(false, 1.4)
	if fx:
		fx.mark(xf, 1.6)
	print("[crash] the rocket came down hard at its pad")
	await get_tree().create_timer(1.1).timeout


## [launch] What stands along a leg: for samples every PROBE_STEP_M from a0 to a1, the highest
## collider top (m above the ground) on the path and PROBE_SIDE_M either side (the wings).
## Then the height the ship must hold at each sample: CLEAR_M over anything under it or within
## its length behind, and over anything ahead less CLIMB_SLOPE per metre still to go, so it
## climbs early and smoothly toward a roof instead of jumping.
func _probe(dir_a: Vector3, axis: Vector3, a0: float, a1: float, terrain: SphereTerrain, lumi: Node3D) -> void:
	await get_tree().physics_frame  # a site built this frame needs its colliders in the space
	var span: float = absf(a1 - a0) * terrain.R
	var n: int = maxi(2, int(ceil(span / PROBE_STEP_M)) + 1)
	_probe_h = PackedFloat32Array()
	_probe_h.resize(n)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for co: Node in ship.find_children("*", "CollisionObject3D", true, false):
		ex.append((co as CollisionObject3D).get_rid())
	if lumi is CollisionObject3D:
		ex.append((lumi as CollisionObject3D).get_rid())
	for i: int in n:
		var d: Vector3 = dir_a.rotated(axis, lerpf(a0, a1, float(i) / (n - 1)))
		var g: Vector3 = terrain.ground(d)
		var top: float = 0.0
		for side: float in [-PROBE_SIDE_M, 0.0, PROBE_SIDE_M]:
			var q := PhysicsRayQueryParameters3D.create(g + d * 320.0 + axis * side, g - d * 4.0 + axis * side)
			q.exclude = ex
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				top = maxf(top, ((hit["position"] as Vector3) - g).dot(d))
		_probe_h[i] = top
	var back: int = int(ceil(6.0 / PROBE_STEP_M))
	var step: float = span / (n - 1)
	_probe_req = PackedFloat32Array()
	_probe_req.resize(n)
	for i: int in n:
		var r: float = 0.0
		for j: int in range(maxi(0, i - back), n):
			var ahead: float = maxf(0.0, float(j - i) * step - 6.0)
			r = maxf(r, _probe_h[j] + CLEAR_M - CLIMB_SLOPE * ahead)
		_probe_req[i] = r


## The height the ship must hold at e (0..1 along the probed leg).
func _req(e: float) -> float:
	return _sample(_probe_req, e)


## The highest thing under the ship at e.
func _under(e: float) -> float:
	return _sample(_probe_h, e)


static func _sample(a: PackedFloat32Array, e: float) -> float:
	if a.is_empty():
		return 0.0
	var x: float = clampf(e, 0.0, 1.0) * (a.size() - 1)
	var i: int = mini(int(x), a.size() - 2) if a.size() > 1 else 0
	return lerpf(a[i], a[mini(i + 1, a.size() - 1)], x - i)


## [art5] The flight's look (never its path): the main engines burn on the way, the gear hangs
## and folds once clear of the pad and comes down before the landing, and the lift engines blow
## dust along the ground near the pad (art/shuttle_fx.gd, laid out on the pad's local up).
func _fly_look(pos: Vector3, pad: Vector3, k: float, outbound: bool, land_k: float = 0.7) -> void:
	var up: Vector3 = pad.normalized()
	var alt: float = maxf((pos - pad).dot(up), 0.0)
	var off: float = (pos - pad - up * alt).length()
	ship.plume.power = smoothstep(RISE_K - 0.08, RISE_K + 0.2, k) if outbound else 1.0 - smoothstep(land_k - 0.3, land_k, k)
	# The lift engines carry the ship whenever it is slow: full from the first moment of a launch
	# and until the feet are down on a landing, eased back while the main engines push it along.
	ship.set_lift(lerpf(_lift0, 1.0, smoothstep(0.0, 0.035, k)) * (1.0 - 0.6 * smoothstep(RISE_K, RISE_K + 0.4, k)) if outbound else 0.4 + 0.6 * smoothstep(land_k - 0.3, land_k, k))
	ship.set_legs(1.0 - smoothstep(0.1, 0.32, k) if outbound else smoothstep(land_k, land_k + (1.0 - land_k) * 0.6, k))
	ship.set_airborne(alt > 0.04)
	_need_fx()
	if not _marked and outbound:  # lift-off: a puff and a scorch where it stood
		_marked = true
		fx.tint(RocketPlume.WASH)  # the light on the pad is the flame's, not the Locker glow
		fx.mark(Transform3D(_pad_basis if _pad_basis != Basis() else SphereGrid.frame(up), pad), 0.7)
	fx.fly(pos, pos - up * alt, up, alt + off * 0.25, ship.lift)


func _need_fx() -> void:
	if fx == null:
		fx = ShuttleFx.new()
		add_child(fx)


## The moment before lift-off. The lift engines run up while the ship still stands on its gear:
## the fans spin, the gear unloads, dust starts to move across the pad, and the view comes in
## low and close so the ship has sky to climb into. Skipped like a leg (E / jump).
func _spool(pad: Transform3D, cam: SphereCam, lumi: Patch = null) -> void:
	var s: float = spool_s()
	if s <= 0.0 or ship == null:
		return
	var up: Vector3 = pad.origin.normalized()
	var skip_t: float = cfg("skip_after_s", SKIP_AFTER_S)
	var pitch0: float = cam.pitch
	var dist0: float = cam.distance
	_need_fx()
	_cues.clear()
	fx.tint(RocketPlume.WASH)  # the light on the pad is the flame's, not the Locker glow
	# Boarding first: the canopy lifts, Lumi glides to beside the cockpit, hops in and settles, the
	# canopy shuts over him (_board_pose). Look only (his model; the body is already out of play).
	var m: Node3D = lumi.model if lumi and is_instance_valid(lumi.model) else null
	var seat: Vector3 = lumi.to_local(ship.to_global(ShipModel.seat(ship.tier))) if m else Vector3.ZERO
	var board: bool = m != null and not Settings.reduced_motion and seat.length() < 12.0
	var kb_end: float = minf(0.72, BOARD_S / s)  # the climb in takes this share of the time on the pad
	if board:
		lumi.visible = true
		_board_u = 0.0
		m.process_mode = Node.PROCESS_MODE_ALWAYS  # his springs and lean run while the body is parked
		Audio.play("hydraulic", 1.3, -13.0, 0.03, "hop")
	var t: float = 0.0
	while t < s:
		t += get_process_delta_time()
		if t > skip_t and _skip_hint != null and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept") or DevHooks.has("hop-skip")):
			_skipped = true
			_aboard(lumi, m, board)
			return
		var k: float = clampf(t / s, 0.0, 1.0)
		var e: float = k * k * (3.0 - 2.0 * k)
		# Lumi gets in first; the fans run up as he settles, whining to lift-off.
		var f0: float = (kb_end - 0.12) if board else 0.0
		var kf: float = smoothstep(f0, 1.0, k)
		ship.set_lift(0.55 * kf * kf)
		_cue("whine", k >= f0, "charge", 2.2 / (s * (1.0 - f0) + 0.3), -11.0)
		fx.fly(pad.origin, pad.origin, up, 0.0, ship.lift)
		cam.pitch = lerpf(pitch0, maxf(pitch0, LAUNCH_PITCH), e)
		cam.distance = lerpf(dist0, LAUNCH_DIST, e)
		_focus.global_position = pad.origin + up * 2.0
		if board:
			var kb: float = clampf(k / kb_end, 0.0, 1.0)
			_board_pose(m, seat, kb)
			ship.set_canopy(smoothstep(0.0, 0.25, kb) * (1.0 - smoothstep(0.92, 1.0, kb) * smoothstep(0.0, 0.12, k - kb_end)))
			for bk: float in [0.2, 0.4, 0.55]:  # dev: Lumi on his way in (tools/shuttle_shots.gd)
				var key: String = "board_%d" % int(bk * 100.0)
				if shot_prefix != "" and k >= bk and not _shot_done.has(key):
					_shot_done[key] = true
					await RenderingServer.frame_post_draw
					DevHooks.save_viewport("%s_%s.png" % [shot_prefix, key])
		await get_tree().process_frame
	_aboard(lumi, m, board)
	if shot_prefix != "":  # dev: the run-up's last frame (tools/shuttle_shots.gd)
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_spool.png" % shot_prefix)


## Lumi is in the ship: his model back to rest on his (hidden) body, the canopy shut.
func _aboard(lumi: Patch, m: Node3D, board: bool) -> void:
	if not board:
		return
	if is_instance_valid(m):
		m.transform = Transform3D.IDENTITY
		m.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = false
	if ship:
		ship.set_canopy(0.0)


## Arriving: the canopy lifts, Lumi rises out of the seat, hops down beside the cockpit and glides
## to where he stands, and the canopy shuts behind him (_board_pose, backwards). Look only: his body is already on the ground beside the ship with
## control back (saves, checks and the player's first step do not wait for it); only his model
## is carried from the seat, and Reduced motion leaves it out.
func _climb_out(lumi: Patch, s: ShipModel) -> void:
	_end_climb_out()
	if Settings.reduced_motion or lumi == null or s == null or not is_instance_valid(lumi.model):
		return
	var m: Node3D = lumi.model
	var seat: Vector3 = lumi.to_local(s.to_global(ShipModel.seat(s.tier)))
	if seat.length() > 12.0:  # not beside this ship (a skipped or odd landing): no show
		return
	_out_model = m
	_out_ship = s
	_board_u = 1.0
	_board_pose(m, seat, 1.0)
	m.process_mode = Node.PROCESS_MODE_ALWAYS  # his springs and lean run while the body is parked
	Audio.play("hydraulic", 1.3, -13.0, 0.03, "hop")
	_out_tw = create_tween()
	_out_tw.tween_method(s.set_canopy, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	_out_tw.tween_method(func(k: float) -> void:
		if is_instance_valid(m):
			_board_pose(m, seat, 1.0 - k)
			if is_instance_valid(s):
				s.set_canopy(1.0 - smoothstep(0.55, 0.9, k)), 0.0, 1.0, BOARD_S)
	_out_tw.tween_callback(_end_climb_out)


## Lumi on his way between where he stands (u = 0) and the seat (u = 1), in his body's frame:
## glide to beside the cockpit facing where he goes, crouch, hop in, squash, settle. The hop and
## the landing fire as u passes them in either direction.
func _board_pose(m: Node3D, seat: Vector3, u: float) -> void:
	var flat := Vector3(seat.x, 0.0, seat.z)
	var out: Vector3 = -flat.normalized() if flat.length() > 0.01 else Vector3.BACK
	var side: Vector3 = flat + out * BOARD_SIDE_M if flat.length() > BOARD_SIDE_M else Vector3.ZERO
	var pos: Vector3
	var face: Vector3 = side if side.length() > 0.05 else flat
	if u < 0.55:  # glide over the ground to beside the cockpit
		var g: float = smoothstep(0.0, 0.55, u)
		pos = side * g
	elif u < 0.62:  # crouch, facing the seat
		pos = side
		face = flat - side
	elif u < 0.9:  # the hop in
		var v: float = (u - 0.62) / 0.28
		pos = side.lerp(seat, smoothstep(0.0, 1.0, v)) + Vector3.UP * sin(PI * v) * BOARD_HOP_M
		face = flat - side
	else:  # in: settle down behind the sill
		pos = seat - Vector3.UP * BOARD_SINK_M * smoothstep(0.9, 1.0, u)
		face = flat - side
	var yaw: float = atan2(-face.x, -face.z) if face.length() > 0.01 else 0.0
	# Turn from how he stood at the start (and back to it at the end of a climb-out).
	yaw = lerp_angle(0.0, yaw, smoothstep(0.0, 0.12, u))
	m.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	if m.has_method("set_motion") and u < 0.55:
		var spd: float = (side.length() / (0.55 * BOARD_S)) * sin(PI * u / 0.55)
		m.call("set_motion", spd, spd / 3.0, Vector2(0.0, -spd * 2.0), get_process_delta_time())
	var hop_u: float = 0.6
	var land_u: float = 0.9
	if (_board_u < hop_u) != (u < hop_u) and m.has_method("hop"):
		m.call("hop", 0.8)
		Audio.play("whoosh", 1.6, -16.0, 0.05, "hop")
	if (_board_u < land_u) != (u < land_u) and m.has_method("land"):
		m.call("land", 0.5)
		Audio.play("clunk", 1.2, -12.0, 0.05, "hop")
	_board_u = u


## Lumi's model back on his body and the canopy shut, whatever the climb-out was doing.
func _end_climb_out() -> void:
	if _out_tw and _out_tw.is_valid():
		_out_tw.kill()
	_out_tw = null
	if is_instance_valid(_out_model):
		_out_model.transform = Transform3D.IDENTITY
		_out_model.visible = true
		_out_model.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_out_ship):
		_out_ship.set_canopy(0.0)
	_out_model = null
	_out_ship = null


func _exit_tree() -> void:
	_end_climb_out()


## A sound that belongs to a moment of a leg: played the first frame `when` holds.
func _cue(key: String, when: bool, sound: String, pitch: float, db: float) -> void:
	if when and not _cues.has(key):
		_cues[key] = true
		Audio.play(sound, pitch, db, 0.03, "hop")


## What the hands and the view feel: a little camera shake and a short rumble in the pad. Both
## follow the Shake setting and are off with Reduced motion (as Lumi's own rumble, player/patch.gd).
func _feel(cam: SphereCam, trauma: float, weak: float, strong: float, secs: float) -> void:
	if cam:
		cam.add_trauma(trauma)
	var k: float = Settings.shake_intensity
	if Settings.reduced_motion or k <= 0.0:
		return
	Input.start_joy_vibration(Settings.last_pad_device, clampf(weak * k, 0.0, 1.0), clampf(strong * k, 0.0, 1.0), secs)


## [art5] The ship is down on the pad at `xf`: the gear takes the weight, the engines stop, the pad is scorched.
func _touch_down(xf: Transform3D) -> void:
	_marked = false
	Audio.play("hydraulic", 0.8, -11.0, 0.03, "hop")  # the gear taking the weight
	Audio.play("steam", 0.7, -15.0, 0.03, "hop")      # hot engines venting as they stop
	_feel(null, 0.0, 0.45, 0.25, 0.2)
	ship.plume.power = 0.0
	ship.set_legs(1.0)
	ship.set_airborne(false, 0.9)
	if fx:
		fx.stop()
		fx.mark(xf, 1.0)


## [art5] The ground effects of a flight (built on the first one, reused after).
var fx: ShuttleFx
var _marked: bool = false
var _lift0: float = 0.0     # the lift engines' level as an out leg starts (the run-up's)
var _cues: Dictionary = {}  # the leg's sounds already played
var _out_tw: Tween          # the climb-out after a landing
var _out_model: Node3D
var _out_ship: ShipModel
var _board_u: float = 0.0     # where the last boarding pose was (hop / land fire as it passes them)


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
