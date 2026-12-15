class_name HubHop
extends Node3D
## [orbD] The rocket hop between hubs on the same globe: no scene change, and short.
## Lumi boards the ship on this hub's rocket_pad anchor. It lifts off low (CRUISE_ALT, so the
## ground under it stays detailed terrain and the far shell only shows at the horizon) and
## heads off toward the target. The view then fades out (sky-blue veil). While faded, the ship
## jumps to the far leg, the target's ground chunks settle and its site prefab is built. The view
## fades back in on the approach, and the ship lands on the target's rocket_pad; Lumi steps off
## beside it. Owner (Nov 8): keep it well under 10 s, blue sky, no high-altitude pastel map.
## Flight time includes spool, both legs in motion through the fades and landing (9.6 s plus the time the target
## takes to build behind the veil), whatever the distance, so Anvil's long hops cost the same.
## Use: var h := HubHop.new(); add_child(h); await h.hop_with(site_manager, lumi, cam, terrain, i, j)
## (or h.hop(globe, i, j) when the globe has lumi / cam / terrain / site_manager).
## [v6hubs] All timings and heights are data: data/planets.json <planet>.hub_defaults.hop (cfg()).
## Dev: --orbit-hop=N[,M] (planet/sites/orbit_sites.gd).

signal hopped(to_hub: int)
## The far shore is ready but still covered, so capture lighting can follow the ship.
signal approaching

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
const CANOPY_OPEN_S: float = 0.3
const FAN_FAIL := 0.48
const IMPACT_S := 0.38
const VEIL := Color(0.66, 0.8, 0.95)
const NIGHT_VEIL := Color("253851")
const ORBIT_VEIL := Color("405a75")  # dusk at the edge of the atmosphere
const SEAT_FOCUS := 0.67  # frame the pilot and the hull together from flare to canopy opening
const STEP_OFF := Vector3(4.5, 0.0, 3.0)

var ship: ShipModel
var flying: bool = false
var progress: float = 0.0
var _focus: SphereCam.ChaseFocus
var _veil: ColorRect
var _veil_tint := VEIL
var _destination_delay: Tween
var _destination_title: Label
## Ignore the input that confirmed travel. One guard covers the whole trip.
const SKIP_AFTER_S: float = 0.35
## Cover the gameplay HUD and location banner, but keep the rocket picker
## and pause screens accessible even when the destination is still hidden.
const COVER_LAYER := 15
var _skip_in: float = 0.0
const APPROACH_PITCH: float = -0.16
const APPROACH_DIST: float = 20.0
var _skipped: bool = false
var _divert: bool = false
var _holding_radio := false
var _hidden_hud: CanvasLayer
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
	set_process(on)
	if _skip_hint:
		_skip_hint.queue_free()
		_skip_hint = null
	if not on:
		return
	_skip_in = cfg("skip_after_s", SKIP_AFTER_S)
	_skip_hint = CanvasLayer.new()
	_skip_hint.layer = COVER_LAYER + 1
	add_child(_skip_hint)
	var l := PanelContainer.new()
	l.add_theme_stylebox_override("panel", HudReadable.pill(0.84))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(PromptLabel.new(tr("{interact}  skip"), 16, UITheme.CREAM))
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)  # clear of the subtitle bar
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -24.0
	l.offset_top = 18.0
	_skip_hint.add_child(l)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _skip_hint:
		_skip_hint.hide()


## Stay responsive across the spool / leg boundaries, even while the site
## builds under the veil. A skip never bypasses the destination build.
func _process(delta: float) -> void:
	if _skip_hint and not _skip_hint.visible:
		# The same A / Enter that chose Resume may still be pressed this frame.
		_skip_hint.show()
		return
	if _skip_in > 0.0:
		_skip_in -= delta
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("ui_accept") or DevHooks.has("hop-skip"):
		_skipped = true
		_show_skip_hint(false)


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
	set_process(false)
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


## The coil can lift the shuttle, but the first frame cannot sustain an
## orbital climb. The saved arrival record keeps the diversion a one-off.
static func first_diversion(planet: String, from_i: int, to_i: int) -> bool:
	if planet != "verdance" or from_i == to_i or HubPlan.seen(to_i) or HubPlan.woken(to_i):
		return false
	# A detour home to empty the chest must not skip the first orbit attempt.
	var launch_base := FarYard.rocket_base(planet)
	return launch_base >= 0 and HubPlan.woken(launch_base) and HubPlan.entry(planet, to_i).get("id", "") == "gantry_works"


## Handles coincident and antipodal anchors without normalizing a zero axis.
static func flight_axis(origin: Vector3, destination: Vector3) -> Vector3:
	var axis := origin.cross(destination)
	return axis.normalized() if axis.length_squared() > 1.0e-10 else SphereGrid.frame(origin).x


## Two pads on one planet can be on opposite sides of sunset. Use one
## colour through the whole cut, chosen before streaming moves the sun.
static func local_cover(sky: SkyDirector, destination: Vector3) -> Color:
	if sky == null:
		return VEIL
	var light := sky.daylight
	if sky.sun:
		var elevation := sky.sun.global_basis.z.dot(destination)
		light = minf(light, smoothstep(-0.03, 0.2, elevation))
	return NIGHT_VEIL.lerp(VEIL, light)


## The camera closes on the cockpit as the ship turns. Leave room for
## the extra fuselage behind it and the wider wing sweeping towards us.
static func extra_arm(tier: int) -> float:
	return ShipModel.front_shift(tier) + ShipModel.extent(tier).y - ShipModel.extent(1).y


