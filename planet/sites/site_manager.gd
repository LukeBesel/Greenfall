class_name SiteManager
extends Node3D
## [orbD] Every hub site on one walkable globe: builds each hub's prefab (PlanetEnvs.build_site)
## when Lumi comes within BUILD_R of it and frees it past FREE_R (only the near site is 3D, the
## rest is the far shell), clears junk under building footprints, keeps the `site_inv` shader
## global on the nearest site, and owns the hub-region bookkeeping:
## - planet % (owner decision Nov 8) = clean share of the cells within REGION_RINGS rings of each
##   BUILT hub (the start hub always counts). planet_fraction() is what the HUD shows.
## - growth: the rest of the globe greens slowly as hubs thrive. Each hub has a growth radius
##   (m) on top of its region that grows with the region's clean share; tick(dt) turns the junk
##   cells inside it into restored ground, a few per second, so the far shell and the survey
##   hologram (both read SphereCells) show it spreading.
## Use: var sm := SiteManager.new(); add_child(sm); sm.setup(globe_node, planet_id, sites_array).
## sites_array: SphereTerrain.reserve_site results, hub 0 first.

signal before_footprints
signal site_built(i: int, prefab: SitePrefab)
## Some anchors moved out of the prefab's geometry after the first physics frame (re-read them).
signal anchors_fixed(i: int, prefab: SitePrefab)
## Synchronous only. A prefab yard already waiting here can use this walk now.
signal landing_walk_ready(i: int, walk: SiteReach.LandingWalk)

const BUILD_R: float = 420.0
const FREE_R: float = 650.0
## Hub region: cells within this many rings of a hub count for planet % (10 m hexes: ~17 m a
## ring, so 18 rings ~ 310 m, ~1000 cells a hub).
const REGION_RINGS: int = 18
## Growth beyond the region: metres per unit of thriving per minute, and its cap.
const GROW_M_PER_MIN: float = 6.0
const GROW_MAX_M: float = 900.0
const RESTORED: int = 4

const PLAY_BUDGET_US: int = 4000  # [orbE] reach audit work per frame in play
const PLAY_SLICE_US: int = 6000  # [v3city] a hub town's build work per frame in play
## [v15qa] Audits (--site-reach, --target-reach) set this: the anchor fix after a build runs in one
## go instead of a few ms a frame. Spread over frames it took minutes where frames are slow (the
## target audit: 0.4 s a frame), and the audits measured a site whose probe was still running.
static var probe_at_once: bool = false
var probed: Dictionary = {}  # [orbE] hub index -> true once its footprint probe and anchor fix are done
## Continue can finish the saved yard before FarYard starts polling.
var _startup_walks: Dictionary = {}
var globe: Node3D
var planet_id: String = "verdance"
var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var sites: Array[Dictionary] = []
var prefabs: Array = []          # SitePrefab or null, per site
var roots: Array[Node3D] = []
var built: PackedByteArray        # hub built (counts for planet %); hub 0 always
var levels: PackedInt32Array      # base level per hub (1..5)
var growth_m: PackedFloat32Array  # growth radius past the region, per hub
var regions: Array[PackedInt32Array] = []
var nearest: int = -1
## Whose position streams the sites (Lumi); else globe.lumi, else the camera.
var focus_node: Node3D
var _region_of: Dictionary = {}   # cell -> hub (first hub wins)
# Only overlaps need a second entry. Planet totals still use the first
# owner while a local repair can use every cell in its own region.
var _extra_regions: Dictionary = {}
var _reg_cells: PackedInt32Array = PackedInt32Array()  # [perf] _region_of's keys, packed (planet_fraction)
var _reg_hub: PackedInt32Array = PackedInt32Array()    # their hubs
var _survey_revision := -1
var _survey_cells_id := 0
var _survey_all := false
var _survey_built := PackedByteArray()
var _survey_result := Vector2i.ZERO
# Last fully surveyed 8 m band. Recheck old saves once, even at the growth cap.
var _growth_band := PackedInt32Array()
const GROW_BATCH := 64
var _grow_acc: float = 0.0
var _poll: float = 0.0
var _building: BuildBudget
var _seed: int = 4471


func setup(p_globe: Node3D, p_planet: String, p_sites: Array[Dictionary], p_seed: int = 4471) -> void:
	globe = p_globe
	_survey_revision = -1
	_counted_revision = -1
	planet_id = p_planet
	grid = globe.get("grid")
	terrain = globe.get("terrain")
	cells = globe.get("cells")
	sites = p_sites
	_seed = p_seed
	var fld: Variant = globe.get("field")
	if fld is SphereField:  # [opus O031] a cell wholly under buildings is building ground, not a junk hex
		(fld as SphereField).empty_cell = _clear_cell
	prefabs.resize(sites.size())
	built = PackedByteArray()
	built.resize(sites.size())
	levels = PackedInt32Array()
	levels.resize(sites.size())
	levels.fill(1)
	growth_m = PackedFloat32Array()
	growth_m.resize(sites.size())
	_growth_band.resize(sites.size())
	_growth_band.fill(0)
	if sites.size() > 0:
		built[0] = 1
	for i: int in sites.size():
		var r := Node3D.new()
		r.name = "HubSite%d" % i
		add_child(r)
		roots.append(r)
		var c: int = int(sites[i]["cell"])
		var reg: PackedInt32Array = grid.cells_around(c, REGION_RINGS) if grid else PackedInt32Array()
		regions.append(reg)
		for k: int in reg:
			if not _region_of.has(k):
				_region_of[k] = i
			else:
				_extra_regions[Vector2i(k, i)] = true


