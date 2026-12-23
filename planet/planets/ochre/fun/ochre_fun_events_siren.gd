extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## The mine's blasting notice still works. A post comes up out of the sand, turns its horn to Lumi,
## winds itself up, counts down with great dignity, and sets off the smallest charge on the planet.
## Lumi may push the plunger himself. If he stands on the charge, it waits.

const RISE_S: float = 2.2
const COUNT: int = 10
const TICK_S: float = 1.15
const CHARGE_AT := Vector2(1.7, 0.4)  # the firing box; the charge lies 2.6 m farther out
const HOLD_MOST_S: float = 12.0

enum Do { RISE, WIND, COUNT_DOWN, WAIT, AFTER, SINK }

var _post: Node3D
var _horn: Node3D
var _plunger: Node3D
var _box: Node3D
var _card: Label3D
var _pebble: Node3D
var _do: Do = Do.RISE
var _do_t: float = 0.0
var _n: int = COUNT
var _held: float = 0.0
var _flip: float = 1.0
var _next_text: String = ""
var _tin: Vector3
var _pop_t: float = -1.0
var _again: bool = false


static func about() -> Dictionary:
	return {"secs": 48.0, "near": Vector2(6.5, 11.0), "clear": 2.0, "day": false, "robots": 0}


func play() -> void:
	_post = Props.make("siren")
	host.put(_post, at)
	_post.reparent(self)
	_horn = Props.make("horn")
	_post.add_child(_horn)
	_horn.position = Vector3(0, 2.1, -0.03)
	_card = Props.label(_post, "", KitMesh.xf(Vector3(0, 1.55, 0.146)), 0.56, Color(0.93, 0.87, 0.7))
	_box = Props.make("charge")
	add_child(_box)
	_box.global_transform = ground(CHARGE_AT.x, CHARGE_AT.y)
	_plunger = Props.make("plunger")
	_box.add_child(_plunger)
	_plunger.position.y = 0.36
	_tin = _box.to_global(Vector3(0, 0, 2.6))
	_pebble = Props.make("pebble")
	add_child(_pebble)
	_pebble.global_transform = Transform3D(at.basis, _tin + up() * 0.1)
	_place(0.0)
	Vfx.burst("dust", at.origin, FxPalette.dust(0.4), 0.8)
	sound(at.origin, "post_up", "hydraulic", 0.8, -8.0)


func step(dt: float) -> void:
	_do_t += dt
	_flip_card(dt)
	match _do:
		Do.RISE:
			_place(ease_io(_do_t / RISE_S))
			if _do_t > RISE_S:
				_do_next(Do.WIND)
				sound(_post.to_global(Vector3(0, 2.4, 0)), "siren", "groan", 1.3, -8.0)
		Do.WIND:
			# The horn looks for him, a little past him, and back.
			var to: Vector3 = _post.to_local(lumi())
			var yaw: float = clampf(atan2(to.x, to.z), -1.3, 1.3)
			_horn.rotation.y = lerp_angle(_horn.rotation.y, yaw, 1.0 - exp(-dt * 2.5))
			_horn.rotation.x = 0.03 * sin(_do_t * 21.0) * clampf(_do_t, 0.0, 1.0)
			if _do_t > 3.6:
				_show(str(_n))
				_do_next(Do.COUNT_DOWN)
				say_new(_lines_before())
				offer(_box.global_transform, tr("%s   Push the plunger"), _pushed, 2.4)
		Do.COUNT_DOWN:
			if _too_near() and _held < HOLD_MOST_S:
				# Safety first: it does not count while somebody stands on it.
				if _held == 0.0:
					_show(tr("HOLD"))
					sound(at.origin, "", "blip", 0.7, -8.0)
				_held += dt
				_do_t = 0.0
			elif _do_t > TICK_S:
				_do_t = 0.0
				_n -= 1
				if _n == 1 and turn % 3 == 2 and not _again:
					_again = true  # one more time from three, to be on the safe side
					_n = 3
				_held = 0.001 if _held > 0.0 else 0.0
				_show(str(_n))
				sound(_post.to_global(Vector3(0, 1.6, 0)), "count", "tick", 0.75, -4.0)
				if _n <= 0:
					no_use()
					_do_next(Do.WAIT)
		Do.WAIT:
			_plunger.position.y = lerpf(0.36, 0.12, ease_io((_do_t - 0.6) / 0.25))
			if _do_t > 2.1:
				_pop()
				_do_next(Do.AFTER)
		Do.AFTER:
			if _pop_t < 0.75:
				_pop_t += dt
				var k: float = clampf(_pop_t / 0.75, 0.0, 1.0)
				_pebble.global_position = _tin + up() * (0.1 + 1.5 * k * (1.0 - k) - 0.06 * k) + at.basis.x * 0.45 * k
				_pebble.rotation.x += dt * 6.0
				if k >= 1.0:
					sound(_pebble.global_position, "", "click", 1.5, -10.0)
			if _do_t > 2.2 and _next_text == "" and _card.text == "0":
				_show(tr("DONE"))
				say_new(_lines_after())
			if _do_t > 9.0:
				_do_next(Do.SINK)
				sound(at.origin, "post_down", "hydraulic", 0.65, -10.0)
		Do.SINK:
			_place(1.0 - ease_io(_do_t / RISE_S))
			if _do_t > RISE_S:
				finish()


func _do_next(what: Do) -> void:
	_do = what
	_do_t = 0.0


## k: 0 under the sand, 1 up.
func _place(k: float) -> void:
	_post.global_transform = Transform3D(at.basis, at.origin - up() * (1.0 - k) * Props.POST_M)
	var b: Transform3D = ground(CHARGE_AT.x, CHARGE_AT.y)
	_box.global_transform = b.translated(-up() * (1.0 - k) * 1.6)
	_pebble.visible = k >= 1.0 or _pop_t > 0.0


func _show(text: String) -> void:
	_next_text = text
	_flip = 0.0


## The card drops shut, changes and opens again.
func _flip_card(dt: float) -> void:
	if _flip >= 1.0:
		return
	_flip = minf(1.0, _flip + dt / 0.28)
	if _flip > 0.5 and _next_text != "":
		_card.text = _next_text
		_card.pixel_size = (0.56 if _next_text.length() <= 2 else 1.1 / _next_text.length()) / 96.0
		_next_text = ""
	_card.scale.y = maxf(0.04, absf(_flip * 2.0 - 1.0))


func _too_near() -> bool:
	return lumi().distance_to(_tin) < 1.3


func _pushed() -> void:
	no_use()
	join()
	_n = 0
	_show("0")
	_do_next(Do.WAIT)
	_do_t = 0.5


func _pop() -> void:
	_pop_t = 0.0
	sound(_tin, "tiny_pop", "blip", 1.9, -5.0)
	Vfx.burst("puff", _tin + up() * 0.1, FxPalette.dust(0.55), 0.25)


func _lines_before() -> Array[Array]:
	return [
		[{"juno": tr("Blasting notice. We should stand behind something.")}, {"lumi": tr("I am the something.")}],
		[{"lumi": tr("Last time it was very small.")}, {"juno": tr("That is what they want you to think.")}],
	]


func _lines_after() -> Array[Array]:
	return [
		[{"juno": tr("Was that all of it?")}, {"lumi": tr("The pebble moved.")}],
		[{"juno": tr("Somebody filled in a form for that.")}],
		[{"lumi": tr("Good work, everyone.")}],
	]
