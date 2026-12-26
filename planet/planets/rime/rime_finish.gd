extends Node3D
## [rime-finish] Rime's own moment at 100% clean: the lake wakes.
## WREN's promise on landing was "You used to ask me what a lake sounds like. Let's wake this one
## up so you can hear it." The film keeps it: the dead grey lake with its dark base; the ice turns
## clear and a long crack runs through it; the plates drift apart over deep water; moss, snow
## flowers, a fox and a seal; inside the glasshouse the seedlings somebody left wrapped in a coat
## (data/homeward.json rime_half, rime_restored); then the first picture again, awake: the lit
## base, the aurora and both of them in the water.
## The film is shot on a set of its own (rime_finish_set.gd) under a letterbox (story/cine.gd: Space
## pauses, Esc skips, HUD and controls always come back). Shots, tracks and numbers:
## data/planets/rime/finish.json.
##   RimeFinish.play(world, ctx) -> Node   ctx: planet, index, lumi, site (all optional)
##   ctx.site is the nearest base's index (systems/homeward_director.gd _play_finish) or, in the
##   preview, the site's node.
## The returned node emits `finished` exactly once (also when skipped), never before play() has
## returned. It never pauses the tree, may be freed at any moment, and stays afterwards as a
## thawed pool beside the base with plants on its banks, and a fainter aurora (a second play()
## replaces it). Where the pool lies is kept in the world's save (GameState.flags["rime_lead"],
## relative to that base), and RimeFinish.restore(world) lays it again on a later load (hooks.gd
## calls it when the globe is built; saves from before the film had its set load the same). A low
## unseen rim (PhysLayers.PROP) keeps Lumi off the water.
## The water is one level stretch: the line is chosen where the ground under the whole pool is
## level (at a base: the open ice just outside the camp's own drifts), it is shortened to the
## longest level stretch where it must be, and lead_check() measures it. The moment never starts
## while an arrival card, a title, a menu or a line of WREN's is up: it waits (wait_max_s at most).
## Preview: planet/planets/rime/finish_preview.tscn. In the game, the real path:
##   -- --fresh --orbit-planet=rime --planet-start=rime --no-intro --all-tech --planet-restore=S
##   --rime-finish-dress (dev: the base lit and WREN's tower up, as at a real 100%)
##   --rime-finish-skip=S / --rime-finish-pause=S (dev: Esc / Space S film seconds in)
##   --rime-finish-stills=3,9.5 --rime-finish-out=/abs/DIR (dev: single pictures, then it ends)
##   --rime-finish-look (dev: after a load, Lumi by the restored water, looking across it)
##   --rime-finish-probe[=quit] (dev, headless is fine unless --rime-finish-out=DIR asks for DIR/world.png: after the film prints PASS / FAIL lines:
##   is the water one stretch, and does the rim stop Lumi, driven with real key presses from both
##   sides, and let him walk away; add --orbit-hop=K --hop-skip for base K)

signal finished

const GROUP: StringName = &"rime_finish"
const STAGE_LAYER: int = 15  # over the world's own cards, under the menus (story/finish/verdance_finish.gd)
const SAVE_KEY := "rime_lead"
const CFG_PATH := "res://data/planets/rime/finish.json"
const LEAD_SHADER := preload("res://planet/planets/rime/rime_lead.gdshader")
const AURORA_SHADER := preload("res://planet/planets/rime/rime_aurora.gdshader")
const SET_SCRIPT := preload("res://planet/planets/rime/rime_finish_set.gd")
const PAN_SHADER := preload("res://planet/planets/rime/rime_pan.gdshader")

## Places the water should be seen from (x to the open side, y up, z along it from its start), checked
## when its line is chosen: from the bank on the side away from the base.
## y is the height over the ground under the camera, so a drift lifts it and never hides the view.
const CAM_SPOTS: Array[Vector3] = [Vector3(3.5, 2.2, -7.0), Vector3(6.0, 3.0, -2.0), Vector3(13.0, 5.5, 9.0), Vector3(19.0, 5.5, 11.0)]

# l10n:begin
const LINES: Array[String] = [
	"You used to ask me what a lake sounds like. Listen.",
	"There. That is what a lake sounds like.",
	"Someone asked us to keep them warm. They're more than fine.",
]
# l10n:end

var world: Node
var ctx: Dictionary = {}
## True once `finished` went out.
var done: bool = false
## Film seconds so far (dev capture reads it).
var _t: float = 0.0

var _cfg: Dictionary = {}
var _cine: Cine
var _fb := Basis()  # the local ground frame: x right of the crack, y up, z along it
var _o := Vector3.ZERO  # where the crack starts (ground)
var _lumi_at := Vector3.ZERO
var _side: float = 1.0  # which side of the crack the camera keeps to
var _len: float = 34.0
var _path: PackedVector3Array = PackedVector3Array()  # ground points along the crack, 1 m apart
var _lead_mat: ShaderMaterial
var _aurora_mats: Array[ShaderMaterial] = []
var _glow_mat: ShaderMaterial
var _steam: CPUParticles3D
var _lamp: OmniLight3D
var _cues: Dictionary = {}
var _ending: bool = false
var _slow: float = 0.0
## Set by restore(): no film, the rest state at once from the saved place.
var saved: Dictionary = {}
var _site_i: int = -1
var _rim: StaticBody3D
var _waiting: bool = false  # restore: until the base's ground is there
var _near: float = 1.0  # after the film: how much of the aurora shows from where Lumi is
var _near_acc: float = 0.0
var _dev_keys: Dictionary = {}
var _s0: float = 0.0  # how far along the chosen line the lead begins (the wander keeps its phase)
var _gy: PackedFloat32Array = PackedFloat32Array()  # the ground's own height under each path point
var _apron: PackedFloat32Array = PackedFloat32Array()  # ground height at the ribbon's two outer edges, per point
var _holding: bool = false  # play(): waiting for an arrival card or a WREN line to clear
var _hold_t: float = 0.0
var _calm_t: float = 0.0
var _lap: AudioStreamPlayer  # the open water's quiet lapping (after the film too)
var _lap_k: float = 0.0
var _pan_mat: ShaderMaterial
var _settled: bool = false  # the rest state is laid (under the closing fade)
var _set: SubViewportContainer  # the film's set (rime_finish_set.gd), while it is open
var _layer: CanvasLayer
var _veil: ColorRect  # the film's own black, over the set
var _took_3d: bool = false  # the world is not drawn behind the set
var _rolling: bool = false
var _shot_i: int = -1
var _fade_t: float = 0.0


static func play(p_world: Node, p_ctx: Dictionary = {}) -> Node:
	if not is_instance_valid(p_world) or not p_world.is_inside_tree():
		return null
	for old: Node in p_world.get_tree().get_nodes_in_group(GROUP):
		old.remove_from_group(GROUP)
		var rim: Node = old.get_node_or_null("Rim")
		if rim:
			rim.free()  # at once: the new moment's ground rays must not land on the old rim
		old.queue_free()
	var n: Node3D = (load("res://planet/planets/rime/rime_finish.gd") as GDScript).new()
	n.name = "RimeFinish"
	n.set("world", p_world)
	n.set("ctx", p_ctx)
	n.add_to_group(GROUP)
	p_world.add_child(n)
	return n


## The opened water and the wider aurora of a moment that has played, laid again after a load.
## Null when this world has none.
static func restore(p_world: Node, _p_ctx: Dictionary = {}) -> Node:
	var d: Variant = GameState.flags.get(SAVE_KEY)
	if not (d is Dictionary) or not is_instance_valid(p_world) or not p_world.is_inside_tree():
		return null
	if not (p_world.get_tree().get_nodes_in_group(GROUP).is_empty()):
		return null
	var n: Node3D = (load("res://planet/planets/rime/rime_finish.gd") as GDScript).new()
	n.name = "RimeFinish"
	n.set("world", p_world)
	n.set("saved", d)
	n.add_to_group(GROUP)
	p_world.add_child(n)
	return n


