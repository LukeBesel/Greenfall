class_name WorldParcels
extends Node3D
## Parcels between worlds: a new planet needs one thing that only an earlier one has. Lumi is asked once
## the way on is open, flies back, finds his robots packing round the rocket, chooses the best pieces
## himself, and puts the parcel to use on the new planet, where something changes for good.
## Nothing of it is needed to go on, nothing is timed, and nothing can be lost: a piece in Lumi's arms
## when the game closes grows where it stood.
##
## data/parcels.json holds each parcel. What is done is kept in the profile, because the trip runs through
## two worlds' saves: Homeward.state()["parcels"][id] = {"at": step, "no": refusals, "spots": [[x, y, z]..],
## "taken": [offer..], "row": the windbreak's side of the yard, "met": greeted, "set": [[x, y, z, kind, unix]..]}.
## Steps: "go" (fly there, choose, stow), "back" (fly here, plant), "done". No entry: not asked yet.
## The card (story/objectives.gd) shows step() while `offer` is on, and lets go after CARD_S without
## progress, until the next landing. Tool runs are left alone unless they pass --parcels.

const LIST: String = "res://data/parcels.json"
const CHECK_S: float = 0.5
const CALM_S: float = 6.0
const CARD_S: float = 900.0
const CARD_POS: int = 60000         ## the card's place on the timeline (Objectives.position)
const ASK_MAX: int = 3              ## "Not now" that often, and nobody asks again
const NEAR_M: float = 38.0          # the trees to choose from: this far from the pad and further
const FAR_M: float = 105.0
const APART_M: float = 16.0
const BOX_M: float = 8.5            # the boxes stand this far from the rocket
const ROW_M: float = 30.0           # the windbreak's middle, from the pad
const ROW_LONG: float = 17.0        # half its length
const ROW_WIDE: float = 7.0
const TREE_GAP: float = 3.2
const GROW_S: float = 10800.0       # from a young tree to a grown one
const PACKERS: Array[String] = ["scoopie", "haulbug", "scoopie", "scoopie", "haulbug", "scoopie"]
const PACK_SPEED: float = 1.9
const STREAKS: int = 46
const STREAK_BOX := Vector3(64.0, 7.0, 64.0)
const STREAK_SPEED: float = 15.0

static var offer: bool = false      ## the goal card shows the parcel now
static var here: WorldParcels

var world: Node
var def: Dictionary = {}

var _t: float = 0.0
var _calm: float = 0.0
var _shown: float = 0.0
var _asking: bool = false
var _busy: bool = false
var _site: int = -2
var _offers: Array[Node3D] = []     # the trees to choose from (null: taken)
var _box: Node3D
var _held: int = -1                 # the offer in Lumi's arms
var _held_look: Node3D
var _packers: Array[Dictionary] = []
var _ghost: Node3D
var _row: Array[Node3D] = []
var _streaks: MultiMeshInstance3D
var _streak_at := PackedVector3Array()
var _air: Transform3D
var _gust: float = 0.0


static func attach(w: Node) -> void:
	offer = false
	if w == null or w.get_node_or_null("WorldParcels") != null or (EndingWatch.for_tools() and not DevHooks.has("parcels")):
		return
	var n := WorldParcels.new()
	n.name = "WorldParcels"
	n.world = w
	w.add_child(n)


func _enter_tree() -> void:
	here = self


func _exit_tree() -> void:
	offer = false
	if here == self:
		here = null


static func all() -> Array:
	return (JSON.parse_string(FileAccess.get_file_as_string(LIST)) as Dictionary)["parcels"]


# --- What is done ---------------------------------------------------------------------------------

static func state(id: String) -> Dictionary:
	var kept: Dictionary = Homeward.state().get_or_add("parcels", {})
	return kept.get_or_add(id, {})