func hop_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, from_i: int, to_i: int) -> bool:
	if flying or from_i == to_i:
		return false
	if sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	_end_climb_out()
	var a := sm.pad_xf(from_i)
	var dir_a := a.origin.normalized()
	var dir_b := sm.pad_xf(to_i).origin.normalized()
	var axis := flight_axis(dir_a, dir_b)
	var leg_ang := minf(cfg("leg_m", LEG_M) / terrain.R, dir_a.angle_to(dir_b) * 0.45)
	_board(a, lumi, cam)
	_veil_tint = local_cover(get_parent().get("sky_director") as SkyDirector, dir_b)
	_divert = first_diversion(sm.planet_id, from_i, to_i)
	if _divert and is_instance_valid(Subtitles.current):
		Subtitles.current.dismiss_guide("hub_fly_3")
	cam.reset_frame(axis.cross(dir_a))
	_pad_basis = a.basis.orthonormalized()
	await _spool(a, cam, lumi)
	if not _skipped:
		await _leg(dir_a, axis, 0.0, leg_ang, true, terrain, lumi, a.origin, cam)
	if _skipped:
		await _fade(1.0)
	_start_destination(HubPlan.hub_name(sm.planet_id, to_i))

	# The unloaded site's pad is only an estimate. Stream the destination
	# under cover, then solve the approach backwards from its actual anchor.
	var d_in := dir_b.rotated(axis, -leg_ang)
	lumi.global_position = terrain.ground(d_in) + d_in * cruise_alt()
	# Streaming follows the eye. Move it to the arrival side now so workers
	# can build the approach while the town is being assembled.
	_focus.global_position = lumi.global_position + d_in * 2.0
	cam.reset_frame(axis.cross(d_in))
	var g: Node = sm.globe
	if g and g.has_method("update_centres"):
		g.call("update_centres")
	var deadline := Time.get_ticks_msec() + 6000
	var hb := Hitch.t()  # what the landing frames hold (docs/qa/claude/q05.md)
	var p: SitePrefab = sm.build_hub(to_i, false, true)
	Hitch.mark("hop build_hub", hb)
	if not p.is_built:
		await p.rebuilt
	# _on_built defers the footprint pass. Its first physics tick moves
	# the rocket pad clear of walls, before it audits the other anchors.
	await get_tree().process_frame
	await get_tree().physics_frame
	await _prepare_pad(sm, to_i, maxi(0, deadline - Time.get_ticks_msec()))
	approaching.emit()
	_end_destination()
	if not _skipped:
		var b := sm.pad_xf(to_i)
		dir_b = b.origin.normalized()
		axis = flight_axis(dir_a, dir_b)
		_pad_basis = b.basis.orthonormalized()
		var exit_yaw := _arrival_turn(sm, to_i, b, axis, cam, terrain)
		await _leg(dir_b, axis, -leg_ang, 0.0, false, terrain, lumi, b.origin, cam, false, exit_yaw)
		if _skipped:
			await _fade(1.0)
	if _divert:
		# Both paths enter the same damage state before the arrival event.
		GameState.flags["rocket_frame_bent"] = true
		GameState.flags["wren_gantry"] = 1
	if GameState.flags.get("rocket_frame_bent", false):
		# An emergency hop also lands as a wreck. Refit before opening
		# the canopy, so the periodic pad refresh can't replace it mid-exit.
		ship.refit(ship.tier)
	if _divert and not _skipped and not Settings.reduced_motion:
		await _impact(sm.pad_xf(to_i), cam)
	_show_skip_hint(false)
	_step_off(sm, lumi, cam, terrain, to_i)
	print("[hop] least clearance over the town %.1f m" % clear_min)
	flying = false
	_release_radio()
	var hh := Hitch.t()
	hopped.emit(to_i)
	Hitch.mark("hop hopped signal", hh)
	if _skipped:
		_fade(0.0, true)
	else:
		clear_veil()
	return true


## Interplanet departure from hub i's pad: lift off, climb out, then the veil covers the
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
	_veil_tint = ORBIT_VEIL
	cam.reset_frame(axis.cross(dir_a))
	_pad_basis = a.basis.orthonormalized()
	await _spool(a, cam, lumi)
	if not _skipped:
		await _leg(dir_a, axis, 0.0, cfg("leg_m", LEG_M) / terrain.R, true, terrain, lumi, a.origin, cam, true)
	if _skipped:
		await _fade(1.0)
	_show_skip_hint(false)
	flying = false
	_release_radio()
	return true


## A failed world handoff still has its origin globe. Put the shuttle
## and pilot back on that pad without simulating a new arrival or visit.
func cancel_departure(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, from_i: int) -> void:
	if ship == null:
		return
	_show_skip_hint(false)
	_step_off(sm, lumi, cam, terrain, from_i, true)
	lumi.visible = true
	flying = false
	_release_radio()
	clear_veil()


## Interplanet arrival on hub i's pad (the new globe's start site): the veil lifts on a long
## approach and the ship lands; Lumi steps off beside it.
func arrive_with(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, to_i: int) -> bool:
	if flying or sm == null or lumi == null or cam == null or terrain == null:
		return false
	flying = true
	var b0: Transform3D = sm.pad_xf(to_i)
	var dir_b: Vector3 = b0.origin.normalized()
	# A planet arrival has no local departure pad fixing its bearing.
	# Come in facing the view the pilot will inherit. Approaching from
	# the north made the camera reverse in one frame on Ochre.
	var step := terrain.ground((b0 * STEP_OFF).normalized())
	var axis := dir_b.cross(_exit_heading(sm, to_i, step, cam)).normalized()
	var a0: float = -cfg("leg_m", LEG_M) / terrain.R
	var dir_a: Vector3 = dir_b.rotated(axis, a0)
	var high := ORBIT_CLIMB_M if not Settings.reduced_motion else 0.0
	_board(Transform3D(SphereGrid.frame(dir_a), terrain.ground(dir_a) + dir_a * (cruise_alt() + high)), lumi, cam, false)
	ship.set_preflight(1.0)
	_veil_tint = ORBIT_VEIL
	_veil_now(1.0)
	# Let streaming follow the ship during the approach.
	lumi.global_position = ship.global_position
	cam.reset_frame(axis.cross(dir_a))
	# Shader warmup can outlast the entire approach. Keep the ship covered
	# and the skip guard unspent until the last loading frame has faded.
	await Loader.wait_done()
	_show_skip_hint(true)
	# Even an immediate skip needs a walkable start pad on this globe.
	_start_destination(tr(PlanetCfg.name_of(sm.planet_id)))
	await _prepare_pad(sm, to_i, 0)
	_end_destination()
	approaching.emit()
	_pad_basis = b0.basis.orthonormalized()
	if not _skipped:
		await _leg(dir_b, axis, a0, 0.0, false, terrain, lumi, b0.origin, cam, true)
	if _skipped:
		await _fade(1.0)
	_show_skip_hint(false)
	_step_off(sm, lumi, cam, terrain, to_i)
	flying = false
	_release_radio()
	hopped.emit(to_i)
	if _skipped:
		_fade(0.0, true)
	else:
		clear_veil()
	return true


func _prepare_pad(sm: SiteManager, to_i: int, detail_ms: int) -> void:
	var g: Node = sm.globe
	var streamer := g.get("streamer") as SphereStreamer if g else null
	if streamer:
		await streamer.settle_landing(sm.pad_xf(to_i).origin, 0 if _skipped else detail_ms)
		# The last collider needs a physics tick before the pilot is released.
		await get_tree().physics_frame
	while not can_process():
		await get_tree().process_frame
	var h := Hitch.t()
	# Refresh even a retained pad under cover, once its floor is solid.
	sm.activate_landing(to_i)
	for hf: Node in get_tree().get_nodes_in_group("hub_frame"):
		(hf as HubFrame).switch_to(to_i)
	var yard := FarYard.of(get_parent())
	if yard and yard.is_processing():
		yard.prepare_landing(to_i)
	Hitch.mark("flight yard", h)


func _board(at: Transform3D, lumi: Patch, cam: SphereCam, skip_ready: bool = true) -> void:
	var h := Hitch.t()
	clear_veil()  # a fast return can overlap the last skipped flight's fade
	_veil_tint = VEIL
	_skipped = false
	_divert = false
	_grounded = false
	if skip_ready:
		_show_skip_hint(true)
	if not Subtitles.film_holds_toasts:
		_holding_radio = true
		Subtitles.film_hold(true)
	var hud := get_parent().get("hud") as CanvasLayer
	if hud and hud.visible:
		_hidden_hud = hud
		hud.visible = false
	progress = 0.0
	nose_dot_min = 1.0
	clear_min = INF
	ship = _take_parked()  # [v2map]
	ship.global_transform = at
	_focus = SphereCam.ChaseFocus.new()
	_focus.name = "HopFocus"
	add_child(_focus)
	_saved_cam = Vector3(cam.distance, cam.max_distance, cam.pitch)
	cam.pitch = clampf(cam.pitch, -0.5, LAUNCH_PITCH)
	_focus.global_position = at.origin + at.origin.normalized() * 2.0
	cam.target = _focus
	cam.max_distance = 40.0
	lumi.visible = false
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	Hitch.mark("flight board", h)