static func config() -> Dictionary:
	if not FileAccess.file_exists(CFG_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return d if d is Dictionary else {}


func _f(key: String, fallback: float) -> float:
	return float(_cfg.get(key, fallback))


func _ready() -> void:
	_cfg = config()
	_len = _f("length_m", 34.0)
	if not saved.is_empty():
		done = true
		_t = _total()
		_waiting = true
		return
	if _clear_to_start():
		_begin()
	else:
		_holding = true
		print("[rime-finish] waits for the screen to clear")


## For the director's time limit: it has not begun yet.
func waits() -> bool:
	return _holding


## A menu, the map, the rocket's list, a flight or another film. The film never begins over one of these,
## however long that takes: over the map it kept the map's camera as the one to give back at the end.
func _screen_taken() -> bool:
	if not is_instance_valid(world):
		return false
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	var home: HomewardDirector = HomewardDirector.of(world)
	return home != null and not home._quiet()


## Nothing else has the screen: no arrival card or title, no line of WREN's on the bar or
## waiting, no menu or map. (The caller asks HomewardDirector._quiet too, but Lumi can open
## the map while the film waits for a card or a line.)
func _clear_to_start() -> bool:
	if not is_instance_valid(world):
		return true
	if _screen_taken():
		return false
	for c: Node in world.get_children():
		if c is WorldBanner and not c.is_queued_for_deletion():
			return false
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ and os_.purpose and os_.purpose.title_node() != null:
		return false
	var subs: Subtitles = Subtitles.current
	if is_instance_valid(subs) and subs.is_inside_tree() and subs.is_busy():
		return false
	var wv: Variant = world.get("wren")
	if wv is Wren and (wv as Wren).awake() and (wv as Wren).queued() > 0:
		return false
	return true


## The film starts: the place is chosen now (Lumi may have moved while it waited).
func _begin() -> void:
	_holding = false
	if DevHooks.has("rime-finish-dress"):
		_dev_dress()
	var t0: int = Time.get_ticks_usec()
	_place()
	_build_all()
	visible = false  # the world keeps its secret until the film is over
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	StoryScene.stand_still(world)
	if DevHooks.has("intro-frames"):  # dev: the moment as a frame sequence (tools/intro_capture.gd)
		var cap: Node = DevHooks.tool("intro_capture").new()
		cap.intro = self
		add_child(cap)
	_open_set()
	print("[rime-finish] begins (%.0f s, lead %.0f m, laid in %.1f ms%s)" % [_total(), _len, (Time.get_ticks_usec() - t0) / 1000.0,
		", after %.1f s wait" % _hold_t if _hold_t > 0.0 else ""])


func _total() -> float:
	var s: float = 0.0
	for sh: Dictionary in _cfg.get("shots", []):
		s += float(sh.get("dur", 0.0))
	return s


func _build_all() -> void:
	_build_pan()
	_build_lead()
	_build_glows()
	_build_steam()
	_build_aurora()
	_build_shore()
	_clear_plants()


## Wild plants keep off the water and its ice (CellVerdure asks its own-ground nodes): grass stood in the
## open lead. The cells near it choose their spots again.
func grows_at(p: Vector3) -> bool:
	# The far side of the globe can have the same x and z.
	if absf(p.y) > 40.0 or p.z < -5.0 or p.z > _len + 5.0:
		return true
	return absf(p.x - _path_at(clampf(p.z, 0.0, _len)).x) > _reach(clampf(p.z, 0.0, _len)) + _f("pan_m", 8.0) * 0.6


## The water can return before the plants. In slice_orbit the node enters the world before setup
## gives it a name, so watch for its type until it arrives.
func _clear_plants() -> void:
	if not is_instance_valid(world) or _path.size() < 2:
		return
	var cv := world.get_node_or_null("CellVerdure") as CellVerdure
	if cv:
		_keep_bare(cv)
	elif not DevHooks.has("life-off") and not world.child_entered_tree.is_connected(_keep_bare):
		world.child_entered_tree.connect(_keep_bare)


func _keep_bare(plants: Node) -> void:
	if not plants is CellVerdure:
		return
	_stop_waiting_for_plants()
	(plants as CellVerdure).keep_ground(self, global_transform * _path_at(_len * 0.5), _len * 0.5 + 12.0)


func _stop_waiting_for_plants() -> void:
	if is_instance_valid(world) and world.child_entered_tree.is_connected(_keep_bare):
		world.child_entered_tree.disconnect(_keep_bare)


func _sm() -> SiteManager:
	var os_: OrbitSites = OrbitSites.of(world) if is_instance_valid(world) else null
	return os_.sm if os_ and os_.sm else null


## Dev: the nearest base lit and WREN's tower up, as they are at a real 100%.
func _dev_dress() -> void:
	var sm: SiteManager = _sm()
	var i: int = int(ctx.get("site", -1)) if ctx.get("site") is int else -1
	if sm and i >= 0 and i < sm.levels.size() and sm.levels[i] < 3:
		sm.set_level(i, 3)
	if sm and i >= 0 and sm.prefab(i) != null:
		sm.prefab(i).set_restoration(1.0)
	if SignalTower.tier() == 0:
		GameState.flags["signal_tower"] = 2


# --- After a load ---------------------------------------------------------------------------------

## Waits for the base the water lies by (its root gives the place, its ground the heights of the
## side cracks and the warm patches), then builds the rest state.
func _restore_step() -> void:
	var sm: SiteManager = _sm()
	var i: int = int(saved.get("site", -1))
	var xf: Variant = _saved_xf()
	if xf == null:
		_waiting = false
		queue_free()
		return
	var root_xf := Transform3D()
	if i >= 0:
		if sm == null or i >= sm.roots.size() or not is_instance_valid(sm.roots[i]) or sm.prefab(i) == null:
			return  # not built yet (bases stream in round Lumi)
		root_xf = sm.roots[i].global_transform
	_waiting = false
	_site_i = i
	var g: Transform3D = root_xf * (xf as Transform3D)
	_fb = g.basis.orthonormalized()
	_o = g.origin
	global_transform = Transform3D(_fb, _o)
	_path = PackedVector3Array()
	var raw: Array = saved.get("path", [])
	for k: int in range(0, raw.size() - 2, 3):
		_path.append(Vector3(float(raw[k]), float(raw[k + 1]), float(raw[k + 2])))
	if _path.size() < 4:
		queue_free()
		return
	_len = float(_path.size() - 1)
	_apron = PackedFloat32Array()
	for v: Variant in (saved.get("apron", []) as Array):
		_apron.append(float(v))
	_side = -1.0 if float(saved.get("side", 1.0)) < 0.0 else 1.0
	_build_all()
	_build_rim()
	_rest()
	_lap_start()
	print("[rime-finish] restored at base %d" % i)
	if DevHooks.has("rime-finish-look"):  # dev: Lumi by the restored water, looking across it at the camp
		var lumi: Node3D = _lumi()
		if lumi is Patch:
			var c: Vector3 = _path_at(_len * 0.5)
			(lumi as Patch).place_on_sphere(_o + _fb * Vector3(c.x + _side * (_half_width(_len * 0.5) + 9.0), c.y + 0.5, _len * 0.5), _fb * Vector3(-_side, 0, 0))


func _saved_xf() -> Variant:
	var a: Variant = saved.get("xf")
	if not (a is Array) or (a as Array).size() != 12:
		return null
	var v: Array = a
	return Transform3D(Basis(Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5])),
		Vector3(float(v[6]), float(v[7]), float(v[8]))), Vector3(float(v[9]), float(v[10]), float(v[11])))


## Where the water opened, for the next load: the frame relative to the base's root (the globe's
## own place when no base is near) and the path's points.
func _remember() -> void:
	var sm: SiteManager = _sm()
	var root_xf := Transform3D()
	var i: int = _site_i
	if sm == null or i < 0 or i >= sm.roots.size() or not is_instance_valid(sm.roots[i]):
		i = -1
		if sm == null:
			return  # no globe (the preview, a test): nothing to come back to
	else:
		root_xf = sm.roots[i].global_transform
	var l: Transform3D = root_xf.affine_inverse() * Transform3D(_fb, _o)
	var xf: Array = []
	for v: Vector3 in [l.basis.x, l.basis.y, l.basis.z, l.origin]:
		xf.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
	var pts: Array = []
	for p: Vector3 in _path:
		pts.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
	var apron: Array = []
	for v: float in _apron:
		apron.append(snappedf(v, 0.01))
	GameState.flags[SAVE_KEY] = {"site": i, "side": _side, "xf": xf, "path": pts, "apron": apron}
	# Kept at once, as the relic and the letter that follow are: a quit now must not lose the water.
	if not SaveManager.in_flight():
		SaveManager.save_game.call_deferred()


