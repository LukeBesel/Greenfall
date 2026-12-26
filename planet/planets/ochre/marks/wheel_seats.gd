extends CleanMark
## 75%, The Fallen Wheel, slip No. 6: six seats hung in the great bucket wheel, no two alike. Lumi can take a turn
## (about a minute). At the top somebody wrote down that she saw who it was, and promised not to tell.
## The seats hang on the wheel's yard side, between its spokes and the cradle, and follow its axle.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Ride := preload("res://planet/planets/ochre/marks/marks_late_ride.gd")
const N: int = 6
const RING: float = 8.35         # from the axle to a seat's pin
const OUT: float = 2.72          # from the wheel's middle, along its axle
const HANG: float = 1.35         # from the pin to where Lumi stands

# The woken axle sits at (36.175, 10.59, -15.37) in the site's frame
# (OchreSites plus the fallen boom in OchreExcavator). Its yard side is +Z.
const BOARD := Vector2(36.175, -7.17)

var _wheel: Node3D
var _seats: Array[Node3D] = []
var _ride: Ride
var _on: int = -1
var _use: Node3D


func stand_point() -> Variant:
	# The ruined wheel leans in the sand. It has no axle to attach seats to.
	if P.Early.fresh(self):
		var pre: SitePrefab = sites().sm.prefab(site())
		if pre != null and pre.stage < 2:
			return Vector3.INF
	return site_xf() * Vector3(BOARD.x, 0, BOARD.y)


func plan() -> void:
	P.clear_ground(self, "boarding", on_ground(BOARD.x, BOARD.y), Vector2(1.4, 1.4))


func stand() -> void:
	for k: int in N:
		var s: Node3D = P.kit(50 + k, _seat_model.bind(k))
		if k == 0:
			P.words(s, tr("I SAW WHO IT WAS."), P.X(Vector3(0, -0.86, 0.6)), 0.12, P.INK, 20.0, 1.22)
			P.words(s, tr("I PROMISED NOT TO SAY. ANA"), P.X(Vector3(0, -1.01, 0.6)), 0.085, P.INK, 20.0, 1.22)
		add_child(s)
		s.visible = false
		_seats.append(s)
	_find()


## A level change replaces the wheel. A rider needs a way back even while
## there is no prefab, and the old boarding prompt cannot survive its wheel.
func _attached() -> bool:
	return is_instance_valid(_wheel) and _wheel.is_inside_tree() and not _wheel.is_queued_for_deletion()


func _detach() -> void:
	if is_instance_valid(_ride):
		_ride.cancel()
	_ride = null
	if is_instance_valid(_use):
		drop_use(_use)
		_use.queue_free()
	_use = null
	_wheel = null
	for s: Node3D in _seats:
		s.hide()


func _find() -> void:
	var pre: SitePrefab = sites().sm.prefab(site())
	if pre == null or not pre.is_built or not pre.is_inside_tree():
		return
	for n: Node in pre.find_children("Wheel", "Node3D", true, false):
		if n is OchreMotion and not n.is_queued_for_deletion():
			_wheel = n
			break
	if not _attached():
		return
	_place()
	_offer()


func _offer() -> void:
	if is_instance_valid(_use) or not _attached() or P.Early.fresh(self) or marks.playing_id == id:
		return
	for s: Node3D in _seats:
		s.scale = Vector3.ONE
		s.show()
	_use = use_at(_foot(), _words, _sit, 3.6)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if not _attached():
		_detach()
		_find()
	else:
		_offer()


func play() -> void:
	tend(Vector3.ZERO)
	if not _attached() or Settings.reduced_motion:
		return
	for k: int in N:
		_seats[k].scale = Vector3.ONE * 0.01
		_seats[k].show()
	for k: int in N:
		if not _attached():
			return
		var tw := create_tween()
		tw.tween_property(_seats[k], "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		P.sound("oc_seat_hang", "clunk", _seats[k].global_position, 1.1 + 0.08 * k, -10.0)
		await get_tree().create_timer(0.45).timeout


## The way to the yard along the axle: +1 or -1 times the wheel's own Z.
func _side() -> float:
	var to_yard: Vector3 = site_xf().origin - _wheel.global_position
	return signf(to_yard.dot(_wheel.global_basis.z))


## Where he gets on and off: in front of the cradle, under the axle, looking at the wheel.
func _foot() -> Transform3D:
	if not _attached():
		return on_ground(BOARD.x, BOARD.y)
	var z: Vector3 = _wheel.global_basis.z.normalized() * _side()
	return ground_xf((_wheel.global_position + z * 8.2).normalized(), z)


func _words() -> String:
	return "" if is_instance_valid(_ride) or not _attached() else tr("%s   take a seat") % Settings.glyph("interact")


## He gets into the seat that is lowest now.
func _sit() -> void:
	if is_instance_valid(_ride) or not _attached():
		return
	var up: Vector3 = site_xf().basis.y
	_on = 0
	for k: int in N:
		if (_seats[k].global_position - _seats[_on].global_position).dot(up) < 0.0:
			_on = k
	var ride := Ride.start(self, func(_d: float) -> Transform3D: return _seats[_on].global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -HANG, 0)), _foot)
	_ride = ride


func _process(_delta: float) -> void:
	if _attached():
		_place()
	elif _use != null or _ride != null or (not _seats.is_empty() and _seats[0].visible):
		_detach()


func _place() -> void:
	var up: Vector3 = site_xf().basis.y.normalized()
	var z: Vector3 = (_wheel.global_basis.z * _side()).slide(up).normalized()
	var upright := Basis(up.cross(z), up, z)
	for k: int in N:
		var a: float = TAU * k / N
		var pin: Vector3 = _wheel.global_transform * Vector3(cos(a) * RING, sin(a) * RING, 0.0) + z * OUT
		_seats[k].global_transform = Transform3D(upright.scaled(_seats[k].scale), pin)
	if is_instance_valid(_ride) and not state().has("top") and (_seats[_on].global_position - _wheel.global_position).dot(up) > RING * 0.8:
		if chat([  # somebody else may be talking: then a little later, or the next time round
				{"lumi": tr("You can see everything from up here.")},
				{"juno": tr("So could Ana. Every day at noon. She never said a word.")}]):
			state()["top"] = true


# --- How it looks: the origin is the pin, the front is +Z --------------------------------------------