var _saved_cam: Vector3  # distance, maximum distance and pitch before boarding


static func _exit_heading(sm: SiteManager, i: int, at: Vector3, cam: SphereCam) -> Vector3:
	return BaseCharacter.arrival_heading(sm, i, at, -SphereGrid.frame(at.normalized()).z, cam)


# A local approach has a geographic bearing independent of the town's
# landmarks. Frame the same walk-out as _step_off, before the veil lifts.
func _arrival_turn(sm: SiteManager, i: int, pad: Transform3D, axis: Vector3, cam: SphereCam, terrain: SphereTerrain) -> float:
	cam.distance = _saved_cam.x
	cam.pitch = _saved_cam.z
	var step := terrain.ground((pad * STEP_OFF).normalized())
	var face := _exit_heading(sm, i, step, cam)
	var up := pad.origin.normalized()
	return axis.cross(up).signed_angle_to(face.slide(up).normalized(), up)


func _step_off(sm: SiteManager, lumi: Patch, cam: SphereCam, terrain: SphereTerrain, to_i: int, silent: bool = false) -> void:
	var h := Hitch.t()
	progress = 1.0
	var b: Transform3D = sm.pad_xf(to_i)
	ship.global_transform = b
	ship.set_lift(0.0)
	# A skipped approach moves the ship under cover. The last visible
	# shot still matters when skipping the bounce after contact.
	var in_view := not silent and _focus != null and _focus.settle >= 1.0 and (not _skipped or _grounded)
	var last_arm := cam.distance
	_touch_down(b, silent)
	var step := terrain.ground((b * STEP_OFF).normalized())
	cam.distance = _saved_cam.x
	cam.pitch = _saved_cam.z
	var face := _exit_heading(sm, to_i, step, cam)
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.visible = not silent
	lumi.place_on_sphere(step, face)
	if _skipped and lumi.input is PlayerInput:
		(lumi.input as PlayerInput).swallow()  # the last skip press belongs to the flight
	if in_view and lumi.input is SphereInput:
		(lumi.input as SphereInput).sample_touchdown()
	cam.target = lumi
	cam.max_distance = _saved_cam.y
	var on_foot := in_view and _walk_handoff(lumi, cam, last_arm)
	if _focus:
		_focus.queue_free()
		_focus = null
	var keep: ShipModel = ship  # parked on the pad until the next hop
	ship = null
	keep.name = "ParkedShip"
	if not silent and not _skipped and not on_foot:
		_climb_out(lumi, keep, cam)
	cam.reset_frame(face)
	var g: Node = sm.globe
	var streamer := g.get("streamer") as SphereStreamer if g else null
	if streamer:
		if g.has_method("update_centres"):
			g.call("update_centres")
		streamer.remove_centre(SphereStreamer.LANDING_CENTRE)
	for c: Node in get_children():
		if c is ShipModel and c != keep:
			c.queue_free()
	Hitch.mark("flight step-off", h)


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
	s.refit(clampi(tier, 1, 7))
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
		# The fans' exhaust cones stay in the tree at zero power. They
		# extend below the landing gear and must never block a deck.
		if mi.get_parent() is RocketPlume:
			continue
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
	# A drive can be bought and launched before the next parked-ship refresh.
	var look: int = ShipTiers.look()
	if s == null:
		s = ShipModel.new()
		add_child(s)
	s.refit(look, true)
	s.name = "HopShip"
	s.visible = true
	return s


## Show the destination only if streaming outlasts a short load. The world
## never waits for the lettering or for the glint to finish its pass.
func _start_destination(destination: String) -> void:
	_end_destination()
	if destination.is_empty() or not _veil or _veil.color.a < 1.0:
		return
	_destination_delay = _veil.create_tween().set_ignore_time_scale(true)
	_destination_delay.tween_callback(_show_destination.bind(destination)).set_delay(0.2)


func _show_destination(destination: String) -> void:
	var ink := UITheme.CREAM if _veil_tint.get_luminance() < 0.5 else Color("183650")
	var title := UITheme.label(destination, 32, ink)
	_destination_title = title
	title.add_theme_font_override("font", UITheme.face("semibold", 1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.anchor_left = 0.1
	title.anchor_right = 0.9
	title.anchor_top = 0.48
	title.anchor_bottom = 0.48
	title.grow_vertical = Control.GROW_DIRECTION_BOTH
	_veil.add_child(title)
	title.modulate.a = 0.0
	title.create_tween().set_ignore_time_scale(true).tween_property(title, "modulate:a", 1.0, 0.18)

	var line := ColorRect.new()
	line.color = Color(ink, 0.32)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.clip_contents = true
	title.add_child(line)
	line.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	line.offset_left = -84.0
	line.offset_right = 84.0
	line.offset_top = 10.0
	line.offset_bottom = 13.0
	var light := GradientTexture1D.new()
	light.gradient = Gradient.new()
	light.gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.5, 0.65, 1.0])
	var edge := Color(UITheme.GOLD, 0.0)
	light.gradient.colors = PackedColorArray([edge, UITheme.GOLD, Color("fffbe4"), UITheme.GOLD, edge])
	var glint := TextureRect.new()
	glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glint.texture = light
	glint.size = Vector2(80, 3)
	line.add_child(glint)
	glint.position.x = 44.0 if Settings.reduced_motion else -80.0
	if not Settings.reduced_motion:
		glint.create_tween().set_ignore_time_scale(true).set_loops().tween_property(glint, "position:x", 168.0, 1.6).from(-80.0)


func _end_destination() -> void:
	if _destination_delay and _destination_delay.is_valid():
		_destination_delay.kill()
	_destination_delay = null
	if _destination_title:
		_destination_title.hide()
		_destination_title.queue_free()
		_destination_title = null


## Drops the veil at once (a cinematic takes over the screen).
func clear_veil() -> void:
	_end_destination()
	if _veil:
		_veil.get_parent().queue_free()
		_veil = null


func _veil_now(a: float) -> void:
	if _veil == null:
		var cl := CanvasLayer.new()
		cl.layer = COVER_LAYER
		add_child(cl)
		_veil = ColorRect.new()
		_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_veil)
	_veil.color = Color(_veil_tint, a)


## [v10base] The basis of a ship flying nose first (+Z) along `fwd`, `up` overhead.
static func nose_along(fwd: Vector3, up: Vector3) -> Basis:
	var z: Vector3 = (fwd - up * fwd.dot(up)).normalized()
	var x: Vector3 = up.cross(z).normalized()
	return Basis(x, up, z).orthonormalized()