## A low unseen rim round the open water: Lumi glides up to the edge, not out over it. Boxes
## along the lens (PROP: solid for Lumi, robots and bales, not for the camera's arm).
func _build_rim() -> void:
	if _rim and is_instance_valid(_rim):
		return
	_rim = StaticBody3D.new()
	_rim.name = "Rim"
	_rim.collision_layer = PhysLayers.PROP
	_rim.collision_mask = 0
	var h: float = _f("rim_h_m", 1.6)
	var s: float = 0.5
	while s < _len:
		if _half_width(s) > 0.2:
			# As wide as the water can be here (its broken edge, its wobble) and a little more.
			var hw: float = _half_width(s) * 1.45 + 0.35
			var a: Vector3 = _path_at(s - 0.5)
			var b: Vector3 = _path_at(s + 0.5)
			var box := BoxShape3D.new()
			box.size = Vector3(hw * 2.0, h, 1.3)
			var cs := CollisionShape3D.new()
			cs.shape = box
			var fwd: Vector3 = (b - a).normalized()
			cs.transform = Transform3D(Basis(Vector3.UP.cross(fwd).normalized(), Vector3.UP, fwd), _path_at(s) + Vector3(0, h * 0.5 - 0.3, 0))
			_rim.add_child(cs)
		s += 1.0
	add_child(_rim)
	_step_lumi_off()


## Lumi out of the water if the lead opened under her (done behind the film's closing fade).
func _step_lumi_off() -> void:
	var lumi: Node3D = _lumi()
	if lumi == null or _path.size() < 2:
		return
	var l: Vector3 = _fb.inverse() * (lumi.global_position - _o)
	if l.z < -1.0 or l.z > _len + 1.0:
		return
	var c: Vector3 = _path_at(l.z)
	var reach: float = _half_width(l.z) * 1.45 + 0.35 + 0.8
	if absf(l.x - c.x) >= reach or absf(l.y - c.y) > 3.0:
		return
	var sgn: float = _side if absf(l.x - c.x) < 0.2 else signf(l.x - c.x)
	lumi.global_position += _fb.x * (c.x + sgn * reach - l.x)


# --- Where --------------------------------------------------------------------------------------

func _lumi() -> Node3D:
	var l: Variant = ctx.get("lumi")
	if l is Node3D and is_instance_valid(l):
		return l
	var p: Variant = world.get("patch") if is_instance_valid(world) else null
	return p as Node3D if p is Node3D and is_instance_valid(p) else null


func _site_centre() -> Variant:
	var s: Variant = ctx.get("site")
	if s is Node3D and is_instance_valid(s):
		return (s as Node3D).global_position
	if s is Vector3:
		return s
	if s is int or s is float:  # the game: the nearest base's index
		var sm: SiteManager = _sm()
		var i: int = int(s)
		if sm and i >= 0 and i < sm.roots.size() and is_instance_valid(sm.roots[i]) and sm.prefab(i) != null:
			_site_i = i
			return sm.roots[i].global_position
	return null


## Ground under p (a ray along the local up; the terrain, the site's ice). `ok` false when nothing
## was hit: the point then stays on the plane through the start.
func _ground(p: Vector3, up: Vector3) -> Array:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return [p, false]
	var q := PhysicsRayQueryParameters3D.create(p + up * 5.0, p - up * 7.0)
	var lumi: Node3D = _lumi()
	var skip: Array[RID] = []
	if lumi is CollisionObject3D:
		skip.append((lumi as CollisionObject3D).get_rid())
	if _rim and is_instance_valid(_rim):
		skip.append(_rim.get_rid())  # our own unseen rim is not ground
	q.exclude = skip
	var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return [p, false]
	return [hit["position"] as Vector3, true]


## Is the lead one unbroken stretch of water? Samples the ground under the open water and its ice
## walls on its own grid (rays, and the globe's own height where there is one):
##   over   how far the highest ground stands above the water's surface (m; 0 or less = none does)
##   float  how far the water lies above the lowest ground under it (m)
##   n      ground samples found, len the lead's length (m)
func lead_check() -> Dictionary:
	var over: float = -INF
	var low: float = INF
	var n: int = 0
	var sm: SiteManager = _sm()
	var s: float = 0.0
	while s <= _len and _path.size() >= 2:
		var c: Vector3 = _path_at(s)
		var hw: float = _half_width(s) * 1.45 + 0.45
		for j: int in 11:
			var q: Vector3 = Vector3(c.x + hw * (j - 5) / 5.0, c.y, s)
			var w: Vector3 = _o + _fb * q
			var hg: Array = _ground(w, _fb.y)
			var gy: float = -INF
			var top: float = -INF  # what is seen: the camp's own ice lies over the globe's
			if hg[1]:
				gy = ((hg[0] as Vector3) - _o).dot(_fb.y)
				top = gy
			if sm and sm.terrain:
				gy = maxf(gy, (sm.terrain.ground(w.normalized()) - _o).dot(_fb.y))
			if gy > -INF:
				n += 1
				over = maxf(over, gy - (c.y + 0.06))  # the ribbon's own lift
				low = minf(low, top if top > -INF else gy)
		s += 0.37
	return {"over": over if n > 0 else 0.0, "float": (_path[0].y - low) if n > 0 else 0.0, "n": n, "len": _len}


## How far the lead's middle strays from its straight line, s metres along the chosen line.
static func _wander(s: float) -> float:
	return sin(s * 0.21) * 1.1 + sin(s * 0.47 + 1.3) * 0.35


## Half the width that must be level s metres along: the open water (the shader's broken edge
## can widen it by a half), the ice wall and room for the edge's own wobble.
func _reach(s: float) -> float:
	return _half_width(s) * 1.45 + 0.9


## How many things stand close in front of a camera at `eye` looking at `look`: a fan of rays
## cam_clear_m long. A block of ice or a drift a few metres from the lens spoils the shot even
## when the water behind it can still be seen.
func _near_blockers(eye: Vector3, look: Vector3, up: Vector3) -> int:
	var fwd: Vector3 = (look - eye).normalized()
	var n: int = 0
	var reach: float = _f("cam_clear_m", 6.0)
	for yaw: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
		var d: Vector3 = fwd.rotated(up, yaw)
		var rt: Vector3 = d.cross(up).normalized()
		for pitch: float in [0.06, -0.08, -0.2]:
			if _first_hit(eye, eye + d.rotated(rt, pitch) * reach) < INF:
				n += 1
	return n


