class_name Achievements
extends Node
## Achievements (data/achievements.json) checked against GameState.stats / flags, research and the
## codex. Unlocks persist in GameState.flags["achievements"] = {id: unix_time}. The live node
## (added by the slice) also keeps a few extra lifetime stats (hexes_restored) and scans the codex.

const PATH: String = "res://data/achievements.json"

static var _defs: Array = []

var world: Node
var _t: float = 0.0
## Ignore toasts for unlocks found on the first check after loading (old saves catching up).
var _first: bool = true
## [o182] Every unlock since the last tick, whoever ran the check (the museum, a landing).
var _heard: Array[String] = []


static func defs() -> Array:
	if _defs.is_empty():
		_defs = Economy.read_json(PATH).get("achievements", [])
	return _defs


## The Codex omits achievements for planets this release has not opened yet, and a planet's own ones
## ("planet") until Lumi has been there: they tell what happens on it.
static func shown_defs() -> Array:
	var hide: Array = (Homeward.closed_cfg().get("hide_achievements", []) as Array).duplicate() if Homeward.next_closed() else []
	hide.append_array(Homeward.later_cfg().get("achievements", []))  # [planets] nothing on the round world completes these yet
	var out: Array = []
	for a: Dictionary in defs():
		var id: String = str(a.get("id", ""))
		if id in hide:
			continue
		var planet: String = str(a.get("planet", ""))
		if planet != "" and (OnePlanet.planet_closed(planet) or not (is_unlocked(id) or been_to(planet))):
			continue
		out.append(a)
	return out


## Lumi is on this planet ("rime") now.
static func is_on(planet: String) -> bool:
	return Homeward.current_planet() == Homeward.planet_index(planet)


static func been_to(planet: String) -> bool:
	return is_on(planet) or Homeward.world_of(Homeward.planet_index(planet)) >= 0


## Steam knows a fixed list of names (docs/steam/achievements.csv), as many as it allows a new game.
## The others ("steam": false) are the game's own.
static func on_steam(a: Dictionary) -> bool:
	return bool(a.get("steam", true))


## One that nobody is told how to get until he has it (the longest throws, planet/games/free_throw.gd).
static func secret(a: Dictionary) -> bool:
	return bool(a.get("hidden", false)) and not is_unlocked(str(a["id"]))


static func shown_unlocked_count() -> int:
	var n: int = 0
	for a: Dictionary in shown_defs():
		if is_unlocked(str(a["id"])):
			n += 1
	return n


static func def(id: String) -> Dictionary:
	for a: Dictionary in defs():
		if str(a["id"]) == id:
			return a
	return {}


static func unlocked_map() -> Dictionary:
	var v: Variant = GameState.flags.get("achievements")
	if not (v is Dictionary):
		v = {}
		GameState.flags["achievements"] = v
	return v


static func is_unlocked(id: String) -> bool:
	var v: Variant = GameState.flags.get("achievements")
	return v is Dictionary and (v as Dictionary).has(id)


static func unlocked_count() -> int:
	# Keep historical timestamps in saves. Only current achievements count
	# towards the "unlock N" target.
	var unlocked := unlocked_map()
	var count := 0
	for a: Dictionary in defs():
		if unlocked.has(a["id"]):
			count += 1
	return count


static func best_hub_level() -> int:
	var best: int = int(GameState.world.get("hub_level", 1))
	for k: Variant in GameState.districts:
		var d: Variant = GameState.districts[k]
		if d is Dictionary:
			best = maxi(best, int((d as Dictionary).get("hub_level", 1)))
	return best


## The curiosities a "curiosities" condition counts, on whichever planet Lumi found them (as the Codex
## page and the Museum do): "" all of them, "wild" the wilderness ones, or a planet's own.
static func curiosities(key: String) -> Array[String]:
	if key != "wild":
		return Museum.egg_ids(key)
	var out: Array[String] = []
	for e: Dictionary in Codex.egg_defs():
		if str(e.get("where", "")) == "wild":
			out.append(str(e["id"]))
	return out


