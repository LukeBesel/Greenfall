extends GutTest
## O154 geometry probe on the real Bellford ground (tools/opus/o154/bank_fixture.gd, from O043/F110/
## F036). For every dry cell on the river's east side that a home robot may work (_zone_reaches) or
## that Lumi could paint near town: does route() from the home pad go the long way round with the
## bridge down, and how long is it with the bridge up? Cells inside Bellford's surveyed banks are
## refused while the bridge is down (BellfordRoute.crosses); cells outside them are not.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o154/geometry.gd -gexit

const Fixture := preload("res://tools/opus/o154/bank_fixture.gd")


static func plen(g: SphereGrid, p: PackedInt32Array, from: int) -> float:
	var m := 0.0
	var prev := from
	for c: int in p:
		m += g.distance_m(prev, c)
		prev = c
	return m


func test_geometry() -> void:
	var flags := GameState.flags
	GameState.flags = {}
	var fx := Fixture.new()
	fx.build(self)
	var crew := fx.crew(self)
	var g := fx.globe.grid
	var geo: Dictionary = fx.town.geo
	var home := fx.home
	# The game gives the crew every site of the planet (SphereCrewDev.install), not two.
	if not OS.has_environment("O154_TWOHUBS"):
		crew.hubs = PackedInt32Array(fx.globe.planet.hubs)
	var lim := crew.region_m() + 60.0
	print("[o154] region_m %.0f lim %.0f west %d east %d cells; west_end %d east_end %d" % [crew.region_m(), lim, crew.crossing.west.size(), crew.crossing.east.size(), crew.crossing.west_end, crew.crossing.east_end])
	var rows := {"bank_east": [0, 0, 0, 0], "outside_east_in_zone": [0, 0, 0, 0], "outside_east_far": [0, 0, 0, 0]}
	var worst: Array = []
	var radius := float(OS.get_environment("O154_R")) if OS.has_environment("O154_R") else 1200.0
	var every := int(OS.get_environment("O154_EVERY")) if OS.has_environment("O154_EVERY") else 4
	var kk := 0
	var home_owned := 0
	var home_shorter := 0
	for hi: int in crew.hubs.size():
		var hc: int = crew.hubs[hi]
		print("[o154] hub %d cell %d %.0f m from home, %s of the river" % [hi, hc, g.distance_m(home, hc), "west" if BellfordRiver.west(geo, BellfordRiver.to_site(geo, g.centers[hc])) else "east"])
	for hi: int in fx.globe.planet.hubs.size():
		var hc2: int = fx.globe.planet.hubs[hi]
		if g.distance_m(home, hc2) < 4000.0:
			print("[o154] planet hub %d cell %d %.0f m from home, %s" % [hi, hc2, g.distance_m(home, hc2), "west" if BellfordRiver.west(geo, BellfordRiver.to_site(geo, g.centers[hc2])) else "east"])
	var t0 := Time.get_ticks_msec()
	for c: int in g.cells_within(g.centers[home], radius):
		kk += 1
		if kk % every != 0 or fx.globe.cells.state[c] == 5:
			continue
		var sp: Vector2 = BellfordRiver.to_site(geo, g.centers[c])
		if BellfordRiver.west(geo, sp):
			continue
		var kind := "bank_east" if crew.crossing.east.has(c) else ("outside_east_in_zone" if crew._zone_reaches(home, c) else "outside_east_far")
		GameState.flags = {}
		var down := crew.route(home, c)
		GameState.flags = {Bellford.FLAG_FIXED: true}
		var up := crew.route(home, c)
		var row: Array = rows[kind]
		row[0] += 1
		if not up.is_empty():
			row[3] += 1
		if not down.is_empty():
			row[1] += 1
			var dl := plen(g, down, home)
			var ul := plen(g, up, home) if not up.is_empty() else INF
			if ul < dl * 0.8:
				row[2] += 1
			# What the bridge would give: home -> west ramp, deck, east ramp -> cell.
			var a := crew._land_route(home, crew.crossing.west_end, "clean")
			var b := crew._land_route(crew.crossing.east_end, c, "clean")
			var via := INF
			if not a.is_empty() and not b.is_empty():
				via = plen(g, a, home) + g.distance_m(crew.crossing.west_end, crew.crossing.east_end) + plen(g, b, crew.crossing.east_end)
			var nh := crew.nearest_hub(g.centers[c])
			if nh == home:
				home_owned += 1
				if via < dl * 0.8:
					home_shorter += 1
			worst.append([dl - via, c, kind, dl, via, g.distance_m(home, c), nh == home])
	print("[o154] long-way cells whose nearest hub is home: %d, of them the bridge would be 20%%+ shorter: %d" % [home_owned, home_shorter])
	print("[o154] survey %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k: String in rows:
		print("[o154] %-22s cells %d routable-with-bridge-down %d shorter-by-20%%-with-bridge-up %d routable-with-bridge-up %d" % [k, rows[k][0], rows[k][1], rows[k][2], rows[k][3]])
	for w: Array in worst.slice(0, 12):
		print("[o154] cell %d %s route %.0f m (same up or down) via bridge %.0f m straight %.0f m home-owned %s" % [w[1], w[2], w[3], w[4], w[5], str(w[6])])
	GameState.flags = flags
	crew.free()
	fx.free_all()
	pass_test("measured")