## How the ship stands on the pad this leg leaves from or lands on.
var _pad_basis: Basis = Basis()
## The least (nose direction . direction of travel) seen in flight: 1 = nose first, -1 = tail first (checks).
var nose_dot_min: float = 1.0
## [launch] The least clearance over what stands under the ship seen in flight, away from the
## pads (m; checks: never below zero, or it flew through something).
var clear_min: float = INF
var _probe_h: PackedFloat32Array = PackedFloat32Array()
var _probe_req: PackedFloat32Array = PackedFloat32Array()


## Continuous transitions from the exact pad elevation into level flight.
## "clearance" is the minimum altitude over the ground at this sample.
static func flight_height(k: float, outbound: bool, land_k: float, pad_alt: float, hover: float, clearance: float, cruise: float, forced: bool = false) -> float:
	if outbound:
		if k <= RISE_K:
			return lerpf(pad_alt, hover, smoothstep(0.0, RISE_K, k))
		return maxf(clearance, lerpf(hover, cruise, smoothstep(RISE_K, 0.82, k)))
	if k >= land_k:
		if forced:
			# With the lift frame giving way the pilot can't arrest the
			# descent. Start from rest, but carry velocity into the struts.
			var down := clampf((k - land_k) / maxf(0.001, 1.0 - land_k), 0.0, 1.0)
			return lerpf(hover, pad_alt, down * down * (1.8 - 0.8 * down))
		return lerpf(hover, pad_alt, smoothstep(land_k, 1.0, k))
	return maxf(clearance, lerpf(cruise, hover, smoothstep(0.15, land_k, k)))


## Additional height, nose pitch and bank during the one failed launch.
## The hull pitches down before the arc crests. Losing the right fan
## drops that wing, then the pilot catches it with a small counter-roll.
static func diversion_motion(k: float, outbound: bool, land_k: float) -> Vector3:
	if not outbound:
		var brake := smoothstep(0.05, land_k, k)
		var align := smoothstep(land_k, 1.0, k)
		return Vector3(0.0, -0.12 * (brake - align),
			-0.12 * (1.0 - align) + 0.10 * sin(PI * brake))
	var up := smoothstep(RISE_K, 0.55, k)
	var drop := smoothstep(0.55, 0.76, k)
	var recover := smoothstep(0.76, 1.0, k)
	var pitch := -0.36 * smoothstep(RISE_K, 0.43, k) + 0.61 * smoothstep(FAN_FAIL, 0.62, k)
	pitch -= 0.35 * smoothstep(0.66, 0.79, k) - 0.10 * smoothstep(0.8, 0.97, k)
	var roll := -0.38 * smoothstep(FAN_FAIL, 0.61, k) + 0.49 * smoothstep(0.61, 0.78, k)
	roll -= 0.23 * smoothstep(0.78, 0.97, k)
	return Vector3(27.0 * (up - drop) - 7.0 * (drop - recover), pitch, roll)


## A three-quarter view exposes the failed fan instead of hiding it
## behind the fuselage. Return to the heading at both ends of the veil.
static func diversion_view(k: float, outbound: bool, land_k: float) -> float:
	return smoothstep(0.13, 0.49, k) - smoothstep(0.68, 0.98, k) if outbound else 0.6 * (smoothstep(0.04, 0.35, k) - smoothstep(land_k, 0.95, k))


## One visible leg along the great circle from angle a0 to a1 (radians around `axis` from dir_a).
## The out leg ends in the air; the in leg ends on `land_at`.
## The repaired shuttle pitches up through the point at which it once
## lost lift. It descends from that height and flares before the pad.
const ORBIT_CLIMB_M := 76.0


static func orbital_motion(k: float, outbound: bool, land_k: float) -> Vector3:
	if outbound:
		var rise := clampf((k - RISE_K) / (1.0 - RISE_K), 0.0, 1.0)
		return Vector3(ORBIT_CLIMB_M * rise * rise, -0.38 * smoothstep(RISE_K, 0.78, k), 0.0)
	var entry := 1.0 - smoothstep(0.0, land_k, k)
	var flare := smoothstep(0.55 * land_k, land_k, k) - smoothstep(land_k, 1.0, k)
	return Vector3(ORBIT_CLIMB_M * entry, 0.29 * entry - 0.09 * flare, 0.0)


