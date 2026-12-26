class_name Waypoint
extends Node3D
## A single floating mission badge. The objective owns the lead guide and other
## destinations wait their turn. Keep the position stable across transient asks.

const Badge := preload("res://story/waypoint_badge.gd")
const NEAR_M: float = 3.0
const HOME_GOAL_M: float = 24.0  # [home-badge] a goal this close to the first yard counts as "at home"
const EDGE_INSET: float = Badge.EDGE_INSET
const ARRIVE_S: float = 0.65

var world: Node
var _target: Variant = null
var _alpha: float = 0.0
var _pos := Vector3.ZERO
var _bench_anchor: Variant = null
var _arrive: float = 0.0
var _badge: Badge
var arrow: EdgeArrow
var _route: Control
var _route_dir := Vector2.UP
var _route_label := ""
var _route_metres := INF
var _route_size := Badge.COMPACT
var _title_point := Vector3.INF
var _route_title := ""
var _title_until := 0
var _nav: Badge.Navigator
var _home: Control
var _home_dir := Vector2.UP
var _home_label := ""
var _home_metres := INF
static var _all: Array[Waypoint] = []

## The card can briefly switch targets when the camera moves. Hold for 0.3s
## then fade out in 0.2s, leaving room for the 0.25s card refresh before the
## 0.9s settle check in tools/beam_audit.gd.
const MOVE_HOLD_S: float = 0.3
const FADE_OUT_PER_S: float = 5.0
const MOVE_SAME_M: float = 1.5
var _shown: Variant = null
var _lost_t: float = 0.0  # how long the shown place has not been asked for
var _lead_cache: int = -1  # 1 the card's marker, 0 another


func _enter_tree() -> void:
	if not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## [guide] The card's marker (Objectives owns it); any other Waypoint yields to it.
func is_lead() -> bool:
	if _lead_cache < 0:
		_lead_cache = 1 if get_parent() is Objectives else 0
	return _lead_cache == 1


## [guide] True while this marker has a place it wants to draw at (shown or about to be).
func wants() -> bool:
	return _target is Vector3


## [guide] True while another Waypoint goes first: the lead's whenever it has a place; among the
## others, the one that came into the tree first.
func yields() -> bool:
	for w: Waypoint in _all:
		if w == self or not is_instance_valid(w) or not w.is_inside_tree() or not w.wants():
			continue
		if w.is_lead() and not is_lead():
			return true
		if w.is_lead() == is_lead() and _all.find(w) < _all.find(self):
			return true
	return false


## [guide] How strongly the marker draws now, 0..1 (tools/clarity_log.gd counts the guides on screen).
func shown_alpha() -> float:
	return _alpha if visible else 0.0


## [guide] Where the marker draws now, or null.
func shown_pos() -> Variant:
	return _shown if shown_alpha() > 0.0 else null


## [guide] The marker's inner state in one line (the clarity log prints it with a fault).
func state_text() -> String:
	var p: Patch = world.get("patch") as Patch if world else null
	var d: float = OrbitUp.ground_dist(p.global_position, _target as Vector3) if p and _target is Vector3 else -1.0
	return "alpha %.2f, shown %s (not asked for %.1f s), asked %s, raw %s, Lumi %.0f m from the asked spot%s" % [_alpha, _pt(_shown), _lost_t, _pt(_target), _pt(_raw), d,
		", waiting for another marker" if yields() else ""]


static func _pt(v: Variant) -> String:
	return "(%.0f, %.0f, %.0f)" % [(v as Vector3).x, (v as Vector3).y, (v as Vector3).z] if v is Vector3 else "none"


## [guide] Every Waypoint drawing now (alpha over `over`).
static func showing(over: float = 0.2) -> Array[Waypoint]:
	var out: Array[Waypoint] = []
	for w: Waypoint in _all:
		if is_instance_valid(w) and w.is_inside_tree() and w.shown_alpha() > over:
			out.append(w)
	return out


