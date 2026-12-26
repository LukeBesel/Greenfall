class_name SphereCam
extends Node3D
## [smove] Follow camera for a planet. `frame` is the camera's surface frame (x right, y local up,
## z back) at the target. Each frame it is parallel-transported from the old up to the new one,
## so walking straight never spins the view, and yaw input rotates it about the local up. The
## camera is built with look_at(up = frame.y): its right vector is always perpendicular to the
## local up, so the horizon stays level at any latitude, poles included.
## Views: "follow" (behind and above, mouse / right-stick orbit, zoom, spring-arm collision) and
## "command" (high overhead looking down at the local area; zoom changes the height). Hover-boost
## pulls the camera back, widens the FOV and lazily swings it behind Lumi's heading.
## [lumicam] The follow view also looks a little ahead of him while he moves (LEAD_*), and, when the
## player has not touched the look for a while, turns lazily behind his heading as he walks
## (FOLLOW_*). Those turns are the view's own (`_auto_off`): `frame`, which the keys and stick are
## read in, takes them over only when the movement input changes or stops, so a held key never bends
## his path.

## A scripted chase uses the same horizon and wall sweeps as a walk. Its
## target owns the heading until control returns to the pilot, even if a
## pause menu re-enables ordinary input in the middle of the shot.
class ChaseFocus extends Node3D:
	## Ease out the chase lag as a landing passes the view back to the pilot.
	var settle := 0.0
	var boards := false  # [h4] the arm stays in front of a name sign on posts (the ship leaving its pad)


var target: Node3D
## The workbench's pegboard is taller than its walk collider. The arm
## can look right through its shelf while Lumi is behind the bench.
var bench_board: Node3D
## During a climb-out the pilot is visible in the cockpit while the
## controllable body already stands on the pad. Offset only the view.
var follow_focus_offset := Vector3.ZERO
## [v11jump] The share of a hop's height the camera does not follow.
const HOP_KEEP_OUT: float = 0.8
var surface: SphereSurface
var frame := Basis()
var view: String = "follow":
	set(v):
		if view != v:
			_clear_look()
		view = v
var input_enabled: bool = true:
	set(v):
		if not v:
			_clear_look()
		input_enabled = v
## [orbE] First-person lens view (the flat CameraRig's, for LensOverlay): the eye at Lumi's lens,
## looking along the camera frame, level on the local up.
var lens_view: bool = false:
	set(v):
		if lens_view != v:
			_clear_look()
		lens_view = v
var _near0: float = -1.0
var pitch: float = -0.34
var distance: float = 8.6
var min_distance: float = 3.5
var max_distance: float = 26.0
var command_height: float = 70.0
var min_command: float = 9.0  # close enough to see Lumi and the robots at work (Lucas, 26 Dec; it was 30)
var _command_h: float = 70.0  # where the camera is on its way to command_height
var max_command: float = 1600.0  # Survey farther without increasing Juno’s signal.
var command_tilt: float = 0.35  # radians off straight down, top of screen = frame forward
var fov: float = 70.0
var collide_mask: int = 1
## [lumicam] Street props (layer PROP: parked wrecks, shelters, benches, kiosks) shorten the arm too,
## but softly and only from PROP_NEAR m out along it: one right beside him (the bench he stands at,
## the car he walks past) would put the camera in his head, so the view still looks past that one.
## Thin ones (posts) are looked past as before (_thin_block). A prop is never the hard limit a wall
## is: the arm comes in front of it at no more than PROP_IN_RATE m/s (props are small and come round
## suddenly; cutting to them in a frame was a pop). Only the line itself counts: the whiskers and the
## wall climb still see walls alone (props beside the line shortened the arm all over the yard).
var prop_mask: int = PhysLayers.PROP
const PROP_NEAR: float = 1.6
const PROP_IN_RATE: float = 14.0
const PROP_IN_FAST: float = 26.0  # while the camera is inside it
## Once the prop is off the line, the arm waits PROP_HOLD_S s before it goes back out, and eases into
## that (a hop, or a step past the prop's corner, must not pump the arm out and in).
const PROP_HOLD_S: float = 0.6
var _prop_cut: float = 0.0  # how much shorter than wanted a prop makes the arm (m)
var _prop_clear_t: float = 0.0
# Where he stood and how the view lay when it was placed; INF once either has changed.
var _placed_at: Vector3 = Vector3.INF
var _placed_look: Vector3 = Vector3.ZERO
var _placed_pitch: float = 0.0
## A saved game is being opened: where only a view from overhead would have room behind him (the rocket at
## his back), the view turns to the nearest side with a level one instead. Off again once he moves.
var turn_to_room: bool = false
const ROOM_TURNS: Array[float] = [0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.1, -2.1, 2.6, -2.6, PI]
const STEEP_CLIMB: float = 0.7  # radians: a climb of more than this is a view from overhead
var _shelter_reach := INF
## Auto swing-behind (rad/s at full boost); manual look suspends it for `manual_hold` seconds.
var follow_rate: float = 1.6
var manual_hold: float = 1.5

