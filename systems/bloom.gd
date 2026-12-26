class_name Bloom
extends Node
## Post-game (M11): planet-scale "Verdance Bloom" milestones and the endless Seed Ark loop
## (data/bloom.json). Pure helpers are static (tests use them); the live node (added by the
## slice) keeps this district's summary fresh, checks milestones, plays the Cradle finale once
## and counts Seed Ark waves. Nothing ever resets: the loop only adds.
## State: flags.bloom_done (Array of ids), flags.bloom_<id> (for achievements),
## flags.seed_ark {wave, start}, flags.bloom_finale_seen, flags.biomes_visited,
## world.bloom_summary {thriving, land} per district, stats.ark_waves.

const PATH: String = "res://data/bloom.json"
const CHECK_S: float = 2.0

static var _cfg: Dictionary = {}

var world: Node
var _t: float = 0.0
var _wave_notice := false
var _finale_pending: bool = false
# The globe (_bases_in_bloom). This node is new with every world, so these start over with it.
var _in_bloom: Dictionary = {}  # base index -> true
var _thriving_seen: int = -1  # Thriving hexes when the bases were last due
var _bases_due: int = 0  # bases still to look at since that count changed
var _base_turn: int = 0


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func milestones() -> Array:
	return cfg().get("milestones", [])


static func done_list() -> Array:
	var v: Variant = GameState.flags.get("bloom_done")
	if not (v is Array):
		v = []
		GameState.flags["bloom_done"] = v
	return v


static func is_done(id: String) -> bool:
	return id in done_list()


# --- Measuring the planet (pure) ------------------------------------------------------

## Thriving and land hex counts for a saved district dict: its live summary if it has one,
## else the level bytes (land unknown, so the configured default).
static func district_summary(d: Dictionary) -> Vector2i:
	var s: Variant = d.get("bloom_summary")
	if s is Dictionary:
		return Vector2i(int((s as Dictionary).get("thriving", 0)), maxi(1, int((s as Dictionary).get("land", 1))))
	var hl: Variant = d.get("hex_levels")
	var thriving: int = 0
	if hl is Dictionary and (hl as Dictionary).has("levels"):
		for v: int in Marshalls.base64_to_raw(str((hl as Dictionary)["levels"])):
			if v >= HexLevels.MAX_LEVEL:
				thriving += 1
	return Vector2i(thriving, int(cfg().get("default_land_hexes", 230)))


static func is_thriving_district(sum: Vector2i, ratio: float = -1.0) -> bool:
	var r: float = float(cfg().get("thriving_district_ratio", 0.6)) if ratio < 0.0 else ratio
	return sum.y > 0 and sum.x >= int(ceil(r * sum.y))


## {thriving_hexes, thriving_districts, planet_pct} from per-district summaries and a planet fraction.
static func measure(summaries: Array[Vector2i], planet_fraction: float) -> Dictionary:
	var hexes: int = 0
	var districts: int = 0
	for s: Vector2i in summaries:
		hexes += s.x
		if is_thriving_district(s):
			districts += 1
	return {"thriving_hexes": hexes, "thriving_districts": districts, "planet_pct": planet_fraction * 100.0}


static func cond_met(c: Dictionary, m: Dictionary) -> bool:
	return float(m.get(str(c.get("type", "")), 0.0)) >= float(c.get("target", 1.0)) - 0.000001


static func milestone_met(ms: Dictionary, m: Dictionary) -> bool:
	for c: Dictionary in ms.get("any", []):
		if cond_met(c, m):
			return true
	return false


## Best progress 0..1 toward a milestone (its closest condition).
static func progress(ms: Dictionary, m: Dictionary) -> float:
	var best: float = 0.0
	for c: Dictionary in ms.get("any", []):
		best = maxf(best, clampf(float(m.get(str(c.get("type", "")), 0.0)) / maxf(float(c.get("target", 1.0)), 0.0001), 0.0, 1.0))
	return best


