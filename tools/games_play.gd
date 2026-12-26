extends Node
## Dev: plays a yard game (planet/games/) with the keys a player has. Added to the world by `--game=ID`:
##   godot --headless --fixed-fps 60 --path . -- --fresh --save-dir=game_ID --planet-start=PLANET \
##       --orbit-planet=PLANET --no-intro --rocket-tier=9 --hop-skip --game=ID
## `--game-miss=M`: how badly the player aims (metres, default 0.5). `--game-runs=N`: so many games.
## `--game-free`: throws trash about with what the first game unlocks, into the bin too (its own checks).
## `--game-level=N`: the base is woken and has this level, as in a real game.
## `--game-perks`: throws a little beside a bin with and without the lucky hand, and snowballs on Rime.
## `--game-away`: leaves in the middle of a game, by foot and by rocket, and comes back.
## `--game-glide`: hops and glides (what Beetle Bop unlocks).
## `--game-save` saves at the end; a second start without --fresh, with `--game-look`, prints what is kept.
## `--game-audit` lists the shaders and vertex formats nothing makes ready before they are first drawn.
## `--game-film=DIR`: numbered pictures, every `--game-every=N` frames; `--game-shots=N`: no more than that.
## `[game] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const Thrown := preload("res://planet/games/thrown.gd")
const Arm := preload("res://planet/games/throw_arm.gd")
const Audit := preload("res://tools/scene_freezes/find_audit.gd")

var world: Node
var games: YardGames
var lumi: Patch
var so: SliceOrbit
var cam: SphereCam
var _fails: int = 0
var _film: bool = false
var _frame: int = 0
var _shot: int = 0
var _last: int = -1
var _known: Array = []
var _unready: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go.call_deferred()


