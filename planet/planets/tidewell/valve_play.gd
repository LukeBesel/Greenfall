extends "res://planet/planets/tidewell/outer_play.gd"
## Sunk Pier: six valves still let the cannery's old water into the bay. The foreman's board has a
## rhyme for the order they close in, one line for each; every valve has a picture on it, and the
## card shows the line it is at. A wrong valve springs back. Whoever reads the board again is shown
## the right one by the marker.

## Pictures in the order of the rhyme (planet.json: "lines").
const SIGNS: PackedStringArray = ["crab", "anchor", "star", "octopus", "fish", "bell"]
const NAMES: Dictionary = {"crab": "crab", "anchor": "anchor", "star": "starfish", "octopus": "octopus", "fish": "fish", "bell": "bell"}
const WRONG_SHOWS: int = 2  # after so many wrong turns the marker helps by itself

var _board: Node3D
var _valves: Array[Node3D] = []
var _shown: bool = false  # the marker stands on the right valve
var _wrong: int = 0


func lay_out() -> void:
	var foot: Vector3 = jobs.get("_purpose").landmark(jobs.get("_site"))["pos"]
	_board = Node3D.new()
	_board.name = "Board"
	add_child(_board)
	_board.global_transform = jobs.call("_stand", jobs.call("_dock_point", foot), jobs.get("_purpose").sm.pad_xf(jobs.get("_site")).origin)
	jobs.call("_make_room", _board.global_position)
	_board.add_child(Props.board())
	usable(_board, 3.0, _board_words, _read_board, due)
	for k: int in count():
		var valve := Node3D.new()
		valve.name = "Valve%d" % k
		add_child(valve)
		valve.global_transform = jobs.call("_stand", spot_at(k), jobs.get("_purpose").sm.pad_xf(jobs.get("_site")).origin)
		_valves.append(valve)
		_dress(k)
		usable(valve, 2.8, _valve_words.bind(k), _turn.bind(k), _can_turn.bind(k))


## The spots are laid farthest from each other; the rhyme goes to and fro between them.
static func sign_of(k: int, of: int) -> int:
	return (k * 2 + (1 if k * 2 >= of else 0)) % of if of % 2 == 0 else (k * 2) % of


func _valve_of(line: int) -> int:
	for k: int in count():
		if sign_of(k, count()) == line:
			return k
	return -1


func _dress(k: int) -> void:
	for old: Node in _valves[k].get_children():
		_valves[k].remove_child(old)  # _turn looks for the new one's wheel at once
		old.queue_free()
	_valves[k].add_child(Props.valve(SIGNS[sign_of(k, count())], done(k)))


func _line() -> int:
	return (state().get("done", []) as Array).size()


func _is_read() -> bool:
	return state().get("read", false)


func _board_words() -> String:
	return "E   " + (tr("read the foreman's board") if not _is_read() else tr("read the board again"))


func _read_board() -> void:
	if not due():
		return
	_shown = _is_read() and _all_clear()
	state()["read"] = true
	var lines: PackedStringArray = []
	for i: int in count():
		lines.append(tr(str((step["lines"] as Array)[i])))
	read(tr(str(step["board_title"])), tr(str(step["board"])) + "\n\n" + "\n".join(lines))


func _all_clear() -> bool:
	return range(count()).all(func(k: int) -> bool: return clean(spot_hex(k)))


func _valve_words(k: int) -> String:
	return "E   " + tr("turn the valve with the %s") % tr(NAMES[SIGNS[sign_of(k, count())]])


func _can_turn(k: int) -> bool:
	return due() and _is_read() and not done(k) and clean(spot_hex(k)) and _all_clear()


func _turn(k: int) -> void:
	if not _can_turn(k):
		return
	var wheel: Node3D = _valves[k].find_child("Wheel", true, false) as Node3D
	if sign_of(k, count()) != _line():
		_wrong += 1
		_shown = _shown or _wrong >= WRONG_SHOWS
		Audio.play("clank", 0.7, -4.0)
		if wheel != null:
			var back: Tween = wheel.create_tween()
			back.tween_property(wheel, "rotation:z", 0.9, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			back.tween_property(wheel, "rotation:z", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		EventBus.toast.emit(tr("It springs back. Not that one yet."), "info")
		return
	_wrong = 0
	_shown = false
	jobs.call("count_done", k)
	Audio.play("clank", 1.0, -4.0)
	Audio.play("sweep", 0.8, -4.0)
	_dress(k)
	wheel = _valves[k].find_child("Wheel", true, false) as Node3D
	if wheel != null:
		wheel.create_tween().tween_property(wheel, "rotation:z", 0.0, 1.4).from(-TAU * 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	Vfx.burst("puff", _valves[k].global_position + _valves[k].global_basis.y * 0.8, Color(0.75, 0.93, 1.0, 0.8), 1.2)


func focus() -> Dictionary:
	if _board == null or _line() >= count():
		return {}
	if not _is_read():
		return {"pos": _board.global_position, "text": tr(str(step["read_text"])), "dock": true}
	var dirty: int = _nearest_dirty()
	if dirty >= 0:
		return clear_first(spot_hex(dirty), str(step["clear_text"]))
	var line: String = tr(str((step["lines"] as Array)[_line()]))
	if _shown:
		var k: int = _valve_of(_line())
		return {"pos": spot_at(k), "text": line, "spot": k}
	return {"pos": _board.global_position, "text": line, "dock": true}


func _nearest_dirty() -> int:
	var best: int = -1
	var best_d: float = INF
	for k: int in count():
		var d: float = spot_at(k).distance_to(lumi.global_position)
		if not clean(spot_hex(k)) and d < best_d:
			best_d = d
			best = k
	return best


func use_focus() -> void:
	var at: Dictionary = focus()
	if at.has("dock"):
		_read_board()
	elif at.has("spot"):
		_turn(int(at["spot"]))
