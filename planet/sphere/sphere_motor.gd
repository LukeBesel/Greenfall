class_name SphereMotor
extends RefCounted
## [smove] Hover movement for a CharacterBody3D on a planet (Lumi; usable by Patch.gd directly).
## - Gravity toward the planet centre, body up = local radial up, a re-orthonormalised basis built
##   from (up, forward) every step: no Euler angles, no latitude, fine at the poles.
## - Hover: the body rides `ride_height` above the ground on a critically damped spring (the
##   collision shape is lifted so it only touches walls and props, never the floor). Ground =
##   max(analytic SphereSurface height, a physics ray against mask 1), so props and terrain meshes
##   lift him too. Jumping switches to ballistic flight until he lands back on the spring.
## - Boost: a hover-boost for fast travel that ramps speed up to `boost_mult` and lifts him a bit.
## - Slopes: uphill is a little slower, slopes above `max_slope` push him back down.
## Horizontal tuning is Patch's (ACCEL 16, DECEL 22, TURN_RATE 9, GRAVITY 20, speed 4.6).
##
## Use: motor.step(body, wish, delta, boost, jump) once per physics frame, `wish` = desired
## world-space move (any vector, projected to the tangent plane, length 0..1).

signal landed(impact: float)
signal jumped

var surface: SphereSurface
var accel: float = 16.0
var decel: float = 22.0
var turn_rate: float = 9.0
var gravity: float = 20.0
var speed: float = 4.6
## [g9] A little mass. ease_rate (1/s): near the speed he is asked for, the push fades with what is
## left of the gap (gap x ease_rate, never under ease_floor m/s2), so he eases onto his top speed
## and settles to a stop instead of hitting both like a switch; far from it accel / decel rule as
## before. 0 = plain ramps (robots, the walker demo). turn_max (rad/s): the fastest his body turns
## to face the way he goes (0 = no cap: an about-face snapped 99 degrees round in 0.1 s).
var ease_rate: float = 0.0
var ease_floor: float = 1.5
var turn_max: float = 0.0
## Boosted top speed = speed * boost_mult; boost_ramp = seconds to reach it from walking.
var boost_mult: float = 4.0
## [orbD] Vehicle multiplier on the walking top speed (the hover-sled sets it; Patch keeps
## setting `speed` from its stat every frame).
var speed_mult: float = 1.0
## What the wind adds to the speed he asks for, m/s in the world. Only while he walks: standing he stays put.
var wind: Vector3 = Vector3.ZERO
var boost_ramp: float = 0.8
var boost_lift: float = 0.35
var jump_speed: float = 6.5
var air_control: float = 0.35
## [v11jump] The hop (Patch sets these from data/patch.json "jump"; the defaults keep the plain jump).
## gravity_up / gravity_down: the pull while rising / falling in the air (0 = `gravity`): a quick
## rise and a quicker fall read as a snappy hop. jump_cut_speed: letting go of the button while he
## still rises faster than this drops him to it (a tap is a small hop, a hold the full one; 0 = no
## cut). coyote_s: he can still hop this long after gliding off an edge. jump_buffer_s: a press this
## long before he lands still hops on landing. jump_hold: the button is down (the caller sets it).
var gravity_up: float = 0.0
var gravity_down: float = 0.0
var jump_cut_speed: float = 0.0
var coyote_s: float = 0.0
var jump_buffer_s: float = 0.0
var jump_hold: bool = true
## Gliding (the yard game Beetle Bop unlocks it): a second press in the air, held, lets him sink at this speed
## (m/s; 0 = he can't). Just before he lands the press is for the next hop, as without it.
## It never lifts him, so it opens no place a hop does not reach.
var glide_sink: float = 0.0
var gliding: bool = false
## [v11jump] False = no hop starts (the caller's rules: pressing a bale, a film, the sled).
var can_jump: bool = true
## [v11jump] True from a hop's take-off to its landing (not while falling off a ledge).
var hopping: bool = false
## [v11jump] How high the last hop rose above its take-off point (m), and its seconds in the air.
var hop_peak: float = 0.0
var hop_time: float = 0.0
## [v11jump] Junk heaps (PhysLayers.MOUND) stay walls however high he is: he cannot hop onto or
## over a heap (playtest 2: standing in a heap and vacuuming the whole pile was "OP").
var mound_mask: int = 0
## [v11jump] On: higher than a hop above what is under him, he does not pass over anything a hop
## from down there could not clear (see _air_walls). Off = plain flight (the walker demo).
var wall_from_above: bool = false
var ride_height: float = 0.0
var spring_k: float = 160.0
var max_slope: float = deg_to_rad(42.0)
## Ray-sample the physics ground too (needs a physics space). Off = analytic surface only.
var use_ray: bool = true
var ray_mask: int = 1
## [v6feel] Where the ground ray starts above the body's base (lower = it never finds an awning).
var ray_top: float = 1.2
## [v6feel] Level slide (Lumi): walls, heaps and props all act as upright walls, so he slides round
## them on the level instead of riding up a heap's side and jittering; contacts are kept in `hits`.
## Off = CharacterBody3D.move_and_slide in 3D (the walker demo).
var flat_slide: bool = false
## [v6feel] With flat_slide: solid things up to this high (kerbs, low planters, steps) are hovered
## over with a quick lift instead of stopping him. Junk heaps (PhysLayers.MOUND) and bales never are.
var max_step: float = 0.45
var step_mask: int = 1
## [v6feel] With flat_slide: the share of his speed kept while rounding a prop he clipped nearly
## head-on (0 = plain slide, which lost nearly all of it).
var round_keep: float = 0.6
var hits: Array[KinematicCollision3D] = []
var _climb: float = 0.0   # extra ride height while crossing a low obstacle
var _climb_t: float = 0.0
var _under: float = 0.0

