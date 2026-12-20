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


const ALL8 := {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}


func _unsold() -> float:
	var v := 0.0
	for b: Dictionary in _crew.bales:
		v += float(b.get("value", 0.0))
	for u: Dictionary in _crew.units:
		for x: Variant in u["carry"]:
			v += float(x)
	return v


func _region_line(tag: String) -> void:
	var sizes: Array = []
	for i: int in _sites.regions.size():
		var dirty := 0
		for c: int in _sites.regions[i]:
			dirty += 1 if _crew.cells.is_dirty(c) else 0
		sizes.append("%d/%d" % [dirty, _sites.regions[i].size()])
	print("[c211] regions %s dirty/size %s counted=%s" % [tag, str(sizes), str(_sites.planet_counts())])


## Finder DOE: Parts per minute of one Parts Finder (the only Parts a robot ever earns) against
## Mk tier, Search speed level, woken far yards and a competing cleaning crew.
func test_m2_finder_doe() -> void:
	var cases: Array = [
		# label, planet k, far, finder tier, search level, scoopies (Mk II)
		["V t0", 0, 0, 0, 0, 0], ["V t0 far5", 0, 5, 0, 0, 0], ["V t0 far5 +18 scoopie", 0, 5, 0, 0, 18],
		["T t0", 2, 0, 0, 0, 0], ["T t0 +3 scoopie", 2, 0, 0, 0, 3], ["T t0 far1", 2, 1, 0, 0, 0], ["T t0 far3", 2, 3, 0, 0, 0], ["T t0 far5", 2, 5, 0, 0, 0],
		["T t0 s5", 2, 0, 0, 5, 0], ["T t1", 2, 0, 1, 0, 0], ["T t3", 2, 0, 3, 0, 0], ["T t3 s5", 2, 0, 3, 5, 0], ["T t3 s5 far1", 2, 1, 3, 5, 0],
	]
	for c: Array in cases:
		var crew: Array = [["finder", int(c[3]), 0]]
		for i: int in int(c[5]):
			crew.append(["scoopie", 1, 0])
		if int(c[5]) > 0:
			crew.append(["haulbug", 0, 0])
		make(int(c[1]), int(c[2]), crew, {"upgrades": {"bot_finder_work_rate": int(c[4])}})
		advance(120.0)
		var p0 := earned("parts")
		var s0 := _crew.searched.size()
		advance(1800.0)
		var finds := _crew.searched.size() - s0
		print("[c211] finder %s | far=%d tier=%d search=%d scoopies=%d work_rate=%.2f | Parts/min %.2f finds/min %.3f s/find %.1f Parts/find %.1f" % [
			c[0], c[2], c[3], c[4], c[5], Economy.robot_stat("finder", "work_rate", int(c[3])), (earned("parts") - p0) / 30.0, finds / 30.0, 1800.0 / maxf(finds, 1.0), (earned("parts") - p0) / maxf(finds, 1.0)])
		assert_gt(finds, 0)
		_teardown_case()


## Per-planet crew constants: hex value split into the trade-free hex bonus S and the bale value B
## (money/hex = S + B x trade), from the same crew at 0 and 1 woken far yards; region sizes.
func test_m3_planet_constants() -> void:
	for k: int in 5:
		var rows: Array = []
		for far: int in [0, 1]:
			make(k, far, _crew_rows(3, 1, 4))
			if far == 0:
				_region_line(str(Homeward.planet_def(k)["id"]))
			advance(300.0)
			var h0 := hexes()
			var c0 := earned("cubes") + _unsold() * Hub.trade_mult()
			advance(1500.0)
			var dh := float(hexes() - h0)
			var dv := earned("cubes") + _unsold() * Hub.trade_mult() - c0
			rows.append([Hub.trade_mult(), dv / dh, dh / 25.0])
			_teardown_case()
		var b := (float(rows[1][1]) - float(rows[0][1])) / (float(rows[1][0]) - float(rows[0][0]))
		var s := float(rows[0][1]) - b * float(rows[0][0])
		print("[c211] planet %s | S=%.2f B=%.2f | value/hex far0 %.2f far1 %.2f | hex/min 3 MkII %.3f %.3f" % [Homeward.planet_def(k)["id"], s, b, rows[0][1], rows[1][1], rows[0][2], rows[1][2]])
		assert_gt(b, 0.0)