## The animals photographed on any planet (fauna.gd record_photo puts each picture in the Collection).
static func _animal_pictures() -> int:
	var v: Variant = GameState.flags.get("trinkets")
	return (v as Array).filter(func(id: Variant) -> bool: return str(id).begins_with("pic_")).size() if v is Array else 0


## Current value of an achievement condition (compare with cond.target).
static func value_of(cond: Dictionary) -> float:
	var key: String = str(cond.get("key", ""))
	# The land and the Bloom of each planet are counted in its own world, all under the same names.
	if cond.has("on") and not is_on(str(cond["on"])):
		return 0.0
	# A chapter an older save has passed by is filled in as done (tidewell/song_run.gd _skip), so that the
	# card goes on. Only who played it has its notebook.
	if cond.has("with") and not GameState.flags.has(str(cond["with"])):
		return 0.0
	match str(cond.get("type", "")):
		"stat":
			var v: Variant = GameState.stats.get(key, 0.0)
			# Older crews could fly straight back before the first landing
			# reached the slot. A named arrival memo proves a touchdown.
			var count: float = float(v) if (v is float or v is int) else 0.0
			if key == "planets_landed" and count < 1.0:
				var beats: Array = CradleMode.profile.get("homeward", {}).get("beats", [])
				for k: int in range(1, Homeward.planets().size()):
					if "%s_arrive" % Homeward.planet_def(k)["id"] in beats:
						return 1.0
			# [o099] Curiosities: the page counts flags.eggs_found; never read the stat lower than that.
			if key == "eggs_found":
				count = maxf(count, float(EasterEggs.found_count()))
			return count
		"junk_kg":
			return Codex.junk_kg(key if key != "" else "*")
		"cubes_earned":
			return BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
		"flag":
			return 1.0 if GameState.flags.get(key, false) else 0.0
		"research":
			return float(Research.finished_count())  # [v10pace] projects the player finished: not grants or story plans
		"research_id":
			return 1.0 if Research.has(key) else 0.0
		"codex":
			return float(Codex.count(key if key != "" else "*"))
		"hub_level":
			return float(best_hub_level())
		"currency":
			return GameState.get_currency(key).to_float()
		"achievements":
			return float(unlocked_count())
		"list":
			var lv: Variant = GameState.flags.get(key, [])
			var n: float = float((lv as Array).size()) if lv is Array else 0.0
			# The list is one world's, and each planet has one kind of ground: count the planets reached.
			if key == "biomes_visited":
				n = maxf(n, float(GameState.stats.get("planets_visited", 1.0)) - 1.0)
			# Animals too are listed world by world; their Codex pages and pictures travel with Lumi.
			elif key == "fauna_seen":
				n = maxf(n, float(Codex.count("animals")))
			elif key == "fauna_photos":
				n = maxf(n, float(_animal_pictures()))
			return n
		"bases":  # awake on this planet, the first one included; every planet numbers its bases the same way
			return 1.0 + float(HubPlan.woken_count(key)) if is_on(key) else 0.0
		"curiosities":
			return float(curiosities(key).filter(Codex.kept_curiosity).size())
	return 0.0


## Work every world's save counts from zero, although the player does it all in one journey. A stat
## that is not here is kept for the journey already (finds, flights, planets) or asked of one place.
const JOURNEY_STATS: Array[String] = ["hexes_cleaned", "hexes_restored", "cubes_made", "pure_cubes",
	"perfect_cubes", "lumpy_cubes", "upgrades_bought", "robots_built", "plants_planted", "plants_bloomed", "distance_m",
	"time_played", "parts_found", "air_filtered", "hubs_woken", "lumi_levels", "glim_scans", "cat_metres",
	"decor_placed", "junk_removed", "cubes_earned_total"]