func _leg(dir_a: Vector3, axis: Vector3, a0: float, a1: float, outbound: bool, terrain: SphereTerrain, lumi: Node3D, land_at: Vector3,
		cam: SphereCam = null, orbital: bool = false, exit_yaw: float = 0.0) -> void:
	var t: float = 0.0
	var fade := maxf(0.0, fade_s())
	var leg_t := leg_s() + fade + (0.0 if outbound else land_s())
	var land_k: float = 1.0 - (land_s() + 0.2 * leg_s()) / leg_t  # in leg: over the pad from here on
	if cam and not outbound:
		cam.pitch = cfg("approach_pitch", APPROACH_PITCH)
		cam.distance = cfg("approach_dist_m", APPROACH_DIST)
	var dist0: float = cam.distance if cam else 0.0
	var pitch0: float = cam.pitch if cam else 0.0
	var camera_turn := 0.0
	var cockpit := _pad_basis * ShipModel.seat(ship.tier) * SEAT_FOCUS
	var close_dist := LAND_DIST + extra_arm(ship.tier)
	var descent_dist := minf(dist0, close_dist)
	var broadside := 0.0
	# Preserve the direction of travel in the opening view, then arc
	# toward the town. Reduced motion takes the exit angle under cover.
	var opening := exit_yaw if Settings.reduced_motion else clampf(exit_yaw, -PI / 3.0, PI / 3.0)
	if not orbital and not outbound:
		# A broadside camera can reach towers beside a clear flight
		# path. Follow closer, centred on the wings, then open to the
		# full span of the larger models as they turn over the pad.
		broadside = smoothstep(0.35, PI / 2.0, absf(exit_yaw))
		dist0 = lerpf(dist0, minf(dist0, 12.0), broadside)
		pitch0 = lerpf(pitch0, minf(pitch0, -0.30), broadside)
	var hard_landing := _divert and not outbound and not Settings.reduced_motion
	if hard_landing:
		# Reveal the broken fan first. Start the arc from its side
		# under the veil so the shot never has to reverse direction.
		opening = -0.35
	var handing_back := not outbound and cam != null and _saved_cam.x > 0.0
	var ground_view := 0.0
	var walk_out := Vector3.ZERO
	if handing_back:
		walk_out = terrain.ground((land_at + _pad_basis * STEP_OFF).normalized()) - land_at
	await _probe(dir_a, axis, a0, a1, terrain, lumi)
	# The probe yields a physics frame. A pause or skip there belongs
	# before the first roar and controller impulse, just like the picture.
	while not can_process() and not _skipped:
		await get_tree().process_frame
	if _skipped:
		return
	var span: float = absf(a1 - a0) * terrain.R
	var pad_alt := terrain.altitude(land_at)
	var hover := maxf(_req(0.0 if outbound else 1.0), pad_alt + HOVER_M)
	var cruise := maxf(cruise_alt(), hover)
	_lift0 = ship.lift if outbound else 0.0
	_cues.clear()
	if outbound:  # the ship leaves the pad: one burn for the whole leg, never retriggered
		Audio.play("thud", 0.6, -7.0, 0.0, "hop")
		Audio.play("roar", 1.0, -6.0, 0.03, "hop")
		_feel(cam, 0.3, 0.25, 0.6, 0.9)
	else:
		Audio.play("roar", 0.85, -11.0, 0.03, "hop")
	while true:
		if not can_process():  # the pause menu: the flight waits under it (it flew on and landed unseen)
			await get_tree().process_frame
			continue
		if _skipped:
			return
		var k: float = clampf(t / leg_t, 0.0, 1.0)
		progress = k * 0.5 + (0.0 if outbound else 0.5)
		var e: float = smoothstep(RISE_K, 1.0, k) if outbound else smoothstep(0.0, land_k, k)
		var d: Vector3 = dir_a.rotated(axis, lerpf(a0, a1, e))
		var forced := _divert and not Settings.reduced_motion
		var long_range := orbital and not Settings.reduced_motion
		var motion := diversion_motion(k, outbound, land_k) if forced else Vector3.ZERO
		if long_range:
			motion = orbital_motion(k, outbound, land_k)
		var alt := flight_height(k, outbound, land_k, pad_alt, hover, _req(e), cruise, forced)
		if not is_zero_approx(motion.x):
			alt = maxf(_req(e), alt + motion.x)
		var pos: Vector3 = terrain.ground(d) + d * alt
		if e * span > 8.0 and (outbound or (1.0 - e) * span > 8.0):  # away from the pads: the clearance kept
			clear_min = minf(clear_min, alt - _under(e))
		if not outbound and k >= 1.0:
			pos = land_at
		# The tangent remains stable even when movement per frame falls
		# below floating-point resolution during the final vertical descent.
		var fwd := axis.cross(d).normalized()
		# [v10base] Owner playtest 3 #100 ("The animation flew the ship backwords"): the ship's nose is
		# +Z (ShipModel), and looking_at points -Z down the path. nose_along leads with the nose; near
		# the pad the ship turns between how it stands parked and its heading while it hovers.
		var fly: Basis = nose_along(fwd, d)
		var turn: float = smoothstep(0.05, RISE_K + 0.05, k) if outbound else 1.0 - smoothstep(land_k, land_k + (1.0 - land_k) * 0.75, k)
		var pose := _pad_basis.slerp(fly, turn).orthonormalized()
		if forced or long_range:
			pose *= Basis(Vector3.RIGHT, motion.y) * Basis(Vector3.BACK, motion.z)
		ship.global_transform = Transform3D(pose, pos)
		if turn > 0.99:
			nose_dot_min = minf(nose_dot_min, ship.global_basis.z.normalized().dot(fwd.normalized()))
		_forward_burn(k, outbound, land_k, orbital)
		_fly_look(pos, land_at, k, outbound, land_k)
		_cue("gear", k >= (0.12 if outbound else land_k), "servo", 0.9, -13.0)
		if cam and outbound:  # the view opens out as the ship climbs away from it
			cam.distance = lerpf(dist0, maxf(dist0, CLIMB_DIST), smoothstep(0.05, 0.9, k))
		elif cam:
			cam.distance = lerpf(dist0, descent_dist, smoothstep(land_k - 0.2, land_k + 0.2, k))
		var side := diversion_view(k, outbound, land_k) if forced else 0.0
		if long_range:
			side = 0.75 * smoothstep(0.2, 0.78, k) if outbound else 0.75 * (smoothstep(0.0, 0.24, k) - smoothstep(0.4, land_k, k))
		if cam and (forced or long_range or handing_back):
			var yaw := lerp_angle(opening, exit_yaw, smoothstep(0.08, 0.94, k))
			if not hard_landing:
				yaw -= 0.58 * side
			if outbound or t > 0.0:
				cam.add_yaw(yaw - camera_turn)
			camera_turn = yaw
			cam.pitch = lerpf(pitch0, -0.25, side)
			cam.distance = lerpf(cam.distance, minf(cam.distance, 14.0), side)
		var aim := d * (2.0 - maxf(side, broadside * 1.5))
		if not outbound:
			# Settle onto the cockpit before the gear touches. The close
			# shot no longer chases a point high over the tail on descent.
			aim = aim.lerp(cockpit, smoothstep(land_k - 0.16, land_k + 0.2, k))
		if handing_back and k >= land_k - 0.1:
			# Finish the descent at play pitch, wide enough for the pilot
			# to climb out. Held movement and reduced motion go directly
			# to the ground pose, so ease toward the step instead.
			var walking := Settings.reduced_motion or (lumi is Patch and _pilot_active(lumi, cam))
			ground_view = move_toward(ground_view, 1.0 if walking else 0.0, get_process_delta_time() * 2.0)
			var walk_mix := smoothstep(0.0, 1.0, ground_view)
			var settle := smoothstep(land_k - 0.1, 0.94, k)
			var wide := maxf(_saved_cam.x, minf(close_dist, _saved_cam.y))
			_focus.settle = settle
			aim = aim.lerp(walk_out, settle * walk_mix)
			cam.distance = lerpf(cam.distance, lerpf(wide, _saved_cam.x, walk_mix), settle)
			cam.pitch = lerpf(cam.pitch, _saved_cam.z, settle)
		_focus.global_position = pos + aim
		lumi.global_position = pos
		# Both ends of the veil move with the ship. The old separate fade
		# showed an empty approach before snapping the rocket into frame.
		if outbound:
			if _divert and k >= FAN_FAIL and not _cues.has("abort"):
				_cue("abort", true, "steam", 1.2, -6.0)
				if forced:
					_vent_hull()
				_feel(cam, 0.26, 0.32, 0.26, 0.3)
				Subtitles.say(tr("Losing height. Set down at Gantry Works."), "wren")
			if _divert:
				ship.plume.power *= 1.0 - 0.95 * smoothstep(FAN_FAIL, 0.54, k) + 0.95 * smoothstep(0.63, 0.81, k)
			if t >= leg_t - fade:
				_veil_now(smoothstep(leg_t - fade, leg_t, t) if fade > 0.0 else 1.0)
		else:
			if cam and t == 0.0:
				cam.reset_frame(fwd.rotated(d, camera_turn))
			_veil_now(1.0 - smoothstep(0.0, fade, t) if fade > 0.0 else 0.0)
		if DevHooks.has("hop-shots") or shot_prefix != "":  # dev: --hop-shots=PREFIX saves the flight's key frames
			for mark: float in _marks():
				var key: String = ("%s_%02d" if DevHooks.has("hop-marks") else "%s_%d") % ["out" if outbound else "in", int(round(mark * (100.0 if DevHooks.has("hop-marks") else 10.0)))]
				if k >= mark and not _shot_done.has(key):
					_shot_done[key] = true
					await RenderingServer.frame_post_draw
					DevHooks.save_viewport("%s_%s.png" % [shot_prefix if shot_prefix != "" else DevHooks.get_s("hop-shots", "screenshots/hop"), key])
		await get_tree().process_frame
		if t >= leg_t:
			break
		if can_process():
			t = minf(leg_t, t + get_process_delta_time())


