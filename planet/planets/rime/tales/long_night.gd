extends "res://planet/planets/rime/tales/tale.gd"
## The long night. Someone left seedlings in a coat at Glasshouse Ridge, and no sun comes up there until
## spring. Tomas, who kept the instruments, led one lantern's light over the lake ice with lenses cut from
## that ice, to every glass bed. Lumi does it again: seven boards on three sheets of ice.
##
## Lit beds let the light through, a block of ice melts for good, a prism takes the light apart into green
## and violet, and one lens on some boards is lifted from stand to stand. The rules: night_board.gd, the
## picture of a board: night_view.gd, what stands there: night_props.gd, the boards: long_night.json.
##
## The card's steps: rime_light_lamp, rime_light_1 .. _7 (one a board, they count the beds lit at the same
## time) and rime_light_dawn. While Lumi is on the ice for them it stays night.
## Saved: state = {"lamp": 0/1, "boards": {"0": s of night_board.gd..}, "done": [boards], "read": [boards
## whose page was read], "dawn": 0/1 (the last lamp burns), "ice": tale.gd's}.

const Rules := preload("res://planet/planets/rime/tales/night_board.gd")
const View := preload("res://planet/planets/rime/tales/night_view.gd")
const Props := preload("res://planet/planets/rime/tales/night_props.gd")
const PATH: String = "res://planet/planets/rime/tales/long_night.json"
const LAMP: String = "rime_light_lamp"
const DAWN: String = "rime_light_dawn"
const REACH_M: float = 2.5
const SET_FROM_M: float = 1.7     # the test player stands so far from a stand
const HINT_S: float = 75.0
const LOST_M: float = 140.0       # so far from its ice, a lens in the hand goes back to its stand
const CARRY_Y: float = 2.1
const LATE: float = 0.94          # the hours between which it is dark enough (SkyDirector.time_of_day)
const EARLY: float = 0.1
const FILM_HOUR: float = 0.9
const HOUSE := Vector2(0.0, -14.4)  # the glasshouse on the last ice, its door towards the board
const DOOR := Vector2(-3.3, -10.8)   # the lamp beside it

var boards: Array = []
var sheets: Dictionary = {}        # name of an ice -> {"radius", "stops", "seed"}

var _views: Dictionary = {}        # board -> View, standing now
var _house: Node3D
var _house_k: float = 0.0
var _door: Node3D
var _idle: float = 0.0             # seconds on a board without a lens coming right
var _best: int = -1
var _hint: bool = false
var _wisp_to: int = -1             # the lantern a light is on its way to
var _night: bool = false           # the sky is held at night by this chapter
var _dark: float = -1.0            # how dark this planet's nights are otherwise; -1: not changed
var _busy: bool = false            # the last scene
var _was_near: bool = false        # Lumi was on the ice with the lens in his hand
var _posing: bool = false          # on the picture stage all three stand
var _paths: Dictionary = {}        # ice -> AStarGrid2D for the test player


static func key_of(k: int) -> String:
	return "rime_light_%d" % (k + 1)


func _wake() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	boards = data["boards"]
	sheets = data["sheets"]
	for k: String in ["lamp", "dawn"]:
		state[k] = int(state.get(k, 0))
	for k: String in ["done", "read"]:
		state[k] = (state.get(k, []) as Array).map(func(v: Variant) -> int: return int(v))
	for s: Dictionary in (state.get_or_add("boards", {}) as Dictionary).values():
		Rules.whole(s)
	if counted(LAMP) > 0:
		state["lamp"] = 1
	for k: int in boards.size():  # counted without being played: by the dev walk's --rime-tale-from
		if counted(key_of(k)) >= (boards[k]["beds"] as Array).size() and not _done(k):
			finish_board(k)
	keep()


## The board as it stands, saved.
func board_state(k: int) -> Dictionary:
	var all: Dictionary = state["boards"]
	if not all.has(str(k)):
		all[str(k)] = Rules.fresh(boards[k])
	return all[str(k)]


## Puts board k as its stored way leaves it.
func finish_board(k: int) -> void:
	var s: Dictionary = board_state(k)
	for part: Dictionary in boards[k]["way"]:
		for q: Array in part["set"]:
			s["dirs"][int(q[0])] = int(q[-1])
			if q.size() == 3:
				s["at"][int(q[0])] = int(q[1])
		Rules.melt(boards[k], s)
	if not _done(k):
		(state["done"] as Array).append(k)