var fwd := Vector3.FORWARD
var hv := Vector3.ZERO  # tangent velocity
var vv: float = 0.0     # radial velocity
var grounded: bool = true
var boost_t: float = 0.0
var distance: float = 0.0
var ground_normal := Vector3.UP
var altitude: float = 0.0
var _last_up := Vector3.ZERO
var _jump_lock: float = 0.0
var _buffer: float = 0.0
var _coyote: float = 0.0
var _hop_from: float = 0.0   # analytic altitude at take-off
var _perch: float = 0.0      # [v11jump] extra ride height while he rests on a body the ground ray does not see (a bale)
var _wall_q: PhysicsShapeQueryParameters3D
var _retry_floor := false
## [O059] Longest single integration step (s); 0 = none. A longer delta (Engine.time_scale above 1:
## the --time-scale=4 / 8 autoplay, soaks and walk tools) is split into equal substeps, so the hop,
## the hover spring and the slide integrate as at the rate they were tuned at. One call at 1x.
var max_dt: float = 0.0
var _keep_top: float = 0.0  # [O230] place(keep_height): look for a floor from this high (0: FLOOR_UP_M)


func _init(p_surface: SphereSurface = null) -> void:
	surface = p_surface if p_surface else SphereSurface.new()


func up(body: Node3D) -> Vector3:
	return surface.up_at(body.global_position)


## Places the body on the ground under `pos`, facing `facing` (projected to the tangent plane).
## keep_height [O230]: `pos` is where he stood (a save): a floor up to that height (a raised deck
## more than FLOOR_UP_M over the ground, like the repaired Wend Bridge) is stood on, not passed under.
func place(body: CharacterBody3D, pos: Vector3, facing: Vector3, keep_height: bool = false) -> void:
	var u: Vector3 = surface.up_at(pos)
	_keep_top = maxf(0.0, (pos - surface.ground(u)).dot(u) - ride_height + 0.6) if keep_height else 0.0
	body.global_position = surface.ground(u) + u * ride_height
	fwd = SphereMath.tangent_dir(facing, u, fwd)
	_last_up = u
	hv = Vector3.ZERO
	vv = 0.0
	altitude = ride_height
	ground_normal = u
	grounded = true
	hopping = false
	gliding = false
	_climb = 0.0
	_climb_t = 0.0
	_jump_lock = 0.0
	_perch = 0.0
	_buffer = 0.0
	body.velocity = Vector3.ZERO
	body.up_direction = u
	body.global_basis = SphereMath.basis_from_up_fwd(u, fwd)
	# A rocket hands control back immediately. Continue can place Lumi before
	# the far hub exists, so check once more before the first playable tick.
	_retry_floor = flat_slide and use_ray and (ray_mask & PhysLayers.WORLD) != 0 and not _stand_on_floor(body, u)