## Marks every newly met milestone done and pays it. Returns the new ids (in data order).
## held_finale: [qa] a milestone that plays the finale waits (Homeward.finale_closed).
static func check(m: Dictionary, held_finale: bool = false) -> Array[String]:
	reconcile()
	var out: Array[String] = []
	for ms: Dictionary in milestones():
		var id: String = str(ms["id"])
		if is_done(id) or not milestone_met(ms, m) or (held_finale and bool(ms.get("finale", false))):
			continue
		if bool(ms.get("finale", false)) and Homeward.ends_here():
			continue  # [end] where the game ends this one IS the ending: end_bloom marks it after the finale
		done_list().append(id)
		GameState.flags["bloom_" + id] = true
		_pay(ms.get("reward", {}), 1.0)
		out.append(id)
	return out


## [o181] The two records of a milestone agree: bloom_done pays, flags.bloom_<id> is the
## achievement. A save holding one without the other gets the missing one, never a second payment.
## [o184] Where the game ends, the ending film (story/verdance_ending.gd) is the finale: once it has
## been seen the finale milestone, its reward and the full Bloom Core follow, as after BloomFinale.
static func reconcile() -> void:
	for ms: Dictionary in milestones():
		var id: String = str(ms["id"])
		if is_done(id):
			GameState.flags["bloom_" + id] = true
		elif GameState.flags.get("bloom_" + id, false):
			done_list().append(id)
	if Homeward.ends_here() and VerdanceEnding.seen():
		end_bloom()


static func _pay(reward: Dictionary, mult: float) -> String:
	var bits: Array[String] = []
	for k: String in reward:
		var amt: float = round(float(reward[k]) * mult)
		if k == Currencies.CUBES:
			GameState.award_scaled_cubes(amt)  # [opus O159] a milestone gift, not production
		else:
			GameState.add_currency(k, BigNum.from_float(amt))
		bits.append(L10nFmt.amount(k, amt, true))  # [i18n2]
	return "  ".join(bits)


## [end] The finale has played where the game ends (story/bloom_finale.gd): the finale milestone is
## done and paid, quietly (the end card follows; no toast), and the Bloom Core is full. Every core
## beat counts as played: none of them (the memory, the ark as a far star) may come after the ark.
static func end_bloom() -> void:
	for ms: Dictionary in milestones():
		var id: String = str(ms["id"])
		if bool(ms.get("finale", false)) and not is_done(id):
			done_list().append(id)
			GameState.flags["bloom_" + id] = true
			_pay(ms.get("reward", {}), 1.0)
	for b: int in CoreCharge.BEATS:
		if not (b in CoreCharge.beats_done()):
			CoreCharge.beats_done().append(b)
	GameState.flags["core_charge"] = 1.0


# --- Seed Ark (endless, cozy) ---------------------------------------------------------

static func ark_unlocked() -> bool:
	if Homeward.ends_here():  # [end] the Seed Ark counts planted blooms for other worlds: not in a one-planet game
		return false
	return is_done(str(cfg().get("seed_ark", {}).get("unlock", "verdance_bloom")))


static func ark_state() -> Dictionary:
	var v: Variant = GameState.flags.get("seed_ark")
	if not (v is Dictionary):
		v = {"wave": 0, "start": float(GameState.stats.get("plants_bloomed", 0.0))}
		GameState.flags["seed_ark"] = v
	(v as Dictionary)["wave"] = int((v as Dictionary).get("wave", 0))  # [beat] JSON brings it back as a float
	return v


static func ark_target(wave: int) -> int:
	var a: Dictionary = cfg().get("seed_ark", {})
	return int(round(float(a.get("base", 120)) * pow(float(a.get("growth", 1.5)), wave)))


static func ark_progress() -> int:
	return maxi(0, int(float(GameState.stats.get("plants_bloomed", 0.0)) - float(ark_state().get("start", 0.0))))