## Briefly hold a lost target. Keep following small corrections to its walkable
## position, then fade before adopting a different destination.
func _settle(delta: float) -> bool:
	var want: Variant = _target
	if _same_place(want, _shown):
		_lost_t = 0.0
		if want is Vector3:
			_shown = want  # small moves (the open-ground spot re-checked) follow at once
		return _shown is Vector3
	_lost_t += delta
	if _shown == null:
		_adopt(want)
		return true
	if _lost_t < MOVE_HOLD_S:
		return true
	if _alpha <= 0.0:
		_adopt(want)
		return _shown is Vector3
	return false


func _adopt(place: Variant) -> void:
	_shown = place
	_lost_t = 0.0
	_pos = Vector3.ZERO
	_bench_anchor = null
	# The reachable spot can be beside the physical machine. Keep the badge
	# over the bench throughout the transition to the next objective.
	if place is Vector3 and _raw is Vector3 and world and world.has_method("bench_pos"):
		var spot: Variant = world.call("bench_pos")
		if spot is Vector3 and (_raw as Vector3).distance_to(spot) < 0.5:
			_bench_anchor = spot

	if place is Vector3 and _raw is Vector3 and _bench_anchor == null and world and world.is_inside_tree():
		var objectives := world.get("objectives") as Objectives
		if objectives:
			var field_spot: Variant = objectives.field_bench()
			if field_spot is Vector3 and (_raw as Vector3).distance_to(field_spot) < 0.5:
				_bench_anchor = field_spot
				return
		for node: Node in world.get_tree().get_nodes_in_group("bot_bay"):
			if node is BotBay and node.is_visible_in_tree() and (_raw as Vector3).distance_to(node.stand_point()) < 0.5:
				_bench_anchor = node.global_position
				break


func station_marker() -> bool:
	return _bench_anchor is Vector3


static func _same_place(a: Variant, b: Variant) -> bool:
	if a is Vector3 and b is Vector3:
		return (a as Vector3).distance_to(b) < MOVE_SAME_M
	return a == null and b == null


func _ready() -> void:
	top_level = true
	add_to_group("guide_3d")
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_badge = Badge.new()
	_badge.add_to_group("guide_badge")  # [h4] a sentence over Lumi keeps clear of it (art/vfx.gd)
	layer.add_child(_badge.edge)
	layer.add_child(_badge)
	arrow = _badge.edge
	if is_lead():
		_nav = Badge.Navigator.new()
		_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nav.hide()
		layer.add_child(_nav)
		_route = Control.new()
		_route.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_route.draw.connect(_draw_route)
		_route.hide()
		layer.add_child(_route)
		_home = Control.new()
		_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_home.draw.connect(_draw_home)
		_home.hide()
		layer.add_child(_home)
	visible = false


## World position to point at, or null for none.
## [v4world] Owner playtest 3 #55 (the marker went into a building's wall): on the globe the marker
## never stands inside a collider, a building footprint, a lake or a walled-in spot; it moves to
## the nearest open ground (TargetReach.beacon_point). Re-checked every RECHECK_S (colliders and
## footprints stream in as Lumi nears) or when the target moves.
func set_target(p: Variant) -> void:
	if _nav and (not p is Vector3 or not points_to(p)):
		_nav.reset_priority()
	if not (p is Vector3) or world == null or not (world.get("field") is SphereField):
		_target = p
		_raw = null
		return
	if _raw is Vector3 and _target is Vector3 and (p as Vector3).distance_to(_raw) < 0.3 and _recheck > 0.0:
		return
	_raw = p
	_recheck = RECHECK_S
	_target = TargetReach.beacon_point(world, p)


## Match the original destination, even if the displayed beam had to move
## away from a collider. Use the same tolerance as set_target's cache.
func points_to(at: Vector3) -> bool:
	var destination: Variant = _raw if _raw is Vector3 else _target
	return destination is Vector3 and at.distance_to(destination) < 0.3


