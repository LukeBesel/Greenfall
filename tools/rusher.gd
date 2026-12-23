extends Node
## Dev: a player in a hurry, for tools/full_run.gd (--full-run --rusher). Skips every film and flight as
## soon as a key can, never reads, boosts on every open stretch, buys only what makes the cleaning faster,
## watches no old TV, claims no request, and hammers keys through the moments in which the game changes
## hands: a build, a wake, a landing, a film, the ending.
## --rusher=tools (default): Lumi's own tools first, two cleaners a base. --rusher=crew: robots first.
## --rusher=leave: at 15% it buys the next drive and flies to Ochre before WREN has called Lumi home,
## then comes back and looks whether the ending is still owed.
## Every skip is printed: how long the film stood on screen before a key took it away. [rush] lines.

const TAG := "[rush]"
const LUMI: Array[String] = ["scoop_speed", "scoop_width", "compartment_size", "tread_speed", "lift_strength", "multi_lock"]
const CREW: Array[String] = ["bot_scoopie_scoop_rate", "bot_scoopie_efficiency", "bot_haulbug_speed", "bot_haulbug_carry"]
const WANT_TOOLS: Dictionary = {"scoopie": 2, "haulbug": 1}
const WANT_CREW: Dictionary = {"scoopie": 6, "haulbug": 2}
const BURST_S: float = 0.6

static var _me: Node
static var skipped: Array[String] = []
static var bursts: int = 0
static var menus: int = 0

var _film_t: float = -1.0   # real seconds the picture has been up
var _film: String = ""
var _down: bool = false
var _wait: float = 0.0


static func on() -> bool:
	return DevHooks.has("rusher")


static func mode() -> String:
	var m: String = DevHooks.get_s("rusher", "")
	return m if m in ["crew", "leave"] else "tools"


static func attach(tree: SceneTree) -> void:
	if not on() or _me != null:
		return
	_me = new()
	_me.name = "Rusher"
	_me.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(_me)


## What owns the screen now and can be skipped, or "".
static func picture() -> String:
	var so := WalkOpening._so
	if not is_instance_valid(so) or not is_instance_valid(so.w) or not so.w.is_inside_tree() or Loader.busy():
		return ""
	if so.sites and so.sites.hop and so.sites.hop.flying:
		return "flight"
	if VerdanceEnding.playing:
		return "ending film"
	if VisionPlayer.playing():
		return "old TV"
	if CradleAnswers.playing:
		return "Cradle Answers"
	return "story scene" if StoryScene.busy(so.w) else ""


func _process(delta: float) -> void:
	var real: float = delta / maxf(Engine.time_scale, 0.001)
	var now: String = picture()
	if now != _film:
		if _film != "":
			var line: String = "%s off after %.1f game s" % [_film, _film_t]
			skipped.append(line)
			print("%s %.1f min  %s" % [TAG, FullRunLog.now_min(), line])
		_film = now
		_film_t = 0.0
		if _down:
			_send(false)
	if _film == "":
		_close_pause(real)
		return
	_film_t += delta
	_wait -= real
	if _wait <= 0.0:
		_wait = 0.05
		_send(not _down)


## One Esc too many opens the pause menu behind the film that has just gone. The next one shuts it.
func _close_pause(real: float) -> void:
	var w: Node = WalkOpening._w
	if skipped.is_empty() or _film_t > 3.0 * maxf(Engine.time_scale, 1.0) or not is_instance_valid(w):
		return
	_film_t += real * Engine.time_scale
	var pm := w.get("pause_menu") as PauseMenu
	_wait -= real
	if pm == null or not pm.is_open or _wait > 0.0:
		return
	_wait = 0.5
	menus += 1
	print("%s the last Esc for the film opened the pause menu, one more shuts it" % TAG)
	for down: bool in [true, false]:
		key(KEY_ESCAPE, down)


## Esc skips a film, E a flight: a person hits the one the corner of the screen names.
func _send(down: bool) -> void:
	_down = down
	key(KEY_E if _film == "flight" else KEY_ESCAPE, down)


static func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


