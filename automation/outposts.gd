class_name Outposts
extends Node3D
## Ruined frontier outposts that Patch repairs into extra depots (data/outposts.json).
## Each district has 3-4 at fixed, seeded spots on the outer hex rings (plan()). A ruin can be
## repaired (E at its kiosk) once its hex is mostly clean; repair costs cubes + building stock
## (Hub.pay) and plays a fast-build. A repaired outpost is a working scale (Depot in bare mode:
## same value logic + its level bonus), a Drip refill point (robots/water_net.gd) and a parking
## spot for idle robots; Haul Bugs deliver to the nearest working scale (robots/robot.gd, marked
## [outposts]). Upgrades: 2 = Big Skip, 3 = Recharge Pad (robots passing over run faster).
## State: GameState.world["outposts"] = {"levels": [lv per outpost]} (per district).
## Dev hooks: --outposts=repaired|all:L|I:L[+I:L]  pre-set levels (+ --outpost-clean clears their hexes); --outpost-spawn=N  put Patch
## in front of outpost N; --outpost-repair=N  play the repair sequence on N shortly after start.

const CFG_PATH: String = "res://data/outposts.json"

var world: Node
var cfg: Dictionary = {}
var spots: Array[Dictionary] = []
var items: Array[Outpost] = []
var _reported: bool = false

static var _cfg_cache: Dictionary = {}


static func load_cfg() -> Dictionary:
	if _cfg_cache.is_empty():
		_cfg_cache = Economy.read_json(CFG_PATH)
	return _cfg_cache


static func level_def(lv: int) -> Dictionary:
	for d: Dictionary in load_cfg().get("levels", []):
		if int(d["level"]) == lv:
			return d
	return {}


static func max_level() -> int:
	return (load_cfg().get("levels", []) as Array).size()


func _ready() -> void:
	add_to_group("outposts")


var building: bool = false  # [v6qa] still laying its outposts (HubFrame waits on it)


func setup() -> void:
	cfg = load_cfg()
	_globe = world.field is SphereField  # [orbB]
	building = true
	if _globe:  # [v6qa] the site scan spreads over frames in a hub switch (a play budget)
		spots = await plan_cells_async(self, world.field, frame_cells, cfg, hub_index)
	else:
		spots = plan(world.field, cfg)
	var lv: Array = levels()
	while lv.size() < spots.size():
		lv.append(0)
	_apply_dev_levels(lv)
	building = true  # [v6qa] in a hub switch (a play budget) one outpost a slice; without a budget all at once, as before
	for i: int in spots.size():
		await BuildBudget.check("outposts:ruin")
		var o := Outpost.new()
		add_child(o)
		if _globe:  # [orbB] frame-local, standing on the ground's own up
			o.transform = spots[i]["xf"]
		else:
			o.global_position = spots[i]["pos"]
			o.rotation.y = float(spots[i]["yaw"])
		o.setup(i, int(lv[i]), world)
		items.append(o)
		if _globe:
			_clear_heaps(o, i)
		if world.get("interactables") != null:
			world.interactables.register(o.anchor, 3.0, prompt.bind(i), use.bind(i), Callable(), prompt_cost.bind(i))
	building = false
	var where: Array[String] = []
	for sp: Dictionary in spots:
		where.append("hex%d@(%.0f,%.0f)" % [int(sp["hex"]), (sp["pos"] as Vector3).x, (sp["pos"] as Vector3).z])
	print("[outposts] %s %d: %d outposts %s levels %s" % ["hub" if _globe else "district", hub_index if _globe else GameState.current_hub, items.size(), " ".join(where), str(levels())])
	if DevHooks.has("outpost-spawn"):
		var k: int = clampi(int(DevHooks.get_f("outpost-spawn", 0.0)), 0, maxi(items.size() - 1, 0))
		if k < items.size() and world.get("patch") != null:
			var o: Outpost = items[k]
			world.patch.global_position = o.to_global(Vector3(DevHooks.get_f("outpost-dx", 1.2), 0.25, DevHooks.get_f("outpost-dist", 8.5)))
			world.patch.rotation.y = o.rotation.y + DevHooks.get_f("outpost-yaw", 0.0)
			if world.get("cam") != null:
				world.cam.yaw = world.patch.rotation.y
				world.cam.snap()
	if DevHooks.has("outpost-repair"):
		var r: int = int(DevHooks.get_f("outpost-repair", 0.0))
		get_tree().create_timer(DevHooks.get_f("outpost-repair-at", 3.0)).timeout.connect(func() -> void: repair(r, true, true))


