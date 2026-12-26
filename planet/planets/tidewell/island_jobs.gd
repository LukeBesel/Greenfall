extends Node3D
## The work only one island has: ghost nets on Coral Reach's coral, Bell Moorings' lamps, the pages
## of Pim's letter, the ferry's freight, Kelp Shallows' kelp lines. Each is a "job" step of the
## base's chain (data/planets/tidewell/planet.json hubs[].chain; planet/sites/hub_purpose.gd counts
## it): {do: "job", id, count, near, far, gap, shore, clear, in_order, carry, text, ..}
## - count spots are laid out once between near and far metres from the pad, gap metres apart, and
##   saved (HubPlan.job_state: spots, done, load); shore: at the water's edge where there is
##   room.
## - clear: the spot's hex must be clean first. in_order: each spot leads to the next.
## - carry: "bring" takes every spot's thing to the dock by the landmark, one at a time; "plant"
##   fetches cuttings at the dock, `load` at a time, and sets one at each spot.
## The card's marker and Juno follow focus(). Looks: island_job_props.gd.
## Settings > Puzzles: easier puts a ring round the next spot of a job in_order; skip_step() does the rest
## of the job (docs/PUZZLE_HELP.md).

const Props := preload("res://planet/planets/tidewell/island_job_props.gd")
## Jobs with a play of their own (a step's "play"; outer_play.gd).
const PLAYS: Dictionary = {
	"terns": "res://planet/planets/tidewell/tern_walk.gd",
	"valves": "res://planet/planets/tidewell/valve_play.gd",
	"crane": "res://planet/planets/tidewell/crane_play.gd",
}
const POLL_S: float = 0.4
const USE_M: float = 2.6
const DOCK_M: float = 6.0  # from the landmark toward the pad; a step's "dock" replaces it
const DECK_UP_M: float = 1.6  # a deck higher than this is a roof
const CARRY_UP_M: float = 1.2
const ROOM_M: float = 3.5  # free of heaps round a lamp or the dock
const RING_M: float = 1.8

var planet: String = "tidewell"  # whose bases these are (planet/planets/anvil/foundry_jobs.gd)
var props: GDScript = Props
var _purpose: HubPurpose
var _site: int = -1
var _step: Dictionary = {}
var _nodes: Array[Node3D] = []
var _dock: Node3D
var _dock_look: Node3D
var _load: Node3D
var _play: Node3D
var _wait: float = 0.0
var _laying_out: bool = false
var _ring: Node3D  # round spot _ringed, with easier puzzles
var _ringed: int = -1
var _skipping: bool = false


func _init() -> void:
	name = "IslandJobs"


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _laying_out:
		return
	_wait = POLL_S
	if not is_instance_valid(_purpose):
		var sites: OrbitSites = OrbitSites.of(get_parent())
		if sites == null or sites.purpose == null or get_parent().get("interactables") == null:
			return
		_purpose = sites.purpose
		_purpose.jobs = self
	if _purpose.site != _site:
		_leave()
		_site = _purpose.site
		_step = _step_of(_site, planet)
	if not _step.is_empty() and _nodes.is_empty() and _play == null and _purpose.sm.prefab(_site) != null and not _purpose.landmark(_site).is_empty():
		_arrive()
	_tend_ring()


## The card's marker may be away or stand somewhere else (a full chest): this one stays on the next spot.
func _tend_ring() -> void:
	var k: int = _next_spot() if PuzzleHelp.easier() and _step.get("in_order", false) and not _nodes.is_empty() and _is_due() else -1
	if k == _ringed:
		return
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null
	_ringed = k
	if k >= 0:
		_ring = EventProps.zone_ring(RING_M, HubPurpose.GOLD)
		add_child(_ring)
		_ring.global_transform = _nodes[k].global_transform


static func _step_of(site: int, of: String = "tidewell") -> Dictionary:
	if site <= 0:
		return {}
	for step: Dictionary in HubPlan.chain(of, site):
		if step["do"] == "job":
			return step
	return {}


func _state() -> Dictionary:
	return HubPlan.job_state(_site, str(_step["id"]))


## A base woken before it had its job (an older save) shows the work as done.
func _is_done(k: int) -> bool:
	if HubPlan.woken(_site):
		return true
	if _step.is_empty():
		return false  # just flown off: what stood there is asked once more before it goes
	for v: Variant in HubPlan.job_peek(_site, str(_step["id"])).get("done", []):
		if int(v) == k:  # a loaded save has them as floats
			return true
	return false