func region_at(cell: int, preferred: int = -1) -> int:
	var owner := int(_region_of.get(cell, -1))
	if preferred >= 0 and preferred != owner and not _extra_regions.is_empty() \
			and _extra_regions.has(Vector2i(cell, preferred)):
		return preferred
	return owner


## Builds hub i's prefab now (normally done by distance). Returns it (await .rebuilt if not built).
## sync: build it in this frame even while a loading BuildBudget is open (a caller that needs its
## anchors right away, like the start site during the scene's _ready).
func build_hub(i: int, sync: bool = false, covered: bool = false) -> SitePrefab:
	if prefabs[i] != null:
		return prefabs[i]
	var budget: BuildBudget = BuildBudget.current
	if sync:
		BuildBudget.current = null
	var play: BuildBudget = null
	if not sync and budget == null and is_inside_tree():
		# [v3city] In play a hub town builds a few ms a frame (it was one long frame; the towns are
		# bigger now). The budget closes when the prefab is built.
		# A fully covered transfer can spend a larger slice on the new
		# town, while still yielding to animate the destination caption.
		play = BuildBudget.begin_play(get_tree(), 24000 if covered else PLAY_SLICE_US)
		_building = play
	if i > 0 and DevHooks.has("quit-mid-build") and is_inside_tree():  # [v6qa] dev: quit N frames into a hub town's build (the exit-134 repro)
		var qt: SceneTree = get_tree()
		var nq: int = int(DevHooks.get_f("quit-mid-build", 60.0))
		(func() -> void:
			for k: int in nq:
				await qt.process_frame
			print("[sites] dev: quitting %d frames into hub %d's build (built %s, at %s)" % [nq, i, str(prefabs[i] != null and prefabs[i].is_built), BuildBudget.last_at])
			if DevHooks.get_s("quit-mode", "") == "free":  # free the town mid-build, then quit 120 frames on
				set_process(false)
				free_hub(i)
				for k: int in 120:
					await qt.process_frame
			qt.quit()).call()
	var s: Dictionary = sites[i].duplicate()
	s["planet"] = planet_id
	s["hub_index"] = i
	s["seed"] = _seed
	# [v10ui] Critic 17: every far town's name board said "OLD TOWN" (no name reached the
	# dressing, which falls back to the start town's). Each base's sign shows its own name; the
	# start yard keeps "Old Town" (owner item 94).
	if i != 0 and str(s.get("name", "")) == "" and HubPlan.has_plan(planet_id):
		s["name"] = str(HubPlan.entry(planet_id, i).get("name", ""))
	s["water_fn"] = water_fn(i)  # [v3city] the town keeps its buildings, streets and props off the lake cells
	s["globe_ctx"] = {"terrain": terrain, "grid": grid, "cells": cells, "xf": sites[i]["transform"], "clear": _clear_cell, "keep_out": _keep_out(0)}  # [v3city] the outskirts
	var p: SitePrefab = PlanetEnvs.build_site(roots[i], s, levels[i], restoration_of(i))
	prefabs[i] = p
	if sync:
		BuildBudget.current = budget
	_watch_build(i, p, play)
	return p


## Only the first event ends a visit's build. The same prefab can then
## rebuild for a new level and leave while another town is going up.
func _watch_build(i: int, p: SitePrefab, play: BuildBudget) -> void:
	if p.is_built:
		_finish_build(i, p, play, true)
		return
	p.rebuilt.connect(_finish_build.bind(i, p, play, true), CONNECT_ONE_SHOT)
	p.tree_exiting.connect(_finish_build.bind(i, p, play, false), CONNECT_ONE_SHOT)


func _finish_build(i: int, p: SitePrefab, play: BuildBudget, completed: bool) -> void:
	var other := p.tree_exiting if completed else p.rebuilt
	var pending := _finish_build.bind(i, p, play, not completed)
	if other.is_connected(pending):
		other.disconnect(pending)
	if play != null and _building == play:
		_building = null
		if BuildBudget.current == play:
			BuildBudget.end()
	if completed and prefab(i) == p and not p.is_queued_for_deletion():
		_on_built(i, p)


## [v3city] func(x, z) -> bool: whether a site-local point of hub i lies on a water cell.
func water_fn(i: int) -> Callable:
	var xf: Transform3D = sites[i]["transform"]
	var g: SphereGrid = grid
	var cs: SphereCells = cells
	return func(x: float, z: float) -> bool:
		if g == null or cs == null:
			return false
		return cs.state[g.cell_at(xf * Vector3(x, 0.0, z))] == 5


