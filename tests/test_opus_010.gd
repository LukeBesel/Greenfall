extends GutTest
## O010 · The five-world completion ledger: what the ending needs versus what is optional, and
## whether "restored" means exactly 100% of the counted cells. Production calls only:
## Homeward (store_current, cap_for, grant_techs, restored, all_restored, drive_blocker,
## buy_drive), StoryArc (full, meter, route_hint), HUD._fmt_small_pct, TelescopeView._percent_number.
## Counted cells per planet were measured in the real game (O006 region probe, fresh globes;
## O031 counts Verdance at 8,597 once every town is built). Report: docs/opus/O010.md.

const COUNTED := {"verdance": [8864, 8597], "ochre": [5499], "tidewell": [10239], "rime": [12924], "anvil": [17666]}

var _profile: Dictionary
var _gs: Dictionary
var _persist: bool
var _planet: String


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	CradleMode.persist = false
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	Homeward.hud_override = -1.0


func _campaign() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	PlanetCfg.current = "verdance"
	Homeward.state()["drive"] = 6
	for k: int in range(1, Homeward.planets().size()):
		var w := Homeward.make_planet_world(k)
		w["slot"] = 100 + k
	CradleMode.profile["current"] = 0


## Lumi on planet k storing a survey share through the production path.
func _store(k: int, v: float) -> void:
	CradleMode.profile["current"] = Homeward.world_of(k) if k > 0 else 0
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])
	Homeward.store_current(v)


## The ledger, printed for the report: gates, tech caps and where each tech comes from, fuel and
## power, drive prices. Asserts the chain closes: every cap is lifted by a tech some planet grants.
func test_ledger_closes() -> void:
	var src := {}
	for t: Dictionary in Homeward.tech_defs():
		src[str(t["id"])] = "%s at %d%%" % [str(t["planet"]), roundi(float(t.get("at", 0.25)) * 100.0)]
	for k: int in Homeward.planets().size():
		var d := Homeward.planet_def(k)
		var caps: Array[String] = []
		for pair: Array in d.get("needs_tech", []):
			caps.append("%d%% until %s (%s)" % [roundi(float(pair[1]) * 100.0), pair[0], src.get(str(pair[0]), "NO SOURCE")])
			assert_true(src.has(str(pair[0])), "%s needs %s, which no planet grants" % [d["id"], pair[0]])
		gut.p("[O010] %s: leave at %d%%, caps [%s], gives %s, relic %s" % [d["id"], roundi(Homeward.leave_pct(k) * 100.0),
			"; ".join(caps), str(StoryArc.gives(k)), str(d.get("relic", "-"))])
	for nd: Dictionary in Homeward.cfg().get("drive", []):
		gut.p("[O010] drive Mk %d: cost %s, needs planet pct %s, home %s, system %s" % [int(nd["tier"]), str(nd.get("cost", {})),
			str(nd.get("requires_planet_pct", "-")), str(nd.get("requires_home", false)), str(nd.get("requires_system", "-"))])


## Exact 100%: one counted cell short on any planet keeps the ending shut, and every display of
## that share says less than 100. With the last cell, the planet counts as restored.
func test_one_cell_short_blocks_the_ending_and_reads_below_100() -> void:
	var bad: Array[String] = []
	for k: int in Homeward.planets().size():
		var pid := str(Homeward.planet_def(k)["id"])
		for n: int in COUNTED[pid]:
			_campaign()
			Homeward.techs().append_array(["deep_drill", "tide_pump", "cryo_beacon", "heat_core"])
			for j: int in Homeward.planets().size():
				if j != k:
					_store(j, 1.0)
			var short := float(n - 1) / float(n)
			_store(k, short)
			var hud := HUD._fmt_small_pct(short * 100.0)
			var scope := TelescopeView._percent_number(short, true, false)
			var whole := TelescopeView._percent_number(short, false, false)
			var why := Homeward.drive_blocker(true)
			gut.p("[O010] %s, %d of %d cells: stored %.6f, restored %s, HUD '%s', telescope '%s' / '%s', drive: '%s'" % [pid, n - 1, n,
				Homeward.stored_pct(k), str(Homeward.restored(k)), hud, scope, whole, why])
			if Homeward.restored(k) or why == "":
				bad.append("%s: the ending opens one cell short" % pid)
			if hud.begins_with("100") or scope.begins_with("100") or whole == "100":
				bad.append("%s: a display says 100 one cell short (%s, %s, %s)" % [pid, hud, scope, whole])
			_store(k, float(n) / float(n))
			if not Homeward.restored(k) or Homeward.drive_blocker(true) != "":
				bad.append("%s: all %d cells clean but the ending stays shut: %s" % [pid, n, Homeward.drive_blocker(true)])
	assert_eq(bad, [] as Array[String])


## Without the later planets' tech, no amount of cleaning restores a capped planet: the share is
## stored at the cap. The ending therefore needs the tech trips as well as the cells.
func test_caps_hold_a_planet_below_100_until_its_tech() -> void:
	var bad: Array[String] = []
	for k: int in Homeward.planets().size():
		_campaign()
		_store(k, 1.0)
		var cap := Homeward.cap_for(k)
		if Homeward.planet_def(k).get("needs_tech", []).is_empty():
			if not Homeward.restored(k):
				bad.append("%s: no tech needed, but not restored" % Homeward.planet_def(k)["id"])
		elif Homeward.restored(k) or absf(Homeward.stored_pct(k) - cap) > 1e-9:
			bad.append("%s: stored %.4f with cap %.4f" % [Homeward.planet_def(k)["id"], Homeward.stored_pct(k), cap])
	assert_eq(bad, [] as Array[String])


## Optional leftovers are not on the ending's path: a profile with every planet at 100% and the
## four techs, and nothing else (no optional base woken, no relic, no collectible, no CD, no
## research, no upgrade, Lumi's money at 0), opens and buys the Mk VII drive at the yard.
func test_optional_leftovers_are_not_needed() -> void:
	_campaign()
	Homeward.techs().append_array(["deep_drill", "tide_pump", "cryo_beacon", "heat_core"])
	for k: int in Homeward.planets().size():
		_store(k, 1.0)
	for cid: String in Currencies.IDS:
		var have := GameState.get_currency(cid).to_float()
		if have > 0.0:
			GameState.spend_all({cid: have})
	Homeward.relics().clear()
	assert_true(Homeward.all_restored())
	assert_true(StoryArc.full(), "fuel and power from five restored planets")
	assert_eq(Homeward.drive_blocker(true), "")
	assert_true(Homeward.buy_drive(true))
	assert_eq(Homeward.drive(), 7)
