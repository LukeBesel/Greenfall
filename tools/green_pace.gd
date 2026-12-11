class_name GreenPace
extends Node
## Dev (headless): how long freshly cleaned ground takes to green, from the moment it is clean.
##   --green-pace                      watch every hex that gets clean in this run (robots, Lumi, autoplay)
##   --green-pace-lone=X,Z             clean the one cell X,Z metres from the start cell and watch it
##   --green-pace-area=X,Z[,RINGS]     clean RINGS (default 3) rings round X,Z and watch the middle and ring 1
##   --green-pace-max=S                stop after S game seconds (default 1500) and print the table
##   --green-pace-quit                 quit when the table is printed
##   --flora-regions                   print each base's plant community and the land round it
##   --verdure-bench[=RINGS]           time CellVerdure writing the cells round Lumi at each level 1..5:
##                                     cold (spots searched) and warm (rewritten), then quit
## For each watched hex it logs, in game seconds after it went clean: the first grass a player can
## see (5% of the cell's grass spots past the edge), grass in patches (30%), each hex level (2 Grassy
## .. 5 Thriving: what wildlife and the stipend follow) and each look stage (CellVerdure.stage_of the
## cell's green: what stands on the ground). `[greenpace]` lines; add --time-scale=8 to run it fast.

const SAMPLES: int = 48
const LEVELS: Array[int] = [2, 3, 4, 5]

var so: Node
var t: float = 0.0
var watch: Dictionary = {}  # cell -> {tag, t0, masks, grass, patch, lv: {L: s}, look: {L: s}, share: {L: f}}
var _tick: float = 0.0
var _max: float = 1500.0
var _done: bool = false


static func attach(p_so: Node) -> void:
	if DevHooks.has("flora-regions"):
		regions_report(p_so)
	if DevHooks.has("verdure-bench"):
		bench(p_so)
	if not (DevHooks.has("green-pace") or DevHooks.has("green-pace-lone") or DevHooks.has("green-pace-area")):
		return
	var gp := GreenPace.new()
	gp.name = "GreenPace"
	gp.so = p_so
	p_so.add_child(gp)


func _ready() -> void:
	_max = DevHooks.get_f("green-pace-max", 1500.0)
	EventBus.hex_cleaned.connect(_on_cleaned)
	EventBus.hex_level_changed.connect(_on_level)
	_setup.call_deferred()


func _globe() -> OrbitPlanet:
	return so.get("globe") as OrbitPlanet


func _setup() -> void:
	var globe: OrbitPlanet = _globe()
	if DevHooks.has("green-pace-lone"):
		var a: PackedStringArray = DevHooks.get_s("green-pace-lone", "0,0").split(",")
		var c: int = _lone_cell(globe.grid.cell_at(globe.terrain.local_to_dir(globe.start_cell(), float(a[0]), float(a[1]))))
		LifeDev.clean_cells(so, PackedInt32Array([c]), 1)
		_watch(c, "lone")
	if DevHooks.has("green-pace-area"):
		var a: PackedStringArray = DevHooks.get_s("green-pace-area", "0,0").split(",")
		var c: int = globe.grid.cell_at(globe.terrain.local_to_dir(globe.start_cell(), float(a[0]), float(a[1])))
		var rings: int = int(a[2]) if a.size() > 2 else 3
		LifeDev.clean_cells(so, globe.grid.cells_around(c, rings), 1)
		_watch(c, "area0")
		for n: int in globe.grid.neighbors(c):
			_watch(n, "area1")
	for c: int in watch:
		print("[greenpace] watch %d %s: clean share of neighbours %.2f, state %d" % [c, watch[c]["tag"], _share(c), globe.cells.state[c]])


## The nearest land cell with junk on it and on all its neighbours (a hex cleaned on its own).
func _lone_cell(from: int) -> int:
	var globe: OrbitPlanet = _globe()
	for c: int in globe.grid.cells_around(from, 12):
		if globe.cells.state[c] != 0 or globe.cells.has_flag(c, SphereCells.F_SITE):
			continue
		var ok: bool = true
		for n: int in globe.grid.neighbors(c):
			if globe.cells.state[n] != 0:
				ok = false
				break
		if ok:
			return c
	return from


func _on_cleaned(hid: int, _p: Vector3, _b: BigNum) -> void:
	if DevHooks.has("green-pace") and not watch.has(hid):
		_watch(hid, "play")


func _on_level(hid: int, level: int) -> void:
	if not watch.has(hid):
		return
	var e: Dictionary = watch[hid]
	var lv: Dictionary = e["lv"]
	for l: int in LEVELS:
		if level >= l and not lv.has(l):
			lv[l] = t - float(e["t0"])
			(e["share"] as Dictionary)[l] = _share(hid)
			if str(e["tag"]) != "play":
				var g: Garden = (so.get("w") as Node).get("garden") as Garden
				var planted: int = 0
				for sl: int in g.hex_slots.get(hid, PackedInt32Array()) if g else PackedInt32Array():
					planted += 1 if g.slot_species[sl] >= 0 else 0
				print("[greenpace] %d %s level %d at %.0f s (neighbours clean %.2f, soil %d, plants %d, life %.2f)" % [hid, e["tag"], l, lv[l], _share(hid),
					g.soil_count(hid) if g else -1, planted, float(g.hex_life.get(hid, 0.0)) if g else -1.0])


