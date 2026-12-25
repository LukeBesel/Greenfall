extends WakeAct
## The crane's last load is still on the hook. A crate comes down on the cable, swinging a little,
## sets down near the foot and opens, and what is in it stays there (crate_props.gd).
##   "inside"  one of crate_props.gd's KINDS; left out, the base's number picks one
##   "jib"     [x, y, z] in the base's own space: where the cable hangs from, for a crane that is part
##             of its base's model. The shared cranes are found by themselves; anything else gets a
##             davit arm at its top
##   "spot"    [x, z] in the base's own space: where it sets down, instead of the act's own choice
##   "lower"   seconds on the cable (3.0)

const STAYS: bool = true
const LASTS_S: float = 8.2
const Props := preload("res://planet/sites/wake/crate_props.gd")
const DROP_M: float = 13.0     # it starts no higher than this: a tall mast's load is well on its way
const SLING_M: float = 0.95    # from the lid up to the hook
const PARKED_M: float = 0.9    # the hook under its block afterwards
const ARM_M: float = 7.0       # the longest davit arm
const LID_AFTER_S: float = 1.2  # the slings are clear of the lid by then

var kind: String = "ducks"
var _size := Vector3.ONE
var _crate: Node3D
var _inside: Node3D
var _hook: Node3D
var _cable: MeshInstance3D
var _slings: Array[Node3D] = []
var _hang_on: Node3D           # what carries the cable (a jib that turns), null: this act
var _hang_at := Vector3.ZERO   # and where on it
var _spot := Transform3D.IDENTITY
var _davit: bool = false
var _from_m: float = 8.0
var _lower_s: float = 3.0
var _hook_from := Vector3.ZERO
var _said: int = 0


func seconds() -> float:
	return float(opt("seconds", LASTS_S))


func begin() -> void:
	_plan()
	_build()
	_load()
	_from_m = clampf((_hang() - _spot.origin).dot(up) - _size.y - SLING_M - PARKED_M, 1.5, DROP_M)
	_lower_s = float(opt("lower", 3.0))
	_hold_view(seconds() - 1.5)
	Props.open(_crate, 0.0)
	_pose_load(0.0)
	_voice(["wake_winch", "servo"], _hang(), 0.6, -4.0)


func rest() -> void:
	await get_tree().physics_frame  # the base's floors have just been put in the world
	_plan()
	_build()
	_fill()
	Props.open(_crate, 1.0)
	Props.pose(_inside, kind, 60.0)
	_crate.global_transform = _spot


func step(_dt: float) -> void:
	if _inside == null:
		_fill()  # a frame after the crate itself
	if t < _lower_s:
		_pose_load(t / _lower_s)
		return
	var s: float = t - _lower_s
	_crate.global_transform = _spot
	_say_once(1, s, 0.0, ["wake_crate_down", "thud"], 0.85, -2.0)
	_say_once(2, s, 0.42, ["wake_hook_off", "clunk"], 1.1, -8.0)
	_say_once(3, s, LID_AFTER_S, ["wake_lid", "groan"], 1.5, -8.0)
	_say_once(4, s, LID_AFTER_S + 0.95, ["wake_flap", "thunk"], 0.9, -6.0)
	Props.open(_crate, clampf((s - LID_AFTER_S) / 1.1, 0.0, 1.0))
	var inside_s: float = s - LID_AFTER_S - 0.85
	Props.pose(_inside, kind, maxf(inside_s, 0.0))
	_speak(inside_s)
	_wind_up(s)


# --- Where -------------------------------------------------------------------------------------------

func _plan() -> void:
	kind = str(opt("inside", Props.KINDS[posmod(site, Props.KINDS.size())]))
	if not Props.KINDS.has(kind):
		push_warning("[wake] nothing called %s for a crate" % kind)
		kind = Props.KINDS[0]
	_size = Props.SIZES[kind]
	var spot: Vector3 = Vector3.INF
	var base: Node3D = _base()
	var jib: Variant = opt("jib", null)
	var lm: HubLandmarkNode = _landmark_node(base)
	if jib is Array and base:
		_hang_on = base
		_hang_at = Vector3(jib[0], jib[1], jib[2])
		spot = _hang()
	elif lm and lm.kind == "crane":
		var c: Dictionary = HubLandmarks.kind_cfg("crane", lm.planet)
		_hang_on = lm
		_hang_at = Vector3(-0.175 * float(c.get("span", 15.0)), float(c.get("height", 12.0)) - 0.12, 0.0)
		spot = _hang()
	elif lm and lm.kind == "tower_crane" and lm.get("_spin") != null:
		# A trolley near the root of the jib, which has turned a little by the time the crate is down.
		_hang_on = lm.get("_spin") as Node3D
		_hang_at = Vector3(4.6, 1.9, 0)
		spot = lm.global_transform * (Basis(Vector3.UP, 0.16) * Vector3(4.6, 0, 0))
	else:
		_davit = true
		spot = _beside()
	var own: Variant = opt("spot", null)
	if own is Array and base:
		spot = base.global_transform * Vector3(own[0], 0, own[1])
	spot = _floor(spot)
	var look: Vector3 = (pad() - foot).slide(up).normalized()
	_spot = Transform3D(SphereMath.basis_from_up_fwd(up, -look), spot)  # the crate's front is +Z
	if _davit:
		_hang_on = null
		_hang_at = spot + up * maxf(4.5, (top - spot).dot(up) + 0.5)


