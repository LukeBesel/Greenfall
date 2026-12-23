extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## The shift clock comes up, blows, and shows one word. Every robot near it stops and looks. Nobody has
## ever told them what to do next, so after a while it blows again and they go on.

const RISE_S: float = 2.0
const HOLD_S: float = 6.0     # a robot that stands longer counts as stuck (SphereCrew.STALL_S)
const REACH_M: float = 60.0
const MOST: int = 14

var _post: Node3D
var _big: Node3D
var _small: Node3D
var _word: Label3D
var _held: Array[Dictionary] = []
var _hand: float = 0.0


static func about() -> Dictionary:
	return {"secs": 28.0, "near": Vector2(6.5, 13.0), "clear": 1.1, "day": false, "robots": 2}


func play() -> void:
	_post = Props.make("clock")
	add_child(_post)
	_big = Props.make("hand")
	_small = Props.make("hand_small")
	for h: Node3D in [_small, _big]:
		_post.add_child(h)
		h.position = Vector3(0, 2.35, 0.125 if h == _small else 0.142)
	_word = Props.label(_post, "", KitMesh.xf(Vector3(0, 1.5, 0.166)), 0.2, Color(0.93, 0.87, 0.7))
	_word.text = _words()[turn % _words().size()]
	_word.visible = false
	_place(0.0)
	Vfx.burst("dust", at.origin, FxPalette.dust(0.4), 0.8)
	sound(at.origin, "post_up", "hydraulic", 0.85, -8.0)


func step(dt: float) -> void:
	# The hands run to the hour, stop, and later run on.
	var hour: float = ease_io((t - 1.4) / 2.0) * 1.35 + ease_io((t - 15.0) / 2.0) * 0.4
	_hand = lerpf(_hand, hour, 1.0 - exp(-dt * 12.0))
	_big.rotation.z = -TAU * (_hand + 0.65)
	_small.rotation.z = -TAU * ((_hand + 0.65) / 12.0 + 0.835)
	if t < 5.0:
		_place(ease_io(t / RISE_S))
	if once("blow", 3.6):
		_blow(1.0)
		_word.visible = true
		_stop_robots()
	if once("line", 5.4):
		say_new(_lines())
	if t > 3.6 and t < 3.6 + HOLD_S:
		_turn_robots(dt)
	if once("go", 3.6 + HOLD_S):
		_blow(0.8)
		_let_go()
	if t > 21.0:
		_place(1.0 - ease_io((t - 21.0) / RISE_S))
		if once("down", 21.0):
			sound(at.origin, "post_down", "hydraulic", 0.65, -10.0)
	if t > 21.0 + RISE_S:
		finish()


func stop() -> void:
	_let_go()
	super.stop()


func _place(k: float) -> void:
	_post.global_transform = Transform3D(at.basis, at.origin - up() * (1.0 - k) * Props.POST_M)


func _blow(pitch: float) -> void:
	var p: Vector3 = _post.to_global(Vector3(0, 3.3, 0))
	sound(p, "shift_whistle", "steam", pitch, -6.0)
	Vfx.burst("steam", p, Color(1.0, 0.98, 0.94), 0.7)


func _stop_robots() -> void:
	for u: Dictionary in host.bots_near(at.origin, REACH_M).slice(0, MOST):
		var b: Node3D = u["bot"]
		if b is SphereBot and b.is_processing():
			b.set_process(false)
			_held.append({"bot": b, "lag": 0.15 + 0.7 * OchreFunPart.pick01(_held.size(), 5)})


## One after the other they turn to the clock.
func _turn_robots(dt: float) -> void:
	for h: Dictionary in _held:
		h["lag"] = float(h["lag"]) - dt
		if float(h["lag"]) > 0.0 or not is_instance_valid(h["bot"]):
			continue
		var b: SphereBot = h["bot"]
		var to: Vector3 = (at.origin - b.global_position).slide(b.dir)
		if to.length() > 0.5:
			b.heading = SphereMath.slerp_safe(b.heading, to.normalized(), 1.0 - exp(-dt * 3.5)).slide(b.dir).normalized()
			b._apply_transform(0.0)


func _let_go() -> void:
	for h: Dictionary in _held:
		if is_instance_valid(h["bot"]):
			(h["bot"] as Node).set_process(true)
	_held.clear()


## The clock's own words, stencilled on its board.
func _words() -> PackedStringArray:
	return [tr("LUNCH"), tr("SHIFT B"), tr("TEA")]


func _lines() -> Array[Array]:
	return [
		[{"lumi": tr("Lunch. None of us eat.")}, {"juno": tr("They still like to be asked.")}],
		[{"juno": tr("Shift B went home a long time ago. Nobody told the clock.")}],
		[{"lumi": tr("What do they do when it says tea?")}, {"juno": tr("This.")}],
	]