## Picks the lead's line. At a base: across open ice round the camp, on Lumi's side by choice,
## so the camp stands behind the water. Away from one: starting a few steps from Lumi. Of all the
## lines tried, the one whose ground is level for the longest stretch wins (water lies level: a
## drift across it would cut it in two), then the one the camera sees best. Where no line is
## level for the whole length the lead is the longest level stretch, never shorter than
## level_min_m.
func _place() -> void:
	var lumi: Node3D = _lumi()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = lumi.global_position if lumi else (cam.global_position if cam else global_position)
	var up: Vector3 = WorldUp.at(world, at)
	var g: Array = _ground(at, up)
	_lumi_at = g[0] if g[1] else at
	var fb: Basis = Basis() if up.is_equal_approx(Vector3.UP) else SphereGrid.frame(up)
	var want := Vector3.ZERO
	var centre: Variant = _site_centre()
	if centre is Vector3:
		want = WorldUp.flat(world, at, at - (centre as Vector3))
	if want == Vector3.ZERO and cam:
		want = WorldUp.flat(world, at, -cam.global_basis.z)
	if want == Vector3.ZERO:
		want = fb.z
	var lead_in: float = _f("start_m", 5.0)
	var full: float = _len
	var n_rows: int = int(full)
	var tol: float = _f("level_tol_m", 0.3)
	var min_len: int = mini(int(_f("level_min_m", 18.0)), n_rows)
	var half: float = _f("width_m", 2.5) * 1.45 + 0.9
	# Candidate lines: [start, direction, cost of choosing it, outer side (+1 / -1 / 0 unknown)].
	var cands: Array = []
	if centre is Vector3 and WorldUp.flat(world, at, at - (centre as Vector3)) != Vector3.ZERO \
			and (at - (centre as Vector3)).length() < _f("camp_near_m", 75.0):
		var c: Vector3 = centre
		var rings: Array = _cfg.get("camp_rings_m", [_f("camp_ring_m", 29.0)])
		for ri: int in rings.size():
			for i: int in 16:
				var ang: float = TAU * i / 16.0
				var out: Vector3 = want.rotated(up, ang)
				var along: Vector3 = up.cross(out)
				cands.append([c + out * float(rings[ri]) - along * (full * 0.5 + lead_in), along, absf(wrapf(ang, -PI, PI)) * 0.25 + ri * 0.15, -1.0])
	else:
		for i: int in 16:
			var ang: float = TAU * i / 16.0
			cands.append([_lumi_at, want.rotated(up, ang), absf(wrapf(ang, -PI, PI)) * 0.12, 0.0])
	# First the ground: for every line, its longest level stretch.
	for cand: Array in cands:
		var from: Vector3 = cand[0]
		var dir: Vector3 = cand[1]
		var right: Vector3 = up.cross(dir)
		var hi := PackedFloat32Array()
		var lo := PackedFloat32Array()
		var misses: int = 0
		var last: float = _lumi_at.dot(up)
		for k: int in n_rows + 1:
			var mid_p: Vector3 = from + dir * (lead_in + k) + right * _wander(float(k))
			var r_hi: float = -INF
			var r_lo: float = INF
			for j: float in [-1.0, 0.0, 1.0]:
				var h: Array = _ground(mid_p + right * (j * half), up)
				if h[1]:
					last = (h[0] as Vector3).dot(up)
				else:
					misses += 1
				r_hi = maxf(r_hi, last)
				r_lo = minf(r_lo, last)
			hi.append(r_hi)
			lo.append(r_lo)
		var best_a: int = 0
		var best_b: int = 0
		var best_range: float = INF
		for a: int in n_rows - min_len + 1:
			var w_hi: float = -INF
			var w_lo: float = INF
			for b: int in range(a, n_rows + 1):
				w_hi = maxf(w_hi, hi[b])
				w_lo = minf(w_lo, lo[b])
				if w_hi - w_lo > tol:
					break
				if b - a >= min_len and (b - a > best_b - best_a or (b - a == best_b - best_a and w_hi - w_lo < best_range)):
					best_a = a
					best_b = b
					best_range = w_hi - w_lo
		var level_ok: bool = best_b > best_a
		if not level_ok:  # nowhere level: the calmest stretch of the shortest length
			for a: int in n_rows - min_len + 1:
				var w_hi: float = -INF
				var w_lo: float = INF
				for b: int in range(a, a + min_len + 1):
					w_hi = maxf(w_hi, hi[b])
					w_lo = minf(w_lo, lo[b])
				if w_hi - w_lo < best_range:
					best_range = w_hi - w_lo
					best_a = a
					best_b = a + min_len
		var ground_cost: float = (full - float(best_b - best_a)) * 0.2 + best_range * 2.0 + misses * 0.1
		if not level_ok:
			ground_cost += 20.0 + best_range * 6.0
		cand.append_array([best_a, best_b, best_range, ground_cost + float(cand[2])])
	# Then the picture, for the lines with the best ground.
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[7]) < float(y[7]))
	var best: Array = cands[0]
	var best_score: float = INF
	for ci: int in mini(cands.size(), 12):
		var cand: Array = cands[ci]
		var dir: Vector3 = cand[1]
		var right: Vector3 = up.cross(dir)
		var a0: float = float(cand[4])
		var ln: float = float(int(cand[5]) - int(cand[4]))
		var from: Vector3 = (cand[0] as Vector3) + dir * (lead_in + a0)
		var o_c: Vector3 = _ground(from, up)[0]
		var bumps: float = 0.0
		# Room either side: walls and tanks beside the water crowd the picture.
		for k: int in 6:
			var s: float = ln * (k + 0.5) / 6.0
			var chest: Vector3 = (_ground(from + dir * s + right * _wander(a0 + s), up)[0] as Vector3) + up * 1.2
			for sgn: float in [-1.0, 1.0]:
				if not _sees(chest, chest + right * sgn * 7.0):
					bumps += 0.6
		# The camera's places must be free too: a cabin beside the start hides the whole beat.
		var mid_c: Vector3 = _ground(from + dir * (ln * 0.45), up)[0] + up * 1.4
		var worst: float = INF
		for sgn: float in ([float(cand[3])] if float(cand[3]) != 0.0 else [1.0, -1.0]):
			var blocked_n: float = 0.0
			for si: int in CAM_SPOTS.size():
				var cp: Vector3 = CAM_SPOTS[si]
				var eye: Vector3 = _ground(o_c + right * (cp.x * sgn) + dir * cp.z, up)[0] + up * cp.y
				if not _sees(mid_c, eye):
					blocked_n += 2.0
				# The water itself must show: a drift between the camera and the lead hides it.
				for f: float in [0.15, 0.3, 0.5, 0.7, 0.85]:
					var wp: Vector3 = _ground(from + dir * (ln * f) + right * _wander(a0 + ln * f), up)[0] + up * 0.25
					if not _sees(wp, eye):
						blocked_n += 0.7
				# And the sky over the far shore, where the last shot looks.
				if not _sees(eye, eye + (right * (-sgn * 60.0) + up * 14.0).normalized() * 45.0):
					blocked_n += 1.0
				# Nothing close in front of the lens, least of all in the opening shots.
				var look: Vector3 = o_c + dir * (10.0 if si < 2 else ln * 0.5) + right * (-sgn * (2.0 if si < 2 else 10.0)) + up * 0.3
				blocked_n += _near_blockers(eye, look, up) * (3.0 if si < 2 else 1.5)
			worst = minf(worst, blocked_n)
		# Not under Lumi: the water opens beside her, never where she stands.
		if lumi and float(cand[3]) != 0.0:
			var rel: Vector3 = lumi.global_position - from
			var along_l: float = clampf(rel.dot(dir), 0.0, ln)
			if (rel - dir * along_l).length() < _f("width_m", 2.5) * 1.6 + 2.5:
				bumps += 8.0
		# The ground once more, closely: everything under the water and its walls on this stretch.
		var f_hi: float = -INF
		var f_lo: float = INF
		for k: int in int(ln) + 1:
			var mid_p: Vector3 = from + dir * float(k) + right * _wander(a0 + k)
			for j: int in 7:
				var hg: Array = _ground(mid_p + right * (half * (j - 3) / 3.0), up)
				if hg[1]:
					f_hi = maxf(f_hi, (hg[0] as Vector3).dot(up))
					f_lo = minf(f_lo, (hg[0] as Vector3).dot(up))
		var fine: float = maxf(f_hi - f_lo, 0.0) if f_hi > -INF else 0.0
		cand[6] = maxf(float(cand[6]), fine)
		var score: float = float(cand[7]) + bumps + worst + fine * 2.0 + maxf(fine - tol, 0.0) * 10.0
		if score < best_score:
			best_score = score
			best = cand
	var best_dir: Vector3 = (best[1] as Vector3).normalized()
	_s0 = float(best[4])
	_len = float(int(best[5]) - int(best[4]))
	var start: Vector3 = _ground((best[0] as Vector3) + best_dir * (lead_in + _s0), up)[0]
	if float(best[3]) != 0.0:
		_lumi_at = start - best_dir * lead_in  # the camera's heights are measured from here
	var x: Vector3 = up.cross(best_dir).normalized()
	_fb = Basis(x, up, best_dir)
	_o = start
	global_transform = Transform3D(_fb, _o)
	# The path, a gentle wander. Water lies level: one height for the whole lead, the highest
	# ground anywhere under the water and its ice walls, so nothing stands up through it.
	var level: float = -INF
	var last_y: float = 0.0
	for k: int in int(_len) + 1:
		var s: float = float(k)
		var lx: float = _wander(_s0 + s)
		var hgt: Array = _ground(_o + _fb * Vector3(lx, 0.0, s), up)
		if hgt[1]:
			last_y = ((hgt[0] as Vector3) - _o).dot(up)
		_gy.append(last_y)
		_path.append(Vector3(lx, 0.0, s))
	var s_chk: float = 0.0
	while s_chk <= _len:
		var mid_x: float = _wander(_s0 + s_chk)
		var r: float = _reach(s_chk)
		for j: int in 7:
			var hgt: Array = _ground(_o + _fb * Vector3(mid_x + r * (j - 3) / 3.0, 0.0, s_chk), up)
			if hgt[1]:
				level = maxf(level, ((hgt[0] as Vector3) - _o).dot(up))
		s_chk += 0.5
	if level == -INF:
		level = 0.0  # no ground at all (a bare test world)
	level += 0.03
	for i: int in _path.size():
		_path[i].y = level
		_gy[i] = minf(_gy[i], level)
	print("[rime-finish] sited: lead %.0f of %.0f m, ground within %.2f m, score %.1f, of %d lines" % [_len, full, float(best[6]), best_score, cands.size()])
	# The camera keeps to the side with the clearer view of the water and of the sky.
	var mid: Vector3 = _o + _fb * (_path[int(_len * 0.45)] + Vector3(0, 1.0, 0))
	var votes: float = 0.0
	for sgn: float in [1.0, -1.0]:
		for cp: Vector3 in CAM_SPOTS:
			var from: Vector3 = _o + _fb * Vector3(cp.x * sgn, cp.y, cp.z)
			if _sees(from, mid):
				votes += sgn
			if _sees(from, from + _fb * Vector3(-4.0 * sgn, 30.0, 60.0).normalized() * 45.0):
				votes += sgn
			votes -= sgn * _near_blockers(from, _o + _fb * Vector3(-sgn * 2.0, 0.3, 10.0), up)
	_side = -1.0 if votes < 0.0 else 1.0
	if float(best[3]) != 0.0:
		_side = float(best[3])  # x points at the camp, so the camera stands on the far side