var camera: Camera3D
## [orbC] Command view can pan away from the target: a unit direction on the planet it centres on
## (ZERO = over the target). pan_command() moves it; leaving Command view recentres.
var command_focus := Vector3.ZERO
var _focus := Vector3.ZERO
var _arm: float = 6.2
var _mode_t: float = 0.0  # 0 follow .. 1 command
var _look_pending := Vector2.ZERO
## [g9] How far the player has turned the view by hand (mouse, trackpad, stick; radians, left is
## positive) since Lumi last took it: standing with the scoop running he turns with it (player/patch.gd).
var look_yaw: float = 0.0
var _manual_t: float = 0.0
var _last_up := Vector3.ZERO
var _boost_fx: float = 0.0
## [v6feel] The flat camera's manners, on the globe: a soft arm that eases in before a wall cuts the
## view (whiskers either side and above), screen shake, and Lumi hidden when the camera is in his head.
var _soft: float = 6.2
var _trauma: float = 0.0
var _noise_t: float = 0.0
var _hid: Node3D
const HIDE_IN_M: float = 1.3
const HIDE_OUT_M: float = 1.6
## Extra downward pitch (radians) while a wall close behind Lumi cuts the arm short: the camera
## climbs the wall and looks down at him instead of sitting in the back of his head.
var _tilt: float = 0.0
var _tilt_rate: float = 0.0
const TILT_BELOW_M: float = 3.0
const TILT_MAX: float = -1.5  # [v6feel] the steepest the climb goes (radians; -PI/2 is straight down)
const WHISKER: float = 0.38  # radians either side of the arm, and above it
## [g9] The whiskers either side of the arm (radians, widest first) and the slack each allows.
const FAN: Array[float] = [0.55, 0.38, 0.28, 0.18, 0.09]  # the widest only matters in a quick turn (its slack is over 6 m)
const FAN_SLACK: float = 5.0
## [g9] More slack again for the wide whiskers (x the angle squared): they are the ones a wall he
## only walks beside touches, and the arm should stay long there.
const FAN_SLACK_WIDE: float = 12.0
## [g9] While the view turns, the whiskers on the side it turns toward lose slack as if the arm were
## already this many seconds further round: the arm is in before the wall arrives, however fast the
## player looks round, and stays long while he does not.
const FAN_LEAD_S: float = 0.18
var _yaw_acc: float = 0.0
var _yaw_rate: float = 0.0
## [g9] The fastest the wall tilt may pitch the view (rad/s, in / out). It eased by a share of the gap,
## so a wall coming into the arm while the player looked round swung the view at up to 5.7 rad/s.
const TILT_IN_RATE: float = 1.4
const TILT_OUT_RATE: float = 0.6
const TILT_ACCEL: float = 6.0  # rad/s²
const BENCH_IN_RATE: float = 1.1  # the shelf has advance warning, unlike a wall
## [g9] The boost's camera: how much further back (share of the arm) and how much wider the lens
## (degrees) at full boost. Restrained on purpose: speed is felt, the picture stays calm.
const BOOST_BACK: float = 0.22
const BOOST_LENS: float = 5.0
## [g9] Two-finger scroll and pinch on a trackpad zoom as the wheel does (a MacBook sends gestures,
## not wheel clicks, so there was no zoom at all on the owner's machine).
const PAN_ZOOM: float = 0.05
var _gesture_frame: int = -1
var _gesture_val := Vector2.ZERO
var _look_v := Vector2.ZERO  # [g9] the stick's look speed, eased
## [lumicam] Framing with a little weight: the point the view looks at runs ahead of him by LEAD_S
## seconds of his travel, at most LEAD_AHEAD m ahead, LEAD_SIDE m to a side and LEAD_BACK m toward
## the camera. The lead rides a critically damped spring (LEAD_SMOOTH_IN s as it grows, _OUT as it
## goes), so a start first leaves the view a beat behind him (the focus' own follow), then it eases
## ahead; a stop lets it settle back on him without swinging past. Only the look point moves, not the
## camera: the arm, its sweeps and the camera's position are as they were, so the lead can never put
## the camera in a wall and the camera never runs back when he stops; the view tilts a few degrees.
const LEAD_S: float = 0.36
const LEAD_AHEAD: float = 1.5
const LEAD_SIDE: float = 0.9
const LEAD_BACK: float = 0.5
const LEAD_SMOOTH_IN: float = 0.8
const LEAD_SMOOTH_OUT: float = 0.5
## The lead in use (world, along the ground), for tools/feel_probe.gd.
var lead := Vector3.ZERO
var _lead_v := Vector3.ZERO
## [lumicam] The lazy follow: after FOLLOW_IDLE_S s with no look input, while he walks (not boosting,
## not scooping), the view turns toward his heading at FOLLOW_RATE of the angle per second, never
## faster than FOLLOW_MAX rad/s; it eases in over about 1 / FOLLOW_EASE s. Only when he heads
## within FOLLOW_CONE_IN of the view (none past FOLLOW_CONE_OUT): walking sideways or toward the camera
## never swings it round. Off with Reduced motion; Settings.camera_follow scales it (0 = off).
const FOLLOW_IDLE_S: float = 3.0
const FOLLOW_RATE: float = 0.45
const FOLLOW_MAX: float = 0.3
const FOLLOW_EASE: float = 0.7
const FOLLOW_CONE_IN: float = 0.8  # radians (46 degrees: a keyboard diagonal is in)
const FOLLOW_CONE_OUT: float = 1.25  # 72 degrees
const FOLLOW_MIN_SPEED: float = 1.5  # m/s
## [lumicam] The boost's swing behind him stops short of turning the view right round (he boosts
## toward the camera: it stays put; it used to spin on, the keys turning him with it).
const BOOST_CONE_IN: float = 1.4
const BOOST_CONE_OUT: float = 1.8
## [lumicam] As the movement input turns, the view's own turn is handed to `frame` FOLD_GAIN times as
## fast (a key change hands all of it over at once, a stick steered round hands it over smoothly, a
## stick held still keeps it); letting go hands it all over.
const FOLD_GAIN: float = 1.5
const STICK_DEAD: float = 0.2
var _auto_off: float = 0.0  # the view's own yaw from `frame` (radians, + = left, as add_yaw)
var _auto_rate: float = 0.0
var _follow_w: float = 0.0
var _since_look: float = 0.0
var _stick_ref := Vector2.ZERO
## [lumicam] What this frame's update cost (microseconds), for tools/feel_probe.gd.
var cost_us: int = 0
## [g9] This frame's sweeps, for tools/feel_probe.gd: [centre, centre after the post rule, above, fan, soft target, soft arm].
var dbg: Array = []
var _sweep_q: PhysicsShapeQueryParameters3D
var _sweep_ball: SphereShape3D
## Only the active follow view skips this layer. A post in the way
## still lights the yard, casts its shadow and stops a walking pilot.
const POST_LAYER := 20
## [h4] A post with any part this near the lens (m) stands as tall as the screen at its edge,
## even when it hides neither Lumi nor his work. It steps out of view as well.
const POST_NEAR_M := 3.3
## Out at the side of the picture the same post is in the way from a little farther off.
const POST_EDGE_M := 4.8
const POST_EDGE := 0.7  # sideways per metre ahead; the picture ends near 1
var _masked_posts: Dictionary = {}
var _post_bodies: Array[RID] = []


func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = _setting("fov", fov)
	camera.near = 0.05
	camera.far = 20000.0
	camera.set_cull_mask_value(POST_LAYER, false)
	add_child(camera)
	camera.current = true
	process_physics_priority = -1  # [lumicam] _physics_process before Lumi reads `frame`
	if surface == null:
		surface = SphereSurface.new()
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus and bus.has_signal("shake_requested"):
		bus.connect("shake_requested", add_trauma)  # [v6feel] bale press, depot, big pieces


## [v6feel] Screen shake (honours the Shake setting and Reduced motion, as the flat camera did).
func add_trauma(amount: float) -> void:
	if float(_setting("shake_intensity", 1.0)) > 0.0 and not bool(_setting("reduced_motion", false)):
		_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _setting(n: String, d: Variant) -> Variant:
	var s: Node = get_node_or_null("/root/Settings")
	return s.get(n) if s and s.get(n) != null else d


## Re-centres the frame behind the target's facing `fwd` and snaps the camera into place.
func reset_frame(fwd: Vector3) -> void:
	if target == null:
		return
	var u: Vector3 = surface.up_at(target.global_position)
	var b: Basis = SphereMath.basis_from_up_fwd(u, fwd)
	frame = b
	_last_up = u
	_auto_off = 0.0  # [lumicam] the view is exactly behind `fwd`
	_stick_ref = Vector2.ZERO
	snap()


func snap() -> void:
	if target == null:
		return
	var u: Vector3 = surface.up_at(target.global_position)
	_focus = target.global_position + u * 1.1
	_arm = distance
	_soft = distance
	_mode_t = 1.0 if view == "command" else 0.0
	# [lumicam] No lead and no turn carried over (a placement, a film's hand-back, a hop between towns).
	lead = Vector3.ZERO
	_lead_v = Vector3.ZERO
	_auto_rate = 0.0
	_follow_w = 0.0
	update_camera(0.0)


## Motion belongs to the view that received it. A paused menu may open
## and close without a single camera tick in between.
func _clear_look() -> void:
	_yaw_acc = 0.0
	_yaw_rate = 0.0
	_gesture_frame = -1
	_look_pending = Vector2.ZERO
	_look_v = Vector2.ZERO


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_clear_look()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or target is ChaseFocus:
		return
	if view == "follow" and _wheel(event) and bool(_setting("mouse_only", false)):
		return  # the wheel hops and opens the bar there (ui/mouse_bar.gd), which has the zoom
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m: InputEventMouseMotion = event
		var signs: Vector2 = SphereInput.look_signs()
		_look_pending += SphereInput.mouse_look(m, signs.y, signs.x) * float(_setting("mouse_sensitivity", 0.003))  # [input] screen pixels: one turn in a window, full screen, any UI scale
		_looked()
	elif event is InputEventPanGesture:  # [g9] two fingers on a trackpad
		var pg: InputEventPanGesture = event
		if not _gesture_twice(pg.delta):
			_zoom_by(exp(clampf(pg.delta.y, -4.0, 4.0) * PAN_ZOOM))
	elif event is InputEventMagnifyGesture:  # [g9] pinch
		var mg: InputEventMagnifyGesture = event
		if not _gesture_twice(Vector2(mg.factor, 0.0)):
			_zoom_by(1.0 / clampf(mg.factor, 0.5, 2.0))
	elif InputMap.has_action("lens_view") and Settings.just_pressed(event, "lens_view") and view == "follow":  # [orbE]
		lens_view = not lens_view
	elif Settings.just_pressed(event, "zoom_in"):
		if view == "command":
			command_height = maxf(min_command, command_height * 0.85)
		else:
			distance = maxf(min_distance, distance * 0.88)
	elif Settings.just_pressed(event, "zoom_out"):
		if view == "command":
			command_height = minf(max_command, command_height * 1.18)
		else:
			distance = minf(max_distance, distance * 1.13)