## A profile from disk: only what belongs in it, numbers as whole ones.
static func sanitize(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not d is Dictionary:
		return out
	for id: Variant in d:
		if not (d as Dictionary)[id] is Dictionary:
			continue
		var src: Dictionary = d[id]
		var s: Dictionary = {}
		if str(src.get("at", "")) in ["go", "back", "done"]:
			s["at"] = str(src["at"])
		if int(src.get("no", 0)) > 0:
			s["no"] = int(src["no"])
		if src.get("taken") is Array:
			s["taken"] = (src["taken"] as Array).map(func(i: Variant) -> int: return int(i))
		if src.get("met", false):
			s["met"] = true
		if src.get("row") is Array and (src["row"] as Array).size() == 3:
			s["row"] = src["row"]
		for k: String in ["spots", "set"]:
			if src.get(k) is Array:
				s[k] = (src[k] as Array).filter(func(e: Variant) -> bool: return e is Array and (e as Array).size() >= (3 if k == "spots" else 5))
		out[str(id)] = s
	return out


static func at(d: Dictionary) -> String:
	return str(state(str(d["id"])).get("at", ""))


static func trees(d: Dictionary) -> int:
	return int(d["picks"]) + (d["packed"] as Array).size()


## The kinds in the hold, in the order they are planted: Lumi's own first.
static func cargo(d: Dictionary) -> Array:
	var out: Array = (state(str(d["id"])).get("taken", []) as Array).map(func(i: int) -> String: return d["offers"][i])
	return out + d["packed"]


## The parcel under way, or the one this planet may be asked about ({}: none).
static func due() -> Dictionary:
	var pid: String = PlanetSteps.planet()
	for d: Dictionary in all():
		if at(d) in ["go", "back"]:
			return d
	for d: Dictionary in all():
		var k: int = Homeward.planet_index(str(d["to"]))
		if at(d) == "" and str(d["to"]) == pid and int(state(str(d["id"])).get("no", 0)) < ASK_MAX \
				and Homeward.leave_ready(k) and HubPlan.woken(int(d["base"])) \
				and Homeward.world_of(Homeward.planet_index(str(d["from"]))) >= 0:
			return d
	return {}


func _keep() -> void:
	_shown = 0.0
	Homeward.save()


# --- The card -------------------------------------------------------------------------------------

## What the goal card says ({}: the parcel has nothing to ask here).
static func step() -> Dictionary:
	return here._step() if is_instance_valid(here) else {}


func _step() -> Dictionary:
	if def.is_empty():
		return {}
	var pid: String = PlanetSteps.planet()
	var s: Dictionary = state(str(def["id"]))
	var goal: String = str(def["from"] if at(def) == "go" else def["to"])
	if goal != pid:
		var out: bool = at(def) == "go"
		var port: int = Homeward.planet_index(goal)
		return {"id": "parcel_fly", "_parcel": true, "_onward": port, "type": "ending", "_ending": true, "_home_route": true,
			"text": TranslationServer.translate(str(def["away" if out else "back"])),
			"desc": "%s\n%s  ›  %s  ›  %s" % [TranslationServer.translate(str(def["go" if out else "back_why"])), TranslationServer.translate("Rocket"), TranslationServer.translate("Other planets"), Homeward.planet_name(port)]}
	var card: Dictionary = {"id": "parcel", "_parcel": true, "type": "ending", "_ending": true}
	if at(def) == "go":
		if _held >= 0:
			card["text"] = TranslationServer.translate(str(def["stow"]))
			card["desc"] = TranslationServer.translate(str(def["stow_why"]))
		else:
			card["text"] = TranslationServer.translate(str(def["pick"])) % (s.get("taken", []) as Array).size()
			card["desc"] = TranslationServer.translate(str(def["pick_why"]))
		return card
	if _site != int(def["base"]):
		card["text"] = TranslationServer.translate(str(def["hop"]))
		card["desc"] = TranslationServer.translate(str(def["hop_why"]))
		card["_base"] = int(def["base"])
		return card
	card["text"] = TranslationServer.translate(str(def["plant"])) % (s.get("set", []) as Array).size()
	card["desc"] = TranslationServer.translate(str(def["plant_why"]))
	return card


## The base the rocket's list opens on, -1 for none.
static func flight_site(card: Dictionary) -> int:
	return int(card.get("_base", -1))


## Where the card's marker stands (null: at the rocket).
func target() -> Variant:
	if at(def) == "go" and PlanetSteps.planet() == str(def["from"]):
		if _site != 0 or _box == null:
			return null
		if _held >= 0:
			return _box.global_position
		var best: Variant = null
		var lumi: Vector3 = _lumi()
		for n: Node3D in _offers:
			if n != null and (best == null or n.global_position.distance_to(lumi) < (best as Vector3).distance_to(lumi)):
				best = n.global_position
		return best
	if at(def) == "back" and _site == int(def["base"]) and PlanetSteps.planet() == str(def["to"]):
		return _next_place()
	return null


# --- Time ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_pack(delta)
	_blow(delta)
	_aim()
	_t += delta
	if _t < CHECK_S:
		return
	var dt: float = _t
	_t = 0.0
	tick(dt)


func tick(dt: float) -> void:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites == null or sites.sm == null or sites.purpose == null or bool(world.get("launching")) or sites.hop.flying:
		offer = false
		return
	def = due()
	if sites.purpose.site != _site:
		_leave()
		_site = sites.purpose.site
	_stand_row()
	if def.is_empty():
		offer = false
		return
	if at(def) == "":
		offer = false
		_calm = _calm + dt if _quiet() else 0.0
		if _calm >= CALM_S and not _asking:
			_ask()
		return
	_shown += dt
	offer = _shown < CARD_S and not _busy
	var pid: String = PlanetSteps.planet()
	if at(def) == "go" and pid == str(def["from"]) and _site == 0 and _ready_here(sites):
		_set_out()
	elif at(def) == "back" and pid == str(def["to"]) and _site == int(def["base"]) and _ready_here(sites):
		_set_planting()


func _ready_here(sites: OrbitSites) -> bool:
	var p: SitePrefab = sites.sm.prefab(_site)
	return p != null and p.is_built and p.is_inside_tree() and world.get("interactables") != null


func _quiet() -> bool:
	var d: HomewardDirector = HomewardDirector.of(world)
	return d != null and d._calm()


func _ask() -> void:
	_asking = true
	var box := ChoiceBox.ask(tr(str(def["title"])), tr(str(def["ask"])), [tr(str(def["no"])), tr(str(def["yes"]))], true)
	box.chosen.connect(answer)


## 0: not now (asked again after the next landing here), 1: yes.
func answer(i: int) -> void:
	var s: Dictionary = state(str(def["id"]))
	if i == 1:
		s["at"] = "go"
		_asking = false
		Audio.play("chime", 1.0, -6.0)
	else:
		s["no"] = int(s.get("no", 0)) + 1  # _asking stays: not again before the world is loaded anew
	_keep()


func _leave() -> void:
	for n: Node3D in _offers:
		_free(n)
	_offers.clear()
	_free(_box)
	_box = null
	_free(_ghost)
	_ghost = null
	_drop_held()
	for p: Dictionary in _packers:
		_free(p["node"])
	_packers.clear()
	for n: Node3D in _row:
		_free(n)
	_row.clear()
	_free(_streaks)
	_streaks = null
	_shown = 0.0


func _free(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	var use: Interactables = world.get("interactables") as Interactables
	if use != null:
		use.unregister(n)
	(n as Node3D).queue_free()


## A thing of the parcel keeps E even with one of the crew's bales at Lumi's feet.
func _own(n: Node3D, r: float, prompt: Callable, on_use: Callable, enabled: Callable) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	use.mark_build(use.register(n, r, prompt, on_use, enabled), true)


func _lumi() -> Vector3:
	return (world.get("patch") as Node3D).global_position


func _field() -> SphereField:
	return world.get("field") as SphereField


func _pad() -> Vector3:
	return OrbitSites.of(world).sm.pad_xf(_site).origin


## Upright on the ground at `p`, facing `toward`.
func _stand(p: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = p.normalized()
	var ahead: Vector3 = (toward - p).slide(up)
	ahead = ahead.normalized() if ahead.length() > 0.1 else SphereGrid.frame(up).z
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), _field().terrain.ground(up))


# --- The old world: choose, stow, and robots packing ------------------------------------------------

func _set_out() -> void:
	if _box != null:
		return
	var s: Dictionary = state(str(def["id"]))
	if not s.get("spots") is Array or (s["spots"] as Array).size() < (def["offers"] as Array).size():
		s["spots"] = _find_spots()
		_keep()
	var pad: Vector3 = _pad()
	var reach: TargetReach = TargetReach.for_world(world, true)
	var side: Vector3 = _clear_side(pad)
	_box = Node3D.new()
	_box.name = "Boxes"
	add_child(_box)
	_box.global_transform = _stand(reach.open_spot(pad + side * BOX_M), pad)
	_own(_box, 3.4, func() -> String: return "E   " + tr(str(def["stow_prompt"])), _stow, func() -> bool: return _held >= 0)
	_dress_box()
	for i: int in (def["offers"] as Array).size():
		if (s.get("taken", []) as Array).has(i) or i >= (s["spots"] as Array).size():
			_offers.append(null)
			continue
		var v: Array = s["spots"][i]
		var n: Node3D = _tree(str(def["offers"][i]), 0, 0.9)
		add_child(n)
		n.global_transform = _stand(Vector3(v[0], v[1], v[2]), pad)
		_own(n, 2.8, func() -> String: return "E   " + tr(str(def["pick_prompt"])), _lift.bind(i), func() -> bool: return _held < 0 and not _busy)
		_offers.append(n)
	_send_packers(pad, side)
	if (s.get("taken", []) as Array).is_empty() and not s.has("met"):
		s["met"] = true
		_say(def["arrive"])


func _say(lines: Array) -> void:
	var said: Array[String] = []
	for l: Variant in lines:
		said.append(tr(str(l)))
	StoryArc.speak(world, said)


## Clean ground Lumi can walk to, spread round the pad, the nearest first.
func _find_spots() -> Array:
	var field: SphereField = _field()
	var sm: SiteManager = OrbitSites.of(world).sm
	var reach: TargetReach = TargetReach.for_world(world, true)
	var pad: Vector3 = _pad()
	var cells: Array[int] = []
	for c: int in sm.regions[0]:
		var away: float = field.hex_center(c).distance_to(pad)
		if away >= NEAR_M and away <= FAR_M and not field.is_water(c) and sm.cells.state[c] != 5 and field.hex_hub[c] == 0:
			cells.append(c)
	var clean: Array[int] = cells.filter(func(c: int) -> bool: return field.is_clean(c))
	var near := func(a: int, b: int) -> bool: return field.hex_center(a).distance_squared_to(pad) < field.hex_center(b).distance_squared_to(pad)
	clean.sort_custom(near)
	cells.sort_custom(near)
	var out: Array = []
	var gap: float = APART_M
	while out.size() < (def["offers"] as Array).size() and gap > 4.0:
		for c: int in clean + cells:
			if out.size() == (def["offers"] as Array).size():
				break
			var p: Vector3 = field.terrain.ground(field.hex_center(c).normalized())
			if out.any(func(v: Array) -> bool: return Vector3(v[0], v[1], v[2]).distance_to(p) < gap) or reach.reach(p) != "":
				continue
			out.append([p.x, p.y, p.z])
		gap *= 0.7
	return out


## The way from the pad with the longest free ground, for the robots' path.
func _clear_side(pad: Vector3) -> Vector3:
	var frame: Basis = SphereGrid.frame(pad.normalized())
	var best: Vector3 = frame.x
	var best_m: float = -1.0
	for i: int in 16:
		var dir: Vector3 = frame.x.rotated(frame.y, TAU * i / 16.0)
		var m: float = _free_m(pad, dir, 26.0)
		if m > best_m + 0.5:
			best_m = m
			best = dir
	return best


## How far from the rocket's side the ground is free along `dir`, at a robot's height.
func _free_m(pad: Vector3, dir: Vector3, far: float) -> float:
	var up: Vector3 = pad.normalized()
	var ray := PhysicsRayQueryParameters3D.create(pad + dir * 5.0 + up * 0.9, pad + dir * far + up * 0.9, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return far if hit.is_empty() else (hit["position"] as Vector3).distance_to(pad)


func _lift(i: int) -> void:
	if _held >= 0 or _offers[i] == null:
		return
	_held = i
	var gone: Node3D = _offers[i]
	_offers[i] = null
	Vfx.burst("dust", gone.global_position + gone.global_basis.y * 0.2, FxPalette.dust(0.4), 0.7)
	Audio.play("pop", 0.8, -4.0)
	_free(gone)
	_held_look = Node3D.new()
	var tree: Node3D = _tree(str(def["offers"][i]), 0, 0.7)
	_held_look.add_child(tree)
	_ball(_held_look)
	(world.get("patch") as Node3D).add_child(_held_look)
	_held_look.position = Vector3(0, 1.25, 0)


func _drop_held() -> void:
	_held = -1
	if is_instance_valid(_held_look):
		_held_look.queue_free()
	_held_look = null


func _stow() -> void:
	if _held < 0:
		return
	var s: Dictionary = state(str(def["id"]))
	var taken: Array = s.get_or_add("taken", [])
	taken.append(_held)
	_drop_held()
	Audio.play("thud", 1.1, -6.0)
	Vfx.burst("sparkle", _box.global_position + _box.global_basis.y * 1.2, Color(0.7, 1.0, 0.6), 0.8)
	_dress_box()
	if taken.size() >= int(def["picks"]):
		s["at"] = "back"
		Audio.play("fanfare", 1.0, -9.0)
		_say([def["packed_line"]])
		for n: Node3D in _offers:  # the others stay where they grow
			var use: Interactables = world.get("interactables") as Interactables
			if n != null:
				use.unregister(n)
	_keep()


## Three boxes side by side, each with the tree that is in it.
func _dress_box() -> void:
	for old: Node in _box.get_children():
		old.queue_free()
	var taken: Array = state(str(def["id"])).get("taken", [])
	for k: int in int(def["picks"]):
		var crate: Node3D = _crate()
		crate.position = Vector3((k - 1) * 1.35, 0.0, 0.0)
		_box.add_child(crate)
		if k < taken.size():
			var tree: Node3D = _tree(str(def["offers"][int(taken[k])]), 0, 0.8)
			tree.position.y = 0.55
			crate.add_child(tree)


## Robots that carry boxes to the rocket and go back for the next one: more of them for a bigger crew.
func _send_packers(pad: Vector3, side: Vector3) -> void:
	var up: Vector3 = pad.normalized()
	var fleet: Variant = world.get("fleet")
	var crew: int = (fleet as SphereFleet).crew.units.size() if fleet is SphereFleet else 0
	var n: int = clampi(3 + crew / 12, 3, PACKERS.size())
	var far: float = maxf(_free_m(pad, side, 26.0) - 2.5, BOX_M + 5.0)
	for i: int in n:
		var bot := RobotVisual.new()
		add_child(bot)
		bot.build(PACKERS[i], "salvage")
		var lane: Vector3 = up.cross(side).normalized() * (3.4 + 1.7 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0)
		var crate: Node3D = _crate()
		crate.scale = Vector3.ONE * 0.62
		crate.position = Vector3(0, 1.05, 0.1)
		bot.add_child(crate)
		_packers.append({"node": bot, "crate": crate, "a": pad + side * far + lane, "b": pad + side * 5.5 + lane * 0.8, "k": float(i) / n, "dir": 1.0, "wait": 0.4 * i})
	_pack(0.0)


func _pack(delta: float) -> void:
	for p: Dictionary in _packers:
		var bot: Node3D = p["node"]
		if float(p["wait"]) > 0.0:
			p["wait"] = float(p["wait"]) - delta
			if delta > 0.0:
				continue
		var a: Vector3 = p["a"]
		var b: Vector3 = p["b"]
		var k: float = clampf(float(p["k"]) + float(p["dir"]) * PACK_SPEED * delta / a.distance_to(b), 0.0, 1.0)
		var there: Vector3 = b if float(p["dir"]) > 0.0 else a
		var to: Transform3D = _stand(a.lerp(b, k), there)
		if delta > 0.0 and to.origin.distance_to(_lumi()) < 1.5:
			continue  # Lumi stands in the way: wait
		p["k"] = k
		if (delta <= 0.0 or k > 0.0 and k < 1.0):
			bot.global_transform = Transform3D(bot.global_basis.orthonormalized().slerp(to.basis, 1.0 if delta <= 0.0 else minf(1.0, delta * 5.0)), to.origin)
		if k >= 1.0 or k <= 0.0:
			p["dir"] = -1.0 if k >= 1.0 else 1.0
			p["wait"] = 1.3
			(p["crate"] as Node3D).visible = k <= 0.0
			if bot.global_position.distance_to(_lumi()) < 30.0:
				Audio.play_at("thud", bot.global_position, 1.3, -12.0)


# --- The new world: the windbreak --------------------------------------------------------------------

## The row's frame: its middle on the ground, X along the row, Z the way the wind blows, over the row
## onto the yard.
func _row_frame() -> Transform3D:
	var pad: Vector3 = _pad()
	var up: Vector3 = pad.normalized()
	var s: Dictionary = state(str(def["id"]))
	if not s.get("row") is Array:
		var out: Vector3 = _clear_row(pad)
		s["row"] = [out.x, out.y, out.z]
	var mid: Vector3 = pad + Vector3(s["row"][0], s["row"][1], s["row"][2]).slide(up).normalized() * ROW_M
	return _stand(mid, pad)


## The side of the yard with the most open ground for a row.
func _clear_row(pad: Vector3) -> Vector3:
	var frame: Basis = SphereGrid.frame(pad.normalized())
	var reach: TargetReach = TargetReach.for_world(world, true)
	var best: Vector3 = frame.x
	var best_n: int = -1
	for i: int in 12:
		var dir: Vector3 = frame.x.rotated(frame.y, TAU * i / 12.0)
		var along: Vector3 = frame.y.cross(dir).normalized()
		var n: int = 0
		for k: int in range(-4, 5):
			if reach.reach(_field().terrain.ground((pad + dir * ROW_M + along * k * ROW_LONG / 4.0).normalized())) == "":
				n += 1
		if n > best_n:
			best_n = n
			best = dir
	return best


func _set_planting() -> void:
	if _ghost != null:
		return
	_air = _row_frame()
	_keep()
	# No heap where trees should stand.
	var view: Object = world.get("view")
	for k: int in range(-3, 4):
		var changed: PackedInt32Array = _field().clear_piles_near(_field().terrain.ground((_air * Vector3(k * ROW_LONG / 3.0, 0, 0)).normalized()), 4.5)
		if view != null and view.has_method("piles_changed"):
			for c: int in changed:
				view.call("piles_changed", c)
	_ghost = Node3D.new()
	_ghost.name = "Ghost"
	add_child(_ghost)
	_dress_ghost()
	_own(_ghost, 3.5, func() -> String: return "E   " + tr(str(def["plant_prompt"])), _plant, func() -> bool: return _ghost.visible and not _busy)


func _dress_ghost() -> void:
	for old: Node in _ghost.get_children():
		old.queue_free()
	var n: int = (state(str(def["id"])).get("set", []) as Array).size()
	if n < trees(def):
		var look: Node3D = _tree(str(cargo(def)[n]), 0, 1.0)
		for g: Node in look.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).transparency = 0.45
		_ghost.add_child(look)


## The young tree Lumi would plant now stands before him, wherever along the row he walks.
func _aim() -> void:
	if _ghost == null or def.is_empty():
		return
	var patch: Node3D = world.get("patch") as Node3D
	var up: Vector3 = patch.global_position.normalized()
	var ahead: Vector3 = patch.global_basis.z.slide(up)
	if world.get("cam") != null and world.get("cam") is Node3D:
		ahead = (patch.global_position - (world.get("cam") as Node3D).global_position).slide(up)
	var p: Vector3 = _field().terrain.ground((patch.global_position + ahead.normalized() * 1.7).normalized())
	_ghost.visible = fits(p) and not _busy
	if _ghost.visible:
		_ghost.global_transform = _stand(p, _air.origin)


## On the row and not on top of another tree.
func fits(p: Vector3, gap: float = TREE_GAP) -> bool:
	var l: Vector3 = _air.affine_inverse() * p
	if absf(l.x) > ROW_LONG or absf(l.z) > ROW_WIDE:
		return false
	for e: Array in state(str(def["id"])).get("set", []):
		if Vector3(e[0], e[1], e[2]).distance_to(p) < gap:
			return false
	return true


## The first free place along the row, for the marker.
func _next_place() -> Variant:
	if _ghost == null:
		return null
	var n: int = trees(def)
	for gap: float in [TREE_GAP + 1.8, TREE_GAP]:  # with room to stand beside it first
		for k: int in n:
			var p: Vector3 = _field().terrain.ground((_air * Vector3(lerpf(-ROW_LONG + 2.0, ROW_LONG - 2.0, float(k) / (n - 1)), 0, 0)).normalized())
			if fits(p, gap):
				return p
	return _air.origin


func _plant() -> void:
	if _ghost == null or not _ghost.visible or _busy:
		return
	var s: Dictionary = state(str(def["id"]))
	var planted: Array = s.get_or_add("set", [])
	var p: Vector3 = _ghost.global_position
	planted.append([p.x, p.y, p.z, cargo(def)[planted.size()], Time.get_unix_time_from_system()])
	Audio.play("chime", 0.8 + 0.07 * planted.size(), -7.0)
	Vfx.burst("dust", p + p.normalized() * 0.3, FxPalette.dust(0.5), 0.9)
	_ghost.visible = false
	_dress_ghost()
	_keep()
	_stand_row()
	var tree: Node3D = _row[_row.size() - 1]
	var full: Vector3 = tree.scale
	tree.scale = full * 0.05
	tree.create_tween().tween_property(tree, "scale", full, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if planted.size() >= trees(def):
		_finish()


## The windbreak of a parcel that belongs at this base, grown as far as its time.
func _stand_row() -> void:
	for d: Dictionary in all():
		if str(d["to"]) != PlanetSteps.planet() or int(d["base"]) != _site:
			continue
		var planted: Array = state(str(d["id"])).get("set", [])
		while _row.size() < planted.size():
			var e: Array = planted[_row.size()]
			var k: float = grown(float(e[4]))
			var tree: Node3D = _tree(str(e[3]), 0 if k < 0.34 else (1 if k < 0.8 else 2), lerpf(1.0, 1.15, k))
			add_child(tree)
			var p := Vector3(e[0], e[1], e[2])
			var stand: Transform3D = _stand(p, _pad())
			var size: Vector3 = tree.scale
			tree.global_transform = Transform3D(stand.basis.rotated(stand.basis.y, _row.size() * 2.1), stand.origin)
			tree.scale = size
			_row.append(tree)


## 0 when it was planted, 1 once it is a grown tree.
static func grown(since: float) -> float:
	return clampf((Time.get_unix_time_from_system() - since) / GROW_S, 0.0, 1.0)


## 1: the wind as it always was. Each tree takes its share away.
static func wind(d: Dictionary) -> float:
	return 1.0 - clampf(float((state(str(d["id"])).get("set", []) as Array).size()) / trees(d), 0.0, 1.0)


## Dust in the wind over the yard: thinner with each tree, and still in the end.
func _blow(delta: float) -> void:
	var on: bool = _ghost != null and not def.is_empty() and wind(def) > 0.0
	if not on:
		if _streaks != null:
			_streaks.queue_free()
			_streaks = null
		return
	if _streaks == null:
		_streaks = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var quad := QuadMesh.new()
		quad.size = Vector2(3.4, 0.045)
		quad.orientation = PlaneMesh.FACE_Y
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(1.0, 0.86, 0.66, 0.34)
		quad.material = mat
		mm.mesh = quad
		mm.instance_count = STREAKS
		_streaks.multimesh = mm
		_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_streaks.custom_aabb = AABB(-STREAK_BOX, STREAK_BOX * 2.0)
		add_child(_streaks)
		_streaks.global_transform = Transform3D(_air.basis, _air.origin + _air.basis.z * STREAK_BOX.z * 0.3)
		_streak_at.resize(STREAKS)
		for i: int in STREAKS:
			_streak_at[i] = Vector3(randf_range(-0.5, 0.5), randf_range(0.05, 1.0), randf_range(-0.5, 0.5)) * STREAK_BOX
	_gust += delta
	var speed: float = STREAK_SPEED * (0.75 + 0.25 * sin(_gust * 0.9))
	_streaks.multimesh.visible_instance_count = ceili(STREAKS * wind(def))
	for i: int in STREAKS:
		var v: Vector3 = _streak_at[i]
		v.z += speed * delta * (0.8 + 0.4 * float(i % 5) / 4.0)
		if v.z > STREAK_BOX.z * 0.5:
			v = Vector3(randf_range(-0.5, 0.5) * STREAK_BOX.x, randf_range(0.05, 1.0) * STREAK_BOX.y, -STREAK_BOX.z * 0.5)
		_streak_at[i] = v
		_streaks.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -PI * 0.5), v + Vector3.UP * sin(_gust * 2.0 + i) * 0.2))