## Completes as many waves as the blooms cover. Returns how many finished (rewards paid).
static func ark_step() -> int:
	if not ark_unlocked():
		return 0
	var st: Dictionary = ark_state()
	var n: int = 0
	while ark_progress() >= ark_target(int(st["wave"])) and n < 20:
		var w: int = int(st["wave"])
		st["start"] = float(st["start"]) + ark_target(w)
		st["wave"] = w + 1
		var a: Dictionary = cfg().get("seed_ark", {})
		_pay(a.get("reward", {}), pow(float(a.get("reward_growth", 1.35)), w))
		GameState.inc_stat("ark_waves")
		n += 1
	return n


## One short line for the hologram ("" until the Seed Ark opens).
static func globe_line() -> String:
	if not ark_unlocked():
		var next: Dictionary = {}
		var held: bool = Homeward.finale_closed()  # [qa] the held finale milestone is no "next" (check)
		for ms: Dictionary in milestones():
			if not is_done(str(ms["id"])) and not (held and bool(ms.get("finale", false))):
				next = ms
				break
		if done_list().is_empty() or next.is_empty():
			return ""
		return TranslationServer.translate("Verdance Bloom %d / %d  ·  next: %s") % [done_list().size(), milestones().size(), TranslationServer.translate(str(next.get("name", "")))]
	var w: int = int(ark_state()["wave"])
	return TranslationServer.translate("Seed Ark wave %d  ·  %d / %d blooms planet-wide") % [w + 1, mini(ark_progress(), ark_target(w)), ark_target(w)]


# --- Live node -----------------------------------------------------------------------

func _ready() -> void:
	add_to_group("persist")
	# [beat] A method connection is dropped with this node (the slice's old one-shot lambda was not,
	# and fired into freed districts after rocket trips).
	EventBus.cradle_district_complete.connect(_on_cradle_complete)
	_visit_biome.call_deferred()
	# [beat] The Verdance Bloom is done but the finale never finished (quit mid-cinematic, or an
	# older save): play it again at the next quiet moment.
	# [end] Where the game ends the director offers the finale again itself, with Lumi at home.
	if is_done("verdance_bloom") and not GameState.flags.get("bloom_finale_seen", false) and not Homeward.ends_here():
		_finale_pending = true
	if DevHooks.has("credits"):  # [beat] --credits[=S]: roll the end credits S seconds in
		get_tree().create_timer(DevHooks.get_f("credits", 3.0)).timeout.connect(func() -> void: CreditsRoll.play(world))
	if DevHooks.has("bloom-finale"):
		play_finale.bind(true).call_deferred()


func persist_save() -> void:
	_store_summary()


func _visit_biome() -> void:
	if world == null or world.get("field") == null:
		return
	var b: String = str(world.field.biome)
	if b == "":
		return
	var seen: Array = GameState.flags.get("biomes_visited", [])
	if b in seen:
		return
	seen.append(b)
	GameState.flags["biomes_visited"] = seen
	# The planet's ground cover also runs under its buildings. Keep the
	# discovery, but leave the greeting at a named landing yard to WREN.
	var k := Homeward.current_planet()
	if k > 0 and not StoryArc.arrive_lines(k).is_empty():
		return
	var nm: String = tr(str(Economy.biome_set(b).get("name", b.capitalize())))
	EventBus.toast.emit(tr("Wilderness: %s.") % nm, "story")
	var speaker := world.get("wren") as Wren
	if speaker:
		SceneCue.after(speaker, 4.0, speaker.say.bind("biome_arrival", 1.0, true), world)


func _store_summary() -> void:
	if world == null or world.get("hex_levels") == null:
		return
	var hl: HexLevels = world.hex_levels
	GameState.world["bloom_summary"] = {"thriving": hl.count_at_least(HexLevels.MAX_LEVEL), "land": hl.levels.size()}


