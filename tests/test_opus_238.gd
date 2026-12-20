extends GutTest
## O238 (docs/opus/O238.md): bounded randomized campaign action traces with
## shrinkable failing seeds.
##
## A trace is a plain list of [op, arg] pairs generated from a seed. Every op is
## interpreted against the live state (indices are taken modulo what is legal),
## so any sub-list is itself a valid trace: that is what lets a ddmin shrinker
## cut a failing trace down to a minimal replayable one.
##
## Ops drive real production calls on real compressed files in a private dev
## save folder (fixture pattern from tests/test_campaign_parts.gd and O029):
##   EARN a      GameState.add_currency (fixture income: crews / sales)
##   SPEND a     GameState.spend of a share of Parts (a kept purchase)
##   CLEAN a     raise this planet's physical share (Homeward.hud_override, the
##               HUD %), then what HomewardDirector.record_survey does minus UI
##               (Homeward.store_current, exit beat when StoryArc.leave_open)
##   SAVE        SaveManager.save_game (autosave / arrival checkpoint)
##   FLY a       a-th destination that SystemMap.launch_blocker allows; pad save
##               then Homeward.travel_to_planet (OrbitSites._begin_launch order)
##   BUY         Homeward.buy_drive with persist (the real _pay_drive token path)
##   CRASH       process restart, CradleMode.read_continue_save, load_game
##   TORN        world file published, the profile write after it lost
##   PICK a      restart, title world picker CradleMode.select_world
##   TORNBUY a   drive purchase cut: a=0 after the world write (profile holds
##               only the pending token), a=1 before it (world never paid);
##               followed by a restart and Continue
## An independent model predicts after every step: the Parts wallet (the one
## profile-wide balance), this planet's money, the physical share, the drive
## tier and each one-time arrival kit (O029's ledger), plus campaign invariants
## from the profile: stored %, tools, relics and exit beats never drop, picks
## equal restored later planets, one world record per planet, every world
## record was reached by a legal launch. At the end a greedy finisher (real
## calls, no crashes) must still build Mk VII standing on Verdance (liveness).
##
## Known base defect re-found here: O029 F2 (title picker after a cut first
## landing uses a stale Parts wallet). Its signature is "parts". The O029 fix is
## not on 6762a034, so the campaign run classifies it; docs/opus/O238.md.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const MARK := "o238_marker"
const SHARE := "o238_share"

enum { EARN, SPEND, CLEAN, SAVE, FLY, BUY, CRASH, TORN, PICK, TORNBUY }
const NAMES := ["earn", "spend", "clean", "save", "fly", "buy", "crash", "torn", "pick", "tornbuy"]
## Op weights for the generator (sum is normalised).
const WEIGHTS := [16.0, 4.0, 16.0, 9.0, 18.0, 10.0, 7.0, 6.0, 6.0, 4.0]
const ARGS := [4, 8, 9, 1, 5, 1, 1, 1, 5, 2]  # arg range per op
const EARN_PARTS := [0.0, 90.0, 320.0, 650.0]
const EARN_CUBES := [0.0, 300000.0, 900000.0, 1500000.0]
const LEVELS := [0.15, 0.25, 0.5, 0.68, 0.75, 0.8, 0.9, 0.97, 1.0]

var _state: Dictionary
var _previous: Array

# --- model (independent ledger) ---
var m_cur: int = 0
var m_marker: int = 0
var m_next_marker: int = 1
var m_cubes: float = 0.0
var m_parts: float = 0.0
var m_share: float = 0.0
var m_disk_parts: float = 0.0
var m_saved: Dictionary = {}  # planet -> {marker, cubes, share}
var m_kits: Dictionary = {}  # planet -> kit applications counted by the model
var m_drive: int = 0
var m_legal: Dictionary = {0: true}  # planets reached by a launch the map allowed
# --- progress high-water marks read back from the profile ---
var h_pct: Dictionary = {}
var h_sets: Dictionary = {}
var stats: Dictionary = {}
var deep := OS.get_environment("O238_DEEP") == "1"  # bias toward late campaign
var plant_no_ochre_kit := false  # shrinker teeth test only


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_238_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []


func after_each() -> void:
	SaveManager.finish_write()
	_wipe()
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _wipe() -> void:
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)


