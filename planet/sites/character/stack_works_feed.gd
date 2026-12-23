class_name StackFeed
extends Node3D
## Stack Works' wake (issue 98, V05): the furnace's feed conveyor takes up its first load. While
## the works sleeps, a load of salvage (bagged scrap, a drum, a crate, broken lumps) sits on the
## tail of the inclined belt, inside its skirt boards, under dust; the furnace's charging door is
## dark. The moment the base's power comes back the drive takes up: the head and tail drums turn,
## the cleated belt draws the load up the incline, it tips over the head drum into the chute in the
## furnace wall, the belt runs on empty for a moment and stops, and the furnace door under the chute
## glows. Then nothing moves.
##
## Everything is a pure function of one time t (pose_at): t = 0 is the asleep pose, t = DURATION the
## settled pose (belt empty and still, door lit). A loaded or streamed-in base that already has power
## shows pose_at(DURATION); only a live broken -> powered change plays it (stack_works.gd set_state).
## Reduced motion: the belt still carries the load (that is the story) but at a steady crawl with
## no tumble over the head drum.
##
## Frame (this node): origin on the ground under the tail drum, +z along the conveyor (towards the
## furnace), x across it. The belt's own frame (deck) runs up the incline from the tail drum's axis.

signal settled

const DURATION: float = 14.0
const T_DRIVE: float = 0.8     # the drive takes up
const T_FULL: float = 2.6      # at belt speed
const T_COAST: float = 12.0    # the drive is cut
const T_STOP: float = 13.4     # the belt has stopped
const SPEED: float = 1.0       # belt speed (m/s)
const CALM_SPEED: float = 0.85
const R_DRUM: float = 0.16     # head / tail drum radius
const CLEAT: float = 0.9       # cleat pitch along the belt (m)
const LOAD_AT: float = 0.75    # the load's middle on the belt, asleep (m from the tail drum)
const TIP: float = 0.55        # s for the load to go over the head drum into the chute
const FAR_M: float = 160.0

## Set by stack_works.gd before setup(): the run (horizontal m), the tail's belt height and the
## head's (m above the ground).
var run: float = 7.2
var tail_y: float = 0.9
var head_y: float = 4.6

var deck: Transform3D           # the belt's frame (this node's frame)
var belt_len: float = 8.0
var t: float = DURATION
var playing: bool = false
var played: int = 0
var powered: bool = false
var _calm: bool = false
var _head: Node3D               # the head drum (turns)
var _tail: Node3D               # the tail drum (turns)
var _cleats: Node3D             # the belt's cleats (slide by the belt's travel modulo CLEAT)
var _load: Node3D               # the first load
var _glow: MeshInstance3D       # the furnace door's glow (lit by the wake)
var _glow_key: String = ""
var _tipped: bool = false


## The belt's frame from run / tail_y / head_y.
func _deck() -> Transform3D:
	var ang: float = atan2(head_y - tail_y, run)
	return Transform3D(Basis(Vector3.RIGHT, -ang), Vector3(0, tail_y, 0))


## Builds the moving parts. `make` returns a KitMesh.Builder for a seed; `add` turns one into a
## MeshInstance3D in the base's look (stack_works._kit: in the base's paint pass); it is moved
## under the part. The static frame, skirts, chute and legs are built by stack_works.gd.
func setup(make: Callable, add: Callable, seed_: int) -> void:
	deck = _deck()
	belt_len = Vector2(run, head_y - tail_y).length()
	# Drums: a steel drum with end discs and a flat on each end so the turn reads.
	var drums: Array[Node3D] = []
	for k: int in 2:
		var n := Node3D.new()
		n.name = "HeadDrum" if k == 0 else "TailDrum"
		n.transform = deck * Transform3D(Basis(), Vector3(0, 0, belt_len if k == 0 else 0.0))
		add_child(n)
		var db: KitMesh.Builder = make.call(seed_ + k)
		db.cyl("dark_steel", R_DRUM, 0.96, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.48, 0, 0)), 0.02, 12)
		for sx: float in [-0.5, 0.5]:
			db.cyl("steel", R_DRUM + 0.03, 0.03, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx + 0.015, 0, 0)), 0.005, 12)
			db.box("paint:pipe_b", Vector3(0.035, R_DRUM * 1.8, 0.05), Transform3D(Basis(), Vector3(sx * 1.04, 0, 0)), 0.0)  # a painted bar on the end disc
		_own(add.call(db, Transform3D.IDENTITY), n)
		drums.append(n)
	_head = drums[0]
	_tail = drums[1]
	# Cleats on the top run, one pitch short of the belt so they never pass a drum when slid.
	_cleats = Node3D.new()
	_cleats.name = "Cleats"
	_cleats.transform = deck
	add_child(_cleats)
	var cb: KitMesh.Builder = make.call(seed_ + 2)
	var z: float = 0.15
	while z < belt_len - CLEAT - 0.1:
		cb.box("rubber", Vector3(0.84, 0.05, 0.05), Transform3D(Basis(), Vector3(0, R_DRUM + 0.045, z)), 0.0)
		z += CLEAT
	_own(add.call(cb, Transform3D.IDENTITY), _cleats)
	# The first load: salvage heaped between two cleats (origin on the belt's top).
	_load = Node3D.new()
	_load.name = "FirstLoad"
	add_child(_load)
	var lb: KitMesh.Builder = make.call(seed_ + 3)
	lb.cyl("paint:accent", 0.2, 0.5, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.12, 0.2, 0.12)), 0.03, 12)  # a drum on its side
	lb.box("paint:pipe_b", Vector3(0.36, 0.3, 0.32), Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.22, 0.15, -0.16)), 0.03)  # a crate
	lb.add("rubber", KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3(0.3, 0.2, 0.26)), Vector3(0.2, 0.14, 0.2)))  # bagged scrap
	lb.add("rubber", KitMesh.pebble(3), Transform3D(Basis().scaled(Vector3(0.22, 0.16, 0.2)), Vector3(-0.25, 0.1, -0.22)))
	lb.add("paint:pipe_a", KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3(0.16, 0.12, 0.18)), Vector3(0.0, 0.36, -0.05)))
	_own(add.call(lb, Transform3D.IDENTITY), _load)
	set_process(false)


## The furnace door's glow strip (a trim mesh outside the base's paint pass): lit by the wake.
func set_glow(mi: MeshInstance3D) -> void:
	_glow = mi
	_glow_key = ""


func _own(mi: MeshInstance3D, parent: Node3D) -> void:
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.transform = Transform3D.IDENTITY
	parent.add_child(mi)


# --- Playing ---------------------------------------------------------------------------------------

func show_broken() -> void:
	powered = false
	_stop_at(0.0)


func show_settled() -> void:
	powered = true
	_stop_at(DURATION)


## Plays the wake from the asleep pose; never again once settled (repeated updates), at once when far.
func play() -> void:
	if playing or (t >= DURATION and played > 0 and powered):
		return
	powered = true
	if _too_far():
		print("[base-restart] stack_works: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_tipped = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] stack_works: the feed belt takes up its first load (%s)" % ("reduced motion" if _calm else "tips into the furnace"))


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	set_process(false)
	pose_at(t)
	if was and at_t >= DURATION:
		settled.emit()


func _process(delta: float) -> void:
	if not playing:
		set_process(false)
		return
	if _too_far():
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	_sounds(t0, t)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] stack_works: the load is in, the belt has stopped")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	var tip: float = tip_time()
	if t0 < tip and t1 >= tip and not _tipped:
		_tipped = true
		Audio.play_machine("clunk", _head, 0.7, -12.0)  # the load drops into the chute


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(global_transform * Vector3(0, 2.0, run * 0.5)) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose --------------------------------------------------------------------------------------

