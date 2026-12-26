class_name OddBales
extends Node3D
## One in every 25 to 40 bales Lumi presses himself is odd (data/odd_finds.json "bales"): it quacks when it is
## set down, ticks like a kitchen timer, wears a hat, waves. Only looks and sounds on top of an ordinary bale:
## its value, weight and body are the bale's own. The kind travels in the bale's info as "odd", so it keeps it
## through the crew's hands, the belts and a save. Nothing runs between two set-downs.
## Dev: --odd-bale=KIND makes every bale that kind.

const FLAG: String = "odd_bales"
const PROPS: Dictionary = {"hat": "gnome_hat", "umbrella": "umbrella", "teddy": "teddy_arm"}
const CORNER: float = 0.17
const SETTLE_S: float = 0.7

static var _round: Array = []  # the round bale's block and straps

var cube: JunkCube
var kind: String
var prop: Node3D
var _armed: bool = false
var _new: bool = false
var _line: bool = false
var _tw: Tween


static func kinds() -> Array:
	return (OddFinds.cfg().get("bales", {}) as Dictionary).get("kinds", [])


static func def(id: String) -> Dictionary:
	for d: Dictionary in kinds():
		if d["id"] == id:
			return d
	return {}


static func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		s = {"n": 0, "next": _gap(), "seen": []}
		GameState.flags[FLAG] = s
	return s


static func _gap() -> int:
	var e: Array = (OddFinds.cfg().get("bales", {}) as Dictionary).get("every", [25, 40])
	return randi_range(int(e[0]), int(e[1]))


## Counts a bale Lumi has just pressed; when its turn has come it gets info["odd"]. True: the first of its kind.
static func mark(info: Dictionary) -> bool:
	if PlanetCfg.current_or("verdance") != "verdance":
		return false
	if DevHooks.has("odd-bale"):
		info["odd"] = DevHooks.get_s("odd-bale", "quack")
		return true
	var s := st()
	s["n"] = int(s["n"]) + 1
	if int(s["n"]) < int(s["next"]):
		return false
	s["n"] = 0
	s["next"] = _gap()
	var seen: Array = s["seen"]
	var left: Array = kinds().filter(func(d: Dictionary) -> bool: return not d["id"] in seen)
	var first: bool = not left.is_empty()
	if not first:  # all met: any but the last one
		left = kinds().filter(func(d: Dictionary) -> bool: return d["id"] != seen[-1])
	var id: String = left[randi() % left.size()]["id"]
	seen.erase(id)
	seen.append(id)
	info["odd"] = id
	print("[odd] bale: ", id)
	return first


static func dress(c: JunkCube) -> void:
	var id: String = str(c.info["odd"])
	if def(id).is_empty():
		return
	StorySfx.ensure()
	var o := OddBales.new()
	o.name = "Odd"
	o.cube = c
	o.kind = id
	c.odd = o
	c.add_child(o)


func _ready() -> void:
	cube.body_entered.connect(_touched)
	if kind == "round":
		if _round.is_empty():
			_round = [JunkCube.bale_mesh(CORNER), OddProps.round_straps(CORNER)]
		cube._visual.mesh = _round[0]
		(cube._visual.get_child(0) as MeshInstance3D).mesh = _round[1]
	elif PROPS.has(kind):
		prop = OddProps.build(PROPS[kind])
		add_child(prop)
		_seat.call_deferred()


## Just pressed: nothing shows until it has landed.
func fresh(line: bool) -> void:
	_new = true
	_line = line
	_armed = true
	if prop:
		prop.visible = false


## Picked up (true) or put down.
func handled(up: bool) -> void:
	_armed = not up
	if up:
		_stop()
		if prop:
			prop.visible = true
			_rest_pose()


func _touched(_body: Node) -> void:
	if not _armed or cube.carried:
		return
	_armed = false
	_stop()
	_tw = create_tween()
	_tw.tween_interval(SETTLE_S)
	_tw.tween_callback(_act)


func _stop() -> void:
	if _tw:
		_tw.kill()
	_tw = null


