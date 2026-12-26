extends Node3D
## What each drifting thing does by itself, and what it does when Lumi presses E at it. A kind may
## have _tick_<id>(delta), _wave_<id>() (each time a wave lifts it) and _use_<id>(); its looks are
## in fun_drift_props.gd, its numbers and words in fun_drift.json. On Low only a few of its pieces move
## by themselves (FEW).

const SongProps := preload("res://planet/planets/tidewell/song_props.gd")
const Props := preload("res://planet/planets/tidewell/fun_drift_props.gd")
const HEAR_M: float = 130.0
const TUNE: Array[int] = [0, 4, 7, 9, 7, 5, 4, 2]  # semitones
const HUM: String = "cradle_drive"
const FEW: int = 4  # of a fleet, the ones that rock on Low

var thing: Node3D          # fun_drift_thing.gd
var lift: float = 0.0      # metres above (below) where it floats
var used: int = 0
var flipped: bool = false  # E has a second meaning now (use_again)
var busy: float = 0.0      # seconds until E works again
var log_: Array[String] = []  # what has happened, for the check

var _t: float = 0.0
var _next: float = 6.0
var _n: int = 0
var _tick: Callable
var _wave: Callable
var _hum: AudioStreamPlayer3D
var _can: Node3D
var _can_out: bool = false
var _shy: float = 0.0
var _down: bool = false
var _drop: float = -1.0
var _leaf: Tween
var _low: bool = false


func _ready() -> void:
	var kind: String = thing.kind
	_low = Settings.quality == Settings.Quality.LOW
	if _low:
		for lamp: Node in thing.look.find_children("*", "OmniLight3D", true, false):
			lamp.queue_free()
	if has_method("_tick_" + kind):
		_tick = Callable(self, "_tick_" + kind)
	if has_method("_wave_" + kind):
		_wave = Callable(self, "_wave_" + kind)
	if has_method("_start_" + kind):
		call("_start_" + kind)
	if has_method("_use_" + kind):
		# Only until he has tried it does it keep E from a bale that floats beside it.
		thing.fun.usable(self, float(thing.row["reach_m"]), words, _use, can_use, func() -> bool: return used == 0)


func _exit_tree() -> void:
	if thing != null and is_instance_valid(thing.fun):
		thing.fun.forget(self)


func words() -> String:
	return tr(str(thing.row["use_again" if flipped and thing.row.has("use_again") else "use"]))


func can_use() -> bool:
	return busy <= 0.0 and not _down and not thing.under and (thing.kind != "submarine" or part("Letter").visible)


func _use() -> void:
	busy = 2.0
	used += 1
	log_.append("used")
	call("_use_" + str(thing.kind))


func wave() -> void:
	if _wave.is_valid():
		_wave.call()


func _process(delta: float) -> void:
	_t += delta
	busy = maxf(0.0, busy - delta)
	if _tick.is_valid():
		_tick.call(delta)


func part(name_: String) -> Node3D:
	return thing.look.get_node(name_) as Node3D


## A sound of its own once the game has it (`wish`), until then one that is there.
func sound(wish: String, have: String, pitch: float, db: float, own_pitch: float = 1.0) -> void:
	if not thing.fun.at_ease():
		return  # a chapter has the word
	var own: bool = Audio.has_sound(wish)
	Audio.play_at(wish if own else have, thing.global_position, own_pitch if own else pitch, db, 0.0, "", 16.0, HEAR_M)


func after(s: float, what: Callable) -> void:
	var tw: Tween = create_tween()
	tw.tween_interval(s)
	tw.tween_callback(what)


func ring(size_m: float) -> void:
	var r: Node3D = SongProps.ring(size_m, 2.6)
	thing.add_child(r)


# --- An armada of ducks ---------------------------------------------------------------------------