## A berth can cover the analytic terrain. Match the site's floor limit only
## at placement. The normal hover ray stays short while walking under cover.
func _stand_on_floor(body: CharacterBody3D, u: Vector3) -> bool:
	if not body.is_inside_tree():
		return false
	var space := body.get_world_3d().direct_space_state
	if space == null:
		return false
	var foot := surface.ground(u)
	var keep: bool = _keep_top > SiteReach.FLOOR_UP_M
	var ray := PhysicsRayQueryParameters3D.create(foot + u * (_keep_top if keep else SiteReach.FLOOR_UP_M), foot, PhysLayers.WORLD, [body.get_rid()])
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or not hit["collider"] is StaticBody3D or (hit["normal"] as Vector3).dot(u) < cos(max_slope):
		return false
	var lift := ((hit["position"] as Vector3) - foot).dot(u)
	if lift <= 0.002:
		return false
	# A saved spot on a slope: the ray meets it under his middle, but his foot's edge rests higher up,
	# so he found no room there and woke inside the bank or the prop he had stood on.
	for up_m: float in ([0.0, 0.05, 0.1, 0.15, 0.2, 0.25, 0.3] if _keep_top > 0.0 else [0.0]):
		if _fits_on(body, space, foot + u * (lift + up_m + ride_height), hit["rid"], lift > ray_top and not keep):
			body.global_position = foot + u * (lift + up_m + ride_height)
			ground_normal = hit["normal"]
			return true
	return false


## Room for his shapes at `target`; `roof`: and not already under the slab `floor_rid`.
func _fits_on(body: CharacterBody3D, space: PhysicsDirectSpaceState3D, target: Vector3, floor_rid: RID, roof: bool) -> bool:
	for child: Node in body.get_children():
		var cs := child as CollisionShape3D
		if cs == null or cs.disabled or cs.shape == null:
			continue
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = cs.shape
		probe.collision_mask = body.collision_mask
		probe.exclude = [body.get_rid()]
		probe.transform = cs.global_transform.translated(target - body.global_position)
		if not space.intersect_shape(probe, 1).is_empty():
			return false  # no room to stand here
		if roof:
			# If he already fits below a high slab it is a roof, not a floor. (Not for a saved spot:
			# he stood on it, at that height.)
			probe.transform = cs.global_transform
			if not space.intersect_shape(probe, 8).any(func(h: Dictionary) -> bool: return h["rid"] == floor_rid):
				return false
	return true


func face(body: Node3D, facing: Vector3) -> void:
	var u: Vector3 = up(body)
	fwd = SphereMath.tangent_dir(facing, u, fwd)
	body.global_basis = SphereMath.basis_from_up_fwd(u, fwd)


func speed_ratio() -> float:
	return hv.length() / maxf(speed, 0.01)


## Trash (Lucas, 23 Dec 2026: "make sure you cant walk through trash. If you jump on it you can walk
## on it"). From the ground the side of a heap or of a big piece stops him. A hop that meets it takes
## him up onto it where its top is within a step of him (JUNK_HOP_S from take-off, so a hop on the
## spot is enough), and while he is on it (on_junk) he walks on over what lies higher, as over kerbs.
const JUNK_HOP_S: float = 0.7
var on_junk: bool = false
var _junk_t: float = 0.0


## [perf] How high the body stood over the planet's own ground when sample_ground last looked. The
## rest of the same step asks for it up to three times more, from the same spot.
var _own_alt: float = 0.0