## A handful of keys at real speed for BURST_S while the game changes hands, with the walk, scoop and
## boost keys held down, then every key up and Esc until Lumi walks again.
static func burst(label: String, keys: Array = [KEY_E, KEY_E, KEY_E, KEY_ESCAPE], settle: bool = true) -> void:
	if not on():
		return
	bursts += 1
	var fast: float = WalkOpening._ts
	Engine.time_scale = 1.0
	WalkOpening._ts = 1.0
	for a: String in ["move_forward", "boost", "scoop"]:
		WalkOpening._hold_action(a, true)
	var t0: int = Time.get_ticks_msec()
	var i: int = 0
	while Time.get_ticks_msec() - t0 < BURST_S * 1000.0 or i < keys.size() * 2:
		key(keys[i % keys.size()], true)
		await WalkOpening._tree.process_frame
		key(keys[i % keys.size()], false)
		await WalkOpening._tree.process_frame
		i += 1
	WalkOpening._release_all()
	if settle:
		await _settle(label)
	Engine.time_scale = fast
	WalkOpening._ts = fast


static func _settle(label: String) -> void:
	await (load("res://tools/random_player.gd") as GDScript).call("_settle", label)


## E five times in a row on something that costs money: it must be paid once.
static func mash_use() -> void:
	var fast: float = WalkOpening._ts
	Engine.time_scale = 1.0
	WalkOpening._ts = 1.0
	for i: int in 5:
		key(KEY_E, true)
		for k: int in 2:
			await WalkOpening._tree.physics_frame
		key(KEY_E, false)
		for k: int in 2:
			await WalkOpening._tree.physics_frame
	await _settle("five presses of E")
	Engine.time_scale = fast
	WalkOpening._ts = fast


## The next thing worth buying for speed, as {kind, tab, id, price}, or {}. `can` = the wallet covers a
## price and what is kept back for the next base.
static func next_buy(can: Callable, skip: Dictionary, local: Callable) -> Dictionary:
	var out: Array[Dictionary] = []
	var fleet := WalkOpening._w.get("fleet") as SphereFleet
	var at: int = WalkOpening._so.sites.purpose.site
	var bay := BotBay.of(WalkOpening._w, str(at) if at > 0 else BotBay.HOME)
	var tools: Array[Dictionary] = []
	for id: String in LUMI:
		if GameState.level_of(id) < Economy.upgrade_max(id):
			tools.append({"kind": "bench", "tab": "patch", "id": id, "price": {"cubes": Economy.upgrade_cost(id).to_float()}})
	tools.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.price.cubes) < float(b.price.cubes))
	var crew: Array[Dictionary] = []
	if bay != null:
		var want: Dictionary = WANT_CREW if mode() == "crew" else WANT_TOOLS
		if not fleet.bay_orders().has(bay.key):
			for model: String in want:
				if fleet.can_build(model) and int(local.call(model)) < int(want[model]):
					crew.append({"kind": "robot", "id": "build_" + model, "price": {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}})
		for model: String in want:
			var req: Dictionary = fleet.tier_requirements(model) if fleet.count(model) > 0 else {}
			if req.get("ok", false):
				crew.append({"kind": "bay", "id": "tier_" + model, "price": {"cubes": req.cost.to_float(), "parts": req.parts.to_float()}})
		for id: String in CREW:
			if GameState.level_of(id) < Economy.upgrade_max(id):
				crew.append({"kind": "bay", "id": id, "price": {"cubes": Economy.upgrade_cost(id).to_float()}})
	out.append_array(crew + tools if mode() == "crew" else tools + crew)
	# --rusher=crew walks past the card that asks for base level 2 and cleans on, as someone who never reads would.
	var hub := WalkOpening._w.get("hub") as Hub
	if mode() != "crew" and str(WalkOpening._ob.current().get("id", "")).begins_with("base") and hub.level < 5:
		var bill: Dictionary = hub.level_def(hub.level + 1).get("cost", {})
		if GameState.can_afford_all(bill) and not skip.has("hub_level"):
			return {"kind": "bench", "tab": "patch", "id": "hub_level", "price": bill}
		return {}  # everything goes into it
	for o: Dictionary in out:
		if not skip.has(o["id"]) and bool(can.call(o["price"])):
			return o
	return {}