static func _wheel(event: InputEvent) -> bool:
	return event is InputEventPanGesture or (event is InputEventMouseButton \
		and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])


## Camera distance (Command view: height) times f, inside the limits.
func zoom_by(f: float) -> void:
	if view == "command":
		command_height = clampf(command_height * f, min_command, max_command)
	else:
		distance = clampf(distance * f, min_distance, max_distance)


## [g9] Zoom by a factor (over 1 = further out), in either view.
func _zoom_by(f: float) -> void:
	if view == "command":
		command_height = clampf(command_height * f, min_command, max_command)
	else:
		distance = clampf(distance * f, min_distance, max_distance)


## [g9] The engine hands every trackpad gesture to the window twice in one frame (ui/globe_view.gd
## found it): the second copy is dropped.
func _gesture_twice(v: Vector2) -> bool:
	var f: int = Engine.get_process_frames()
	if f == _gesture_frame and v.is_equal_approx(_gesture_val):
		_gesture_frame = -1
		return true
	_gesture_frame = f
	_gesture_val = v
	return false


## [orbC] Pan the Command view: v = stick/keys (x right, y down = toward the screen's bottom),
## at a speed that grows with height, along the camera frame on the planet.
func pan_command(v: Vector2, delta: float) -> void:
	if view != "command" or target == null or v == Vector2.ZERO:
		return
	if command_focus == Vector3.ZERO:
		command_focus = surface.up_at(target.global_position)
	var move: Vector3 = frame.x * v.x + frame.z * v.y
	var m: Vector3 = SphereMath.tangent(move, command_focus)
	if m.length() < 1e-5:
		return
	var dist: float = command_height * 1.2 * delta * minf(v.length(), 1.0)
	var adv: Array = SphereMath.advance(command_focus, m.normalized(), dist / surface.radius)
	command_focus = adv[0]


func recenter_command() -> void:
	command_focus = Vector3.ZERO


## Yaw the frame about the local up (radians, positive = turn left).
func add_yaw(a: float) -> void:
	frame = (Basis(frame.y, a) * frame).orthonormalized()
	_yaw_acc += a


## [lumicam] The frame the view is drawn in: `frame` turned by the view's own lazy turn.
func view_frame() -> Basis:
	return frame if _auto_off == 0.0 else (Basis(frame.y, _auto_off) * frame).orthonormalized()


## [lumicam] The player looked (mouse or right stick): the lazy follow stops at once and waits.
func _looked() -> void:
	_manual_t = manual_hold
	_since_look = 0.0
	_auto_rate = 0.0
	_follow_w = 0.0


## [lumicam] The view's own turn (radians, + = left); `frame` and the keys stay as they are.
func _turn_view(a: float) -> void:
	_auto_off = wrapf(_auto_off + a, -PI, PI)
	_yaw_acc += a  # the whiskers lead a turn whoever makes it


## [lumicam] Hands the view's own turn over to `frame`: from here on the keys / stick are read in
## the view the player sees. Changes nothing on screen.
func _fold(most: float = TAU) -> void:
	var a: float = clampf(_auto_off, -most, most)
	if a != 0.0:
		frame = (Basis(frame.y, a) * frame).orthonormalized()
		_auto_off -= a


## [lumicam] The target's movement input in the camera's frame (x right, y back), or null when it
## does not steer by the camera (no input, or a world-space mover such as the autoplay bot).
func _stick_local() -> Variant:
	if target == null or not ("input" in target):
		return null
	var inp: Object = target.get("input")
	if inp == null or not inp.has_method("get_world_move") or inp.get("world_space") == true:
		return null
	var v: Vector3 = inp.call("get_world_move", 0.0)
	return Vector2(v.x, v.z)


## [lumicam] Folds the view's turn into `frame` as the movement input turns or is let go, and
## whenever the keys are not read in this view at all.
func _latch(stick: Variant) -> void:
	if stick == null or view != "follow" or lens_view or not input_enabled:
		_fold()
		_stick_ref = Vector2.ZERO
		return
	var s: Vector2 = stick
	if s.length() < STICK_DEAD:
		_fold()
		_stick_ref = Vector2.ZERO
		return
	if _stick_ref == Vector2.ZERO:
		_fold()
	else:
		_fold(absf(s.angle_to(_stick_ref)) * FOLD_GAIN)
	_stick_ref = s


func _scooping() -> bool:
	var inp: Object = target.get("input") if target != null and "input" in target else null
	return inp != null and inp.has_method("scoop_held") and bool(inp.call("scoop_held"))


## 1 inside `inner` radians, 0 past `outer`, eased between.
static func _cone_w(ang: float, inner: float, outer: float) -> float:
	return 1.0 - smoothstep(inner, outer, absf(ang))


func _process(delta: float) -> void:
	update_camera(delta)


## [lumicam] The fold also runs here, before Lumi's own physics step reads `frame` (priority -1): a
## key pressed this frame is read in the view on screen from its very first tick.
func _physics_process(_delta: float) -> void:
	if target != null and camera != null:
		_latch(_stick_local())


func update_camera(delta: float) -> void:
	if target == null or camera == null:
		_restore_posts(_masked_posts.keys())
		return
	var t0: int = Time.get_ticks_usec()
	var model := target.get("model") as PatchModel if "model" in target else null
	var follow := input_enabled and camera.current and view == "follow" and not lens_view \
		and _mode_t <= 0.05 and model != null and model.is_visible_in_tree()
	_post_bodies.clear()
	if follow:
		for body: StaticBody3D in get_tree().get_nodes_in_group(&"yard_post_body"):
			if body.get_viewport() == get_viewport() and body.is_visible_in_tree():
				_post_bodies.append(body.get_rid())
	_update_camera(delta)
	# Also while a card or a line holds his controls: the picture still shows him.
	var on_him := camera.current and view == "follow" and not lens_view and _mode_t <= 0.05 and model != null
	FloraKit.set_sight(camera.global_position.distance_to(target.global_position) if on_him else 0.0)
	_see_into(camera.current and view == "follow" and not lens_view and _mode_t <= 0.05)
	if follow:
		_clear_sight(model, delta)
	elif not _masked_posts.is_empty():
		_restore_posts(_masked_posts.keys())
	cost_us = Time.get_ticks_usec() - t0


func _exit_tree() -> void:
	FloraKit.set_sight(0.0)
	_restore_posts(_masked_posts.keys())
	_see_into(false)


func _restore_posts(posts: Array, delta: float = 0.0) -> void:
	for post in posts:
		if is_instance_valid(post):
			var state: Dictionary = _masked_posts[post]
			state.hold -= delta
			if delta > 0.0 and state.hold > 0.0:
				continue
			_post_layers(post, state.layers)
		_masked_posts.erase(post)


## [h4] What hangs on a post (the scale's hand and lettering: meta "sight_parts") goes with it.
static func _post_layers(post: MeshInstance3D, layers: int) -> void:
	LiveLayers.put(post, layers)
	for part: Variant in post.get_meta("sight_parts", []):
		if is_instance_valid(part):
			LiveLayers.put(part as VisualInstance3D, layers)