## value_of() for the whole journey: "Press 1,000 bales" goes on from the last planet's count after a
## flight. The other worlds' counts are in their profile records (persist_save), each one once.
static func journey_value(cond: Dictionary) -> float:
	var value := value_of(cond)
	var key: String = str(cond.get("key", ""))
	match str(cond.get("type", "")):
		"stat":
			if key in JOURNEY_STATS:
				for c: Dictionary in _other_worlds():
					value += float(c.get(key, 0.0))
		"junk_kg":
			for c: Dictionary in _other_worlds():
				value += Codex.kg_of(c.get("junk_removed", {}), key if key != "" else "*")
		"cubes_earned":
			for c: Dictionary in _other_worlds():
				value += BigNum.from_serialized(c.get("cubes_earned_total", [0.0, 0])).to_float()
		"list":  # the Codex page and the picture of a species travel with Lumi
			if key == "fauna_seen":
				value = maxf(value, float(Codex.count("animals")))
			elif key == "fauna_photos":
				value = maxf(value, float(Collection.found_list().filter(func(id: Variant) -> bool: return str(id).begins_with("pic_")).size()))
	return value


static func _other_worlds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if CradleMode.profile.is_empty():
		return out  # Steam asks as it starts, before the profile is read (CradleMode.boot)
	for i: int in CradleMode.worlds().size():
		var w: Dictionary = CradleMode.worlds()[i]
		# A profile from before the counts were kept has the few numbers of CradleMode.world_summary.
		var c: Variant = w.get("counts", w.get("stats"))
		if i != CradleMode.current_index() and c is Dictionary:
			out.append(c)
	return out


static func progress(id: String) -> float:
	var a: Dictionary = def(id)
	if a.is_empty():
		return 0.0
	if is_unlocked(id):
		return 1.0
	var c: Dictionary = a.get("cond", {})
	return clampf(journey_value(c) / maxf(float(c.get("target", 1.0)), 0.0001), 0.0, 1.0)


static func met(a: Dictionary) -> bool:
	var c: Dictionary = a.get("cond", {})
	return journey_value(c) >= float(c.get("target", 1.0)) - 0.000001


static func _award(a: Dictionary, stamp: float) -> bool:
	if a.is_empty() or is_unlocked(a["id"]) or not met(a):
		return false
	unlocked_map()[a["id"]] = minf(stamp, _earned_by(a))
	EventBus.achievement_unlocked.emit(a["id"])
	return true


## [o181] A lower tier back-filled after a higher one (an older save, a tier added later) was
## earned no later than that tier: keep the history in tier order. INF when there is none.
static func _earned_by(a: Dictionary) -> float:
	var c: Dictionary = a.get("cond", {})
	var best: float = INF
	var um: Dictionary = unlocked_map()
	for b: Dictionary in defs():
		var bc: Dictionary = b.get("cond", {})
		var s: Variant = um.get(b["id"])
		if (s is float or s is int) and str(bc.get("type", "")) == str(c.get("type", "")) and str(bc.get("key", "")) == str(c.get("key", "")) \
				and float(bc.get("target", 1.0)) > float(c.get("target", 1.0)):
			best = minf(best, float(s))
	return best


## Commit this one unlock with the touchdown save. An immediate return
## can archive the achievement before either the next poll or WREN's cue.
func record_landing() -> void:
	if Homeward.current_planet() <= 0:
		return
	GameState.inc_stat("planets_landed")
	_award(def("home_landed"), Time.get_unix_time_from_system())


## Unlocks every achievement whose condition is now met. Returns the new ids.
static func check_all(now_unix: float = -1.0) -> Array[String]:
	var out: Array[String] = []
	var t: float = Time.get_unix_time_from_system() if now_unix < 0.0 else now_unix
	# Two passes so the "unlock N achievements" meta achievement can trigger in the same check.
	for _pass: int in 2:
		for a: Dictionary in shown_defs():  # nobody is told of one the Codex doesn't list
			if _award(a, t):
				out.append(a["id"])
	return out


# --- Live node -------------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("persist")
	EventBus.achievement_unlocked.connect(_on_unlocked)
	EventBus.hex_restored.connect(_on_hex_restored)  # [v9a] a method: a lambda using no member outlived the node (one more per world load)
	EventBus.research_completed.connect(func(_id: String) -> void: _t = 1.0)
	EventBus.hex_cleaned.connect(func(_h: int, _p: Vector3, _b: BigNum) -> void: _t = maxf(_t, 0.7))
	Designs.dev_hooks(world)  # [skins] --design / --designs-all / --design-unlock
	LumiStyle.dev_hooks(world)  # [style] --lumi-random / --lumi-set / --lumi-builder


