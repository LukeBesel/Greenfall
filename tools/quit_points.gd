class_name QuitPoints
extends Node
## Dev: quitting and continuing at every story step of Planet 1.
## 1. RECORD: add --quit-points to any played run with --save-dir (the opening walk, --full-run). It only
##    watches. At every new moment (goal card, checklist step, film, flight, robot order, bale in hand, full
##    chest, bridge, base woken, ride, crash, ending step ...) it saves as closing the window does
##    (SaveManager.save_game(), refused where the game refuses it) and copies the whole save folder to
##    user://quit_points/NNN_label/, with books.json: what the running game held in that moment.
## 2. CHECK: copy one folder's `saves` over user://saves_NAME_round, its books.json to user://quit_books.json and
##    start the game with --quit-check (tools/quit_check.sh does it for all): the game after the
##    load is compared with the books, then watched for WATCH_S game seconds, saved again, and that
##    save compared with the first one: a flag, stat or list lost, a film played twice, controls that
##    stay off. `[quit]` lines, exit 1 on a difference.
## --quit-check-money prints every payment after the load with its call stack.
## --quit-check-fault empties the wallet after the load: the check must fail.

const TAG := "[quit]"
const ROOT := "user://quit_points"
const BOOKS := "user://quit_books.json"
const WATCH_S: float = 40.0
const MOST_PER_LABEL: int = 2
## Kinds of moment that come many times: at most this many each.
const MOST: Dictionary = {"bale": 4, "full": 3, "order": 8, "ready": 8, "ride": 4, "bay": 8, "flight": 8}

static var _me: QuitPoints

var so: SliceOrbit
var _was: Dictionary = {}
var _n: int = 0
var _taken: Dictionary = {}
var _later: Array = []  # [game second, label]
var _seen_films: Array[String] = []
var _toasts: Array[String] = []
var _said: Array[String] = []
var _checking: bool = false


static func attach(p_so: SliceOrbit) -> void:
	if _me == null:
		_me = QuitPoints.new()
		_me.name = "QuitPoints"
		_me.process_mode = Node.PROCESS_MODE_ALWAYS
		p_so.w.get_tree().root.add_child.call_deferred(_me)
	_me.so = p_so


func _ready() -> void:
	if DevHooks.has("quit-check"):
		_checking = true
		EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(t))
		_check.call_deferred()
		return
	if DirAccess.dir_exists_absolute(ROOT):  # a second leg of the same run counts on
		for d: String in DirAccess.get_directories_at(ROOT):
			_n = maxi(_n, int(d.get_slice("_", 0)))
			var label: String = d.substr(d.find("_") + 1)
			_taken[label] = int(_taken.get(label, 0)) + 1
	print("%s recording, %d points so far" % [TAG, _n])


static func now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _up() -> bool:
	return so != null and is_instance_valid(so) and is_instance_valid(so.w) and so.is_inside_tree() and not Loader.busy() \
		and not SaveManager.loading() and not bool(so.w.get("building")) and is_instance_valid(so.sites) and so.sites.purpose != null and so.w.get("objectives") != null


# --- What the game is doing now ---------------------------------------------------------------

## The film or story picture on the screen, or "".
static func film(w: Node) -> String:
	if VisionPlayer.playing():
		return "memory " + str(VisionPlayer.current.id)
	if VerdanceEnding.playing:
		return "ending"
	if BloomFinale.playing:
		return "bloom finale"
	if CradleAnswers.playing:
		return "cradle answers"
	if Homecoming.playing:
		return "homecoming"
	var intro: Variant = w.get("intro")
	if is_instance_valid(intro) and intro is Intro and (intro as Intro).busy():
		return "intro"
	for n: Node in w.get_tree().get_nodes_in_group(StoryScene.FILMS):
		if not n.is_queued_for_deletion():
			var s: Script = n.get_parent().get_script() if n.get_parent() else null
			return "film " + (str(s.resource_path.get_file().get_basename()) if s else str(n.name))
	return "scene" if StoryScene.busy(w) else ""