func _sees(from: Vector3, to: Vector3) -> bool:
	return _first_hit(from, to) == INF


## Distance from `from` to the first thing between it and `to` (INF = a clear line). Cast both
## ways: trimesh colliders only stop a ray from their front.
func _first_hit(from: Vector3, to: Vector3) -> float:
	var w3d: World3D = get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return INF
	var near: float = INF
	var lumi: Node3D = _lumi()
	for pair: Array in [[from, to], [to, from]]:
		var q := PhysicsRayQueryParameters3D.create(pair[0], pair[1])
		if lumi is CollisionObject3D:
			q.exclude = [(lumi as CollisionObject3D).get_rid()]
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			near = minf(near, from.distance_to(hit["position"] as Vector3))
	return near


func _path_at(s: float) -> Vector3:
	var k: float = clampf(s, 0.0, float(_path.size() - 1))
	var i: int = mini(int(k), _path.size() - 2)
	return _path[i].lerp(_path[i + 1], k - float(i))


## Half width of the open water s metres along: a long lens, blunt at the near end.
func _half_width(s: float) -> float:
	var k: float = clampf(s / _len, 0.0, 1.0)
	return _f("width_m", 2.5) * pow(sin(PI * pow(k, 0.8)), 0.7) * smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.8, 1.0, k))


# --- Pieces -------------------------------------------------------------------------------------

## The sheet of lake ice the lead opens in: packed snow over ice, on the ground round the whole
## lead with a ragged shore (rime_pan.gdshader). The ground beside a camp may be earth, grass or
## frost; the water always opens in ice. It comes in softly in the film's first moments and stays.
func _build_pan() -> void:
	var out: float = _f("pan_m", 8.0)
	if out <= 0.0 or _path.size() < 2:
		return
	const COLS := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	var n: int = _path.size()
	var ext: int = int(_f("pan_end_m", 6.0))
	for i: int in range(-ext, n + ext):
		var ci: int = clampi(i, 0, n - 1)
		var p: Vector3 = _path[ci]
		var fwd: Vector3 = _path[mini(ci + 1, n - 1)] - _path[maxi(ci - 1, 0)]
		var right: Vector3 = Vector3.UP.cross(fwd).normalized()
		var centre: Vector3 = p + fwd.normalized() * float(i - ci)
		var half: float = _reach(float(ci)) + out
		var row: Array = []
		for j: int in COLS + 1:
			var u: float = float(j) / COLS * 2.0 - 1.0
			var q: Vector3 = centre + right * (u * half)
			var hg: Array = _ground(_o + _fb * q, _fb.y)
			var gy: float = ((hg[0] as Vector3) - _o).dot(_fb.y) if hg[1] else p.y - 0.03
			# Never over the water's level inside the lead; outside it lies on its ground.
			if absf(u * half) <= _reach(float(ci)) and i >= 0 and i < n:
				gy = minf(gy, p.y - 0.03)
			row.append([Vector3(q.x, gy + 0.035, q.z), Vector2(u, float(i)), Vector2(float(mini(i + ext, n + ext - 1 - i)), 0.0)])
		rows.append(row)
	for i: int in rows.size() - 1:
		for j: int in COLS:
			var quad: Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(quad[idx][1])
				st.set_uv2(quad[idx][2])
				st.add_vertex(quad[idx][0])
	_pan_mat = ShaderMaterial.new()
	_pan_mat.shader = PAN_SHADER
	_pan_mat.render_priority = 0
	var mi := MeshInstance3D.new()
	mi.name = "Pan"
	mi.mesh = st.commit()
	mi.material_override = _pan_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The lead's own ribbon. Across: the level middle (water, ice wall) out to _reach(), then an
## apron down to the ground at either edge, where the frosted lip fades out. Each vertex lies on
## its own ground and carries in UV2.y how far it rises to the water's level: the hairline runs
## along the ground, and the ice lifts that little as the water opens (rime_lead.gdshader).
func _lead_ribbon(st: SurfaceTool, widths: PackedFloat32Array) -> void:
	const APRON := 1.7
	const LIFT := 0.06
	var live: bool = saved.is_empty()
	var rows: Array = []
	var fresh_apron := PackedFloat32Array()
	for i: int in _path.size():
		var p: Vector3 = _path[i]
		var fwd: Vector3 = _path[mini(i + 1, _path.size() - 1)] - _path[maxi(i - 1, 0)]
		var right: Vector3 = Vector3.UP.cross(fwd).normalized()
		var e1: float = _reach(float(i))
		var row: Array = []
		for across: float in [-e1 - APRON, -e1, -e1 * 0.5, 0.0, e1 * 0.5, e1, e1 + APRON]:
			var q: Vector3 = p + right * across
			var outer: bool = absf(across) > e1 + 0.01
			var gy: float = p.y
			if live:
				var hg: Array = _ground(_o + _fb * q, _fb.y)
				gy = ((hg[0] as Vector3) - _o).dot(_fb.y) if hg[1] else p.y
				if outer:
					fresh_apron.append(gy)
			elif outer:
				var ai: int = i * 2 + (0 if across < 0.0 else 1)
				gy = _apron[ai] if ai < _apron.size() else p.y
			var y: float = gy if (live or outer) else p.y
			y = minf(y, p.y + (1.0 if outer else 0.0))  # an edge on a bank stays near the water's level
			var rise: float = 0.0 if outer else maxf(p.y - y, 0.0)
			row.append([Vector3(q.x, y + LIFT, q.z), Vector2(across, p.z), Vector2(widths[i], rise)])
		rows.append(row)
	if live:
		_apron = fresh_apron
	for i: int in rows.size() - 1:
		for j: int in 6:
			var quad: Array = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(quad[idx][1])
				st.set_uv2(quad[idx][2])
				st.add_vertex(quad[idx][0])


func _build_lead() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var widths := PackedFloat32Array()
	for i: int in _path.size():
		widths.append(_half_width(float(i)))
	_lead_ribbon(st, widths)
	_lead_mat = ShaderMaterial.new()
	_lead_mat.shader = LEAD_SHADER
	_lead_mat.render_priority = 2
	_lead_mat.set_shader_parameter("up_world", _fb.y)
	_lead_mat.set_shader_parameter("along_world", _fb.z)
	var mi := MeshInstance3D.new()
	mi.name = "Lead"
	mi.mesh = st.commit()
	mi.material_override = _lead_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# One warm light over the water, for the ice lips, the steam and Lumi.
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.7, 0.42)
	_lamp.omni_range = 15.0
	_lamp.omni_attenuation = 1.4
	_lamp.shadow_enabled = false
	_lamp.light_specular = 0.0  # no hot spot on the water
	_lamp.light_energy = 0.0
	_lamp.position = _path_at(_len * 0.42) + Vector3(0, 1.1, 0)
	add_child(_lamp)


## Warm light under the ice round the camp: soft amber patches on the ground that come up one
## after another, nearest first.
func _build_glows() -> void:
	var n: int = int(_f("under_ice_lights", 14.0))
	if n <= 0:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float wake = 0.0;
