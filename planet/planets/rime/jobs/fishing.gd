extends "res://planet/planets/rime/jobs/rime_job.gd"
## Lantern Lake's own job: Lumi fishes what people lost out of the lake with a magnet on a rod. Nine holes in
## the ice. At a hole he lets the magnet down: the float lies still, trembles or dips, the nearer the harder,
## and leans to where the thing lies. A red ribbon stays on the ice and points the same way (rolled up on
## its stake where nothing was felt), so two of them cross at the right hole. There the line goes taut, he pulls it up and carries it to the shelf.
## Then two things lie there at once and the ribbons disagree; one lies between two holes and slides along
## under the ice; the last one lies under the hole that froze over.
## Every find leaves an ice lantern burning at its hole, and in the end they burn at all nine.
## Rules without the world: fishing_rules.gd. Models: fishing_props.gd. State: rod, hand (what hangs on the
## magnet), at (the hole each thing came out of), tried [[hole, thing]..], open, wrong, said.

const Rules := preload("res://planet/planets/rime/jobs/fishing_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/fishing_props.gd")

enum { IDLE, SINK, READ, TAUT, BUSY }

const ICE_Y: float = 0.045       # the lake's surface in the base's own space (rime_bases.gd _lake)
const WATER_Y: float = 0.062
const SHELF := Vector2(11.6, -1.2)
const SHELF_TO := Vector2(13.6, 5.0)
const REACH_M: float = 2.35      # from a hole's middle
const LEAVE_M: float = 3.1       # further off the line comes in by itself
const TIP_Y: float = 1.75        # the rod's tip over the hole
const HANG_M: float = 0.95       # the magnet under the tip when it is carried
const DEEP_M: float = 3.0        # and when it is down
const FLOAT_M: float = 0.72      # the float over the magnet
const BIG: float = 1.4            # the float is drawn so much bigger at a hole: it is what he reads
const SINK_S: float = 1.3
const READ_S: float = 0.9        # so long the float settles before the ribbon is laid
const SEE_M: float = 60.0
const VIEW := Vector2(-0.98, 6.4)  # the view's pitch and distance at a hole: over Lumi's head into it
const HANDS := Vector3(0.3, 0.55, 0.2)  # the stand-in's, where there is no claw to ask

var _lake: Node3D                # the base's own space
var _lies: Array[Vector2] = []
var _shelf: Node3D
var _spots: Array[Node3D] = []
var _water: Array[MeshInstance3D] = []
var _lanterns: Array[Node3D] = []
var _ribbons: Array[MeshInstance3D] = []
var _stands: Array[MeshInstance3D] = []
var _lid: Array[MeshInstance3D] = []
var _flame: MeshInstance3D
var _rod: MeshInstance3D
var _line: MeshInstance3D
var _low: MeshInstance3D         # the line from the float down to the magnet
var _magnet: MeshInstance3D
var _bob: MeshInstance3D
var _shade: MeshInstance3D
var _load: MeshInstance3D
var _solid_lid: bool = false

var _phase: int = IDLE
var _hole: int = -1
var _thing: int = -1             # what the magnet feels there
var _pulls: int = 0
var _out: float = 0.0            # 0 carried, 1 held over the hole
var _drop: float = HANG_M        # the magnet under the rod's tip
var _lean := Vector2.ZERO        # of the float, in the lake's x and z
var _slide: float = 0.0          # how far off its hole a held thing still lies, 1 to 0
var _t: float = 0.0
var _since: float = 0.0
var _duck_was: float = 0.0
var _sway := Vector3.ZERO
var _was_at := Vector3.ZERO
var _look: float = 0.0
var _awake: bool = false
var _bot: bool = false
var _tune: int = -1
var _check: Node
var _tune_t: float = 0.0
var _view: float = 0.0           # how far the view has come down to the hole
var _view_by := Vector2.ZERO     # pitch and metres it moves for that


func plan() -> Array:
	_lies = Rules.lay(int(step.get("seed", 1)))
	var out: Array = []
	for k: int in int(step["count"]):
		var p: Vector3 = base_point(_lies[k].x, _lies[k].y)
		out.append([p.x, p.y, p.z, 0])
	return out


# --- What stands there --------------------------------------------------------------------------------