## The last tree stands: a look along the row, and it is still.
func _finish() -> void:
	_busy = true
	offer = false
	var d: Dictionary = def
	var s: Dictionary = state(str(d["id"]))
	s["at"] = "done"
	_keep()
	GameState.add_currency("parts", BigNum.from_float(float(d.get("parts", 0))))
	await get_tree().create_timer(1.6).timeout
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.5)
	await film.hold(0.6)
	var up: Vector3 = _air.basis.y
	var a: Vector3 = _air * Vector3(ROW_LONG + 7.0, 2.0, 5.0)
	var z: Vector3 = _air * Vector3(ROW_LONG + 9.0, 4.6, 13.0)
	var look: Vector3 = _air * Vector3(0.0, 1.6, 2.0)
	film.cam.fov = 48.0
	film.cam.look_at_from_position(a, look, up)
	film.cam.create_tween().tween_method(func(k: float) -> void:
		film.cam.look_at_from_position(a.lerp(z, k), look, up), 0.0, 1.0, 17.0).set_trans(Tween.TRANS_SINE)
	film.fade_to(0.0, 1.0)
	await film.hold(1.4)
	for l: Variant in d["last"]:
		film.wren(tr(str(l)))
		if await film.hold(4.6):
			break
	EventBus.toast.emit(tr(str(d["done"])), "reward")
	Audio.play("fanfare", 1.0, -8.0)
	await film.end()
	_free(_ghost)
	_ghost = null
	_busy = false


# --- What the things look like -----------------------------------------------------------------------

func _tree(kind: String, age: int, size: float) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FloraKit.mesh(FloraKit.tree(FloraKit.TREES.find(kind), age, false))
	mi.material_override = FloraKit.material()
	mi.scale = Vector3.ONE * size
	return mi


## The soil round a young tree's roots.
func _ball(on: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.26
	m.height = 0.42
	mi.mesh = m
	mi.material_override = _paint(Color(0.24, 0.16, 0.1))
	on.add_child(mi)


func _crate() -> Node3D:
	var b := KitMesh.Builder.new(5117, OchreSites.KIT_PALETTE, "repaired")
	KitProps.crate(b, KitMesh.xf(Vector3.ZERO), Vector3(1.05, 0.7, 1.05))
	return KitMesh.instance(b, "repaired", false)


func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