## [v10base] The start hub is never freed. Its prefab carries the yard: the workbench, the trash
## bin, the lean-to, the pod, the Bot Bay and every yard machine are its children, built once by
## the slice at load. Freed with the town past FREE_R (a rocket hop to the next station), they
## were gone for good: the town came back on the return, the yard did not (owner playtest 3 #103:
## "I returned back and there is no workbench anymore"). Out of range it is only hidden.
func free_hub(i: int) -> void:
	if prefabs[i] == null or i == 0:
		return
	(prefabs[i] as Node).queue_free()
	prefabs[i] = null
	# A return flight builds a fresh town. Its colliders and station
	# anchors must pass their own checks before this pad is ready.
	probed.erase(i)
	_startup_walks.erase(i)


func prefab(i: int) -> SitePrefab:
	return prefabs[i] if i >= 0 and i < prefabs.size() else null


func _on_built(i: int, p: SitePrefab) -> void:
	var t0: int = Time.get_ticks_msec()
	_attach_power(i, p)
	var t1: int = Time.get_ticks_msec()
	_clear_footprints(i, p)
	if DevHooks.has("load-report"):  # [v3city]
		print("[sites] hub %d built: power %d ms, footprints %d ms" % [i, t1 - t0, Time.get_ticks_msec() - t1])
	_probe_footprints.call_deferred(i, p)
	site_built.emit(i, p)
	_let_lumi_out(p)
	p.rebuilt.connect(_let_lumi_out.bind(p))  # and after every level it goes up


## [bughunt] A base builds its new level where it stands, also round Lumi.
func _let_lumi_out(p: SitePrefab) -> void:
	if not is_inside_tree() or not is_instance_valid(focus_node):
		return
	var lumi := focus_node as Patch
	for k: int in 3:  # its colliders are in the physics space a frame later
		await get_tree().physics_frame
		if not _still_here(lumi, p):
			return
	while lumi.cine_hold:  # not in the middle of a scene
		await get_tree().process_frame
		if not _still_here(lumi, p):
			return
	if lumi.global_position.distance_to(p.global_position) < p.size_m:
		lumi.step_out_of_buildings()


# The hub and Lumi can both be replaced while the new colliders settle.
func _still_here(lumi: Variant, p: Variant) -> bool:
	return SiteReach._alive(self) and SiteReach._alive(lumi) and focus_node == lumi \
			and SiteReach._alive(p) and prefabs.has(p)


## Probe offsets inside a 10 m cell: the centre and six points 4 m out.
const PROBE: Array[Vector2] = [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(2, 3.5), Vector2(-2, 3.5), Vector2(2, -3.5), Vector2(-2, -3.5)]
const SOLID_ABOVE_M: float = 1.0


## Footprints for any planet's prefab (Anvil, Ochre, Tidewell, Rime build their own colliders):
## after a physics frame, rays come down onto the prefab's own bodies at a few points per site
## cell; a cell under something solid more than SOLID_ABOVE_M above the pad goes clean, so globe
## junk never sits inside a building. Returns the cells cleared.
func _probe_footprints(i: int, p: SitePrefab) -> int:
	if cells == null or not SiteReach._alive(self) or not SiteReach._alive(p) or prefab(i) != p:
		return 0
	# Behind the loading screen the world is disabled, which takes every body out of physics: a far base
	# was searched without its buildings after Continue and its yard was set out elsewhere, and the
	# home bases of planets 2 to 5 kept trash under their buildings and snow. Not the home of a town
	# planet: its footprints are cut piece by piece already (_clear_footprints).
	var held: Array[CollisionObject3D] = []
	if i > 0 or not PlanetCfg.uses_towns(planet_id):
		held = _hold_bodies(p)
	for k: int in 1 if held.is_empty() else 2:  # the signal comes before the step that takes them in
		await get_tree().physics_frame
		if not SiteReach._alive(self) or not SiteReach._alive(p) or prefab(i) != p:
			_let_bodies_go(held)
			return 0
	var n: int = probe_cells(i, p)
	if i == 0:  # the home yard keeps the layout it has always had: its search below runs as before
		_let_bodies_go(held)
	# [orbE] In play, a few ms a frame: a hub built as Lumi comes near is "constructing" for a
	# moment instead of freezing the game (the loading screen uses its own budget).
	SiteReach.play_budget(get_tree(), 0 if probe_at_once else PLAY_BUDGET_US)
	var tf: int = Time.get_ticks_msec()
	var f0: int = SiteReach.frames_yielded
	var walk: SiteReach.LandingWalk
	# Every prefab yard can consume this flood synchronously. LandingWalk
	# checks the collision scope, terrain, pose and pad before reusing it.
	if i > 0 and not PlanetCfg.uses_towns(planet_id):
		walk = SiteReach.LandingWalk.new()
	var moved: PackedStringArray = await SiteReach.fix_anchors(p, terrain, walk)  # [orbE] yields
	_let_bodies_go(held)
	if not SiteReach._alive(self) or not SiteReach._alive(p) or prefab(i) != p:
		return n  # the site (or the world) went away while the audit was spread over frames
	if DevHooks.has("load-report"):
		print("[sites] hub %d reach fix: %d ms over %d frames" % [i, Time.get_ticks_msec() - tf, SiteReach.frames_yielded - f0])
	print("[sites] %s hub %d (%s): %d junk cells under its buildings cleared%s" % [planet_id, i, p.site_id, n,
		"" if moved.is_empty() else ", anchors moved clear: " + ",".join(moved)])
	probed[i] = true  # [orbE] the loading screen waits for the start site's probe
	if walk and walk.terrain == terrain and prefab(i) == p:
		if not landing_walk_ready.has_connections() or (BuildBudget.active() and BuildBudget.current.play_slice_us == 0):
			walk.capture_bodies(p)
			_startup_walks[i] = walk
	if not moved.is_empty():
		anchors_fixed.emit(i, p)
	if walk and walk.terrain == terrain and prefab(i) == p:
		landing_walk_ready.emit(i, walk)
	return n