func _tick_ducks(_delta: float) -> void:
	for k: int in FEW if _low else 13:
		var d: Node3D = part("Duck%d" % k)
		d.rotation = Vector3(0.07 * sin(_t * 1.5 - k * 0.6), 0.12 * sin(_t * 0.6 - k * 0.45), 0.09 * sin(_t * 1.2 - k * 0.8))
		if d.scale.y > 0.98:
			d.position.y = 0.035 * sin(_t * 1.9 - k * 0.7)
	if _t > _next:
		_next = _t + randf_range(16.0, 26.0)
		_squeak(0, 0.62)
		after(0.7, _squeak.bind(1 + randi() % 12, 1.25))


func _squeak(k: int, pitch: float) -> void:
	sound("tw_fun_duck_%s" % ("big" if k == 0 else "small"), "rubber_duck", pitch, -5.0 if k == 0 else -11.0)
	if _low and k >= FEW:
		return
	var d: Node3D = part("Duck%d" % k)
	var tw: Tween = d.create_tween()
	tw.tween_property(d, "scale", Vector3(1.12, 0.78, 1.12), 0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(d, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The admiral gives the word, and the fleet passes it on down the line.
func _use_ducks() -> void:
	busy = 5.0
	_next = _t + 20.0
	_squeak(0, 0.5)
	for k: int in range(1, 13):
		after(0.7 + k * 0.17, _squeak.bind(k, 1.1 + 0.03 * k))


# --- A piano --------------------------------------------------------------------------------------

func _wave_piano() -> void:
	if busy > 0.0:
		return
	_note(TUNE[_n % TUNE.size()] + (1 if _n % 2 == 0 else -1), -6.0)  # nearly
	log_.append("wrong note")
	_n += 1


func _note(semi: int, db: float) -> void:
	var pitch: float = pow(2.0, semi / 12.0)
	sound("tw_fun_piano", "ding", 0.5 * pitch, db, pitch)
	var key: Node3D = part("Key")
	key.position.x = -0.024 + clampi(semi, -7, 12) * 0.048
	var tw: Tween = key.create_tween()
	tw.tween_property(key, "rotation:x", 0.09, 0.06)
	tw.tween_property(key, "rotation:x", 0.0, 0.3)


func _use_piano() -> void:
	busy = 4.5
	for k: int in 5:
		after(k * 0.42, _note.bind([0, 4, 7, 9, 12][k], -4.0))


# --- A vending machine ----------------------------------------------------------------------------

func _start_vending() -> void:
	var own: bool = Audio.has_sound("tw_fun_vending_hum")
	var takes: Array = Audio.streams_of("tw_fun_vending_hum" if own else HUM)
	if takes.is_empty():
		return
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = "SFX"
	_hum.stream = takes[0]
	_hum.pitch_scale = 1.0 if own else 0.7
	_hum.volume_db = -14.0
	_hum.unit_size = 9.0
	_hum.max_distance = 70.0
	add_child(_hum)
	_hum.finished.connect(_hum.play)
	_hum.play()


## Lumi has come to the water's edge, or out onto the water.
func _at_shore() -> bool:
	var c: int = thing.fun.field.grid.cell_at_exact(thing.fun.lumi.global_position.normalized())
	return thing.lumi_m() < 60.0 and (thing.fun.field.is_water(c) or thing.fun.by_water(c))


func _tick_vending(delta: float) -> void:
	if _hum != null and _t > _next:
		_next = _t + 0.5
		_hum.stream_paused = not thing.fun.at_ease()
	if not _can_out and _t > 4.0 and thing.m < thing.length and _at_shore() and thing.fun.at_ease():
		_let_go()
	if _can == null or not _can.visible:
		return
	var lumi: Vector3 = thing.fun.lumi.global_position
	var up: Vector3 = _can.global_position.normalized()
	var to: Vector3 = (lumi - _can.global_position).slide(up)
	if to.length() < 2.6:
		_can.visible = false
		log_.append("can")
		Audio.play("clink", 1.2, -8.0)
		thing.fun.gift(_can.global_position, float(thing.fun.parts[thing.get_parent().id].cfg["gift_s"]))
		return
	var next: Vector3 = (_can.global_position + to.normalized() * delta * 2.4).normalized()
	if thing.fun.field.is_water(thing.fun.field.grid.cell_at_exact(next)):
		up = next  # else it waits at the edge until he comes for it
	_can.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, to.slide(up).normalized()).rotated(up, 1.2 * sin(_t * 0.7)), thing.sea.top(up) + up * 0.05 * sin(_t * 2.6)).scaled_local(Vector3.ONE * 1.7)