## The place on this side of the landmark with the most room, within a davit arm's reach of its top.
func _beside() -> Vector3:
	var ahead: Vector3 = (pad() - foot).slide(up).normalized()
	var side: Vector3 = ahead.cross(up)
	var axis: Vector3 = foot + (top - foot).slide(up)
	var first := Vector3.INF
	for o: Vector2 in [Vector2(-2.9, -0.4), Vector2(2.9, -0.4), Vector2(-3.4, 1.0), Vector2(3.4, 1.0), Vector2(-2.2, 2.2), Vector2(2.2, 2.2)]:
		var p: Vector3 = foot + side * o.x + ahead * o.y
		var out: Vector3 = (p - axis).slide(up)
		p = axis + out.limit_length(ARM_M)
		if first == Vector3.INF:
			first = p
		if _free(p):
			return p
	return first


func _free(p: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(_size.x + 0.2, 1.5, _size.z + 0.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(global_basis, _floor(p) + up * 1.0)
	q.collision_mask = PhysLayers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## What one stands on at p: a deck, a slab or the ground, near the height of the landmark's foot.
func _floor(p: Vector3) -> Vector3:
	var level: Vector3 = p - up * (p - foot).dot(up)
	var q := PhysicsRayQueryParameters3D.create(level + up * 1.6, level - up * 1.6, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	var field: SphereField = world.get("field") as SphereField
	if field == null or field.terrain == null:
		return level
	var g: Vector3 = field.terrain.ground(level.normalized())
	var h: float = (g - level).dot(up)
	return g if h > -0.7 and h < 1.5 else level  # farther down is the sea bed under a deck


## The node of the base whose own space its landmark's numbers are in (HubPurpose.landmark()).
func _base() -> Node3D:
	var p: SitePrefab = purpose.sm.prefab(site)
	if p and p.content:
		for c: Node in p.content.get_children():
			if c is Node3D and c.get("dressing") is StreetDressing:
				return c.get("dressing") as Node3D
			if c is Node3D and c.has_method("landmark_info"):
				return c as Node3D
	return null


func _landmark_node(base: Node3D) -> HubLandmarkNode:
	if base == null:
		return null
	for n: Node in base.find_children("Landmark*", "", true, false):
		if n is HubLandmarkNode and (n as Node3D).global_position.distance_to(foot) < 25.0:
			return n as HubLandmarkNode
	return null


func _hang() -> Vector3:
	return _hang_on.global_transform * _hang_at if is_instance_valid(_hang_on) else _hang_at


# --- Building it ------------------------------------------------------------------------------------

func _build() -> void:
	_crate = Props.crate(kind)
	add_child(_crate)
	if _davit:
		_arm()


func _fill() -> void:
	_inside = Props.inside(kind)
	_crate.add_child(_inside)
	Props.pose(_inside, kind, 0.0)


## The hook with its block, four slings and the cable: gone again once it is wound up.
func _load() -> void:
	_hook = Node3D.new()
	add_child(_hook)
	var b := KitMesh.Builder.new(5, {"accent": "#c98a2b"}, "repaired")
	b.box("paint:accent", Vector3(0.3, 0.42, 0.2), KitMesh.xf(Vector3(0, 0.42, 0)), 0.05, 2)
	b.box("hazard", Vector3(0.31, 0.1, 0.21), KitMesh.xf(Vector3(0, 0.3, 0)), 0.01)
	b.cyl("dark_steel", 0.14, 0.26, KitMesh.xf(Vector3(-0.13, 0.5, 0), Vector3(0, 0, -90)), 0.02, 16)
	b.tube("dark_steel", PackedVector3Array([Vector3(0, 0.24, 0), Vector3(0, 0.1, 0), Vector3(0.1, 0.02, 0), Vector3(0.04, -0.09, 0), Vector3(-0.07, -0.05, 0), Vector3(-0.1, 0.03, 0)]), 0.032, 8, 0.05)
	_hook.add_child(KitMesh.instance(b))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var s := Node3D.new()
			s.position = Vector3(0, -0.06, 0)
			var to := Vector3(sx * (_size.x * 0.5 + 0.13), 0.06 - SLING_M, sz * (_size.z * 0.5 - 0.02))
			var sb := KitMesh.Builder.new(6, {}, "repaired")
			sb.rod("dark_steel", Vector3.ZERO, Vector3(0, -to.length(), 0), 0.018, 6)
			sb.tube("steel", PackedVector3Array([Vector3(0, -to.length() + 0.05, 0), Vector3(0.045, -to.length() - 0.02, 0), Vector3(0, -to.length() - 0.07, 0), Vector3(-0.045, -to.length() - 0.02, 0), Vector3(0, -to.length() + 0.05, 0)]), 0.012, 5)
			s.add_child(KitMesh.instance(sb))
			s.set_meta("taut", Quaternion(Vector3.DOWN, to.normalized()))
			s.set_meta("slack", Quaternion(Vector3.DOWN, Vector3(sx * 0.1, -1.0, sz * 0.07).normalized()))
			_hook.add_child(s)
			_slings.append(s)
	var cb := KitMesh.Builder.new(7, {}, "repaired")
	for sx: float in [-0.06, 0.06]:
		cb.rod("dark_steel", Vector3(sx, 0, 0), Vector3(sx, 1, 0), 0.022, 6)
	_cable = KitMesh.instance(cb)
	add_child(_cable)
	if not _davit:  # a little trolley of its own under the jib
		var tb := KitMesh.Builder.new(8, {"accent": "#c98a2b"}, "repaired")
		tb.box("paint:accent", Vector3(0.7, 0.26, 0.6), KitMesh.xf(Vector3(0, 0.02, 0)), 0.05, 2)
		tb.box("dark_steel", Vector3(0.4, 0.14, 0.3), KitMesh.xf(Vector3(0, -0.16, 0)), 0.03)
		var trolley: MeshInstance3D = KitMesh.instance(tb)
		trolley.name = "Trolley"
		add_child(trolley)


## A davit at the landmark's top, its arm out over the spot. It stays, the hook drawn up under it.
func _arm() -> void:
	var d := Node3D.new()
	d.name = "Davit"
	add_child(d)
	var out: Vector3 = (_hang_at - top).slide(up)
	var r: float = maxf(out.length(), 1.2)
	var dir: Vector3 = out.normalized() if out.length() > 0.1 else -global_basis.z
	d.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, -dir), top)  # the arm runs along +Z
	var y: float = (_hang_at - top).dot(up) + 0.28
	var b := KitMesh.Builder.new(9, {"accent": "#c98a2b", "frame": "#3a3f44"}, "repaired")
	b.cyl("paint:frame", 0.17, y + 2.3, KitMesh.xf(Vector3(0, -1.5, 0)), 0.03, 14)
	b.cyl("paint:accent", 0.24, 0.3, KitMesh.xf(Vector3(0, y - 0.18, 0)), 0.04, 14)
	b.box("paint:accent", Vector3(0.24, 0.3, r + 0.5), KitMesh.xf(Vector3(0, y, r * 0.5)), 0.05, 2)
	b.box("hazard", Vector3(0.26, 0.32, 0.4), KitMesh.xf(Vector3(0, y, r + 0.12)), 0.03)
	b.rod("dark_steel", Vector3(0, y + 0.75, 0), Vector3(0, y + 0.12, r * 0.92), 0.035, 6)
	b.rod("dark_steel", Vector3(0, y + 0.75, 0), Vector3(0, y + 0.1, -0.9), 0.035, 6)
	b.box("paint:accent", Vector3(0.2, 0.24, 1.0), KitMesh.xf(Vector3(0, y, -0.6)), 0.04)
	b.box("concrete", Vector3(0.6, 0.6, 0.5), KitMesh.xf(Vector3(0, y, -1.1)), 0.05)
	b.cyl("dark_steel", 0.16, 0.44, KitMesh.xf(Vector3(-0.22, y + 0.3, 0.5), Vector3(0, 0, -90)), 0.03, 14)
	b.cyl("dark_steel", 0.15, 0.1, KitMesh.xf(Vector3(-0.05, y - 0.2, r), Vector3(0, 0, -90)), 0.02, 14)
	d.add_child(KitMesh.instance(b))


# --- Moving it --------------------------------------------------------------------------------------

## The load at k (0..1) of its way down. The swing dies away before it touches.
func _pose_load(k: float) -> void:
	var fall: float = smoothstep(0.0, 1.0, k)
	var h: float = _from_m * (1.0 - fall)
	var calm: float = 1.0 - smoothstep(0.25, 0.94, k)
	var a: float = 0.085 * sin(t * 2.3) * calm
	var c: float = 0.05 * sin(t * 1.9 + 0.8) * calm
	var drift: Vector3 = (_hang() - _spot.origin).slide(up) * (1.0 - smoothstep(0.3, 0.95, k))
	var side: Vector3 = _spot.basis.x
	var ahead: Vector3 = _spot.basis.z
	var tilt: Basis = Basis(ahead, a) * Basis(side, -c)
	var turn := Basis(up, 0.3 * (1.0 - smoothstep(0.0, 0.92, k)))
	var at: Vector3 = _spot.origin + up * h + drift + (side * a + ahead * c) * minf(6.0, _from_m)
	_crate.global_transform = Transform3D(tilt * turn * _spot.basis, at)
	_hook.global_transform = _crate.global_transform * KitMesh.xf(Vector3(0, _size.y + SLING_M, 0))
	for s: Node3D in _slings:
		s.quaternion = s.get_meta("taut")
	_string_up()


## The slings come off and the empty hook goes home.
func _wind_up(s: float) -> void:
	if _hook == null:
		return
	if s < 0.45:
		_hook.global_position = _spot * Vector3(0, _size.y + SLING_M - 0.16 * smoothstep(0.0, 0.3, s), 0)
		_hook_from = _hook.global_position
		_string_up()
		return
	var loose: float = smoothstep(0.45, 1.3, s)
	for sl: Node3D in _slings:
		sl.quaternion = (sl.get_meta("taut") as Quaternion).slerp(sl.get_meta("slack"), loose)
	var k: float = smoothstep(0.45, 3.4, s)
	var at: Vector3 = _hook_from.lerp(_hang() - up * PARKED_M, k)
	_hook.global_transform = Transform3D(_spot.basis * Basis(Vector3.BACK, 0.05 * sin(t * 2.6) * (1.0 - k)), at)
	_string_up()
	if s >= seconds() - _lower_s - 0.05 and not _davit:
		_hook.queue_free()
		_cable.queue_free()
		get_node("Trolley").queue_free()
		_hook = null


func _string_up() -> void:
	var from: Vector3 = _hook.global_position + up * 0.55
	var way: Vector3 = _hang() - from
	var b := SphereMath.basis_from_up_fwd(way.normalized(), _spot.basis.x)
	_cable.global_transform = Transform3D(Basis(b.x, b.y * way.length(), b.z), from)
	var trolley: Node3D = get_node_or_null("Trolley") as Node3D
	if trolley:
		trolley.global_transform = Transform3D(_hang_on.global_basis.orthonormalized(), _hang())


# --- Sounds ------------------------------------------------------------------------------------------

func _speak(s: float) -> void:
	match kind:
		"ducks":
			for k: int in 3:
				_say_once(5 + k, s, 0.55 + 0.42 * k, ["wake_duck", "rubber_duck"], [1.0, 1.15, 0.9][k], -7.0)
		"gnome":
			_say_once(5, s, 0.6, ["wake_umbrella", "pop"], 0.7, -5.0)
		"sock":
			_say_once(5, s, 0.05, ["wake_sock", "whoosh"], 1.2, -12.0)
		"clock":
			_say_once(5, s, 1.0, ["wake_clock_strike", "tidewell_bell", "chime"], 0.8, -3.0)
		"umbrellas":
			for k: int in 5:
				_say_once(5 + k, s, 0.35 + 0.42 * k, ["wake_umbrella", "pop"], 0.8 + 0.07 * k, -6.0)
		"armchair":
			_say_once(5, s, 0.68, ["wake_cushion", "squeak"], 0.7, -8.0)


func _say_once(nr: int, s: float, when: float, names: Array, pitch: float, db: float) -> void:
	if s >= when and _said < nr:
		_said = nr
		_voice(names, _crate.global_position, pitch, db)


## The first of these the game has.
func _voice(names: Array, at: Vector3, pitch: float, db: float) -> void:
	for n: String in names:
		if sound(n, at, pitch, db):
			return


## The view stays for the best part, which comes late.
func _hold_view(until_s: float) -> void:
	var v: WakeView = moment.get("view") as WakeView
	if v:
		v._hold = maxf(v._hold, float(moment.get("t")) + until_s - WakeView.OUT_S)
