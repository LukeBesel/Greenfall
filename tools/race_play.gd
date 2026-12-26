extends Node
## Dev: drives a race (planet/races/) with the keys a player has, without playing up to it.
## Added to the world by `--race=ID`:
##   godot --headless --fixed-fps 60 --path . -- --fresh --save-dir=race_ID --planet-start=PLANET \
##       --orbit-planet=PLANET --no-intro --rocket-tier=9 --hop-skip --race=ID
## `--race-tread=N`, `--race-cells=N`, `--orbit-sled=T`: with these upgrades. `--race-runs=N`: so many
## races. `--race-dull`: a driver who never boosts. `--race-film=DIR`: numbered pictures (absolute path) from
## `--race-from=S` to `--race-to=S` of the clock, every `--race-every=N` frames. `--race-stop=S`: ends then.
## `--race-save` saves after it; a second start without --fresh, with `--race-look`, prints what is kept.
## `--race-last`: every other race of the planet is won already (the achievement).
## `--race-draw`: with a window, nothing is drawn before the race and all of it from the countdown on (for `--hitch`),
## and every frame over 0.9 s is named: a first look at something that nothing made ready.
## `--race-clear`: how near the rocks stand to a boat race's line (nothing is driven).
## `--race-audit`: which shaders and vertex formats near the course nothing makes ready before the race
## (data/shader_preheat.json, preload.json): each would stop the game the first time it is seen.
## `[race] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const Audit := preload("res://tools/scene_freezes/find_audit.gd")

