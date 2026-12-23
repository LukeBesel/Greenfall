extends RefCounted
## Dev: a long sitting of a player who presses everything at random and leaves at bad moments
## (--full-run --random-soak=MINUTES of game time, on any save or --fresh). Spells of tools/random_player.gd,
## with the Settings pages open to it too, and after each spell, wherever that left the game (a menu, a flight, a film):
##   settle  hands off and Esc: the controls have to come back and Lumi has to be able to walk
##   menu    settle, then Quit in the pause menu and Continue on the title: nothing may be lost
##   close   the window is closed at once, without letting go of a key (the process ends, exit code 40)
##   kill    the process is killed at once, as a power cut would (exit code 137)
## What the save held is kept in user://soak_books.json, and the next start checks the game against it.
## A shell loop starts it again until the time is up: --random-soak-seed=N picks the keys.

const Run := preload("res://tools/full_run.gd")
const Player := preload("res://tools/random_player.gd")
const TAG := "[soak]"
const BOOKS := "user://soak_books.json"
const GROWS: Array[String] = ["cubes", "Parts", "clean"]

static var _rng := RandomNumberGenerator.new()
static var _spells: int = 0


static func run() -> void:
	_rng.seed = int(DevHooks.get_f("random-soak-seed", 1.0))
	Player.settings_too = true
	Player.speed = maxf(WalkOpening._ts, 1.0)
	DevHooks.args["full-run-random-seed"] = str(_rng.seed)
	EventBus.game_saved.connect(_note)
	_check_start("this start")
	var t0: float = WalkOpening._gt()
	var until: float = t0 + DevHooks.get_f("random-soak", 10.0) * 60.0
	while WalkOpening._gt() < until and WalkOpening._fails.is_empty():
		_spells += 1
		var how: String = ["settle", "settle", "menu", "close", "kill"][_rng.randi() % 5]
		var label: String = "spell %d, then %s" % [_spells, how]
		await Player.run(_rng.randf_range(20.0, 150.0), label, how in ["settle", "menu"])
		if not WalkOpening._fails.is_empty():
			break
		match how:
			"settle":
				await _can_walk(label)
			"menu":
				await Run._reload(label)
			"close", "kill":
				print("%s %.1f min  %s with %s" % [TAG, FullRunLog.now_min(), how, _where()])
				print("%s spent %.1f min" % [TAG, (WalkOpening._gt() - t0) / 60.0])
				if how == "kill":
					OS.kill(OS.get_process_id())
				WalkOpening._tree.root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
				WalkOpening._tree.quit(40)
				await WalkOpening._tree.create_timer(60.0, true, false, true).timeout
	print("%s spent %.1f min" % [TAG, (WalkOpening._gt() - t0) / 60.0])


## What is open or moving right now, for the report.
static func _where() -> String:
	var out: PackedStringArray = []
	var so := WalkOpening._so
	if not is_instance_valid(so) or not is_instance_valid(so.sites):
		return "the world being rebuilt"
	if so.sites.hop.flying:
		out.append("a flight")
	if StoryScene.busy(WalkOpening._w):
		out.append("a film")
	if so.sites.picker.is_open:
		out.append("the rocket's list")
	if bool(WalkOpening._w.call("any_modal_open")):
		out.append("a screen open")
	if WalkOpening._tree.paused:
		out.append("the game paused")
	return "nothing open" if out.is_empty() else ", ".join(out)


static func _note() -> void:
	if not is_instance_valid(WalkOpening._w) or not WalkOpening._w.is_inside_tree() or not is_instance_valid(WalkOpening._so) \
		or bool(WalkOpening._w.get("building")) or WalkOpening._so.sites.purpose == null:
		return
	var b: Dictionary = Run._books()
	b["planet"] = Homeward.current_planet()
	b["min"] = FullRunLog.now_min()
	var f := FileAccess.open(BOOKS, FileAccess.WRITE)
	f.store_string(JSON.stringify(b))
	f.close()


static func _check_start(label: String) -> void:
	if not FileAccess.file_exists(BOOKS):
		return
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BOOKS))
	var now: Dictionary = JSON.parse_string(JSON.stringify(Run._books()))
	WalkOpening._check(int(was["planet"]) == Homeward.current_planet(), "%s: on the planet of the last save" % label)
	WalkOpening._check(FullRunLog.now_min() >= float(was["min"]) - 0.02, "%s: %.1f min played, %.1f in the last save" % [label, FullRunLog.now_min(), float(was["min"])])
	var diff: PackedStringArray = []
	for k: String in was:
		if k in ["planet", "min"]:
			continue
		if k == "site" and float(was[k]) < 0.0:  # saved between two bases: the game starts at the nearest
			continue
		# The crews earn on while the file is written, so the books can be a few frames ahead of it.
		var same: bool = float(now[k]) >= float(was[k]) * 0.999 - 1.0 if k in GROWS else was[k] == now.get(k)
		if not same:
			diff.append("%s %s -> %s" % [k, str(was[k]), str(now.get(k))])
	WalkOpening._check(diff.is_empty(), "%s: %d things as in the last save%s" % [label, was.size(), "" if diff.is_empty() else "; CHANGED: " + ", ".join(diff)])


## Hands off, the four keys one after the other: at least one of them moves Lumi.
static func _can_walk(label: String) -> void:
	var from: Vector3 = WalkOpening._p.global_position
	var best: float = 0.0
	for a: String in Player.MOVES:
		WalkOpening._hold_action(a, true)
		await WalkOpening._secs(1.2)
		WalkOpening._release_all()
		best = maxf(best, from.distance_to(WalkOpening._p.global_position))
	WalkOpening._check(best > 0.5, "%s: the keys move Lumi (%.1f m) | %s" % [label, best, FullRunLog.status(WalkOpening._so)])