func _is_loaded(k: int) -> bool:
	if _step.is_empty():
		return false
	for v: Variant in HubPlan.job_peek(_site, str(_step["id"])).get("load", []):
		if int(v) == k:
			return true
	return false


func _load_size() -> int:
	return (HubPlan.job_peek(_site, str(_step["id"])).get("load", []) as Array).size()


# --- Laying the spots out ----------------------------------------------------------------------

func _leave() -> void:
	for n: Node3D in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	for n: Node3D in [_dock, _load]:
		if is_instance_valid(n):
			n.queue_free()
	_dock = null
	_dock_look = null
	_load = null
	if is_instance_valid(_play):
		_play.process_mode = Node.PROCESS_MODE_DISABLED  # still in the tree this frame, and its step is gone
		_play.queue_free()
	_play = null


func _arrive() -> void:
	_laying_out = true
	var site: int = _site
	if _step.has("play"):
		_play = (load(PLAYS[str(_step["play"])]) as GDScript).new()
		_play.name = "Play"
		add_child(_play)
		_play.call("setup", self, _step)
	var play: Node3D = _play
	if not _state().get("spots") is Array:
		var found: Array = await play.call("plan") if play != null else await _plan_spots()
		if _purpose == null or _purpose.site != site:
			_laying_out = false
			return  # flown on before it was done: laid out on the next visit
		_state()["spots"] = found
		print("[tw-jobs] %s: %d of %d spots" % [_step["id"], found.size(), int(_step["count"])])
		# A wake or an upgrade can rebuild this same yard during plan(). Keep the saved spots
		# and let the next poll start the play or the dock once its landmark stands again.
		if _purpose.landmark(site).is_empty():
			_leave()
			_laying_out = false
			return
	if play != null:
		if is_instance_valid(play):
			play.call("lay_out")
		_laying_out = false
		return
	var use: Interactables = get_parent().get("interactables") as Interactables
	for k: int in (_state()["spots"] as Array).size():
		var spot := Node3D.new()
		spot.name = "Spot%d" % k
		add_child(spot)
		spot.global_transform = _stand(_spot_at(k), _purpose.sm.pad_xf(site).origin)
		_nodes.append(spot)
		if not _step.get("clear", false):
			_make_room(spot.global_position)
		_dress(k)
		use.mark_build(use.register(spot, USE_M, _prompt.bind(k), _use_spot.bind(k), _can_use.bind(k)), true)  # E before a bale lying there
		await get_tree().process_frame
		if _purpose == null or _purpose.site != site:
			_laying_out = false
			return
	if _step.has("carry"):
		while _purpose.landmark(site).is_empty():  # its yard can still be going up
			await get_tree().process_frame
			if _purpose == null or _purpose.site != site:
				_laying_out = false
				return
		_dock = Node3D.new()
		_dock.name = "Dock"
		add_child(_dock)
		var foot: Vector3 = _purpose.landmark(site)["pos"]
		_dock.global_transform = _stand(_dock_point(foot), foot)
		_make_room(_dock.global_position)
		use.mark_build(use.register(_dock, USE_M + 0.8, _dock_prompt, _use_dock, _can_use_dock), true)
		_dress_dock()
		_dress_load()
	_laying_out = false


## No heap over a spot whose hex nobody is asked to clear: Lumi must be able to walk up to it.
func _make_room(at: Vector3) -> void:
	var changed: PackedInt32Array = (get_parent().get("field") as SphereField).clear_piles_near(at, ROOM_M)
	var view: Object = get_parent().get("view")
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)


## Upright at the point, facing toward.
static func _stand(at: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = (toward - at).slide(up)
	if ahead.length() < 0.1:
		ahead = SphereGrid.frame(up).z
	ahead = ahead.normalized()
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), at)


## Open ground a few steps from the landmark on the pad's side.
func _dock_point(foot: Vector3) -> Vector3:
	var toward: Vector3 = (_purpose.sm.pad_xf(_site).origin - foot).slide(foot.normalized()).normalized()
	var reach: TargetReach = TargetReach.for_world(get_parent(), true)
	var at: Vector3 = foot + toward * float(_step.get("dock", DOCK_M))
	var deck: Variant = _deck_over(at)
	return deck if deck is Vector3 else reach.open_spot(at)