## [v8fix] Nothing solid of the junk field wedged in among an outpost's ruin: a junk mound rolled
## under it (or a big junk piece lying in it) left Lumi-sized gaps between its collider and the
## ruin's, and the bot got boxed in there (by Gantry Works' outpost 0, v6pace run). The heaps
## round it go (SphereField.clear_piles_near, RUIN_CLEAR_M from its centre plus a heap's own size)
## and junk pieces keep off its footprint (RUIN_FOOT, a soft keep-out: pieces move off it, Lumi
## still walks there). The ruin reaches from the sign (-x) to the kiosk's fallen side (+x, ~6.2 m).
const RUIN_CLEAR_M: float = 6.5
const RUIN_FOOT := Rect2(-4.3, -3.6, 10.6, 7.0)


func _clear_heaps(o: Outpost, i: int) -> void:
	var f: SphereField = world.field as SphereField
	var p: Vector3 = o.global_position
	var changed: PackedInt32Array = f.clear_piles_near(p, RUIN_CLEAR_M)
	var v: Object = world.get("view")
	if v != null and v.has_method("piles_changed"):
		for c: int in changed:
			v.call("piles_changed", c)
	var ko: Object = f.keep_out.get_object() if f.keep_out.is_valid() else null
	if not (ko is YardKeepOut):
		return
	(ko as YardKeepOut).add_world("outpost%d_%d" % [hub_index, i], [[o.global_transform, RUIN_FOOT]], true)
	var g: Node = (v as Node).get_parent() if v is Node else null  # the globe (OrbitPlanet): its junk map follows the cell
	for c: int in f.grid.cells_within(p.normalized(), 9.0):
		if f.materialized[c] != 1:
			continue  # cells made later keep off it as they are laid
		var r: Array = f.relocate_blocked(c)
		if (r[0] as PackedInt32Array).is_empty() and (r[1] as PackedInt32Array).is_empty():
			continue
		if v != null:
			for pid: int in r[0]:
				v.call("move_piece", pid, f.piece_pos[pid])
			for pid: int in r[1]:
				v.call("hide_piece", pid)
		if g != null and g.has_method("write_cell"):
			g.call("write_cell", c)


func _process(_delta: float) -> void:
	# Dev runs (--robots / --outposts with --quit-after): report deliveries just before the end.
	if _reported or not (DevHooks.has("robots") or DevHooks.has("outposts")) or not DevHooks.has("quit-after"):
		return
	if DevHooks._elapsed >= DevHooks.get_f("quit-after", 5.0) - 1.0:
		_reported = true
		report()


## Per-depot delivery counts (dev runs).
func report() -> void:
	var main_n: int = int((world.depot as Depot).cashed) if world.get("depot") is Depot else 0
	var parts: Array[String] = ["main=%d" % main_n]
	for o: Outpost in items:
		parts.append("outpost%d(lv%d)=%d" % [o.index, o.level, o.scale_depot.cashed if o.scale_depot else 0])
	print("[outposts] bales cashed by depot: %s  outpost_bales stat=%d" % [" ".join(parts), int(GameState.stats.get("outpost_bales", 0.0))])


func _apply_dev_levels(lv: Array) -> void:
	if not DevHooks.has("outposts"):
		return
	var spec: String = DevHooks.get_s("outposts", "repaired")
	for tok: String in spec.split("+"):
		if tok == "repaired" or tok == "1":
			for i: int in lv.size():
				lv[i] = maxi(int(lv[i]), 1)
		elif tok.begins_with("all:"):
			for i: int in lv.size():
				lv[i] = clampi(int(tok.get_slice(":", 1)), 0, max_level())
		elif ":" in tok:
			var i2: int = int(tok.get_slice(":", 0))
			if i2 >= 0 and i2 < lv.size():
				lv[i2] = clampi(int(tok.get_slice(":", 1)), 0, max_level())
	var st: Dictionary = state()
	st["levels"] = lv.duplicate()
	for i: int in lv.size():
		if int(lv[i]) >= 1:
			_sweep(i)
			if DevHooks.has("outpost-clean"):  # also clear the whole hex, as a real repair would need
				for pid: int in world.field.hex_pieces[int(spots[i]["hex"])]:
					if world.field.piece_alive[pid] == 1:
						if world.has_method("collect_piece"):
							world.collect_piece(pid)
						else:
							world.field.remove_piece(pid)


static func of(n: Node) -> Outposts:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().get_first_node_in_group("outposts") as Outposts


static func _mgr(w: Node) -> Outposts:
	if w == null:
		return null
	var v: Variant = w.get("outposts")
	return v as Outposts if v is Outposts else null