## [launch] What stands along a leg: for samples every PROBE_STEP_M from a0 to a1, the highest
## collider top (m above the ground) on the path and PROBE_SIDE_M either side (the wings).
## Then the height the ship must hold at each sample: CLEAR_M over anything under it or within
## its length behind, and over anything ahead less CLIMB_SLOPE per metre still to go, so it
## climbs early and smoothly toward a roof instead of jumping.
func _probe(dir_a: Vector3, axis: Vector3, a0: float, a1: float, terrain: SphereTerrain, lumi: Node3D) -> void:
	await get_tree().physics_frame  # a site built this frame needs its colliders in the space
	var h := Hitch.t()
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
	var step: float = span / (n - 1)
	_probe_req = PackedFloat32Array()
	_probe_req.resize(n)
	for i: int in n:
		var r: float = 0.0
		# Symmetric clearance avoids dropping abruptly off a roof's far edge.
		for j: int in n:
			var run := maxf(0.0, absf(float(j - i)) * step - 6.0)
			r = maxf(r, _probe_h[j] + CLEAR_M - CLIMB_SLOPE * run)
		_probe_req[i] = r
	Hitch.mark("flight clearance", h)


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


## The first flight lost a wing here. Now both wings fire together
## and the burn settles as the shuttle clears the horizon.
func _forward_burn(k: float, outbound: bool, land_k: float, orbital: bool) -> void:
	ship.plume.power = smoothstep(RISE_K - 0.08, RISE_K + 0.2, k) if outbound else 1.0 - smoothstep(land_k - 0.3, land_k, k)
	var boost := orbital and outbound and ship.tier >= 5 and not Settings.reduced_motion
	if boost:
		var ignition := smoothstep(FAN_FAIL, FAN_FAIL + 0.09, k)
		var reach := smoothstep(FAN_FAIL + 0.02, FAN_FAIL + 0.13, k)
		ship.set_boosters(ignition, 1.0 + 0.55 * reach - 0.17 * smoothstep(0.61, 0.78, k))
	else:
		ship.set_boosters()
	_cue("mains", outbound and k >= (FAN_FAIL if boost else RISE_K - 0.04), "whoosh", 0.6, -8.0)


## The gear folds once clear of the pad and comes down before landing.
## The lift engines blow dust along the ground near the pad.
func _fly_look(pos: Vector3, pad: Vector3, k: float, outbound: bool, land_k: float = 0.7) -> void:
	var up: Vector3 = pad.normalized()
	var alt: float = maxf((pos - pad).dot(up), 0.0)
	var off: float = (pos - pad - up * alt).length()
	# The lift engines carry the ship whenever it is slow: full from the first moment of a launch
	# and until the feet are down on a landing, eased back while the main engines push it along.
	var lift := lerpf(_lift0, 1.0, smoothstep(0.0, 0.035, k)) * (1.0 - 0.6 * smoothstep(RISE_K, RISE_K + 0.4, k)) if outbound else 0.4 + 0.6 * smoothstep(land_k - 0.3, land_k, k)
	var right := 1.0
	if _divert and not Settings.reduced_motion:
		right = 1.0 - smoothstep(FAN_FAIL, 0.56, k) + 0.38 * smoothstep(0.65, 0.77, k) if outbound else 0.38
	ship.set_lift(lift, right)
	ship.set_legs(1.0 - smoothstep(0.1, 0.32, k) if outbound else smoothstep(land_k, land_k + (1.0 - land_k) * 0.6, k))
	if alt > 0.04:
		ship.set_airborne(true)  # Only _touch_down loads the gear.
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


## A burst from the bell and a longer trail from the failed lift fan.
## Hull space keeps the wisps peeling back past the wing at full speed.
func _vent_hull() -> void:
	var bell := ship.plume.position
	var mist := QuadMesh.new()
	mist.size = Vector2(1.25, 1.25)
	mist.material = LaunchPad.vapour_material()
	for side: float in [-1.0, 1.0]:
		var vent := CPUParticles3D.new()
		vent.one_shot = true
		vent.local_coords = true
		vent.position = ship.right_fan() if side > 0.0 else Vector3(-absf(bell.x) - 0.25, bell.y + 0.2, bell.z + 0.4)
		vent.direction = Vector3(0.25, 0.45, -1.0).normalized() if side > 0.0 else Vector3(side, 0.36, -0.85).normalized()
		vent.gravity = Vector3(0, 0.8, -9.0)
		vent.spread = 12.0
		vent.initial_velocity_min = 9.0
		vent.initial_velocity_max = 13.0
		vent.amount = 22 if side > 0.0 else 10
		vent.lifetime = 0.75 if side > 0.0 else 0.4
		vent.explosiveness = 0.45
		vent.scale_amount_curve = LaunchPad._grow_curve(0.3, 1.1, 2.2)
		vent.color_ramp = LaunchPad._fade_ramp(0.8)
		vent.mesh = mist
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vent.finished.connect(vent.queue_free)
		ship.add_child(vent)
		vent.restart()


## The moment before lift-off. The lift engines run up while the ship still stands on its gear:
## the fans spin, the gear unloads, dust starts to move across the pad, and the view comes in
## low and close so the ship has sky to climb into. Skipped like a leg (E / jump).
func _spool(pad: Transform3D, cam: SphereCam, lumi: Patch = null) -> void:
	var s: float = spool_s()
	if ship == null:
		return
	if s <= 0.0:
		ship.set_preflight(1.0)
		return
	var up: Vector3 = pad.origin.normalized()
	var pitch0: float = cam.pitch
	var dist0: float = cam.distance
	var launch_dist := LAUNCH_DIST + extra_arm(ship.tier)
	_need_fx()
	_cues.clear()
	fx.tint(RocketPlume.WASH)  # the light on the pad is the flame's, not the Locker glow
	# Boarding first: the canopy lifts, Lumi glides to beside the cockpit, hops in and settles, the
	# canopy shuts over him (_board_pose). Look only (his model; the body is already out of play).
	var m: Node3D = lumi.model if lumi and is_instance_valid(lumi.model) else null
	var seat: Vector3 = lumi.to_local(ship.to_global(ShipModel.seat(ship.tier))) if m else Vector3.ZERO
	var board: bool = m != null and not Settings.reduced_motion and seat.length() < 12.0
	var kb_end: float = minf(0.72, BOARD_S / s)  # the climb in takes this share of the time on the pad
	var lift_focus := pad.origin + up * 2.0
	var board_focus := lift_focus
	if board:
		# A close play zoom cuts off the pilot's feet and the near side
		# of the cockpit. Start on the walk, then lead the ship up.
		board_focus = pad.origin.lerp(lumi.global_position, 0.33) + up * 0.5
		_focus.global_position = board_focus
		dist0 = maxf(dist0, launch_dist)
		cam.distance = dist0
		cam.snap()
		lumi.visible = true
		_board_u = 0.0
		m.process_mode = Node.PROCESS_MODE_ALWAYS  # his springs and lean run while the body is parked
		Audio.play("hydraulic", 1.3, -13.0, 0.03, "hop")
	var t: float = 0.0
	var cover := 0.0
	var fade := fade_s()
	while t < s or cover > 0.0:
		if not can_process():
			await get_tree().process_frame
			continue
		var dt := get_process_delta_time()
		t += dt
		if _skipped:
			# Run the climb and the skip fade on the same clock.
			# Resetting the model and hatch first cut Lumi out in midair.
			if board:
				cover = minf(1.0, cover + dt / fade) if fade > 0.0 else 1.0
				_veil_now(cover)
			if not board or cover >= 1.0:
				ship.set_preflight(1.0)
				_aboard(lumi, m, board)
				return
		var k: float = clampf(t / s, 0.0, 1.0)
		ship.set_preflight(k)
		var e: float = k * k * (3.0 - 2.0 * k)
		# Lumi gets in first; the fans run up as he settles, whining to lift-off.
		var f0: float = (kb_end - 0.12) if board else 0.0
		var kf: float = smoothstep(f0, 1.0, k)
		ship.set_lift(0.55 * kf * kf)
		_cue("whine", not _skipped and k >= f0, "charge", 2.2 / (s * (1.0 - f0) + 0.3), -11.0)
		fx.fly(pad.origin, pad.origin, up, 0.0, ship.lift)
		cam.pitch = lerpf(pitch0, maxf(pitch0, LAUNCH_PITCH), e)
		cam.distance = lerpf(dist0, launch_dist, e)
		_focus.global_position = board_focus.lerp(lift_focus, smoothstep(0.0, kb_end, k))
		if board:
			var kb: float = clampf(k / kb_end, 0.0, 1.0)
			_board_pose(lumi, seat, kb)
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
	_board_stack(lumi, Vector3.ZERO, 0.0)
	if ship:
		ship.set_canopy(0.0)