## The end of the ending: the numbers, the credits or the next planet's card.
static func _after(w: Node) -> String:
	var own: Node = w.get_node_or_null("VerdanceEnding")
	for n: Node in w.get_tree().root.get_children() + w.get_children() + (own.get_children() if own else []):
		if n is EndingStats or n is CreditsRoll:
			return "numbers" if n is EndingStats else "credits"
		if n is ToBeContinued and (n as ToBeContinued).is_open:
			return "next card"
	return ""


func _signs() -> Dictionary:
	var w: Node = so.w
	var ob := w.get("objectives") as Objectives
	var tut := w.get("tutorial") as Tutorial
	var p := w.get("patch") as Patch
	var fleet := w.get("fleet") as SphereFleet
	var cur: Dictionary = ob.current() if ob.revealed else {}
	var out: Dictionary = {"card": str(cur.get("id", "")), "list": tut.step_id() if tut and not tut.done() else "",
		"film": film(w), "after": _after(w), "flight": so.sites.hop.flying, "bale": not p.carried.is_empty(),
		"full": p.compartment.fill >= p.capacity() * 0.97, "bridge": Bellford.bridge_fixed(), "woken": HubPlan.woken_count(so.sites.sm.planet_id),
		"site": so.sites.purpose.site, "bent": bool(GameState.flags.get("rocket_frame_bent", false)), "bench": so.get("_repairing"),
		"tv": VisionTvs.found_ids().size(), "called": bool(GameState.flags.get(EndingWatch.CALLED, false)), "step": VerdanceEnding.step(),
		"modal": bool(w.call("any_modal_open")), "tower": SignalTower.tier(), "wren": w.get("wren") != null and (w.get("wren") as Wren).queued() > 0}
	var orders: Dictionary = fleet.bay_orders() if fleet else {}
	var left: int = 0
	for o: Dictionary in orders.values():
		left += int(float(o["left"]) > 0.0)
	out["order"] = left
	out["ready"] = orders.size() - left
	var ride: bool = false
	if fleet and fleet.crew:
		for u: Dictionary in fleet.crew.units:
			ride = ride or str(u["mode"]) == "passenger"
	out["ride"] = ride
	var due: Dictionary = cur
	out["wake"] = str(due.get("id", "")).begins_with("hub_wake") and so.sites.purpose.can_wake(so.sites.purpose.site)
	return out


## Everything a player would miss, and what a double count would change.
static func books(p_so: SliceOrbit) -> Dictionary:
	var w: Node = p_so.w
	var ob := w.get("objectives") as Objectives
	var tut := w.get("tutorial") as Tutorial
	var p := w.get("patch") as Patch
	var fleet := w.get("fleet") as SphereFleet
	var cur: Dictionary = ob.current() if ob.revealed else {}
	var counts: Vector2i = p_so.sites.sm.planet_counts()
	var out: Dictionary = FullRunLog.owned(p_so)
	out.merge({"card": str(cur.get("id", "")), "card text": str(cur.get("text", "")), "chain step": ob.step, "list": tut.step_id() if tut and not tut.done() else "",
		"progress": str(ob.progress()) if not cur.is_empty() else "",
		"cubes": roundi(GameState.get_currency("cubes").to_float()), "Parts": roundi(GameState.get_currency("parts").to_float()),
		"clean": counts.x, "clean of": counts.y, "site": p_so.sites.purpose.site, "chest": snappedf(p.compartment.fill, 0.1), "bales in hand": p.carried.size(),
		"rocket at": p_so.sites.rocket_site(), "requests": str(_requests()), "orders": _orders(fleet), "film": film(w), "after": _after(w),
		"flight": p_so.sites.hop.flying, "input": _input_on(w), "min": now(), "ending step": VerdanceEnding.step(), "tvs": str(VisionTvs.found_ids()),
		"shards": (GameState.flags.get("shards_found", []) as Array).size(), "bridge": Bellford.bridge_fixed(), "bench ok": Camp.bench_ok(),
		"paused": w.get_tree().paused})
	var stacks: int = 0
	for n: Node in (w.get("_cubes_root") as Node).get_children():
		if n is JunkCube and not n.is_queued_for_deletion():
			stacks += 1
	var names: Array = []
	var loads: int = 0
	var worth: float = 0.0
	if fleet and fleet.crew:
		for u: Dictionary in fleet.crew.units:
			names.append("%s %s mk%d @%d %s" % [u["name"], u["type"], int(u["tier"]), int(u["hub"]), u["role"]])
			loads += (u["carry"] as Array).size()
			for v: Variant in u["carry"]:
				worth += float(v)
		for b: Dictionary in fleet.crew.bales:
			worth += float(b["value"])
		loads += fleet.crew.bales.size()
	names.sort()
	out["robots"] = names
	out["Lumi's bales"] = stacks
	out["crew bales"] = loads
	out["crew bales' worth"] = roundi(worth)
	var levels: Array = []
	for i: int in HubPlan.entries(p_so.sites.sm.planet_id).size():
		levels.append(int(HubPlan.peek(i).get("level", 0)))
	out["town levels"] = levels
	for id: String in Economy.upgrade_defs:
		if GameState.level_of(id) > 0:
			out["up_" + id] = GameState.level_of(id)
	var at: Vector3 = p.global_position
	out["at"] = [at.x, at.y, at.z]
	return out