## Ground under the body: [altitude above it, normal].
func sample_ground(body: CharacterBody3D, u: Vector3) -> Array:
	var p: Vector3 = body.global_position
	var alt: float = surface.altitude(p)
	_own_alt = alt
	var n := Vector3.ZERO
	var from_ray: bool = false  # [perf] the planet's own normal (three heights) only where the ray's is not used
	var was_on: bool = on_junk
	on_junk = false
	if use_ray and body.is_inside_tree():
		var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
		if space:
			var q := PhysicsRayQueryParameters3D.create(p + u * ray_top, p - u * 3.0, ray_mask, [body.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var a2: float = (p - (hit["position"] as Vector3)).dot(u)
				if a2 < alt:
					alt = a2
					n = hit["normal"]
					from_ray = true
					var co: CollisionObject3D = hit["collider"] as CollisionObject3D
					# By a hop or a fall only: a low edge that passes under him on foot is no way up.
					on_junk = co != null and co.collision_layer & PhysLayers.MOUND != 0 and (was_on or _junk_t > 0.0 or vv < -2.0)
	return [alt, n if from_ray else surface.ground_normal(u)]


func step(body: CharacterBody3D, wish: Vector3, delta: float, boost: bool = false, jump: bool = false) -> void:
	if max_dt <= 0.0 or delta <= max_dt * 1.001:
		_step(body, wish, delta, boost, jump)
		return
	var n: int = ceili(delta / max_dt - 0.001)
	var all_hits: Array[KinematicCollision3D] = []
	for i: int in n:
		_step(body, wish, delta / float(n), boost, jump and i == 0)
		all_hits.append_array(hits)
	hits = all_hits


func _step(body: CharacterBody3D, wish: Vector3, delta: float, boost: bool, jump: bool) -> void:
	if _retry_floor:
		_retry_floor = false
		_stand_on_floor(body, up(body))
	_keep_top = 0.0
	var p0: Vector3 = body.global_position
	var u: Vector3 = surface.up_at(p0)
	if _last_up == Vector3.ZERO:
		_last_up = u
	# Carry the heading and velocity into this point's tangent plane (parallel transport).
	fwd = SphereMath.tangent_dir(SphereMath.transport_vec(fwd, _last_up, u), u, fwd)
	hv = SphereMath.tangent(SphereMath.transport_vec(hv, _last_up, u), u)
	_last_up = u
	body.up_direction = u
	var g: Array = sample_ground(body, u)
	altitude = g[0]
	ground_normal = SphereMath.slerp_safe(ground_normal, g[1], SphereMath.damp(12.0, delta)) if ground_normal.dot(g[1]) > -0.5 else g[1]
	_jump_lock = maxf(0.0, _jump_lock - delta)
	_junk_t = maxf(0.0, _junk_t - delta)
	# --- Horizontal -------------------------------------------------------------------------
	var w: Vector3 = SphereMath.tangent(wish, u).limit_length(1.0)
	boost_t = move_toward(boost_t, 1.0 if boost and w.length() > 0.1 else 0.0, delta / maxf(boost_ramp, 0.01) * (1.0 if boost else 2.0))
	var ease_b: float = boost_t * boost_t * (3.0 - 2.0 * boost_t)
	var top: float = speed * speed_mult * lerpf(1.0, boost_mult, ease_b)  # [orbD] speed_mult
	var target: Vector3 = w * top
	if grounded and w.length() > 0.1:
		target += SphereMath.tangent(wind, u)
	# Slopes: the tangent part of the ground normal points downhill.
	var down: Vector3 = SphereMath.tangent(ground_normal, u)
	var steep: float = down.length()  # sin(slope)
	if steep > 0.01 and grounded:
		var dd: Vector3 = down / steep
		var up_amt: float = -target.dot(dd)
		if up_amt > 0.0:
			var slope: float = asin(clampf(steep, 0.0, 1.0))
			if slope > max_slope:
				target += dd * up_amt  # no climbing walls
				hv += dd * gravity * steep * delta
			else:
				target *= 1.0 - 0.35 * steep
	var accelerating := target.length_squared() > hv.length_squared()
	var rate: float = accel if accelerating else decel
	if ease_b > 0.0 and accelerating:
		# Keep the normal launch and braking response until we reach walking
		# speed in the requested direction. The gentler ramp is for extra speed.
		var walk := w * (speed * speed_mult)
		if hv.dot(walk) < walk.length_squared():
			rate = accel if walk.length_squared() > hv.length_squared() else decel
		elif ease_b > 0.01:
			rate = accel * 0.6
		if ease_b > 0.01:
			rate = maxf(rate, (top - speed) / maxf(boost_ramp, 0.01))
	if not grounded:
		rate *= air_control
	if ease_rate > 0.0:  # [g9]
		rate = minf(rate, maxf((target - hv).length() * ease_rate, ease_floor))
	hv = hv.move_toward(target, rate * delta)
	# --- Vertical ---------------------------------------------------------------------------
	var ride: float = ride_height + boost_lift * ease_b
	if flat_slide:  # [v6feel] crossing a kerb: hold the lift a moment, then let it go
		_climb_t = maxf(0.0, _climb_t - delta)
		if _climb_t <= 0.0:
			_climb = move_toward(_climb, 0.0, delta * 2.0)
		_under = maxf(0.0, _own_alt - altitude)  # what he is over already (a kerb's top)
		ride = maxf(ride, _climb - _under)
	# [v11jump] Resting on something the ground ray does not see (a bale, a robot's back): hold that
	# height while it is still under him, else let go (he drops like off any ledge).
	if _perch > 0.0:
		if not grounded or not body.test_move(body.global_transform, -u * 0.12):
			_perch = 0.0
		else:
			ride = maxf(ride, altitude)
	# [v11jump] A press is remembered for jump_buffer_s, the ground for coyote_s.
	if jump:
		_buffer = maxf(jump_buffer_s, delta * 1.5)
	if not can_jump:
		_buffer = 0.0
	if jump and glide_sink > 0.0 and can_jump and not grounded and _coyote <= 0.0:
		gliding = not _lands_soon(altitude - ride)
		if gliding:
			_buffer = 0.0  # this press was for the glide
	gliding = gliding and jump_hold and can_jump and not grounded and glide_sink > 0.0
	if grounded:
		_coyote = coyote_s
	var hop_now: bool = _buffer > 0.0 and can_jump and _jump_lock <= 0.0 and (grounded or _coyote > 0.0)
	_buffer = maxf(0.0, _buffer - delta)
	if not grounded:
		_coyote = maxf(0.0, _coyote - delta)
	if hop_now:
		# The top of a hop is jump height above what he stands on, also when something has lifted
		# him already (the boost's lift, the kick over a kerb): take that lift off the push.
		# (Not on a bale: he hops off it as off the ground. _air_walls keeps bales from being a stair.)
		var up0: float = maxf(0.0, altitude - ride_height) if grounded and _perch <= 0.0 else 0.0
		var g_r: float = gravity_up if gravity_up > 0.0 else gravity
		vv = sqrt(maxf(jump_speed * jump_speed - 2.0 * g_r * up0, jump_speed * jump_speed * 0.1))
		grounded = false
		hopping = true
		hop_peak = 0.0
		hop_time = 0.0
		_hop_from = _own_alt
		_perch = 0.0
		_buffer = 0.0
		_coyote = 0.0
		_jump_lock = 0.12
		_junk_t = JUNK_HOP_S
		jumped.emit()
	elif grounded:
		var c: float = 2.0 * sqrt(spring_k)
		vv += (spring_k * (ride - altitude) - c * vv) * delta
		vv = clampf(vv, -8.0, 8.0)
		if _climb_t > 0.0 and altitude < ride - 0.02:  # [v6feel] a quick thruster kick over the kerb
			vv = maxf(vv, minf(3.5, (ride - altitude) * 16.0))
		if altitude > ride + 0.6:  # ground dropped away (ledge): fall
			grounded = false
	if not grounded:
		if hopping:
			hop_time += delta
			hop_peak = maxf(hop_peak, _own_alt - _hop_from)
			if jump_cut_speed > 0.0 and not jump_hold and vv > jump_cut_speed:
				vv = jump_cut_speed  # the button was let go: a small hop
		var g_air: float = gravity
		if vv > 0.0 and gravity_up > 0.0:
			g_air = gravity_up
		elif vv <= 0.0 and gravity_down > 0.0:
			g_air = gravity_down
		vv -= g_air * delta
		if gliding:
			vv = maxf(vv, -glide_sink)
		if altitude <= ride + 0.02 and vv <= 0.0 and _jump_lock <= 0.0:
			grounded = true
			hopping = false
			landed.emit(-vv)
			vv = 0.0
	body.velocity = hv + u * vv
	if flat_slide:
		_level_slide(body, u, delta)
	else:
		# [v6feel] move_and_slide moves by the engine's own frame delta, not ours: scale the
		# velocity so a manual step(delta) (tests, a fixed-step caller) moves by `delta`.
		var ed: float = body.get_physics_process_delta_time() if Engine.is_in_physics_frame() else body.get_process_delta_time()
		var k: float = delta / ed if ed > 1e-6 else 1.0
		body.velocity *= k
		body.move_and_slide()
		body.velocity /= k
	# --- After the move ---------------------------------------------------------------------
	var p1: Vector3 = body.global_position
	var u1: Vector3 = surface.up_at(p1)
	var alt1: float = surface.altitude(p1)
	if alt1 < ride_height - 0.05:  # never sink into the ground
		body.global_position = p1 + u1 * (ride_height - alt1)
		if vv < 0.0:
			vv = 0.0
	# [orbD] Held up by a body the ground ray doesn't see (a junk mound, a prop on its own layer):
	# land on it. Without this he hung there "falling" forever, vv grew without bound and the
	# slide ate all his tangent speed, wedged between a mound and a prop.
	var real_v: Vector3 = (p1 - p0) / maxf(delta, 1e-5)  # [v6feel] our delta, either path
	if not grounded and vv < -2.0 and real_v.dot(u1) > vv * 0.3:
		grounded = true
		hopping = false
		# [v11jump] On a bale or a crate's edge he stays at this height (see the top of the vertical
		# part) instead of falling again every few frames. Not at a junk heap's foot: that is the ground.
		var kc := KinematicCollision3D.new()
		if body.test_move(body.global_transform, -u1 * 0.12, kc):
			var under: Object = kc.get_collider()
			if not (under is CollisionObject3D and ((under as CollisionObject3D).collision_layer & PhysLayers.MOUND) != 0):
				_perch = 1.0
		landed.emit(-vv)
		vv = 0.0
	vv = clampf(vv, -40.0, 40.0)
	# Walls: keep only the tangent velocity the slide left us.
	var real: Vector3 = SphereMath.tangent(real_v, u1)
	if flat_slide:
		pass  # _level_slide already took the blocked part out of hv
	elif real.length() < hv.length() - 0.01 and body.get_slide_collision_count() > 0:
		hv = SphereMath.tangent(SphereMath.transport_vec(hv, u, u1), u1).limit_length(real.length())
	var hs: float = hv.length()
	# Close to a pile, even a full stick with three bales can move slower
	# than 0.3 m/s. Let deliberate steering turn the scoop at that pace.
	# Once the stick is released, ignore the usual small residual drift.
	if hs > 0.3 or (w.length_squared() > 0.01 and hs > top * 0.1):
		var hd: Vector3 = hv / hs
		var f: Vector3 = SphereMath.tangent_dir(SphereMath.transport_vec(fwd, u, u1), u1, fwd)
		var hd1: Vector3 = SphereMath.tangent_dir(SphereMath.transport_vec(hd, u, u1), u1, f)
		if f.dot(hd1) < -0.98:
			f = (f + SphereMath.any_perpendicular(u1) * 0.05).normalized()
		var k_turn: float = SphereMath.damp(turn_rate, delta)
		var ang: float = f.angle_to(hd1)
		if turn_max > 0.0 and ang * k_turn > turn_max * delta:  # [g9] a body with weight does not whip round
			k_turn = turn_max * delta / ang
		fwd = SphereMath.tangent_dir(SphereMath.slerp_safe(f, hd1, k_turn), u1, f)
	else:
		fwd = SphereMath.tangent_dir(SphereMath.transport_vec(fwd, u, u1), u1, fwd)
	hv = SphereMath.tangent(SphereMath.transport_vec(hv, u, u1), u1)
	_last_up = u1
	body.up_direction = u1
	body.global_basis = SphereMath.basis_from_up_fwd(u1, fwd)
	distance += surface.arc_dist(p0, body.global_position)


## [v6feel] The move for flat_slide: along the ground first, sliding on each contact's level normal
## (up to 4 contacts a tick), then up or down. A low obstacle ahead starts a climb instead.
func _level_slide(body: CharacterBody3D, u: Vector3, delta: float) -> void:
	hits.clear()
	if not PhysicsServer3D.body_get_space(body.get_rid()).is_valid():  # [v7play] out of every space for a frame (a rocket hop): no test motion
		return
	var motion: Vector3 = hv * delta
	if mound_mask != 0 or wall_from_above:
		motion = _air_walls(body, u, motion)
	for i: int in 4:
		if motion.length_squared() < 1e-10:
			break
		var col: KinematicCollision3D = body.move_and_collide(motion, false, 0.001, true)
		if col == null:
			break
		hits.append(col)
		var n3: Vector3 = col.get_normal()
		var n: Vector3 = SphereMath.tangent(n3, u)
		if _can_climb(body, col, u, n):
			break  # he keeps his speed and goes on as soon as the lift clears it
		if _onto_junk(body, col, u, n):
			break
		if n.length() < 0.15:  # the top or underside of something: nothing to slide on
			if n3.dot(u) > 0.0 and grounded:  # [v11jump] not in the air: a hop that clips a fence's top is not carried over it
				_climb = maxf(_climb, altitude + _under + 0.06)
				_climb_t = 0.2
			break
		n = n.normalized()
		# [v6feel] His body is round: on its side the true contact normal points from the contact
		# to his axis. The engine gives a box post's face normal for a hit on its edge, which squares
		# him up against a thin post he only clipped (he stalled a second on near dead-on pushes).
		var radial: Vector3 = SphereMath.tangent(body.global_position - col.get_position(), u)
		if radial.length() > 0.3 and radial.normalized().dot(n) > 0.2:
			n = radial.normalized()
		motion = SphereMath.tangent(col.get_remainder().slide(n), u)
		if hv.dot(n) < 0.0:
			var hs0: float = hv.length()
			hv = hv.slide(n)
			# [v6feel] Rounding a post, a bin or a heap he clipped nearly head-on: keep some of his
			# speed along the way round (he dropped to a crawl for half a second on a lamp post).
			# Not on walls (WORLD only), and not on a square hit, where the way round is noise.
			var co: Object = col.get_collider()
			if round_keep > 0.0 and co is CollisionObject3D and ((co as CollisionObject3D).collision_layer & PhysLayers.PROP) != 0:
				var hs1: float = hv.length()
				if hs1 > hs0 * 0.15 and hs1 < hs0 * round_keep:
					hv *= hs0 * round_keep / hs1
	var vc: KinematicCollision3D = body.move_and_collide(u * vv * delta, false, 0.001, false)
	if vc != null:
		hits.append(vc)
		if vv > 0.0 and vc.get_normal().dot(u) < -0.5:
			vv = 0.0  # bumped his head


## True (and the climb is under way) when the thing hit is low enough to hover over.
func _can_climb(body: CharacterBody3D, col: KinematicCollision3D, u: Vector3, n_level: Vector3) -> bool:
	if max_step <= 0.0 or not grounded or n_level.length() < 0.15:
		return false
	var co: Object = col.get_collider()
	if co is RigidBody3D:
		return false
	if co is CollisionObject3D and ((co as CollisionObject3D).collision_layer & PhysLayers.MOUND) != 0:
		return false  # trash: _onto_junk
	var base: Vector3 = body.global_position - u * altitude  # the ground under him
	var cp: Vector3 = col.get_position()
	var at: Vector3 = cp - n_level.normalized() * 0.15
	at = base + SphereMath.tangent(at - base, u)
	var q := PhysicsRayQueryParameters3D.create(at + u * (max_step + 0.3), at - u * 0.2, step_mask, [body.get_rid()])
	q.hit_from_inside = true
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var top: float = ((hit["position"] as Vector3) - base).dot(u)
	if top > max_step or top < 0.02:
		return false
	_climb = maxf(_climb, top + _under + 0.03)  # over the planet's own ground
	_climb_t = 0.35
	return true


## True when what he met is trash he is getting onto: he hopped at it, or stands on it already.
func _onto_junk(body: CharacterBody3D, col: KinematicCollision3D, u: Vector3, n_level: Vector3) -> bool:
	var co: CollisionObject3D = col.get_collider() as CollisionObject3D
	if max_step <= 0.0 or mound_mask != 0 or (_junk_t <= 0.0 and not on_junk) or n_level.length() < 0.15 or co == null or co.collision_layer & PhysLayers.MOUND == 0:
		return false
	var base: Vector3 = body.global_position - u * altitude  # the ground, or the trash, under him
	var at: Vector3 = col.get_position() - n_level.normalized() * 0.2
	at = base + SphereMath.tangent(at - base, u)
	var high: float = altitude + max_step  # what is within a step of where he is now
	var q := PhysicsRayQueryParameters3D.create(at + u * (high + 0.3), at - u * 0.2, PhysLayers.MOUND, [body.get_rid()])
	q.hit_from_inside = true
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var top: float = ((hit["position"] as Vector3) - base).dot(u)
	if top > high or top < 0.02:
		return false
	if not grounded and vv <= 0.5:  # at the top of the hop or past it: this is where he lands
		grounded = true
		hopping = false
		landed.emit(maxf(-vv, 0.0))
		vv = 0.0
	_climb = maxf(_climb, top + _under + 0.03)
	_climb_t = 0.35
	return true


## Does he come down `high` metres before a press now is forgotten (jump_buffer_s)?
func _lands_soon(high: float) -> bool:
	var g: float = gravity_down if gravity_down > 0.0 else gravity
	return vv <= 0.0 and high <= -vv * jump_buffer_s + 0.5 * g * jump_buffer_s * jump_buffer_s


## [v11jump] Two walls a hop must not get him past, tested with a copy of his shape set lower down:
## - Junk heaps (`mound_mask`), with the shape at ground height: off the ground (a hop, a kerb, a
##   crate's top) a heap stops him as it does on the ground.
## - Everything solid (`step_mask`), with the shape where it is at the top of a hop from what is
##   under his middle, when he is higher than that (leaving a roof or a crate, on a pile of bales):
##   what a hop from the ground below could not clear, he does not pass over from above either.
##   So a leap from a height never drops him behind a wall he could not hop back over, and bales
##   are no stair over a wall.
## Returns the motion that is left (slid along what it met); takes the blocked part out of hv.
func _air_walls(body: CharacterBody3D, u: Vector3, motion: Vector3) -> Vector3:
	if motion.length_squared() < 1e-10:
		return motion
	var lift: float = _own_alt - ride_height  # he has not moved yet in this step
	var over: float = altitude - ride_height - hop_height() if wall_from_above else 0.0
	if lift < 0.08 and over < 0.03:
		return motion
	var cs: CollisionShape3D = null
	for ch: Node in body.get_children():
		if ch is CollisionShape3D and not (ch as CollisionShape3D).disabled:
			cs = ch
			break
	if cs == null or cs.shape == null:
		return motion
	if lift >= 0.08 and mound_mask != 0:
		motion = _wall(body, cs, u, motion, mound_mask, lift)
	if over >= 0.03:
		motion = _wall(body, cs, u, motion, step_mask, over)
	return motion


## The top of a full hop above where it starts (m).
func hop_height() -> float:
	var g_r: float = gravity_up if gravity_up > 0.0 else gravity
	return jump_speed * jump_speed / (2.0 * maxf(g_r, 0.01))


## One wall test: his shape `lower` m further down, where `motion` would end. Inside something on
## `mask` there? Then only the part of the move along its side (or away from it) is kept. (A sweep
## is no use: the engine's cast_motion ignores what the shape already touches.)
func _wall(body: CharacterBody3D, cs: CollisionShape3D, u: Vector3, motion: Vector3, mask: int, lower: float) -> Vector3:
	if _wall_q == null:
		_wall_q = PhysicsShapeQueryParameters3D.new()
		_wall_q.margin = 0.0
		_wall_q.exclude = [body.get_rid()]
	_wall_q.shape = cs.shape
	_wall_q.collision_mask = mask
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	var xf: Transform3D = cs.global_transform
	xf.origin -= u * lower
	for i: int in 3:
		_wall_q.transform = Transform3D(xf.basis, xf.origin + motion)
		var pts: Array[Vector3] = space.collide_shape(_wall_q, 6)
		var hit: bool = false
		var k: int = 1
		while k < pts.size():  # pairs: the point on his shape, then the point on the other
			var n: Vector3 = SphereMath.tangent(body.global_position + motion - pts[k], u)
			# Right over the edge of what he hangs on, that points nowhere or inwards, and every way was
			# shut, also the one off it. The way out of the overlap then says where outside is.
			var out: Vector3 = SphereMath.tangent(pts[k] - pts[k - 1], u)
			if out.length() > 0.02 and (n.length() < 0.1 or n.dot(out) < 0.0):
				n = out
			k += 2
			if n.length() < 0.02:
				n = -SphereMath.tangent(motion, u)
			if n.length() < 1e-6:
				continue
			n = n.normalized()
			if motion.dot(n) >= -1e-7:
				continue  # along it or away from it
			hit = true
			if hv.dot(n) < 0.0:
				hv = hv.slide(n)
			motion = SphereMath.tangent(motion.slide(n), u)
		if not hit:
			break
	return motion


## [v11jump] Forget a remembered press and the edge grace (input went away: a menu, a film).
func clear_jump() -> void:
	_buffer = 0.0
	_coyote = 0.0