static func _seat_model(b: KitMesh.Builder, k: int) -> void:
	# The pin into the wheel's rim, and a yoke of bent bar down to the seat.
	b.rod("dark_steel", Vector3(0, 0, 0.25), Vector3(0, 0, -OUT + 1.3), 0.09, 10)
	b.cyl(P.RIG, 0.19, 0.16, P.X(Vector3(0, 0, 0.1), Vector3(90, 0, 0)), 0.03, 14)
	for sx: float in [-1.0, 1.0]:
		b.tube("dark_steel", PackedVector3Array([Vector3(0, 0, 0.18), Vector3(sx * 0.72, -0.28, 0.1), Vector3(sx * 0.72, -HANG - 0.02, 0.0)]), 0.04, 7, 0.2)
	var floor_y: float = -HANG - 0.05
	b.box(P.PLANK_DARK, Vector3(1.5, 0.1, 1.15), P.X(Vector3(0, floor_y, 0)), 0.02)
	var y: float = -HANG
	match k:
		0:  # an office chair's back and arms; the note
			b.box("paint:#4a5a42", Vector3(1.0, 0.75, 0.14), P.X(Vector3(0, y + 0.55, -0.5), Vector3(-8, 0, 0)), 0.06)
			for sx: float in [-0.56, 0.56]:
				b.box("paint:#4a5a42", Vector3(0.12, 0.1, 0.8), P.X(Vector3(sx, y + 0.42, -0.1)), 0.04)
				b.box("dark_steel", Vector3(0.06, 0.4, 0.06), P.X(Vector3(sx, y + 0.2, 0.15)), 0.01)
			b.box(P.CREAM, Vector3(1.36, 0.36, 0.03), P.X(Vector3(0, -0.93, 0.575)), 0.01)
			for sx: float in [-0.62, 0.62]:
				b.box("dark_steel", Vector3(0.04, 0.75, 0.04), P.X(Vector3(sx, y + 0.3, 0.55)), 0.0)
		1:  # half a bathtub
			for sx: float in [-0.68, 0.68]:
				b.box("paint:#e4ded0", Vector3(0.1, 0.5, 1.1), P.X(Vector3(sx, y + 0.24, 0), Vector3(0, 0, -signf(sx) * 6)), 0.04)
			for sz: float in [-0.52, 0.52]:
				b.box("paint:#e4ded0", Vector3(1.4, 0.5 if sz > 0.0 else 0.72, 0.1), P.X(Vector3(0, y + (0.24 if sz > 0.0 else 0.35), sz)), 0.04)
			b.rod("steel", Vector3(-0.35, y + 0.7, -0.5), Vector3(-0.35, y + 0.95, -0.3), 0.03, 6)
		2:  # an ore cart's tub
			for sx: float in [-1.0, 1.0]:
				b.box(P.RIG, Vector3(0.06, 0.62, 1.16), P.X(Vector3(sx * 0.68, y + 0.3, 0), Vector3(0, 0, -sx * 14.0)), 0.015)
				b.box("dark_steel", Vector3(0.06, 0.06, 1.2), P.X(Vector3(sx * 0.76, y + 0.6, 0)), 0.01)
			for sz: float in [-0.54, 0.54]:
				b.box(P.RIG, Vector3(1.4, 0.56, 0.06), P.X(Vector3(0, y + 0.28, sz)), 0.015)
			b.decal("num_03", Vector2(0.44, 0.44), P.X(Vector3(0, y + 0.28, 0.575)))
		3:  # OH-7's spare driver's seat, with a parasol
			b.box(P.RED, Vector3(1.0, 0.14, 0.9), P.X(Vector3(0, y + 0.03, -0.05)), 0.05)
			b.box(P.RED, Vector3(0.95, 0.7, 0.16), P.X(Vector3(0, y + 0.48, -0.5), Vector3(-10, 0, 0)), 0.07)
			b.box(P.CREAM, Vector3(0.5, 0.18, 0.17), P.X(Vector3(0, y + 0.72, -0.53), Vector3(-10, 0, 0)), 0.05)
			b.rod("steel", Vector3(-0.62, y, -0.5), Vector3(-0.62, y + 0.7, -0.5), 0.025, 6)
		4:  # two barrels' worth of barrel
			for i: int in 9:
				var a: float = PI + PI * i / 8.0
				b.box(P.BLUE, Vector3(0.24, 0.5, 0.05), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a) * 0.68, y + 0.25, sin(a) * 0.52)), 0.01)
			b.box("dark_steel", Vector3(1.4, 0.05, 0.05), P.X(Vector3(0, y + 0.42, 0.45)), 0.01)
		5:  # a garden bench, sawn off
			for i: int in 3:
				b.box(P.PLANK, Vector3(1.3, 0.15, 0.05), P.X(Vector3(0, y + 0.24 + 0.22 * i, -0.52)), 0.01)
			for sx: float in [-0.6, 0.6]:
				b.box(P.TEAL, Vector3(0.07, 0.9, 0.07), P.X(Vector3(sx, y + 0.42, -0.56)), 0.01)
				b.box(P.TEAL, Vector3(0.07, 0.07, 0.95), P.X(Vector3(sx, y + 0.42, -0.1)), 0.01)
				b.box(P.TEAL, Vector3(0.07, 0.42, 0.07), P.X(Vector3(sx, y + 0.2, 0.36)), 0.01)


static func bench(_what: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for k: int in N:
		var h := Node3D.new()
		var s: MeshInstance3D = P.kit(50 + k, _seat_model.bind(k))
		s.position.y = 1.6
		if k == 0:
			P.words(s, "I SAW WHO IT WAS.", P.X(Vector3(0, -0.86, 0.6)), 0.12, P.INK, 60.0, 1.22)
			P.words(s, "I PROMISED NOT TO SAY. ANA", P.X(Vector3(0, -1.01, 0.6)), 0.085, P.INK, 60.0, 1.22)
		h.add_child(s)
		out.append(h)
	return out
