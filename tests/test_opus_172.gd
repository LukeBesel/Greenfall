extends GutTest
## O172 · A novice spends every Part before the first mandatory Bay (Verdance "bench2").
## Production data and calls only: YardBuilds defs and block rules, the Bot Bay bench tier
## (data/workbench.json tiers[1]), Fleet hand-hire prices. The real-game recovery times are in
## docs/opus/O172.md (tools/opus/o172/*, scripted autoplay).

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags


func _bay_tier() -> Dictionary:
	var tiers: Array = Economy.read_json("res://data/workbench.json").get("tiers", [])
	return tiers[1] if tiers.size() > 1 else {}


## Every Parts sink a level-1 yard offers before the Bay: no level, research or Bay needed.
func _pre_bay_sinks() -> Dictionary:
	var out: Dictionary = {}
	for id: String in (YardBuilds.cfg().get("builds", {}) as Dictionary).keys():
		var d: Dictionary = YardBuilds.def(id)
		var parts := float((d.get("cost", {}) as Dictionary).get("parts", 0.0))
		if parts <= 0.0 or int(d.get("requires_level", 1)) > 1 or d.has("or_played_s") or str(d.get("requires_flag", "")) == "shuttle_plans":
			continue
		out[id] = d.cost
	return out


func test_a_bay_price_and_grant() -> void:
	var bay := _bay_tier()
	assert_eq(str(bay.get("build", "")), "bot_bay")
	assert_eq(float(bay.cost.parts), 35.0, "the Bay asks 35 Parts")
	assert_eq(float(bay.grants.parts), 40.0, "and gives 40 back")
	assert_eq(float(Economy.robots.scoopie.parts), 30.0, "first Scoopie 30 Parts")


func test_b_finite_sinks_bound_the_worst_case() -> void:
	var sinks := _pre_bay_sinks()
	gut.p("[o172] pre-Bay Parts sinks: %s" % sinks)
	var total := 0.0
	for id: String in sinks:
		total += float(sinks[id].parts)
	# generator 15 + lamps 25 + glim 25 (glim only once glim_ready). Each is one-time.
	assert_eq(sinks.keys().size(), 3)
	assert_eq(total, 65.0)
	# Worst legal novice: spend each Part as soon as a sink is affordable, all three sinks, then
	# save the Bay's 35. Upper bound on Parts that must be found after the first spend:
	var bound := total + float(_bay_tier().cost.parts)
	assert_eq(bound, 100.0)
	gut.p("[o172] worst-case Parts to find before the Bay: %.0f (at 5-7 Parts/min: %.0f-%.0f min)" % [bound, bound / 7.0, bound / 5.0])


func test_c_sinks_are_open_before_the_bay() -> void:
	# The block rules for level 1, a repaired bench and the glim flag: only Parts/cubes block.
	GameState.flags["glim_ready"] = true
	for id: String in _pre_bay_sinks():
		var why := YardBuilds.block_reason(id, 1)
		assert_true(why == "" or why == TranslationServer.translate("Not enough materials.") or why == TranslationServer.translate("Repair the workbench first.") or YardBuilds.built(id),
			"%s open at level 1 (%s)" % [id, why])