func _go() -> void:
	world = get_parent()
	while Loader.busy() or OrbitSites.of(world) == null or OrbitSites.of(world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not DevHooks.has("game-film")  # drawn only when a picture is taken
	await _seconds(3.0)
	so = world.get("orbit")
	cam = so.cam as SphereCam
	games = YardGames.of(world)
	lumi = world.get("patch")
	var id: String = DevHooks.get_s("game", "")
	if DevHooks.has("game-look"):
		print("[game] SAVED %s: %s, won %s, thrown %s, stats %s, hats %s" % [id, YardGames.saved(id), GameState.flags.get("games_won", []), GameState.flags.get("throw_best", {}), GameState.stats.get("throw_far_m", 0), GameState.flags.get("style_earned", [])])
		_say("what it unlocks is still there", YardGames.perk(str(games.def_of(id).get("perk", ""))))
		return _end()
	var def: Dictionary = games.def_of(id)
	if def.is_empty():
		_say("a game called '%s' on %s" % [id, games.planet], false)
		return _end()
	if int(def["site"]) > 0:
		_say("flown to site %d" % int(def["site"]), await OrbitSites.of(world).hop_to(int(def["site"])))
		await _seconds(6.0)
	if DevHooks.has("game-level"):  # the base as it is when the board goes up: woken
		HubPlan.state(int(def["site"]))["woken"] = true
		so.globe.site_manager.set_level(int(def["site"]), int(DevHooks.get_f("game-level", 2.0)))
		await _seconds(4.0)
	print("[game] its ground: %d hexes, %d under trash" % [games.cells(def).size(), games.trash_left(def)])
	for c: int in games.cells(def):
		(world.get("field") as SphereField).force_clean(c)
	games.ended.connect(func(_id: String, n: int) -> void: _last = n)
	await _seconds(2.0)
	var board: Transform3D = games.board_xf(def)
	lumi.place_on_sphere(board.origin + board.basis.z * 1.8 + board.origin.normalized() * 0.4, -board.basis.z)
	cam.reset_frame(-board.basis.z)
	await _seconds(1.5)
	_film = DevHooks.has("game-film")
	await _seconds(1.5 if _film else 0.2)
	for k: int in int(DevHooks.get_f("game-runs", 1.0)):
		var words: String = (world.get("interactables") as Interactables).prompt(lumi.global_position)
		_say("the board offers it: '%s'" % words, words.begins_with("E "))
		await _tap("interact")
		await _seconds(0.3)
		_say("the game is on", games.game != null)
		if games.game == null:
			return _end()
		_last = -1
		await call("_play_" + id)
		for n: int in 900:
			if _last >= 0 or games.game == null:
				break
			await get_tree().physics_frame
		_say("the game came to its end", _last >= 0)
		print("[game] RESULT %s: %d points, to win %d, master %d; won %s" % [id, _last, def["pass"], def["master"], YardGames.won(id)])
		_say("Lumi has his hands back", not lumi.hands_busy and games.game == null)
		await _seconds(3.0)
	if DevHooks.has("game-free"):
		await _free()
	if DevHooks.has("game-perks"):
		await _perks()
	if DevHooks.has("game-away"):
		await _away(id)
	if DevHooks.has("game-glide"):
		await _glide()
	if DevHooks.has("game-save"):
		_say("saved", SaveManager.save_game())
	_end()


# --- Trash Toss ---------------------------------------------------------------------------------------

func _play_toss() -> void:
	await _seconds(0.8)
	var n: int = 0
	while games.game != null and int(games.game.get("left")) > 0:
		var g: Node = games.game
		Input.action_press("drop")
		await _seconds(0.25)
		# Where the Scoopie will be when the piece comes down: a player leads his throw by eye.
		var row: Dictionary = (g.get("_rows") as Array)[n % 3]
		var d: Dictionary = row["def"]
		var miss := Vector2(randfn(0.0, 1.0), randfn(0.0, 1.0)) * DevHooks.get_f("game-miss", 0.5)
		for k: int in 26:
			var t: float = float(g.get("_t")) + float(26 - k) / 60.0
			var fly_s: float = _aim_at(g, d, t, miss, k > 0)
			await get_tree().physics_frame
			if fly_s < 0.0:
				break
		Input.action_release("drop")
		await _seconds(0.75)
		n += 1


# --- Can Alley ----------------------------------------------------------------------------------------

func _play_cans() -> void:
	await _seconds(0.8)
	var stand: Array = games.game.get("_tins").map(func(t: RigidBody3D) -> Vector3: return t.global_position)
	await _seconds(0.5)
	var moved: float = 0.0
	for k: int in stand.size():
		moved = maxf(moved, (games.game.get("_tins")[k] as RigidBody3D).global_position.distance_to(stand[k]))
	_say("the tins stand still by themselves (%.3f m)" % moved, moved < 0.02)
	while games.game != null and int(games.game.get("left")) > 0:
		var goal := Vector3.INF
		for t: RigidBody3D in games.game.get("_tins"):  # the lowest that still stands, nearest first
			if not t.has_meta("down"):
				goal = t.global_position
				break
		if goal == Vector3.INF:
			break
		goal += lumi.global_basis.x * randfn(0.0, 1.0) * DevHooks.get_f("game-miss", 0.5) * 0.5 + lumi.up() * randfn(0.0, 1.0) * DevHooks.get_f("game-miss", 0.5) * 0.4
		Input.action_press("drop")
		await _seconds(0.25)
		for k: int in 26:
			var from: Vector3 = lumi.global_position + lumi.up() * 1.15
			_look(goal, _rise_for(Thrown.along(from, goal), (goal - from).dot(lumi.up())), 0.16 if k < 24 else 1.0)
			await get_tree().physics_frame
		Input.action_release("drop")
		await _seconds(1.4)


# --- Beetle Bop ---------------------------------------------------------------------------------------

func _play_bop() -> void:
	var slow: float = DevHooks.get_f("game-miss", 0.5)
	var seen: Dictionary = {}
	while games.game != null:
		var to: Node3D = null
		var most: float = 0.0
		for p: Dictionary in games.game.get("_pipes"):
			if p["in"] == null or not p["open"]:
				seen.erase(p["node"])
				continue
			seen[p["node"]] = float(seen.get(p["node"], 0.0)) + 1.0 / 60.0
			if not p["duck"] and float(seen[p["node"]]) > slow and float(p["t"]) > most:  # a player needs a moment to see it
				most = p["t"]
				to = p["node"]
		if to != null:
			var way: Vector3 = (to.global_position - lumi.global_position).slide(lumi.up())
			cam.add_yaw((-cam.view_frame().z).slide(lumi.up()).signed_angle_to(way, lumi.up()) * 0.25)
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		await get_tree().physics_frame
	Input.action_release("move_forward")


## Hops, glides and says how far each carries him.
func _glide() -> void:
	for on: bool in [false, true]:
		lumi.place_on_sphere(games.spot(games.line_xf(games.defs[0]), 0.0, 0.0, 0.3), -games.line_xf(games.defs[0]).basis.z)
		cam.reset_frame(-games.line_xf(games.defs[0]).basis.z)
		await _seconds(0.6)
		var from: Vector3 = lumi.global_position
		Input.action_press("move_forward")
		Input.action_press("jump")
		await _seconds(0.12)  # before the last 0.14 s of a hop: there a press is for the next one
		if on:
			Input.action_release("jump")
			await _seconds(0.05)
			Input.action_press("jump")
		var air: float = 0.0
		while not lumi.sphere_motor.grounded and air < 6.0:
			await get_tree().physics_frame
			air += 1.0 / 60.0
		Input.action_release("jump")
		Input.action_release("move_forward")
		print("[game] a hop%s: %.2f s in the air, %.1f m, %.2f m high" % [" with a glide" if on else "", air + 0.12, Thrown.along(from, lumi.global_position), lumi.sphere_motor.hop_peak])
		_say("a glide lasts longer" if on else "a hop is as it was", air > 0.7 if on else air < 0.6)
		await _seconds(0.5)


# --- Gull Drop ----------------------------------------------------------------------------------------

func _play_catch() -> void:
	var slow: float = DevHooks.get_f("game-miss", 0.5)
	while games.game != null:
		var to := Vector3.INF
		for f: Dictionary in games.game.get("_falls"):
			if float(f["t"]) > slow:  # the oldest he has seen
				to = (f["shade"] as Node3D).global_position
				break
		var way: Vector3 = (to - lumi.global_position).slide(lumi.up()) if to != Vector3.INF else Vector3.ZERO
		if way.length() > 0.45:
			cam.add_yaw((-cam.view_frame().z).slide(lumi.up()).signed_angle_to(way, lumi.up()) * 0.25)
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		await get_tree().physics_frame
	Input.action_release("move_forward")


# --- Snowball Fight -----------------------------------------------------------------------------------

func _play_snow() -> void:
	var side: float = 1.0
	while games.game != null:
		var g: Node = games.game
		# One is on its way: a step aside.
		Input.action_release("move_left")
		Input.action_release("move_right")
		if not (g.get("_theirs") as Array).is_empty():
			var off: float = (lumi.global_position - games.spot(g.get("line"), 0.0, 0.0)).dot((g.get("line") as Transform3D).basis.x)
			side = -signf(off) if absf(off) > 2.2 else side
			Input.action_press("move_right" if side > 0.0 else "move_left")
		var goal := Vector3.INF
		for b: Dictionary in g.get("_bots"):
			if b["on"] and float(b["t"]) > 0.35:
				goal = g.call("_middle", b)
				break
		if goal == Vector3.INF:
			await get_tree().physics_frame
			continue
		var miss := Vector2(randfn(0.0, 1.0), randfn(0.0, 1.0)) * DevHooks.get_f("game-miss", 0.5)
		goal += lumi.global_basis.x * miss.x + lumi.up() * miss.y * 0.5
		Input.action_press("drop")
		for k: int in 34:
			if games.game == null:
				break
			var from: Vector3 = lumi.global_position + lumi.up() * 1.15
			_look(goal, _rise_for(Thrown.along(from, goal), (goal - from).dot(lumi.up())), 0.18)
			await get_tree().physics_frame
		Input.action_release("drop")
		await _seconds(0.35)
	for a: String in ["move_left", "move_right", "drop"]:
		Input.action_release(a)


# --- Bale Tower ---------------------------------------------------------------------------------------

func _play_tower() -> void:
	while games.game != null:
		var g: Node = games.game
		if g.get("_hanging") != null and float(g.get("_end_t")) < 0.0:
			var off: float = float(g.call("_hook_x")) - float(g.get("_top_x"))
			if absf(off - randfn(0.0, 1.0) * DevHooks.get_f("game-miss", 0.3)) < 0.09:
				await _tap("interact")
		await get_tree().physics_frame


## Turns the view toward where the row's Scoopie will be; gives the seconds the piece flies.
func _aim_at(g: Node, d: Dictionary, at_t: float, miss: Vector2, ease_in: bool) -> float:
	var fly_s: float = 0.8
	var from: Vector3 = lumi.global_position + lumi.up() * 1.15
	var goal := Vector3.ZERO
	var e: float = 0.3
	for k: int in 4:
		var x: float = float(d["side_m"]) * sin(TAU * ((at_t + fly_s) / float(d["round_s"]) + float(d["from"])))
		goal = games.spot(g.get("line"), x + miss.x, float(d["m"]) + miss.y, 1.72)
		var m: float = Thrown.along(from, goal)
		e = _rise_for(m, (goal - from).dot(lumi.up()))
		fly_s = m / (Arm.SPEED * cos(e))
	_look(goal, e, 0.16 if ease_in else 1.0)
	return fly_s


## The flatter of the two angles that carry a piece `m` metres on and `high` up.
static func _rise_for(m: float, high: float, speed: float = Arm.SPEED) -> float:
	var v2: float = speed * speed
	var root: float = v2 * v2 - Thrown.GRAVITY * (Thrown.GRAVITY * m * m + 2.0 * high * v2)
	return PI * 0.25 if root < 0.0 else atan2(v2 - sqrt(root), Thrown.GRAVITY * m)


func _look(goal: Vector3, rise: float, k: float) -> void:
	var way: Vector3 = (goal - lumi.global_position - lumi.global_basis.x * 0.32).slide(lumi.up()).normalized()
	cam.add_yaw((-cam.view_frame().z).slide(lumi.up()).signed_angle_to(way, lumi.up()) * k)
	cam.pitch = lerpf(cam.pitch, clampf((rise - Arm.UP_AT_TOP) / Arm.PER_PITCH + Arm.TOP_PITCH, -1.35, -0.06), k)


# --- Throwing anywhere --------------------------------------------------------------------------------

func _free() -> void:
	var chest: Compartment = lumi.compartment
	chest.from_dict({"contents": {"metal": 3.0, "plastic": 3.0}, "fill": 6.0})
	var depot: Depot = world.get("depot") as Depot
	if not depot.standing:
		depot.set_standing(true)
	await _seconds(0.5)
	var cubes: float = GameState.get_currency("cubes").to_float()
	# Out into the open: it comes back, the chest is as it was.
	var line: Transform3D = games.line_xf(games.def_of("toss"))
	lumi.place_on_sphere(games.spot(line, 0.0, 0.0, 0.4), -line.basis.z)
	cam.reset_frame(-line.basis.z)
	await _seconds(0.5)
	cam.pitch = -0.08
	await _hold(0.8)
	await _seconds(4.5)
	print("[game] a throw from standing: %.1f m" % YardGames.throw_best("far"))
	_say("a throw from standing goes 18 to 27 m", YardGames.throw_best("far") > 18.0 and YardGames.throw_best("far") < 27.0)
	_say("it came back: the chest holds %.2f" % chest.fill, is_equal_approx(chest.fill, 6.0) and games.free._air.is_empty())
	_say("nothing was paid for it", is_equal_approx(GameState.get_currency("cubes").to_float(), cubes))
	# Into the bin.
	var mouth: Vector3 = depot.mouth_world()
	var way: Vector3 = (games.spot(line, 0.0, 4.0) - mouth).slide(mouth.normalized()).normalized()
	for m: float in [7.0, 12.0]:
		var stand: Vector3 = (mouth + way * m).normalized()
		lumi.place_on_sphere(so.globe.terrain.ground(stand) + stand * 0.4, -way)
		cam.reset_frame(-way)
		await _seconds(0.6)
		var before: float = chest.fill
		var had: float = GameState.get_currency("cubes").to_float()
		Input.action_press("drop")
		await _seconds(0.2)
		for k: int in 40:
			var from: Vector3 = lumi.global_position + lumi.up() * 1.15
			_look(mouth, _lob(Thrown.along(from, mouth), (mouth - from).dot(lumi.up())), 0.2)
			await get_tree().physics_frame
		_say("the arc is green over the bin at %.0f m" % m, games.free.arm.arc.hit)
		Input.action_release("drop")
		await _seconds(2.5)
		var gone: float = before - chest.fill
		print("[game] into the bin from %.0f m: %.2f out of the chest, %.2f cubes paid, longest %.1f m" % [m, gone, GameState.get_currency("cubes").to_float() - had, YardGames.throw_best("bin")])
		_say("it left the chest and was paid once", gone > 0.04 and GameState.get_currency("cubes").to_float() > had)
		var sum: float = 0.0
		for t: String in chest.contents:
			sum += float(chest.contents[t])
		_say("the chest's count fits what is in it", absf(sum - chest.fill) < 0.001)
	_say("no hidden achievement yet", not Achievements.is_unlocked("throw_bin"))
	# With a bale in his hands the same key puts it down.
	var fill: float = chest.fill
	lumi.compartment.from_dict({"contents": {}, "fill": 0.0})
	await _hold(0.4)
	_say("an empty chest throws nothing", games.free._air.is_empty())
	lumi.compartment.from_dict({"contents": {"metal": fill}, "fill": fill})
	# With a run-up, along the street.
	lumi.place_on_sphere(games.spot(line, 0.0, -1.0, 0.4), -line.basis.z)
	cam.reset_frame(-line.basis.z)
	cam.pitch = -0.08
	lumi.boost_charge.refill()
	Input.action_press("move_forward")
	Input.action_press("boost")
	await _seconds(0.6)
	await _hold(0.35)
	Input.action_release("move_forward")
	Input.action_release("boost")
	await _seconds(5.0)
	print("[game] with a run-up: %.1f m" % YardGames.throw_best("far"))
	_say("a run-up throws farther", YardGames.throw_best("far") > 30.0)


## The steeper way: a lob drops into the bin.
static func _lob(m: float, high: float) -> float:
	var v2: float = Arm.SPEED * Arm.SPEED
	var root: float = v2 * v2 - Thrown.GRAVITY * (Thrown.GRAVITY * m * m + 2.0 * high * v2)
	return minf(PI * 0.25 if root < 0.0 else _rise_for(m, high), Arm.UP_AT_TOP)


## The lucky hand bends a throw that would miss the bin; on Rime an empty chest gives snowballs.
func _perks() -> void:
	var chest: Compartment = lumi.compartment
	var depot: Depot = world.get("depot") as Depot
	if games.planet != "rime" and depot != null:
		if not depot.standing:
			depot.set_standing(true)
		var mouth: Vector3 = depot.mouth_world()
		var way: Vector3 = lumi.global_position.slide(mouth.normalized()).normalized()
		var beside: Vector3 = mouth + way.cross(mouth.normalized()) * 2.4
		for lucky: bool in [false, true]:
			GameState.flags["games_won"] = ["toss", "catch"] if lucky else ["toss"]
			chest.from_dict({"contents": {"metal": 3.0}, "fill": 3.0})
			var stand: Vector3 = (mouth + way * 11.0).normalized()
			lumi.place_on_sphere(so.globe.terrain.ground(stand) + stand * 0.4, -way)
			cam.reset_frame(-way)
			await _seconds(0.6)
			Input.action_press("drop")
			for k: int in 50:
				var from: Vector3 = lumi.global_position + lumi.up() * 1.15
				_look(beside, _lob(Thrown.along(from, beside), (beside - from).dot(lumi.up())), 0.2)
				await get_tree().physics_frame
			Input.action_release("drop")
			await _seconds(4.0)
			_say("2.4 m beside the bin, lucky hand %s: %.2f left the chest" % [lucky, 3.0 - chest.fill], (chest.fill < 2.99) == lucky)
	if games.planet == "rime":
		for won: bool in [false, true]:
			GameState.flags["games_won"] = ["snow"] if won else []
			chest.from_dict({"contents": {}, "fill": 0.0})
			await _seconds(0.5)
			Input.action_press("drop")
			await _seconds(0.5)
			_say("an empty chest %s a snowball" % ("gives" if won else "gives no"), games.free.arm.aiming == won)
			Input.action_release("drop")
			await _seconds(4.0)
			_say("it burst, the chest is empty, no record", games.free._air.is_empty() and chest.fill == 0.0 and YardGames.throw_best("far") == 0.0)


## Out of a game on foot and by rocket: hands, view and board as they should be.
func _away(id: String) -> void:
	var def: Dictionary = games.def_of(id)
	var sites: OrbitSites = OrbitSites.of(world)
	var view: Camera3D = get_viewport().get_camera_3d()
	var far: float = cam.distance
	for by_rocket: bool in [false, true]:
		games.start(id)
		await _seconds(1.0)
		if by_rocket:
			_say("the rocket leaves in the middle of a game", await sites.hop_to(int(def["site"]) + 1))
			await _seconds(4.0)
		else:
			lumi.place_on_sphere(games.spot(games.line_xf(def), 0.0, -24.0, 0.4), games.line_xf(def).basis.z)
			await _seconds(1.0)
		print("[game] game %s, busy hands %s, same view %s, distance %.2f was %.2f" % [games.game, lumi.hands_busy, get_viewport().get_camera_3d() == view, cam.distance, far])
		_say("the game is left", games.game == null and not lumi.hands_busy and get_viewport().get_camera_3d() == view and is_equal_approx(cam.distance, far))
	_say("its board is gone from here", games._boards.is_empty())
	_say("back again", await sites.hop_to(int(def["site"])))
	await _seconds(5.0)
	var board: Transform3D = games.board_xf(def)
	lumi.place_on_sphere(board.origin + board.basis.z * 1.8 + board.origin.normalized() * 0.4, -board.basis.z)
	await _seconds(1.5)
	_say("the board stands again", games._boards.has(id))
	games.start(id)
	await _seconds(0.5)
	_say("and plays", games.game != null)
	games.call("_leave")


# --- What every game needs ----------------------------------------------------------------------------

func _hold(s: float) -> void:
	Input.action_press("drop")
	await _seconds(s)
	Input.action_release("drop")


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)


