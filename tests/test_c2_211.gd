extends "res://tools/claude2/c211/econ_fixture.gd"
## C211-C215 Economy strategy search (Claude 2, Fable 5.2 lane). See docs/claude2/C211.md.

func _crew_rows(scoopies: int, s_tier: int, haulers: int, h_tier: int = 0) -> Array:
	var out: Array = []
	for i: int in scoopies:
		out.append(["scoopie", s_tier, 0])
	for i: int in haulers:
		out.append(["haulbug", h_tier, 0])
	return out


## DOE: crew income response on Tidewell (real grid) to crew size, Mk tier, fleet upgrades and
## woken far yards. 30 simulated minutes each after a 5 minute warm-up; prints one line per case.
func test_m1_crew_doe() -> void:
	var cases: Array = [
		# label, scoopies, s_tier, haulers, n_far, upgrades
		["kit", 3, 1, 2, 0, {}],
		["kit n1", 3, 1, 2, 1, {}],
		["kit n3", 3, 1, 2, 3, {}],
		["1 MkI", 1, 0, 1, 0, {}],
		["3 MkI", 3, 0, 1, 0, {}],
		["6 MkII 2h", 6, 1, 2, 0, {}],
		["9 MkII 2h", 9, 1, 2, 0, {}],
		["9 MkII 4h", 9, 1, 4, 0, {}],
		["3 MkIV", 3, 3, 2, 0, {}],
		["kit rate8", 3, 1, 2, 0, {"bot_scoopie_scoop_rate": 8}],
		["kit eff10", 3, 1, 2, 0, {"bot_scoopie_efficiency": 10}],
		["kit cap8", 3, 1, 2, 0, {"bot_scoopie_capacity": 8}],
		["kit spd8", 3, 1, 2, 0, {"bot_scoopie_speed": 8}],
		["kit all8 n1", 3, 1, 2, 1, {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}],
		["9 MkIV 4h all8 n2", 9, 3, 4, 2, {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}],
	]
	for c: Array in cases:
		make(2, int(c[4]), _crew_rows(int(c[1]), int(c[2]), int(c[3])), {"upgrades": c[5]})
		advance(300.0)
		var h0 := hexes()
		var c0 := earned("cubes")
		advance(1800.0)
		var dh := hexes() - h0
		var dc := earned("cubes") - c0
		print("[c211] doe %s | s=%d tier=%d h=%d far=%d trade=%.4f up=%s | hex/min %.3f money/min %.2f money/hex %.2f bales_waiting=%d" % [
			c[0], c[1], c[2], c[3], c[4], Hub.trade_mult(), str(c[5]), dh / 30.0, dc / 30.0, dc / maxf(dh, 1.0), _crew.bales.size()])
		assert_gt(dh, 0)
		_teardown_case()