func _done(k: int) -> bool:
	return (state["done"] as Array).has(k)


## The board the card is at: 0 also for the first lantern, boards.size() from the last lamp on.
func now() -> int:
	for k: int in boards.size():
		if not _done(k):
			return k
	return boards.size()


func playing(k: int) -> bool:
	return str(step().get("id")) == key_of(k) and not _done(k) and burns(k)


## Whether the lantern of board k burns: the first is lit by hand, each other by the board before it.
func burns(k: int) -> bool:
	return _wisp_to != k and (int(state["lamp"]) > 0 if k == 0 else _done(k - 1))


# --- The ice and what stands on it ------------------------------------------------------------------

func _tend() -> void:
	var k: int = now()
	for id: String in sheets:
		if first_board(id) <= k + 1 or _posing:  # the next ice is there before it is needed
			ice(id, 6, float(sheets[id]["radius"]))
	for i: int in _views:
		var view: View = _views[i]
		if view.on != burns(i):
			view.light(burns(i))
			if view.on:
				_sound("lamp_on", "chime", 1.0, -6.0)
	var view_now: View = _views.get(k)
	if view_now != null and playing(k):
		GameState.stats[key_of(k)] = mini(view_now.lit.size(), (boards[k]["beds"] as Array).size() - 1)
		if view_now.still() and Rules.solved(boards[k], board_state(k)):
			_win(k)
	if str(step().get("id")) == DAWN and int(state["dawn"]) > 0 and not _busy and _by_the_house():
		_farewell()  # the game was closed during the last scene, or he flew off before it
	var held: int = _held()
	if held >= 0 and _was_near:
		var home: Variant = _spot(boards[k]["ice"], Vector2.ZERO)
		if home is Vector3 and lumi().global_position.distance_to(home) > LOST_M:
			_go_back(k, held)


func first_board(id: String) -> int:
	for k: int in boards.size():
		if boards[k]["ice"] == id:
			return k
	return boards.size()


## A place on an ice in the world, also while it does not stand (then only its middle); null: not laid yet.
func _spot(id: String, q: Vector2) -> Variant:
	var it: Ice = standing(id)
	return it.at(q) if it != null else place_of(id)


static func flat(c: Variant) -> Vector2:
	return Vector2(float(c[0]), float(c[1])) * View.CELL


func _dress(it: Ice, id: String) -> void:
	var sheet: Dictionary = sheets[id]
	var mat: ShaderMaterial = it.sheet.material_override  # deep, dull ice: light shows on it, and the moon does not
	mat.set_shader_parameter("ice", Color(0.46, 0.62, 0.78))
	mat.set_shader_parameter("frozen_rough", 0.38)
	mat.set_shader_parameter("frozen_spec", 0.22)
	it.add_child(Props.dress(it.radius, int(sheet["seed"])))
	View.solid(it.get_child(-1))
	for wall: Array in sheet["stops"]:
		if wall.size() == 4:
			it.add_child(_snow_wall(flat([wall[0], wall[1]]), flat([wall[2], wall[3]])))
	for k: int in boards.size():
		if boards[k]["ice"] == id:
			_lay_board(it, k)
	if id == boards[-1]["ice"]:
		_lay_house(it)
	_paths.erase(id)


func _lay_board(it: Ice, k: int) -> void:
	var b: Dictionary = boards[k]
	var view: View = View.new()
	view.name = "Board%d" % (k + 1)
	it.add_child(view)
	view.setup(b, board_state(k), sheets[b["ice"]]["stops"], it.radius)
	view.on = burns(k)
	view.settle()
	view.bed_changed.connect(_bed_changed.bind(k))
	view.went.connect(func(_wall: int) -> void: _paths.erase(b["ice"]))
	_views[k] = view
	if _done(k):
		return
	usable(view.lamp, REACH_M, _lamp_words.bind(k), _use_lamp.bind(k), func() -> bool: return _lamp_wants(k) != "")
	for i: int in (b["lenses"] as Array).size():
		if Rules.loose(b, i):
			usable(view.lenses[i], REACH_M, tr("lift the lens"), _lift.bind(k, i), func() -> bool:
				return playing(k) and _held() < 0 and not Rules.frozen(b, board_state(k), board_state(k)["at"][i]))
		else:
			usable(view.lenses[i], REACH_M, tr("turn the prism") if b["lenses"][i].get("prism", false) else tr("turn the lens"), _turn.bind(k, i), playing.bind(k))
	for i: int in (b["stands"] as Array).size():
		usable(view.stands[i], REACH_M, tr("set the lens down"), _set_down.bind(k, i), func() -> bool: return playing(k) and _takes(k, i))