## A thin prop shouldn't shorten or pitch the arm. Instead, let only
## the upright kit mesh pass out of view when it crosses the pilot or
## his working hand. No physics queries or changes to its power state.
func _clear_sight(model: PatchModel, delta: float) -> void:
	var eye := camera.global_position
	var frame_inv := view_frame().transposed()
	var pilot := frame_inv * (target.global_position + frame.y * 0.78 - eye)
	var pulling := model._beam_target is Vector3
	var pickup := frame_inv * ((model._beam_target as Vector3) - eye) if pulling else pilot
	var left := _masked_posts.keys()
	for post: MeshInstance3D in get_tree().get_nodes_in_group(&"yard_sight_post"):
		if not post.is_visible_in_tree() or post.get_viewport() != get_viewport():
			continue
		var foot := frame_inv * (post.global_position - eye)
		if foot.z >= -0.05 or foot.z <= pilot.z:
			continue
		var masked := _masked_posts.has(post)
		var height := post.get_aabb().end.y
		var nearest := Vector3(foot.x, clampf(0.0, foot.y, foot.y + height), foot.z)  # to the eye
		var edge := absf(foot.x) > -foot.z * (POST_EDGE - (0.06 if masked else 0.0))
		var close := nearest.length() < (POST_EDGE_M if edge else POST_NEAR_M) + (0.15 if masked else 0.0)
		if not close and not _post_crosses(foot, height, pilot, pickup, masked):
			continue
		if masked:
			left.erase(post)
		else:
			_masked_posts[post] = {"layers": post.layers, "hold": 0.0}
			_post_layers(post, 1 << (POST_LAYER - 1))
		# Keep that same post out across the small gap between pulls,
		# even as each piece leaves the ground and enters the hopper.
		if pulling:
			_masked_posts[post].hold = 0.2
	_restore_posts(left, delta)


## In the camera's level surface frame, project the two sight lines
## onto the plane through the post. The lens can already see over a
## short sign. A little extra clearance on release avoids edge chatter.
static func _post_crosses(foot: Vector3, height: float, pilot: Vector3, pickup: Vector3, masked: bool) -> bool:
	var t := foot.z / pilot.z
	var a := pilot * t
	var b := pickup * (foot.z / pickup.z) if pickup.z < foot.z else a
	var w := clampf((foot.x - a.x) / (b.x - a.x), 0.0, 1.0) if absf(a.x - b.x) > 0.001 else 0.0
	var at := a.lerp(b, w) - foot
	var margin := 0.14 + 0.48 * t + (0.12 if masked else 0.0)
	return absf(at.x) < margin and at.y + margin > 0.0 and at.y - margin < height