static func _requests() -> Array:
	var out: Array = []
	var cs: Variant = GameState.flags.get("contracts")
	if cs is Dictionary:
		for s: Variant in (cs as Dictionary).get("slots", []):
			if s is Dictionary:
				out.append("%s %s %s" % [s.get("state", ""), s.get("tpl", ""), str(s.get("target", s.get("n", ""))).trim_suffix(".0")])
	return out


static func _orders(fleet: SphereFleet) -> Dictionary:
	var out: Dictionary = {}
	if fleet:
		for k: String in fleet.bay_orders():
			var o: Dictionary = fleet.bay_orders()[k]
			out[k] = [o["type"], snappedf(float(o["left"]), 0.1)]
	return out


static func _input_on(w: Node) -> bool:
	var p := w.get("patch") as Patch
	return p != null and p.input is PlayerInput and (p.input as PlayerInput).enabled


# --- Recording --------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if not _up():
		return
	if _checking:
		var f: String = film(so.w)
		if f == "":
			f = _after(so.w)
		if f != "" and (_seen_films.is_empty() or _seen_films[-1] != f):
			_seen_films.append(f)
		return
	var s: Dictionary = _signs()
	if _was.is_empty():
		_was = s
		_take("start")
		return
	for k: String in s:
		if s[k] == _was.get(k):
			continue
		var v: Variant = s[k]
		match k:
			"card", "list":
				if str(v) != "":
					_take("%s %s" % [k, v])
			"film", "after":
				if str(v) != "":
					_take("%s start" % v)
					_later.append([now() + 3.0, "%s mid" % v, k, v])
				else:
					_take("%s over" % str(_was[k]))
			"flight":
				_take("flight" if v else "landed")
				if v:
					_later.append([now() + 5.0, "flight mid", k, v])
			"site":
				if int(v) >= 0:
					_take("arrive town %d" % int(v))
			"order", "ready", "tv", "woken", "tower":
				if int(v) > int(_was[k]):
					_take("%s %d" % [k, int(v)] if k in ["woken", "tower", "tv"] else k)
				elif k == "order":
					_later.append([now(), "after order", "", null])
			"modal":
				if v:
					_take("screen open")
			"step":
				if str(v) != "":
					_take("ending step %s" % v)
			_:
				if v:
					_take(k)
				elif k in ["bale", "ride", "bench", "wren"]:
					_take("%s done" % k)
	_was = s
	for l: Array in _later.duplicate():
		if now() >= float(l[0]) or (str(l[2]) != "" and s.get(l[2]) != l[3]):
			_later.erase(l)
			if str(l[2]) == "" or s.get(l[2]) == l[3]:
				_take(str(l[1]))