func lay_out() -> void:
	_lies = Rules.lay(int(step.get("seed", 1)))
	_lake = Node3D.new()
	_lake.name = "Lake"
	add_child(_lake)
	_lake.global_transform = base().global_transform
	make_room(_lake.to_global(Vector3(22.0, 0, 3.0)), 14.5)
	make_room(_lake.to_global(Vector3(SHELF.x, 0, SHELF.y)), 4.0)
	_build_shelf()
	await get_tree().process_frame
	if not is_instance_valid(_lake):
		return
	_build_holes()
	await get_tree().process_frame
	if not is_instance_valid(_lake):
		return
	_build_rod()
	_dress()
	if DevHooks.has("fishing-check") and not _has_rod() and not on_stage() and done_count() == 0:
		_check = (load("res://planet/planets/rime/jobs/fishing_check.gd") as GDScript).new()
		add_child(_check)
		_check.call("run", self)


func _build_shelf() -> void:
	_shelf = Node3D.new()
	_shelf.name = "ShelfStand"
	_lake.add_child(_shelf)
	var way: Vector2 = SHELF_TO - SHELF
	_shelf.transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), Vector3(SHELF.x, base().ground_y(SHELF.x, SHELF.y), SHELF.y))
	Props.shelf(_shelf)
	for k: int in Rules.THINGS:
		var it: MeshInstance3D = Props.thing(k)
		_shelf.add_child(it)
		it.position = Props.PLACE[k][0]
		it.rotation.y = Props.PLACE[k][1]
		_stands.append(it)
	_flame = Props.flame()
	_shelf.add_child(_flame)
	_flame.position = Vector3(1.42, 1.32, 0.13)
	usable(_shelf, 2.7, _shelf_words, _use_shelf, _can_shelf)


func _build_holes() -> void:
	var ice: Material = base().call("_ice_mat", "clear")
	Props.rims(_lake, Rules.HOLES, ICE_Y, ice, range(4).map(func(i: int) -> Mesh: return base().call("_lumpy", i, 0.35, 1.6)))
	var warm: ShaderMaterial = Props.lit_ice(ice as ShaderMaterial)
	var disc: Mesh = Props.water()
	var wet: ShaderMaterial = Props.water_mat()
	for h: int in Rules.HOLES.size():
		var at := Vector3(Rules.HOLES[h].x, 0, Rules.HOLES[h].y)
		var spot := Node3D.new()
		spot.name = "Hole%d" % h
		_lake.add_child(spot)
		spot.position = at + Vector3(0, ICE_Y, 0)
		_spots.append(spot)
		var w := MeshInstance3D.new()
		w.mesh = disc
		w.material_override = wet
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.scale = Vector3.ONE * (Props.HOLE_R * 2.0 + 0.1)
		_lake.add_child(w)
		w.position = at + Vector3(0, WATER_Y, 0)
		_water.append(w)
		var lamp: Node3D = Props.lantern(warm)
		_lake.add_child(lamp)
		lamp.position = at + _lamp_side(h) * 1.12 + Vector3(0, ICE_Y, 0)
		_lanterns.append(lamp)
		TideProps.solid_cyl(_lake, at, Basis(), Vector3.ZERO, Vector3(0, 0.9, 0), Props.HOLE_R + 0.08)  # nobody steps in
		usable(spot, REACH_M, _hole_words.bind(h), _use_hole.bind(h), _can_hole.bind(h))
	_lid = Props.lid(base().call("_ice_mat", "frost"))
	for p: MeshInstance3D in _lid:
		_spots[Rules.SHUT].add_child(p)
	_shade = Props.shade()
	_lake.add_child(_shade)
	_shade.visible = false


## Away from the hut in front of its hole; the others' to the south.
func _lamp_side(h: int) -> Vector3:
	var v: Vector2 = [Vector2(0.95, 0.3), Vector2(0.75, 0.65), Vector2(0.55, 0.83), Vector2(0.55, -0.83), Vector2(-0.6, 0.8),
		Vector2(-0.7, 0.7), Vector2(0.7, 0.7), Vector2(0.8, 0.6), Vector2(-0.3, 0.95)][h].normalized()
	return Vector3(v.x, 0, v.y)


func _build_rod() -> void:
	_rod = Props.rod()
	_line = Props.line()
	_low = Props.line()
	_magnet = Props.magnet()
	_bob = Props.bob()
	for n: Node3D in [_rod, _line, _low, _magnet, _bob]:
		_lake.add_child(n)
	process_priority = 10  # after Lumi has moved his claw


## Everything as state() says.
func _dress() -> void:
	var s: Dictionary = state()
	var over: bool = all_done()
	for k: int in Rules.THINGS:
		_stands[k].visible = done(k)
	_flame.visible = done(3)
	for h: int in Rules.HOLES.size():
		var lit: bool = over or _found_at().has(h)
		_lanterns[h].visible = lit
		_water[h].set_instance_shader_parameter("warm", 1.0 if lit else 0.0)
	for p: MeshInstance3D in _lid:
		p.visible = not _is_open()
	for r: MeshInstance3D in _ribbons:
		r.queue_free()
	_ribbons.clear()
	if not over:
		for t: Array in s.get("tried", []):
			_lay_ribbon(int(t[0]), int(t[1]), false)
	_hold(_in_hand())
	_place_rod()


