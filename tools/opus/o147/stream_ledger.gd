extends RefCounted
## O147: rounds of mixed hand/crew cleaning and town streaming; every ledger reconciled each round.

const RINGS := SiteManager.REGION_RINGS

var g: OrbitPlanet
var so: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var led: RefCounted
var rng := RandomNumberGenerator.new()


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	led = load("res://tools/opus/o147/count_ledger.gd").new(g, so)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o147-settle="):
			led.set("settle_frames", int(a.split("=")[1]))
	rng.seed = 147147


## Each hub crew's own view: its land list (OrbitCrews._region_lists), the dirty cells in it that
## count toward the planet %, against the same list counted independently.
func crew_check(tag: String) -> int:
	var crews: Variant = so.get("crews")
	if not (crews is OrbitCrews) or (crews as OrbitCrews).crew == null:
		print("[o147] %s no crew object" % tag)
		return 0
	var oc: OrbitCrews = crews
	var fails := 0
	var all_r: bool = sm.all_regions_count()
	var line: PackedStringArray = []
	for i: int in g.sites.size():
		var h: int = int(g.sites[i]["cell"])
		var reg: Array = oc._region_lists(h)
		var land: PackedInt32Array = reg[0]
		var counts := func(c: int) -> bool: return sm.counts_for_pct(c, all_r)
		var ls: Dictionary = SphereWork.land_summary(cells, land, counts)
		var own_dirty := 0
		var hub_in_list := 0
		for c: int in land:
			if (cells.flags[c] & SphereCells.F_HUB) != 0:
				hub_in_list += 1
			if cells.is_dirty(c) and led.region_union.has(c) and cells.state[c] != 5 and (cells.flags[c] & SphereCells.F_HUB) == 0:
				own_dirty += 1
		var crew_counted: int = int(ls["dirty"])
		if crew_counted != own_dirty:
			fails += 1
			print("[o147] %s FAIL hub%d crew counts %d dirty counted cells, independent %d" % [tag, i, crew_counted, own_dirty])
		line.append("hub%d %d/%d (F_HUB in list %d)" % [i, crew_counted, land.size(), hub_in_list])
	print("[o147] %s crew land lists, counted dirty/size: %s" % [tag, ", ".join(line)])
	return fails


## n cells cleaned by hand, n by crew writes, in counted dirty land round random far hubs.
func clean_some(tag: String, n: int) -> void:
	var picks: Array[int] = []
	for c: int in led.counted:
		if cells.is_dirty(c):
			picks.append(c)
	var hand := 0
	var crew := 0
	var partial := 0
	for k: int in n * 3:
		if picks.is_empty():
			break
		var c: int = picks[rng.randi() % picks.size()]
		picks.erase(c)
		match k % 3:
			0:  # by hand: every piece off, the field flips it, the globe writes the cell
				field.materialize(c)
				for pid: int in field.pieces_in(c):
					if field.piece_alive[pid] == 1:
						field.remove_piece(pid)
				g.write_cell(c)
				hand += 1
			1:  # a crew finishes it
				SphereWork.write_cell(cells, field, c, 0.0)
				crew += 1
			2:  # a crew half way
				SphereWork.write_cell(cells, field, c, 0.5)
				partial += 1
	print("[o147] %s cleaned by hand %d, by crew %d, crew half %d" % [tag, hand, crew, partial])


## The cells through a save and back (SphereCells.to_dict / from_dict): counts must survive.
func save_round(tag: String) -> int:
	var before: Vector2i = led.own_counts()
	var pc := sm.planet_counts()
	var d: Dictionary = cells.to_dict()
	var c2 := SphereCells.new(cells.n)
	c2.apply_dict(d)
	var a := Vector2i.ZERO
	# Recount with the copy using the same rule as the independent count.
	for c: int in led.region_union:
		if c2.state[c] == 5 or (c2.flags[c] & SphereCells.F_HUB) != 0:
			continue
		a.y += 1
		if not c2.is_dirty(c):
			a.x += 1
	print("[o147] %s save copy counts %d/%d, live %d/%d, planet_counts %d/%d" % [tag, a.x, a.y, before.x, before.y, pc.x, pc.y])
	return 0 if a == before else 1


func run(tree: SceneTree, rounds: int, _max_hubs: int) -> int:
	var fails := 0
	fails += int(led.report_ledgers("load"))
	fails += crew_check("load")
	var prev: Vector2i = led.own_counts()
	for r: int in range(1, rounds + 1):
		var tag := "round%d" % r
		clean_some(tag + " before towns", 30)
		fails += int(await led.build_towns(tree))
		clean_some(tag + " after towns", 30)
		fails += int(await led.build_towns(tree))
		fails += int(led.report_ledgers(tag))
		fails += crew_check(tag)
		fails += save_round(tag)
		var now: Vector2i = led.own_counts()
		print("[o147] %s counted %d -> %d, clean %d -> %d" % [tag, prev.y, now.y, prev.x, now.x])
		prev = now
	print("[o147] total fails %d" % fails)
	return fails