## How far the belt has run (m) by time `at`: ramps up from T_DRIVE to T_FULL, runs, coasts to a
## stop from T_COAST to T_STOP (the speed eases in and out: no jerk).
func travel_at(at: float) -> float:
	if not powered:
		return 0.0
	var v: float = CALM_SPEED if _calm else SPEED
	var up: float = T_FULL - T_DRIVE
	var dn: float = T_STOP - T_COAST
	if at <= T_DRIVE:
		return 0.0
	if at < T_FULL:
		var u: float = (at - T_DRIVE) / up
		return v * up * (u * u * u - 0.5 * u * u * u * u)  # speed v*(3u^2 - 2u^3): smoothstep
	var s: float = v * up * 0.5
	if at < T_COAST:
		return s + v * (at - T_FULL)
	s += v * (T_COAST - T_FULL)
	var w: float = minf((at - T_COAST) / dn, 1.0)
	return s + v * dn * (w - w * w * w + 0.5 * w * w * w * w)  # speed v*(1 - smoothstep)


## The belt's speed at `at` (m/s, numerical).
func speed_at(at: float) -> float:
	return (travel_at(at + 0.01) - travel_at(at - 0.01)) / 0.02


## When the load reaches the head drum and goes over.
func tip_time() -> float:
	var need: float = belt_len - LOAD_AT
	var lo: float = 0.0
	var hi: float = DURATION
	for k: int in 30:
		var mid: float = (lo + hi) * 0.5
		if travel_at(mid) < need:
			lo = mid
		else:
			hi = mid
	return hi


## The load's transform (this node's frame) at `at`, and whether it is still out of the chute.
func load_pose(at: float) -> Array:
	var s: float = LOAD_AT + travel_at(at)
	if s <= belt_len:
		return [deck * Transform3D(Basis(), Vector3(0, R_DRUM + 0.02, s)), true]
	# Over the head drum: round it (and tumbling a little), then down into the chute; gone after TIP.
	var over: float = s - belt_len
	var ang: float = over / (R_DRUM + 0.3)
	if ang > PI * 0.75:
		return [deck * Transform3D(Basis(), Vector3(0, R_DRUM + 0.02, belt_len)), false]
	var around: Transform3D = deck * Transform3D(Basis(Vector3.RIGHT, ang), Vector3(0, 0, belt_len)) * Transform3D(Basis(), Vector3(0, R_DRUM + 0.02, 0))
	if _calm:
		around = deck * Transform3D(Basis(), Vector3(0, R_DRUM + 0.02, belt_len))
	return [around, true]


## Whether the furnace door glows at `at`.
func glow_at(at: float) -> float:
	if not powered:
		return 0.0
	var tip: float = tip_time()
	return smoothstep(tip + 0.2, tip + 1.6, at)


func pose_at(at: float) -> void:
	if _head == null:
		return
	var s: float = travel_at(at)
	var spin: float = s / R_DRUM
	_head.transform = deck * Transform3D(Basis(Vector3.RIGHT, spin), Vector3(0, 0, belt_len))
	_tail.transform = deck * Transform3D(Basis(Vector3.RIGHT, spin), Vector3.ZERO)
	_cleats.transform = deck * Transform3D(Basis(), Vector3(0, 0, fposmod(s, CLEAT)))
	var lp: Array = load_pose(at)
	_load.transform = lp[0]
	_load.visible = bool(lp[1])
	if _glow:
		var g: float = glow_at(at)
		var key: String = "off" if g < 0.05 else ("half" if g < 0.6 else "on")
		if key != _glow_key:
			_glow_key = key
			var m: StandardMaterial3D = KitMat.trim("warm", key != "off", 0.9 if key == "half" else 2.0)
			for k: int in _glow.mesh.get_surface_count():
				_glow.set_surface_override_material(k, m)


# --- For tests and tools ---------------------------------------------------------------------------

func focus_point() -> Vector3:
	return global_transform * Vector3(0, (tail_y + head_y) * 0.5, run * 0.6)


func load_on_belt() -> bool:
	return _load != null and _load.visible and LOAD_AT + travel_at(t) <= belt_len


func load_visible() -> bool:
	return _load != null and _load.visible


func glow_lit() -> bool:
	return _glow_key == "on"


## The cleats ride on the belt's top run between the drums in every pose.
func cleats_on_belt() -> bool:
	var off: float = _cleats.transform.origin.distance_to((deck * Transform3D(Basis(), Vector3(0, 0, fposmod(travel_at(t), CLEAT)))).origin)
	return off < 0.001 and fposmod(travel_at(t), CLEAT) < CLEAT