func _takes(k: int, stand: int) -> bool:
	var s: Dictionary = board_state(k)
	return _held() >= 0 and Rules.lens_on(boards[k], s, stand) < 0 and not Rules.frozen(boards[k], s, stand)


func _lay_house(it: Ice) -> void:
	_house = Props.glasshouse(0.0)
	it.add_child(_house)
	_house.position = Vector3(HOUSE.x, 0, HOUSE.y)
	View.solid(_house)
	_house_k = _house_wants()
	Props.set_glasshouse(_house, _house_k)
	_door = Props.lantern(int(state["dawn"]) > 0)
	it.add_child(_door)
	_door.position = Vector3(DOOR.x, 0, DOOR.y)
	View.solid(_door)
	usable(_door, REACH_M, tr("light the last lamp"), _last_lamp, func() -> bool: return str(step().get("id")) == DAWN and int(state["dawn"]) == 0)


func _house_wants() -> float:
	if int(state["dawn"]) > 0:
		return 1.0
	var view: View = _views.get(boards.size() - 1)
	return 0.75 * view.lit.size() / view.beds.size() if view != null else 0.0


func _undress(id: String) -> void:
	for k: int in _views.keys():
		if boards[k]["ice"] == id:
			_views.erase(k)
	if id == boards[-1]["ice"]:
		_house = null
		_door = null
	_paths.erase(id)


## A bank of packed snow across the ice, as high as the light: it keeps the boards apart.
func _snow_wall(a: Vector2, z: Vector2) -> Node3D:
	var n := Node3D.new()
	n.name = "SnowWall"
	n.transform = Transform3D(Basis(Vector3.UP, atan2(z.x - a.x, z.y - a.y)), Vector3(a.x, 0, a.y))
	var len_m: float = a.distance_to(z)
	var noise := FastNoiseLite.new()
	noise.seed = int(a.x * 3.0 + z.y * 7.0)
	noise.frequency = 0.23
	const AROUND: int = 10
	const EVERY_M: float = 0.45
	var rows: int = int(len_m / EVERY_M) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for r: int in rows + 1:
		var m: float = len_m * r / rows
		var end: float = sqrt(clampf(minf(m, len_m - m) / 0.9, 0.0, 1.0))  # rounded at both ends
		var bump: float = noise.get_noise_1d(m * 2.0)
		for j: int in AROUND + 1:
			var t: float = PI * j / AROUND
			var w: float = 0.72 * (1.0 + 0.22 * noise.get_noise_2d(m * 3.0, j * 2.3)) * lerpf(0.35, 1.0, end)
			var p := Vector3(cos(t) * w + 0.16 * bump, sin(t) * 1.45 * (1.0 + 0.16 * bump) * end - 0.02, m)
			st.set_uv(Vector2(t * 0.9, m) * 0.3)
			st.add_vertex(p)
	for r: int in rows:
		for j: int in AROUND:
			var q: int = r * (AROUND + 1) + j
			for v: int in [q, q + AROUND + 1, q + 1, q + 1, q + AROUND + 1, q + AROUND + 2]:
				st.add_index(v)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Ice.snow()
	n.add_child(mi)
	n.set_meta("solid", [[Transform3D(Basis(), Vector3(0, 0.7, len_m * 0.5)), Vector3(1.2, 1.4, len_m - 0.4)]])
	View.solid(n)
	return n


# --- The play ----------------------------------------------------------------------------------------

## The lens in the hand, or -1.
func _held() -> int:
	var k: int = now()
	return Rules.carried(boards[k], board_state(k)) if k < boards.size() else -1


func _turn(k: int, i: int) -> void:
	var s: Dictionary = board_state(k)
	s["dirs"][i] = (s["dirs"][i] + 1) % 8
	_sound("ice_turn", "clank", 1.0 + 0.03 * s["dirs"][i], -9.0)
	_changed(k)