func _update_camera(delta: float) -> void:
	var tp: Vector3 = target.global_position
	var chasing := target is ChaseFocus
	if view != "command":
		command_focus = Vector3.ZERO  # [orbC]
	elif command_focus != Vector3.ZERO:
		tp = surface.ground(command_focus)  # [orbC] panned away from Lumi
	var u: Vector3 = surface.up_at(tp)
	if _last_up == Vector3.ZERO:
		_last_up = u
	frame = SphereMath.transport(frame, _last_up, u)
	# Re-orthonormalise around the exact up so float drift can never tilt the horizon.
	frame = SphereMath.basis_from_up_fwd(u, -frame.z)
	_last_up = u
	# Look input.
	_manual_t = maxf(0.0, _manual_t - delta)
	_since_look = minf(_since_look + delta, 1000.0)
	if chasing:
		_look_pending = Vector2.ZERO  # no smoothed mouse motion left from boarding
	if input_enabled and not chasing and not InputGuard.behind():  # a controller goes on sending behind another window
		var look: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down") if InputMap.has_action("look_left") else Vector2.ZERO
		if look != Vector2.ZERO:
			_looked()
		var ss: float = float(_setting("stick_sensitivity", 1.0))
		var signs: Vector2 = SphereInput.look_signs()
		# [g9] A small push of the stick turns slowly (fine aim), a full push as fast as before, and
		# the turn eases in and out over about a tenth of a second instead of starting at full rate.
		look = SphereInput.look_curve(look)
		_look_v = _look_v.lerp(look, SphereMath.damp(16.0, delta)) if delta > 0.0 else look
		if _look_v.length_squared() < 1e-6:
			_look_v = Vector2.ZERO
		var turn: float = -_look_v.x * 2.6 * delta * ss * signs.x
		add_yaw(turn)
		look_yaw += turn
		pitch -= _look_v.y * 1.8 * delta * ss * signs.y
	else:
		_look_v = Vector2.ZERO
	if _look_pending != Vector2.ZERO:
		var take: Vector2 = _look_pending * clampf(delta * 18.0, 0.0, 1.0) if _setting("mouse_smoothing", false) else _look_pending
		add_yaw(-take.x)
		look_yaw += -take.x
		pitch -= take.y
		_look_pending -= take
		if _look_pending.length_squared() < 1e-8:
			_look_pending = Vector2.ZERO
	if lens_view and view == "follow":  # [orbE] the lens looks level and up as well
		pitch = clampf(pitch, -0.9, 0.6)
	else:
		pitch = clampf(pitch, -1.35, -0.06)
	# Boost: lazily swing behind the heading, pull back, widen the lens. The player's own say in it:
	# Camera follow (0: the view turns only by hand), Boost camera, and none of it with Reduced motion.
	var still: bool = bool(_setting("reduced_motion", false))
	var follow_k: float = maxf(0.0, float(_setting("camera_follow", 1.0)))
	var boost_k: float = 0.0 if still else clampf(float(_setting("boost_camera", 1.0)), 0.0, 1.0)
	var boost: float = 0.0
	var spd: float = 0.0
	# [g9] Lumi's motor is `sphere_motor` (the walker demo's is `motor`): the camera only knew the
	# demo's name, so in the game none of the boost's camera work ever ran.
	var motor: SphereMotor = null
	if "sphere_motor" in target:
		motor = target.get("sphere_motor") as SphereMotor
	elif "motor" in target:
		motor = target.get("motor") as SphereMotor
	if motor:
		boost = motor.boost_t
		spd = motor.hv.length()
	_boost_fx = lerpf(_boost_fx, boost, SphereMath.damp(3.0, delta))
	# [lumicam] The view's own turns below go into `_auto_off`; a held key keeps its way on the ground.
	var stick: Variant = _stick_local()
	_latch(stick)
	var vf: Basis = view_frame()
	var head_ang: float = 0.0
	if motor and spd > 1.0:
		head_ang = (-vf.z).signed_angle_to(SphereMath.tangent_dir(motor.hv, u, -vf.z), u)
	if motor and spd > 1.0 and _manual_t <= 0.0 and view == "follow" and boost > 0.05 and not still:
		_turn_view(clampf(head_ang, -1.0, 1.0) * minf(1.0, follow_rate * follow_k * boost * boost * delta) * _cone_w(head_ang, BOOST_CONE_IN, BOOST_CONE_OUT))
	# [lumicam] The lazy follow while he walks.
	var lazy: bool = motor != null and delta > 0.0 and view == "follow" and not lens_view and input_enabled \
			and boost <= 0.05 and spd > FOLLOW_MIN_SPEED and _since_look >= FOLLOW_IDLE_S and not _scooping() \
			and not still and follow_k > 0.0
	_follow_w = move_toward(_follow_w, 1.0 if lazy else 0.0, delta * (FOLLOW_EASE if lazy else 4.0))
	var rate_to: float = 0.0
	if lazy:
		rate_to = follow_k * clampf(head_ang * FOLLOW_RATE, -FOLLOW_MAX, FOLLOW_MAX) * _cone_w(head_ang, FOLLOW_CONE_IN, FOLLOW_CONE_OUT) \
				* clampf((spd - FOLLOW_MIN_SPEED) / 1.5, 0.0, 1.0)
	rate_to *= smoothstep(0.0, 1.0, _follow_w)
	_auto_rate = lerpf(_auto_rate, rate_to, SphereMath.damp(3.0, delta)) if delta > 0.0 else 0.0
	if still or absf(_auto_rate) < 1e-5 or follow_k <= 0.0:
		_auto_rate = 0.0
	_turn_view(_auto_rate * delta)
	if stick == null:
		_fold()  # nothing reads the keys in this view: the turn is the frame's at once (as before)
	vf = view_frame()
	# Focus: smoothed in world space; tangent lag is bounded so a boost never loses Lumi.
	var want: Vector3 = tp + u * 1.1
	if view == "follow" and not lens_view:
		want += follow_focus_offset
	# [v11jump] A hop is Lumi's, not the view's: the camera leaves out most of the rise, so jumping
	# again and again does not bob the picture (queasy for children).
	if view != "command" and target.has_method("hop_lift"):
		want -= u * float(target.call("hop_lift")) * HOP_KEEP_OUT
	if _focus == Vector3.ZERO or delta <= 0.0:
		_focus = want
	else:
		# [v6feel] Along the ground it keeps up closely; up and down it follows softly, so a hop over
		# a kerb or a landing is a gentle rise of the view, not a bump.
		var gap: Vector3 = want - _focus
		var gap_up: Vector3 = u * gap.dot(u)
		_focus += (gap - gap_up) * SphereMath.damp(14.0, delta) + gap_up * SphereMath.damp(7.0, delta)
		var lag: Vector3 = want - _focus
		# The ship can descend tens of metres per second. The walk's
		# allowance of 2.5 m would push its gear off the bottom edge.
		var max_lag := 0.65 * (1.0 - (target as ChaseFocus).settle) if chasing else 2.5
		if lag.length_squared() > max_lag * max_lag:
			_focus = want - lag.normalized() * max_lag
	# [lumicam] The look point's lead, from his speed over the ground, split along the view.
	var lead_to := Vector3.ZERO
	if motor and view == "follow" and not lens_view:
		var lv: Vector3 = SphereMath.tangent(motor.hv, u) * LEAD_S
		lead_to = -vf.z * clampf(lv.dot(-vf.z), -LEAD_BACK, LEAD_AHEAD) + vf.x * clampf(lv.dot(vf.x), -LEAD_SIDE, LEAD_SIDE)
	if delta <= 0.0:
		lead = Vector3.ZERO
		_lead_v = Vector3.ZERO
	else:
		_lead_spring(lead_to, delta)
		lead = SphereMath.tangent(lead, u)
		_lead_v = SphereMath.tangent(_lead_v, u)
	var mode_to: float = 1.0 if view == "command" else 0.0
	var cut: bool = still and _mode_t != mode_to  # Reduced motion: the Command view is a cut, not a flight
	if cut:
		_mode_t = mode_to
		_focus = want
	elif delta > 0.0:
		_mode_t = move_toward(_mode_t, mode_to, delta * 1.6)
	var e: float = _mode_t * _mode_t * (3.0 - 2.0 * _mode_t)
	var fu: Vector3 = surface.up_at(_focus)
	if delta > 0.0:  # [g9] how fast the view is turning (rad/s, eased)
		_yaw_rate = lerpf(_yaw_rate, clampf(_yaw_acc / delta, -6.0, 6.0), SphereMath.damp(20.0, delta))
	_yaw_acc = 0.0
	_find_view_walls(chasing)
	# Follow pose (spring-arm collision against walls and props, never below the ground).
	var want_d: float = distance * (1.0 + BOOST_BACK * _boost_fx * boost_k)
	var flat_dir: Vector3 = (vf.z * cos(pitch) - vf.y * sin(pitch)).normalized()
	# Placed (a landing, Continue), it stands at the slope it would climb to: starting level, a wall behind
	# him left the lens in his head and him out of the picture for up to 1.4 s. That holds until he moves
	# or the view is turned: after Continue a base's machines come some frames after him.
	if delta <= 0.0:
		_placed_at = tp
		_placed_look = vf.z
		_placed_pitch = pitch
	elif _placed_at.is_finite() and (tp.distance_squared_to(_placed_at) > 0.09 or vf.z.dot(_placed_look) < 0.9999 or pitch != _placed_pitch):
		_placed_at = Vector3.INF
		turn_to_room = false
	var placed := _placed_at.is_finite() and not chasing
	if (delta > 0.0 or placed) and view == "follow" and not lens_view:
		# [v6feel] How much steeper the view must be for a usable arm (0 when the plain one is fine).
		var tilt_to: float = 0.0
		# [g9] Not for a post: the arm looks past those (a lamp post behind him pitched the view down).
		# Nor for a machine he built, while a close view fits in front of it: straight down on his
		# own yard at every machine is worse than a near one.
		var flat_d := _collide(_focus, flat_dir, want_d)
		var at_machine := flat_d < want_d and flat_d >= _view_wall_hit(_focus, flat_dir, want_d)
		var by_machine := at_machine and flat_d >= VIEW_WALL_NEAR
		_over_machine = lerpf(_over_machine, 1.0 if at_machine and not by_machine else 0.0, 1.0 if placed else SphereMath.damp(3.0, delta))
		if flat_d < minf(want_d, TILT_BELOW_M) and not by_machine and not _thin_block(flat_dir, want_d):
			var best_d: float = 0.0
			# [v6feel] Up to nearly overhead: backed against a tall wall, every slope still hit it and
			# the camera sat in his head (arm 0.6 m, Lumi hidden).
			# In small steps: 0.3 apart, it often went well past the first view with room.
			for extra: float in [0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.2, 1.6]:
				var pt: float = maxf(pitch - extra, TILT_MAX)
				var dt_: float = _collide(_focus, (vf.z * cos(pt) - vf.y * sin(pt)).normalized(), want_d)
				if dt_ > best_d + 0.3:
					best_d = dt_
					tilt_to = pitch - pt
				if dt_ >= minf(want_d, OVER_MACHINE_NEAR if at_machine else TILT_BELOW_M + 0.6):
					break
		if placed and turn_to_room and tilt_to > STEEP_CLIMB:
			for turn: float in ROOM_TURNS:
				if _collide(_focus, Basis(vf.y, turn) * flat_dir, want_d, true) >= minf(want_d, TILT_BELOW_M + 0.6):
					frame = (Basis(frame.y, turn) * frame).orthonormalized()
					vf = view_frame()
					_placed_look = vf.z
					tilt_to = 0.0
					_tilt = 0.0
					_over_machine = 0.0
					break
		var at_once := placed and (delta <= 0.0 or tilt_to > _tilt)  # over a wall; a shelf hides nobody, so it eases
		var in_rate := TILT_IN_RATE if tilt_to > 0.0 else BENCH_IN_RATE
		if not chasing and follow_focus_offset == Vector3.ZERO:
			tilt_to = maxf(tilt_to, _bench_tilt(vf, want_d, motor.hv if motor else Vector3.ZERO))
		# A glance past the shelf used to start the full climb in one frame.
		# Ease the angular speed too. The hard wall sweep below stays immediate.
		if at_once:
			_tilt = maxf(0.0, tilt_to)
			_tilt_rate = 0.0
		else:
			var change := (tilt_to - _tilt) * SphereMath.damp(5.0 if tilt_to > _tilt else 1.5, delta)
			var rate := clampf(change / delta, -TILT_OUT_RATE, in_rate)
			_tilt_rate = move_toward(_tilt_rate, rate, TILT_ACCEL * delta)
			_tilt = maxf(0.0, _tilt + _tilt_rate * delta)
	else:
		_tilt_rate = 0.0
		_over_machine = 0.0
		if delta <= 0.0:
			_tilt = 0.0
	# Behind a machine he built the view comes in close and looks a little ahead of him. It used to
	# climb to the full distance: a small Lumi seen from straight above, and no horizon.
	want_d = lerpf(want_d, minf(want_d, OVER_MACHINE_M), _over_machine)
	var pitch_v: float = maxf(pitch - _tilt, TILT_MAX)
	var dir: Vector3 = (vf.z * cos(pitch_v) - vf.y * sin(pitch_v)).normalized()
	var d: float = _collide(_focus, dir, want_d, false)  # walls: the hard limit
	var d_p: float = _collide(_focus, dir, want_d, true) if d > PROP_NEAR else d  # [lumicam] and props
	if delta <= 0.0:
		_soft = want_d
		_prop_cut = want_d - d_p if d_p < d - 0.05 and not _thin_block(dir, want_d, -1.0, true) else 0.0  # a prop nearer than any wall
		_arm = minf(d, want_d - _prop_cut)
	else:
		# [v6feel] Whiskers: where the arm would be cut if the view turned a little or a roof came
		# over. The soft arm eases toward that (in quickly, out gently), so most walls pull the
		# camera in before they can cut the view; the centre sweep stays the hard limit.
		var up_dir: Vector3 = Basis(vf.x, -WHISKER) * dir
		var d_u: float = _collide(_focus, up_dir, want_d)
		var d_raw: float = d
		if d < want_d and _thin_block(dir, want_d):
			d = want_d  # something small crossing the line (a post, a planter's end): look past it
		if d_u < want_d and _thin_block(up_dir, want_d):
			d_u = want_d
		# [g9] A fan of whiskers either side, from the widest in. Each lets the soft arm be longer
		# than its own clear length by FAN_SLACK m per radian it stands off the arm: as a wall comes
		# round, the arm shortens steadily (the nearer the wall to the line, the less slack) and is
		# already short when the centre sweep meets it. One wide pair with 1.2 m of slack left that
		# much to be cut off in a single frame (pops of 0.5 to 1.7 m), and halved the arm all along
		# any wall he walked beside. A whisker counts when the next one out on its side is cut as
		# well (the widest always counts): a post meets one whisker and is looked past.
		var soft_to: float = d_u + 0.6
		var fan_d: Array = []
		for sgn: float in [1.0, -1.0]:
			var outer_cut: bool = true
			for a: float in FAN:
				var dw: float = _collide(_focus, Basis(vf.y, a * sgn) * dir, want_d)
				if dw < want_d and outer_cut:
					# Turning toward this side, the arm is treated as FAN_LEAD_S further round already.
					var turn_lead: float = absf(_yaw_rate) * FAN_LEAD_S if _yaw_rate * sgn > 0.0 else 0.0
					var off: float = maxf(0.0, a - turn_lead)
					soft_to = minf(soft_to, dw + FAN_SLACK * off + FAN_SLACK_WIDE * off * off)
				outer_cut = dw < want_d
				fan_d.append(snappedf(dw, 0.1))
		dbg = [snappedf(d_raw, 0.01), snappedf(d, 0.01), snappedf(d_u, 0.01), fan_d, snappedf(soft_to, 0.01), snappedf(_soft, 0.01)]
		soft_to = clampf(soft_to, minf(want_d, 1.7), want_d)  # [g9] the floor was 2.4 m: a wall nearer than that still cut the rest in one frame
		_soft = lerpf(_soft, soft_to, SphereMath.damp(14.0 if soft_to < _soft else 3.0, delta))
		# [lumicam] A prop across the arm (not a post): come in front of it, eased and rate-limited.
		var cut_to: float = 0.0
		if d_p < d_raw - 0.05 and not _thin_block(dir, want_d, _arm, true):  # a prop, nearer than any wall
			cut_to = want_d - d_p
		_prop_clear_t = _prop_clear_t + delta if cut_to < _prop_cut - 0.05 else 0.0
		if cut_to > _prop_cut and not _free_at(global_position, 0.2, collide_mask | prop_mask):
			_prop_cut = minf(cut_to, _prop_cut + PROP_IN_FAST * delta)  # in it already: out of it quickly
		elif cut_to > _prop_cut:
			_prop_cut = minf(lerpf(_prop_cut, cut_to, SphereMath.damp(10.0, delta)), _prop_cut + PROP_IN_RATE * delta)
		else:
			var ease_in: float = smoothstep(PROP_HOLD_S, PROP_HOLD_S + 0.6, _prop_clear_t)
			_prop_cut = lerpf(_prop_cut, cut_to, SphereMath.damp(2.5 * ease_in, delta))
		var arm_to: float = minf(minf(_soft, d), want_d - _prop_cut)
		_arm = minf(d, lerpf(_arm, arm_to, SphereMath.damp(18.0 if arm_to < _arm else 10.0, delta)))
	var p_follow: Vector3 = _focus + dir * _arm
	var alt: float = surface.altitude(p_follow)
	if alt < 0.45:
		p_follow += surface.up_at(p_follow) * (0.45 - alt)
	var look_follow: Vector3 = _focus + lead
	var follow := view == "follow" and not lens_view and _mode_t < 0.05
	if follow and not chasing and (prop_mask & PhysLayers.PROP) != 0 and follow_focus_offset == Vector3.ZERO:
		var chest := tp + u * 0.6
		_shelter_reach = _shelter_limit(chest, p_follow, delta)
		if is_finite(_shelter_reach):
			p_follow = chest.move_toward(p_follow, _shelter_reach)
			# Slide up the rear wall as the arm closes. Otherwise the eye
			# crosses the back of Lumi's head before the wall tilt catches up.
			if _shelter_reach < HIDE_OUT_M:
				var side := SphereMath.tangent(p_follow - chest, u)
				var height := sqrt(maxf(0.0, HIDE_OUT_M * HIDE_OUT_M - side.length_squared()))
				var raised := chest + side + u * height
				var room := _shelter_limit(chest, raised, 0.0)
				p_follow = chest.move_toward(raised, room) if is_finite(room) else raised
			look_follow = chest.lerp(look_follow, smoothstep(1.5, 3.0, _shelter_reach))
	elif follow and chasing and (target as ChaseFocus).boards:
		var keel := tp - u * 1.5  # the ship's lower half: the view above it already looks over the board
		_shelter_reach = _shelter_limit(keel, p_follow, delta)
		if is_finite(_shelter_reach):
			p_follow = _focus.lerp(p_follow, minf(1.0, _shelter_reach / maxf(0.1, keel.distance_to(p_follow))))
	else:
		_shelter_reach = INF
	_hide_target(follow, p_follow.distance_to(tp + u * 0.6))
	# Command pose: high above the local area looking down, screen-up = frame forward.
	if view != "command" or delta <= 0.0 or _mode_t < 0.05:
		_command_h = command_height
	else:  # each step of the wheel was a jump: it glides, and the last of it never drags on
		_command_h = lerpf(_command_h, command_height, 1.0 - exp(-10.0 * delta))
		if absf(_command_h - command_height) < 0.002 * command_height:
			_command_h = command_height
	var p_cmd: Vector3 = _focus + fu * _command_h * cos(command_tilt) + vf.z * _command_h * sin(command_tilt)
	var look_cmd: Vector3 = _focus - vf.z * _command_h * 0.12
	var pos: Vector3 = p_follow.lerp(p_cmd, e)
	var look_at_p: Vector3 = look_follow.lerp(look_cmd, e)
	global_position = pos
	var up_ref: Vector3 = surface.up_at(pos)
	if follow and _over_machine > 0.01:
		var down := asin(clampf(-(look_at_p - pos).normalized().dot(up_ref), -1.0, 1.0))
		var lift := OVER_MACHINE_LIFT * _over_machine * smoothstep(0.6, 1.1, down)
		look_at_p = pos + (look_at_p - pos).rotated(vf.x, lift)
	# Straight-down views use frame forward as the screen's up; otherwise the local up (level horizon).
	var fwd_v: Vector3 = (look_at_p - pos).normalized()
	if absf(fwd_v.dot(up_ref)) > 0.995:
		up_ref = -vf.z
	camera.global_transform = Transform3D(Basis.looking_at(fwd_v, up_ref), pos)
	_lens_pose(u)  # [orbE]
	# [v6feel] Shake.
	_trauma = 0.0 if still else maxf(0.0, _trauma - delta * 1.6)
	_noise_t += delta * 40.0
	var sh: float = _trauma * _trauma * float(_setting("shake_intensity", 1.0))
	camera.h_offset = sin(_noise_t * 1.3) * 0.25 * sh
	camera.v_offset = sin(_noise_t * 1.7 + 2.0) * 0.25 * sh
	if sh > 0.0005:
		camera.global_transform = camera.global_transform * Transform3D(Basis(Vector3(0, 0, 1), sin(_noise_t * 0.9 + 5.0) * 0.03 * sh), Vector3.ZERO)
	var base_fov: float = float(_setting("fov", fov))
	var fov_to: float = base_fov + BOOST_LENS * _boost_fx * boost_k - 8.0 * e
	if delta > 0.0:
		camera.fov = fov_to if cut else lerpf(camera.fov, fov_to, SphereMath.damp(6.0, delta))
	else:
		camera.fov = base_fov


