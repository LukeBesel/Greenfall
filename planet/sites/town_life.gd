class_name TownLife
extends Node
## [v6life] A town's streets wake up block by block as Lumi cleans and plants them (owner item 58:
## the part the player cleans has to feel wonderful). One TownLife lives in each Verdance town
## (VerdanceSite) on the globe. For every city block it watches the globe cells in and round it
## (the block and half of each street beside it) and derives, from the cells alone:
##   clean   share of the block's land cells that are clean: facades and awnings lose their grime
##           and get their colour back, continuously;
##   stage 1 SWEPT  most of the block is clean (CLEAN_1): the first few windows glow at dusk;
##   stage 2 AWAKE  the block is clean (CLEAN_2): its street lamps flicker on, more windows;
##   stage 3 ALIVE  the block is clean and somebody planted there (PLANTED cells at Planted or
##           better): neon and shop signs and string lights flicker on, shop windows are lit, and
##           most windows glow at dusk.
## Blocks with no cleanable ground of their own (all yard or buildings) follow their neighbours.
## The look is in art/shaders/building_city.gdshader, which reads one texel per block from
## `life_tex` (R lit-window share, G clean, B stage / 3, A finished repairs); windows come on one by one because each
## has its own threshold. Lights go through StreetPower (planet/sites/site_power.gd asks
## lights_on()). Nothing is saved: it all derives from the cells' state and hex levels, so a
## loaded game shows what was earned, without the flicker.

## A repair is separate from lights or planting. Every cleanable cell
## must be clear. Only live changes send signals, even on a crew finish.
signal block_repaired(key: Vector2i)
signal repair_changed(key: Vector2i, repaired: bool)
signal stage_changed(key: Vector2i, stage: int)
## The first evaluation is in (a load, a town that streamed in): lights take their state at once.
signal settled

## The stage rules come from data/life.json "town" (core/life_cfg.gd); the values here are the fallbacks.
static var CLEAN_1: float = LifeCfg.num("town", "swept_at", 0.55)
static var CLEAN_2: float = LifeCfg.num("town", "awake_at", 0.9)
static var PLANTED: int = LifeCfg.integer("town", "planted_cells", 1)
## Share of windows lit at dusk per stage.
static var LIT: Array[float] = LifeCfg.floats("town", "lit_windows", [0.0, 0.07, 0.22, 0.5], 4)
const TownGardens := preload("res://planet/sites/town_gardens.gd")
const TEX_N: int = 16
const HALF: int = 8
## Seconds for a block's windows / colour to follow a change.
static var EASE_S: float = LifeCfg.num("town", "ease_s", 7.0)
static var REPAIR_S: float = LifeCfg.num("town", "repair_s", 2.4)
static var LAMP_STAGE: int = LifeCfg.integer("town", "lamps_at_stage", 2)
static var SIGN_STAGE: int = LifeCfg.integer("town", "signs_at_stage", 3)
const BLOCKS_PER_FRAME: int = 3
const WELCOME_END := 3.9

var site: VerdanceSite
var grid: SphereGrid
var cells: SphereCells
var hub_index: int = 0
var manager: SiteManager
var active: bool = true  # this town drives the shared building material (the nearest one does)
var stats: Dictionary = {"blocks": 0, "stage1": 0, "stage2": 0, "stage3": 0, "clean": 0.0}

var _keys: Array[Vector2i] = []
var edge_courts: Dictionary[Vector2i, Rect2] = {}
var _cells_of: Dictionary = {}  # key -> PackedInt32Array (every cell under the block's square)
## A street hex overlaps several squares. Assign repairs to the block
## containing its centre, so the last job never lives across the street.
## Blocks on a narrow shore without such centres use their touching land.
var _owner: Dictionary[int, Vector2i] = {}
var _progress: Dictionary[Vector2i, Vector2i] = {}
var _watch: Dictionary = {}  # cell -> true
var _stage: Dictionary = {}  # key -> int
var _want: Dictionary = {}  # key -> Vector3(lit, clean, stage / 3)
var _have: Dictionary = {}  # key -> Vector3 shown now
var _complete: Dictionary[Vector2i, bool] = {}
var _repairs: Dictionary[Vector2i, float] = {}
var _fitted: Dictionary[Vector2i, bool] = {}
var _survey_revision := -1
var _scan: int = 0  # blocks whose cells are mapped so far
var _dirty: bool = true
var _poll: float = 0.0
var _live: bool = false  # after the first evaluation: changes ease in and flicker
var _img: Image
var _tex: ImageTexture
var _night: float = 0.0
var _moving: bool = false
var _mean := Vector3.ZERO  # the town as a whole (its skyline past the pad follows this)
var _restored := false
var _wave := -1.0
var _origin := Vector2.ZERO