func _relaunch() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()
	Homeward.hud_override = 0.0


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## The physical share lives in the world's own save (GameState.orbit), so a
## crash rolls it back with the world, exactly like real cleaned cells.
func _sync_hud() -> void:
	Homeward.hud_override = float(GameState.orbit.get(SHARE, 0.0))


# --- model steps ------------------------------------------------------------------------

func _m_reset() -> void:
	m_cur = 0
	m_marker = 0
	m_cubes = 0.0
	m_parts = 0.0
	m_share = 0.0
	m_disk_parts = 0.0
	m_saved = {}
	m_kits = {}
	m_drive = 0
	m_legal = {0: true}
	h_pct = {}
	h_sets = {}


func _m_enter(k: int) -> void:
	m_cur = k
	if m_saved.has(k):
		m_marker = int(m_saved[k]["marker"])
		m_cubes = float(m_saved[k]["cubes"])
		m_share = float(m_saved[k]["share"])
		m_parts = m_disk_parts
	else:
		var kit := Homeward.arrival_kit(k)
		m_marker = 0
		m_share = 0.0
		m_cubes = float(kit.get("cubes", 0.0))
		m_parts = m_disk_parts + (0.0 if plant_no_ochre_kit and k == 1 else float(kit.get("parts", 0.0)))
		m_kits[k] = int(m_kits.get(k, 0)) + 1


func _m_save() -> void:
	m_disk_parts = m_parts
	m_saved[m_cur] = {"marker": m_marker, "cubes": m_cubes, "share": m_share}


# --- production steps -------------------------------------------------------------------

func _save() -> bool:
	if not SaveManager.save_game(false):
		return false
	_m_save()
	return true


func _survey() -> void:
	var k := Homeward.current_planet()
	if k < 0:
		return
	Homeward.store_current(Homeward.hud_fraction(false))
	var past: bool = k == 0 and not Homeward.first_repair_route() and (Homeward.answered() or (Homeward.drive() >= 5 and not StoryArc.leave_open(0)))
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and (past or StoryArc.leave_open(k)):
		Homeward.mark_beat(StoryArc.exit_beat(k))


func _legal_targets() -> Array[int]:
	var out: Array[int] = []
	for k: int in Homeward.planets().size():
		if SystemMap.launch_blocker(null, k) == "":
			out.append(k)
	return out


## Returns "" or a violation "kind|detail".
func _do(op: int, a: int) -> String:
	match op:
		EARN:
			var p: float = EARN_PARTS[a % EARN_PARTS.size()]
			var c: float = EARN_CUBES[a % EARN_CUBES.size()]
			GameState.add_currency("parts", BigNum.from_float(p))
			GameState.add_currency("cubes", BigNum.from_float(c))
			m_parts += p
			m_cubes += c
			m_marker = m_next_marker
			m_next_marker += 1
			GameState.orbit[MARK] = m_marker
		SPEND:
			var p := floorf(m_parts * float(a % 8 + 1) / 8.0)
			if p > 0.0:
				if not GameState.spend("parts", BigNum.from_float(p)):
					return "action|spend %.0f refused with model %.2f live %.2f" % [p, m_parts, _parts()]
				m_parts -= p
		CLEAN:
			var s := maxf(m_share, float(LEVELS[a % LEVELS.size()]))
			m_share = s
			GameState.orbit[SHARE] = s
			_sync_hud()
			_survey()
		SAVE:
			if not _save():
				return "action|save refused"
		FLY:
			var legal := _legal_targets()
			if legal.is_empty():
				return ""
			var k: int = legal[a % legal.size()]
			if not _save():
				return "action|pad save refused"
			if not Homeward.travel_to_planet(k, null):
				return "fly|legal launch to %d refused by travel_to_planet" % k
			m_legal[k] = true
			stats["flew"] = int(stats.get("flew", 0)) + 1
			stats["max_planet"] = maxi(int(stats.get("max_planet", 0)), k)
			_m_enter(k)
			_sync_hud()
			_survey()  # the arrival survey (record_survey runs on landing)
		BUY:
			var at_home := Homeward.current_planet() == 0
			if Homeward.drive_blocker(at_home) != "":
				return ""
			var nd := Homeward.next_drive()
			var tier := int(nd.get("tier", 0))
			if not Homeward.buy_drive(at_home):
				return "drive|drive_blocker clear but buy_drive refused (tier %d)" % tier
			var cost: Dictionary = nd.get("cost", {})
			m_parts -= float(cost.get("parts", 0.0))
			m_cubes -= float(cost.get("cubes", 0.0))
			m_drive = tier
			stats["bought"] = int(stats.get("bought", 0)) + 1
			stats["mk%d" % tier] = int(stats.get("mk%d" % tier, 0)) + 1
			if not cost.is_empty():
				_m_save()  # _pay_drive's own world checkpoint
		CRASH:
			return _continue()
		TORN:
			var before := SaveManager.read_dict(CradleMode.profile_path())
			if not _save():
				return "action|torn save refused"
			if not SaveManager.write_dict(CradleMode.profile_path(), before):
				return "action|could not tear the profile"
		PICK:
			var ws := CradleMode.worlds()
			var wi := a % ws.size()
			var k := Homeward._planet_of(ws[wi]) if (ws[wi] as Dictionary).has("planet") else (0 if int(ws[wi].get("index", -1)) == 0 else -1)
			_relaunch()
			if not CradleMode.select_world(wi):
				# The picker may refuse; the game stays on the title. Continue instead.
				return _continue()
			if SaveManager.has_save():
				if not SaveManager.load_game():
					return "action|picked world does not load"
			_m_enter(k)
			_sync_hud()
		TORNBUY:
			return _torn_buy(a % 2)
	return ""