## Exhaustion: what a strong crew can ever earn on Tidewell with 0 and with 1 far yard woken.
func test_m4_region_exhaustion() -> void:
	for far: int in [0, 1]:
		make(2, far, _crew_rows(9, 3, 6), {"upgrades": ALL8})
		_region_line("tidewell far%d start" % far)
		var last := -1
		var t := 0
		while t < 16 and hexes() != last:
			last = hexes()
			advance(1800.0)
			t += 1
			print("[c211] exhaust far=%d t=%.1fh hexes=%d money=%.0f unsold=%.0f pct=%.4f" % [far, t * 0.5, hexes(), earned("cubes"), _unsold() * Hub.trade_mult(), float(_sites.planet_counts().x) / float(_sites.planet_counts().y)])
		_region_line("tidewell far%d end" % far)
		assert_gt(hexes(), 0)
		_teardown_case()


## Value per hex against Bale quality level and Mk tier (haulers plentiful, unsold bales counted),
## and hauling throughput against hauler count.
func test_m5_quality_and_haul() -> void:
	var cases: Array = [
		# label, scoopies, s_tier, haulers, h_tier, upgrades
		["q MkI e0", 3, 0, 4, 0, {}], ["q MkII e0", 3, 1, 4, 0, {}], ["q MkII e10", 3, 1, 4, 0, {"bot_scoopie_efficiency": 10}], ["q MkII e20", 3, 1, 4, 0, {"bot_scoopie_efficiency": 20}],
		["q MkIII e0", 3, 2, 4, 0, {}], ["q MkIV e0", 3, 3, 4, 0, {}], ["q MkIV e20", 3, 3, 4, 0, {"bot_scoopie_efficiency": 20}],
		["r MkII r15", 3, 1, 4, 0, {"bot_scoopie_scoop_rate": 15}], ["r MkIV r15", 3, 3, 4, 0, {"bot_scoopie_scoop_rate": 15}],
		["h 9MkIV r8 1h", 9, 3, 1, 0, {"bot_scoopie_scoop_rate": 8}], ["h 9MkIV r8 2h", 9, 3, 2, 0, {"bot_scoopie_scoop_rate": 8}],
		["h 9MkIV r8 4h", 9, 3, 4, 0, {"bot_scoopie_scoop_rate": 8}], ["h 9MkIV r8 9h", 9, 3, 9, 0, {"bot_scoopie_scoop_rate": 8}],
		["h 9MkIV r8 2h carry5 spd8", 9, 3, 2, 0, {"bot_scoopie_scoop_rate": 8, "bot_haulbug_carry": 5, "bot_haulbug_speed": 8}],
	]
	for c: Array in cases:
		make(2, 0, _crew_rows(int(c[1]), int(c[2]), int(c[3]), int(c[4])), {"upgrades": c[5]})
		advance(300.0)
		var h0 := hexes()
		var c0 := earned("cubes")
		var u0 := _unsold() * Hub.trade_mult()
		advance(1500.0)
		var dh := float(hexes() - h0)
		var dc := earned("cubes") - c0
		var du := _unsold() * Hub.trade_mult() - u0
		print("[c211] qh %s | hex/min %.3f sold/min %.2f unsold growth/min %.2f value/hex %.2f eff=%.2f" % [c[0], dh / 25.0, dc / 25.0, du / 25.0, (dc + du) / maxf(dh, 1.0), Economy.robot_stat("scoopie", "efficiency", int(c[2]))])
		assert_gt(dh, 0.0)
		_teardown_case()