uniform vec3 warm : source_color = vec3(1.0, 0.6, 0.24);
varying float delay;
void vertex() { delay = INSTANCE_CUSTOM.x; }
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float on = smoothstep(delay, delay + 0.3, wake);
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	ALBEDO = warm;
	ALPHA = core * on * 0.5;
}"""
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = sh
	_glow_mat.render_priority = 1
	quad.material = _glow_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	var rng := RandomNumberGenerator.new()
	rng.seed = 5519
	var spots: Array = []
	var mid: Vector3 = _path_at(_len * 0.5)
	var tries: int = 0
	while spots.size() < n and tries < n * 6:
		tries += 1
		var ang: float = rng.randf() * TAU
		var dist: float = rng.randf_range(11.0, _f("lights_reach_m", 58.0))
		var lp: Vector3 = mid + Vector3(sin(ang) * dist, 0, cos(ang) * dist * 1.25)
		if absf(lp.x - _path_at(lp.z).x) < 7.0 and lp.z > -3.0 and lp.z < _len + 3.0:
			continue
		# Under ice only: on the lead's own sheet, or toward the camp and its snow (x points at it).
		var on_sheet: bool = absf(lp.x - _path_at(lp.z).x) < _reach(clampf(lp.z, 0.0, _len)) + _f("pan_m", 8.0) - 3.0 and lp.z > 0.0 and lp.z < _len
		if not on_sheet and (_site_i < 0 or lp.x < 6.0 or lp.x > _f("lights_camp_m", 34.0)):
			continue
		var hg: Array = _ground(_o + _fb * lp, _fb.y)
		if not hg[1]:
			continue
		var ly: float = ((hg[0] as Vector3) - _o).dot(_fb.y)
		if absf(ly - mid.y) > 1.6:  # a roof, a tank
			continue
		spots.append([Vector3(lp.x, ly + 0.09, lp.z), rng.randf_range(5.0, 10.0), clampf((dist - 11.0) / 50.0, 0.0, 1.0) * 0.7])
	mm.instance_count = spots.size()
	for i: int in spots.size():
		var r: float = spots[i][1]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1.0, r * rng.randf_range(0.6, 0.9))).rotated(Vector3.UP, rng.randf() * TAU), spots[i][0]))
		mm.set_instance_custom_data(i, Color(spots[i][2], 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UnderIce"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 8.0
	add_child(mmi)


func _build_steam() -> void:
	var st := CPUParticles3D.new()
	st.name = "Steam"
	st.amount = int(_f("steam_low" if Settings.quality <= 0 else "steam", 28.0 if Settings.quality <= 0 else 44.0))
	st.lifetime = 7.0
	st.local_coords = true
	var pts := PackedVector3Array()
	var s: float = 3.0
	while s < _len - 3.0:
		var hw: float = _half_width(s) * 0.6
		pts.append(_path_at(s) + Vector3(-hw, 0.15, 0))
		pts.append(_path_at(s) + Vector3(hw, 0.15, 0))
		pts.append(_path_at(s) + Vector3(0, 0.15, 0))
		s += 1.5
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	st.emission_points = pts
	st.direction = Vector3.UP
	st.spread = 14.0
	st.gravity = Vector3(0.08, 0.1, 0.0)
	st.initial_velocity_min = 0.25
	st.initial_velocity_max = 0.6
	st.scale_amount_min = 1.6
	st.scale_amount_max = 3.6
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.5))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	m.albedo_color = Color(0.95, 0.93, 0.9, 0.3)
	q.material = m
	st.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.35))
	cr.add_point(Vector2(1, 1.0))
	st.scale_amount_curve = cr
	st.emitting = false
	add_child(st)
	_steam = st


## What came back with the water: moss, grass, snow flowers and a few small trees along its banks,
## from the game's own plant kit. The same after every load (one seed), on the ground as it lies.
func _build_shore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3107
	var spots: Dictionary = {}
	var n: int = int(_f("shore_plants_low" if Settings.quality <= 0 else "shore_plants", 160.0))
	var trees: int = int(_f("shore_trees", 7.0))
	for i: int in n + trees:
		var tree: bool = i >= n
		var s: float = rng.randf_range(1.0, _len - 1.0)
		var sgn: float = 1.0 if rng.randf() < 0.5 else -1.0
		var out: float = _half_width(s) * 1.25 + (rng.randf_range(2.6, 5.5) if tree else 0.35 + pow(rng.randf(), 1.8) * 4.2)
		var c: Vector3 = _path_at(s)
		var q := Vector3(c.x + sgn * out, c.y, s)
		var hg: Array = _ground(_o + _fb * q, _fb.y)
		if not hg[1]:
			continue
		q.y = ((hg[0] as Vector3) - _o).dot(_fb.y)
		if absf(q.y - c.y) > 0.9:  # a bank, a wall
			continue
		var pick: float = rng.randf()
		var nm: String = "moss" if pick < 0.3 else ("grass_a" if pick < 0.45 else ("grass_b" if pick < 0.62 else ("flower_daisy" if pick < 0.86 else "flower_aster")))
		var size: float = rng.randf_range(0.3, 0.55)
		if tree:
			nm = "tree_pine_0" if i % 3 == 0 else ("tree_pine_1" if i % 3 == 1 else "tree_birch_1")
			size = rng.randf_range(0.6, 0.9) * (1.2 if nm.ends_with("0") else 0.55)
		if not spots.has(nm):
			spots[nm] = []
		(spots[nm] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), q - Vector3(0, 0.02, 0)))
	for nm: String in spots:
		var mesh: Mesh = FloraKit.mesh(nm)
		if mesh == null:
			continue
		var list: Array = spots[nm]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i: int in list.size():
			mm.set_instance_transform(i, list[i])
			var tint: Color = Color(0.62, 0.7, 1.0) if nm == "flower_aster" else Color(0.97, 0.98, 1.0)
			tint.a = fposmod(float(i) * 0.37, 0.98)
			mm.set_instance_custom_data(i, tint)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Shore_" + nm
		mi.multimesh = mm
		mi.material_override = FloraKit.material_near_fade() if nm.begins_with("tree") else FloraKit.material()
		mi.visibility_range_end = 120.0
		if not nm.begins_with("tree"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Three curtains across the sky the crack points at, far off and high.
func _build_aurora() -> void:
	var bands: Array = _cfg.get("aurora_bands", [
		{"r": 520.0, "az": -0.25, "span": 1.5, "h0": 120.0, "h1": 400.0, "k": 1.0},
		{"r": 640.0, "az": 0.55, "span": 1.2, "h0": 190.0, "h1": 520.0, "k": 0.75},
		{"r": 430.0, "az": -1.0, "span": 1.0, "h0": 150.0, "h1": 380.0, "k": 0.6},
	])
	for bi: int in bands.size():
		var b: Dictionary = bands[bi]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEG := 40
		const ROWS := 5
		var r: float = float(b.get("r", 500.0))
		# az is measured from where the last shot looks, mirrored with the camera's side.
		var az0: float = atan2(-_side * 33.0, 9.0) - _side * float(b.get("az", 0.0))
		var span: float = float(b.get("span", 1.2))
		var grid: Array = []
		for i: int in SEG + 1:
			var u: float = float(i) / SEG
			var az: float = az0 + (u - 0.5) * 2.0 * span
			var rr: float = r * (1.0 + 0.12 * sin(u * 11.0 + bi * 2.0) + 0.05 * sin(u * 29.0))
			var col: Array = []
			for j: int in ROWS + 1:
				var v: float = float(j) / ROWS
				var y: float = lerpf(float(b.get("h0", 120.0)), float(b.get("h1", 380.0)), v)
				col.append([Vector3(sin(az) * rr, y, cos(az) * rr), Vector2(u, v), Vector3(-sin(az), 0, -cos(az))])
			grid.append(col)
		for i: int in SEG:
			for j: int in ROWS:
				for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var e: Array = grid[i + int(c[0])][j + int(c[1])]
					st.set_normal(e[2])
					st.set_uv(e[1])
					st.add_vertex(e[0])
		var mat := ShaderMaterial.new()
		mat.shader = AURORA_SHADER
		mat.set_shader_parameter("phase", bi * 1.7)
		mat.set_shader_parameter("rays", 38.0 + bi * 9.0)
		mat.set_meta("k", float(b.get("k", 1.0)))
		mat.set_meta("at", float(b.get("at", 0.0)))
		var mi := MeshInstance3D.new()
		mi.name = "Aurora%d" % bi
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 60.0
		add_child(mi)
		_aurora_mats.append(mat)

# --- Sounds ---------------------------------------------------------------------------------------

## A recorded sound of the moment (draft PR 204), or today's stand-in on a build without it.
func _snd(rec: String, db: float, old: String, old_pitch: float, old_db: float, jitter: float = 0.04) -> void:
	if Audio.has_sound(rec):
		Audio.play(rec, 1.0, db, jitter, "film")  # a film's cue: heard under the film, ends with a skip
	elif old != "":
		Audio.play(old, old_pitch, old_db)
	if DevHooks.has("rime-finish-probe"):
		print("[rime-finish] sound at %.1f s: %s" % [_t, rec if Audio.has_sound(rec) else ("%s (stand-in)" % old if old != "" else "none")])


## The open water's quiet lapping, on its own player: it comes in with the water and stays.
func _lap_start() -> void:
	if _lap != null or not Audio.has_sound("lake_lap"):
		return
	var takes: Array = Audio.streams_of("lake_lap")
	if takes.is_empty() or not (takes[0] is AudioStream):
		return
	_lap = AudioStreamPlayer.new()
	_lap.name = "Lap"
	_lap.stream = takes[0]
	_lap.bus = "Ambience"
	_lap.volume_db = -70.0
	add_child(_lap)
	if DevHooks.has("rime-finish-probe"):
		print("[rime-finish] sound at %.1f s: lake_lap on its own player (%s, %.0f s%s)" % [_t, _lap.bus, _lap.stream.get_length(),
			", loops" if _lap.stream is AudioStreamWAV and (_lap.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED else ""])
	_lap.finished.connect(func() -> void:  # a take that does not loop by itself
		if is_instance_valid(_lap) and _lap_k > 0.001 and is_inside_tree():
			_lap.play())
	_lap_k = 0.0


## Heard by the water only: full within snd_lap_near_m of the lead, gone by snd_lap_far_m.
func _lap_step(delta: float) -> void:
	if _lap == null or not is_instance_valid(_lap) or _path.size() < 2:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var want: float = 1.0
	if cam:
		var d: float = INF
		for f: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
			d = minf(d, cam.global_position.distance_to(_o + _fb * _path_at(_len * f)))
		want = 1.0 - smoothstep(_f("snd_lap_near_m", 14.0), _f("snd_lap_far_m", 55.0), d)
	_lap_k = move_toward(_lap_k, want, delta / maxf(_f("snd_lap_fade_s", 4.0), 0.1))
	if _lap_k <= 0.001:
		if _lap.playing:
			_lap.stop()
		return
	if not _lap.playing:
		_lap.play()
	_lap.stream_paused = Engine.time_scale == 0.0
	_lap.volume_db = _f("snd_lap_db", -16.0) + linear_to_db(_lap_k)


func _exit_tree() -> void:
	_stop_waiting_for_plants()
	_close_set()  # freed or left midway: the world is drawn again
	if _lap and is_instance_valid(_lap):
		_lap.stop()


# --- The film -------------------------------------------------------------------------------------

## The opened water and the wider aurora as they stay in the world.
func _rest() -> void:
	if _lead_mat:
		_lead_mat.set_shader_parameter("glow", _f("glow_after", 0.7))
		_lead_mat.set_shader_parameter("glow_gain", _f("glow_gain", 0.26))
		_lead_mat.set_shader_parameter("t_slow", _slow)
		_lead_mat.set_shader_parameter("aurora", _f("aurora_after", 0.55) * _near)
	if _glow_mat:
		_glow_mat.set_shader_parameter("wake", 1.3)
	if _lamp:
		_lamp.light_energy = _f("glow_after", 0.7) * _f("lamp_energy", 1.6)
	if _steam:
		_steam.emitting = true
	for m: ShaderMaterial in _aurora_mats:
		m.set_shader_parameter("strength", _f("aurora_after", 0.55) * _near * float(m.get_meta("k", 1.0)) * _f("aurora_strength", 1.0))
		m.set_shader_parameter("t_slow", _slow)


## A track's value at film second t: [[second, value], ...], eased between the keys.
static func track(keys: Variant, t: float) -> float:
	if not (keys is Array) or (keys as Array).is_empty():
		return 0.0
	var list: Array = keys
	if t <= float(list[0][0]):
		return float(list[0][1])
	for i: int in range(1, list.size()):
		if t <= float(list[i][0]):
			var a: Array = list[i - 1]
			var b: Array = list[i]
			var k: float = clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			if b.size() < 3 or str(b[2]) != "linear":
				k = smoothstep(0.0, 1.0, k)
			return lerpf(float(a[1]), float(b[1]), k)
	return float(list[list.size() - 1][1])


## Goes to black, builds the film's set behind it, then shows it instead of the world.
func _open_set() -> void:
	var fade: float = _f("fade_in_s", 0.7)
	_cine.fade_to(1.0, fade)
	_layer = CanvasLayer.new()
	_layer.layer = STAGE_LAYER
	add_child(_layer)
	_set = SET_SCRIPT.new()
	_set.cfg = _cfg
	_set.visible = false
	_layer.add_child(_set)
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 0)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_veil)
	var waited: float = 0.0
	while is_instance_valid(_cine) and not _cine.skipped and (waited < fade + 0.05 or not _set.built):
		await _cine.frame
		waited += get_process_delta_time()
	if not is_instance_valid(_cine) or _cine.skipped:
		return
	get_viewport().disable_3d = true
	_took_3d = true
	_set.visible = true
	_veil.color.a = 1.0
	# Everything the film will show is drawn once under the black, the restored base and the plants
	# too: what the graphics chip meets for the first time makes a frame slow.
	for sh: Dictionary in _cfg.get("shots", []):
		_t = _start_of(sh) + float(sh["dur"]) * 0.8
		_frame(0.0)
		_veil.color.a = 1.0
		await _cine.frame
		if not is_instance_valid(_cine) or _cine.skipped:
			return
	_t = 0.0
	_frame(0.0)
	for i: int in 2:
		await _cine.frame
	if DevHooks.has("rime-finish-stills"):
		await _stills()
	_cine.fade_to(0.0, 0.05)  # the set's own black is up: the helper's can go
	_rolling = true


func _start_of(shot: Dictionary) -> float:
	var at: float = 0.0
	for sh: Dictionary in _cfg.get("shots", []):
		if sh == shot:
			break
		at += float(sh["dur"])
	return at


func _close_set() -> void:
	if _took_3d:
		_took_3d = false
		if is_inside_tree():
			get_viewport().disable_3d = false
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_set = null


## Everything the picture shows at film second _t.
func _frame(dt: float) -> void:
	var shots: Array = _cfg.get("shots", [])
	var t0: float = 0.0
	var i: int = 0
	while i < shots.size() - 1 and _t >= t0 + float(shots[i]["dur"]):
		t0 += float(shots[i]["dur"])
		i += 1
	var sh: Dictionary = shots[i]
	var dur: float = float(sh["dur"])
	if i != _shot_i:
		_shot_i = i
		_set.set_after(bool(sh.get("after", false)))
	var tracks: Dictionary = _cfg.get("tracks", {})
	for k: String in _set.amounts:
		_set.amounts[k] = track(tracks.get(k), _t)
	# Cuts are soft: a short dip through black where a shot asks for one.
	var u: float = _t - t0
	var fi: float = float(sh.get("fade_in", 0.0))
	var fo: float = float(sh.get("fade_out", 0.0))
	var black: float = 0.0
	if fi > 0.0:
		black = maxf(black, 1.0 - smoothstep(0.0, fi, u))
	if fo > 0.0:
		black = maxf(black, smoothstep(dur - fo, dur, u))
	_veil.color.a = black
	var c: Dictionary = sh.get("cam", {})
	var k: float = clampf(u / dur, 0.0, 1.0)
	k = k if str(c.get("ease", "")) == "linear" else smoothstep(0.0, 1.0, k)
	if Settings.reduced_motion:
		k = 1.0  # a still picture for every shot
	var place: Transform3D = _set.anchors.get(str(c.get("anchor", "lake")), Transform3D.IDENTITY)
	var from: Vector3 = SET_SCRIPT.v3(c.get("from"))
	var look: Vector3 = SET_SCRIPT.v3(c.get("look"))
	var fov: Array = c.get("fov", [45.0, 45.0])
	_set.place_camera(place * from.lerp(SET_SCRIPT.v3(c.get("to"), from), k), place * look.lerp(SET_SCRIPT.v3(c.get("look_to"), look), k), lerpf(float(fov[0]), float(fov[1]), k))
	_set.frame(_t, dt)


## Dev (--rime-finish-stills=3,9.5,14 --rime-finish-out=/abs/DIR): one picture at each of those film
## seconds, then the film ends. For judging a shot without rendering the whole film.
func _stills() -> void:
	var dir: String = DevHooks.get_s("rime-finish-out", "/tmp/rime_stills")
	DirAccess.make_dir_recursive_absolute(dir)
	for part: String in DevHooks.get_s("rime-finish-stills", "").split(",", false):
		_t = clampf(float(part), 0.0, _total() - 0.01)
		_cine.fade_to(0.0, 0.01)
		_set.amounts["steam"] = 1.0
		for k: int in int(DevHooks.get_f("rime-finish-settle", 5.0)):
			_frame(get_process_delta_time())
			await _cine.frame
		get_viewport().get_texture().get_image().save_jpg("%s/still_%05d.jpg" % [dir, int(round(_t * 100.0))], 0.92)
	_t = _total()


func _cue(id: String, at: float, fn: Callable) -> void:
	if _t >= at and not _cues.has(id):
		_cues[id] = true
		fn.call()


func _say(n: int) -> void:
	# WREN speaks only where his tower stands (story/wren.gd awake()).
	var wv: Variant = world.get("wren") if is_instance_valid(world) else null
	if wv is Wren and (wv as Wren).awake() and is_instance_valid(_cine) and _cine.running:
		_cine.wren(tr(LINES[n]), (wv as Wren).stage())  # a film's line goes straight to the bar


func _soft_rumble() -> void:
	if Settings.reduced_motion or Settings.shake_intensity <= 0.0 or not Settings.last_input_pad:
		return
	Input.start_joy_vibration(Settings.last_pad_device, 0.1 * Settings.shake_intensity, 0.05 * Settings.shake_intensity, 1.4)


func _process(delta: float) -> void:
	_slow = fmod(_slow + delta, 3600.0)
	if _waiting:
		_near_acc += delta
		if _near_acc >= 0.5:
			_near_acc = 0.0
			_restore_step()
		return
	if _holding:
		if _screen_taken():
			_calm_t = 0.0
			return
		_hold_t += delta
		_calm_t = _calm_t + delta if _clear_to_start() else 0.0
		if _calm_t >= _f("wait_calm_s", 0.8) or _hold_t >= _f("wait_max_s", 18.0):
			_begin()
		return
	if done:
		_lap_step(delta)
		_near_acc += delta
		if _near_acc >= 0.5:  # the sky's curtains belong to this base: they fade with distance
			_near_acc = 0.0
			var lumi: Node3D = _lumi()
			var d: float = lumi.global_position.distance_to(_o) if lumi else 0.0
			_near = 1.0 - smoothstep(_f("aurora_near_m", 160.0), _f("aurora_far_m", 420.0), d)
			visible = _near > 0.0
		if visible:
			_rest()
		return
	var skipped: bool = is_instance_valid(_cine) and _cine.skipped
	if _ending:
		if _took_3d and _set:
			_frame(delta)  # the last picture lives on while WREN's last line is still on the bar
			if skipped or not is_instance_valid(_cine) or not _cine.running:
				_fade_t += delta
				_veil.color.a = maxf(_veil.color.a, clampf(_fade_t / 0.3, 0.0, 1.0))
				if _fade_t >= 0.34:  # under the closing black: the world again, with its open water
					_settle()
		return
	if not _rolling:
		if skipped:
			_wrap_up(true)
		return
	_t = minf(_t + delta, _total())
	_frame(delta)
	_lap_step(delta)
	for e: Array in _cfg.get("sounds", []):  # [second, recording, dB, stand-in, its pitch, its dB]
		_cue("%s@%s" % [str(e[1]), str(e[0])], float(e[0]), func() -> void:
			_snd(str(e[1]), float(e[2]), str(e[3]), float(e[4]), float(e[5]))
			if str(e[1]) == "ice_crack":
				_soft_rumble())
	_cue("lap", _f("snd_lap_s", 12.0), _lap_start)
	for n: int in LINES.size():
		_cue("line%d" % n, _f("line_%d_s" % (n + 1), 999.0), _say.bind(n))
	_dev_key("rime-finish-skip", "ui_cancel")
	_dev_key("rime-finish-pause", "ui_accept")
	if _t >= _total() or skipped:
		_wrap_up(skipped)


## Dev: presses `action` once, S film seconds in (--rime-finish-skip=S, --rime-finish-pause=S).
func _dev_key(flag: String, action: String) -> void:
	if not DevHooks.has(flag) or _dev_keys.has(flag) or _t < DevHooks.get_f(flag, 5.0):
		return
	_dev_keys[flag] = true
	_press(action)
	print("[rime-finish] dev: %s at %.1f s" % [action, _t])
	if action == "ui_accept":  # paused: the film's clock stands, so the second press goes by the wall clock
		get_tree().create_timer(1.5, true, false, true).timeout.connect(func() -> void:
			print("[rime-finish] dev: paused=%s (time scale %.1f, film at %.2f s)" % [str(Engine.time_scale == 0.0), Engine.time_scale, _t])
			_press(action))


func _press(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)


func _wrap_up(skipped: bool) -> void:
	if _ending:
		return
	_ending = true
	print("[rime-finish] %s at %.1f s" % ["skipped" if skipped else "played", _t])
	if is_instance_valid(_cine) and _cine.running:
		_cine.ended.connect(_finish, CONNECT_ONE_SHOT)
		_cine.end()
	else:
		_finish()


## The set goes, the world is back, with its open water laid. A skip leaves the same world.
func _settle() -> void:
	if _settled:
		return
	_settled = true
	_t = _total()
	_close_set()
	visible = true
	_rest()
	_build_rim()


func _finish() -> void:
	if done:
		return
	done = true
	_settle()
	_lap_start()
	_remember()
	print("[rime-finish] finished")
	finished.emit()
	if DevHooks.has("rime-finish-probe"):
		_probe()


## Dev (--rime-finish-probe, with the real path; =quit ends the run): is the water one stretch,
## and does the rim hold Lumi with real key presses from both sides and let her walk away?
func _probe() -> void:
	var lc: Dictionary = lead_check()
	print("[rime-finish] probe lead: %s len=%.0f m, ground over water %.2f m, water over lowest ground %.2f m (%d samples)" % [
		"PASS" if float(lc["over"]) <= 0.0 and float(lc["float"]) <= 0.6 else "FAIL", float(lc["len"]), float(lc["over"]), float(lc["float"]), int(lc["n"])])
	var lumi: Node3D = _lumi()
	if not (lumi is Patch):
		print("[rime-finish] probe rim: no Lumi")
		return
	var p: Patch = lumi
	await get_tree().create_timer(2.5).timeout
	var doc: Node = world.get("doc_view") if is_instance_valid(world) else null
	for i: int in 24:  # the note for 100% opens about now: close it, as a player would
		if doc and bool(doc.get("is_open")):
			doc.call("close_doc")
			await get_tree().create_timer(1.0).timeout
			break
		await get_tree().create_timer(0.5).timeout
	if DevHooks.has("rime-finish-out"):  # a picture of the water as it stays, over Lumi's shoulder
		var pm: Vector3 = _path_at(_len * 0.5)
		p.place_on_sphere(_o + _fb * Vector3(pm.x + _side * (_half_width(_len * 0.5) + 9.0), pm.y + 0.5, _len * 0.5), _fb * Vector3(-_side, 0, 0))
		await get_tree().create_timer(4.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(DevHooks.get_s("rime-finish-out", "/tmp") + "/world.png")
	var s_mid: float = _len * 0.45
	var c: Vector3 = _path_at(s_mid)
	var hw: float = _half_width(s_mid)
	for sgn: float in [1.0, -1.0]:
		var from_l := Vector3(c.x + sgn * (hw * 1.25 + 6.0), c.y + 0.5, s_mid)
		p.place_on_sphere(_o + _fb * from_l, _fb * Vector3(-sgn, 0, 0))
		await get_tree().create_timer(0.6).timeout
		var modal: bool = is_instance_valid(world) and world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
		var nearest: float = INF
		var t: float = 0.0
		while t < 6.0:
			DevHooks.tool("walk_journey")._keys(p, _fb * Vector3(-sgn, 0, 0))
			await get_tree().create_timer(0.1).timeout
			t += 0.1
			var l: Vector3 = _fb.inverse() * (p.global_position - _o)
			nearest = minf(nearest, absf(l.x - _path_at(l.z).x) - _half_width(l.z))
		var l1: Vector3 = _fb.inverse() * (p.global_position - _o)
		var d1: float = absf(l1.x - _path_at(l1.z).x)
		var moved_in: float = (hw * 1.25 + 6.0) - d1
		t = 0.0
		while t < 3.0:
			DevHooks.tool("walk_journey")._keys(p, _fb * Vector3(sgn, 0, 0))
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		DevHooks.tool("walk_journey")._release()
		var l2: Vector3 = _fb.inverse() * (p.global_position - _o)
		var d2: float = absf(l2.x - _path_at(l2.z).x)
		var ok: bool = moved_in > 2.0 and nearest > 0.0 and d2 > d1 + 2.0
		print("[rime-finish] probe rim side %+d: %s walked in %.1f m, stopped %.2f m from the water's edge (never nearer than %.2f m), walked away %.1f m%s" % [
			int(sgn), "PASS" if ok else "FAIL", moved_in, d1 - _half_width(l1.z), nearest, d2 - d1, " (a screen was open)" if modal else ""])
	if DevHooks.get_s("rime-finish-probe", "") == "quit":
		get_tree().quit()


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return not done