func _lift(k: int, i: int) -> void:
	board_state(k)["at"][i] = Rules.CARRIED
	_was_near = true
	_sound("ice_turn", "pop", 0.8, -8.0)
	_changed(k)


## The light leaves the way he pushes: from Lumi over the stand.
func _set_down(k: int, stand: int) -> void:
	var s: Dictionary = board_state(k)
	var i: int = _held()
	s["dirs"][i] = _pushed(k, stand)
	s["at"][i] = stand
	_sound("ice_turn", "thud", 1.1, -7.0)
	_changed(k)


## The way a lens set on that stand now would send the light.
func _pushed(k: int, stand: int) -> int:
	return Rules.dir_of(flat(boards[k]["stands"][stand]) - standing(boards[k]["ice"]).on(lumi().global_position))


func _go_back(k: int, i: int) -> void:
	board_state(k)["at"][i] = int(boards[k]["lenses"][i]["stand"])
	board_state(k)["dirs"][i] = int(boards[k]["lenses"][i]["dir"])
	_changed(k)


## A lens stands otherwise: what the light melts now is melted in the save, the picture follows.
func _changed(k: int) -> void:
	var gone: Array = Rules.melt(boards[k], board_state(k))
	if not gone.is_empty():
		_sound("ice_thaw", "sweep", 1.0, -7.0)
	keep()
	var view: View = _views.get(k)
	if view != null:
		for i: int in view.lenses.size():
			view.seat(i)
		view.refresh()
	var n: int = Rules.right_things(boards[k], board_state(k))
	if n > _best:
		_best = n
		_no_hint()


func _no_hint() -> void:
	_idle = 0.0
	_hint = false
	for view: View in _views.values():
		view.glow(null)


func _bed_changed(_bed: int, is_lit: bool, k: int) -> void:
	if is_lit and not _done(k):
		_sound("ice_ring", "chime", 0.9 + 0.12 * (_views[k] as View).lit.size(), -8.0)


## What E does at a lantern: "" nothing, "light", "page" or "back".
func _lamp_wants(k: int) -> String:
	if k == 0 and int(state["lamp"]) == 0:
		return "light" if str(step().get("id")) == LAMP else ""
	if not playing(k):
		return ""
	if boards[k].has("page") and not (state["read"] as Array).has(k):
		return "page"
	return "back" if Rules.moved(boards[k], board_state(k)) else ""


func _lamp_words(k: int) -> String:
	match _lamp_wants(k):
		"light": return tr("light the lantern")
		"page": return tr("read the page on the lantern")
	return tr("put the lenses back")


func _use_lamp(k: int) -> void:
	match _lamp_wants(k):
		"light":
			state["lamp"] = 1
			count(LAMP, 1)
			_tend()
		"page":
			(state["read"] as Array).append(k)
			keep()
			var page: Array = pages()[int(boards[k]["page"])]
			read(tr("T O M A S ' S   N O T E B O O K"), page[0], page[1])
		"back":
			Rules.put_back(boards[k], board_state(k))
			_sound("ice_turn", "clank", 0.8, -7.0)
			_changed(k)


## All beds of a board are lit: it stays so, and its light goes on to the next lantern.
func _win(k: int) -> void:
	_no_hint()
	_best = -1
	(state["done"] as Array).append(k)
	_wisp_to = k + 1
	count(key_of(k), (boards[k]["beds"] as Array).size())
	for n: int in 3:
		get_tree().create_timer(0.35 * n).timeout.connect(_sound.bind("ice_ring", "chime", [1.0, 1.25, 1.5][n], -6.0))
	var view: View = _views[k]
	var from: Vector3 = view.beds[view.lit[-1]].global_position
	var to: Variant = _door.global_position if k == boards.size() - 1 else null
	if to == null:
		var next: Dictionary = boards[k + 1]
		to = _spot(next["ice"], flat(next["lamp"]))
	if to is Vector3:
		_wisp(from, to)
	else:
		_wisp_to = -1