## Re-reads the stage rules for the current planet (LifeCfg.use_planet).
static func configure() -> void:
	CLEAN_1 = LifeCfg.num("town", "swept_at", CLEAN_1)
	CLEAN_2 = LifeCfg.num("town", "awake_at", CLEAN_2)
	PLANTED = LifeCfg.integer("town", "planted_cells", PLANTED)
	LIT = LifeCfg.floats("town", "lit_windows", LIT, 4)
	EASE_S = maxf(0.1, LifeCfg.num("town", "ease_s", EASE_S))
	REPAIR_S = maxf(0.1, LifeCfg.num("town", "repair_s", 2.4))
	LAMP_STAGE = LifeCfg.integer("town", "lamps_at_stage", LAMP_STAGE)
	SIGN_STAGE = LifeCfg.integer("town", "signs_at_stage", SIGN_STAGE)


static func attach(vs: VerdanceSite, p_grid: SphereGrid, p_cells: SphereCells, hub_i: int, sm: SiteManager = null) -> TownLife:
	var old: Node = vs.get_node_or_null("TownLife")
	if old:
		old.free()
	if vs.layout == null or vs.layout.wild or DevHooks.has("life-off"):
		return null
	configure()
	var tl := TownLife.new()
	tl.name = "TownLife"
	tl.site = vs
	tl.grid = p_grid
	tl.cells = p_cells
	tl.hub_index = hub_i
	tl.manager = sm
	vs.add_child(tl)
	if vs.city and vs.city.layout:
		vs.city.watch_repairs(tl)
	return tl