func _take(what: String) -> void:
	var label: String = what.to_lower().replace(" ", "-").validate_filename()
	if int(_taken.get(label, 0)) >= int(MOST.get(what, MOST_PER_LABEL)):
		return
	_taken[label] = int(_taken.get(label, 0)) + 1
	_n += 1
	var b: Dictionary = books(so)
	b["label"] = what
	b["saved"] = SaveManager.save_game()
	SaveManager.finish_write()
	var dir: String = "%s/%03d_%s" % [ROOT, _n, label]
	_copy(SaveManager.root_dir(), dir + "/saves")
	var f := FileAccess.open(dir + "/books.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(b, "\t"))
	f.close()
	print("%s point %03d %s at %.1f min, saved %s, card %s" % [TAG, _n, what, now() / 60.0, b["saved"], b["card"]])


static func _copy(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for d: String in DirAccess.get_directories_at(from):
		_copy(from.path_join(d), to.path_join(d))
	for f: String in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))


# --- Checking ---------------------------------------------------------------------------------

## What the crews and the clock move by themselves: more is right, less is a loss.
const GROWS: Array[String] = ["cubes", "Parts", "clean", "min"]
## Told in the report, never a failure by itself.
const TOLD: Array[String] = ["at", "requests", "clean of", "film", "after", "input", "paused", "flight", "label", "saved", "progress", "card text", "crew bales", "crew bales' worth", "Lumi's bales", "orders", "site"]


