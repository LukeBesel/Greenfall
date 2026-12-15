extends GutTest
## F212 numbers. godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f212/measure.gd -gexit

const World := preload("res://systems/fable/f121/real_world.gd")
const Map := preload("res://systems/fable/f212/habitat_map.gd")


static func clean_all(f: SphereField, scope: PackedInt32Array) -> void:
	for c: int in scope:
		if not f.is_water(c) and f.cells.is_dirty(c):
			f.cells.set_junk(c, 0.0)  # OrbitCrews.tick on a hex that is not laid out
			f.cells.set_state(c, 1)
			f.settle(c)


## Every cell of the yards' surveys and both banks.
static func scope_of(w: World) -> PackedInt32Array:
	var scope := PackedInt32Array()
	var seen := {}
	for i: int in w.sm.regions.size():
		for c: int in w.sm.regions[i]:
			if not seen.has(c):
				seen[c] = true
				scope.append(c)
	for c: int in w.town.west_cells + w.town.east_cells:
		if not seen.has(c):
			seen[c] = true
			scope.append(c)
	return scope


## Hexes whose window holds 7 to 13 land hexes, kept 6.5 rings apart so their windows never touch.
static func shore_spots(m: Map, scope: PackedInt32Array) -> PackedInt32Array:
	var spots := PackedInt32Array()
	for c: int in scope:
		if not m.counted(c):
			continue
		var n := m.window_land(c)
		if n < 7 or n > 13:
			continue
		var free := true
		for o: int in spots:
			if m.grid.distance_m(o, c) < 6.5 * 17.3:
				free = false
				break
		if free:
			spots.append(c)
	return spots


## scope plus the windows of the spots (a window can reach past the surveys).
static func with_windows(m: Map, scope: PackedInt32Array, spots: PackedInt32Array) -> PackedInt32Array:
	var seen := {}
	var out := PackedInt32Array()
	for c: int in scope:
		seen[c] = true
		out.append(c)
	for h: int in spots:
		for c: int in m.grid.cells_around(h, FaunaRules.AREA_RINGS):
			if not seen.has(c):
				seen[c] = true
				out.append(c)
	return out


func test_measure() -> void:
	var w := World.build(self, true)
	var f: SphereField = w.globe.field
	var scope := PackedInt32Array()
	var seen := {}
	for i: int in w.sm.regions.size():
		for c: int in w.sm.regions[i]:
			if not seen.has(c):
				seen[c] = true
				scope.append(c)
	for c: int in w.town.west_cells + w.town.east_cells:
		if not seen.has(c):
			seen[c] = true
			scope.append(c)
	var m := Map.new(f)
	var short := 0
	var land := 0
	var hist := {}
	var spots := PackedInt32Array()  # windows with 7 to 13 land hexes, kept 6 rings apart
	for c: int in scope:
		if m.counted(c):
			land += 1
			var n := m.window_land(c)
			if n < Map.WINDOW:
				short += 1
				hist[n] = int(hist.get(n, 0)) + 1
			if n >= 7 and n <= 13:
				var free := true
				for o: int in spots:
					if f.grid.distance_m(o, c) < 6.5 * 17.3:
						free = false
						break
				if free:
					spots.append(c)
	var keys := hist.keys()
	keys.sort()
	var line := ""
	for k: int in keys:
		line += "%d:%d " % [k, hist[k]]
	print("[f212] scope %d cells, %d counted land; %d of them have water or yard in their window (land in window: count) %s" % [scope.size(), land, short, line])
	# A shore patch: only the window of each spot is cleaned, nothing else on the planet.
	var deer := 0
	var mid := 0
	var gated := 0
	var worst := 99
	for h: int in spots:
		clean_all(f, f.grid.cells_around(h, FaunaRules.AREA_RINGS))
	m.build(with_windows(m, scope, spots))
	for h: int in spots:
		var s := FaunaRules.area_share(h, f.grid.neighbors, m.counted, f.is_clean)
		if s >= 0.7:
			deer += 1
			worst = mini(worst, m.size_at(h))
		elif s >= 0.5:
			mid += 1
		if m.admits(h, 0.7):
			gated += 1
	print("[f212] %d shore spots, each with only its own window cleaned: the game admits deer-class on %d (smallest patch %d hexes), rabbit-class only on %d; with the gate deer-class on %d" % [spots.size(), deer, worst, mid, gated])
	clean_all(f, scope)
	var t0 := Time.get_ticks_usec()
	m.build(scope)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var sizes: Array = m.size.values()
	sizes.sort()
	print("[f212] everything clean: %d components in %.1f ms; sizes of the small ones %s" % [sizes.size(), build_ms, str(sizes.filter(func(s: int) -> bool: return s < 40))])
	var bad := {0.3: 0, 0.5: 0, 0.7: 0}
	var bad_comp := {}
	for c: int in scope:
		if not m.counted(c):
			continue
		var s := m.share(c)
		for a: float in bad:
			if s >= a and m.size_at(c) < Map.need(a):
				bad[a] += 1
				bad_comp[m.comp[c]] = m.size_at(c)
	print("[f212] hexes the game admits on a component too small for the species: %s; components %s" % [str(bad), str(bad_comp)])
	w.free_all()
	pass_test("measured")