## Project the shelf onto the horizontal sight line. Ease the clearance
## across its ends, so a step at the corner cannot repeatedly pull the
## view up and down. The normal wall sweeps still check the lifted arm.
func _bench_tilt(vf: Basis, reach: float, velocity := Vector3.ZERO) -> float:
	if not is_instance_valid(bench_board) or not bench_board.is_inside_tree():
		return 0.0
	var board := bench_board.global_transform
	if board.origin.distance_squared_to(_focus) > 81.0 or not bench_board.is_visible_in_tree():
		return 0.0
	# Shelf centre and half width in the local space of the bench's Upper part (YardModels).
	var shelf := board * Vector3(0, 1.84, -0.32) - _focus
	var across := board.basis.x.dot(vf.x)
	if absf(across) < 0.16:
		return 0.0
	var tilt := _shelf_angle(shelf, board.basis.x, across, vf, reach)
	# The arm takes nearly half a second to rise. At a walk Lumi can pass
	# the end post before the damped focus even reaches it. Look ahead
	# along the back of the bench only. Walking up to it to buy something
	# or stepping out of its shadow should never tip the camera.
	var along := velocity.dot(board.basis.x)
	var relative := board.origin - target.global_position
	var toward := relative.dot(board.basis.x)
	if absf(along) < 0.15 or along * toward <= 0.0 or relative.dot(board.basis.z) < 0.43:
		return tilt
	var early := clampf(along * 0.28, -1.20, 1.20)
	var advance := board.basis.x * clampf(early, minf(0.0, toward), maxf(0.0, toward))
	var lag := SphereMath.tangent(target.global_position - _focus, vf.y)
	var next := _shelf_angle(shelf - lag - advance, board.basis.x, across, vf, reach)
	return maxf(tilt, next)