## Bases with enough of their own land Thriving. The globe's HexLevels only know the hexes that
## were cleaned, wherever they lie: a share of those was "60% of the land round one base" after the
## first dozen hexes. Each base is measured over its region, as its clean % is (trash included).
## A region is about 1,000 hexes and this runs every 1.5-2 s: one base a call, in turn, and none once
## all had their turn since the last hex turned Thriving. total: the Thriving hexes of the planet.
func _bases_in_bloom(sm: SiteManager, hl: HexLevels, total: int) -> int:
	if total != _thriving_seen:
		_thriving_seen = total
		_bases_due = sm.regions.size()
	while _bases_due > 0:
		var i: int = _base_turn % sm.regions.size()
		_base_turn += 1
		_bases_due -= 1
		if _in_bloom.has(i):
			continue  # levels never drop
		var thriving: int = 0
		for c: int in sm.regions[i]:
			if int(hl.levels.get(c, 0)) >= HexLevels.MAX_LEVEL:
				thriving += 1
		if thriving > 0 and is_thriving_district(Vector2i(thriving, sm.region_counts(i).y)):
			_in_bloom[i] = true
		break
	return _in_bloom.size()


## Live measurement over every district (this one live, the others from their saves).
func measure_now() -> Dictionary:
	_store_summary()
	var sums: Array[Vector2i] = []
	var seen_current: bool = false
	for k: Variant in GameState.districts:
		var d: Variant = GameState.world if int(k) == GameState.current_hub else GameState.districts[k]
		if int(k) == GameState.current_hub:
			seen_current = true
		if d is Dictionary:
			sums.append(district_summary(d))
	if not seen_current:
		sums.append(district_summary(GameState.world))
	var frac: float = world.planet.restored_fraction() if world and world.get("planet") != null else 0.0
	var m: Dictionary = measure(sums, frac)
	var orbit := OrbitSites.of(world)
	if orbit and orbit.sm and world.get("hex_levels") is HexLevels:
		m["thriving_districts"] = _bases_in_bloom(orbit.sm, world.hex_levels, int(GameState.world["bloom_summary"]["thriving"]))  # counted by _store_summary above
	# [beat] The true ending runs through the Cradle Returns frontier (data/bloom.json).
	m["cradle_returned"] = 1.0 if GameState.flags.get("cradle_returned", false) else 0.0
	if world and world.get("planet") != null:
		m["campaign"] = CoreCharge.campaign_progress((world.planet as PlanetData).frontier_hubs)
	return m


func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_S:
		return
	_t = 0.0
	if _finale_pending:
		play_finale()
	var got: Array[String] = check(measure_now(), Homeward.finale_closed())
	for id: String in got:
		_celebrate(id)
	_report_waves()


const ARK_TELL_EVERY: int = 5


## The crew keeps planting during the Cradle's answer. Pay every wave
## now, but let the broadcast finish before announcing the latest total.
func _report_waves() -> void:
	var waves := ark_step()
	if _finale_pending or CradleAnswers.playing:
		_wave_notice = _wave_notice or waves > 0
		return
	if waves == 0 and not _wave_notice:
		return
	_wave_notice = false
	var st: Dictionary = ark_state()
	var w: int = int(st["wave"])
	# The first wave explains itself; after that one in ARK_TELL_EVERY speaks. A big crew plants a wave
	# every few minutes, and the map keeps the count.
	var told: int = int(st.get("told", 0))
	if told > 0 and w - told < ARK_TELL_EVERY:
		return
	st["told"] = w
	if told == 0:
		EventBus.toast.emit(tr("Seed Ark wave %d planted. When enough flowers bloom, the Cradle sends down more seeds and a gift. The map ({open_globe}) counts the next wave.") % w, "story")
		Audio.play("fanfare", 1.1, -8.0)
		return
	EventBus.toast.emit(_named_here(tr("Seed Ark wave %d planted across Verdance. The Cradle drops a gift. Next wave: %d blooms.")) % [w, ark_target(w)], "story")
	Audio.play("fanfare", 1.1, -8.0)
	if world and world.get("wren") != null:
		world.wren.say("ark_wave", 1.0, true)


