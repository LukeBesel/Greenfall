extends "res://planet/planets/anvil/fun/events_unit.gd"
## A steam valve has got hold of a tune and won't stop until someone turns it. Then it is quiet for
## two seconds, and has the last word.

var _valve: Node3D
var _tune: Array = []
var _k: int = 0
var _next: float = 1.0
var _t: float = 0.0
var _turned: bool = false


func start() -> void:
	_valve = Props.valve()
	add_child(_valve)
	solid(Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6))
	_tune = cfg["tune"]
	part.on_use(_valve, 2.1, func() -> String: return tr(str(cfg["prompt"])), _turn, func() -> bool: return not _turned and not over)
	talk("hello")


func _mouth() -> Vector3:
	return _valve.global_transform * Vector3(0, 1.75, 0)


func _whistle(steps: float, db: float = -5.0) -> void:
	var own: bool = Audio.has_sound("an_fun_whistle")
	Audio.play_at("an_fun_whistle" if own else "ochre_glint", _mouth(), semi(steps), db, 0.0, "", 12.0, 80.0)
	Vfx.burst("steam", _mouth(), Color(1, 1, 1, 0.4), 0.22)


func _process(delta: float) -> void:
	if over or _turned:
		return
	_t += delta
	_next -= delta
	if _next > 0.0:
		return
	if _t > float(cfg["blow_s"]):  # out of steam
		_whistle(-9.0, -10.0)
		end(false)
		return
	var beat: Array = _tune[_k % _tune.size()]  # [semitones or null, beats]
	_k += 1
	if beat[0] != null:
		_whistle(float(beat[0]))
	_next = float(beat[1]) * float(cfg["beat_s"])


func _turn() -> void:
	if _turned:
		return
	_turned = true
	Audio.play_at("hydraulic", _mouth(), 1.2, -8.0)
	var t: Tween = create_tween()
	t.tween_property(_valve.get_node("Wheel"), "rotation:z", -TAU * 1.5, 1.1).set_trans(Tween.TRANS_SINE)
	t.tween_callback(note.bind("off"))
	t.tween_interval(float(cfg["hush_s"]))
	t.tween_callback(_whistle.bind(7.0))
	t.tween_interval(0.22)
	t.tween_callback(_whistle.bind(12.0))
	t.tween_interval(1.6)
	t.tween_callback(func() -> void:
		talk("last", true)
		end(true))


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	await wait(3.0)
	if _k < 3:
		bad.append("does not whistle")
	await go_to(global_position, 1.2)
	await shoot(snap, "valve", Vector3(1.6, 1.8, 3.6), Vector3(0, 0.9, 0))
	if not pressed_e():
		bad.append("can't be turned")
	return bad
