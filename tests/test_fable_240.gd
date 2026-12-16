extends "res://tests/test_verdance_coverage.gd"

const Ferry := preload("res://systems/field_relics.gd")
const USB := preload("res://systems/usb_clues.gd")

func test_fleet_and_late_rewards() -> void:
	var old := [GameState.flags,CradleMode.profile,CradleMode.persist,Homeward.hud_override]
	CradleMode.persist=false
	CradleMode.profile=CradleMode.default_profile()
	GameState.flags={}
	var count := Homeward.planets().size()
	var cd: String = Treasures.cds("verdance")[0].cd
	assert_true(USB.remember(cd,_grid.centers[HOME]*_grid.radius_m))
	assert_true(Ferry.reward("lenses"))
	_wake()
	var cap := BotFabricator.cap_for_cells(SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ,GlobeSpec.HEX_M).cell_count())
	for i in cap:
		_team.spawn("haulbug" if i%3==2 else "scoopie",1,_hub,_hub)
	var last := _grid.neighbors(_hub)[0]
	_globe.cells.set_junk(last,0.25)
	_globe.cells.refresh_all()
	assert_lt(_sites.region_clean(1),1.0)
	for k in count:
		assert_true(Homeward.planet_open(k))
		if k>0:
			assert_eq(Homeward.reach_blocker(k,6,Homeward.pct_list()),"")
			Homeward.make_planet_world(k)
		CradleMode.profile.current=k
		assert_eq(Homeward.current_planet(),k)
		Homeward.hud_override=0.99
		Homeward.store_current(0.99)
		print("F240 ",k," stored=",Homeward.stored_pct(k)," tech=",Homeward.techs())
	for cycle in 10:
		CradleMode.profile=CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
		_team.from_dict(JSON.parse_string(JSON.stringify(_team.to_dict())))
		assert_eq(_team.robots().size(),cap)
		assert_true(USB.found(cd))
		assert_false(Tunes.is_found(cd))
		assert_false(Codex.is_unlocked("relics:fare"))
		for k in range(count-1,-1,-1):
			CradleMode.profile.current=k
			assert_eq(Homeward.reach_blocker(k,6,Homeward.pct_list()),"")
			Homeward.hud_override=1.0
			var awarded := Homeward.store_current(1.0)
			assert_eq(awarded.size(),int(cycle==0))
		assert_true(Homeward.all_restored())
		assert_eq(Homeward.picks(),count-1)
		assert_eq(Homeward.relics().size(),count-1)
		assert_true(Homeward.beat_done(Homeward.GREEN_LOG))
		assert_true(Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE))
		for k in range(1,count):
			assert_has(Homeward.relics(),Homeward.planet_def(k).relic)
	_team.run_far(300.0,0.5)
	assert_eq(_sites.region_clean(1),1.0)
	assert_true(Ferry.reward("fare"))
	assert_true(Ferry.reward("echo"))
	assert_true(Tunes.grant(cd,true))
	assert_false(Tunes.grant(cd,true))
	print("F240 cap=",cap," relics=",Homeward.relics())
	GameState.flags=old[0]
	CradleMode.profile=old[1]
	CradleMode.persist=old[2]
	Homeward.hud_override=old[3]