func _let_go() -> void:
	_can_out = true
	log_.append("let go")
	sound("tw_fun_vending_drop", "clunk", 1.1, -5.0)
	var flap: Node3D = part("Flap")
	var tw: Tween = flap.create_tween()
	tw.tween_property(flap, "rotation:x", -1.1, 0.18)
	tw.tween_property(flap, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	after(0.25, func() -> void:
		_can = Props.can()
		_can.top_level = true
		add_child(_can)
		_can.global_position = thing.sea.top((thing.global_position + thing.global_basis.z * 1.6).normalized()))


## It keeps its one can for the first who asks. After that it only thinks about it.
func _use_vending() -> void:
	if not _can_out:
		_let_go()
		return
	busy = 3.0
	Audio.play_at("click", thing.global_position, 0.9, -6.0)
	after(0.8, sound.bind("tw_fun_vending_empty", "servo", 0.6, -12.0))


# --- A door ---------------------------------------------------------------------------------------

func _tick_door(_delta: float) -> void:
	if _t > _next and thing.lumi_m() < 100.0 and busy <= 0.0:
		_next = _t + randf_range(13.0, 20.0)
		_knock(3, 1.0)
		log_.append("knock")


func _knock(times: int, pitch: float) -> void:
	for k: int in times:
		after(k * 0.32, sound.bind("tw_fun_knock", "thunk", 1.25 * pitch, -6.0, pitch))


## It opens, there is nobody, it shuts.
func _use_door() -> void:
	busy = 9.0
	_next = _t + 24.0
	_knock(2, 1.15)
	var leaf: Node3D = part("Leaf")
	_leaf = leaf.create_tween()
	_leaf.tween_interval(1.5)
	_leaf.tween_callback(sound.bind("tw_fun_door_creak", "squeak", 0.55, -9.0))
	_leaf.tween_property(leaf, "rotation:y", -1.75, 1.8).set_trans(Tween.TRANS_SINE)
	_leaf.tween_interval(2.6)
	_leaf.tween_property(leaf, "rotation:y", 0.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_leaf.tween_callback(sound.bind("tw_fun_door_shut", "clunk", 0.7, -4.0))


# --- Deckchairs -----------------------------------------------------------------------------------

func _tick_deckchairs(delta: float) -> void:
	var top: Node3D = part("Umbrella")
	if not flipped:
		top.rotate_y(delta * 0.16)
	top.rotation.z = 0.03 * sin(_t * 0.9)
	if _t > _next:
		_next = _t + randf_range(9.0, 15.0)
		sound("tw_fun_deck_creak", "squeak", 0.5, -17.0)


func _use_deckchairs() -> void:
	var top: Node3D = part("Umbrella")
	var from: Node3D = top.get_node("Down" if flipped else "Up")
	var to: Node3D = top.get_node("Up" if flipped else "Down")
	var opening: bool = flipped
	flipped = not flipped
	sound("tw_fun_umbrella", "sweep", 1.2 if opening else 0.8, -7.0)
	# The cloth goes in, then the other shape takes over at the same width.
	var tw: Tween = create_tween()
	tw.tween_property(from, "scale", Vector3(2.6, 0.6, 2.6) if opening else Vector3(0.2, 1.5, 0.2), 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		from.visible = false
		from.scale = Vector3.ONE
		to.visible = true
		to.scale = Vector3(0.35, 1.4, 0.35) if opening else Vector3(1.6, 0.9, 1.6))
	tw.tween_property(to, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- A shy submarine ------------------------------------------------------------------------------

func _start_submarine() -> void:
	_down = true
	lift = -3.4
	_next = 0.0
	if thing.fun.parts[thing.get_parent().id].notes_left("submarine") <= 0:
		part("Letter").visible = false


func _tick_submarine(delta: float) -> void:
	part("Screw").rotate_z(delta * 7.0 * thing.hold)
	part("Winder").rotate_y(-delta * 1.1)
	lift = move_toward(lift, -3.4 if _down else 0.0, delta * (1.5 if _down else 0.7))
	var scope: Node3D = part("Scope")
	var far: float = thing.lumi_m()
	if _down:
		scope.rotation.y = lerp_angle(scope.rotation.y, 0.0, 1.0 - exp(-3.0 * delta))
		if _t > _next and far < 130.0:
			_down = false
			_shy = 0.0
			log_.append("up")
			ring(5.0)
			sound("tw_fun_sub_up", "pop", 0.6, -8.0)
		return
	if lift < -0.05:
		return
	var watched: bool = thing.seen(17.0, 80.0)
	if far < 11.0:  # too late to hide: it keeps still
		thing.hold = 0.15
		_shy = minf(_shy, 1.0)
	elif watched:
		_shy += delta
	if watched or far < 11.0:
		var to: Vector3 = (thing.look.global_transform.affine_inverse() * thing.fun.lumi.global_position)
		scope.rotation.y = lerp_angle(scope.rotation.y, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))
	else:
		scope.rotation.y += delta * 0.9 * signf(sin(_t * 0.5))
	if _shy > 5.0:
		_dive(randf_range(8.0, 12.0))
		log_.append("dived")


func _dive(for_s: float) -> void:
	_down = true
	_next = _t + for_s
	thing.hold = 1.0
	ring(4.0)
	sound("tw_fun_sub_dive", "blip", 0.7, -7.0)
	after(0.35, sound.bind("tw_fun_sub_bubbles", "pop", 0.45, -11.0))


func _use_submarine() -> void:
	part("Letter").visible = false
	Audio.play("sweep", 1.4, -8.0)
	thing.fun.parts[thing.get_parent().id].next_note("submarine")
	after(1.6, _dive.bind(14.0))


# --- A clock --------------------------------------------------------------------------------------

func _start_clock() -> void:
	_hands(randf_range(0.0, 12.0), 0.0)
	_next = 9.0


func _hands(hour: float, time_s: float) -> void:
	_n = int(hour) % 12
	for e: Array in [["Hour", -TAU * hour / 12.0], ["Minute", -TAU * fmod(hour, 1.0)]]:
		if time_s <= 0.0:
			part(e[0]).rotation.z = e[1]
		else:
			create_tween().tween_property(part(e[0]), "rotation:z", float(e[1]) - TAU, time_s).set_trans(Tween.TRANS_SINE)


func _tick_clock(_delta: float) -> void:
	var was: float = part("Pendulum").rotation.z
	part("Pendulum").rotation.z = 0.16 * sin(_t * PI)
	if was * part("Pendulum").rotation.z < 0.0 and thing.lumi_m() < 40.0:
		sound("tw_fun_clock_tick", "tick", 0.7, -16.0)
	if _t > _next and thing.lumi_m() < HEAR_M:
		_next = _t + randf_range(32.0, 44.0)
		_strike()


## Never the hour its hands show.
func _strike() -> void:
	var shown: int = 12 if _n == 0 else _n
	var times: int = randi_range(2, 6)
	if times == shown:
		times += 1
	log_.append("struck %d at %d" % [times, shown])
	for k: int in times:
		after(k * 1.35, sound.bind("tw_fun_clock_strike", "tidewell_bell", 1.35, -6.0))


func _use_clock() -> void:
	busy = 14.0
	var sky: SkyDirector = thing.fun.world.get("sky_director") as SkyDirector
	_hands(fmod((sky.time_of_day if sky != null else 0.5) * 24.0, 12.0), 1.8)
	sound("tw_fun_clock_wind", "servo", 0.9, -10.0)
	_next = _t + 3.4


# --- Left flip-flops ------------------------------------------------------------------------------

func _tick_lefts(_delta: float) -> void:
	part("Flag").rotation.y = 0.5 * sin(_t * 1.3)


func _wave_lefts() -> void:
	sound("tw_fun_flipflop", "thud", 1.7, -18.0)


func _use_lefts() -> void:
	busy = 3.0
	var one: Node3D = part("Loose")
	var from: Transform3D = one.transform
	sound("tw_fun_flipflop", "pop", 0.8, -8.0)
	var tw: Tween = one.create_tween()
	tw.tween_property(one, "position", from.origin + Vector3(0, 0.9, 0.35), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(one, "rotation:y", from.basis.get_euler().y + TAU, 1.3).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: thing.fun.parts[thing.get_parent().id].next_note("lefts"))
	tw.tween_property(one, "position", from.origin, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		one.transform = from
		sound("tw_fun_flipflop", "thud", 1.6, -9.0))


# --- A bath ---------------------------------------------------------------------------------------

func _tick_bath(delta: float) -> void:
	var sail: Node3D = part("Sail")
	sail.scale.z = 1.0 + 0.22 * sin(_t * 0.7) + 0.05 * sin(_t * 2.9)
	sail.rotation.x = 0.03 * sin(_t * 0.9)
	var drip: Node3D = part("Drip")
	if _drop >= 0.0:
		_drop += delta
		drip.position.y = 0.6 - 4.9 * _drop * _drop
		if drip.position.y < 0.24:
			_drop = -1.0
			drip.visible = false
			_n += 1
			if thing.lumi_m() < 45.0:
				sound("tw_fun_drip", "clink", 1.9 + 0.1 * (_n % 2), -15.0)
	elif _t > _next:
		_next = _t + (1.7 if not flipped else 1.0e6)
		_drop = 0.0
		drip.visible = true


func _use_bath() -> void:
	flipped = not flipped
	sound("tw_fun_tap", "squeak", 0.9, -9.0)
	_next = _t + (5.0 if flipped else 0.6)  # off: there is always one more


# --- A traffic light ------------------------------------------------------------------------------

func _tick_lights(_delta: float) -> void:
	for k: int in 3:
		var b: Node3D = part("Boat%d" % k)
		b.rotation = Vector3(0.05 * sin(_t * 1.4 - k), 0.12 * sin(_t * 0.5 + k), 0.07 * sin(_t * 1.1 - k * 1.3))
		b.position.y = 0.04 * sin(_t * 1.6 - k * 0.9)


func _lamp(name_: String, on: bool) -> void:
	((part(name_) as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled = on


func _use_lights() -> void:
	busy = 22.0
	Audio.play_at("click", thing.global_position, 0.8, -5.0)
	after(1.6, func() -> void:
		_lamp("Red", false)
		_lamp("Green", true)
		log_.append("green")
		sound("tw_fun_lights", "clunk", 1.5, -9.0))
	for k: int in 3:
		var b: Node3D = part("Boat%d" % k)
		var from: float = b.position.z
		var tw: Tween = b.create_tween()
		tw.tween_interval(2.3 + k * 0.8)
		tw.tween_property(b, "position:z", from - 9.0, 6.0).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(2.0 - k * 0.4)
		tw.tween_property(b, "position:z", from, 8.0).set_trans(Tween.TRANS_SINE)  # round they come again
	after(11.0, func() -> void:
		_lamp("Green", false)
		_lamp("Red", true)
		sound("tw_fun_lights", "clunk", 1.4, -12.0))