func _shelf_angle(shelf: Vector3, axis: Vector3, across: float, vf: Basis, reach: float) -> float:
	var x := clampf(-shelf.dot(vf.x) / across, -1.06, 1.06)
	var rim := shelf + axis * x
	var depth := rim.dot(vf.z)
	var end := minf(7.2, reach * cos(pitch))
	var weight := smoothstep(0.16, 0.6, absf(across)) * smoothstep(-0.02, 0.38, depth)
	weight *= 1.0 - smoothstep(end - 0.7, end, depth)
	weight *= 1.0 - smoothstep(0.08, 0.66, absf(rim.dot(vf.x)))
	# See over the raised shelf lip to the middle of the pilot, a little
	# below the camera's normal focus. A high view already clears it.
	var angle := atan2(rim.dot(vf.y) + 0.52, maxf(0.12, depth - 0.15))
	return weight * clampf(minf(angle, 1.1) + pitch, 0.0, 0.84)


## [lumicam] A critically damped spring (the usual smooth-damp) carries `lead` toward `to`: it eases
## out, eases in and never passes it.
func _lead_spring(to: Vector3, delta: float) -> void:
	var omega: float = 2.0 / (LEAD_SMOOTH_IN if to.length() > lead.length() else LEAD_SMOOTH_OUT)
	var x: float = omega * delta
	var ex: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: Vector3 = lead - to
	var temp: Vector3 = (_lead_v + change * omega) * delta
	_lead_v = (_lead_v - temp * omega) * ex
	lead = to + (change + temp) * ex


## [orbE] Lens view: the camera at the model's lens point, looking along the frame with pitch.
func _lens_pose(u: Vector3) -> void:
	if _near0 < 0.0:
		_near0 = camera.near
	var model: Node3D = target.get("model") as Node3D if "model" in target else null
	if not lens_view or view != "follow" or model == null:
		camera.near = _near0
		return
	var lp: Variant = model.get("lens_point")
	var eye: Vector3 = model.to_global(lp if lp is Vector3 else Vector3(0, 0.78, -0.3))
	var look: Vector3 = (-view_frame().z * cos(pitch) + u * sin(pitch)).normalized()
	camera.global_transform = Transform3D(Basis.looking_at(look, u), eye)
	camera.near = 0.32  # look past the lens housing itself (as the flat lens view)


## Spring-arm: the longest clear distance along `dir` from `from` (sphere sweep, radius 0.3).
## [lumicam] `props`: street props count as well, from PROP_NEAR out.
func _collide(from: Vector3, dir: Vector3, length: float, props: bool = false) -> float:
	if not is_inside_tree():
		return length
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return length
	if _sweep_q == null:  # [g9] one query kept (seven sweeps a frame made seven shapes a frame)
		_sweep_q = PhysicsShapeQueryParameters3D.new()
		_sweep_ball = SphereShape3D.new()
		_sweep_ball.radius = 0.3
		_sweep_q.shape = _sweep_ball
	var q: PhysicsShapeQueryParameters3D = _sweep_q
	q.collision_mask = collide_mask
	q.transform = Transform3D(Basis(), from)
	q.motion = dir * length
	var r: PackedFloat32Array = space.cast_motion(q)
	var d: float = length if r.size() < 2 or r[0] >= 1.0 else maxf(0.6, length * r[0] - 0.1)
	d = _view_wall_hit(from, dir, d)
	if props and prop_mask != 0 and d > PROP_NEAR + 0.1:  # [lumicam] props, from PROP_NEAR out
		q.collision_mask = prop_mask
		q.transform = Transform3D(Basis(), from + dir * PROP_NEAR)
		q.motion = dir * (d - PROP_NEAR)
		# The angled bin post can hit the centre and one side sweep
		# together, looking like a wall. Omit only the post we clear
		# visually. A van or shelter behind it still shortens the arm.
		if not _post_bodies.is_empty():
			q.exclude = _post_bodies
		r = space.cast_motion(q)
		if not _post_bodies.is_empty():
			q.exclude = []
		if r.size() >= 2 and r[0] < 1.0:
			d = maxf(0.6, PROP_NEAR + (d - PROP_NEAR) * r[0] - 0.1)
	return d


## [v6feel] True when what cuts the arm is narrow (a post, a sign's leg: clear a little to each side) and
## the camera's own spot is free: the arm ignores it instead of jumping in and easing back out.
## [lumicam] `at` (m along the arm, when given): the camera's spot now must be free as well (with the
## arm short of its full length the camera could sit right in the post it looks past). `props`: the
## street props count (the prop rule); walls alone otherwise (the wall rule, as before).
func _thin_block(dir: Vector3, length: float, at: float = -1.0, props: bool = false) -> bool:
	var mask: int = collide_mask | (prop_mask if props else 0)
	if _view_wall_hit(_focus, dir, length) < length:
		return false  # a locker is narrow too, and hides him all the same
	for b: Basis in [Basis(frame.y, 0.22), Basis(frame.y, -0.22)]:
		if _collide(_focus, b * dir, length, props) < length - 0.05:
			return false
	if at > 0.0 and at < length - 0.3 and not _free_at(_focus + dir * at, 0.2, mask):
		return false
	return _free_at(_focus + dir * length, 0.4, mask)


## [v6feel] True when a camera-sized ball at `p` touches nothing the arm collides with.
## [lumicam] `mask`: what counts (the arm's walls if left out).
func _free_at(p: Vector3, radius: float = 0.4, mask: int = -1) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	q.shape = sh
	q.collision_mask = collide_mask if mask < 0 else mask
	q.transform = Transform3D(Basis(), p)
	return space.intersect_shape(q, 1).is_empty()