## One gentle emphasis when the objective nudges a lost player.
const PULSE_S: float = 1.6
var _pulse_t: float = 0.0
var pulses: int = 0


func pulse() -> void:
	if quiet():
		return
	_pulse_t = PULSE_S
	pulses += 1


## The player just asked for the way (Objectives.show_way).
func _asked() -> bool:
	var ob := world.get("objectives") as Objectives if world else null
	return ob != null and ob.way_shown()


## The guide is off: the badge stays, without the swell and the arrow at the screen's edge.
func quiet() -> bool:
	return Settings.guide_level == Access.Guide.OFF and not _asked()


## The badge and its distance stay up beside the compass strip.
func badge_stays() -> bool:
	return Settings.guide_level == Access.Guide.STRONG or _asked()


const RECHECK_S: float = 2.0
var _raw: Variant = null
var _recheck: float = 0.0


## The command overlay reads the same settled target even while the 3D guide is hidden.
func command_target() -> Variant:
	return _shown if wants() and _same_place(_shown, _target) else null


## A distant destination lies below the horizon. Aim along the local surface
## toward it instead of projecting a chord through the planet.
static func bearing_point(origin: Vector3, goal: Vector3) -> Vector3:
	var up := origin.normalized()
	var tangent := goal.slide(up)
	if tangent.length_squared() < 0.0001:
		return goal
	return origin + tangent.normalized() * 80.0 + up * Badge.LIFT_M


func _process(delta: float) -> void:
	_recheck -= delta  # [v4world]
	if _target == null and _shown == null and _alpha <= 0.0 and _home == null:  # nothing to point at, or to fade out
		_lost_t = 0.0
		visible = false
		_badge.clear()
		_arrive = minf(_arrive + delta, 0.0)
		return
	var p: Patch = world.get("patch") as Patch if world else null
	var hud := world.get("hud") as CanvasLayer if world else null
	# A new objective can be assigned during the landing or restoration
	# title. Keep its live target but yield the arrow with Juno's beam.
	var hud_on: bool = world != null and (not hud or (hud.visible and not (hud is HUD and hud.all_held())))
	var modal: bool = world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	# The guide is off (a flight, the rocket's list, a finale, the end card, the credits): the marker
	# asks this itself, because the credits pause the game and the Objectives that would clear its
	# target stand still, while this marker runs on (PROCESS_MODE_ALWAYS): it drew through the credits
	# after the ending film (marker audit, 'ending credits: markers 1').
	var ob: Variant = world.get("objectives") if world != null else null
	var off: bool = ob is Objectives and (ob as Objectives).guide_off()
	var has: bool = _settle(delta) and p != null and hud_on and not modal and not yields() and not off
	var orb: Variant = world.get("orbit") if world else null
	if _home:
		_up.clear()
		if p and hud_on and not modal and not off and orb is SliceOrbit and orb.cam and orb.cam.view == "follow":
			var panels: Array[Rect2] = []
			if hud is HUD:
				panels = hud.guide_panels()
			var space := Badge.Navigator.slot(get_viewport().get_visible_rect(), panels, personal_point() != Vector3.ZERO)
			if has and command_target() is Vector3:
				_track_route(p.global_position, command_target(), hud as HUD)
			_track_home(orb, p.global_position, hud as HUD)
			if space.has_area():
				_track_nav(orb, p.global_position, space, has, delta)
		_show_marks()
	if orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command":
		has = false  # the map owns guidance at command height
	if has:
		has = OrbitUp.ground_dist(p.global_position, _shown as Vector3) > NEAR_M  # [v1guide] along the ground (globe too)
	_alpha = move_toward(_alpha, 1.0 if has else 0.0, delta * (2.0 if has else FADE_OUT_PER_S))
	visible = _alpha > 0.0
	if not visible or not (_shown is Vector3) or p == null:
		_badge.clear()
		_arrive = minf(_arrive + delta, 0.0)
		return
	var goal: Vector3 = _shown
	# [guide] within MOVE_SAME_M the marker follows its spot; a new place is reached by a fade (_settle), never a slide
	if _arrive <= 0.0 or _pos == Vector3.ZERO or _pos.distance_to(goal) > MOVE_SAME_M * 2.0:
		_pos = goal
	else:
		_pos = _pos.lerp(goal, clampf(delta * 6.0, 0.0, 1.0))
	_arrive += delta
	_pulse_t = maxf(0.0, _pulse_t - delta)
	var swell: float = 0.0 if Settings.reduced_motion else sin(PI * _pulse_t / PULSE_S)
	var bench: bool = _bench_anchor is Vector3
	var anchor: Vector3 = _bench_anchor if bench else _pos
	var pt := anchor + OrbitUp.up(anchor) * Badge.LIFT_M
	var metres := OrbitUp.ground_dist(p.global_position, anchor)
	if OrbitUp.on_globe() and metres > 80.0:
		var lane: Variant = lane_point(goal)
		pt = bearing_point(p.global_position, lane if lane is Vector3 else anchor)
	# The long-range strip owns this bearing. Keep Juno's world beam,
	# then hand over to the exact interaction pin on approach.
	var stays := badge_stays()
	if _up.has(_route) and not stays:
		_badge.clear()
		return
	var reserved := home_rect() if _home else Rect2()
	_badge.track(get_viewport().get_camera_3d(), pt, bench, _alpha * arrive_curve(_arrive / ARRIVE_S), swell, world.get("hud") as HUD, metres if is_lead() and (not bench or stays) else 0.0, reserved)
	if quiet():
		arrow.hide()