func _continue() -> String:
	_relaunch()
	var saved := CradleMode.read_continue_save()
	if saved.is_empty() or not SaveManager.load_game():
		return "continue|no checkpoint to continue"
	var k := Homeward.current_planet()
	if not m_saved.has(k):
		return "continue|landed on %d with no model checkpoint" % k
	m_cur = k
	m_marker = int(m_saved[k]["marker"])
	m_cubes = float(m_saved[k]["cubes"])
	m_share = float(m_saved[k]["share"])
	m_parts = m_disk_parts
	_sync_hud()
	return ""


func _torn_buy(where: int) -> String:
	var at_home := Homeward.current_planet() == 0
	if Homeward.drive_blocker(at_home) != "":
		return ""
	var nd := Homeward.next_drive()
	var cost: Dictionary = nd.get("cost", {})
	if cost.is_empty():
		return ""  # Mk VII has no payment to cut
	var tier := int(nd["tier"])
	# _pay_drive's first write is the whole in-memory profile plus the token
	# (Continue may have moved the pointer in memory only).
	var profile_before := CradleMode.to_dict()
	var wpath := SaveManager.slot_path()
	var world_before := FileAccess.get_file_as_bytes(wpath) if FileAccess.file_exists(wpath) else PackedByteArray()
	if not Homeward.buy_drive(at_home):
		return "drive|drive_blocker clear but buy_drive refused (tier %d)" % tier
	stats["tornbuy_cut"] = int(stats.get("tornbuy_cut", 0)) + 1
	var token: Variant = GameState.flags.get("drive_payment")
	if not (token is String):
		return "drive|no payment token after a paid drive"
	profile_before["pending_drive"] = token
	if not SaveManager.write_dict(CradleMode.profile_path(), profile_before):
		return "action|could not tear the profile"
	if where == 0:
		# Cut after the world checkpoint: the payment is on disk, the tier only as a token.
		m_parts -= float(cost.get("parts", 0.0))
		m_cubes -= float(cost.get("cubes", 0.0))
		m_drive = tier
		_m_save()
	else:
		# Cut before the world checkpoint: the world never paid.
		if world_before.is_empty():
			DirAccess.remove_absolute(wpath)
		else:
			var f := FileAccess.open(wpath, FileAccess.WRITE)
			f.store_buffer(world_before)
			f = null
	return _continue()


# --- oracle -----------------------------------------------------------------------------

func _check() -> Array[String]:
	var bad: Array[String] = []
	var k := Homeward.current_planet()
	if k != m_cur:
		bad.append("planet|on %d, model %d" % [k, m_cur])
	if absf(_parts() - m_parts) > 0.001:
		bad.append("parts|Parts %.2f, model %.2f (model kits %s)" % [_parts(), m_parts, str(m_kits)])
	if absf(_cubes() - m_cubes) > 0.001:
		bad.append("cubes|local money %.2f, model %.2f" % [_cubes(), m_cubes])
	if int(GameState.orbit.get(MARK, 0)) != m_marker:
		bad.append("marker|world marker %s, model %d" % [str(GameState.orbit.get(MARK)), m_marker])
	if absf(float(GameState.orbit.get(SHARE, 0.0)) - m_share) > 1e-9:
		bad.append("share|physical share %s, model %.2f" % [str(GameState.orbit.get(SHARE)), m_share])
	if Homeward.drive() != m_drive:
		bad.append("drive|drive Mk %d, model Mk %d" % [Homeward.drive(), m_drive])
	var per: Dictionary = {}
	for w: Dictionary in CradleMode.worlds():
		var p := Homeward._planet_of(w) if w.has("planet") else (0 if int(w.get("index", -1)) == 0 else -1)
		per[p] = int(per.get(p, 0)) + 1
		if not m_legal.has(p):
			bad.append("legal|world record for planet %d never reached by a legal launch" % p)
	for p: Variant in per:
		if int(per[p]) > 1:
			bad.append("dup|%d world records for planet %s" % [int(per[p]), str(p)])
	# Profile progress never drops (it is written at each survey, before any world checkpoint).
	for q: int in Homeward.planets().size():
		var v := Homeward.stored_pct(q)
		if v + 1e-9 < float(h_pct.get(q, 0.0)):
			bad.append("pct|stored %% of %d fell %.4f -> %.4f" % [q, float(h_pct[q]), v])
		h_pct[q] = maxf(v, float(h_pct.get(q, 0.0)))
	var s := Homeward.state()
	for key: String in ["techs", "relics", "beats"]:
		var have: Array = s.get(key, [])
		for x: String in h_sets.get(key, []):
			if not (x in have):
				bad.append("lost|%s lost %s" % [key, x])
		var seen: Array = (h_sets.get(key, []) as Array).duplicate()
		for x: Variant in have:
			if not (str(x) in seen):
				seen.append(str(x))
		h_sets[key] = seen
		var uniq: Dictionary = {}
		for x: Variant in have:
			if uniq.has(str(x)):
				bad.append("dup|%s holds %s twice" % [key, str(x)])
			uniq[str(x)] = true
	var restored := 0
	for q: int in range(1, Homeward.planets().size()):
		if Homeward.restored(q):
			restored += 1
	if Homeward.picks() != restored:
		bad.append("picks|%d Heirloom picks for %d restored later planets" % [Homeward.picks(), restored])
	for q: Variant in m_kits:
		if int(q) > 0 and Homeward.world_of(int(q)) < 0:
			bad.append("kit|model paid a kit for %s but no world record" % str(q))
	return bad


## Liveness: from the final state, real calls with unbounded fixture income and
## no crashes must still build Mk VII on Verdance.
func _finish() -> String:
	for i: int in 90:
		if Homeward.drive() >= 7 and Homeward.current_planet() == 0:
			return ""
		GameState.add_currency("parts", BigNum.from_float(2000.0))
		GameState.add_currency("cubes", BigNum.from_float(3000000.0))
		GameState.orbit[SHARE] = 1.0
		_sync_hud()
		_survey()
		if Homeward.buy_drive(Homeward.current_planet() == 0):
			continue
		var legal := _legal_targets()
		var pick := -1
		for k: int in legal:
			if Homeward.stored_pct(k) < minf(1.0, Homeward.cap_for(k)) - 1e-9:
				pick = k
				break
		if pick < 0:
			for k: int in legal:
				if Homeward.world_of(k) < 0:
					pick = k
					break
		if pick < 0 and Homeward.current_planet() != 0 and 0 in legal:
			pick = 0
		if pick < 0:
			return "live|stuck on %d: no useful legal launch (legal %s, drive %d, pct %s, blocker '%s')" % [
				Homeward.current_planet(), str(legal), Homeward.drive(), str(Homeward.pct_list()), Homeward.drive_blocker(Homeward.current_planet() == 0)]
		if not SaveManager.save_game(false) or not Homeward.travel_to_planet(pick, null):
			return "live|launch to %d refused" % pick
		GameState.orbit[SHARE] = 1.0
		_sync_hud()
		_survey()
		SaveManager.save_game(false)
	return "live|no Mk VII on Verdance after 90 finisher steps (drive %d on %d)" % [Homeward.drive(), Homeward.current_planet()]


# --- traces -------------------------------------------------------------------------------

func gen(seed_: int, steps: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var total := 0.0
	for w: float in WEIGHTS:
		total += w
	var out: Array = []
	for i: int in steps:
		var r := rng.randf() * total
		var op := 0
		while op < WEIGHTS.size() - 1 and r >= WEIGHTS[op]:
			r -= WEIGHTS[op]
			op += 1
		var arg := rng.randi_range(0, int(ARGS[op]) - 1)
		if deep and op == CLEAN:
			arg = LEVELS.size() - 1  # deep mode: every survey reads 100% (capped by tools)
		out.append([op, arg])
	return out


static func fmt(trace: Array) -> String:
	var bits: PackedStringArray = []
	for st: Array in trace:
		bits.append("%s %d" % [NAMES[int(st[0])], int(st[1])])
	return ", ".join(bits)


## Replays a trace from a new profile. {ok, kind, detail, step}.
func run_trace(trace: Array, finish: bool = true) -> Dictionary:
	_wipe()
	SaveManager.set_profile(1)
	_relaunch()
	_m_reset()
	m_next_marker = 1
	m_marker = m_next_marker
	m_next_marker += 1
	GameState.orbit[MARK] = m_marker
	if not _save():
		return {"ok": false, "kind": "action", "detail": "first save refused", "step": -1}
	_check()
	for i: int in trace.size():
		var st: Array = trace[i]
		var op := int(st[0])
		stats[NAMES[op]] = int(stats.get(NAMES[op], 0)) + 1
		var v := _do(op, int(st[1]))
		var bad: Array[String] = [v] if v != "" else _check()
		if bad.is_empty():
			continue
		var first: String = bad[0]
		return {"ok": false, "kind": first.get_slice("|", 0), "detail": first.get_slice("|", 1), "step": i, "all": bad}
	if finish:
		var why := _finish()
		if why != "":
			return {"ok": false, "kind": why.get_slice("|", 0), "detail": why.get_slice("|", 1), "step": trace.size()}
		stats["finished"] = int(stats.get("finished", 0)) + 1
	return {"ok": true}


func _fails_as(trace: Array, kind: String) -> bool:
	var r := run_trace(trace)
	return not bool(r["ok"]) and str(r["kind"]) == kind


## ddmin over the action list, then each argument pushed toward 0. The
## predicate is "fails with the same invariant kind".
func shrink(trace: Array, kind: String) -> Dictionary:
	var runs := 0
	var cur: Array = trace.duplicate(true)
	var r := run_trace(cur)
	runs += 1
	if not bool(r["ok"]) and int(r["step"]) >= 0 and int(r["step"]) < cur.size():
		cur = cur.slice(0, int(r["step"]) + 1)  # nothing after the first violation matters
	var n := 2
	while cur.size() >= 2:
		var chunk := ceili(float(cur.size()) / n)
		var reduced := false
		var start := 0
		while start < cur.size():
			var cand: Array = cur.slice(0, start) + cur.slice(start + chunk)
			runs += 1
			if _fails_as(cand, kind):
				cur = cand
				n = maxi(n - 1, 2)
				reduced = true
				break
			start += chunk
		if not reduced:
			if n >= cur.size():
				break
			n = mini(n * 2, cur.size())
	for i: int in cur.size():
		for a: int in int(cur[i][1]):
			var cand: Array = cur.duplicate(true)
			cand[i] = [int(cur[i][0]), a]
			runs += 1
			if _fails_as(cand, kind):
				cur = cand
				break
	var fin := run_trace(cur)
	return {"trace": cur, "runs": runs, "result": fin}


func _env_int(name: String, fallback: int) -> int:
	var v := OS.get_environment(name)
	return int(v) if v != "" else fallback


# --- tests --------------------------------------------------------------------------------

func test_an_empty_trace_reaches_the_ending() -> void:
	var r := run_trace([])
	assert_true(bool(r["ok"]), "fresh campaign finishes: %s" % str(r))


func test_the_trace_generator_is_deterministic_and_replay_is_repeatable() -> void:
	assert_eq(fmt(gen(4242, 30)), fmt(gen(4242, 30)))
	assert_ne(fmt(gen(4242, 30)), fmt(gen(4243, 30)))
	var a := run_trace(gen(4242, 30))
	var b := run_trace(gen(4242, 30))
	assert_eq(str(a), str(b), "same seed, same verdict")


## The shrinker has teeth: a planted model fault (the model forgets the Parts
## of the Ochre kit) is found on a long seeded trace and cut to the four
## steps that matter: income, 15% survey, Mk V, the flight.
func test_shrinker_cuts_a_planted_fault_to_its_minimum() -> void:
	plant_no_ochre_kit = true
	var trace := gen(2106, 60)
	var r := run_trace(trace)
	assert_false(bool(r["ok"]), "the planted fault is found")
	assert_eq(str(r.get("kind", "")), "parts")
	var m := shrink(trace, "parts")
	plant_no_ochre_kit = false
	gut.p("[o238] planted fault: %d steps -> %s in %d replays" % [int(r.get("step", 0)) + 1, fmt(m["trace"]), int(m["runs"])])
	assert_eq(fmt(m["trace"]), "earn 3, clean 0, buy 0, fly 0")


func test_random_campaign_traces_keep_every_ledger_and_stay_finishable() -> void:
	var first := _env_int("O238_FIRST", 1000)
	var seeds := _env_int("O238_SEEDS", 40)
	var steps := _env_int("O238_STEPS", 40)
	var max_shrink := _env_int("O238_MAXSHRINK", 3)
	var t0 := Time.get_ticks_msec()
	stats = {}
	var fails: Dictionary = {}  # kind -> [seeds]
	var shrunk := 0
	for s: int in range(first, first + seeds):
		var trace := gen(s, steps)
		var r := run_trace(trace)
		if bool(r["ok"]):
			continue
		var kind := str(r["kind"])
		if not fails.has(kind):
			fails[kind] = []
		(fails[kind] as Array).append(s)
		gut.p("[o238] FAIL seed %d step %d %s: %s" % [s, int(r["step"]), kind, str(r["detail"])])
		if shrunk < max_shrink:
			shrunk += 1
			var keep := stats.duplicate()
			var m := shrink(trace, kind)
			stats = keep
			gut.p("[o238] SHRUNK seed %d %s to %d of %d steps in %d replays: %s => %s" % [
				s, kind, (m["trace"] as Array).size(), int(r["step"]) + 1, int(m["runs"]), fmt(m["trace"]), str(m["result"].get("detail", ""))])
	gut.p("[o238] seeds %d..%d x %d steps in %d ms, ops %s, failing kinds %s" % [first, first + seeds - 1, steps, Time.get_ticks_msec() - t0, str(stats), str(fails)])
	var unknown: Array = []
	for kind: String in fails:
		if kind != "parts":
			unknown.append(kind)
	assert_eq(unknown, [], "no failure outside the known O029 F2 Parts signature: %s" % str(fails))


## Seed 2106 (campaign run 1000..2999 x 60 on base), shrunk from 40 to 9 steps.
## A paid Mk V, a first flight to Ochre cut before its checkpoint, Continue
## (back on Verdance), two saves whose profile write is lost, then the title's
## world picker on Ochre: Ochre lands with 350 Parts, no 400-Part kit. Same
## family as O029 F2 (select_world ignores the newest checkpoint after a cut
## first landing). FAILS on base 6762a034 by design; passes with the O029 diff.
func test_seed_2106_minimal_trace_keeps_the_ochre_kit() -> void:
	var minimal: Array = [[EARN, 3], [CLEAN, 0], [BUY, 0], [FLY, 0], [CRASH, 0], [TORN, 0], [TORN, 0], [PICK, 1], [FLY, 0]]
	var r := run_trace(minimal, false)
	assert_true(bool(r["ok"]), "minimal seed 2106 trace: %s" % str(r))


## Seed 4206 (base, 3000..4499 x 80), shrunk from 77 to 10 steps. A drive
## purchase cut after its world write (recovered correctly from the token),
## Ochre, a first flight to Tidewell cut before its checkpoint, Continue (back
## on Ochre), 90 Parts earned and saved with the profile write lost, then the
## title picks Verdance: the 90 Parts are gone (750, model 840). O029 F2 family
## again (picker skips the newest receipt). FAILS on base by design; passes
## with the O029 diff.
func test_seed_4206_minimal_trace_keeps_parts_saved_on_ochre() -> void:
	var minimal: Array = [[EARN, 3], [CLEAN, 0], [TORNBUY, 0], [FLY, 0], [CLEAN, 0], [FLY, 1], [CRASH, 0], [EARN, 1], [TORN, 0], [PICK, 0]]
	var r := run_trace(minimal, false)
	assert_true(bool(r["ok"]), "minimal seed 4206 trace: %s" % str(r))