## Called before every save: this world's counts go into its profile record, where the achievements
## read them from another planet (journey_value). The profile is written with the save.
func persist_save() -> void:
	var w := CradleMode.current_world()
	if int(w.get("slot", -1)) != SaveManager.slot:
		return
	var counts: Dictionary = {}
	for key: String in JOURNEY_STATS:
		if GameState.stats.has(key):
			counts[key] = GameState.stats[key]
	w["counts"] = counts.duplicate(true)


func _on_unlocked(id: String) -> void:
	if not (id in _heard):
		_heard.append(id)


func _on_hex_restored(_h: int) -> void:
	GameState.inc_stat("hexes_restored")


## The coil briefing, launch and emergency descent can all start within
## 30 seconds. Record the find immediately, but leave the radio to WREN.
func _codex_lesson(found: Array[String]) -> String:
	var delayed: bool = GameState.flags.get("codex_lesson_pending", false)
	var lesson := Codex.introduce(found) if not found.is_empty() else ""
	if lesson != "":
		GameState.flags["codex_lesson_pending"] = true
		found.clear()
	elif not delayed:
		return ""
	var key := str(GameState.flags.get("codex_lesson", ""))
	if key != "":
		var ob := world.get("objectives") as Objectives if world else null
		if ob and (ob.guide_off() or ob.current().get("id") in ["shuttle", "hub_fly_3"]):
			return ""
		# The landing report has two lines with a pause in between.
		if GameState.flags.has("wren_gantry"):
			return ""
		# Also on the first try while a film holds the bar: the film can end in a
		# scene change (an interplanet climb-out) that drops the held line with its bar.
		var bar := Subtitles.current
		if (delayed or Subtitles.film_holds_toasts) and is_instance_valid(bar) and not bar.story_toast_ready():
			return ""
	GameState.flags.erase("codex_lesson_pending")
	return Codex.lesson_text(Codex.entry(key)) if delayed and key != "" else lesson


func _process(delta: float) -> void:
	if Loader.active:  # [O111] the 1 s check starts with the world, not with a loading screen of any length
		_t = 0.0
		return
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	var found: Array[String] = Codex.scan(world)
	check_all()
	var got: Array[String] = _heard.duplicate()
	_heard.clear()
	Designs.check_unlocks(_first)  # [skins] Lumi's unlockable designs (quiet on the first check after loading)
	if not _first and (not found.is_empty() or GameState.flags.get("codex_lesson_pending", false)):
		var lesson := _codex_lesson(found)
		if lesson != "":
			JunoHub.ask("codex")
			EventBus.toast.emit(lesson, "story")
	if _first:
		_first = false
		if got.size() > 3:
			EventBus.toast.emit(tr("%d achievements unlocked. See them in the Codex ({open_juno}).") % got.size(), "story")
			Audio.play("chime", 1.0, -4.0)
			got.clear()
		if found.size() > 3:
			found.clear()
	for id: String in got:
		var a: Dictionary = def(id)
		var line: String = tr("Achievement: %s. %s") % [tr(str(a.get("name", id))), tr(str(a.get("desc", "")))]
		EventBus.toast.emit(line, "story")
		if not Subtitles.cut(line, "story"):  # [calm] the line is cut (v4calm): a chime for nothing on screen was noise
			Audio.play("chime", 1.0, -2.0)
	if SignalTower.tier() == 0 and not DevHooks.has("codex-toasts"):
		found.clear()  # [v3clear] owner item 41: no Codex chatter in the first minutes (the entries are still logged)
	if found.size() > 2:
		EventBus.toast.emit(tr("Codex: %d new entries.") % found.size(), "info")
	else:
		for k: String in found:
			EventBus.toast.emit(tr("Codex entry: %s") % tr(str(Codex.entry(k).get("name", k))), "reward")  # [v4calm] cut
