class_name Bellford
extends Node
## Bellford, the start city on Verdance, and its river the Wend (data/bellford.json,
## docs/BELLFORD.md). Made by OrbitSites when the globe has a river (OrbitPlanet.bellford_v >= 1).
## - Banks: the land hexes within city_r_m of the start pad, split by the river into the west bank
##   (the pad's side) and the east bank (across the bridge). share(bank) = the cleaned part of it
##   (water and hub ground left out, as the HUD's planet %).
## - The bridge (BellfordBridge): broken until Lumi repairs it at the repair spot on its west end
##   (data cost, once the west bank is west_share clean). Repaired, its deck is land for Lumi
##   (Patch._water_at asks deck_at) and its colliders carry him over.
## - Flags for the story and missions (GameState.flags, saved with the game):
##     bellford_bridge_fixed  the bridge is repaired (also what rebuilds it fixed on a load)
##     bellford_banks_clean   both banks reached banks_goal (the short rocket's parts are found)
## - Static API for goals and other threads: Bellford.active(), share("west"|"east"),
##   bridge_fixed(), repair_spot() (world point), on_east(world point), deck_at(world point).
## Dev: --bellford-report prints [bellford] lines; --bellford-fix repairs the bridge at once;
## --bellford-at=bridge|east|west puts Lumi there once the world is up.

const POLL_S: float = 2.0
const FLAG_FIXED: String = "bellford_bridge_fixed"
const FLAG_BANKS: String = "bellford_banks_clean"

static var inst: Bellford = null

var so: SliceOrbit
var geo: Dictionary = {}
var bridge: BellfordBridge
var west_cells := PackedInt32Array()
var east_cells := PackedInt32Array()
var shares: Dictionary = {"west": 0.0, "east": 0.0}
var _t: float = 0.0
var _registered: bool = false


static func attach(p_so: SliceOrbit) -> Bellford:
	var g: OrbitPlanet = p_so.globe
	if g == null or g.bellford_v < 1 or g.bellford.is_empty():
		return null
	var b := Bellford.new()
	b.name = "Bellford"
	b.so = p_so
	b.geo = g.bellford
	p_so.w.add_child(b)
	return b


func _ready() -> void:
	inst = self
	_split_banks()
	_build_bridge()
	_measure()
	if DevHooks.has("bellford-fix"):
		_fix(true)
	if DevHooks.has("bellford-at"):
		_dev_place.call_deferred()
	if DevHooks.has("bellford-report"):
		report()
	if DevHooks.has("bellford-view"):
		_dev_view.call_deferred()
	if DevHooks.has("bellford-clip"):
		_dev_clip.call_deferred()


func _exit_tree() -> void:
	if inst == self:
		inst = null


# --- Static API --------------------------------------------------------------------------------------

static func active() -> bool:
	return inst != null and is_instance_valid(inst)


static func share(bank: String) -> float:
	return float(inst.shares.get(bank, 0.0)) if active() else 0.0


static func bridge_fixed() -> bool:
	return bool(GameState.flags.get(FLAG_FIXED, false))


static func repair_spot() -> Vector3:
	if not active() or inst.bridge == null:
		return Vector3.ZERO
	return inst.bridge.repair_anchor.global_position


static func on_east(p: Vector3) -> bool:
	if not active():
		return false
	return not BellfordRiver.west(inst.geo, BellfordRiver.to_site(inst.geo, p))


## Whether a world point is on the repaired bridge's deck (land for Lumi, not water).
static func deck_at(p: Vector3) -> bool:
	if not active() or inst.bridge == null or not bridge_fixed():
		return false
	return inst.bridge.on_deck(p)


static func cfgv(key: String, def: Variant) -> Variant:
	return BellfordRiver.cfg().get(key, def)


static func bcfg() -> Dictionary:
	return BellfordRiver.cfg().get("bridge", {})


# --- Banks -------------------------------------------------------------------------------------------