func _process(_delta: float) -> void:
	if games != null and DevHooks.has("game-audit") and Engine.get_process_frames() % 20 == 0:
		_audit()
	if not _film or DisplayServer.get_name() == "headless":
		return
	_frame += 1
	var take: bool = _frame % int(DevHooks.get_f("game-every", 2.0)) == 0 and _shot < int(DevHooks.get_f("game-shots", 9999.0))
	RenderingServer.render_loop_enabled = take
	if take:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [DevHooks.get_s("game-film", "/tmp"), _shot], 0.92)
		_shot += 1


## `--game-audit`: which shaders and vertex formats of the game nothing makes ready before it is first drawn. They
## belong in `later_shaders` and `later_layouts` of the planet's preload.json, or the game stops for a moment.
func _audit() -> void:
	if _known.is_empty():
		_known = Audit.prepared()
		for item: Variant in ShaderPreheat._of_planet(games.planet):
			_known[0][Audit._name_of(item)] = true
		var own: Dictionary = PlanetFiles.read(games.planet, "preload.json")
		for item: Variant in own.get("later_shaders", []):
			_known[0][Audit._name_of(item)] = true
		for key: String in own.get("later_layouts", {}):
			(_known[1].get_or_add(key, []) as Array).append_array(own["later_layouts"][key])
	var now: Dictionary = {}
	for g: Node in games.find_children("*", "GeometryInstance3D", true, false):
		Audit._look(g, str(games.get_path_to(g)), _known[0], _known[1], now)
	for key: String in now:
		var fresh: Array = (now[key]["formats"] as Dictionary).keys().filter(func(f: String) -> bool: return not (_unready.get(key, []) as Array).has(f))
		if _unready.has(key) and fresh.is_empty():
			continue
		(_unready.get_or_add(key, []) as Array).append_array(fresh)
		print("[game] NOT READY: %s formats %s on %s" % [key, fresh, (now[key]["on"] as Dictionary).keys().slice(0, 4)])


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("[game] %s %s" % ["ok  " if ok else "FAIL", what])
	_fails += 0 if ok else 1


func _end() -> void:
	RenderingServer.render_loop_enabled = true
	print("[game] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