## The point on the base's deck over this one, null on open ground. (The reach map knows the ground
## only: it would move the point off the raft, into the water beside it.)
func _deck_over(at: Vector3) -> Variant:
	var up: Vector3 = at.normalized()
	var ground: Vector3 = (get_parent().get("field") as SphereField).terrain.ground(up)
	var ray := PhysicsRayQueryParameters3D.create(ground + up * DECK_UP_M, ground + up * 0.2, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not _purpose.sm.prefab(_site).is_ancestor_of(hit["collider"] as Node):
		return null
	return hit["position"]


func _spot_at(k: int) -> Vector3:
	var v: Array = _state()["spots"][k]
	return Vector3(v[0], v[1], v[2])


func _spot_hex(k: int) -> int:
	return int(_state()["spots"][k][3])


## [[x, y, z, hex]] on the base's own land. One reach test a frame: each floods the ground round it.
func _plan_spots() -> Array:
	var field: SphereField = get_parent().get("field") as SphereField
	var reach: TargetReach = TargetReach.for_field(field)
	var pad: Vector3 = _purpose.sm.pad_xf(_site).origin
	var taken: Dictionary = {}
	var posts: Outposts = get_parent().get("outposts") as Outposts
	if posts != null and posts.hub_index == _site:
		for s: Dictionary in posts.spots:
			taken[int(s["hex"])] = true
	var tv: Dictionary = VisionTvs.saved_spot(_site)
	if not tv.is_empty():
		taken[int(tv["hex"])] = true  # an old TV stands there
	var open: Array[int] = _candidates(field, pad, taken, _step.get("shore", false))
	var want: int = int(_step["count"])
	var gap: float = float(_step.get("gap", 14.0))
	var out: Array = []
	var picked: Array[Vector3] = []
	var from: Vector3 = pad
	var inland: bool = false
	while out.size() < want:
		var best: int = _pick(field, open, picked, from, gap)
		if best < 0:
			gap *= 0.8  # a small island: closer together, then away from the shore too
			if gap < 9.0:
				if inland or not _step.get("shore", false):
					break
				inland = true
				gap = float(_step.get("gap", 14.0))
				open = _candidates(field, pad, taken, false)
			continue
		open.erase(best)
		var at: Vector3 = _in_hex(field, best)
		await get_tree().process_frame
		if not is_instance_valid(field) or _purpose == null or _purpose.site != _site:
			return []
		if reach.reach(at) != "":
			continue
		out.append([at.x, at.y, at.z, best])
		taken[best] = true
		picked.append(at)
		if _step.get("in_order", false):
			from = at
	return out


func _candidates(field: SphereField, pad: Vector3, taken: Dictionary, shore: bool) -> Array[int]:
	var near: Array[int] = []
	var cells: SphereCells = _purpose.sm.cells
	for c: int in _purpose.sm.regions[_site]:
		if taken.has(c) or cells.state[c] == 5 or field.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or field.hex_hub[c] != 0:
			continue
		var away: float = field.hex_center(c).distance_to(pad)
		if away < float(_step.get("near", 25.0)) or away > float(_step.get("far", 90.0)):
			continue
		if shore and not _by_water(field, c):
			continue
		near.append(c)
	return near


static func _by_water(field: SphereField, c: int) -> bool:
	for n: int in field.grid.neighbors(c):
		if field.is_water(n):
			return true
	return false


## The next spot. In order: the nearest one on from the last, so that they make a round. Otherwise
## the one that lies farthest from all others, so that they spread over the island.
func _pick(field: SphereField, open: Array[int], picked: Array[Vector3], from: Vector3, gap: float) -> int:
	var best: int = -1
	var best_score: float = INF
	for c: int in open:
		var at: Vector3 = field.hex_center(c)
		var room: float = INF
		for p: Vector3 in picked:
			room = minf(room, p.distance_to(at))
		if room < gap:
			continue
		var score: float = at.distance_to(from)
		if not _step.get("in_order", false) and not picked.is_empty():
			score = -room
		if score < best_score:
			best_score = score
			best = c
	return best


## A point in the hex: at the shore a little toward the water, else its middle.
func _in_hex(field: SphereField, c: int) -> Vector3:
	var at: Vector3 = field.hex_center(c)
	if _step.get("shore", false):
		var out := Vector3.ZERO
		for n: int in field.grid.neighbors(c):
			if field.is_water(n):
				out += (field.hex_center(n) - at).normalized()
		at += out.normalized() * field.hex_size * 0.3
	return field.terrain.ground(at.normalized())


# --- Where the job goes on ----------------------------------------------------------------------

## See HubPurpose.job_focus.
func focus() -> Dictionary:
	if _purpose == null or _step.is_empty() or _laying_out or _site != _purpose.site:
		return {}
	if is_instance_valid(_play):
		return _play.call("focus")
	if _nodes.is_empty():
		return {}
	if _wants_dock():
		var key: String = "carry_text" if _step["carry"] == "bring" else "fetch_text"
		return {"pos": _dock.global_position, "text": _counted(str(_step[key])), "dock": true}
	var k: int = _next_spot()
	if k < 0:
		return {}
	var out: Dictionary = {"pos": _nodes[k].global_position, "text": _counted(str(_step["text"])), "spot": k}
	if _in_the_way(k):
		var field: HexField = get_parent().get("field")
		out["hex"] = _spot_hex(k)
		out["text"] = tr(str(_step["clear_text"]))
		out["have"] = mini(floori(field.removed_fraction(_spot_hex(k)) * 100.0), 99)
		out["need"] = 100
	return out


func _counted(text: String) -> String:
	var count: Vector2i = HubPlan.job_count(_site, _step)
	return tr(text) % [count.x, count.y]


## Whether the next stop is the dock: a crate in hand, or no cuttings left.
func _wants_dock() -> bool:
	if not _step.has("carry") or _next_spot() < 0 and _load_size() == 0 or _dock == null:
		return false
	return _load_size() > 0 if _step["carry"] == "bring" else _load_size() == 0


func _next_spot() -> int:
	var lumi: Node3D = get_parent().get("patch") as Node3D
	var best: int = -1
	var best_d: float = INF
	for k: int in _nodes.size():
		if _is_done(k) or (_step.get("carry", "") == "bring" and _is_loaded(k)):
			continue
		if _step.get("in_order", false):
			return k
		var d: float = _nodes[k].global_position.distance_to(lumi.global_position)
		if d < best_d:
			best_d = d
			best = k
	return best


func _in_the_way(k: int) -> bool:
	return _step.get("clear", false) and not (get_parent().get("field") as HexField).is_clean(_spot_hex(k))


# --- E ------------------------------------------------------------------------------------------

## The base's chain has come to the job: before that its spots are only scenery.
func _is_due() -> bool:
	var now: Dictionary = _purpose.current_step(_site)
	return not _laying_out and now.get("do") == "job" and now.get("id") == _step.get("id")


func _can_use(k: int) -> bool:
	if not _is_due() or _is_done(k) or _in_the_way(k):
		return false
	if _step.get("in_order", false) and k != _next_spot():
		return false
	match str(_step.get("carry", "")):
		"bring": return _load_size() == 0
		"plant": return _load_size() > 0
	return true


func _prompt(_k: int) -> String:
	return "E   " + tr(str(_step["prompt"]))


func _use_spot(k: int) -> void:
	if not _can_use(k):
		return
	if _step.get("carry", "") == "bring":
		_state()["load"] = [k]
		Audio.play("tw_mail_haul_in")
		_dress(k)
		_dress_load()
		return
	if _step.get("carry", "") == "plant":
		var cuttings: Array = _state()["load"]
		cuttings.pop_back()
		_dress_load()
	_finish(k)


func _can_use_dock() -> bool:
	return _is_due() and _wants_dock()


func _dock_prompt() -> String:
	return "E   " + tr(str(_step["take_prompt"]))


func _use_dock() -> void:
	if not _can_use_dock():
		return
	if _step["carry"] == "bring":
		var k: int = int(_state()["load"][0])
		_state()["load"] = []
		_dress_load()
		_finish(k)
		_dress_dock()
		return
	var left: int = _nodes.size() - (_state().get("done", []) as Array).size()
	_state()["load"] = range(mini(int(_step.get("load", 3)), left))
	Audio.play("tw_mail_haul_in")
	_dress_load()


## For the test player: does what E does at the focus.
func use_focus() -> void:
	if is_instance_valid(_play):
		_play.call("use_focus")
		return
	var at: Dictionary = focus()
	if at.has("dock"):
		_use_dock()
	elif at.has("spot"):
		_use_spot(int(at["spot"]))


func _finish(k: int) -> void:
	count_done(k)
	var at: Vector3 = _nodes[k].global_position
	_done_with(k)
	Vfx.burst("dust", at + at.normalized() * 0.4, FxPalette.dust(0.4), 0.8)
	_dress(k)


func count_done(k: int) -> void:
	var job: Dictionary = _state()
	if not job.get("done") is Array:
		job["done"] = []
	(job["done"] as Array).append(k)
	var count: Vector2i = HubPlan.job_count(_site, _step)
	if count.x >= count.y:
		EventBus.toast.emit(tr(str(_step["done"])), "story")


# --- Finished for the player (PuzzleHelp) --------------------------------------------------------

## Only at the base itself: its spots stand there and nowhere else.
func can_skip_step(_def: Dictionary) -> bool:
	return is_instance_valid(_purpose) and _site == _purpose.site and not _step.is_empty() and not _nodes.is_empty() and _is_due()


func skip_text(_def: Dictionary) -> String:
	return Objectives._count_tail.sub(_counted(str(_step["text"])), "")


## Every spot left is finished as with E. Trash over a spot stays, to be cleaned and paid as ever.
func skip_step(def: Dictionary) -> void:
	if not can_skip_step(def):
		return
	if _step.has("carry"):
		_state()["load"] = []
		_dress_load()
	var unread: PackedStringArray = []
	_skipping = true
	for k: int in _nodes.size():
		if _is_done(k):
			continue
		if _step.has("pages") and k < (_step["pages"] as Array).size():
			unread.append(tr(str(_step["pages"][k])))
		_finish(k)
	_skipping = false
	if is_instance_valid(_dock):
		_dress_dock()
	if not unread.is_empty():
		_show_letter(tr("The pages, in order"), "\n\n".join(unread))


## What is seen and heard as spot k is finished.
func _done_with(k: int) -> void:
	match str(_step["id"]):
		"nets":
			_lift_net(_nodes[k].get_child(0).get_node_or_null("Net") as Node3D)
			Audio.play("tw_song_net_off")
		"lamps":
			Audio.play("ding", 0.7 + 0.05 * (_state()["done"] as Array).size(), -4.0)
		"pages":
			if not _skipping:  # skip_step shows them all on one sheet
				_read_page(k)
		"freight":
			Audio.play("tw_mail_haul_in")
		"kelp":
			Audio.play("tw_grove_plant")


## The net comes up off the coral and is gone.
func _lift_net(net: Node3D) -> void:
	if net == null:
		return
	net.reparent(self)
	var up: Vector3 = net.global_position.normalized()
	var lift: Tween = net.create_tween().set_parallel()
	lift.tween_property(net, "global_position", net.global_position + up * 2.6, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(net, "scale", Vector3(0.12, 0.5, 0.12), 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lift.chain().tween_callback(net.queue_free)


func _read_page(k: int) -> void:
	var pages: Array = _step["pages"]
	if k < pages.size():
		_show_letter(tr(str(_step["page_title"])) % [k + 1, _nodes.size()], tr(str(pages[k])))


func _show_letter(title: String, body: String) -> void:
	var viewer: DocumentView = get_parent().get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = get_parent().get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("tw_mail_page")
	viewer.show_doc({"kind": "letter", "header": "A   L E T T E R", "title": title, "body": body})


# --- Looks --------------------------------------------------------------------------------------

func _dress(k: int) -> void:
	for old: Node in _nodes[k].get_children():
		_nodes[k].remove_child(old)
		old.queue_free()
	var gone: bool = _is_done(k) or _is_loaded(k) and _step.get("carry", "") == "bring"
	_nodes[k].add_child(props.spot(str(_step["id"]), k, gone))


func _dress_dock() -> void:
	if is_instance_valid(_dock_look):
		_dock_look.queue_free()
	var there: int = _nodes.size() if HubPlan.woken(_site) else (_state().get("done", []) as Array).size()
	_dock_look = props.dock(str(_step["id"]), there)
	_dock.add_child(_dock_look)


func _dress_load() -> void:
	if is_instance_valid(_load):
		_load.queue_free()
	_load = null
	var lumi: Node3D = get_parent().get("patch") as Node3D
	if lumi == null or _load_size() == 0:
		return
	_load = props.load_of(str(_step["id"]), _load_size())
	lumi.add_child(_load)
	_load.position = Vector3(0, CARRY_UP_M, 0)
	LoadOffLens.watch(_load)