func _share(c: int) -> float:
	var w: Node = so.get("w")
	return AutoGrow.clean_share(w.field, c)


## The mask at SAMPLES points of the cell (what CellVerdure's spots read).
func _watch(c: int, tag: String) -> void:
	var globe: OrbitPlanet = _globe()
	var up: Vector3 = globe.grid.centers[c]
	var f: Basis = SphereGrid.frame(up)
	var hex_r: float = float(globe.grid.hex_metrics().get("corner_m", 5.8)) * 0.92
	var rng := RandomNumberGenerator.new()
	rng.seed = c
	var masks := PackedFloat32Array()
	for k: int in SAMPLES:
		var a: float = rng.randf() * TAU
		var off := Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * hex_r
		var d: Vector3 = (up + (f.x * off.x + f.z * off.y) / globe.terrain.R).normalized()
		masks.append(CellVerdure.mask(globe.terrain.ground(d)))
	watch[c] = {"tag": tag, "t0": t, "masks": masks, "grass": -1.0, "patch": -1.0, "lv": {}, "look": {}, "share": {}}


func _process(delta: float) -> void:
	if _done:
		return
	t += delta
	_tick += delta
	if _tick < 1.0:
		return
	_tick = 0.0
	var globe: OrbitPlanet = _globe()
	var all_done: bool = not watch.is_empty()
	for c: int in watch:
		var e: Dictionary = watch[c]
		var since: float = t - float(e["t0"])
		var g: float = float(globe.cells.green[c]) / 255.0
		var masks: PackedFloat32Array = e["masks"]
		var on: int = 0
		for m: float in masks:
			if CellVerdure.cover(g, m) > 0.05:
				on += 1
		var share: float = float(on) / float(masks.size())
		if float(e["grass"]) < 0.0 and share >= 0.05:
			e["grass"] = since
			if str(e["tag"]) != "play":
				print("[greenpace] %d %s first grass at %.0f s (green %.2f)" % [c, e["tag"], since, g])
		if float(e["patch"]) < 0.0 and share >= 0.3:
			e["patch"] = since
		if DevHooks.has("green-pace-log") and str(e["tag"]) != "play" and int(since) % 30 == 0:
			print("[greenpace] %d %s t=%.0f green %.2f state %d level %d grass share %.2f" % [c, e["tag"], since, g, globe.cells.state[c], globe.cells.level[c], share])
		var st: float = CellVerdure.stage_of(g)
		var look: Dictionary = e["look"]
		for l: int in LEVELS:
			if st >= float(l) - 0.05 and not look.has(l):
				look[l] = since
		if str(e["tag"]) != "play" and not (look.has(5) and (e["lv"] as Dictionary).has(5)):
			all_done = false
	if t >= _max or (all_done and not DevHooks.has("green-pace")):
		_done = true
		report()
		if DevHooks.has("green-pace-quit"):
			get_tree().quit()


func _fmt(v: Variant) -> String:
	return "-" if v == null or float(v) < 0.0 else "%.0f" % float(v)


static func _median(a: Array) -> float:
	if a.is_empty():
		return -1.0
	a.sort()
	return float(a[a.size() / 2])


func report() -> void:
	print("[greenpace] after %.0f game s; seconds after the hex went clean" % t)
	print("[greenpace] hex      tag    grass patch | Lv2  Lv3  Lv4  Lv5 | look2 look3 look4 look5")
	var groups: Dictionary = {}
	for c: int in watch:
		var e: Dictionary = watch[c]
		var lv: Dictionary = e["lv"]
		var look: Dictionary = e["look"]
		if str(e["tag"]) != "play":
			print("[greenpace] %-8d %-6s %5s %5s | %4s %4s %4s %4s | %5s %5s %5s %5s" % [c, e["tag"], _fmt(e["grass"]), _fmt(e["patch"]),
				_fmt(lv.get(2)), _fmt(lv.get(3)), _fmt(lv.get(4)), _fmt(lv.get(5)), _fmt(look.get(2)), _fmt(look.get(3)), _fmt(look.get(4)), _fmt(look.get(5))])
			continue
		# play: grouped by how much of the neighbourhood was clean when the hex reached Grassy
		var sh: float = float((e["share"] as Dictionary).get(2, _share(c)))
		var key: String = "play_area" if sh >= 0.67 else ("play_edge" if sh >= 0.34 else "play_lone")
		if not groups.has(key):
			groups[key] = {"n": 0, "grass": [], "patch": [], 2: [], 3: [], 4: [], 5: [], "l2": [], "l3": [], "l4": [], "l5": []}
		var gr: Dictionary = groups[key]
		gr["n"] = int(gr["n"]) + 1
		for k: String in ["grass", "patch"]:
			if float(e[k]) >= 0.0:
				(gr[k] as Array).append(float(e[k]))
		for l: int in LEVELS:
			if lv.has(l):
				(gr[l] as Array).append(float(lv[l]))
			if look.has(l):
				(gr["l%d" % l] as Array).append(float(look[l]))
	for key: String in groups:
		var gr: Dictionary = groups[key]
		var cnt: String = "%d/%d/%d/%d" % [(gr[2] as Array).size(), (gr[3] as Array).size(), (gr[4] as Array).size(), (gr[5] as Array).size()]
		print("[greenpace] %-9s n=%-4d %5s %5s | %4s %4s %4s %4s | %5s %5s %5s %5s  (medians; reached Lv2..5: %s)" % [key, gr["n"],
			_fmt(_median(gr["grass"])), _fmt(_median(gr["patch"])), _fmt(_median(gr[2])), _fmt(_median(gr[3])), _fmt(_median(gr[4])), _fmt(_median(gr[5])),
			_fmt(_median(gr["l2"])), _fmt(_median(gr["l3"])), _fmt(_median(gr["l4"])), _fmt(_median(gr["l5"])), cnt])