var world: Node
var races: Races
var lumi: Patch
var so: SliceOrbit
var _fails: int = 0
var _drive: bool = false
var _back: bool = false
var _shot: int = 0
var _frame: int = 0
var _last: Array = []
var _stuck_t: float = 0.0
var _eye_m: float = 0.0  # the highest the view rode over Lumi: the finish banner hangs above it
var _worst: float = 0.0
var _seen := Vector3.ZERO
var _known: Array = []
var _tick: int = 0
var _unready: Dictionary = {}


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	world = get_parent()
	while Loader.busy() or OrbitSites.of(world) == null or OrbitSites.of(world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not (DevHooks.has("race-film") or DevHooks.has("race-draw"))  # drawn only when a picture is taken
	await _seconds(3.0)
	so = world.get("orbit")
	races = world.get_node("Races")
	lumi = world.get("patch")
	var id: String = DevHooks.get_s("race", "")
	var def: Dictionary = races.def_of(id)
	if def.is_empty():
		_say("a race called '%s' on %s" % [id, races.planet], false)
		return _end()
	if DevHooks.has("race-clear"):
		_clear(id)
		return _end()
	if DevHooks.has("race-look"):  # after a restart: what the save knows of it
		var worn: Dictionary = LumiStyle.option("head", str(def["prize"].get("head", "none")))
		print("[race] SAVED %s: %s, earned %s, races won %d, the hat '%s'" % [id, Races.saved(id), GameState.flags.get("style_earned", []), int(GameState.stats.get("races_won", 0)), worn.get("name", "no hat")])
		return _end()
	GameState.upgrades["tread_speed"] = int(DevHooks.get_f("race-tread", 0.0))
	GameState.upgrades["boost_cell"] = int(DevHooks.get_f("race-cells", 0.0))
	var site: int = int(def["course"]["site"])
	if site > 0:
		_say("flown to site %d" % site, await OrbitSites.of(world).hop_to(site))
		await _seconds(6.0)
	if def["ride"] == "boat" and not await _to_sea():
		return _end()
	var at: Transform3D = races.start_xf(id, 0.0, 7.0)
	if def["ride"] == "boat":
		_mail().boat.carry(at.origin, -at.basis.z)
	else:
		lumi.place_on_sphere(at.origin + at.basis.y * 0.5, -at.basis.z)
		(so.cam as SphereCam).reset_frame(-at.basis.z)
	if def["ride"] != "boat":
		_say("trash lies on the course: %d hexes of %d" % [races.trash_left(def), races.course_cells(def).size()], true)
		for c: int in races.course_cells(def):
			(world.get("field") as SphereField).force_clean(c)
	await _seconds(2.5)
	if def["ride"] != "boat":
		var board: Vector3 = races.board_xf(def).origin
		lumi.place_on_sphere(board + races.board_xf(def).basis.z * 2.0 + board.normalized() * 0.5, -at.basis.z)
		await _seconds(1.0)
	if DevHooks.has("race-last"):  # the planet's other races count as won
		for d: Dictionary in races.defs:
			Races.saved(d["id"])["won"] = d["id"] != id
	races.ended.connect(func(_id: String, won: bool, s: float) -> void: _last = [won, s])
	for k: int in int(DevHooks.get_f("race-runs", 1.0)):
		var words: String = (world.get("interactables") as Interactables).prompt(lumi.global_position)
		_say("the board offers it: '%s'" % words, words.begins_with("E "))
		_last = []
		(world.get("interactables") as Interactables).try_use(lumi.global_position)
		_say("the race is on", not races.run.is_empty())
		if races.run.is_empty():
			return _end()
		_drive = true
		_stuck_t = 0.0
		_worst = 0.0
		var had: float = GameState.get_currency("cubes").to_float()
		while _last.is_empty() and not races.run.is_empty():
			await get_tree().physics_frame
			if float(races.run.get("t", 0.0)) > DevHooks.get_f("race-stop", 1.0e9):
				print("[race] stopped at the wish")
				return _end()
		_drive = false
		_steer(Vector3.ZERO, false)
		if _last.is_empty():
			_say("the race came to its end", false)
			return _end()
		print("[race] RESULT %s: %s in %.2f s, the robot %.1f s (tread %d, cells %d, sled %d, widest off the way %.1f m, view up to %.1f m, cubes %+.0f)" % [id, "won" if _last[0] else "lost", _last[1], float(def["rival_s"]) + float(def.get("behind_s", 0.0)),
			GameState.upgrades["tread_speed"], GameState.upgrades["boost_cell"], HoverSled.owned_tier(), _worst, _eye_m, GameState.get_currency("cubes").to_float() - had])
		await _seconds(4.0)
		_say("the course is cleared away", races.run.is_empty())
		if DevHooks.has("race-last"):
			_say("Local Champion", Achievements.is_unlocked("races_planet"))
		if DevHooks.has("race-save"):
			_say("saved", SaveManager.save_game())
	_end()


func _mail() -> Node:
	return world.find_child("MailRun", true, false)


## The mail boat as it is once the last letter is out, with Lumi at the wheel.
func _to_sea() -> bool:
	var card: Objectives = world.get("objectives") as Objectives
	card.revealed = true
	card.step = card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("tw_mail_boat")
	GameState.flags["objective_step"] = card.step
	var mail: Node = _mail()
	for k: int in 30000:
		if mail.ready_:
			break
		await get_tree().process_frame
	if not mail.ready_ or mail.boat == null:
		_say("the mail boat", false)
		return false
	GameState.stats["tw_mail_boat"] = 1
	mail.boat.running = true
	for leg: int in mail.legs():
		for k: int in mail.spots_of(leg):
			mail._state["done"].append("%d:%d" % [leg, k])
		mail._state["read"].append(leg)
		mail._count(leg)
	var up: Vector3 = mail.boat.global_position.normalized()
	lumi.global_position = mail.boat.global_position + mail.boat.global_basis.x * 3.0 + up * 0.5
	await _seconds(1.0)
	mail.boat.board()
	await _seconds(0.5)
	_say("Lumi is at the wheel", mail.boat.aboard)
	return mail.boat.aboard


func _physics_process(delta: float) -> void:
	if not _drive or races.run.is_empty() or races.run["phase"] != "race":
		return
	var run: Dictionary = races.run
	var way: RefCounted = races.way_of(run["id"])
	var p: Vector3 = lumi.global_position
	var m: float = run["m"]
	var v: float = lumi.sphere_motor.hv.length()
	var off: float = way.at(m).angle_to(p.normalized()) * way.radius
	_worst = maxf(_worst, off)
	var look: float = clampf(v * 0.42, 3.0, 15.0)
	var goal: Vector3 = way.at(minf(m + look, way.length_m())) if m + look < way.length_m() else (way.at(way.length_m()) * way.radius + way.ahead(way.length_m()) * 9.0).normalized()
	var on: Vector3 = (goal * p.length() - p).slide(lumi.up()).normalized()
	var next: int = run["next"]
	if run["rival"] == null:  # flags: as they come along the way, the last metres straight at them
		var first: int = 0
		while (run["flags"] as Dictionary).has(first):
			first += 1
		if first < (run["gates"] as Array).size():
			var flag: Vector3 = Races._v(run["gates"][first]["at"])
			on = (flag * p.length() - p).slide(lumi.up())
			var k: float = way.nearest_m(flag)
			if on.length() > 14.0 and absf(k - m) > 10.0:
				var round_m: float = way.length_m()
				var turn: float = signf(wrapf(k - m, -round_m * 0.5, round_m * 0.5))  # the shorter way round
				on = (way.at(fposmod(m + turn * look, round_m)) * p.length() - p).slide(lumi.up()) * 9.0
		_steer(on.normalized(), on.length() > 5.0 or run["ride"] == "boat")
	elif next < (run["gates"] as Array).size():
		var gate: Dictionary = run["gates"][next]
		var past: float = (p - Races._v(gate["at"]) * p.length()).dot(Races._v(gate["on"]))
		if past > 0.0 and absf(m - float(gate["m"])) < 3.0:
			_back = true  # missed: round once more
		if _back:
			var to: Vector3 = way.at(maxf(float(gate["m"]) - 14.0, 0.0)) * p.length()
			on = (to - p).slide(lumi.up())
			_back = on.length() > 4.0
			_steer(on.normalized(), false)
			return
	for mat: Dictionary in run["mats"]:  # a player steers over the boost mats
		var d: Vector3 = (mat["at"] - p).slide(lumi.up())
		if float(mat["rest"]) <= 0.0 and d.length() < 45.0 and d.length() > 1.0 and d.normalized().dot(on) > 0.8:
			on = d.normalized()
	if run["rival"] == null:
		_watch(v, delta, m, off)
		return
	if run["ride"] == "sled":  # as fast as the bends ahead allow
		var a: float = lumi.sphere_motor.decel * 0.75
		var may: float = 60.0
		for d: float in range(0, 90, 5):
			var turn: float = way.ahead(minf(m + d, way.length_m())).angle_to(way.ahead(minf(m + d + 10.0, way.length_m())))
			may = minf(may, sqrt(a * 10.0 / maxf(turn, 0.01) + 2.0 * a * 0.7 * d))
		var plain: float = lumi.sphere_motor.speed * lumi.sphere_motor.speed_mult
		if may < v - 1.0:
			on *= clampf(may / plain, 0.1, 1.0)
		_steer(on, may > plain + 2.0 and may > v)
		_watch(v, delta, m, off)
		return
	var bend: float = way.ahead(m).angle_to(way.ahead(minf(m + v * 0.9, way.length_m())))
	_steer(on, bend < 0.5 and not DevHooks.has("race-dull"))
	if DevHooks.has("race-log") and Engine.get_physics_frames() % 60 == 0:
		print("[race] t %.1f m %.0f off %.1f v %.1f gate %d rival %.0f boost %.2f" % [run["t"], m, off, v, run["next"], run["rival"].metres_at(run["t"]), lumi.boost_charge.charge])
	_watch(v, delta, m, off)


func _watch(v: float, delta: float, m: float, off: float) -> void:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	_eye_m = maxf(_eye_m, eye.length() - lumi.global_position.length())
	var run: Dictionary = races.run
	if run["rival"] == null and DevHooks.has("race-log") and Engine.get_physics_frames() % 240 == 0:
		print("[race] t %.1f m %.0f off %.1f v %.1f flags %s boost %.2f" % [run["t"], m, off, v, (run["flags"] as Dictionary).keys(), lumi.boost_charge.charge])
	if v < 1.0 and float(run["t"]) > 2.0:
		_stuck_t += delta
		if _stuck_t > 4.0:
			_say("stuck at %.0f m of the way, %.1f m off it" % [m, off], false)
			var body: CharacterBody3D = lumi as CharacterBody3D
			var hit := KinematicCollision3D.new()
			if body.test_move(body.global_transform, (way_ahead(m) * 0.6), hit):
				var what: Object = hit.get_collider()
				print("[race]   against %s at %s" % [(what as Node).get_path() if what is Node else what, hit.get_position()])
			_drive = false
			races._close(false)
	else:
		_stuck_t = 0.0


func way_ahead(m: float) -> Vector3:
	return races.way_of(races.run["id"]).ahead(m)


func _steer(dir: Vector3, boost: bool) -> void:
	var f: Basis = (so.cam as SphereCam).frame
	var x: float = dir.dot(f.x)
	var y: float = dir.dot(f.z)
	for k: Array in [["move_right", x], ["move_left", -x], ["move_back", y], ["move_forward", -y]]:
		if float(k[1]) > 0.02:
			Input.action_press(k[0], k[1])
		else:
			Input.action_release(k[0])
	if boost:
		Input.action_press("boost")
	else:
		Input.action_release("boost")


func _process(_delta: float) -> void:
	if DevHooks.has("race-draw") and lumi != null:
		RenderingServer.render_loop_enabled = _drive
		var now: int = Time.get_ticks_msec()
		if _drive and _tick > 0 and now - _tick > 900:
			print("[race] a frame of %d ms at %.1f s of the clock, %.0f m" % [now - _tick, races.run.get("t", 0.0), races.run.get("m", 0.0)])
		_tick = now
	if _drive and DevHooks.has("race-audit") and Engine.get_process_frames() % 20 == 0:
		_audit()
	if not DevHooks.has("race-film") or races == null or races.run.is_empty() or DisplayServer.get_name() == "headless":
		return
	var t: float = float(races.run["t"]) - float(races.run["count"] if races.run["phase"] == "count" else 0.0)
	var on: bool = t >= DevHooks.get_f("race-from", -9.0) and t <= DevHooks.get_f("race-to", 999.0)
	_frame += 1
	var take: bool = on and _frame % int(DevHooks.get_f("race-every", 1.0)) == 0
	RenderingServer.render_loop_enabled = take
	if take:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [DevHooks.get_s("race-film", "/tmp"), _shot], 0.92)
		_shot += 1