## From the film to free play with one key hammered: what a player who never looks up gets to see.
static func through_the_ending() -> void:
	var t0: int = Time.get_ticks_msec()
	var saw: Dictionary = {}
	var i: int = 0
	while Time.get_ticks_msec() - t0 < 120000 and not VerdanceEnding.onward_done():
		for n: Node in WalkOpening._tree.root.find_children("*", "", true, false):
			var what: String = "numbers" if n is EndingStats else "credits" if n is CreditsRoll else "card" if n is ToBeContinued and (n as ToBeContinued).is_open else ""
			if what != "" and not saw.has(what):
				saw[what] = (Time.get_ticks_msec() - t0) / 1000.0
		var code: Key = [KEY_ENTER, KEY_E, KEY_ESCAPE, KEY_SPACE][i % 4]
		key(code, true)
		await WalkOpening._tree.create_timer(0.04, true, false, true).timeout
		key(code, false)
		await WalkOpening._tree.create_timer(0.04, true, false, true).timeout
		i += 1
	print("%s hammered through the ending in %.1f real s, %d keys, first seen at %s, step '%s'" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, i, str(saw), VerdanceEnding.step()])
	WalkOpening._check(VerdanceEnding.onward_done(), "the hammered ending is over")
	# No "next planet" card for a player who has already been to Ochre.
	for what: String in ["numbers", "credits", "card"] if Homeward.world_of(1) < 0 else ["numbers", "credits"]:
		WalkOpening._check(saw.has(what), "the hammered ending still showed the %s" % what)
	await _settle("the hammered ending")


## --rusher=leave: the drive and Ochre in the seconds between 15% and WREN's call, then home again. Is the
## ending still to come?
static func leave_now() -> void:
	var w := WalkOpening._w
	print("%s %.1f min  leaving at %.2f%%: owed '%s', drive %d, drive blocker '%s', %s" % [TAG, FullRunLog.now_min(),
		WalkOpening._so.sites.planet_fraction() * 100.0, EndingWatch.owed(), Homeward.drive(), Homeward.drive_blocker(), FullRunLog.status(WalkOpening._so)])
	# The robots' next load often brings the last cubes for the drive.
	await WalkOpening._wait(func() -> bool: return Homeward.drive_blocker() == "" or VerdanceEnding.playing, 200.0)
	print("%s %.1f min  the drive can be paid: %s, called %s, owed '%s'" % [TAG, FullRunLog.now_min(), str(Homeward.drive_blocker() == ""),
		str(GameState.flags.get(EndingWatch.CALLED, false)), EndingWatch.owed()])
	var trips := load("res://tools/walk_opening_drive.gd") as GDScript
	for to: int in [1, 0]:
		for i: int in 3:  # its "full approach" check fails here: the rusher skips the flight
			if Homeward.current_planet() == to:
				break
			await _settle("before the flight to planet %d" % to)
			await WalkOpening._secs(3.0)
			await trips.call("_fly", to, false, {})
			for f: String in WalkOpening._fails:
				print("%s on the flight to planet %d, try %d: %s" % [TAG, to, i + 1, f])
			WalkOpening._fails.clear()
		print("%s %.1f min  on planet %d, ending step '%s', called %s, owed '%s'" % [TAG, FullRunLog.now_min(), Homeward.current_planet(),
			VerdanceEnding.step(), str(GameState.flags.get(EndingWatch.CALLED, false)), EndingWatch.owed()])
		if Homeward.current_planet() != to:
			WalkOpening._check(false, "the hurried flight reached planet %d" % to)
			return
	await WalkOpening._wait(func() -> bool: return VerdanceEnding.playing, 330.0)
	WalkOpening._check(VerdanceEnding.playing, "Verdance's ending still plays after a hurried trip to Ochre (step '%s')" % VerdanceEnding.step())


static func report() -> void:
	if on():
		print("%s %s: %d pictures skipped, %d bursts of keys, %d times one Esc too many" % [TAG, mode(), skipped.size(), bursts, menus])