func _found_at() -> Array[int]:
	var out: Array[int] = []
	for h: Variant in state().get("at", []):
		out.append(int(h))
	return out


func _is_open() -> bool:
	return all_done() or bool(state().get("open", false))


func _has_rod() -> bool:
	return bool(state().get("rod", false)) and not all_done()


func _in_hand() -> int:
	return -1 if all_done() else int(state().get("hand", -1))


## Found: on the shelf, or on the way to it.
func _found() -> Array:
	var out: Array = range(Rules.THINGS).filter(func(k: int) -> bool: return done(k))
	if _in_hand() >= 0:
		out.append(_in_hand())
	return out


func _hold(k: int) -> void:
	if is_instance_valid(_load):
		_load.queue_free()
	_load = null
	if k < 0:
		return
	_load = Props.thing(k)
	_magnet.add_child(_load)
	_load.position = Vector3(0, -0.36 - Props.TALL[k], 0.12 if k == 4 else 0.0)


func _lay_ribbon(h: int, k: int, fresh: bool) -> void:
	var way: Vector2 = _lies[k] - Rules.HOLES[h]
	var r: MeshInstance3D = Props.ribbon(Rules.tug(h, _lies[k]) > 0.0)
	_lake.add_child(r)
	r.position = _spots[h].position
	r.rotation.y = atan2(way.x, way.y)
	_ribbons.append(r)
	if fresh:
		r.scale = Vector3(1, 1, 0.55)
		r.create_tween().tween_property(r, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		sound("ri_fishing_ribbon", "sweep", 1.5, -14.0)


# --- The shelf -----------------------------------------------------------------------------------------

func _word(id: String) -> String:
	return tr(str((step["words"] as Dictionary)[id]["prompt"]))


func _say(id: String) -> void:
	_wren(str((step["says"] as Dictionary)[id]["line"]))


## Each of these only once a save.
func _say_once(id: String) -> void:
	var said: Array = state().get("said", [])
	if said.has(id):
		return
	said.append(id)
	state()["said"] = said
	_say(id)


func _wren(line: String) -> void:
	Subtitles.say(tr(line), "wren")


func _can_shelf() -> bool:
	if all_done():
		return _tune < 0
	return due() and _phase == IDLE and (not _has_rod() or _in_hand() >= 0)


func _shelf_words() -> String:
	if all_done():
		return _word("wind")
	if not _has_rod():
		return _word("take")
	return tr(str(step["things"][_in_hand()]["prompt"]))


func _use_shelf() -> void:
	if not _can_shelf():
		return
	if all_done():
		_play_tune()
	elif not _has_rod():
		state()["rod"] = true
		_drop = 0.4
		sound("ri_fishing_take", "clunk", 1.3, -8.0)
		_say_once("rod")
	else:
		_put_down(_in_hand())


func _put_down(k: int) -> void:
	state()["hand"] = -1
	finish(k)
	_hold(-1)
	var it: MeshInstance3D = _stands[k]
	it.visible = true
	it.scale = Vector3.ONE * 0.86
	it.create_tween().tween_property(it, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sound("ri_fishing_shelf", "thud", 1.4, -9.0)
	_flame.visible = done(3)
	if k == 3:
		sound("ri_fishing_lamp", "ding", 0.7, -10.0)
	if all_done():
		_the_end()
	elif Rules.waiting(_found()).size() == 2:
		_say_once("two")


## The lake lights up, hole by hole, from the shelf outward, and the music box plays.
func _the_end() -> void:
	_rack_rod()
	for r: MeshInstance3D in _ribbons:
		r.queue_free()
	_ribbons.clear()
	var order: Array = range(Rules.HOLES.size())
	order.sort_custom(func(a: int, b: int) -> bool: return Rules.HOLES[a].distance_to(SHELF) < Rules.HOLES[b].distance_to(SHELF))
	var go: Tween = create_tween()
	go.tween_interval(0.8)
	for h: int in order:
		if _lanterns[h].visible:
			continue
		go.tween_callback(_light.bind(h))
		go.tween_interval(0.45)
	_play_tune()
	_say("end")


func _light(h: int) -> void:
	var lamp: Node3D = _lanterns[h]
	lamp.visible = true
	lamp.scale = Vector3.ONE * 0.4
	var go: Tween = lamp.create_tween().set_parallel()
	go.tween_property(lamp, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var w: MeshInstance3D = _water[h]
	go.tween_method(func(v: float) -> void: w.set_instance_shader_parameter("warm", v), 0.0, 1.0, 0.8)
	sound("ri_fishing_lantern", "ding", 0.85, -14.0)


const TUNE: Array[int] = [0, 4, 7, 12, 11, 7, 9, 5, 4, 7, 2, 4, 0]


func _play_tune() -> void:
	_tune = 0
	_tune_t = 0.6
	if Audio.has_sound("ri_fishing_tune"):
		Audio.play("ri_fishing_tune", 1.0, -6.0)


func _tick_tune(delta: float) -> void:
	_tune_t -= delta
	if _tune_t > 0.0:
		return
	if _tune >= TUNE.size():
		_tune = -1
		return
	if not Audio.has_sound("ri_fishing_tune"):
		Audio.play("ding", 1.5 * pow(2.0, TUNE[_tune] / 12.0), -13.0, 0.0)
	_tune += 1
	_tune_t = 0.34 if _tune % 4 else 0.62


# --- At a hole -------------------------------------------------------------------------------------------

func _shut(h: int) -> bool:
	return h == Rules.SHUT and not _is_open()


func _can_hole(h: int) -> bool:
	if not due() or not _has_rod() or _in_hand() >= 0 or _phase == BUSY or all_done():
		return false
	return _hole != h or _phase != SINK


func _hole_words(h: int) -> String:
	if _shut(h):
		return _word("knock")
	if _hole != h:
		return _word("lower")
	return _word("pull") if _phase == TAUT else _word("wind_in")


func _use_hole(h: int) -> void:
	if not _can_hole(h):
		return
	if _shut(h):
		_knock()
	elif _hole != h:
		_lower(h)
	elif _phase == TAUT:
		_pull()
	else:
		_wind_in()


## The magnet falls on the lid: it cracks along its seams, tips and sinks.
func _knock() -> void:
	state()["open"] = true
	_wind_in()
	sound("ri_fishing_crack", "crunch", 0.8, -4.0)
	for i: int in _lid.size():
		var p: MeshInstance3D = _lid[i]
		var home: Vector3 = p.get_meta("home")
		var go: Tween = p.create_tween().set_parallel()
		go.tween_property(p, "position", home * 1.12 + Vector3(0, -0.02, 0), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		go.tween_property(p, "rotation", Vector3(home.z, 0, -home.x) * 0.7, 0.9).set_trans(Tween.TRANS_SINE)
		go.chain().tween_property(p, "position", home + Vector3(0, -0.4, 0), 1.0 + i * 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		go.chain().tween_callback(p.hide)
	_water[Rules.SHUT].set_instance_shader_parameter("stir", 0.8)
	var w: MeshInstance3D = _water[Rules.SHUT]
	w.create_tween().tween_method(func(v: float) -> void: w.set_instance_shader_parameter("stir", v), 0.8, 0.0, 2.0)


func _lower(h: int) -> void:
	if _hole >= 0:
		_still(_hole)
	_hole = h
	_thing = Rules.felt(h, _lies, Rules.waiting(_found()))
	_phase = SINK
	_since = 0.0
	_pulls = 0
	_lean = Vector2.ZERO
	sound("ri_fishing_lower", "servo", 0.8, -2.0)


func _still(h: int) -> void:
	_water[h].set_instance_shader_parameter("stir", 0.0)


func _wind_in() -> void:
	if _hole < 0:
		return
	_still(_hole)
	_hole = -1
	_phase = IDLE
	_bot = false
	_shade.visible = false
	sound("ri_fishing_wind", "servo", 1.2, -4.0)


## The magnet is down: it holds the thing, or the float tells how near and which way.
func _settled() -> void:
	if Rules.holds(_hole, _lies[_thing]):
		_phase = TAUT
		_slide = 1.0 if _thing == Rules.BETWEEN else 0.0
		_shade.visible = _slide > 0.0
		sound("ri_fishing_catch", "clunk", 0.75, -4.0)
		_say_once("taut")
	else:
		_phase = READ
	_since = 0.0


## Once the float has shown it: the ribbon, and a word of help after some misses.
func _note() -> void:
	var tried: Array = state().get("tried", [])
	for t: Array in tried:
		if int(t[0]) == _hole and int(t[1]) == _thing:
			return
	tried.append([_hole, _thing])
	state()["tried"] = tried
	state()["wrong"] = int(state().get("wrong", 0)) + 1
	_lay_ribbon(_hole, _thing, true)
	_say_once("lean" if Rules.tug(_hole, _lies[_thing]) > 0.0 else "still")
	var wrong: int = int(state()["wrong"])
	if _thing == Rules.LAST and wrong >= 2 and _shut(Rules.SHUT):
		_say_once("shut")
	elif wrong >= int(step.get("help_after", 3)):
		_say_once("cross")


func _pulls_for(k: int) -> int:
	return 5 if k == Rules.BETWEEN else 3


func _pull() -> void:
	_pulls += 1
	_phase = BUSY
	var last: bool = _pulls >= _pulls_for(_thing)
	sound("ri_fishing_pull", "groan" if _slide > 0.0 else "servo", 1.1 + 0.08 * _pulls, -6.0)
	var go: Tween = create_tween()
	if _slide > 0.0:
		go.tween_property(self, "_slide", maxf(0.0, 1.0 - _pulls / 2.0), 0.8).set_trans(Tween.TRANS_SINE)
	else:
		var left: int = _pulls_for(_thing) - _pulls
		go.tween_property(self, "_drop", TIP_Y + 0.3 + left * 0.35, 0.6).set_trans(Tween.TRANS_SINE)
	if not last:
		go.tween_callback(func() -> void:
			_phase = TAUT
			_shade.visible = _slide > 0.0)
		return
	go.tween_callback(func() -> void:
		_hold(_thing)
		_splash())
	go.tween_property(self, "_drop", HANG_M, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	go.tween_interval(0.35)
	go.tween_callback(_landed)


func _splash() -> void:
	var at: Vector3 = _spots[_hole].global_position
	Vfx.burst("puff", at + _lake.global_basis.y * 0.15, Color(0.75, 0.88, 0.95, 0.6), 0.7)
	sound("ri_fishing_up", "pop", 0.6, -3.0)


## Out of the water and on the magnet. From here on it is kept: a save, a walk away, nothing takes it.
func _landed() -> void:
	var s: Dictionary = state()
	s["hand"] = _thing
	var at: Array = s.get("at", [])
	at.append(_hole)
	s["at"] = at
	s["wrong"] = 0
	# Ribbons that pointed at it have done their work; those for the other thing stay.
	s["tried"] = (s.get("tried", []) as Array).filter(func(t: Array) -> bool: return int(t[1]) != _thing)
	for r: MeshInstance3D in _ribbons:
		r.queue_free()
	_ribbons.clear()
	for t: Array in s["tried"]:
		_lay_ribbon(int(t[0]), int(t[1]), false)
	if not _lanterns[_hole].visible:
		_light(_hole)
	_wren(str(step["things"][_thing]["line"]))
	_still(_hole)
	_hole = -1
	_phase = IDLE
	_bot = false


# --- Every frame ------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _bob == null:
		return
	_t += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		var was: bool = _awake
		_awake = is_instance_valid(lumi()) and lumi().is_visible_in_tree() and world.get("launching") != true \
				and lumi().global_position.distance_to(_shelf.global_position) < SEE_M
		if was and not _awake:  # flown or gone: the rod waits at the shelf
			if _hole >= 0 and _phase != BUSY:
				_wind_in()
			_give_view_back()
			_rack_rod()
	if _tune >= 0:
		_tick_tune(delta)
	if not _awake or not is_instance_valid(lumi()):
		return
	if not _has_rod():
		return
	_since += delta
	if _hole >= 0:
		_fish(delta)
	else:
		_out = move_toward(_out, 0.0, delta * 2.2)
		_drop = move_toward(_drop, HANG_M, delta * 3.0)
		_lean = _lean.move_toward(Vector2.ZERO, delta)
	_place_rod(delta)
	_look_down(delta)


## The follow view comes a little closer and higher at a hole, or Lumi would stand before his own float, and
## goes back after. It is moved by steps, so what the player turns or zooms meanwhile is kept.
func _look_down(delta: float) -> void:
	var want: float = 1.0 if _hole >= 0 else 0.0
	if on_stage() or is_equal_approx(_view, want):
		return
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam
	if not is_instance_valid(cam):
		return
	if _view == 0.0:
		_view_by = Vector2(minf(0.0, VIEW.x - cam.pitch), minf(0.0, VIEW.y - cam.distance))
	var was: float = smoothstep(0.0, 1.0, _view)
	_view = move_toward(_view, want, delta * 1.3)
	var by: Vector2 = _view_by * (smoothstep(0.0, 1.0, _view) - was)
	cam.pitch += by.x
	cam.distance += by.y


func _exit_tree() -> void:
	_give_view_back()


func _give_view_back() -> void:
	if _view > 0.0 and is_instance_valid(world):
		_hole = -1
		_look_down(10.0)


func _fish(delta: float) -> void:
	var here: Vector3 = _lake.to_local(lumi().global_position)
	var off: Vector2 = Vector2(here.x, here.z) - Rules.HOLES[_hole]
	if _phase != BUSY and not _bot and off.length() > LEAVE_M:
		_wind_in()
		return
	_out = move_toward(_out, 1.0, delta * 2.2)
	_face(delta, off)
	var way: Vector2 = _lies[_thing] - Rules.HOLES[_hole]
	match _phase:
		SINK:
			if _out > 0.6:
				_drop = move_toward(_drop, DEEP_M, delta * (DEEP_M - HANG_M) / SINK_S)
			if _drop >= DEEP_M:
				_settled()
		READ:
			var s: float = Rules.tug(_hole, _lies[_thing])
			_lean = _lean.lerp(way.normalized() * (lerpf(0.4, 1.0, s) if s > 0.0 else 0.0), 1.0 - exp(-4.0 * delta))
			_water[_hole].set_instance_shader_parameter("stir", smoothstep(0.0, 0.8, s) * minf(_since * 1.4, 1.0) * 0.8)
			if _since > READ_S and _since - delta <= READ_S:
				_note()
		TAUT, BUSY:
			_lean = _lean.lerp(way.normalized() * _slide, 1.0 - exp(-5.0 * delta))
			_water[_hole].set_instance_shader_parameter("stir", 0.75 if _phase == BUSY else 0.3)
			if _shade.visible:
				var p: Vector2 = Rules.HOLES[_hole] + way * _slide
				_shade.position = Vector3(p.x, ICE_Y + 0.012, p.y)
				_shade.rotation.y = atan2(way.x, way.y) + PI * 0.5


## Lumi turns to the hole as he lowers the magnet; after that the player may do as he likes.
func _face(delta: float, off: Vector2) -> void:
	if _phase != SINK and _phase != BUSY:
		return
	var motor: SphereMotor = lumi().get("sphere_motor") as SphereMotor
	if motor == null or motor.hv.length() > 0.3 or off.length() < 0.2:
		return
	var up: Vector3 = lumi().global_position.normalized()
	var to: Vector3 = (_lake.global_basis * Vector3(-off.x, 0, -off.y)).slide(up).normalized()
	var angle: float = motor.fwd.signed_angle_to(to, up)
	motor.fwd = motor.fwd.rotated(up, clampf(angle, -delta * 6.0, delta * 6.0)).normalized()


## The float's height over its waterline: still, a tremble, or hard dips.
func _duck() -> float:
	if _phase != READ:
		return -0.34 if _phase == TAUT or _phase == BUSY else 0.0
	var s: float = Rules.tug(_hole, _lies[_thing])
	var beat: float = maxf(0.0, sin(_since * (2.2 + 4.0 * s)))
	var dip: float = pow(beat, 3.0) * smoothstep(0.3, 0.75, s) * 0.2
	if dip > 0.06 and _duck_was <= 0.06:
		sound("ri_fishing_tug", "tick", 0.8 + 0.4 * s, -6.0)
	_duck_was = dip
	return -dip + sin(_t * 27.0) * 0.016 * smoothstep(0.0, 0.2, s) + sin(_t * 1.3) * 0.006


func _hand_at() -> Vector3:
	var me: Node3D = lumi()
	var model: PatchModel = me as PatchModel if me is PatchModel else me.get("model") as PatchModel
	if model != null and model.is_inside_tree():
		return _lake.to_local(model.claw_point())
	return _lake.to_local(me.to_global(HANDS))


## Rod, line, float and magnet, from Lumi's claw to the hole or carried before him.
func _place_rod(delta: float = 0.0) -> void:
	var there: bool = _has_rod()
	for n: Node3D in [_line, _low, _bob, _magnet]:
		n.visible = true
	if not there:
		_rack_rod()
		return
	var hand: Vector3 = _hand_at()
	var ahead: Vector3 = (_lake.global_basis.inverse() * -lumi().global_basis.z) * Vector3(1, 0, 1)
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	var right: Vector3 = ahead.cross(Vector3.UP)
	var out_way: Vector3 = (ahead * 0.75 + right * 0.66).normalized()  # beside him, where the view from behind sees it
	var tip: Vector3 = hand + (out_way * 0.72 + Vector3.UP * 0.7).normalized() * Props.ROD_M
	var bend: float = 0.0
	if _hole >= 0 or _out > 0.0:
		var hole: Vector2 = Rules.HOLES[_hole] if _hole >= 0 else Vector2(_was_at.x, _was_at.z)
		_was_at = Vector3(hole.x, 0, hole.y)
		if _phase == TAUT or _phase == BUSY:
			bend = 0.22 + (0.1 if _phase == BUSY else 0.02 * sin(_t * 2.0))
		elif _phase == READ:
			bend = -_duck() * 0.5
		tip = tip.lerp(Vector3(hole.x, TIP_Y - bend, hole.y), smoothstep(0.0, 1.0, _out))
	var along: Vector3 = tip - hand
	_rod.transform = Transform3D(Basis.looking_at(-along.normalized(), Vector3.UP).scaled_local(Vector3(1, 1, along.length() / Props.ROD_M)), hand)
	# What hangs on the line swings a little behind a walk.
	if delta > 0.0:
		_sway = _sway.lerp((_tip_was - tip).limit_length(0.12) * 2.5, 1.0 - exp(-5.0 * delta))
	_tip_was = tip
	var over: float = _out if _hole >= 0 else 0.0
	var lean := Vector3(_lean.x, 0, _lean.y)
	var foot: Vector3 = tip - Vector3(0, _drop, 0) + _sway * (1.0 - over)
	var water: float = WATER_Y if over > 0.5 else -INF
	var down: bool = foot.y < WATER_Y - 0.2 and over > 0.5
	var bob: Vector3 = Vector3(foot.x, clampf(foot.y + FLOAT_M, water, tip.y - 0.42), foot.z)
	bob = tip.lerp(bob, 1.0) + lean * 0.3 * over
	if down:
		bob.y += _duck()
	var tilt: float = 0.75 * over
	_bob.transform = Transform3D(_tilted(lean * tilt).scaled_local(Vector3.ONE * lerpf(1.0, BIG, over)), bob)
	_bob.visible = not down or _phase == SINK or _phase == READ
	_magnet.visible = not down or _load != null
	_low.visible = not down
	_magnet.transform = Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z) + 0.9), foot)
	_string(_line, _bob.transform * Vector3(0, 0.42, 0) if _bob.visible else Vector3(tip.x, WATER_Y, tip.z) + lean * 0.4, tip)
	if _low.visible:
		_string(_low, foot, bob if _bob.visible else tip)


var _tip_was := Vector3.ZERO


static func _tilted(by: Vector3) -> Basis:
	var a: float = by.length()
	return Basis(Vector3.UP.cross(by / a), a) if a > 0.001 else Basis()


static func _string(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d: Vector3 = b - a
	var ln: float = maxf(d.length(), 0.01)
	n.transform = Transform3D(_tilted_to(d / ln).scaled_local(Vector3(1, ln, 1)), a)


static func _tilted_to(y: Vector3) -> Basis:
	var x: Vector3 = Vector3.FORWARD.cross(y)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	return Basis(x, y, x.cross(y).normalized())


## The rod stands in its clips on the shelf, tip up, the magnet at its foot.
func _rack_rod() -> void:
	var on: Transform3D = _shelf.transform
	_rod.transform = on * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.03), Vector3(-1.32, 0.36, 0.27))
	var tip: Vector3 = _rod.transform * Vector3(0, 0, Props.ROD_M)
	var side: Vector3 = on.basis * Vector3(-0.1, 0, 0.05)
	_magnet.transform = Transform3D(on.basis * Basis(Vector3.UP, 0.5), tip + side - Vector3(0, 1.15, 0))
	_bob.transform = Transform3D(Basis(), tip + side - Vector3(0, 0.55, 0))
	_string(_line, _bob.position + Vector3(0, 0.42, 0), tip)
	_string(_low, _magnet.position, _bob.position)
	_magnet.visible = true
	_bob.visible = true
	_low.visible = true


# --- The card ----------------------------------------------------------------------------------------------

func _line_text(id: String) -> String:
	return tr(str((step["texts"] as Dictionary)[id]["text"]))


## The hole where the thing asked for lies (for the last hint and the test player).
func _right_hole() -> int:
	var left: Array[int] = Rules.waiting(_found())
	var best: int = 0
	for h: int in Rules.HOLES.size():
		if Rules.HOLES[h].distance_to(_lies[left[0]]) < Rules.HOLES[best].distance_to(_lies[left[0]]):
			best = h
	return best


func focus() -> Dictionary:
	if _bob == null or all_done():
		return {}
	if not _has_rod():
		return {"pos": _shelf.global_position, "text": _line_text("rod")}
	if _in_hand() >= 0:
		return {"pos": _shelf.global_position, "text": _line_text("shelf")}
	if _hole >= 0:
		return {"pos": _spots[_hole].global_position, "text": _line_text("pull" if _phase == TAUT or _phase == BUSY else "read")}
	if int(state().get("wrong", 0)) >= int(step.get("show_after", 6)):
		return {"pos": _spots[_right_hole()].global_position, "text": says(str(step["text"]))}
	var tried: Array = state().get("tried", [])
	if not tried.is_empty():
		return {"pos": _spots[int(tried[-1][0])].global_position, "text": _line_text("next" if Rules.tug(int(tried[-1][0]), _lies[int(tried[-1][1])]) > 0.0 else "far")}
	return {"pos": _spots[Rules.START].global_position, "text": says(str(step["text"]))}


## The test player misses once, at the first hole, then he knows.
func use_focus() -> void:
	if is_instance_valid(_check) and _has_rod() and not _check.get("over"):
		return  # the real keys are at work
	if _can_shelf():
		_use_shelf()
	elif _phase == READ and _since > READ_S:
		_wind_in()
	elif _hole >= 0:
		if _phase == TAUT:
			_pull()
	elif _has_rod() and _in_hand() < 0 and _phase == IDLE:
		var h: int = _right_hole() if not (state().get("tried", []) as Array).is_empty() or done_count() > 0 else Rules.START
		if _shut(h):
			_knock()
		else:
			_lower(h)
			_bot = true


# --- Pictures -----------------------------------------------------------------------------------------------

## The stage draws slowly: its pictures are set by running the job's own clock, not by waiting.
func stage_shots() -> Array:
	var b: Node3D = base()
	var at := func(x: float, y: float, z: float) -> Vector3: return b.to_global(Vector3(x, y, z))
	return [
		{"name": "shelf", "eye": at.call(14.0, 2.3, 3.7), "look": at.call(11.8, 1.05, -1.1), "wait": 0.1},
		{"name": "read", "set": _shot_at.bind(4), "eye": at.call(8.2, 4.4, 7.4), "look": at.call(15.0, 0.6, 3.0), "wait": 0.1},
		{"name": "play_view", "set": _shot_at.bind(4), "eye": at.call(10.6, 6.3, 7.16), "look": at.call(13.05, 1.0, 4.6), "wait": 0.1},
		{"name": "lift", "set": _shot_lift, "eye": at.call(11.0, 4.2, 10.2), "look": at.call(15.6, 0.9, 8.3), "wait": 0.1},
		{"name": "wide", "set": _shot_ribbons, "eye": at.call(9.0, 12.0, 17.0), "look": at.call(22.0, 0.0, 3.0), "wait": 0.1},
		{"name": "slide", "set": _shot_slide, "eye": at.call(21.0, 4.6, 2.6), "look": at.call(25.2, 0.3, -1.4), "wait": 0.1},
		{"name": "end", "set": _shot_end, "eye": at.call(7.5, 5.0, 9.0), "look": at.call(20.0, 0.8, 1.5), "wait": 0.1},
		{"name": "finds", "eye": at.call(13.1, 1.7, 1.6), "look": at.call(11.75, 1.0, -1.1), "wait": 0.1},
		{"name": "night", "eye": at.call(7.5, 5.0, 9.0), "look": at.call(20.0, 0.8, 1.5), "night": true, "wait": 0.1},
	]


func _run(seconds: float) -> void:
	_look = 0.0
	for i: int in int(seconds / 0.04):
		_process(0.04)


func _shot_stand(h: int, away: Vector2) -> void:
	state()["rod"] = true
	var p: Vector2 = Rules.HOLES[h] + away
	var here: Vector3 = _lake.to_global(Vector3(p.x, 0.05, p.y))
	var to: Vector3 = _lake.global_basis * Vector3(-away.x, 0, -away.y)
	lumi().global_transform = Transform3D(Basis.looking_at(to.normalized(), here.normalized()), here)


func _shot_at(h: int) -> void:
	_wind_in()
	_shot_stand(h, Vector2(-1.15, 1.2))
	_lower(h)
	_run(4.3)


func _shot_lift() -> void:
	_wind_in()
	_out = 0.0
	var h: int = _right_hole()
	_shot_stand(h, Vector2(-1.15, 1.2))
	_lower(h)
	_run(3.0)
	_phase = BUSY
	_hold(_thing)
	_drop = HANG_M + 0.1
	_landed()
	_run(1.5)


func _shot_ribbons() -> void:
	_put_down(0)
	_dress()
	_tune = -1
	state()["tried"] = [[4, 1], [1, 1], [3, 1]]
	_dress()
	_run(1.0)


func _shot_slide() -> void:
	_wind_in()
	state()["hand"] = -1
	state()["done"] = [0, 1, 3]
	state()["tried"] = []
	_dress()
	_shot_stand(1, Vector2(-1.2, 1.1))
	_lower(1)
	_run(3.5)


func _shot_end() -> void:
	_wind_in()
	state()["hand"] = -1
	state()["done"] = range(Rules.THINGS)
	_dress()
	_shot_stand(4, Vector2(-2.6, 1.4))
	_rack_rod()