## The round pad trims whole lots where its edge cuts a corner. The
## outskirts skip these same lots. Survey the space inside the bend without
## adding buildings, changing the layout seed or blocking the crossing.
func _map_courts() -> void:
	var reach := floori(site.town_r / CityLayout.PITCH)
	var half := (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5 - CityLayout.WALK_W
	for x: int in range(-reach, reach + 1):
		for z: int in range(-reach, reach + 1):
			var key := Vector2i(x, z)
			if x == 0 or z == 0 or site.layout.blocks.has(key):
				continue
			if not site.layout.blocks.has(Vector2i(x - signi(x), z)) or not site.layout.blocks.has(Vector2i(x, z - signi(z))):
				continue
			var center := Vector2(key) * CityLayout.PITCH
			var radius := (site.town_r - center.length() - 0.5) / sqrt(2.0)
			if radius < 3.5 or (center.abs() + Vector2.ONE * half).length() <= site.town_r:
				continue
			var court := Rect2(center, Vector2.ZERO).grow(radius)
			if not site._lane_blocks(center, radius * sqrt(2.0)) and site._wet_share(court.grow(0.5), 2.0) == 0.0:
				edge_courts[key] = court


func _ready() -> void:
	_map_courts()
	for key: Vector2i in site.layout.blocks.keys() + edge_courts.keys():
		if absi(key.x) < HALF and absi(key.y) < HALF:
			_keys.append(key)
			_stage[key] = 0
			_complete[key] = false
			_repairs[key] = 0.0
			_want[key] = Vector3.ZERO
			_have[key] = Vector3.ZERO
	_img = Image.create(TEX_N, TEX_N, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_img)
	cells.cell_changed.connect(_on_cell)
	stats["blocks"] = _keys.size()
	_bind_streets()
	_push_material()


func _exit_tree() -> void:
	if cells and cells.cell_changed.is_connected(_on_cell):
		cells.cell_changed.disconnect(_on_cell)
	for shared: ShaderMaterial in OutpostPad.loaded_decks() + [BuildingDetail.material(), BuildingDetail.ivy_material()]:
		if shared.get_shader_parameter("life_tex") == _tex:
			shared.set_shader_parameter("life_on", 0.0)
			shared.set_shader_parameter("life_tex", null)


func _on_cell(c: int) -> void:
	if _watch.has(c):
		_dirty = true


## Roads, crossings and pavement belong to this site, even when another
## town owns the shared facade material. They read the same small texture.
func bind_lots() -> void:
	for lot: Dictionary in site._lots:
		if lot.has("paving"):
			_bind_surface(lot["paving"])


func _bind_streets() -> void:
	bind_lots()
	if site.dressing:
		var puddles := site.dressing.get_node_or_null("Base/Puddles") as MultiMeshInstance3D
		if puddles:
			_bind_surface(puddles.material_override)
	var roads := site.get_node_or_null("Roads") as MeshInstance3D
	if roads:
		_bind_surface(roads.material_override)
	if site.city:
		_bind_surface(site.city.ground_material)
	if site.furniture:
		var paint := site.furniture.get_node_or_null("RoadPaint") as MeshInstance3D
		if paint:
			_bind_surface(paint.material_override)


func _bind_surface(material: Material) -> void:
	if material is ShaderMaterial:
		material.set_shader_parameter("life_tex", _tex)
		material.set_shader_parameter("life_on", 1.0)


## Clean and total eligible cells for the street block. Zero means
## no repair can be earned here, even if adjacent lamps have come on.
func block_counts(key: Vector2i) -> Vector2i:
	return _progress.get(key, Vector2i.ZERO)


## The Lens asks only about the street under Lumi. Recheck that block
## between polls so a crew pickup can retire the marker immediately.
func last_repair_cell(key: Vector2i) -> int:
	var count := block_counts(key)
	if count.y - count.x != 1 or cells == null or not _cells_of.has(key):
		return -1
	var touched := Vector2i.ZERO
	var owned := Vector2i.ZERO
	var last_touch := -1
	var last_owned := -1
	for i: int in _cells_of[key]:
		if i < 0 or i >= cells.n:
			return -1
		if cells.state[i] == 5 or cells.has_flag(i, SphereCells.F_HUB):
			continue
		if not _owner.has(i):
			return -1
		var clear := not cells.is_dirty(i)
		touched.y += 1
		touched.x += int(clear)
		if not clear:
			last_touch = i
		if _owner[i] == key:
			owned.y += 1
			owned.x += int(clear)
			if not clear:
				last_owned = i
	# As in evaluate(), a narrow shore borrows touching land only if
	# it has no eligible centres of its own, including already clean ones.
	if owned.y > 0:
		return last_owned if owned == count else -1
	return last_touch if touched == count else -1


func is_repaired(key: Vector2i) -> bool:
	return _complete.get(key, false)


func repaired_at(local: Vector3) -> bool:
	return is_repaired(site.layout.block_key_at(local.x, local.z))


func repair_mix(key: Vector2i) -> float:
	return smoothstep(0.0, 1.0, _repairs.get(key, 0.0))


## The stage (0..3) of the block a site-local point lies in or beside.
func stage_at(local: Vector3) -> int:
	return int(_stage.get(site.layout.block_key_at(local.x, local.z), 0))


## StreetPower's question for a light group: is the block round this light awake enough?
## Street lamps come on with the block clean; signs and string lights when it is planted too.
func lights_on(g: Dictionary) -> bool:
	var at: Vector3 = g["at"]
	return stage_at(at) >= (SIGN_STAGE if g.has("node") else LAMP_STAGE)


## (lit-window share, clean share, stage) a block with these counts gets.
static func rate(land: int, clean: int, planted: int) -> Vector3i:
	# x: stage, y: clean share in 1/1000
	if land <= 0:
		return Vector3i(-1, 0, 0)
	var share: float = float(clean) / float(land)
	var st: int = 0
	if share >= CLEAN_2:
		st = 3 if planted >= PLANTED else 2
	elif share >= CLEAN_1:
		st = 1
	return Vector3i(st, int(share * 1000.0), planted)


func _map_block(key: Vector2i) -> void:
	var c := Vector2(key) * CityLayout.PITCH
	var half: float = CityLayout.PITCH * 0.5
	var xf: Transform3D = site.global_transform
	var seen: Dictionary = {}
	var hint: int = -1
	var x: float = -half + 1.5
	while x < half:
		var z: float = -half + 1.5
		while z < half:
			if Vector2(c.x + x, c.y + z).length() <= site.town_r + 6.0:
				hint = grid.cell_at_from(xf * Vector3(c.x + x, 0.0, c.y + z), hint)
				seen[hint] = true
			z += 3.0
		x += 3.0
	var list := PackedInt32Array()
	var inv := xf.affine_inverse()
	var up := xf.basis.y.normalized()
	for i: int in seen:
		if i < 0:
			continue
		# Intersect the radial ray with this site's flat walk plane.
		var dir := grid.centers[i]
		var local := inv * (dir * (xf.origin.dot(up) / maxf(dir.dot(up), 0.001)))
		_owner[i] = site.layout.block_key_at(local.x, local.z)
		list.append(i)
		_watch[i] = true
	_cells_of[key] = list


## Re-derives every mapped block from its cells. Returns how many blocks changed stage.
func evaluate() -> int:
	_survey_revision = cells.survey_revision
	var changed: int = 0
	var repaired := 0
	var updates: Array[Vector2i] = []
	var open: Array[Vector2i] = []
	var sum: Array[int] = [0, 0, 0, 0]
	var clean_sum: float = 0.0
	var rated: int = 0
	for key: Vector2i in _cells_of:
		var land: int = 0
		var clean: int = 0
		var planted: int = 0
		var owned := Vector2i.ZERO
		for i: int in _cells_of[key]:
			if cells.state[i] == 5 or (cells.flags[i] & SphereCells.F_HUB) != 0:
				continue
			land += 1
			var clear := not cells.is_dirty(i)
			if _owner[i] == key:
				owned.y += 1
				if clear:
					owned.x += 1
			if clear:
				clean += 1
				if cells.level[i] >= 2:
					planted += 1
		# Only real, finished land counts. Borrowing a neighbour's lights
		# cannot repair an empty block, nor can a rounded percentage.
		var count := owned if owned.y > 0 else Vector2i(clean, land)
		_progress[key] = count
		var full := count.y > 0 and count.x == count.y
		if full:
			repaired += 1
		if full != _complete[key]:
			_complete[key] = full
			if _live:
				updates.append(key)
			if not _live or Settings.reduced_motion:
				_repairs[key] = float(full)
		# Keep the early street-light response to a shared crossing.
		# After the last job on this block, its facade is entirely clean.
		var r: Vector3i = rate(land, land if full else clean, planted)
		if r.x < 0:
			open.append(key)
			continue
		rated += 1
		clean_sum += float(r.y) / 1000.0
		changed += _set_block(key, r.x, float(r.y) / 1000.0)
	for key: Vector2i in open:  # no ground of its own: as awake as the blocks beside it
		var best: int = 0
		var cl: float = 0.0
		var n: int = 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _cells_of.has(key + d) and not (key + d) in open:
				best = maxi(best, int(_stage.get(key + d, 0)))
				cl += (_want[key + d] as Vector3).y
				n += 1
		changed += _set_block(key, best, cl / maxf(n, 1.0))
	for key: Vector2i in _stage:
		sum[int(_stage[key])] += 1
	stats["repaired"] = repaired
	stats["stage1"] = sum[1]
	stats["stage2"] = sum[2]
	stats["stage3"] = sum[3]
	stats["clean"] = snappedf(clean_sum / maxf(rated, 1.0), 0.01)
	if not _live:
		for key: Vector2i in _want:
			_have[key] = _want[key]
		_write_tex()
	if not updates.is_empty():
		_moving = true
		# All neighbours must have their new state before residents choose a home.
		for key: Vector2i in updates:
			repair_changed.emit(key, _complete[key])
			if _complete[key]:
				block_repaired.emit(key)
	return changed


func _set_block(key: Vector2i, st: int, clean: float) -> int:
	_want[key] = Vector3(LIT[st], clean, float(st) / 3.0)
	if int(_stage[key]) == st:
		return 0
	_stage[key] = st
	if _live:
		stage_changed.emit(key, st)
	return 1


## The town answers the six lights on the renewal title. Only inhabited
## windows light up. The block's grime, shutters and power remain earned.
func welcome_home(title: Control, at: Vector3) -> void:
	if not site.is_visible_in_tree():
		return
	var local := site.to_local(at)
	_origin = (Vector2(local.x, local.z) / CityLayout.PITCH).limit_length(3.0)
	_restored = true
	_wave = 1.8 if Settings.reduced_motion else 0.0
	title.tree_exiting.connect(_end_welcome, CONNECT_ONE_SHOT)
	_write_tex()
	_push_material()


func _end_welcome() -> void:
	_wave = -1.0
	if not is_inside_tree():
		return
	_write_tex()
	_push_material()


func _write_tex() -> void:
	var refit := not _live
	var sum := Vector3.ZERO
	var answer := smoothstep(0.0, 0.48, _wave) * (1.0 - smoothstep(2.3, WELCOME_END, _wave))
	for key: Vector2i in _have:
		var v: Vector3 = _have[key]
		if _restored and _stage[key] >= 2:
			v.x = minf(0.66, v.x + 0.09)  # a few more homes lit at dusk on later visits
			if answer > 0.0:
				var delay := Vector2(key).distance_to(_origin) * 0.21
				var front := smoothstep(delay, delay + 0.54, _wave)
				v.x = lerpf(v.x, lerpf(v.x * _night, 0.68, front), answer)
		var amount := repair_mix(key)
		if _fitted.get(key, false) != (amount >= 0.5):
			_fitted[key] = amount >= 0.5
			refit = true
		_img.set_pixel(key.x + HALF, key.y + HALF, Color(v.x, v.y, v.z, amount))
		sum += v
	_tex.update(_img)
	if refit:
		site.show_lot_repairs(self)
		if site.furniture:
			site.furniture.show_bin_repairs(self)
			site.furniture.show_vehicle_repairs(self)
	_mean = sum / maxf(_have.size(), 1.0)


## Always check ownership before a shared write. A skipped return flight,
## a streamed-in street or a welcome animation can fall between town polls.
func _push_material() -> void:
	if manager:
		active = manager.nearest == hub_index or (manager.nearest < 0 and hub_index == 0)
	if not active:
		return
	if site._lot_root and site._lot_root.has_node("YardPad"):
		_bind_surface(OutpostPad.deck_material("start" if site.site_id == "start_yard" else "generic"))
	var m: ShaderMaterial = BuildingDetail.material()
	_bind_surface(m)
	_bind_surface(BuildingDetail.ivy_material())
	# The glow travels past the neighbours to the distant towers. By
	# WREN's reply the ordinary day or night has taken over again.
	var fade := 1.0 - smoothstep(2.3, WELCOME_END, _wave)
	m.set_shader_parameter("life_night", maxf(_night, smoothstep(0.0, 0.48, _wave) * fade))
	# Outlying towers share dusk lighting across all street repair states.
	TownOutskirts.set_lighting(Vector3(_mean.x * 0.8, _mean.y, 0.0), maxf(_night, smoothstep(0.74, 1.6, _wave) * fade))


## How dark it is for the windows: they start to glow at dusk, before the street is black.
static func dusk(tod: float) -> float:
	return maxf(1.0 - smoothstep(0.2, 0.27, tod), smoothstep(0.71, 0.79, tod))


func _process(delta: float) -> void:
	if _scan < _keys.size():
		if not site.is_inside_tree():
			return
		for k: int in BLOCKS_PER_FRAME:
			if _scan < _keys.size():
				_map_block(_keys[_scan])
				_scan += 1
		if _scan < _keys.size():
			return
		_dirty = true
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		if manager:
			if manager.nearest == hub_index and not _restored and manager.planet_id == "verdance" \
					and Homeward.restored(0) and Homeward.beat_done(Homeward.GREEN_SHOWN):
				_restored = true
				if _live:
					_write_tex()
		# A save applied to existing cells refreshes the whole survey
		# without emitting thousands of individual change signals.
		if _dirty or _survey_revision != cells.survey_revision:
			_dirty = false
			var ht: int = Hitch.t()
			var n_changed: int = evaluate()
			Hitch.mark("town life", ht)
			if n_changed > 0:
				_moving = true
			if not _live:
				_live = true
				settled.emit()
		var w: Node = manager.globe.get_parent() if manager and manager.globe else get_tree().current_scene
		var sky: Variant = w.get("sky_director") if w else null
		_night = dusk(float((sky as Object).get("time_of_day"))) if sky is Object else 0.0
		_push_material()
		TownGardens.set_night(get_tree(), _night)
		_moving = _moving or _lagging()
	var relight := _wave >= 0.0 and _wave < WELCOME_END and not Settings.reduced_motion
	if relight:
		_wave += delta
	if _moving:
		var k: float = clampf(delta / EASE_S, 0.0, 1.0)
		var step := 1.0 if Settings.reduced_motion else delta / REPAIR_S
		var still: bool = true
		for key: Vector2i in _have:
			var goal := float(_complete[key])
			if _repairs[key] != goal:
				_repairs[key] = move_toward(_repairs[key], goal, step)
				still = false
			var h: Vector3 = _have[key]
			var t: Vector3 = _want[key]
			if h.is_equal_approx(t):
				continue
			_have[key] = Vector3(move_toward(h.x, t.x, k * 0.5), move_toward(h.y, t.y, k), move_toward(h.z, t.z, k * 2.0))
			still = false
		_moving = not still
		_write_tex()
	elif relight:
		_write_tex()
	if relight:
		_push_material()


func _lagging() -> bool:
	for key: Vector2i in _have:
		if not (_have[key] as Vector3).is_equal_approx(_want[key]):
			return true
	return false