## Tools already act from the real step-off spot. Consult the live controls
## (including toggle scoop and the menu's input guard), not raw button state.
static func _pilot_active(lumi: Patch, cam: SphereCam) -> bool:
	if (is_instance_valid(cam) and cam.lens_view) or (lumi.sphere_motor and lumi.sphere_motor.hopping) or lumi._cubing > 0.0:
		return true
	var controls := lumi.input as PlayerInput
	return controls != null and (controls.scoop_held() or controls.get_world_move(0.0).length_squared() > 0.04)


## Arriving: the canopy lifts, Lumi rises out of the seat, hops down beside the cockpit and glides
## to where he stands, and the canopy shuts behind him (_board_pose, backwards). Look only: his body is already on the ground beside the ship with
## control back (saves, checks and the player's first step do not wait for it); only his model
## is carried from the seat, and Reduced motion leaves it out.
func _climb_out(lumi: Patch, s: ShipModel, cam: SphereCam = null) -> void:
	_end_climb_out()
	if Settings.reduced_motion or lumi == null or s == null or not is_instance_valid(lumi.model):
		return
	# A player already walking needs the ground pose on the very first
	# frame. Likewise the lens camera must never ride the canopy animation.
	if _pilot_active(lumi, cam):
		return
	var m: Node3D = lumi.model
	var seat_world := s.to_global(ShipModel.seat(s.tier))
	var seat := lumi.to_local(seat_world)
	if seat.length() > 12.0:  # not beside this ship (a skipped or odd landing): no show
		return
	_out_lumi = lumi
	_out_ship = s
	# Give control back on touchdown. Frame the cockpit rather than
	# the empty step-off point until the pilot starts to climb down.
	if cam and cam.view == "follow" and not cam.lens_view:
		var wide := maxf(cam.distance, minf(LAND_DIST + extra_arm(s.tier), cam.max_distance))
		_frame_exit(cam, s.global_position.lerp(seat_world, SEAT_FOCUS) - lumi.global_position, wide)
	_board_u = 1.0
	_board_pose(lumi, seat, 1.0, true)
	m.process_mode = Node.PROCESS_MODE_ALWAYS  # his springs and lean run while the body is parked
	Audio.play("hydraulic", 1.3, -13.0, 0.03, "hop")
	var step := lumi.global_position
	_out_tw = create_tween()
	_out_tw.tween_method(func(elapsed: float) -> void:
		if not is_instance_valid(m) or not is_instance_valid(lumi) or not is_instance_valid(s):
			_end_climb_out()
			return
		# Controls are live as soon as the canopy starts opening. Turning in
		# place can swing the seated model through the hull before a first step.
		var active := _pilot_active(lumi, cam)
		if active or lumi.global_position.distance_squared_to(step) > 0.36 or lumi.to_global(seat).distance_squared_to(seat_world) > 0.36:
			_end_climb_out(active)
			# Tweens run after the camera. Reframe before drawing the very
			# first lens frame so it never looks out from inside the canopy.
			if is_instance_valid(cam) and cam.lens_view and cam.target == lumi:
				cam.update_camera(0.0)
			return
		var k := clampf((elapsed - CANOPY_OPEN_S) / BOARD_S, 0.0, 1.0)
		_exit_camera(k)
		if elapsed < CANOPY_OPEN_S:
			s.set_canopy(sin(0.5 * PI * elapsed / CANOPY_OPEN_S))
			return
		_board_pose(lumi, seat, 1.0 - k, true)
		s.set_canopy(1.0 - smoothstep(0.55, 0.9, k)), 0.0, CANOPY_OPEN_S + BOARD_S, CANOPY_OPEN_S + BOARD_S)
	_out_tw.tween_callback(_end_climb_out)


## Controls can change during the last half-second of descent. If the
## view already left the cockpit, don't pull back to it on key release.
func _walk_handoff(lumi: Patch, cam: SphereCam, arm: float) -> bool:
	if Settings.reduced_motion or cam.view != "follow" or cam.lens_view:
		return false
	var aim := _focus.global_position
	var cockpit := ship.to_global(ShipModel.seat(ship.tier) * SEAT_FOCUS)
	if not _skipped and not _pilot_active(lumi, cam) and aim.distance_squared_to(cockpit) < 0.01:
		return false
	_follow_pilot(cam, aim - lumi.global_position, arm)
	return true


## Only the view eases. Lumi, the camera controls and the arrival radio
## are live, even if the first input came while the canopy was opening.
func _follow_pilot(cam: SphereCam, offset: Vector3, arm: float) -> void:
	if offset.length_squared() < 0.01:
		return
	_frame_exit(cam, offset, arm)
	_walk_pan = create_tween()
	_walk_pan.tween_method(_exit_camera, 0.0, 1.0, 0.5)
	_walk_pan.tween_callback(_end_climb_out)


func _frame_exit(cam: SphereCam, offset: Vector3, arm: float) -> void:
	_out_cam = cam
	_out_zoom = cam.distance
	_out_wide = arm
	_out_dist = arm
	cam.distance = arm
	_out_focus = offset
	cam.follow_focus_offset = offset


func _exit_camera(t: float) -> void:
	if not is_instance_valid(_out_cam):
		return
	if not is_equal_approx(_out_cam.distance, _out_dist):
		# A manual zoom changes the arm, not the point we are following.
		_out_zoom = _out_cam.distance
		_out_wide = _out_zoom
	# Track the walk across the pad without bobbing during the hop.
	_out_cam.follow_focus_offset = _out_focus * (1.0 - smoothstep(0.12, 0.92, t))
	_out_dist = lerpf(_out_wide, _out_zoom, smoothstep(0.18, 1.0, t))
	_out_cam.distance = _out_dist


