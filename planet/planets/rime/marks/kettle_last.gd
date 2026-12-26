extends "res://planet/planets/rime/marks/kettle_mark.gd"
## 95%, Drill Camp: every base has sent its flag to the lane ("the last kettle is only played when everybody is
## there"), and the kettle with the 1 has come loose. E plays it. The first time it stops exactly as near as the Mess
## Hall's: eight all. After that it can be played as often as one likes, and stops now here, now there.

## Where it stops, as THEIRS in kettle_lane.gd: the first is that place seen in a mirror, just as near.
const STOPS: Array[Vector2] = [Vector2(-0.55, -0.42), Vector2(1.5, -0.3), Vector2(-1.7, 0.35), Vector2(-0.1, -0.12), Vector2(0.2, -0.95), Vector2(2.4, -0.6)]
const SLIDE_S: float = 5.0

var _rows: Array[Transform3D] = []
var _kettle: Node3D
var _hat: MeshInstance3D
var _busy: bool = false


func plan() -> void:
	at = beside(0, START, 0.0, PI)
	var k: int = 0
	for m: float in [32.4, 37.2]:
		k += 1
		for sd: float in [-1.0, 1.0]:
			keep_free("flags%d%s" % [k, "l" if sd < 0.0 else "r"], beside(0, m, sd * 2.3, 0.0), Vector2(0.5, 2.6))


func stand() -> void:
	set_stage()
	_rows = on_stage(strip(0, LANE_FROM, LANE_TO, 0.0))
	var b: KitMesh.Builder = Road.kit(460)
	var teams: Array = Props.TEAMS.keys()
	for k: int in teams.size():  # six to each side of the far half, past the board, the hats and the cup
		var sd: float = -1.0 if k % 2 == 0 else 1.0
		var foot: Transform3D = on_strip(_rows, 7.0 + floorf(k / 2.0) * 1.55, sd * 2.3)
		Props.flag(b, int(teams[k]), foot * Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.3 * sin(k * 1.7)), Vector3.ZERO))
	Props.ring(b, "paint:#c9432e", on_strip(_rows, START - LANE_FROM).translated_local(Vector3(0, 0.05, 0)), 0.42, 0.5, 26)
	shown(b)
	_kettle = Props.loose(0, stage)  # not under body: in play() the flags rise, the kettle has stood here all the time
	words("1", Vector3(0.0, 0.13, 0.29), 0.17, 0.2, Color(0.16, 0.18, 0.22), _kettle)
	use_at(at, _words, _play_it, 3.0)
	var n: int = int(state().get("played", 0))
	_put(_stop(n).x if n > 0 else START - LANE_FROM, _stop(n).y if n > 0 else 0.0, n * 1.3)
	tend(Vector3.ZERO)


## Where it lies after the n-th time (from 1), in metres along the lane from its start, and to the side.
func _stop(n: int) -> Vector2:
	return Vector2(TARGET - LANE_FROM, 0.0) + STOPS[maxi(n - 1, 0) % STOPS.size()]


## turn 0: its number to the yard, as it stood in kettle_one.gd.
func _put(s: float, x: float, turn: float) -> void:
	_kettle.transform = on_strip(_rows, s, x) * Transform3D(Basis(Vector3.UP, PI + turn), Vector3(0, 0.02, 0))


func play() -> void:
	body.position.y = -2.6
	knock("crunch", 0.8, -5.0)
	var tw: Tween = create_tween()
	tw.tween_property(body, "position:y", 0.0, 2.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	knock("chime", 1.0, -7.0)
	wobble(_kettle, 8.0)


## It still wears its hat, if Lumi gave it one (kettle_hats.gd).
func tend(_lumi: Vector3) -> void:
	var warm: bool = has_state("kettle_hats", "hat")
	if _hat == null and warm:
		_hat = Props.hat_on(_kettle, 0)
	if _hat != null:
		_hat.visible = warm


func _words() -> String:
	if _busy:
		return ""
	return prompt(tr("%s   slide the kettle again") if int(state().get("played", 0)) > 0 else tr("%s   slide the last kettle"))


## The result counts from the moment it is let go: whoever leaves before it stops finds it where it stopped.
func _play_it() -> void:
	if _busy:
		return
	_busy = true
	var n: int = used("played")
	var to: Vector2 = _stop(n)
	_put(START - LANE_FROM, 0.0, 0.0)
	knock("sweep", 0.7, -4.0)
	var tw: Tween = create_tween()
	tw.tween_method(_slide.bind(to, n * 1.3), 0.0, 1.0, SLIDE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for k: int in 4:  # the brooms
		tw.parallel().tween_callback(knock.bind("sweep", 1.3, -9.0)).set_delay(0.8 + k * 0.7)
	await tw.finished
	var there: Vector3 = _kettle.global_position
	knock("clink", 0.6, -4.0, there)
	if n == 1:
		knock("fanfare", 1.0, -8.0, there)
		tell(tr("Exactly as near as the other one. Eight all, and nobody has lost."))
	for id: String in ["kettle_board", "kettle_cup"]:
		if other(id) != null:
			other(id).tend(Vector3.ZERO)
	_busy = false


func _slide(f: float, to: Vector2, turn: float) -> void:
	_put(lerpf(START - LANE_FROM, to.x, f), to.y * f * f, turn * f)