## A small light goes up from the last bed and over to the next lantern; far off it is seen to go that way.
func _wisp(from: Vector3, to: Vector3) -> void:
	var up: Vector3 = from.normalized()
	var way: Vector3 = to - from
	var w := Node3D.new()
	add_child(w)
	w.global_transform = Transform3D(_views.values()[0].global_basis, from + up)
	Props._light_quad(w, "Bloom", "bloom", Vector2(1.6, 1.6), Vector3.ZERO)
	Props._omni(w, Vector3.ZERO, 7.0, 1.6)
	var tw: Tween = w.create_tween()
	tw.tween_method(func(t: float) -> void:
		w.global_position = from + way * t + up * (1.0 + sin(t * PI) * minf(3.0 + way.length() * 0.09, 14.0)), 0.0, 1.0, clampf(way.length() / 14.0, 2.2, 7.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_wisp_to = -1
		w.queue_free())


## The recorded sound, or one the game has always had.
func _sound(name_: String, else_: String, pitch: float, db: float) -> void:
	Audio.play(name_ if Audio.has_sound(name_) else else_, pitch, db)


# --- Every frame -------------------------------------------------------------------------------------

func _live(delta: float) -> void:
	var k: int = now()
	var view: View = _views.get(k)
	if view != null and k < boards.size():
		_carry(k, view, delta)
		_think_of_hint(k, view, delta)
	if _house != null:
		var want: float = _house_wants()
		if want != _house_k:
			_house_k = move_toward(_house_k, want, delta * 0.3)
			Props.set_glasshouse(_house, _house_k)
	_keep_night(delta)


## A lens in the hand floats over Lumi. Beside a free stand it floats over that, turned the way it would
## stand there: what E will do is seen before it is done.
func _carry(k: int, view: View, delta: float) -> void:
	var i: int = _held()
	if i < 0:
		return
	var at: Vector3 = view.to_local(lumi().global_position)
	if at.length() < view.get_parent().radius:
		_was_near = true
	var dir: int = board_state(k)["dirs"][i]
	var bales: Variant = lumi().get("carried")  # he may have those over his head as well
	var goal: Vector3 = at + Vector3(0, CARRY_Y + (1.1 * bales.size() if bales is Array else 0.0), 0)
	var use: Dictionary = (world.get("interactables") as Interactables).nearest(lumi().global_position)
	for n: int in view.stands.size():
		if use.get("node") == view.stands[n]:
			dir = _pushed(k, n)
			goal = view.stands[n].position + Vector3(0, 0.3 + 0.05 * sin(Time.get_ticks_msec() * 0.003), 0)
	view.face(i, dir)
	view.lenses[i].position = view.lenses[i].position.lerp(goal, 1.0 - exp(-12.0 * delta))


func _think_of_hint(k: int, view: View, delta: float) -> void:
	if not playing(k) or not (view.get_parent() as Ice).holds(lumi().global_position, -4.0):
		return
	if _best < 0:
		_best = Rules.right_things(boards[k], board_state(k))
	_idle += delta
	if _idle < HINT_S:
		return
	if not _hint:
		_hint = true
		_sound("ice_ring", "chime", 0.7, -16.0)
	var next: Dictionary = Rules.next_move(boards[k], board_state(k))
	if not next.is_empty():
		view.glow(view.stands[next["stand"]] if next["do"] == "set" else view.lenses[next["lens"]])


## While Lumi is out on the ice for this chapter, it is night: the sky turns there in some seconds and
## waits. Afterwards time goes on from there.
func _keep_night(delta: float) -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky == null or not sky.sphere or _busy or (step().is_empty() and not _night and _dark < 0.0):
		return
	if _dark < 0.0:
		_dark = sky.night_dark
	var want: bool = false
	if not step().is_empty():
		var k: int = mini(now(), boards.size() - 1)
		var it: Ice = standing(boards[k]["ice"])
		want = it != null and it.on(lumi().global_position).length() < it.radius + (30.0 if _night else 18.0)
	if want != _night:
		_night = want
		sky.frozen = want
	sky.night_dark = move_toward(sky.night_dark, 1.0 if _night else _dark, delta * 0.4)
	if step().is_empty() and is_equal_approx(sky.night_dark, _dark):
		_dark = -1.0
	if _night:
		var hour: float = SkyDirector.local_time_at(sky.spin, sky.sky_frame.transposed() * lumi().global_position)
		if hour > EARLY and hour < LATE:  # only ever on into the evening, never through a night into the next
			sky.spin = fposmod(sky.spin + TAU * minf(LATE + 0.005 - hour, delta * 0.09), TAU)


func _exit_tree() -> void:
	if _night and world != null and is_instance_valid(world) and world.get("sky_director") != null:
		(world.get("sky_director") as SkyDirector).frozen = false
		(world.get("sky_director") as SkyDirector).night_dark = maxf(_dark, 0.0)


# --- The last lamp -------------------------------------------------------------------------------------

func _last_lamp() -> void:
	state["dawn"] = 1
	keep()
	_sound("lamp_on", "chime", 0.9, -5.0)
	Props.set_lantern(_door, 1.0)
	_farewell()


## The map, the rocket's list, a menu, a flight or the loading screen. Begun over the map, the film kept the
## map's camera as the one to give back, and Lumi's view stood still afterwards.
func _screen_taken() -> bool:
	var home: HomewardDirector = HomewardDirector.of(world)
	return home != null and not home._quiet()


func _by_the_house() -> bool:
	return _door != null and _door.global_position.distance_to(lumi().global_position) < LOST_M


## The garden under the aurora. The step is counted when it ends, so a game closed in it shows it again.
func _farewell() -> void:
	_busy = true
	var lines: Array = PlanetFiles.read("rime", "story.json").get("light", [])
	await StoryScene.wait(self, 1.8)
	while _screen_taken():
		await StoryScene.frame(self)
	if not _by_the_house():
		_busy = false  # he took the rocket meanwhile: it comes when he is back (_tend)
		return
	var it: Ice = standing(boards[-1]["ice"])
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var was: Array = []
	if sky != null:
		was = [sky._sky_turns, sky.clouds, sky.weather_frozen]
		sky.frozen = true
		sky.weather_frozen = true
		sky.clouds = 0.05
		if _dark < 0.0:
			_dark = sky.night_dark
		sky.night_dark = 0.45  # the aurora is to be seen, and the garden under it
		sky.spin = sky.phase_for(FILM_HOUR, it.global_position)
		sky._sky_turns = 0.0  # its brightest night (SkyDirector.night_activity)
	if _house != null:
		_house_k = 1.0
		Props.set_glasshouse(_house, 1.0)
	var cam: Camera3D = film.cam  # the film forgets it a frame before it is freed
	look_up(cam, it, 0.0)
	cam.create_tween().tween_method(func(t: float) -> void: look_up(cam, it, t), 0.0, 1.0, 19.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await film.hold(0.5)
	film.fade_to(0.0, 1.4)
	await film.hold(2.2)
	for line: Variant in lines:
		film.wren(tr(str(line)))
		if await film.hold(5.2):
			break
	count(DAWN, 1)
	if sky != null:
		sky._sky_turns = was[0]
		sky.clouds = was[1]
		sky.weather_frozen = was[2]
		sky.frozen = false
		_night = false
	Audio.play("fanfare", 1.0, -10.0)
	await film.end()
	await StoryScene.screen_free(self, world)  # Esc twice, and the pause menu is up by now
	_busy = false
	var page: Array = pages()[-1]
	read(tr("T O M A S ' S   N O T E B O O K"), page[0], page[1])


## The last shot: low over the beds to the glasshouse, then slowly back and up into the sky.
static func look_up(cam: Camera3D, it: Ice, t: float) -> void:
	var eye: Vector3 = Vector3(3.0, 3.4, 13.5).lerp(Vector3(1.0, 5.6, 25.0), t)
	var at: Vector3 = Vector3(-0.5, 0.4, -6.0).lerp(Vector3(0.0, 13.0, -14.0), smoothstep(0.2, 1.0, t))
	cam.fov = lerpf(50.0, 62.0, t)
	cam.look_at_from_position(it.global_transform * eye, it.global_transform * at, it.global_basis.y)


## Tomas's notebook: [title, text]. The last is read after the last scene.
func pages() -> Array:
	return [
		[tr("The first winter"), tr("The sun has gone for the year, and the heat goes down the pipe. I have forty trays of seedlings and nobody I can tell.\n\nToday I cut a lens out of the lake. It carried my lantern a hundred meters. That is further than the office ever looked.")],
		[tr("The prism"), tr("It broke my light in two and I swore at it for an hour. Then I saw that the beans lean to the green half and the moss likes the violet.\n\nGreen goes left, violet goes right. I have scratched one bar and two bars into the frames. My eyes are not what they were.")],
		[tr("The lens that walks"), tr("I have more stands than lenses now, so one of them has to walk. I lift it, I set it down, and the light goes on the way I was pushing.\n\nTonight it froze in while I drank my coffee. Four minutes.")],
		[tr("The last page"), tr("They are closing the wells. The ship takes the crew on Friday, and it has no room for trays.\n\nI have wrapped the small ones in my coat. The lenses stay out on the ice. If somebody comes: one lantern is enough. Keep turning until something answers.\n\nTomas")],
	]


# --- For the card and the test player ------------------------------------------------------------------

func _mark(_def: Dictionary) -> Variant:
	var k: int = now()
	if k >= boards.size():
		return _spot(boards[-1]["ice"], DOOR)
	return _spot(boards[k]["ice"], flat(boards[k]["lamp"]))


func trail_bot(def: Dictionary) -> Dictionary:
	if _asleep or _busy or trail_site(def) >= 0:
		return {}
	var k: int = now()
	var last: bool = k >= boards.size()
	var id: String = boards[mini(k, boards.size() - 1)]["ice"]
	if standing(id) == null:
		var there: Variant = _mark(def)
		return {"pos": there, "near": 4.0, "press": false} if there is Vector3 else {}
	if last:
		return _go_to(id, DOOR, true)
	if _lamp_wants(k) in ["light", "page"]:
		return _go_to(id, flat(boards[k]["lamp"]), true)
	if not playing(k) or not (_views[k] as View).still():
		return {}
	var next: Dictionary = Rules.next_move(boards[k], board_state(k))
	if next.is_empty():
		return {}
	if next["do"] == "set":
		var stand: Vector2 = flat(boards[k]["stands"][next["stand"]])
		return _go_to(id, stand - Vector2(Rules.DIRS[next["dir"]]).normalized() * SET_FROM_M, true, 0.35)
	return _go_to(id, (_views[k] as View).lenses[next["lens"]].position, true)


## A step on the way to a place on the ice, round everything that stands there.
func _go_to(id: String, to: Variant, press: bool, near: float = 1.9) -> Dictionary:
	var it: Ice = standing(id)
	var goal: Vector2 = Vector2(to.x, to.z) if to is Vector3 else to
	var from: Vector2 = it.on(lumi().global_position)
	if from.distance_to(goal) <= near or from.length() > it.radius + 6.0:
		return {"pos": it.at(goal), "near": near, "press": press}
	var net: AStarGrid2D = _net(it, id)
	var way: PackedVector2Array = net.get_point_path(_cell_in(net, from), _cell_in(net, goal), true)
	for i: int in range(way.size() - 1, 0, -1):
		if _clear(net, from, way[i]):
			if i == way.size() - 1:
				break
			return {"pos": it.at(way[i]), "near": 0.5, "press": false}
		if i == 1:
			return {"pos": it.at(way[1]), "near": 0.3, "press": false}
	return {"pos": it.at(goal), "near": near, "press": press}


static func _cell_in(net: AStarGrid2D, q: Vector2) -> Vector2i:
	var best := Vector2i((q / net.cell_size).round())
	if not net.is_in_boundsv(best) or net.is_point_solid(best):  # he stands close to something
		var d: float = INF
		for y: int in range(-2, 3):
			for x: int in range(-2, 3):
				var c := Vector2i((q / net.cell_size).round()) + Vector2i(x, y)
				if net.is_in_boundsv(c) and not net.is_point_solid(c) and (Vector2(c) * net.cell_size).distance_to(q) < d:
					d = (Vector2(c) * net.cell_size).distance_to(q)
					best = c
	return best


static func _clear(net: AStarGrid2D, a: Vector2, z: Vector2) -> bool:
	var n: int = int(a.distance_to(z) / 0.25)
	for i: int in range(3, n):  # the first steps may start close to something
		var c := Vector2i((a.lerp(z, float(i) / n) / net.cell_size).round())
		if net.is_in_boundsv(c) and net.is_point_solid(c):
			return false
	return true


## Where Lumi has room on an ice, a point every 60 cm: what the colliders there leave, less his own width.
func _net(it: Ice, id: String) -> AStarGrid2D:
	if _paths.has(id):
		return _paths[id]
	var net := AStarGrid2D.new()
	net.cell_size = Vector2(0.6, 0.6)
	var n: int = ceili((it.radius + 8.0) / 0.6)
	net.region = Rect2i(-n, -n, n * 2 + 1, n * 2 + 1)
	net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	net.update()
	for shape: CollisionShape3D in it.find_children("*", "CollisionShape3D", true, false):
		var body: StaticBody3D = shape.get_parent()
		if body.collision_layer != PhysLayers.PROP:
			continue
		var at: Transform3D = it.global_transform.affine_inverse() * shape.global_transform
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5 + Vector3.ONE * 0.62
		var reach: int = ceili(Vector2(half.x, half.z).length() / 0.6)
		var mid := Vector2i((Vector2(at.origin.x, at.origin.z) / 0.6).round())
		for y: int in range(-reach, reach + 1):
			for x: int in range(-reach, reach + 1):
				var c: Vector2i = mid + Vector2i(x, y)
				var l: Vector3 = at.affine_inverse() * Vector3(c.x * 0.6, at.origin.y, c.y * 0.6)
				if net.is_in_boundsv(c) and absf(l.x) < half.x and absf(l.z) < half.z:
					net.set_point_solid(c)
	_paths[id] = net
	return net


# --- Pictures (tools/rime_tale_stage.gd) -----------------------------------------------------------------

func stage_shots() -> Array:
	_posing = true
	return [
		{"name": "1_first", "ice": "a", "set": _pose.bind(0, 0), "lumi": Vector2(-6, -6), "eye": Vector3(-9, 4.6, 2.5), "look": Vector3(0, 0.6, -11), "wait": 2.5},
		{"name": "2_sheet_a", "ice": "a", "set": _pose.bind(2, 99), "lumi": Vector2(6, 8), "eye": Vector3(2, 15, 27), "look": Vector3(0, 0, 0), "wait": 4.0},
		{"name": "3_ice", "ice": "a", "set": _pose.bind(2, 3), "lumi": Vector2(14, 9.5), "eye": Vector3(17, 5.0, 19), "look": Vector3(8, 0.8, 4), "wait": 1.1},
		{"name": "4_prism", "ice": "b", "set": _pose.bind(3, 99), "lumi": Vector2(7.5, -14), "eye": Vector3(8, 5.5, 2.5), "look": Vector3(-1, 0.4, -13), "wait": 4.0},
		{"name": "5_colour", "ice": "b", "set": _pose.bind(4, 99), "lumi": Vector2(-8, 3.5), "eye": Vector3(-9, 6.5, 23), "look": Vector3(-9, 0.4, 5), "wait": 4.0},
		{"name": "6_carry", "ice": "b", "set": _pose.bind(5, 5), "lumi": Vector2(8.4, 9.0), "eye": Vector3(13, 4.6, 18), "look": Vector3(7, 0.9, 8), "wait": 3.0},
		{"name": "7_all", "ice": "c", "set": _pose.bind(6, 99), "lumi": Vector2(2, 14), "eye": Vector3(4, 9.5, 28), "look": Vector3(0, 0.6, 0), "wait": 5.0},
		{"name": "8_dawn", "ice": "c", "set": func() -> void:
			_pose(6, 99)
			state["dawn"] = 1
			_set_air(), "lumi": Vector2(4.4, -8.4), "eye": Vector3(3, 3.4, 13.5), "look": Vector3(-0.5, 0.4, -6), "wait": 5.0},
		{"name": "9_sky", "ice": "c", "lumi": Vector2(4.4, -8.4), "eye": Vector3(1, 5.6, 25), "look": Vector3(0, 13.0, -14), "wait": 1.0},
	]


## The boards before k done, k itself `moves` right moves on.
func _pose(k: int, moves: int) -> void:
	state["lamp"] = 1
	for i: int in k:
		finish_board(i)
	var b: Dictionary = boards[k]
	var s: Dictionary = board_state(k)
	for n: int in moves:
		var next: Dictionary = Rules.next_move(b, s)
		if next.is_empty():
			break
		match next["do"]:
			"turn": s["dirs"][next["lens"]] = next["dir"]
			"lift": s["at"][next["lens"]] = Rules.CARRIED
			"set":
				s["at"][next["lens"]] = next["stand"]
				s["dirs"][next["lens"]] = next["dir"]
		Rules.melt(b, s)
	for i: int in _views:
		var view: View = _views[i]
		view.on = burns(i)
		if i < k or moves > 50:
			view.settle()
		else:
			view.refresh()


func _set_air() -> void:
	Props.set_lantern(_door, 1.0)