## Lumi on his way between where he stands (u = 0) and the seat (u = 1), in his body's frame:
## glide to beside the cockpit facing where he goes, crouch, hop in, squash, settle. The hop and
## the landing fire as u passes them in either direction.
func _board_pose(lumi: Patch, seat: Vector3, u: float, exiting: bool = false) -> void:
	var m: Node3D = lumi.model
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
	if exiting:
		face = -face
	var yaw: float = atan2(-face.x, -face.z) if face.length() > 0.01 else 0.0
	# Turn from how he stood at the start (and back to it at the end of a climb-out).
	yaw = lerp_angle(0.0, yaw, smoothstep(0.0, 0.12, u))
	m.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	if m.has_method("set_motion") and u < 0.55:
		var spd: float = (side.length() / (0.55 * BOARD_S)) * sin(PI * u / 0.55)
		m.call("set_motion", spd, spd / 3.0, Vector2(0.0, -spd * 2.0), get_process_delta_time())
	var hop_u: float = 0.9 if exiting else 0.6
	var land_u: float = 0.6 if exiting else 0.9
	if (_board_u < hop_u) != (u < hop_u) and m.has_method("hop"):
		m.call("hop", 0.8)
		if not _skipped:
			Audio.play("whoosh", 1.6, -16.0, 0.05, "hop")
	if (_board_u < land_u) != (u < land_u) and m.has_method("land"):
		m.call("land", 0.5)
		if not _skipped:
			Audio.play("clunk", 1.2, -12.0, 0.05, "hop")
	_board_stack(lumi, seat, u)
	_board_u = u


## Boarding moves the model while the body and its rack stay on the pad.
## Carry the stack up to the open hatch, lower it before Lumi jumps and
## reverse the motion on exit. The bales never leave the player's stack.
static func _board_stack(lumi: Patch, seat: Vector3, u: float) -> void:
	var rack := lumi._stack_root
	if not is_instance_valid(rack) or not rack.is_inside_tree():
		return
	rack.visible = u < 0.62
	if not rack.visible or lumi.carried.is_empty():
		return
	lumi._seat_stack()
	if u > 0.26:
		var hatch := seat + Vector3.UP * 0.75
		rack.position = rack.position.lerp(hatch, smoothstep(0.26, 0.50, u))
		var stowed := seat.y - lumi._stack_height(lumi.carried.size())
		rack.position.y = lerpf(rack.position.y, stowed, smoothstep(0.48, 0.62, u))


## Lumi's model back on his body and the canopy shut, whatever the climb-out was doing.
func _end_climb_out(active: bool = false) -> void:
	var cam := _out_cam
	var follow := active and is_instance_valid(cam) and cam.view == "follow" and not cam.lens_view and not Settings.reduced_motion
	var offset := cam.follow_focus_offset if follow else Vector3.ZERO
	var arm := cam.distance if follow else 0.0
	_exit_camera(1.0)
	_out_cam = null
	if _out_tw and _out_tw.is_valid():
		_out_tw.kill()
	_out_tw = null
	if _walk_pan and _walk_pan.is_valid():
		_walk_pan.kill()
	_walk_pan = null
	if is_instance_valid(_out_lumi) and is_instance_valid(_out_lumi.model):
		_out_lumi.model.transform = Transform3D.IDENTITY
		_out_lumi.model.visible = true
		_out_lumi.model.process_mode = Node.PROCESS_MODE_INHERIT
		_board_stack(_out_lumi, Vector3.ZERO, 0.0)
	if is_instance_valid(_out_ship):
		_out_ship.set_canopy(0.0)
	_out_lumi = null
	_out_ship = null
	if follow:
		_follow_pilot(cam, offset, arm)


func _release_radio() -> void:
	if is_instance_valid(_hidden_hud):
		_hidden_hud.visible = true
	_hidden_hud = null
	if _holding_radio:
		Subtitles.film_hold(false)
		_holding_radio = false


func _exit_tree() -> void:
	_release_radio()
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


## The uneven gear briefly rolls the hull onto its bad side, then
## rebounds once. Dampen to the exact pad transform before handing back.
static func impact_pose(pad: Transform3D, u: float) -> Transform3D:
	var t := clampf(u, 0.0, 1.0)
	var wave := sin(TAU * t) * (1.0 - t)
	var bounce := sin(PI * t) * (1.0 - t) * 0.29
	var tilt := Basis(Vector3.BACK, -0.085 * wave) * Basis(Vector3.RIGHT, 0.038 * wave)
	return Transform3D(pad.basis * tilt, pad.origin + pad.basis.y * bounce)


func _impact(pad: Transform3D, cam: SphereCam) -> void:
	_touch_down(pad, false, cam)
	var elapsed := 0.0
	while elapsed < IMPACT_S and not _skipped:
		if can_process():
			ship.global_transform = impact_pose(pad, elapsed / IMPACT_S)
			elapsed += get_process_delta_time()
		await get_tree().process_frame
	ship.global_transform = pad


var _grounded := false


## Initial contact and the step off share this guard. A skip or a quick
## handoff must never kick the dust, sound or gear spring a second time.
func _touch_down(xf: Transform3D, silent: bool = false, cam: SphereCam = null) -> void:
	if _grounded:
		return
	_grounded = true
	_marked = false
	var hard := _divert and not _skipped and not Settings.reduced_motion
	if not silent:
		Audio.play("thud", 0.72 if hard else 1.0, -6.0)
		Audio.play("hydraulic", 0.8, -11.0, 0.03, "hop")  # the gear taking the weight
		Audio.play("steam", 0.7, -15.0, 0.03, "hop")      # hot engines venting as they stop
		if hard:
			Audio.play("clunk", 0.84, -10.0, 0.03, "hop")
			_feel(cam, 0.42, 0.55, 0.48, 0.26)
		else:
			_feel(null, 0.0, 0.45, 0.25, 0.2)
	ship.plume.power = 0.0
	ship.set_preflight(0.0)
	ship.set_boosters()
	ship.set_lift(0.0)
	ship.set_legs(1.0)
	ship.set_airborne(false, 1.45 if hard else 0.9)
	if fx:
		fx.stop()
		if not silent:
			fx.mark(xf, 1.0)


## [art5] The ground effects of a flight (built on the first one, reused after).
var fx: ShuttleFx
var _marked: bool = false
var _lift0: float = 0.0     # the lift engines' level as an out leg starts (the run-up's)
var _cues: Dictionary = {}  # the leg's sounds already played
var _out_tw: Tween          # the climb-out after a landing
var _walk_pan: Tween        # a walk or skip at touchdown, camera only
var _out_lumi: Patch
var _out_ship: ShipModel
var _out_cam: SphereCam
var _out_zoom: float
var _out_wide: float
var _out_focus: Vector3
var _out_dist: float
var _board_u: float = 0.0     # where the last boarding pose was (hop / land fire as it passes them)


## Sky-blue veil over the screen (a = 0 clear, 1 covered).
func _fade(to: float, free_after: bool = false) -> void:
	if _veil == null:
		_veil_now(0.0)
	var cover := _veil
	# A skip requested while the landing pad streams is already under full cover.
	if not is_equal_approx(cover.color.a, to):
		var tw := create_tween()
		tw.tween_property(cover, "color:a", to, fade_s())
		await tw.finished
	if free_after and cover == _veil:
		clear_veil()