## Each base: its id, town look, the plant community at its pad and 300 m out, and the land
## (biome) shares within 300 m (`[flora]` lines).
static func regions_report(so: Node) -> void:
	var globe: OrbitPlanet = so.get("globe")
	var cv: CellVerdure = (so.get("w") as Node).get_node_or_null("CellVerdure") as CellVerdure
	if cv == null or cv.regions == null:
		print("[flora] no CellVerdure")
		return
	for s: Dictionary in globe.sites:
		var i: int = int(s["index"])
		var e: Dictionary = HubPlan.entry(LifeCfg.planet_id, i)
		var hub: int = int(s["cell"])
		var counts: Dictionary = {}
		var n: int = 0
		var mains: Dictionary = {}
		for c: int in globe.grid.cells_around(hub, 30):
			if globe.cells.state[c] == 5:
				continue
			n += 1
			var b: String = PlanetData.BIOMES[globe.cells.biome[c]]
			counts[b] = int(counts.get(b, 0)) + 1
			var reg: Dictionary = cv.region_of(c)
			var nm: String = str(cv.regions.comms[FloraRegions.main_of(reg)]["name"])
			mains[nm] = int(mains.get(nm, 0)) + 1
		var land: Array[String] = []
		for b: String in counts:
			land.append("%s %d%%" % [b, int(100.0 * counts[b] / maxf(n, 1))])
		var grow: Array[String] = []
		for nm: String in mains:
			grow.append("%s %d%%" % [nm, int(100.0 * mains[nm] / maxf(n, 1))])
		print("[flora] site %d %s (%s): grows %s | land %s" % [i, e.get("id", "?"), e.get("town", "?"), ", ".join(grow), ", ".join(land)])


## CellVerdure's cost: every land cell within RINGS (default 6) of Lumi is cleaned and set to each
## level in turn; its plants are written cold (spot search, regions) and warm (rewrite only).
static func bench(so: Node) -> void:
	await so.get_tree().process_frame
	await so.get_tree().process_frame
	var globe: OrbitPlanet = so.get("globe")
	var w: Node = so.get("w")
	var cv: CellVerdure = w.get_node_or_null("CellVerdure") as CellVerdure
	var hl: HexLevels = w.get("hex_levels") as HexLevels
	var patch: Node3D = w.get("patch")
	var list: PackedInt32Array = globe.grid.cells_around(globe.cell_at(patch.global_position), int(DevHooks.get_f("verdure-bench", 6.0)))
	cv.instant = true
	LifeDev.clean_cells(so, list, 1)
	cv.set("_lumi_cell", -1)
	cv.call("_track")
	var zone: Dictionary = cv.get("_zone")
	for lv: int in range(1, 6):
		for c: int in list:
			if CellVerdure.target_of(globe.cells.state[c], 1, globe.cells.flags[c]) <= 0.0:
				continue
			if hl and hl.levels.has(c):
				hl.levels[c] = lv
			globe.cells.set_level(c, lv)
		var out: Array[String] = []
		for pass_i: int in 2:
			if pass_i == 0:
				(cv.get("_cache") as Dictionary).clear()
				var reg: Variant = cv.get("_region")
				if reg is Dictionary:
					(reg as Dictionary).clear()
			var total: int = 0
			var mx: int = 0
			var n: int = 0
			for c: int in zone:
				if globe.cells.green[c] == 0:
					continue
				var t0: int = Time.get_ticks_usec()
				cv.call("_write_block", c)
				var dt: int = Time.get_ticks_usec() - t0
				total += dt
				mx = maxi(mx, dt)
				n += 1
			out.append("%s %d us (max %d, mean %d)" % ["cold" if pass_i == 0 else "warm", total, mx, total / maxi(n, 1)])
		var inst: int = 0
		var held: Dictionary = cv.get("_inst")
		for c: Variant in held:
			for k: Variant in held[c]:
				inst += (held[c][k] as PackedInt32Array).size()
		print("[greenpace] bench level %d: %d cells, %s, %d plants" % [lv, zone.size(), ", ".join(out), inst])
	so.get_tree().quit()