func _check() -> void:
	var tree := get_tree()
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BOOKS))
	var before: Dictionary = SaveManager.read_world(SaveManager.slot_path())
	if DevHooks.has("quit-check-money"):  # every payment of the first seconds and where it came from
		EventBus.currency_changed.connect(func(id: String, v: BigNum) -> void:
			if now() < float(was["min"]) + 15.0:
				var at: String = ""
				for t: ScriptBacktrace in Engine.capture_script_backtraces():
					for i: int in range(1, mini(t.get_frame_count(), 6)):
						at += " < " + t.get_frame_function(i)
				print("%s money %.1f s %s now %.1f%s" % [TAG, now() - float(was["min"]), id, v.to_float(), at]))
	await Loader.wait_done()
	while not _up():
		await tree.process_frame
	var w: Node = so.w
	if w.get("wren") is Wren:
		(w.get("wren") as Wren).line_out.connect(func(t: String, _s: int) -> void: _said.append(t))
	for i: int in 5:
		await tree.process_frame
	if DevHooks.has("quit-check-fault"):
		GameState.spend("cubes", GameState.get_currency("cubes"))
	var first: Dictionary = JSON.parse_string(JSON.stringify(books(so)))
	await tree.create_timer(2.5, true).timeout  # the card refreshes (the ending's numbers pause the game)
	var now_b: Dictionary = JSON.parse_string(JSON.stringify(books(so)))
	var bad: PackedStringArray = []
	var told: PackedStringArray = []
	for k: String in was:
		var a: Variant = was[k]
		var b: Variant = now_b.get(k)
		if k in GROWS:
			if float(first[k]) < float(a) - 0.5 or (k in ["cubes", "Parts"] and float(first[k]) > float(a) + 50.0 + (20.0 * GameState.income_rate() if k == "cubes" else 10.0)):
				bad.append("%s %s -> %s" % [k, str(a), str(first[k])])
		elif k == "at":
			var d: float = Vector3(a[0], a[1], a[2]).distance_to(Vector3(first[k][0], first[k][1], first[k][2]))
			if d > 1.5:
				told.append("Lumi %.1f m from where he was" % d)
		elif str(a) != str(b) and str(a) != str(first.get(k)):
			# A bite still flying to the chest lands after the load; WREN's first brief had no card up yet;
			# a step that was just finished is behind the player after a load.
			if (k == "chest" and float(b) >= float(a) and float(b) <= float(a) + 40.0) or (k == "card" and str(a) == "") \
					or (k in ["card", "chain step"] and str(was["progress"]).begins_with("[1.0,") and float(now_b["chain step"]) >= float(was["chain step"])):
				told.append("%s %s -> %s" % [k, str(a), str(b)])
				continue
			(told if k in TOLD else bad).append("%s %s -> %s" % [k, str(a).left(300), str(b).left(300)])
	var t0: float = now()
	var ms0: int = Time.get_ticks_msec()
	var calm: float = -1.0
	while now() - t0 < WATCH_S and Time.get_ticks_msec() - ms0 < 180000:
		await tree.create_timer(0.5, true).timeout
		if calm < 0.0 and _up() and _input_on(so.w) and not tree.paused:
			calm = now() - t0
	var saved: bool = SaveManager.save_game()
	SaveManager.finish_write()
	var after: Dictionary = SaveManager.read_world(SaveManager.slot_path())
	var lost: PackedStringArray = []
	for top: String in ["flags", "stats", "upgrades", "world"]:
		_missing(before.get(top), after.get(top), top, 0, lost)
	_missing(_keys(before.get("orbit", {})), _keys(after.get("orbit", {})), "orbit", 0, lost)
	var counted: PackedStringArray = []
	_changed(before.get("stats"), after.get("stats"), "stats", counted)
	_changed(before.get("flags"), after.get("flags"), "flags", counted)
	var name: String = str(was.get("label", "?"))
	if was.get("saved") == false:  # the game writes nothing in a flight: the save from before it counts, at most a minute old
		if float(was["min"]) - float(first["min"]) < 61.0 and int(first["site"]) >= 0:
			told.append_array(bad)
			bad.clear()
	print("%s CHECK %s (card %s, %.1f min, saved then %s)" % [TAG, name, was.get("card"), float(was["min"]) / 60.0, was.get("saved")])
	print("%s   controls back after %.1f game s; saved again %s; films now: %s (then: %s%s)" % [TAG, calm, saved, _seen_films, was.get("film"), was.get("after")])
	print("%s   told: %s" % [TAG, "; ".join(told)])
	print("%s   toasts: %s" % [TAG, str(_toasts)])
	print("%s   wren: %s" % [TAG, str(_said)])
	print("%s   moved on: %s" % [TAG, "; ".join(counted)])
	print("%s   gone: %s" % [TAG, "; ".join(lost)])
	print("%s   card at the end: %s" % [TAG, FullRunLog.status(so)])
	if calm < 0.0 and _seen_films.is_empty():
		bad.append("the controls never came back")
	print("%s RESULT %s %s" % [TAG, name, "PASS" if bad.is_empty() else "FAIL: " + "; ".join(bad)])
	tree.quit(0 if bad.is_empty() else 1)


static func _keys(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in d:
		out[k] = 1
	return out


## Key paths of `a` that `b` no longer has, and lists that got shorter.
static func _missing(a: Variant, b: Variant, at: String, depth: int, out: PackedStringArray) -> void:
	if a is Array and b is Array and (b as Array).size() < (a as Array).size() and depth < 4:
		out.append("%s: %d -> %d" % [at, (a as Array).size(), (b as Array).size()])
	if not a is Dictionary or depth > 4 or at == "world/garden":
		return
	if not b is Dictionary:
		out.append(at)
		return
	for k: String in a:
		if not (b as Dictionary).has(k):
			out.append("%s/%s" % [at, k])
		else:
			_missing(a[k], b[k], "%s/%s" % [at, k], depth + 1, out)


static func _changed(a: Variant, b: Variant, at: String, out: PackedStringArray) -> void:
	if not a is Dictionary or not b is Dictionary:
		return
	for k: String in b:
		if not (a as Dictionary).has(k):
			out.append("+%s/%s=%s" % [at, k, str(b[k]).left(80)])
		elif b[k] is Dictionary and a[k] is Dictionary:
			_changed(a[k], b[k], "%s/%s" % [at, k], out)
		elif str(a[k]) != str(b[k]):
			out.append("%s/%s %s->%s" % [at, k, str(a[k]).left(60), str(b[k]).left(60)])