func _split_banks() -> void:
	var g: OrbitPlanet = so.globe
	var r: float = float(cfgv("city_r_m", 430.0))
	var ec: Dictionary = BellfordRiver.cfg().get("east_town", {})
	var reach: float = maxf(r, BellfordRiver.east_core(geo).length() + float(ec.get("houses_r_m", 230.0)))
	var wl: Array[int] = []
	var el: Array[int] = []
	for c: int in g.grid.cells_within(geo["c0"], reach):
		if g.cells.state[c] == 5 or (g.cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		var sp: Vector2 = BellfordRiver.to_site(geo, g.grid.centers[c])
		var near: bool = sp.length() <= r
		if BellfordRiver.west(geo, sp):
			if near:
				wl.append(c)
		elif near or BellfordRiver.in_east_town(geo, sp):
			el.append(c)
	west_cells = PackedInt32Array(wl)
	east_cells = PackedInt32Array(el)


func _share_of(list: PackedInt32Array) -> float:
	var cs: SphereCells = so.globe.cells
	var n: int = 0
	var ok: int = 0
	for c: int in list:
		if cs.state[c] == 5 or (cs.flags[c] & SphereCells.F_HUB) != 0:
			continue
		n += 1
		if not cs.is_dirty(c):
			ok += 1
	return float(ok) / maxf(1.0, float(n))


func _measure() -> void:
	shares["west"] = _share_of(west_cells)
	shares["east"] = _share_of(east_cells)
	var goal: float = float(cfgv("banks_goal", 0.35))
	if not bool(GameState.flags.get(FLAG_BANKS, false)) and float(shares["west"]) >= goal and float(shares["east"]) >= goal:
		GameState.flags[FLAG_BANKS] = true
		EventBus.toast.emit(tr("Both banks of Bellford are clean. There should be enough parts for a small rocket now."), "info")
		print("[bellford] both banks clean (west %.0f%%, east %.0f%%)" % [float(shares["west"]) * 100.0, float(shares["east"]) * 100.0])


func _process(delta: float) -> void:
	if not _registered:
		_register()
	_t += delta
	if _t < POLL_S:
		return
	_t = 0.0
	_measure()


# --- The bridge --------------------------------------------------------------------------------------

func _build_bridge() -> void:
	bridge = BellfordBridge.new()
	bridge.name = "WendBridge"
	so.w.add_child(bridge)
	bridge.setup(so.globe, geo, bridge_fixed())


func _register() -> void:
	var ia: Variant = so.w.get("interactables")
	if not (ia is Interactables) or bridge == null:
		return
	(ia as Interactables).register(bridge.repair_anchor, 3.2, prompt, use, func() -> bool: return not bridge_fixed())
	_registered = true


func cost() -> Dictionary:
	return bcfg().get("cost", {"parts": 25})


func west_needed() -> float:
	return float(bcfg().get("west_share", 0.2))


func prompt() -> String:
	if bridge_fixed():
		return ""
	if float(shares["west"]) < west_needed():
		return tr("Wend Bridge: clean this side of town first (%d%% of %d%%)") % [int(float(shares["west"]) * 100.0), int(round(west_needed() * 100.0))]
	return tr("E   Repair the Wend Bridge  (%s)") % Outposts.cost_text(cost())


func use() -> void:
	if bridge_fixed():
		return
	_measure()
	if float(shares["west"]) < west_needed():
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(prompt(), "info")
		return
	if not GameState.can_afford_all(cost()):
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(tr("Not enough to repair the bridge yet: %s") % Outposts.cost_text(cost()), "info")
		return
	GameState.spend_all(cost())
	_fix(false)


func _fix(instant: bool) -> void:
	GameState.flags[FLAG_FIXED] = true
	GameState.inc_stat("bellford_bridge")
	bridge.set_fixed(true, not instant)
	if not instant:
		Audio.play("clunk", 0.9, -4.0)
		EventBus.toast.emit(tr("The Wend Bridge is open. The east bank of Bellford is in reach."), "info")
	print("[bellford] bridge repaired")


# --- Dev ---------------------------------------------------------------------------------------------

func report() -> void:
	var br: Dictionary = geo.get("bridge", {})
	print("[bellford] river: %d hexes, t %.0f..%.0f m, middle %.0f m from the pad, half width %.0f m" % [int(geo.get("cells", 0)), float(geo.get("t0", 0.0)), float(geo.get("t1", 0.0)), float(geo.get("D", 0.0)), float(geo.get("hw", 0.0))])
	print("[bellford] banks: west %d hexes %.1f%% clean, east %d hexes %.1f%% clean (goal %.0f%%)" % [west_cells.size(), float(shares["west"]) * 100.0, east_cells.size(), float(shares["east"]) * 100.0, float(cfgv("banks_goal", 0.35)) * 100.0])
	print("[bellford] bridge: n %.1f..%.1f (water %.1f..%.1f), %s, repair spot %s" % [float(br.get("a", 0.0)), float(br.get("b", 0.0)), float(br.get("water_a", 0.0)), float(br.get("water_b", 0.0)), "fixed" if bridge_fixed() else "broken", str(repair_spot().snapped(Vector3.ONE * 0.1))])


## A world point at site metres (on the ground).
func world_at(p: Vector2) -> Vector3:
	return so.globe.terrain.ground(BellfordRiver.to_dir(geo, p))


func _dev_place() -> void:
	await get_tree().create_timer(1.0).timeout
	var patch: Patch = so.w.get("patch")
	if patch == null:
		return
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var T: Vector2 = geo["T"]
	var where: String = DevHooks.get_s("bellford-at", "bridge")
	var p: Vector2 = N * (float(br.get("a", 0.0)) - 6.0)
	if where == "east":
		p = N * (float(br.get("b", 0.0)) + 25.0)
	elif where == "west":
		p = N * (float(br.get("a", 0.0)) - 30.0)
	var at: Vector3 = world_at(p)
	var face: Vector3 = world_at(p + N * 5.0) - at
	patch.place_on_sphere(at + at.normalized() * 0.5, face)
	print("[bellford] Lumi placed at the %s (%s)" % [where, str(T)])


## --bellford-view=side|high|deck: a fixed camera on the bridge (frames and clips; rendered runs).
func _dev_view() -> void:
	await get_tree().create_timer(0.5).timeout
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var T: Vector2 = geo["T"]
	var mid: float = (float(br.get("a", 0.0)) + float(br.get("b", 0.0))) * 0.5
	var look: Vector3 = world_at(N * mid)
	var mode: String = DevHooks.get_s("bellford-view", "side")
	var from2: Vector2 = N * (float(br.get("a", 0.0)) - 10.0) + T * 38.0
	var lift: float = 9.0
	if mode == "high":
		from2 = N * (mid - 70.0) + T * 70.0
		lift = 55.0
	elif mode == "deck":
		from2 = N * (float(br.get("a", 0.0)) - 14.0) + T * 2.0
		lift = 3.2
		look = world_at(N * (float(br.get("b", 0.0)) + 30.0))
	elif mode == "east":
		from2 = N * (float(br.get("b", 0.0)) + 8.0) - T * 40.0
		lift = 10.0
	var from: Vector3 = world_at(from2)
	from += from.normalized() * lift
	var cam := Camera3D.new()
	cam.name = "BellfordView"
	cam.fov = 58.0
	so.w.add_child(cam)
	cam.global_position = from
	cam.look_at(look + look.normalized() * 2.0, from.normalized())
	cam.far = 4000.0
	cam.make_current()
	set_meta("view_cam", cam)
	print("[bellford] view %s from %s" % [mode, str(from.snapped(Vector3.ONE * 0.1))])


## --bellford-clip: in a rendered --fixed-fps run, the broken bridge, its repair (a calm settle) and
## Lumi walking over to the east bank, then quit. Use with --bellford-view and --write-movie.
func _dev_clip() -> void:
	var tree: SceneTree = get_tree()
	await tree.create_timer(DevHooks.get_f("bellford-clip", 3.0)).timeout
	var p: Patch = so.w.get("patch")
	var br: Dictionary = geo.get("bridge", {})
	var N: Vector2 = geo["N"]
	var west_end: Vector3 = world_at(N * (float(br["a"]) - 4.0))
	var east_end: Vector3 = world_at(N * (float(br["b"]) + 14.0))
	if p:
		p.place_on_sphere(west_end + west_end.normalized() * 0.4, east_end - west_end)
	await tree.create_timer(2.5).timeout
	_fix(false)
	await tree.create_timer(3.0).timeout
	if p:
		await WalkBellford._walk_to(tree, p, east_end, 16.0)
	await tree.create_timer(1.0).timeout
	tree.quit(0)