## The machines he builds (YardArt.view_wall), as [into the box's space, half size]: walls to the
## camera, that no physics query knows of. Only those the arm can reach, sorted out once a frame.
var _view_walls: Array = []
## Climbing at one of them: the least steep view with this much room (m) will do, it stays this far off
## at most (m), and looks up from Lumi toward what lies ahead (radians). `_over_machine`: how much of
## that holds now, 0 to 1.
const OVER_MACHINE_NEAR := 1.7
const OVER_MACHINE_M := 3.2
const OVER_MACHINE_LIFT := 0.2
var _over_machine: float = 0.0
const VIEW_WALL_NEAR := 1.3  # m: a shorter arm than this climbs over the machine


func _find_view_walls(chasing: bool) -> void:
	_view_walls.clear()
	if collide_mask == 0 or chasing or not is_inside_tree():
		return
	for wall: CollisionShape3D in get_tree().get_nodes_in_group(&"view_wall"):
		var size := (wall.shape as BoxShape3D).size
		var far := distance * (1.0 + BOOST_BACK) + size.length() * 0.5 + 1.0
		if wall.global_position.distance_squared_to(_focus) < far * far and wall.is_visible_in_tree() and wall.get_world_3d() == get_world_3d():
			_view_walls.append([wall.global_transform.affine_inverse(), size * 0.5 + Vector3.ONE * 0.2, wall.get_meta("shell", [])])


## Shells the camera looks through now, with the layers to give back.
var _open_shells: Dictionary = {}
const SHELL_POST := 0.5  # m of a shell's mouth, at each side and on top, that its frame takes
const SHELL_KEEP := 0.2  # m: once looked through, the lens must come this much further round


## He stands in one (the Bot Bay): its shell leaves the picture while it is between him and the lens, so
## from every side but the open one. Its shadow stays.
func _see_into(on: bool) -> void:
	var gone := _open_shells.keys()
	if on:
		for wall: Array in _view_walls:
			var shell: Array = wall[2]
			var half: Vector3 = wall[1]
			var him: Vector3 = (wall[0] as Transform3D) * _focus
			if shell.is_empty() or not AABB(-half, half * 2.0).has_point(him):
				continue
			var eye: Vector3 = (wall[0] as Transform3D) * camera.global_position
			var edge := SHELL_POST + (SHELL_KEEP if _open_shells.has(shell[0]) else 0.0)
			if eye.z > half.z:
				var mouth := him.lerp(eye, (half.z - him.z) / (eye.z - him.z))
				if absf(mouth.x) < half.x - edge and mouth.y < half.y - edge:
					continue
			for part: MeshInstance3D in shell:
				gone.erase(part)
				if not _open_shells.has(part):
					_open_shells[part] = part.layers
					LiveLayers.put(part, 1 << (POST_LAYER - 1))
	for part: Variant in gone:
		if is_instance_valid(part):
			LiveLayers.put(part as VisualInstance3D, _open_shells[part])
		_open_shells.erase(part)


## How far the arm gets before one of them. One he stands in (the Bot Bay's open mouth) is no wall.
func _view_wall_hit(from: Vector3, dir: Vector3, length: float) -> float:
	var d := length
	for wall: Array in _view_walls:
		var half: Vector3 = wall[1]
		var box := AABB(-half, half * 2.0)
		var start: Vector3 = (wall[0] as Transform3D) * from
		if box.has_point(start):
			continue
		var hit: Variant = box.intersects_segment(start, (wall[0] as Transform3D) * (from + dir * length))
		if hit is Vector3:
			d = minf(d, maxf(0.6, start.distance_to(hit) - 0.1))
	return d


## The panels that can come between him and the eye. A town has a few hundred (every awning, sign
## and hood), so the ones out of reach are sorted out twice a second, not in every frame.
var _panels: Array = []
var _panels_at := Vector3.ZERO
var _panels_reach := 0.0
var _panels_n := -1
var _panels_ms := 0
const PANELS_MS := 500
const PANELS_SLACK := 4.0


func _panels_near(chest: Vector3, reach: float) -> Array:
	var n := get_tree().get_node_count_in_group(&"shelter_panel")
	var now := Time.get_ticks_msec()
	if n != _panels_n or now - _panels_ms > PANELS_MS or reach > _panels_reach \
			or chest.distance_squared_to(_panels_at) > PANELS_SLACK * PANELS_SLACK:
		_panels_n = n
		_panels_ms = now
		_panels_at = chest
		_panels_reach = reach + PANELS_SLACK
		_panels.clear()
		for panel: CollisionShape3D in get_tree().get_nodes_in_group(&"shelter_panel"):
			var far := maxf(5.0, _panels_reach + (panel.shape as BoxShape3D).size.length() * 0.5) + PANELS_SLACK
			if panel.global_position.distance_squared_to(chest) < far * far:
				_panels.append(panel)
	return _panels


## When backing under a bus stop both the rear panel and the roof can be
## inside PROP_NEAR. Check the actual tilted boxes along the final sightline
## from Lumi, since the camera pivot lags behind during a hop. Keep the
## normal spring running so other props, zoom and wall tilt are unaffected.
func _shelter_limit(chest: Vector3, eye: Vector3, delta: float) -> float:
	var limit := INF
	for found: Variant in _panels_near(chest, chest.distance_to(eye)):
		if not is_instance_valid(found) or not (found as Node).is_inside_tree():
			continue  # gone since the list was made
		var panel: CollisionShape3D = found
		# A bus stop's panels count within 5 m of him, as before (further out the prop sweep eases
		# the arm in). A sign board up on posts has nothing a sweep can find (no body: StreetDressing.
		# view_panel), so it counts wherever the sight line can reach it; a hidden hub layer's never.
		var far := 5.0 if panel.get_parent() is CollisionObject3D else chest.distance_to(eye) + (panel.shape as BoxShape3D).size.length() * 0.5
		if panel.global_position.distance_squared_to(chest) > far * far or panel.disabled or not panel.is_visible_in_tree() or panel.get_world_3d() != get_world_3d():
			continue
		var local := panel.global_transform.affine_inverse()
		var half := (panel.shape as BoxShape3D).size * 0.5 + Vector3.ONE * 0.18
		var start := local * chest
		var box := AABB(-half, half * 2.0)
		if not panel.get_parent() is CollisionObject3D and box.has_point(start):
			continue  # he jumps up through an awning: nothing to come in front of
		var hit: Variant = box.intersects_segment(start, local * eye)
		if hit is Vector3:
			limit = minf(limit, start.distance_to(hit))
	# Ease back out after clearing the edge. A snap starts fresh.
	if delta > 0.0 and is_finite(_shelter_reach):
		limit = minf(limit, _shelter_reach + 6.0 * delta)
	return maxf(0.05, limit) if limit < chest.distance_to(eye) else INF


## [v6feel] With a wall right behind him the arm ends in Lumi's head, which then fills the screen:
## closer than HIDE_IN_M his model is hidden (and shown again past HIDE_OUT_M, so it never flickers).
## `off`: how far the lens is from him. Tilted steeply the same arm ends well above his head, and a
## picture of bare ground is no better than one of his neck: past SHOW_M he is always there.
const SHOW_M := 1.8


func _hide_target(allowed: bool, off: float = 0.0) -> void:
	var m: Node3D = target.get("model") as Node3D if target and "model" in target else null
	# The camera can look back through the shell at any arm length in Lens view.
	var inside := _arm < HIDE_IN_M or (_hid != null and _arm < HIDE_OUT_M)
	inside = inside and off < (SHOW_M if _hid != null else SHOW_M - 0.1)
	var hide := m != null and ((lens_view and view == "follow") or (allowed and inside))
	if hide == (_hid != null):
		return
	if is_instance_valid(_hid):
		_hid.visible = true
	_hid = null
	if hide and m.visible:
		m.visible = false
		_hid = m


func hides_target() -> bool:
	return _hid != null


## Roll error in radians: how far the camera's right vector tilts out of the local horizon.
func horizon_roll() -> float:
	var u: Vector3 = surface.up_at(camera.global_position)
	return absf(asin(clampf(camera.global_basis.x.normalized().dot(u), -1.0, 1.0)))
