extends Node
## Dev: drives a race (planet/races/) with the keys a player has, without playing up to it.
## Added to the world by `--race=ID`:
##   godot --headless --fixed-fps 60 --path . -- --fresh --save-dir=race_ID --planet-start=PLANET \
##       --orbit-planet=PLANET --no-intro --rocket-tier=9 --hop-skip --race=ID
## `--race-tread=N`, `--race-cells=N`, `--orbit-sled=T`: with these upgrades. `--race-runs=N`: so many
## races. `--race-dull`: a driver who never boosts. `--race-film=DIR`: numbered pictures (absolute path) from
## `--race-from=S` to `--race-to=S` of the clock, every `--race-every=N` frames. `--race-stop=S`: ends then.
## `[race] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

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
var _worst: float = 0.0
var _seen := Vector3.ZERO


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	world = get_parent()
	while Loader.busy() or OrbitSites.of(world) == null or OrbitSites.of(world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not DevHooks.has("race-film")  # drawn only when a picture is taken
	await _seconds(3.0)
	so = world.get("orbit")
	races = world.get_node("Races")
	lumi = world.get("patch")
	var id: String = DevHooks.get_s("race", "")
	var def: Dictionary = races.def_of(id)
	if def.is_empty():
		_say("a race called '%s' on %s" % [id, races.planet], false)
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
	for m: int in range(0, int(races.way_of(id).length_m()), 4):  # the course is clean
		var c: int = so.globe.grid.cell_at(races.way_of(id).at(m))
		if so.globe.cells.state[c] != 5 and def["ride"] != "boat":
			for n: int in so.globe.grid.cells_around(c, 1):
				(world.get("field") as SphereField).force_clean(n)
	await _seconds(2.5)
	if def["ride"] != "boat":
		var board: Vector3 = races.board_xf(def).origin
		lumi.place_on_sphere(board + races.board_xf(def).basis.z * 2.0 + board.normalized() * 0.5, -at.basis.z)
		await _seconds(1.0)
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
		print("[race] RESULT %s: %s in %.2f s, the robot %.1f s (tread %d, cells %d, sled %d, widest off the way %.1f m)" % [id, "won" if _last[0] else "lost", _last[1], float(def["rival_s"]),
			GameState.upgrades["tread_speed"], GameState.upgrades["boost_cell"], HoverSled.owned_tier(), _worst])
		await _seconds(4.0)
		_say("the course is cleared away", races.run.is_empty())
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
	for k: int in 6000:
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
	var goal: Vector3 = way.at(minf(m + look, way.length_m())) if m + look < way.length_m() else (way.at(way.length_m()) * way.radius + way.ahead(0.0) * 9.0).normalized()
	var on: Vector3 = (goal * p.length() - p).slide(lumi.up()).normalized()
	var next: int = run["next"]
	if next < (run["gates"] as Array).size():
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
	var bend: float = way.ahead(m).angle_to(way.ahead(minf(m + v * 0.9, way.length_m())))
	_steer(on, bend < 0.5 and not DevHooks.has("race-dull"))
	if DevHooks.has("race-log") and Engine.get_physics_frames() % 60 == 0:
		print("[race] t %.1f m %.0f off %.1f v %.1f gate %d rival %.0f boost %.2f" % [run["t"], m, off, v, run["next"], run["rival"].metres_at(run["t"]), lumi.boost_charge.charge])
	if v < 1.0 and float(run["t"]) > 2.0:
		_stuck_t += delta
		if _stuck_t > 4.0:
			_say("stuck at %.0f m of the way, %.1f m off it" % [m, off], false)
			_drive = false
			races._close(false)
	else:
		_stuck_t = 0.0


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


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _say(what: String, ok: bool) -> void:
	print("[race] %s %s" % ["ok  " if ok else "FAIL", what])
	_fails += 0 if ok else 1


func _end() -> void:
	RenderingServer.render_loop_enabled = true
	print("[race] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
