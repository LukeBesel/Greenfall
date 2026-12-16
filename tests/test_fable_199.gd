extends GutTest

class Arrival extends HubPurpose:
	var clears := 12
	func clean_cells(_i: int) -> int: return clears
	func show_title(_i: int, _first: bool = false) -> void: pass

func test_free_visit_then_guided_return() -> void:
	var old := [GameState.flags,GameState.stats,Objectives.quiet_until_ms,GameState.orbit]
	for by_sled in [false,true]:
		GameState.flags = {}
		GameState.stats = {}
		GameState.orbit = {}
		var purpose: Arrival = autofree(Arrival.new())
		var site := -1
		for i in range(1,10):
			if HubPlan.hub_name("verdance",i)=="Garden Row": site=i
		assert_gt(site,0)
		if site<0: break
		purpose._enter(site,false)
		for visit in 4:
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
			GameState.orbit = JSON.parse_string(JSON.stringify(GameState.orbit))
			purpose.clears += 8
			purpose._enter(site,visit==3)
			assert_true(HubPlan.state(site).seen)
			assert_eq(int(HubPlan.state(site).base),12)
			assert_eq(int(GameState.stats.hubs_seen),1)
		print("F199 shared ground handler site=",site," sled=",by_sled)
	GameState.flags = old[0]
	GameState.stats = old[1]
	Objectives.quiet_until_ms = old[2]
	GameState.orbit = old[3]