func state() -> Dictionary:
	if _globe:  # [orbB] per hub: GameState.world["orbit_outposts"][hub] (the start site's dict)
		if not GameState.world.get("orbit_outposts") is Dictionary:
			GameState.world["orbit_outposts"] = {}
		var by_hub: Dictionary = GameState.world["orbit_outposts"]
		if not by_hub.get(str(hub_index)) is Dictionary:
			by_hub[str(hub_index)] = {}
		return by_hub[str(hub_index)]
	if not GameState.world.has("outposts") or not GameState.world["outposts"] is Dictionary:
		GameState.world["outposts"] = {}
	return GameState.world["outposts"]


func levels() -> Array:
	var out: Array = []
	for v: Variant in state().get("levels", []):
		out.append(int(v))
	return out


func level_of(i: int) -> int:
	var lv: Array = levels()
	return int(lv[i]) if i >= 0 and i < lv.size() else 0


func _set_level(i: int, lv: int) -> void:
	var arr: Array = levels()
	while arr.size() <= i:
		arr.append(0)
	arr[i] = lv
	state()["levels"] = arr


func repaired_count() -> int:
	var n: int = 0
	for v: int in levels():
		if v >= 1:
			n += 1
	return n


# --- Placement (pure, deterministic) -------------------------------------------------

## The district's outpost sites: [{pos, yaw, hex}]. Spread around the outer hex rings in
## seeded sectors, on open ground (no buildings, yard, water or road under the footprint).
static func plan(field: HexField, c: Dictionary = {}) -> Array[Dictionary]:
	if c.is_empty():
		c = load_cfg()
	var r := RandomNumberGenerator.new()
	r.seed = field.seed_value + 4242
	var cnt: Array = c.get("count", [3, 4])
	var n: int = r.randi_range(int(cnt[0]), int(cnt[1]))
	var foot: float = float(c.get("footprint", 3.6))
	var outer: int = field.radius
	var min_ring: int = maxi(1, outer - 1)
	# Best site in every frontier hex (seeded per hex, so it doesn't depend on the order).
	var sites: Array[Dictionary] = []
	for id: int in field.hex_count():
		var ring: int = Hex.distance(field.hex_axial[id], Vector2i.ZERO)
		if ring < min_ring or field.hex_hub[id] != 0 or field.is_water(id):
			continue
		var site: Dictionary = _site_in(field, id, foot, field.seed_value + 4242 + id * 31)
		if site.is_empty():
			continue
		site["ring"] = ring
		sites.append(site)
	var out: Array[Dictionary] = []
	if sites.is_empty():
		return out
	var a0: float = r.randf() * TAU
	var used: Dictionary = {}
	for k: int in n:
		var want: float = a0 + TAU * float(k) / float(n)
		var best: int = -1
		var best_s: float = INF
		for si: int in sites.size():
			var s: Dictionary = sites[si]
			if used.has(si):
				continue
			var p: Vector3 = s["pos"]
			var clash: bool = false
			for o: Dictionary in out:
				if Vector2(p.x - o["pos"].x, p.z - o["pos"].z).length() < foot * 4.0:
					clash = true
					break
			if clash:
				continue
			var da: float = absf(angle_difference(atan2(p.z, p.x), want))
			var score: float = da + (0.35 if int(s["ring"]) < outer else 0.0) + (0.25 if s.get("relaxed", false) else 0.0)
			if score < best_s:
				best_s = score
				best = si
		if best < 0:
			continue
		used[best] = true
		var pick: Dictionary = sites[best]
		var pp: Vector3 = pick["pos"]
		out.append({"pos": pp, "yaw": atan2(-pp.x, -pp.z), "hex": int(pick["hex"])})
	return out