## Keeps a disabled site's bodies in physics; returns the ones it changed.
static func _hold_bodies(p: SitePrefab) -> Array[CollisionObject3D]:
	var out: Array[CollisionObject3D] = []
	if p.can_process():
		return out
	for b: Node in p.find_children("*", "PhysicsBody3D", true, false):
		var co := b as CollisionObject3D
		if co.disable_mode == CollisionObject3D.DISABLE_MODE_REMOVE:
			co.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
			out.append(co)
	return out


## Gives the bodies _hold_bodies kept their usual mode back.
static func _let_bodies_go(held: Array[CollisionObject3D]) -> void:
	for b: Variant in held:
		if is_instance_valid(b):
			(b as CollisionObject3D).disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
	held.clear()


func take_startup_walk(i: int) -> SiteReach.LandingWalk:
	var walk: SiteReach.LandingWalk = _startup_walks.get(i)
	_startup_walks.erase(i)
	return walk


func probe_cells(i: int, p: SitePrefab) -> int:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	if space == null:
		return 0
	var n: int = 0
	var ko: YardKeepOut = _keep_out(0)  # [v3city] every hub: the town outskirts' footprints are per piece too
	for c: int in sites[i]["cells"]:
		if not cells.is_dirty(c) and cells.state[c] != 0:
			continue
		var dir: Vector3 = grid.centers[c]
		var f: Basis = SphereGrid.frame(dir)
		for o: Vector2 in PROBE:
			var d: Vector3 = (dir + (f.x * o.x + f.z * o.y) / terrain.R).normalized()
			if ko and ko.blocks(d):
				continue  # [v1yard] the pad and its machines: no junk lands there anyway
			var g: Vector3 = terrain.ground(d)
			if _solid_above(space, p, g, d):
				_clear_cell(c)
				n += 1
				break
	return n


## [orbD] A stage restyled in place can add buildings (Ochre's stage 2): the cells under them go
## clean now, as the probe after a build at that stage would (else a reload clears a cell the save
## had dirty).
func _reprobe(i: int, p: SitePrefab) -> void:
	if cells == null or not is_inside_tree():
		return
	await get_tree().physics_frame
	if SiteReach._alive(self) and SiteReach._alive(p) and prefab(i) == p and cells != null:
		probe_cells(i, p)