## The milestones and the Seed Ark run on every planet, and their texts name Verdance. The names of
## the planets are the same word in every language, so Lumi reads the one he stands on.
static func _named_here(text: String) -> String:
	return text.replace(TranslationServer.translate("Verdance"), TranslationServer.translate(PlanetCfg.name_of(PlanetCfg.current_or())))


func _celebrate(id: String) -> void:
	var ms: Dictionary = {}
	for m: Dictionary in milestones():
		if str(m["id"]) == id:
			ms = m
	var finale := bool(ms.get("finale", false))
	var title := _named_here(tr(str(ms.get("name", id))))
	var reward := _reward_text(ms.get("reward", {}))
	if finale:
		# The answer tells us why the ship must stay in orbit. Give the
		# reward a single line and let the film have the radio and music.
		EventBus.toast.emit(title + "  ·  " + reward, "story")
	else:
		var planet := PlanetCfg.current_or()
		var detail := _named_here(tr(str(ms.get("desc", ""))))
		var label := tr("Verdance Bloom: %s. %s") % [title, detail]
		if planet != "verdance":
			label = tr(PlanetCfg.name_of(planet)) + "  ·  " + title + "  ·  " + detail
		EventBus.toast.emit(label + "\n" + reward, "story")
		Audio.play("fanfare", 0.9, -4.0)
	if world and world.get("patch") != null:
		var bp: Vector3 = (world.patch as Node3D).global_position
		Vfx.burst("big_sparkle", bp + OrbitUp.up(bp) * 1.5, Color(0.8, 1.0, 0.6))  # [orbB] local up
	if not finale and world and world.get("wren") != null:
		world.wren.say("bloom_milestone", 1.0, true)
	if finale and not Homeward.ends_here():
		play_finale()


static func _reward_text(r: Dictionary) -> String:
	var bits: Array[String] = []
	for k: String in r:
		bits.append(L10nFmt.amount(k, float(r[k]), true))  # [i18n2]
	return "  ".join(bits)


func _on_cradle_complete(_hub: int) -> void:
	if not Homeward.ends_here():  # [end] the ending has its own trigger (systems/homeward_director.gd)
		play_finale()


## The Cradle answers (once). Waits for a quiet moment if a menu or another scene is busy.
func play_finale(force: bool = false) -> void:
	if GameState.flags.get("bloom_finale_seen", false) and not force:
		_finale_pending = false
		return
	if BloomFinale.playing:
		_finale_pending = false
		return
	# One planet (the next is closed): the ending is the one film at the home base
	# (story/verdance_ending.gd, started by HomewardDirector.ending_tick). This finale is not played
	# there, whatever asks for it (an old save that holds the Verdance Bloom milestone).
	if Homeward.ends_here() and not force:
		_finale_pending = false
		return
	if world == null or (world.has_method("any_modal_open") and world.any_modal_open()) or world.get("launching") == true or _busy_story():
		_finale_pending = not Homeward.ends_here()  # [end] there the director asks again once Lumi is home and it is quiet
		return
	_finale_pending = false
	if Homeward.redirect_finale(world, force):  # [home] before the home launch: "The Cradle Answers"
		return
	# [beat] bloom_finale_seen is set when the cinematic ends (BloomFinale), so quitting halfway
	# replays it on the next load instead of losing the ending.
	var f := BloomFinale.new()
	f.world = world
	world.add_child(f)
	f.play()


## [beat] Another cinematic owns the screen (intro, first seed, a Bloom Core beat).
func _busy_story() -> bool:
	# Crews keep cleaning during local flights. Leave the camera and HUD
	# with the shuttle until touchdown, then retry the earned transmission.
	var hud := world.get("hud") as HUD
	if SaveManager.in_flight() or (hud and hud.all_held()):
		return true
	var orb := world.get("orbit") as SliceOrbit
	if orb != null and orb.overlay_open():
		return true  # the map or the rocket's list: a film begun under the map kept its camera at the end
	return StoryScene.busy(world) or StoryScene.juno_open(world)