## How near the rocks stand to a boat race's line, and how sharply it turns: a line for each 10 m.
func _clear(id: String) -> void:
	var way: RefCounted = races._ways[id]
	var field: Node = world.find_child("TideOutskirts", true, false)
	for m: int in range(0, int(way.length_m()), 10):
		var p: Vector3 = way.at(m)
		var free: float = 99.0
		for s: Array in field.solid_circles_near(p, 60.0):
			free = minf(free, p.angle_to(s[0]) * way.radius - float(s[1]))
		var on: Vector3 = way.ahead(m)
		var turn: float = rad_to_deg(on.signed_angle_to(way.ahead(minf(m + 20.0, way.length_m())), p))
		print("[race] clear %4d m: %.1f m to a rock, turns %.0f deg in 20 m" % [m, free, turn])


## Everything that stands in the world now, also what is too far away to be drawn yet.
func _audit() -> void:
	if _known.is_empty():
		_known = Audit.prepared()
		for item: Variant in ShaderPreheat._of_planet(races.planet):
			_known[0][Audit._name_of(item)] = true
		var own: Dictionary = PlanetFiles.read(races.planet, "preload.json")
		for item: Variant in own.get("later_shaders", []):
			_known[0][Audit._name_of(item)] = true
		for key: String in own.get("later_layouts", {}):
			(_known[1].get_or_add(key, []) as Array).append_array(own["later_layouts"][key])
	var now: Dictionary = {}
	for g: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		Audit._look(g, str(g.get_path()).trim_prefix("/root/"), _known[0], _known[1], now)
	for key: String in now:
		var fresh: Array = (now[key]["formats"] as Dictionary).keys().filter(func(f: String) -> bool: return not (_unready.get(key, []) as Array).has(f))
		if _unready.has(key) and fresh.is_empty():
			continue
		(_unready.get_or_add(key, []) as Array).append_array(fresh)
		print("[race] NOT READY at %.1f s: %s formats %s on %s" % [races.run.get("t", 0.0), key, fresh, (now[key]["on"] as Dictionary).keys().slice(0, 4)])


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("[race] %s %s" % ["ok  " if ok else "FAIL", what])
	_fails += 0 if ok else 1


func _end() -> void:
	RenderingServer.render_loop_enabled = true
	print("[race] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