## [opening-guide] The arrivals' soft curve: 0 before, 1 after, eased in and out between.
static func arrive_curve(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Leave the opening handoff and its target timing independent.
func hold_arrival(s: float) -> void:
	_arrive = minf(_arrive, -s)


## Where a ray from the rect's centre along dir leaves the rect.
static func edge_point(rect: Rect2, dir: Vector2) -> Vector2:
	var c: Vector2 = rect.get_center()
	var h: Vector2 = rect.size * 0.5
	if dir.length_squared() < 1e-8:
		return c
	var tx: float = h.x / absf(dir.x) if absf(dir.x) > 1e-6 else INF
	var ty: float = h.y / absf(dir.y) if absf(dir.y) > 1e-6 else INF
	return c + dir * minf(tx, ty)


## The first yard stays fixed when the nearest site changes along the route.
static func home_site(orb: SliceOrbit) -> Vector3:
	if not orb or not orb.sites or not orb.sites.sm or orb.sites.sm.sites.is_empty():
		return Vector3.ZERO
	return (orb.sites.sm.sites[0]["transform"] as Transform3D).origin


static func home_direction(here: Vector3, home: Vector3, camera: Basis) -> Vector2:
	var up := here.normalized()
	var forward := -camera.z.slide(up)
	if forward.length_squared() < 0.0001:
		forward = camera.y.slide(up)
	forward = forward.normalized()
	var toward := home.slide(up)
	return Vector2(toward.dot(forward.cross(up)), -toward.dot(forward)).normalized()


## [home-badge] True when the goal spot is in the home yard (within HOME_GOAL_M of its first site).
static func home_goal(target: Variant, home: Vector3) -> bool:
	return target is Vector3 and home != Vector3.ZERO and OrbitUp.ground_dist(target as Vector3, home) < HOME_GOAL_M


## [home-badge] The home badge's box on screen while it shows (HUD.guide_panels lists it), else empty.
func home_rect() -> Rect2:
	if _up.has(_nav):
		return Rect2()
	return Badge.strip_box(_home.position) if home_visible() else Rect2()


func home_visible() -> bool:
	return _up.has(_home)


func _track_home(orb: SliceOrbit, here: Vector3, hud: HUD) -> void:
	var home := home_site(orb)
	var cam := get_viewport().get_camera_3d()
	if not cam or home == Vector3.ZERO:
		return
	var metres := OrbitUp.ground_dist(here, home)
	# Hide inside the home yard. The compass handles shared bearings.
	if metres < HOME_GOAL_M:
		return
	_home_dir = home_direction(here, compass_turn(here, home), cam.global_basis)
	if _home_dir.is_zero_approx():
		return
	var view := get_viewport().get_visible_rect()
	var avoid: Array[Rect2] = []
	if hud:
		avoid = hud.guide_panels()
	var at := Badge.home_slot(view, avoid)
	if not at.is_finite():
		return
	_home.position = at
	_home.scale = Vector2.ONE * ReadableUI.drawn()
	_home_metres = metres
	_home_label = Badge.distance_text(metres)
	_put_up(_home, [at, _home_dir, _home_label])


func _draw_home() -> void:
	if _nav.visible:
		return
	Badge.draw_home(_home, _home.get_theme_default_font(), _home_label, _home_dir)


func route_rect() -> Rect2:
	if _up.has(_nav):
		return _nav.get_global_rect()
	return Badge.strip_box(_route.position, _route_size) if _up.has(_route) else Rect2()


const WalkRoute := preload("res://systems/glim/glim_route.gd")
var _walk: WalkRoute
var _walk_at := Vector3.INF
var _walk_goal := Vector3.INF
var _walk_aim := Vector3.ZERO
var _walk_until := 0


## Match Juno's feet-level guidance between flashes. Keep the real pad
## for distance, arrival and map pins. Never divert a delivery onto the road.
func walk_heading(here: Vector3, goal: Vector3) -> Vector3:
	if not world:
		return goal
	var lane: Variant = lane_point(goal)
	if lane is Vector3:
		return lane
	if here.distance_to(goal) < 150.0:
		return goal
	var field := world.get("field") as SphereField
	if not field or not field.terrain or field.terrain.service_clear_m <= 0.0:
		return goal
	var now := Time.get_ticks_msec()
	if now < _walk_until and goal == _walk_goal and _walk.field == field and here.distance_to(_walk_at) < 0.8:
		return _walk_aim
	_walk_at = here
	_walk_goal = goal
	_walk_until = now + 220
	_walk_aim = goal
	if not _walk or _walk.field != field:
		_walk = WalkRoute.new()
		_walk.setup(world)
	var ob := world.get("objectives") as Objectives
	if ob and ob.waypoint == self:
		var pad: Variant = ob.walk_point(ob.current())
		if pad is Vector3 and points_to(pad):
			_walk.space = get_world_3d().direct_space_state
			_walk_aim = road_heading(_walk, here, pad, goal)
	return _walk_aim


var _lane_goal := Vector3.INF
var _lane_aim: Variant = null
var _lane_until := 0


## Aboard Tidewell's mail boat the way follows the lane between the islands (MailRun.trail_way): the
## point to steer for now. Null when the step has no such way, or the marker stands on something else.
func lane_point(goal: Vector3) -> Variant:
	var now := Time.get_ticks_msec()
	if now < _lane_until and goal == _lane_goal:
		return _lane_aim
	_lane_goal = goal
	_lane_until = now + 220
	_lane_aim = null
	var ob := world.get("objectives") as Objectives
	if not ob or ob.waypoint != self:
		return null
	var task := ob.current()
	if not task.has("trail"):
		return null
	var job: Node = PlanetSteps.trail(world)
	if job == null or not job.has_method("trail_way"):
		return null
	var mark: Variant = job.call("trail_target", task)
	if not mark is Vector3 or not points_to(mark):
		return null
	var way: Variant = job.call("trail_way", task)
	if way is Vector3 and way != mark:
		_lane_aim = way
	return _lane_aim


static func road_heading(route: WalkRoute, here: Vector3, pad: Vector3, goal: Vector3) -> Vector3:
	var bend := route.road_turn(here, pad)
	if bend == Vector3.ZERO:
		return goal
	var marks := route.guide(here, pad, Vector3.ZERO, bend)
	return marks[0].origin if not marks.is_empty() else bend


## Use the mission's localized name only when the marker actually
## targets its pad. A delivery can take priority during the same walk.
func _destination_name(goal: Vector3) -> String:
	if not world:
		return ""
	var point: Vector3 = _raw if _raw is Vector3 else goal
	var now := Time.get_ticks_msec()
	if point == _title_point and now < _title_until:
		return _route_title
	_title_point = point
	_title_until = now + 450
	_route_title = ""
	var ob := world.get("objectives") as Objectives
	if ob and ob.waypoint == self:
		var task := ob.current()
		var pad: Variant = ob.walk_point(task)
		if pad is Vector3 and point.distance_to(pad) < 0.3:
			_route_title = ob.walk_name(task)
	return _route_title


func _track_route(here: Vector3, goal: Vector3, hud: HUD) -> void:
	var camera := get_viewport().get_camera_3d()
	var metres := OrbitUp.ground_dist(here, goal)
	if not camera or metres <= 80.0:
		return
	_route_dir = home_direction(here, walk_heading(here, goal), camera.global_basis)
	if _route_dir.is_zero_approx():
		return
	var avoid: Array[Rect2] = []
	if hud:
		avoid = hud.guide_panels()
	var at := Badge.home_slot(get_viewport().get_visible_rect(), avoid)
	if not at.is_finite():
		return
	var title := _destination_name(goal)
	_route_size = Badge.route_size(at, get_viewport().get_visible_rect(), avoid, _route.get_theme_default_font(), title)
	_route.position = at
	_route.scale = Vector2.ONE * ReadableUI.drawn()
	_route_metres = metres
	_route_label = Badge.distance_text(metres)
	_put_up(_route, [at, _route_dir, _route_label, _route_title, _route_size])


var _up: Dictionary = {}     # the strips in use in this picture
var _drawn: Dictionary = {}  # what each shows already

## `item` is in use, and is drawn again only when `shows` has changed. Hiding and showing it in every
## picture drew it every time too, so _show_marks() does that once, at the end.
func _put_up(item: CanvasItem, shows: Array) -> void:
	_up[item] = true
	if _drawn.get(item) != shows:
		_drawn[item] = shows
		item.queue_redraw()


func _show_marks() -> void:
	if _nav.visible != _up.has(_nav):  # the other two draw nothing while the tape is up
		_route.queue_redraw()
		_home.queue_redraw()
	for item: Control in [_nav, _route, _home]:
		item.visible = _up.has(item)


func _draw_route() -> void:
	if _nav.visible:
		return
	Badge.draw_home(_route, _route.get_theme_default_font(), _route_label, _route_dir, true, _route_title if _route_size == Badge.NAMED else "")


func _track_nav(orb: SliceOrbit, here: Vector3, space: Rect2, has: bool, delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return
	_nav.position = space.position
	_nav.scale = Vector2.ONE * ReadableUI.drawn()
	_nav.size = space.size / _nav.scale
	var north := -SphereGrid.frame(here).z
	_nav.heading = -Badge.Navigator.angle(home_direction(here, north, cam.global_basis))
	_nav.home = _home_label if _up.has(_home) else ""
	_nav.home_m = _home_metres
	_nav.goal_m = _route_metres
	_nav.home_angle = Badge.Navigator.angle(_home_dir)
	_nav.destination = ""
	if _up.has(_route):
		_nav.route_angle = Badge.Navigator.angle(_route_dir)
		_nav.destination = _route_label
		if _route_title != "" and _route_size == Badge.NAMED:
			_nav.destination = _route_title + "  " + _route_label
	elif has and command_target() is Vector3:
		var goal: Vector3 = command_target()
		var distance := OrbitUp.ground_dist(here, goal)
		# A crowded HUD may fit the compass but not the separate route strip.
		# Keep the safe turn and distance even when the named card cannot fit.
		if distance > NEAR_M:
			_nav.route_angle = Badge.Navigator.angle(home_direction(here, walk_heading(here, goal), cam.global_basis))
			_nav.goal_m = distance
			_nav.destination = Badge.distance_text(distance)
	# One house for a homebound goal on the same bearing. Keep separate
	# turn guidance when the next crossing leads away from the yard.
	if _nav.home != "" and _nav.destination != "" and home_goal(_target, home_site(orb)):
		if same_heading(_nav.home_angle, _nav.route_angle):
			_nav.destination = ""
	_nav.personal = ""
	var pin := personal_point()
	if pin != Vector3.ZERO:
		var metres := OrbitUp.ground_dist(here, pin)
		if metres > NEAR_M:
			_nav.personal_angle = Badge.Navigator.angle(home_direction(here, compass_turn(here, pin), cam.global_basis))
			var pet := personal_label()
			_nav.personal = (pet + "  " if pet != "" else "") + Badge.distance_text(metres)
			_nav.pin_yields = personal_pet() == "" and pet != ""  # an automatic CD clue, not a choice
	_nav.scan(orb.crews.crew if orb.crews else null, here, cam.global_basis, delta)
	# The tape is the largest drawing of the HUD. Standing still nothing on it moves.
	_put_up(_nav, [_nav.size, snappedf(_nav.heading, 0.02), _nav.home, snappedf(_nav.home_angle, 0.1), _nav.destination,
		snappedf(_nav.route_angle, 0.1), _nav.personal, snappedf(_nav.personal_angle, 0.1), _nav.pin_yields,
		_nav.home_m < _nav.goal_m, _nav.contacts.duplicate(), _nav.roles.duplicate()])


static func compass_turn(here: Vector3, goal: Vector3) -> Vector3:
	return Bellford.inst.compass_turn(here, goal) if Bellford.active() else goal


static func same_heading(a: float, b: float) -> bool:
	return absf(wrapf(a - b, -180.0, 180.0)) < 6.0


## One player pin per planet. Store numbers so save files survive JSON round trips.
static func personal_pet() -> String:
	if personal_point() == Vector3.ZERO:
		return ""
	return str(GameState.flags.get("map_pet_" + str(Homeward.current_planet()), ""))


static func personal_label() -> String:
	var pet := personal_pet()
	if not pet.is_empty() or Homeward.current_planet() != 0:
		return pet
	var clue: Variant = GameState.flags.get("verdance_usb_pin")
	if clue is Dictionary and clue.get("at") == GameState.flags.get("map_pin_0") and personal_point() != Vector3.ZERO:
		return TranslationServer.translate("CD")
	return ""


static func set_personal(point: Vector3, pet := "") -> void:
	if not point.is_finite():
		return
	# Explicitly release USB ownership even if the player marks the same location.
	# USBClues restores its tag immediately after placing its own flag.
	if Homeward.current_planet() == 0:
		GameState.flags.erase("verdance_usb_pin")
	var key := "map_pin_" + str(Homeward.current_planet())
	var tag := "map_pet_" + str(Homeward.current_planet())
	if pet.is_empty() or point == Vector3.ZERO:
		GameState.flags.erase(tag)
	else:
		GameState.flags[tag] = pet
	if point == Vector3.ZERO:
		GameState.flags.erase(key)
	else:
		GameState.flags[key] = [point.x, point.y, point.z]


static func personal_point() -> Vector3:
	var data: Variant = GameState.flags.get("map_pin_" + str(Homeward.current_planet()))
	if data is Array and data.size() == 3:
		for v: Variant in data:
			if not (v is float or v is int) or not is_finite(float(v)):
				return Vector3.ZERO
		return Vector3(data[0], data[1], data[2])
	return Vector3.ZERO