static func _site_in(field: HexField, id: int, foot: float, seed_v: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var c: Vector3 = field.hex_center(id)
	for pass_i: int in 2:
		var relaxed: bool = pass_i == 1
		for attempt: int in 28:
			var off := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * field.hex_size * 0.42
			if attempt == 0:
				off = Vector3.ZERO
			var p: Vector3 = c + off
			if field.hex_at(p) != id:
				continue
			if _open(field, p, foot * (0.8 if relaxed else 1.0), relaxed):
				var y: float = clampf(field.layout.height_at(p.x, p.z), 0.0, 0.3) if field.layout else 0.0
				return {"pos": Vector3(p.x, y, p.z), "hex": id, "relaxed": relaxed}
	return {}


static func _open(field: HexField, p: Vector3, foot: float, relaxed: bool) -> bool:
	var probes: Array[Vector3] = [Vector3.ZERO]
	for k: int in 8:
		var a: float = TAU * k / 8.0
		probes.append(Vector3(cos(a), 0, sin(a)) * foot)
		probes.append(Vector3(cos(a), 0, sin(a)) * foot * 0.5)
	for o: Vector3 in probes:
		var q: Vector3 = p + o
		var h: int = field.hex_at(q)
		if h < 0 or field.is_water(h) or field.hex_hub[h] == HexField.HEX_HUB:
			return false
		for lm: Dictionary in field.landmarks:
			if Vector2((lm["pos"] as Vector3).x - q.x, (lm["pos"] as Vector3).z - q.z).length() < 1.6:
				return false
		if field.layout == null:
			continue
		var s: int = field.layout.surface_at(q.x, q.z)
		if s == CityLayout.Surface.BUILDING or s == CityLayout.Surface.YARD:
			return false
		# Never block a road: the centre and the inner ring stay off the carriageway always.
		if s == CityLayout.Surface.ROAD and (not relaxed or o.length() < foot * 0.6):
			return false
	return true


# --- Repair / upgrade ------------------------------------------------------------------

## Removed fraction of the outpost's hex (the repair gate).
func clean_fraction(i: int) -> float:
	if i < 0 or i >= spots.size():
		return 0.0
	var fraction: float = world.field.removed_fraction(int(spots[i]["hex"]))
	# A distant crew writes the remaining 10% into a PackedFloat32Array.
	# That reads back as 0.10000000149. Keep the sign and the payment at 90%.
	var threshold := clean_needed()
	return threshold if absf(fraction - threshold) < 0.00000001 else fraction


func clean_needed() -> float:
	return float(cfg.get("clean_needed", 0.9))


func repair_cost(_i: int = 0) -> Dictionary:
	var base: Dictionary = cfg.get("repair_cost", {})
	var m: float = pow(float(cfg.get("repair_growth", 1.6)), repaired_count())
	var out: Dictionary = {}
	for k: String in base:
		out[k] = ceilf(float(base[k]) * m)
	return out


func upgrade_cost(i: int) -> Dictionary:
	return level_def(level_of(i) + 1).get("cost", {})


## "" when outpost i can be repaired now, else why not.
func repair_block(i: int) -> String:
	if i < 0 or i >= spots.size():
		return tr("No outpost.")
	if level_of(i) >= 1:
		return tr("Already repaired.")
	if items.size() > i and items[i].busy:
		return tr("Building.")
	if clean_fraction(i) < clean_needed():
		return tr("Clear the trash around it first (%d%% of %d%%).") % [int(clean_fraction(i) * 100.0), int(clean_needed() * 100.0)]
	if not Hub.can_pay(repair_cost(i)):
		return tr("Not enough %s or parts.") % Currencies.local_unit()  # [money] [planets-money] the planet's money
	return ""


func upgrade_block(i: int) -> String:
	if i < 0 or i >= spots.size():
		return tr("No outpost.")
	var lv: int = level_of(i)
	if lv < 1:
		return tr("Repair it first.")
	if lv >= max_level():
		return tr("Fully upgraded.")
	if items.size() > i and items[i].busy:
		return tr("Building.")
	if not Hub.can_pay(upgrade_cost(i)):
		return tr("Not enough %s or parts.") % Currencies.local_unit()  # [money] [planets-money] the planet's money
	return ""


func repair(i: int, animate: bool = true, free: bool = false) -> bool:
	if not free and repair_block(i) != "":
		return false
	if i < 0 or i >= spots.size() or level_of(i) >= 1:
		return false
	if not free and not Hub.pay(repair_cost(i)):
		return false
	_set_level(i, 1)
	_sweep(i)
	GameState.inc_stat("outposts_repaired")
	if i < items.size():
		Audio.play("buy", 1.0, -2.0)
		items[i].set_level(1, animate, func() -> void:
			# [v10guide] critic 20: the Haul Bugs are named only once the player can have them
			if Research.robot_unlocked("haulbug"):
				EventBus.toast.emit(tr("Outpost %d repaired: a new scale for your Haul Bugs.") % (i + 1), "story")
			else:
				EventBus.toast.emit(tr("Outpost %d repaired: a new scale for your bales.") % (i + 1), "story")
			Vfx.float_text(items[i].pad_world() + Vector3(0, 2.4, 0), tr("OUTPOST ONLINE"), Color(0.6, 1.0, 0.65), 1.6, 2.0)
			if world.get("wren") != null:
				world.wren.say("outpost_repaired", 1.0, true))
	return true


func upgrade(i: int, animate: bool = true, free: bool = false) -> bool:
	if not free and upgrade_block(i) != "":
		return false
	var lv: int = level_of(i)
	if lv < 1 or lv >= max_level():
		return false
	if not free and not Hub.pay(upgrade_cost(i)):
		return false
	_set_level(i, lv + 1)
	GameState.inc_stat("outposts_upgraded")
	if lv + 1 >= 3:
		GameState.inc_stat("outpost_pads")
	if i < items.size():
		Audio.play("buy", 1.0, -2.0)
		var nm: String = tr(str(level_def(lv + 1).get("name", "")))
		items[i].set_level(lv + 1, animate, func() -> void:
			EventBus.toast.emit(tr("Outpost %d upgraded: %s. %s") % [i + 1, nm, tr(str(level_def(lv + 1).get("desc", "")))], "story")
			if world.get("wren") != null:
				world.wren.say("outpost_upgraded", 1.0, true))
	return true


## The repair crew clears the slab: junk still lying inside the footprint is collected.
func _sweep(i: int) -> void:
	if world == null or world.get("field") == null or i >= spots.size():
		return
	var f: HexField = world.field
	var p: Vector3 = to_global(spots[i]["pos"]) if _globe else spots[i]["pos"]  # [orbB]
	var foot: float = float(cfg.get("footprint", 3.6)) + 0.6
	for pid: int in f.pieces_within(p, foot):
		if f.piece_alive[pid] == 1 and not f.is_water(f.piece_hex[pid]):
			if world.has_method("collect_piece"):
				world.collect_piece(pid)
			else:
				f.remove_piece(pid)


static func cost_text(cost: Dictionary) -> String:
	return Currencies.cost_text(cost)  # [money] cubes / parts / seeds only


static func _bale_percent(lv: int) -> int:
	return roundi(float(level_def(lv).get("sell_bonus", 0.0)) * 100.0)


func prompt_cost(i: int) -> Dictionary:
	var lv := level_of(i)
	if lv <= 0:
		return repair_cost(i) if clean_fraction(i) >= clean_needed() else {}
	return upgrade_cost(i) if lv < max_level() else {}


func prompt(i: int) -> String:
	var lv: int = level_of(i)
	if lv <= 0:
		if clean_fraction(i) < clean_needed():
			return tr("E   Ruined outpost · clear its hex first (%d%% / %d%%)") % [int(clean_fraction(i) * 100.0), int(clean_needed() * 100.0)]
		return tr("E   Repair outpost · %s%s") % [cost_text(repair_cost(i)), "" if Hub.can_pay(repair_cost(i)) else tr("  (need more)")]
	if lv >= max_level():
		return tr("E   Outpost %d · %s · bales +%d%%") % [i + 1, tr(str(level_def(lv).get("name", ""))), _bale_percent(lv)]
	var cost := upgrade_cost(i)
	var offer := tr(str(level_def(lv + 1).get("name", "")))
	var before := _bale_percent(lv)
	var after := _bale_percent(lv + 1)
	# These are totals over the basic station. The last upgrade replaces
	# the Big Skip's bonus, so show the change before the player pays.
	if after > before:
		offer += " · " + tr("Bales +%d%%") % (before if before > 0 else after)
		if before > 0:
			offer += " → +%d%%" % after
	return tr("E   Upgrade outpost: %s · %s%s") % [offer, cost_text(cost), "" if Hub.can_pay(cost) else tr("  (need more)")]


## Clearing the hex leaves bales by the sign. The prompt offered the repair while a bale just set
## down could not be taken yet, and E then took the bale. A ruin that can be paid for now keeps E
## near its sign; from the rim even a bale lying on the sign can still be picked up.
## The same holds for a repaired outpost whose next upgrade can be paid for now (QA-007's open half:
## the prompt read "Upgrade outpost" and the press picked a bale up or set one down). The scale's
## pad lies outside this spot, so bales are still sold there as before.
static func at_repair_controls(p: Patch) -> bool:
	var m: Outposts = _mgr(p.world)
	if m == null:
		return false
	for o: Outpost in m.items:
		if not is_instance_valid(o) or not is_instance_valid(o.anchor) or not o.anchor.is_inside_tree():
			continue
		var offset := o.anchor.global_position - p.global_position
		if offset.length_squared() > 3.2 * 3.2 or offset.slide(p.up()).length() >= Patch.PICKUP_RANGE - 0.25:
			continue
		var ia := p.world.get("interactables") as Interactables
		# The same rule as prompt() and use(): "" when E would pay now (not mid-build, not fully upgraded).
		var why: String = m.repair_block(o.index) if m.level_of(o.index) <= 0 else m.upgrade_block(o.index)
		return ia != null and why == "" and ia.nearest(p.global_position).get("node") == o.anchor
	return false


func use(i: int) -> void:
	var lv: int = level_of(i)
	if lv <= 0:
		var why: String = repair_block(i)
		if why == "":
			repair(i)
		else:
			EventBus.toast.emit(tr("Outpost %d: %s") % [i + 1, why], "info")
			Audio.play("error", 1.0, -8.0)
	elif lv < max_level():
		var why2: String = upgrade_block(i)
		if why2 == "":
			upgrade(i)
		else:
			EventBus.toast.emit(tr("Outpost %d upgrade: %s") % [i + 1, why2], "info")
			Audio.play("error", 1.0, -8.0)
	else:
		EventBus.toast.emit(tr("Outpost %d: %s. Bales sell for +%d%% here; robots crossing the pad get a speed charge.") % [i + 1, tr(str(level_def(lv).get("name", ""))), _bale_percent(lv)], "info")


# --- Queries for robots, water, HUD and Command view -----------------------------------

func working() -> Array[Outpost]:
	var out: Array[Outpost] = []
	for o: Outpost in items:
		if o.working():
			out.append(o)
	return out


## [outposts] The scale a Haul Bug at `pos` should deliver to: the nearest working one.
static func nearest_depot(w: Node, pos: Vector3) -> Depot:
	var best: Depot = w.depot as Depot if w and w.get("depot") is Depot else null
	var m: Outposts = _mgr(w)
	if m == null:
		return best
	var best_d: float = OrbitUp.ground_dist(best.global_position, pos) if best else INF  # [orbB] (x/z on the flat game)
	for o: Outpost in m.working():
		var p: Vector3 = o.scale_depot.global_position
		var d: float = OrbitUp.ground_dist(p, pos)
		if d < best_d:
			best_d = d
			best = o.scale_depot
	return best


## A hand delivery can end at a repaired field scale. Compare against
## this town's yard, even though world.depot always belongs to Landing.
static func nearer_player_scale(w: Node, yard: FarYard) -> Depot:
	var posts := _mgr(w)
	if not is_instance_valid(posts) or posts.building:
		return null
	var pilot := w.get("patch") as Patch
	var site := maxi(0, yard.site()) if yard else 0
	if not pilot or not pilot.is_inside_tree() or pilot.carried.is_empty() or posts.hub_index != site:
		return null
	var base := yard.depot(site) if site > 0 else w.get("depot") as Depot
	if not is_instance_valid(base) or not base.is_inside_tree():
		return null
	var pos := pilot.global_position
	var distance := OrbitUp.ground_dist(pos, base.global_position)
	var best: Depot
	for post: Outpost in posts.items:
		if not is_instance_valid(post) or post.is_queued_for_deletion() or not post.working():
			continue
		var pad := post.scale_depot
		if not is_instance_valid(pad) or pad.is_queued_for_deletion() or pad.patch != pilot:
			continue
		if not pad.is_visible_in_tree() or not pad.is_physics_processing() or not pad.can_process():
			continue
		var d := OrbitUp.ground_dist(pos, pad.global_position)
		# The river's opposite bank can be close as the crow flies.
		if d >= distance or (site == 0 and Bellford.on_east(pos) != Bellford.on_east(pad.global_position)):
			continue
		distance = d
		best = pad
	return best


## True when `pos` is on a working outpost's scale plate (haulers leave those bales alone).
static func on_pad(w: Node, pos: Vector3) -> bool:
	var m: Outposts = _mgr(w)
	if m == null:
		return false
	for o: Outpost in m.items:
		if o.scale_depot and o.level >= 1 and o.scale_depot.pad_contains(pos):
			return true
	return false


## Park spot for an idle robot: in front of the nearest working outpost when that is closer than
## the base, else Vector3.INF.
static func idle_spot(w: Node, pos: Vector3, k: int) -> Vector3:
	var m: Outposts = _mgr(w)
	if m == null:
		return Vector3.INF
	var base_d: float = pos.distance_to(w.depot.global_position) if w.get("depot") != null else INF
	var best := Vector3.INF
	for o: Outpost in m.working():
		var d: float = pos.distance_to(o.global_position)
		if d < base_d:
			base_d = d
			best = o.idle_world(k)
	return best


## Speed factor for robot r: a Recharge Pad (level 3) charges any robot passing over it.
static func charge_mult(r: Node3D, w: Node, delta: float) -> float:
	var t: float = float(r.get_meta("charge_t", 0.0))
	var m: Outposts = _mgr(w)
	if m != null:
		var c: Dictionary = m.cfg
		var rad: float = float(c.get("charge_radius", 2.4))
		for o: Outpost in m.items:
			if o.level < 3 or o.busy:
				continue
			var cp: Vector3 = o.charger_world()
			if OrbitUp.ground_dist(cp, r.global_position) < rad:  # [orbB]
				if t < float(c.get("charge_s", 25.0)) - 1.0:
					Vfx.burst("sparkle", r.global_position + OrbitUp.up(r.global_position) * 0.7, Color(0.45, 0.9, 1.0), 0.6)
					Audio.play("chime", 1.6, -16.0)
				t = float(c.get("charge_s", 25.0))
				break
	if t <= 0.0:
		return 1.0
	t -= delta
	r.set_meta("charge_t", t)
	return float(m.cfg.get("charge_mult", 1.4)) if m else 1.4


## Refill points for Drips: the water drum at every working outpost (never runs dry).
func refill_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o: Outpost in working():
		out.append({"kind": "outpost", "pos": o.drum_world(), "index": o.index})
	return out


## Index of the outpost on hex h, or -1.
func outpost_on_hex(h: int) -> int:
	for i: int in spots.size():
		if int(spots[i]["hex"]) == h:
			return i
	return -1


## Short HUD note for the hex readout ("" if no outpost there).
func hex_note(h: int) -> String:
	var i: int = outpost_on_hex(h)
	if i < 0:
		return ""
	var lv: int = level_of(i)
	if lv <= 0:
		return tr("OUTPOST %d  RUINED · repair at %d%% clear") % [i + 1, int(clean_needed() * 100.0)]
	return tr("OUTPOST %d  %s") % [i + 1, tr(str(level_def(lv).get("name", ""))).to_upper()]


# --- [orbB] The globe: outposts per hub, in the hub frame (planet/orbit/hub_frame.gd) ------------

var hub_index: int = 0  # the hub whose outposts these are (set by the frame host)
var frame_cells := PackedInt32Array()  # that hub's region
var _globe: bool = false


## The hub's outpost sites, frame-local: [{pos, yaw, hex, xf}]. Like plan(): 3-4 ruins spread
## round the hub, on open cells just outside the hub site (its frontier), standing on the ground's
## up. Deterministic per planet seed and hub; the eggs avoid them (story/eggs.gd).
## [v6qa] plan_cells is the same for a hub every time (the eggs ask again
## to keep clear of the outposts): about 0.8 s for a hub region, three times per hub switch. The
## result is kept per field, hub and frame.
static var _plan_cache: Dictionary = {}


static func _plan_key(frame: Node3D, f: SphereField, cells: PackedInt32Array, hub: int) -> String:
	return "%d:%d:%d:%s" % [f.get_instance_id(), hub, cells.size(), str(frame.global_transform.origin.snapped(Vector3.ONE * 0.1))]


static func plan_cells(frame: Node3D, f: SphereField, cells: PackedInt32Array, c: Dictionary, hub: int) -> Array[Dictionary]:
	var key: String = _plan_key(frame, f, cells, hub)
	if _plan_cache.has(key):
		return (_plan_cache[key] as Array[Dictionary]).duplicate(true)
	var out: Array[Dictionary] = _plan_cells_now(frame, f, cells, c, hub)
	_plan_cache[key] = out.duplicate(true)
	return out


## [v6qa] plan_cells yielding to a BuildBudget between site checks (a hub switch in play).
static func plan_cells_async(frame: Node3D, f: SphereField, cells: PackedInt32Array, c: Dictionary, hub: int) -> Array[Dictionary]:
	var key: String = _plan_key(frame, f, cells, hub)
	if _plan_cache.has(key):
		return (_plan_cache[key] as Array[Dictionary]).duplicate(true)
	if c.is_empty():
		c = load_cfg()
	var foot: float = float(c.get("footprint", 3.6))
	var sites: Array[Dictionary] = []
	var t0: int = Time.get_ticks_usec()
	for id: int in cells:  # the site scan, a slice at a time (the slow part)
		if Time.get_ticks_usec() - t0 > 2000:
			await BuildBudget.check("outposts:plan")
			# This static scan can outlive its town on a scene change.
			# Leave no partial plan in the shared per-field cache.
			if not is_instance_valid(frame) or not frame.is_inside_tree():
				return []
			t0 = Time.get_ticks_usec()
		if f.hex_hub[id] != 0 or f.is_water(id) or f.cells.has_flag(id, SphereCells.F_SITE):
			continue
		var site: Dictionary = _site_cell(frame, f, id, foot, f.seed_value + 4242 + id * 31)
		if not site.is_empty():
			sites.append(site)
	var out: Array[Dictionary] = _plan_cells_now(frame, f, cells, c, hub, sites)
	_plan_cache[key] = out.duplicate(true)
	return out


## sites_in: the scan's results when the caller made them already (plan_cells_async).
static func _plan_cells_now(frame: Node3D, f: SphereField, cells: PackedInt32Array, c: Dictionary, hub: int, sites_in: Variant = null) -> Array[Dictionary]:
	if c.is_empty():
		c = load_cfg()
	var r := RandomNumberGenerator.new()
	r.seed = f.seed_value + 4242 + hub * 613
	var cnt: Array = c.get("count", [3, 4])
	var n: int = r.randi_range(int(cnt[0]), int(cnt[1]))
	var foot: float = float(c.get("footprint", 3.6))
	var sites: Array[Dictionary] = []
	var d_min: float = INF
	for site: Dictionary in (sites_in if sites_in != null else _scan_sites(frame, f, cells, foot)):
		var pl: Vector3 = site["pos"]
		site["d"] = Vector2(pl.x, pl.z).length()
		d_min = minf(d_min, float(site["d"]))
		sites.append(site)
	var out: Array[Dictionary] = []
	if sites.is_empty():
		return out
	var a0: float = r.randf() * TAU
	var used: Dictionary = {}
	var tr_: TargetReach = TargetReach.for_field(f)  # [v4world] #55: only sites Lumi can get to (not walled in by buildings, steep ground or water)
	var k: int = 0
	while k < n:
		var want: float = a0 + TAU * float(k) / float(n)
		var best: int = -1
		var best_s: float = INF
		for si: int in sites.size():
			if used.has(si):
				continue
			var p: Vector3 = sites[si]["pos"]
			var clash: bool = false
			for o: Dictionary in out:
				if Vector2(p.x - o["pos"].x, p.z - o["pos"].z).length() < foot * 4.0:
					clash = true
					break
			if clash:
				continue
			var score: float = absf(angle_difference(atan2(p.z, p.x), want)) + (float(sites[si]["d"]) - d_min) / 30.0 \
				+ (0.25 if sites[si].get("relaxed", false) else 0.0)
			if score < best_s:
				best_s = score
				best = si
		if best < 0:
			k += 1
			continue
		used[best] = true
		var pp: Vector3 = sites[best]["pos"]
		if tr_ and tr_.reach(frame.to_global(pp)) != "":
			continue  # [v4world] this one is cut off: the next best for the same slot
		k += 1
		var yaw: float = atan2(-pp.x, -pp.z)  # facing the hub
		var up: Vector3 = (frame.global_basis.inverse() * f.up_at(frame.to_global(pp))).normalized()
		var bas: Basis = Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
		out.append({"pos": pp, "yaw": yaw, "hex": int(sites[best]["hex"]), "xf": Transform3D(bas, pp)})
	return out


static func _scan_sites(frame: Node3D, f: SphereField, cells: PackedInt32Array, foot: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: int in cells:
		if f.hex_hub[id] != 0 or f.is_water(id) or f.cells.has_flag(id, SphereCells.F_SITE):
			continue
		var site: Dictionary = _site_cell(frame, f, id, foot, f.seed_value + 4242 + id * 31)
		if not site.is_empty():
			out.append(site)
	return out


static func _site_cell(frame: Node3D, f: SphereField, id: int, foot: float, seed_v: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var c: Vector3 = frame.to_local(f.hex_center(id))
	for pass_i: int in 2:
		var relaxed: bool = pass_i == 1
		for attempt: int in 12:
			var p: Vector3 = c if attempt == 0 else c + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * f.hex_size * 0.42
			var wp: Vector3 = f.terrain.ground(frame.to_global(p).normalized())
			if f.hex_at(wp) != id:
				continue
			if _open_cells(frame, f, frame.to_local(wp), foot * (0.8 if relaxed else 1.0)):
				return {"pos": frame.to_local(wp), "hex": id, "relaxed": relaxed}
	return {}


static func _open_cells(frame: Node3D, f: SphereField, p: Vector3, foot: float) -> bool:
	for k: int in 9:
		var o: Vector3 = Vector3.ZERO if k == 8 else Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * foot
		var wq: Vector3 = frame.to_global(p + o)
		var h: int = f.hex_at(wq)
		if h < 0 or f.is_water(h) or f.hex_hub[h] != 0 or f.cells.has_flag(h, SphereCells.F_SITE):
			return false
		if f.keep_out.is_valid() and bool(f.keep_out.call(wq.normalized())):
			return false  # [v3city] inside a town building (the hubs' outskirts)
		for lm: Dictionary in f.landmarks:
			if OrbitUp.ground_dist(lm["pos"], wq) < 1.6:
				return false
	return true