## The side of the bale that is up now carries what sticks out of it.
func _seat() -> void:
	if prop == null or not is_instance_valid(cube) or not cube.is_inside_tree():
		return
	var up: Vector3 = cube.global_position.normalized() if JunkCube.planet_radius > 0.0 else Vector3.UP
	var l: Vector3 = (cube.global_basis.orthonormalized().inverse() * up)
	var axis: int = l.abs().max_axis_index()
	var y := Vector3.ZERO
	y[axis] = signf(l[axis])
	var x := Vector3.ZERO
	x[(axis + 1) % 3] = 1.0
	var b := Basis(x, y, x.cross(y))
	var half: float = cube._visual.scale[axis] * 0.5
	position = b * Vector3(0.03, half, -0.04) if kind != "umbrella" else b * Vector3(0.05, half - 0.15, 0.03)
	basis = b * Basis(Vector3.BACK, -0.2 if kind == "umbrella" else -0.06)
	_rest_pose()


func _rest_pose() -> void:
	prop.transform = Transform3D.IDENTITY
	if kind == "umbrella":
		prop.get_node("Anim").scale = OddProps.kit("umbrella").anim_rest
	elif kind == "teddy":
		(prop.get_node("Anim") as Node3D).rotation = Vector3.ZERO


## Set down: it does what it does.
func _act() -> void:
	if cube.carried or cube.claimed:
		return
	_seat()
	_tw = create_tween()
	_tw.tween_interval(0.02)
	match kind:
		"quack":
			_sound("quack", 0.9, -8.0)
			_tw.tween_interval(0.9)
			_tw.tween_callback(_sound.bind("quack", 1.05, -13.0))
		"mew":
			_sound("mew", 0.95, -9.0)
		"tick":
			for i: int in 9:
				_tw.tween_callback(_sound.bind("tick", 0.8 if i % 2 else 0.95, -10.0))
				_tw.tween_interval(0.5)
			_tw.tween_callback(_sound.bind("ding", 1.25, -12.0))
		"hum":
			sing(_tw, self, 0.5, -11.0)
		"round":
			var lumi := get_tree().get_first_node_in_group("patch") as Patch
			if _new and lumi and lumi.model:
				lumi.model.set_happy(1.0)
				_tw.tween_interval(3.0)
				_tw.tween_callback(func() -> void:
					if is_instance_valid(lumi):
						lumi.model.set_happy(0.5))
		_:
			_show_prop()
	if _line:
		_line = false
		var talk := get_tree().get_first_node_in_group("banter") as Banter
		if talk:
			talk.say(str(def(kind)["line"]))
	_new = false


func _show_prop() -> void:
	var calm: bool = Settings.reduced_motion
	var pop: bool = not prop.visible
	prop.visible = true
	if pop:
		_sound("pop", 0.8, -10.0)
		if not calm:
			prop.position.y = -0.32
			_tw.tween_property(prop, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var a := prop.get_node_or_null("Anim") as Node3D
	match kind:
		"umbrella":
			_tw.tween_interval(0.4)
			_tw.tween_callback(_sound.bind("whoosh", 1.5, -16.0))
			_tw.tween_property(a, "scale", Vector3.ONE, 0.01 if calm else 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"teddy" when not calm:
			_tw.tween_interval(0.25)
			for i: int in 3:
				_tw.tween_property(a, "rotation:z", 0.38, 0.22).set_trans(Tween.TRANS_SINE)
				_tw.tween_property(a, "rotation:z", -0.3, 0.26).set_trans(Tween.TRANS_SINE)
			_tw.tween_property(a, "rotation:z", 0.0, 0.2).set_trans(Tween.TRANS_SINE)
		"hat" when not calm and not pop:  # whoever it is ducks, and looks again
			_tw.tween_property(prop, "position:y", -0.26, 0.12)
			_tw.tween_interval(0.7)
			_tw.tween_property(prop, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_SINE)


func _sound(id: String, pitch: float, db: float) -> void:
	if is_inside_tree():
		Audio.play_at(id, global_position, pitch, db, 0.02, "", 9.0, 40.0)


## The start of the jukebox's tune (StorySfx.TUNE), note by note, from where `from` is.
static func sing(tw: Tween, from: Node3D, pitch: float, db: float) -> void:
	for n: Array in StorySfx.TUNE.slice(0, 8):
		tw.tween_callback(func() -> void:
			if is_instance_valid(from) and from.is_inside_tree():
				Audio.play_at("tine", from.global_position, pitch * pow(2.0, float(n[0]) / 12.0), db, 0.0, "", 9.0, 40.0))
		tw.tween_interval(float(n[1]) * 0.3)
