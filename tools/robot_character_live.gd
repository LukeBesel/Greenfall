extends Node
## Dev: robots and their characters in the real game (hooked in by SphereCrewDev.install).
##   --robot-character=MODEL        three robots of that model at the start; Lumi goes from one to the next and
##                                  their own habits come without the long waits. [character] lines say which.
##   --robot-character=MODEL:ACT    one act, or several as ACT+ACT, played by the robot he stands at
##   --rc-shots=DIR                 (absolute) saves what the player sees, --rc-every=S apart (0.4)
##   --rc-hour=0.5                  local time of day    --rc-dist=5  camera distance   --rc-for=60  seconds without ACT
## godot --headless --path . -- --fresh --save-dir=rc --planet-start=ochre --orbit-planet=ochre --orbit \
##     --no-intro --rocket --robot-character=sand_sifter
## It quits when done, with 1 if an act could not be played. On flat ground, faster: robot_character_preview.gd.

var crew: SphereCrew
var _world: Node
var _lumi: Patch
var _team: Array[Dictionary] = []
var _shots: int = 0
var _shot_t: float = 0.0
var _saw: String = ""


func _ready() -> void:
	set_process(false)
	_run.call_deferred()


func _run() -> void:
	_world = get_parent()
	while Loader.busy() or _world.get("objectives") == null:
		await get_tree().process_frame
	await _wait(3.0)
	_lumi = _world.get("patch") as Patch
	var want: PackedStringArray = DevHooks.get_s("robot-character", "").split(":")
	var up: Vector3 = _lumi.up()
	var ahead: Vector3 = _lumi.forward()
	var cell: int = crew.grid.cell_at(up)
	for i: int in 3:
		var at: Vector3 = _lumi.global_position + ahead * 4.0 + ahead.cross(up) * (i - 1) * 2.5
		_team.append(crew.spawn(want[0], 0, cell, crew.nearest_hub(up), "", "", crew.surface.up_at(at)))
	await _wait(2.0)
	for u: Dictionary in _team:
		var c := _character(u)
		print("[character] %s: %s wears=%s  \"%s\"" % [u["name"], c.trait_id if c else "far", c.keepsake if c else "", BotCharacter.line(u, crew.planet_id)])
	set_process(true)
	var ok: bool = true
	if want.size() > 1:
		for act: String in want[1].split("+"):
			ok = await _show(act) and ok
	else:
		await _watch(DevHooks.get_f("rc-for", 60.0))
	print("[character] %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


## One act by the first robot that is free for it.
func _show(act: String) -> bool:
	for i: int in 240:
		for u: Dictionary in _team:
			var c := _character(u)
			if c == null or c.stage(u["bot"]) == BotCharacter.OFF:
				continue
			if act == "follow":  # only a robot with nothing to do walks along: a minute off
				if str(u["mode"]) != "idle":
					crew._drop_job(u)
					u["mode"] = "idle"
				u["rescan"] = 60.0
				if c.stage(u["bot"]) != BotCharacter.PARKED:
					continue
			elif c.stage(u["bot"]) != BotCharacter.WORK and i < 120:
				continue
			_stand_by(u)
			await _wait(0.3)
			c._mate = _character(_team[(_team.find(u) + 1) % _team.size()])
			if c.playing() != "" or not c.play(act):
				continue
			print("[character] %s (%s) plays %s" % [u["name"], u["mode"], act])
			while c.playing() == act:
				await get_tree().physics_frame
				if act == "follow" and is_instance_valid(_lumi) and c._t > 1.0 and c._t < 6.0:  # he strolls off
					var step: Vector3 = (u["bot"] as SphereBot).heading * 1.1 / Engine.physics_ticks_per_second
					_lumi.place_on_sphere(crew.surface.ground(crew.surface.up_at(_lumi.global_position + step)), step.normalized())
			await _wait(1.0)
			return true
		await _wait(0.25)
	print("[character] nobody was free for %s" % act)
	return false


func _watch(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		var u: Dictionary = _team[int(t / 10.0) % _team.size()]
		var c := _character(u)
		if c != null and c.playing() == "":
			if fmod(t, 10.0) < 0.5:
				_stand_by(u)
			c._due.fill(0.0)
		await _wait(0.5)
		t += 0.5


func _process(delta: float) -> void:
	var now: String = ""
	for u: Dictionary in _team:
		var c := _character(u)
		if c != null and c.playing() != "":
			now += "%s %s  " % [u["name"], c.playing()]
	if now != _saw:
		_saw = now
		if now != "":
			print("[character] now: %s" % now)
	_shot_t -= delta
	var dir: String = DevHooks.get_s("rc-shots", "")
	if now != "" and _shot_t <= 0.0 and dir.is_absolute_path() and DisplayServer.get_name() != "headless":
		_shot_t = DevHooks.get_f("rc-every", 0.4)
		get_viewport().get_texture().get_image().save_jpg("%s/live_%03d.jpg" % [dir, _shots], 0.9)
		_shots += 1


## Lumi beside the robot, the play camera behind him.
func _stand_by(u: Dictionary) -> void:
	var bot := u["bot"] as SphereBot
	var right: Vector3 = bot.heading.cross(bot.dir).normalized()
	var at: Vector3 = crew.surface.up_at(bot.global_position + bot.heading * 2.0 + right * 1.5)
	var to_bot: Vector3 = SphereMath.tangent_dir(-bot.heading, at, bot.heading)
	_lumi.place_on_sphere(crew.surface.ground(at), to_bot)
	var cam: SphereCam = _world.get("cam") as SphereCam
	if cam != null:
		cam.distance = DevHooks.get_f("rc-dist", 5.0)
		cam.reset_frame(to_bot)
		cam.snap()
	var sky := _world.get("sky_director") as SkyDirector
	if sky != null:
		sky.time_of_day = DevHooks.get_f("rc-hour", 0.5)
		sky.spin = sky.phase_for(sky.time_of_day, _lumi.global_position)
		sky.frozen = true


func _character(u: Dictionary) -> BotCharacter:
	var bot := u.get("bot") as SphereBot
	return bot.get_node_or_null("Character") as BotCharacter if bot != null else null


func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout
