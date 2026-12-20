extends GutTest
## O237 (docs/opus/O237.md): the routing and guide fixes replayed together on old
## chart saves, comparing the actual card sequence a card-following player sees.
##
## Saves: O132's legacy family (tests/test_opus_132.gd on opus/O132-6762a034, _raw and
## _load reused): a frontier world whose exit beat already played (a chart earned under
## the pinned 15% gates) or is still owed, the next world unvisited, legacy (no
## whole_cells) or whole-cell format, loaded through Homeward.sanitize. Thresholds: the
## pinned table of 6762a034 and Codex's local 15/25/35/45 as an in-memory override of
## Homeward.cfg() (shared data untouched, as in O132 and O134).
##
## Player: follows only the card. Each step reads the compact card the way
## Objectives._refresh_route builds it once the local chain is settled
## (Objectives._onward_flight, then Objectives.home_route), the expanded hint
## (StoryArc.route_hint) and launch legality (SystemMap.launch_blocker):
## - "Fly to X" / home_return: fly there (fails the run if launch refuses);
## - a planet_pct card: clean to its target;
## - home_drive_7 on Verdance with Homeward.drive_blocker(true) == "": done;
## - no route card: the local chain is still running, so Lumi cleans 5% more of the
##   current world (up to its cap) and the step is recorded as LOCAL.
## Drives are bought once Homeward.progress_blocker clears (the local chain's drive goal).
## Every survey goes through the real HomewardDirector.record_survey + _pump (exit beats,
## O063's owed exits when that diff is present), with Homeward.hud_override as the share.
##
## Each run's card and hint sequence is written to user://o237/<label>.jsonl
## (label = env O237_LABEL, default "run") for tools/opus/o237/compare.py.

const PINNED: Array[float] = [0.15, 0.15, 0.15, 0.15]
const NEW: Array[float] = [0.15, 0.25, 0.35, 0.45]
const MAX_STEPS := 400

var _keep: Array
var _profile: Dictionary
var _save: Dictionary
var _slot: int
var _pinned_leave: Array = []
var _land: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _out: FileAccess


class StoryBag extends Node:
	var wren: Wren
	var doc_view: Node
	var goals: Goals
	var field: Dictionary
	var objectives: Objectives
	var orbit: SliceOrbit
	var launching := false


func before_all() -> void:
	var label := OS.get_environment("O237_LABEL")
	DirAccess.make_dir_recursive_absolute("user://o237")
	_out = FileAccess.open("user://o237/%s.jsonl" % (label if label != "" else "run"), FileAccess.WRITE)


func after_all() -> void:
	_out = null


func before_each() -> void:
	_keep = [CradleMode.persist, Homeward.hud_override, Subtitles.current, GameState._income_log.duplicate(), PlanetCfg.current, RemoteProgress.sample]
	_profile = CradleMode.profile.duplicate(true)
	_save = GameState.to_dict()
	_slot = SaveManager.slot
	CradleMode.persist = false
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	Subtitles.current = null
	RemoteProgress.sample = {}
	_pinned_leave = []
	for k: int in 4:
		_pinned_leave.append(float((Homeward.planets()[k]["leave"] as Dictionary)["pct"]))


func after_each() -> void:
	_set_table(_pinned_leave)
	CradleMode.profile = _profile
	GameState.from_dict(_save)
	SaveManager.slot = _slot
	CradleMode.persist = _keep[0]
	Homeward.hud_override = _keep[1]
	Subtitles.current = _keep[2]
	GameState._income_log = _keep[3]
	PlanetCfg.current = _keep[4]
	RemoteProgress.sample = _keep[5]


func _set_table(t: Array) -> void:
	for k: int in 4:
		(Homeward.planets()[k]["leave"] as Dictionary)["pct"] = float(t[k])


func _director() -> HomewardDirector:
	var bag: StoryBag = autofree(StoryBag.new())
	bag.wren = autofree(Wren.new())
	var d: HomewardDirector = autofree(HomewardDirector.new())
	d.world = bag
	return d


# --- Saves (O132's _raw / _load) -----------------------------------------------------------------

func _raw(save: Dictionary) -> Dictionary:
	var pct := {}
	var beats: Array = []
	for k: int in 5:
		var id := str(Homeward.planet_def(k).id)
		if float(save.pct[k]) > 0.0:
			pct[id] = float(save.pct[k])
		if bool(save.beats[k]):
			beats.append(StoryArc.exit_beat(k))
	var techs: Array = []
	for t: Dictionary in Homeward.tech_defs():
		var src := Homeward.planet_index(str(t.planet))
		if float(save.pct[src]) >= float(t.at) - 1e-9:
			techs.append(str(t.id))
	var raw := {"pct": pct, "beats": beats, "relics": [], "techs": techs, "drive": int(save.drive), "seen": []}
	if not bool(save.legacy):
		raw["whole_cells"] = true
	return raw


func _load(save: Dictionary) -> void:
	CradleMode.profile = CradleMode.default_profile()
	var raw := _raw(save)
	for k: int in range(1, int(save.visited)):
		Homeward.make_planet_world(k)
	CradleMode.profile["homeward"] = Homeward.sanitize(JSON.parse_string(JSON.stringify(raw)))
	CradleMode.profile["current"] = Homeward.world_of(int(save.current))
	for k: int in 5:
		_land[k] = Homeward.stored_pct(k)


## Old chart saves. Frontier world j (Ochre, Tidewell, Rime) at `credit` with its exit beat
## played (a chart earned under the pinned gates) or owed; earlier worlds at 60% with their
## beats; the next world never visited; Lumi on Verdance or on j.
func _saves() -> Array:
	var out: Array = []
	for j: int in [1, 2, 3]:
		for credit: float in [0.15, 0.20, 0.2499, 0.30, 0.40]:
			for beat: bool in [true, false]:
				for current: int in [0, j]:
					for legacy: bool in [true, false]:
						var drives: Array = [5] if j == 1 else ([5, 6] if j == 2 else [6])
						for drive: int in drives:
							var pct: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
							var beats: Array = [false, false, false, false, false]
							for k: int in j:
								pct[k] = 0.60
								beats[k] = true
							pct[j] = credit
							beats[j] = beat
							out.append({"name": "j%d c%.4f %s cur%d %s d%d" % [j, credit, "beat" if beat else "owed", current,
								"legacy" if legacy else "whole", drive],
								"pct": pct, "beats": beats, "visited": j + 1, "current": current, "drive": drive, "legacy": legacy})
	return out


# --- The card-following player --------------------------------------------------------------------

func _fly_target(card: Dictionary) -> int:
	if str(card.get("id", "")) == "home_return":
		return 0
	if card.has("_onward"):
		return int(card["_onward"])
	for k: int in Homeward.planets().size():
		if str(card.get("text", "")) == TranslationServer.translate("Fly to %s") % Homeward.planet_name(k):
			return k
	return -1


func _survey(d: HomewardDirector, land: float) -> void:
	var here := Homeward.current_planet()
	_land[here] = maxf(_land[here], land)
	Homeward.hud_override = _land[here]
	d.record_survey(_land[here])
	for i in 6:
		d._pump()


func _short(k: int) -> String:
	return str(Homeward.planet_def(k).get("id", "?")).substr(0, 1).to_upper() if k >= 0 else "-"


## Where a player with no route card and nothing left to clean goes: the map's own hint.
func _map_destination(here: int) -> int:
	var picks: Array = []
	if here == 0:
		var trip := StoryArc.verdance_trip()
		if not trip.is_empty():
			picks.append(int(trip.source))
	picks.append(StoryArc.next_unfinished())
	for k: int in 5:
		var fresh := Homeward.world_of(k) < 0
		if fresh or Homeward.cap_for(k) > Homeward.stored_pct(k) + 1e-9 or not StoryArc.given(k):
			picks.append(k)
	for k: int in picks:
		if k >= 0 and k != here and SystemMap.launch_blocker(null, k) == "":
			return k
	return -1


## Follows the card from the loaded save to Mk VII. Returns the run record.
func _follow() -> Dictionary:
	var d := _director()
	var seq: Array = []
	var hints: Array = []
	var rec := {"ok": false, "why": "", "flights": 0, "map": 0, "local": 0, "local_before_first_flight": 0, "seq": seq, "hints": hints}
	var flown := false
	# Arrival survey: the game records the share as soon as Lumi stands on the world.
	_survey(d, _land[Homeward.current_planet()])
	for step in MAX_STEPS:
		var here := Homeward.current_planet()
		for tier: int in [5, 6]:
			if Homeward.drive() == tier - 1 and Homeward.progress_blocker(Homeward.drive_def(tier)) == "":
				Homeward.state()["drive"] = tier
				seq.append("%s:BUY%d" % [_short(here), tier])
		var card := Objectives._onward_flight()
		if card.is_empty():
			card = Objectives.home_route(here == 0, true)
		var hint := StoryArc.route_hint()
		if hints.is_empty() or hints.back() != hint:
			hints.append(hint)
		var id := str(card.get("id", ""))
		if id == "home_drive_7":
			if here == 0 and Homeward.drive_blocker(true) == "":
				seq.append("V:MK7")
				rec.ok = true
				return rec
			rec.why = "Mk VII card on %s: %s" % [_short(here), Homeward.drive_blocker(true)]
			return rec
		var dest := _fly_target(card) if not card.is_empty() else -1
		if dest >= 0 and dest != here:
			var why := SystemMap.launch_blocker(null, dest)
			if why != "":
				rec.why = "card '%s' on %s but launch says '%s'" % [card.get("text", id), _short(here), why]
				return rec
			if Homeward.world_of(dest) < 0:
				Homeward.make_planet_world(dest)
			CradleMode.profile["current"] = Homeward.world_of(dest)
			seq.append("%s:FLY>%s" % [_short(here), _short(dest)])
			rec.flights += 1
			flown = true
			_survey(d, _land[dest])
			continue
		if card.get("type") == "planet_pct":
			var target := float(card.target)
			var cap := Homeward.cap_for(here)
			if target <= Homeward.stored_pct(here) + 1e-9 or target > cap + 1e-9:
				rec.why = "card target %.3f on %s (stored %.3f, cap %.3f)" % [target, _short(here), Homeward.stored_pct(here), cap]
				return rec
			seq.append("%s:CLEAN%d" % [_short(here), roundi(target * 100.0)])
			_survey(d, 1.0 if cap >= 1.0 else target)
			continue
		if not card.is_empty():
			rec.why = "unusable card on %s: %s" % [_short(here), card]
			return rec
		# No route card: the local chain is still running. Clean 5% more, up to the cap.
		var cap_here := Homeward.cap_for(here)
		if _land[here] >= cap_here - 1e-9:
			# Nothing left to clean and no card: the player turns to the map / memo hint
			# (Verdance: StoryArc.verdance_trip, as the system map's home panel; elsewhere the
			# world route_hint names, else any launchable world that still has something to give).
			var to_map := _map_destination(here)
			if to_map < 0:
				rec.why = "no card, %s at its cap %.2f, no map destination (meters %s)" % [_short(here), cap_here, StoryArc.meter_text()]
				return rec
			if Homeward.world_of(to_map) < 0:
				Homeward.make_planet_world(to_map)
			CradleMode.profile["current"] = Homeward.world_of(to_map)
			seq.append("%s:MAP>%s" % [_short(here), _short(to_map)])
			rec.flights += 1
			rec.map += 1
			flown = true
			_survey(d, _land[to_map])
			continue
		var to := minf(cap_here, snappedf(_land[here] + 0.05, 0.0001))
		if seq.is_empty() or not str(seq.back()).begins_with("%s:LOCAL" % _short(here)):
			seq.append("%s:LOCAL" % _short(here))
		rec.local += 1
		if not flown:
			rec.local_before_first_flight += 1
		_survey(d, to)
	rec.why = "no end after %d steps" % MAX_STEPS
	return rec


func _run(save: Dictionary, table: String) -> Dictionary:
	_set_table(PINNED if table == "pinned" else NEW)
	GameState.flags = {}
	_load(save)
	var r := _follow()
	var beats: Array = Homeward.state()["beats"]
	var uniq := {}
	for b: Variant in beats:
		uniq[b] = true
	r["beat_dups"] = beats.size() - uniq.size()
	r["save"] = save.name
	r["table"] = table
	_out.store_line(JSON.stringify(r))
	return r


func test_every_old_chart_save_follows_its_card_to_mk7() -> void:
	var failures: Array = []
	var lost_chart: Array = []
	var no_card: Array = []
	var n := 0
	for table: String in ["pinned", "new"]:
		for save: Dictionary in _saves():
			var r := _run(save, table)
			n += 1
			if not r.ok or int(r.beat_dups) > 0:
				failures.append("%s %s: %s (dups %d)" % [table, save.name, r.why, int(r.beat_dups)])
			# A chart earned under the pinned gates (beat played, credit >= 15%) is kept:
			# standing on the frontier world, the first card is the onward flight.
			var j := int(save.visited) - 1
			if bool(save.beats[j]) and int(save.current) == j and int(r.local_before_first_flight) > 0:
				lost_chart.append("%s %s: %d local steps before the first flight" % [table, save.name, int(r.local_before_first_flight)])
			# Away from Verdance, a world with nothing left to clean must show where to fly
			# (Verdance's own return card comes from its goal chain and Juno, outside this model).
			for t: String in r.seq:
				if ":MAP>" in t and not t.begins_with("V:"):
					no_card.append("%s %s: %s" % [table, save.name, t])
	gut.p("[O237] runs %d, failures %d, legacy charts lost %d, no card on a spent non-Verdance world %d" % [n, failures.size(), lost_chart.size(), no_card.size()])
	for f: String in no_card.slice(0, 8):
		gut.p("[O237] NOCARD " + f)
	for f: String in failures.slice(0, 8):
		gut.p("[O237] FAIL " + f)
	for f: String in lost_chart.slice(0, 8):
		gut.p("[O237] LOST " + f)
	assert_eq(failures.size(), 0, "every run reaches Mk VII by following the card, no duplicated beat")
	assert_eq(lost_chart.size(), 0, "legacy chart credit is kept (O132)")
	assert_eq(no_card.size(), 0, "a spent non-Verdance world always shows the next flight (O069 F1 + O237)")