func _solid_above(space: PhysicsDirectSpaceState3D, p: SitePrefab, g: Vector3, up: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(g + up * 60.0, g + up * SOLID_ABOVE_M)
	q.collision_mask = 0xFFFFFFFF
	var ex: Array[RID] = []
	for k: int in 6:
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return false
		var co: Object = hit["collider"]
		if co is Node and p.is_ancestor_of(co as Node):
			return true
		ex.append(hit["rid"])
	return false


func _clear_cell(c: int) -> void:
	cells.set_junk(c, 0.0)
	cells.set_state(c, 1)
	cells.set_flag(c, SphereCells.F_HUB)  # hub ground, saved with the cells: on reload the field counts it as hub, never as "cleaned"
	var field: Variant = globe.get("field")
	if field is SphereField:
		var f: SphereField = field
		f.hex_left[c] = 0.0
		if f.hex_hub[c] == 0:
			if f.counts_hex(c):  # [opus O038] a lake was never in the counts
				f.junk_hex_count -= 1
				if f.hex_clean[c] == 1:
					f.cleaned_count -= 1
			f.hex_hub[c] = 1
		f.hex_clean[c] = 1
		if f.materialized[c] == 1:  # a restyle in play: the trash it already showed goes too
			f.sweep_cell(c)


## [v1yard] The start yard's per-piece keep-out (OrbitPlanet.yard_keep_out), for hub 0 only.
func _keep_out(i: int) -> YardKeepOut:
	return globe.call("yard_keep_out") as YardKeepOut if i == 0 and globe.has_method("yard_keep_out") else null


## Junk never sits inside a building: cells whose centre falls in a footprint go clean.
func _clear_footprints(i: int, p: SitePrefab) -> void:
	if cells == null or p.content == null:
		return
	var rects: Array[Rect2] = []
	var small: Array[Rect2] = []
	for c: Node in p.content.get_children():
		if c.has_method("footprints"):
			rects.append_array(c.call("footprints"))
		if c.has_method("prop_rects"):
			small.append_array(c.call("prop_rects"))  # [v3city] parked wrecks and shelters
	if rects.is_empty():
		return
	# Preserve the pre-build survey once, never a transient count midway
	# through paving a building's footprint.
	before_footprints.emit()
	var ko: YardKeepOut = _keep_out(i)
	if ko:  # [v1yard] the start yard: pieces keep off the buildings one by one; only cells wholly under them go clean
		ko.add_footprints(rects)
		ko.add_footprints(small)
		var field: Variant = globe.get("field")
		for c: int in sites[i]["cells"]:
			if ko.cell_inside(grid, c):
				_clear_cell(c)
			elif field is SphereField and (field as SphereField).materialized[c] == 1:
				print("[sites] hub 0 cell %d already had its junk when the footprints came" % c)
		return
	var inv: Transform3D = (sites[i]["transform"] as Transform3D).affine_inverse()
	for c: int in sites[i]["cells"]:
		var lp: Vector3 = inv * terrain.ground(grid.centers[c])
		var q := Vector2(lp.x, lp.z)
		for r: Rect2 in rects:
			if r.grow(1.5).has_point(q):
				_clear_cell(c)
				break


# --- Per frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		var h: int = Hitch.t()
		_stream()
		Hitch.mark("site stream", h)
	_grow_acc += delta
	if _grow_acc >= 2.0:
		grow(_grow_acc)
		_grow_acc = 0.0


func _focus() -> Vector3:
	if focus_node and focus_node.is_inside_tree():
		return focus_node.global_position
	var l: Variant = globe.get("lumi") if globe else null
	if l is Node3D and (l as Node3D).is_inside_tree():
		return (l as Node3D).global_position
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.ZERO


func _stream() -> void:
	if sites.is_empty():
		return
	var p: Vector3 = _focus()
	if p == Vector3.ZERO:
		return
	var best: int = -1
	var best_d: float = INF
	for i: int in sites.size():
		var d: float = (sites[i]["transform"] as Transform3D).origin.distance_to(p)
		if d < best_d:
			best_d = d
			best = i
		if d < BUILD_R and prefabs[i] == null and _building == null:
			build_hub(i)
		elif i == 0 and prefabs[0] != null:  # [v10base] home is kept (free_hub): hidden while Lumi is far away
			var near_home: bool = d <= FREE_R
			if (prefabs[0] as Node3D).visible != near_home:
				(prefabs[0] as Node3D).visible = near_home
		elif d > FREE_R and prefabs[i] != null:
			free_hub(i)
	if best != nearest:
		nearest = best
		if prefabs[best] != null:
			point_shaders_at(prefabs[best])
		else:
			set_site_frame(sites[best]["transform"])


## Home remains built but hidden while Lumi is away. A short return can
## finish between two distance polls, including the first playable frames.
func activate_landing(i: int) -> void:
	var p := prefab(i)
	if not is_instance_valid(p) or not p.is_built or not p.is_inside_tree() or p.is_queued_for_deletion():
		return
	if i == 0:
		p.show()
	nearest = i
	point_shaders_at(p)


static func point_shaders_at(p: SitePrefab) -> void:
	set_site_frame(p.global_transform if p.is_inside_tree() else Transform3D.IDENTITY)
	# The first frame of a short flight must use the destination's repairs.
	# The previous town may still be alive until the end of this frame.
	if p.content:
		for child: Node in p.content.get_children():
			if child is VerdanceSite:
				var life := child.get_node_or_null("TownLife") as TownLife
				if life and life.is_node_ready():
					life._push_material()


## The `site_inv` shader global: world-space shader maths (city, deco, slab, mural, junk coat)
## run in this frame's local space. Identity = the flat game.
static func set_site_frame(xf: Transform3D) -> void:
	RenderingServer.global_shader_parameter_set("site_inv", Projection(xf.affine_inverse()))


func _exit_tree() -> void:
	set_site_frame(Transform3D.IDENTITY)


# --- Stage, planet %, growth ----------------------------------------------------------------

## Mean clean share of hub i's region (0..1).
func region_clean(i: int) -> float:
	var rc: Vector2i = region_counts(i)
	return float(rc.x) / maxf(1.0, float(rc.y))


## [v10ui] Hub i's region as (clean cells, cells that count): the one source for an area's % on the
## HUD, the rocket list and the map's progress card.
## Kept until the land changes: the regrowth and the base keepers ask it of every base every two
## seconds, 20,000 hexes in one frame on Anvil, for the same answer on a finished planet.
func region_counts(i: int) -> Vector2i:
	if cells == null or i >= regions.size():
		return Vector2i.ZERO
	if _counted_revision != cells.survey_revision or _counted_cells != cells.get_instance_id():
		_counted.clear()
		_counted_revision = cells.survey_revision
		_counted_cells = cells.get_instance_id()
	var kept: Array = _counted.get(i, [])
	if kept.is_empty() or not is_same(kept[1], regions[i]):  # a base's land can be given out anew
		kept = [_count_region(i), regions[i]]
		_counted[i] = kept
	return kept[0]


var _counted: Dictionary = {}  # hub -> [Vector2i, the region it was counted for]
var _counted_revision := -1
var _counted_cells := 0


func _count_region(i: int) -> Vector2i:
	var reg: PackedInt32Array = regions[i]
	var st: PackedByteArray = cells.state  # [perf] locals, is_dirty inlined (see planet_fraction)
	var fl: PackedByteArray = cells.flags
	var jk: PackedFloat32Array = cells.junk
	var hub_bit: int = SphereCells.F_HUB
	var left: float = SphereCells.CLEAN_LEFT
	var n: int = 0
	var ok: int = 0
	for c: int in reg:
		var s0: int = st[c]
		if s0 == 5:  # water
			continue
		if fl[c] & hub_bit:
			continue  # [v3city] hub ground (the yard, under the town's buildings): not a junk hex
		n += 1
		if not (s0 == 0 and jk[c] > left):  # not SphereCells.is_dirty
			ok += 1
	return Vector2i(ok, n)


## Restoration shown on hub i's prefab: its region's clean share.
func restoration_of(i: int) -> float:
	return region_clean(i)


func set_level(i: int, l: int) -> void:
	levels[i] = clampi(l, 1, 5)
	if prefabs[i] != null:
		(prefabs[i] as SitePrefab).set_stage(levels[i])
		_reprobe(i, prefabs[i])
	var sp: StreetPower = _power_of(i)
	if sp:
		sp.set_hub_level(levels[i], true)


## Street power per built site (planet/sites/site_power.gd): hub index -> StreetPower.
var power: Dictionary = {}


## [v6hubs] Hub i's street power if it is still alive. A hub freed and built again (a hop back
## home) left a freed object here, and `is` / `as` on it is a script error.
func _power_of(i: int) -> StreetPower:
	var v: Variant = power.get(i)
	if not is_instance_valid(v):
		power.erase(i)
		return null
	return v as StreetPower


func _attach_power(i: int, p: SitePrefab) -> void:
	if p.content == null:
		return
	var w: Node = globe.get_parent() if globe else null
	if w == null:
		return
	# The start site builds with the globe, before the slice makes its HexLevels: wait for them.
	for k: int in 600:
		if not is_inside_tree():
			return
		if w.get("hex_levels") is HexLevels:
			break
		await get_tree().process_frame
		# A player can leave the town, or the whole planet, during setup.
		if not SiteReach._alive(self) or not SiteReach._alive(w) or not SiteReach._alive(globe) \
				or globe.get_parent() != w or not SiteReach._alive(p) or prefab(i) != p:
			return
	var hl: Variant = w.get("hex_levels")
	if not (hl is HexLevels) or p.content == null or not is_instance_valid(p.content):
		return
	var old: StreetPower = _power_of(i)
	if old:
		old.queue_free()
	power.erase(i)
	var lvl: int = levels[i]
	var hub: Variant = w.get("hub") if i == 0 else null
	if hub is Hub:
		lvl = maxi(lvl, int((hub as Hub).level))
	for c: Node in p.content.get_children():
		if c is VerdanceSite:
			var life := TownLife.attach(c, grid, cells, i, self)  # [v6life] blocks wake up as they are cleaned (before the lights: SitePower asks it)
			TownGreen.attach(c, grid, cells, self)  # [greening] and their streets green up (plants/town_green.gd)
			if life:
				preload("res://planet/sites/town_lawns.gd").attach(c, life)
				preload("res://planet/bellford/home_touches.gd").attach(c, life)  # curtains, flower boxes and chalk where it is clean
			var sp: StreetPower = SitePower.attach(c, grid, hl, lvl)
			if sp:
				power[i] = sp
				if hub is Hub and not (hub as Hub).level_changed.is_connected(_on_hub0_level):
					(hub as Hub).level_changed.connect(_on_hub0_level)


## Marks hub i as built (its region now counts for planet %).
func set_built(i: int, on: bool = true) -> void:
	var value := 1 if on or i == 0 else 0
	if built[i] != value:
		built[i] = value
		Hub.invalidate_trade_cache()


## Planet %: clean share over the regions of the built hubs (cells counted once).
## [v6pace] data/hub.json far_hub.pct_over "all_regions": over every hub region's land instead (the
## playable world: the number only goes up, it doesn't drop when a new region is woken). The
## whole-globe share stays in SphereCells.clean_fraction() for a planet's later "100%".
func planet_fraction() -> float:
	var pc := live_counts()
	return float(pc.x) / maxf(1.0, float(pc.y))


## Goals, the HUD and the flight director can ask for the same survey several
## times per tick. Read it once until land, eligibility or the survey rule changes.
## A reload can replace the cells outright. Bulk writes end with refresh_all().
func live_counts() -> Vector2i:
	if cells == null:
		return Vector2i.ZERO
	var all_regions := all_regions_count()
	if _survey_revision != cells.survey_revision or _survey_cells_id != cells.get_instance_id() \
			or _survey_all != all_regions or _reg_cells.size() != _region_of.size() \
			or (not all_regions and _survey_built != built):
		_survey_result = planet_counts()
		_survey_revision = cells.survey_revision
		_survey_cells_id = cells.get_instance_id()
		_survey_all = all_regions
		_survey_built = built.duplicate() if not all_regions else PackedByteArray()
	return _survey_result


## [away] planet_fraction() as (clean cells, cells that count). Saved with the globe so another
## planet can show this one's % (RemoteProgress.snapshot_from_save) without its grid.
func planet_counts() -> Vector2i:
	if cells == null:
		return Vector2i.ZERO
	var all_regions: bool = all_regions_count()
	if _reg_cells.size() != _region_of.size():
		_pack_regions()
	# [perf] Runs a few times a second for the HUD over every hub-region cell (~20k on Verdance): plain
	# packed arrays in locals, the dirty test inlined (SphereCells.is_dirty). It walked the Dictionary
	# with a property lookup per array read: 4-8 ms a call headless, a long frame 4 times a second.
	var st: PackedByteArray = cells.state
	var fl: PackedByteArray = cells.flags
	var jk: PackedFloat32Array = cells.junk
	var bl: PackedByteArray = built
	var hub_bit: int = SphereCells.F_HUB
	var left: float = SphereCells.CLEAN_LEFT
	var n: int = 0
	var ok: int = 0
	for k: int in _reg_cells.size():
		if not all_regions and bl[_reg_hub[k]] == 0:
			continue
		var ci: int = _reg_cells[k]
		var s0: int = st[ci]
		if s0 == 5:
			continue
		if fl[ci] & hub_bit:
			continue  # [v3city] hub ground: not a junk hex, never counted
		n += 1
		if not (s0 == 0 and jk[ci] > left):  # not SphereCells.is_dirty
			ok += 1
	return Vector2i(ok, n)


## [away] Whether cell c counts for the planet % (planet_counts' rule for one cell). `all_regions`:
## all_regions_count(), read once by a caller that asks for many cells.
func counts_for_pct(c: int, all_regions: bool) -> bool:
	if cells == null or not _region_of.has(c):
		return false
	if built[int(_region_of[c])] == 0 and not all_regions:
		return false
	return cells.state[c] != 5 and not (cells.flags[c] & SphereCells.F_HUB)


## data/hub.json far_hub.pct_over "all_regions": every hub region counts, woken or not.
func all_regions_count() -> bool:
	return str(Hub.far_cfg().get("pct_over", "built_regions")) == "all_regions"


## _region_of as two packed arrays (cell, its hub), in the same order.
func _pack_regions() -> void:
	_reg_cells = PackedInt32Array()
	_reg_hub = PackedInt32Array()
	_reg_cells.resize(_region_of.size())
	_reg_hub.resize(_region_of.size())
	var k: int = 0
	for c: Variant in _region_of:
		_reg_cells[k] = int(c)
		_reg_hub[k] = int(_region_of[c])
		k += 1


## Grows each built hub's greening radius by how well its region thrives, and restores the
## junk cells it reaches (outside every region: the regions are the player's and bots' work).
func grow(dt: float) -> int:
	if cells == null or grid == null:
		return 0
	var changed: int = 0
	var field := globe.get("field") as SphereField if globe else null
	var pd: PlanetData = globe.get("planet") as PlanetData if globe and globe.get("planet") is PlanetData else null
	for i: int in sites.size():
		if built[i] == 0:
			continue
		var thrive: float = clampf((region_clean(i) - 0.5) * 2.0, 0.0, 1.0)
		if thrive <= 0.0:
			continue
		var old: float = growth_m[i]
		var g: float = minf(GROW_MAX_M, old + GROW_M_PER_MIN * thrive * dt / 60.0)
		growth_m[i] = g
		var band := ceili(GROW_MAX_M / 8.0) if g >= GROW_MAX_M else int(g / 8.0)
		if band <= _growth_band[i]:
			continue
		# Hex rings are not circles. Include any missed ground inside the front,
		# protecting the exact regions instead of guessing an inner radius.
		var origin := grid.centers[int(sites[i]["cell"])]
		var radius := float(REGION_RINGS) * 17.3 + g
		var cutoff := cos(minf(PI, radius / grid.radius_m))
		var batch := 0
		for chunk: int in grid.chunks_within(origin, radius):
			for c: int in grid.cells_in_chunk(chunk):
				if grid.centers[c].dot(origin) < cutoff or _region_of.has(c):
					continue
				if not cells.is_dirty(c) or cells.has_flag(c, SphereCells.F_HUB):
					continue
				cells.set_junk(c, 0.0)
				cells.set_state(c, RESTORED)
				# Growth should clear streamed junk without awarding a player pickup.
				if field:
					if field.materialized[c] == 1:
						field.sweep_cell(c)
					else:
						field.hex_left[c] = 0.0
					SphereWork.sync_clean(cells, field, c)
				if pd:
					pd.set_junk(c, 0.0)
					pd.mark_clean(c)
				batch += 1
				if batch >= GROW_BATCH:
					break
			if batch >= GROW_BATCH:
				break
		changed += batch
		if batch < GROW_BATCH:
			_growth_band[i] = band
	return changed


# --- Rocket hops -------------------------------------------------------------------------------

## World transform of hub i's rocket pad (built prefab anchor, else the default spot on the pad).
func pad_xf(i: int) -> Transform3D:
	var p: SitePrefab = prefabs[i] if i < prefabs.size() else null
	if p and p.is_built and p.is_inside_tree():
		return p.anchor_xf("rocket_pad")
	var definition: Dictionary = SiteBuilders.find(planet_id, SiteBuilders.site_for_hub(planet_id, i))
	var frame: Transform3D = SitePrefab.yard_for(definition)
	var pad: Vector3 = SitePrefab.default_pad(float(definition.get("clear_core_m", 12.0)))
	return (sites[i]["transform"] as Transform3D) * frame.translated_local(pad)


func save_state() -> Dictionary:
	return {"built": Array(built), "levels": Array(levels), "growth": Array(growth_m)}


func load_state(d: Dictionary) -> void:
	_growth_band.fill(0)
	var b: Array = d.get("built", [])
	var l: Array = d.get("levels", [])
	var g: Array = d.get("growth", [])
	for i: int in sites.size():
		if i < b.size():
			set_built(i, int(b[i]) != 0)
		if i < l.size():
			levels[i] = clampi(int(l[i]), 1, 5)
		if i < g.size():
			growth_m[i] = float(g[i])
	if sites.size() > 0:
		built[0] = 1


# --- Getting round a site's buildings --------------------------------------------------------

## Where to head for next to reach `to` from `from` (world points) without walking into a site's
## buildings: `to` itself when the straight line is clear, else the road intersection (one, or the
## first of two) that gets round them along the site's streets. Sites without building footprints
## (other planets' prefabs) always answer `to`. Cheap: a few dozen segment tests.
func detour(from: Vector3, to: Vector3) -> Vector3:
	var i: int = nearest
	if i < 0 or i >= prefabs.size() or prefabs[i] == null:
		return to
	var p: SitePrefab = prefabs[i]
	var rects: Array[Rect2] = []
	var streets: Array[float] = []
	for c: Node in p.content.get_children() if p.content else []:
		if c.has_method("footprints"):
			rects.append_array(c.call("footprints"))
		if c is VerdanceSite and (c as VerdanceSite).layout:
			var n: int = int(ceil((c as VerdanceSite).layout.extent / CityLayout.PITCH))
			for k: int in range(-n - 1, n + 1):
				streets.append((k + 0.5) * CityLayout.PITCH)
	if rects.is_empty() or streets.is_empty():
		return to
	var inv: Transform3D = p.global_transform.affine_inverse()
	var a3: Vector3 = inv * from
	var b3: Vector3 = inv * to
	var a := Vector2(a3.x, a3.z)
	var b := Vector2(b3.x, b3.z)
	var grown: Array[Rect2] = []
	for r: Rect2 in rects:
		var gr: Rect2 = r.grow(1.0)
		if not gr.has_point(a) and not gr.has_point(b):  # a target hugging a wall: that wall isn't in the way
			grown.append(gr)
	if _clear(a, b, grown):
		return to
	var pts: Array[Vector2] = []
	for x: float in streets:
		for z: float in streets:
			pts.append(Vector2(x, z))
	var best := Vector2.INF
	var best_len: float = INF
	var then := Vector2.INF  # the corner after `best` (two-corner routes)
	for w: Vector2 in pts:  # one corner
		if a.distance_to(w) < 2.0:
			continue  # standing on it already
		if _clear(a, w, grown) and _clear(w, b, grown):
			var l: float = a.distance_to(w) + w.distance_to(b)
			if l < best_len:
				best_len = l
				best = w
	if best == Vector2.INF:
		for w1: Vector2 in pts:  # two corners
			if not _clear(a, w1, grown):
				continue
			for w2: Vector2 in pts:
				if w2 != w1 and _clear(w1, w2, grown) and _clear(w2, b, grown):
					var l2: float = a.distance_to(w1) + w1.distance_to(w2) + w2.distance_to(b)
					if l2 < best_len:
						best_len = l2
						best = w1
						then = w2
	if best != Vector2.INF and then != Vector2.INF and a.distance_to(best) < 2.0:
		best = then  # at the first corner: on to the second
	if best == Vector2.INF:
		return to
	var wl := Vector3(best.x, 0.0, best.y)
	var wd: Vector3 = (p.global_transform * wl).normalized()
	return terrain.ground(wd)


static func _clear(a: Vector2, b: Vector2, rects: Array[Rect2]) -> bool:
	for r: Rect2 in rects:
		if _seg_hits_rect(a, b, r):
			return false
	return true


static func _seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var c: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[k], c[(k + 1) % 4]) != null:
			return true
	return false



func _on_hub0_level(l: int) -> void:
	var sp: StreetPower = _power_of(0)
	if sp:
		sp.set_hub_level(l, true)
