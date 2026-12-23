extends Node3D
## [rime-finish] Rime's own moment at 100% clean: the ice opens and the northern lights wake.
## WREN's promise on landing was "You used to ask me what a lake sounds like. Let's wake this one
## up so you can hear it." So, beside Lumi: a crack runs calmly out across the ice, opens into a
## lead of dark water that steams a little, warm light comes up from below it and from under the
## ice round the camp, and the aurora swells into slow green-violet curtains overhead.
## A letterboxed beat (story/cine.gd: Space pauses, Esc skips, HUD and controls always come back),
## 36 s. Numbers: data/planets/rime/finish.json.
##   RimeFinish.play(world, ctx) -> Node   ctx: planet, index, lumi, site (all optional)
##   ctx.site is the nearest base's index (systems/homeward_director.gd _play_finish) or, in the
##   preview, the site's node.
## The returned node emits `finished` exactly once (also when skipped), never before play() has
## returned. It never pauses the tree, may be freed at any moment, and stays afterwards as the
## opened water and a fainter aurora (a second play() replaces it). Where the water opened is
## kept in the world's save (GameState.flags["rime_lead"], relative to that base), and
## RimeFinish.restore(world) lays it again on a later load (hooks.gd calls it when the globe is
## built). A low unseen rim (PhysLayers.PROP) keeps Lumi off the open water.
## The water is one level stretch: the line is chosen where the ground under the whole lead is
## level (at a base: the open ice just outside the camp's own drifts), the lead is shortened to the
## longest level stretch where it must be, and lead_check() measures it. The moment never starts
## while an arrival card, a title, a menu or a line of WREN's is up: it waits (wait_max_s at most).
## By day the light goes gently toward dusk for the aurora and comes back exactly (_dusk_step).
## Sounds: the recordings of draft PR 204 (ice_groan, ice_crack, lake_lap, steam_breath,
## aurora_shimmer) when Audio has them, today's stand-ins when not; the lapping stays by the water.
## Preview: planet/planets/rime/finish_preview.tscn. In the game, the real path:
##   -- --fresh --orbit-planet=rime --planet-start=rime --no-intro --all-tech --planet-restore=S
##   --rime-finish-dress (dev: the base lit and WREN's tower up, as at a real 100%)
##   --rime-finish-skip=S / --rime-finish-pause=S (dev: Esc / Space S film seconds in)
##   --rime-finish-look (dev: after a load, Lumi by the restored water, looking across it)
##   --rime-finish-probe[=quit] (dev, headless is fine: after the film prints PASS / FAIL lines:
##   is the lead one stretch of water, and does the rim stop Lumi, driven with real key presses
##   from both sides, and let her walk away; add --orbit-hop=K --hop-skip for base K)

signal finished

const GROUP: StringName = &"rime_finish"
const SAVE_KEY := "rime_lead"
const CFG_PATH := "res://data/planets/rime/finish.json"
const LEAD_SHADER := preload("res://planet/planets/rime/rime_lead.gdshader")
const AURORA_SHADER := preload("res://planet/planets/rime/rime_aurora.gdshader")
const PAN_SHADER := preload("res://planet/planets/rime/rime_pan.gdshader")

## Where the camera stands during the beat (x to the camera's side, y up, z along the crack from
## its start): the same places as _camera()'s keys, checked when the crack's line is chosen.
## y is the height over the ground under the camera, so a drift lifts it and never hides the view.
const CAM_SPOTS: Array[Vector3] = [Vector3(3.5, 2.2, -7.0), Vector3(6.0, 3.0, -2.0), Vector3(13.0, 5.5, 9.0), Vector3(19.0, 5.5, 11.0)]

# l10n:begin
const LINES: Array[String] = [
	"There. Hear that, Lumi? That is what a lake sounds like.",
	"And look up. The sky came out to listen.",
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
var _cam_from := Transform3D()
var _cam_fov_from: float = 50.0
var _said: int = 0
var _cues: Dictionary = {}
var _ending: bool = false
var _slow: float = 0.0
var _arm: float = 1.0  # the camera's spring arm, 1 = where it wants to be
## Set by restore(): no film, the rest state at once from the saved place.
var saved: Dictionary = {}
var _site_i: int = -1
var _rim: StaticBody3D
var _waiting: bool = false  # restore: until the base's ground is there
var _near: float = 1.0  # after the film: how much of the aurora shows from where Lumi is
var _near_acc: float = 0.0
var _dev_keys: Dictionary = {}
var _cam_pts: Array[Vector3] = []  # CAM_SPOTS in the crack's frame, on their ground
var _s0: float = 0.0  # how far along the chosen line the lead begins (the wander keeps its phase)
var _gy: PackedFloat32Array = PackedFloat32Array()  # the ground's own height under each path point
var _apron: PackedFloat32Array = PackedFloat32Array()  # ground height at the ribbon's two outer edges, per point
var _holding: bool = false  # play(): waiting for an arrival card or a WREN line to clear
var _hold_t: float = 0.0
var _calm_t: float = 0.0
var _tip: CPUParticles3D  # a breath of snow dust at the crack's running tip
var _chips: CPUParticles3D
var _lap: AudioStreamPlayer  # the open water's quiet lapping (after the film too)
var _lap_k: float = 0.0
var _dusk: float = 0.0  # 0..1, by day: the light goes toward dusk for the aurora
var _dusk_set: Array = []  # [object, property or "shader:param", base value, value we wrote]
var _dusk_lights: Array[DirectionalLight3D] = []
var _pan_mat: ShaderMaterial
var _settled: bool = false  # the rest state is laid (under the closing fade)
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
	process_priority = 900  # after the sky's own day code: the dusk is laid over what it wrote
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


## Nothing else has the screen: no arrival card or title, no line of WREN's on the bar or
## waiting, no menu. (The caller, HomewardDirector._quiet, already waits for screens, films,
## flights and saves; cards and lines are not on its list.)
func _clear_to_start() -> bool:
	if not is_instance_valid(world):
		return true
	for c: Node in world.get_children():
		if c is WorldBanner and not c.is_queued_for_deletion():
			return false
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ and os_.purpose and os_.purpose.title_node() != null:
		return false
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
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
	_build_tip()
	_apply(0.0)
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	if _cine.cam:
		_cine.cam.far = 2400.0
		_cam_from = _cine.cam.global_transform
		_cam_fov_from = _cine.cam.fov
	if DevHooks.has("intro-frames"):  # dev: the moment as a frame sequence (tools/intro_capture.gd)
		var cap: Node = DevHooks.tool("intro_capture").new()
		cap.intro = self
		add_child(cap)
	print("[rime-finish] begins (%.0f s, lead %.0f m, laid in %.1f ms%s)" % [_total(), _len, (Time.get_ticks_usec() - t0) / 1000.0,
		", after %.1f s wait" % _hold_t if _hold_t > 0.0 else ""])


func _total() -> float:
	return _f("total_s", 34.0)


func _build_all() -> void:
	_build_pan()
	_build_lead()
	_build_glows()
	_build_steam()
	_build_aurora()
	_clear_plants()


## Wild plants keep off the water and its ice (CellVerdure asks its own-ground nodes): grass stood in the
## open lead. The cells near it choose their spots again.
func grows_at(p: Vector3) -> bool:
	if p.z < -5.0 or p.z > _len + 5.0:
		return true
	return absf(p.x - _path_at(clampf(p.z, 0.0, _len)).x) > _reach(clampf(p.z, 0.0, _len)) + _f("pan_m", 8.0) * 0.6


func _clear_plants() -> void:
	var cv := world.get_node_or_null("CellVerdure") as CellVerdure if is_instance_valid(world) else null
	if cv == null or cv.grid == null or _path.size() < 2:
		return
	cv._own_ground.append(self)
	var mid: Vector3 = global_transform * _path_at(_len * 0.5)
	for c: int in cv._cache.keys():
		if cv.terrain.ground(cv.grid.centers[c].normalized()).distance_to(mid) < _len * 0.5 + 12.0 + cv.hex_r:
			cv._cache.erase(c)
			cv._release(c)
			cv._todo[c] = true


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
	_apply(_t)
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
	# The camera's places, each lifted by the ground under it.
	for cp: Vector3 in CAM_SPOTS:
		var flat := Vector3(cp.x * _side, 0.0, cp.z)
		var hg: Array = _ground(_o + _fb * flat, up)
		var gy: float = ((hg[0] as Vector3) - _o).dot(up) if hg[1] else 0.0
		_cam_pts.append(Vector3(flat.x, maxf(gy, level) + cp.y, cp.z))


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

func _ribbon(st: SurfaceTool, pts: PackedVector3Array, s0: float, widths: PackedFloat32Array, cover: float) -> void:
	const COLS := 8
	var lift: float = 0.06
	for i: int in pts.size() - 1:
		for j: int in COLS:
			var quad: Array = []
			for c: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var ii: int = i + int(c[1])
				var p: Vector3 = pts[ii]
				var fwd: Vector3 = (pts[mini(ii + 1, pts.size() - 1)] - pts[maxi(ii - 1, 0)])
				var right: Vector3 = Vector3.UP.cross(fwd).normalized()
				var across: float = (float(j + int(c[0])) / COLS * 2.0 - 1.0) * (widths[ii] * 1.35 + cover)
				var seg: float = p.distance_to(pts[0]) if s0 > 0.0 else p.z
				quad.append([p + right * across + Vector3(0, lift, 0), Vector2(across, s0 + seg), Vector2(widths[ii], seg)])
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(quad[idx][1])
				st.set_uv2(quad[idx][2])
				st.add_vertex(quad[idx][0])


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
	# Side cracks: hairlines that leave the main one at a slant and die out.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var n_side: int = int(_f("side_cracks", 7.0))
	for b: int in n_side:
		var s: float = lerpf(2.0, _len - 3.0, (b + rng.randf() * 0.6) / n_side)
		var sgn: float = 1.0 if b % 2 == 0 else -1.0
		var ang: float = sgn * rng.randf_range(0.5, 1.1)
		var dir0 := Vector3(sin(ang), 0, cos(ang))
		# From the water's edge, not its middle (a hairline across open water).
		var from: Vector3 = _path_at(s) + dir0 * ((_half_width(s) * 1.5 + 0.9) / maxf(absf(dir0.x), 0.3))
		var hg0: Array = _ground(_o + _fb * from, _fb.y)
		from.y = minf(((hg0[0] as Vector3) - _o).dot(_fb.y), _path_at(s).y) if hg0[1] else _path_at(s).y
		var pts := PackedVector3Array()
		var w0 := PackedFloat32Array()
		var ln: float = rng.randf_range(3.0, 7.5)
		var dir := Vector3(sin(ang), 0, cos(ang))
		var p: Vector3 = from
		for k: int in int(ln) + 1:
			pts.append(p)
			w0.append(0.0)
			dir = dir.rotated(Vector3.UP, rng.randf_range(-0.35, 0.35))
			var nxt: Vector3 = p + dir
			var hg: Array = _ground(_o + _fb * nxt, _fb.y)
			if hg[1]:
				var ny: float = ((hg[0] as Vector3) - _o).dot(_fb.y)
				if absf(ny - p.y) < 0.4:
					nxt.y = ny
			p = nxt
		_ribbon(st, pts, s + 0.5, w0, 0.45)
	_lead_mat = ShaderMaterial.new()
	_lead_mat.shader = LEAD_SHADER
	_lead_mat.render_priority = 2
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

# --- The crack's tip, the sounds, the dusk ----------------------------------------------------------

func _gy_at(s: float) -> float:
	if _gy.is_empty():
		return _path_at(s).y
	var k: float = clampf(s, 0.0, float(_gy.size() - 1))
	var i: int = mini(int(k), _gy.size() - 2)
	return lerpf(_gy[i], _gy[i + 1], k - float(i))


## What travels with the crack's running tip: a low breath of snow dust and a few chips of ice
## that hop and lie down again. Small and calm; they stay where they fell.
func _build_tip() -> void:
	var dust := CPUParticles3D.new()
	dust.name = "TipDust"
	dust.amount = 14
	dust.lifetime = 2.2
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.22
	dust.direction = Vector3.UP
	dust.spread = 70.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 0.15
	dust.initial_velocity_max = 0.5
	dust.damping_min = 0.25
	dust.damping_max = 0.5
	dust.scale_amount_min = 0.45
	dust.scale_amount_max = 1.0
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	# Lit like the snow it is (its normal is the ground's up), so it is never a dark or a
	# glowing puff against the ice, by day or by night.
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
uniform vec3 up_world = vec3(0.0, 1.0, 0.0);
void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = mv * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.9, 0.93, 0.97);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(up_world, 0.0)).xyz);
	ALPHA = COLOR.a * pow(clamp(1.0 - r, 0.0, 1.0), 1.5) * 0.3;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("up_world", _fb.y)
	q.material = m
	dust.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	dust.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.0))
	dust.scale_amount_curve = grow
	dust.emitting = false
	add_child(dust)
	_tip = dust
	var chips := CPUParticles3D.new()
	chips.name = "TipChips"
	chips.amount = 9
	chips.lifetime = 0.9
	chips.local_coords = false
	chips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chips.emission_sphere_radius = 0.1
	chips.direction = Vector3.UP
	chips.spread = 55.0
	chips.gravity = _fb.y * -5.5  # world space: down is the crack's own down on the globe
	chips.initial_velocity_min = 0.9
	chips.initial_velocity_max = 1.7
	chips.angular_velocity_min = -220.0
	chips.angular_velocity_max = 220.0
	chips.scale_amount_min = 0.6
	chips.scale_amount_max = 1.5
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.025, 0.05)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.86, 0.93, 0.98)
	cm.roughness = 0.35
	cm.particles_anim_h_frames = 1
	box.material = cm
	chips.mesh = box
	chips.particle_flag_rotate_y = true
	chips.emitting = false
	add_child(chips)
	_chips = chips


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


func _dusk_env() -> Environment:
	var w3d: World3D = get_world_3d()
	var env: Environment = w3d.environment if w3d else null
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and cam.environment:
		env = cam.environment
	return env


static func _dusk_read(obj: Object, prop: String) -> float:
	if prop.begins_with("shader:"):
		var v: Variant = (obj as ShaderMaterial).get_shader_parameter(prop.substr(7))
		return float(v) if (v is float or v is int) else 1.0
	return float(obj.get(prop))


static func _dusk_put(obj: Object, prop: String, v: float) -> void:
	if prop.begins_with("shader:"):
		(obj as ShaderMaterial).set_shader_parameter(prop.substr(7), v)
	else:
		obj.set(prop, v)


## The value its owner last gave this property: what is there now, unless that is still what we
## wrote ourselves a frame ago.
func _dusk_base(obj: Object, prop: String) -> float:
	var cur: float = _dusk_read(obj, prop)
	for e: Array in _dusk_set:
		if e[0] == obj and e[1] == prop:
			if absf(cur - float(e[3])) <= 0.0002 * maxf(1.0, absf(cur)):
				return float(e[2])
			e[2] = cur
			return cur
	_dusk_set.append([obj, prop, cur, cur])
	return cur


func _dusk_write(obj: Object, prop: String, scale: float) -> void:
	var base: float = _dusk_base(obj, prop)
	var v: float = base * scale
	_dusk_put(obj, prop, v)
	for e: Array in _dusk_set:
		if e[0] == obj and e[1] == prop:
			e[3] = _dusk_read(obj, prop)


## By day the curtains would be lost in a bright sky: for the aurora's part of the film the day
## goes gently toward dusk (the sky's own day amount, the suns, the ambient light), and comes back
## exactly. Laid each frame over what the sky's owner wrote; nothing is changed at night.
func _dusk_step(amount: float) -> void:
	var env: Environment = _dusk_env()
	var sky: ShaderMaterial = null
	if env and env.sky and env.sky.sky_material is ShaderMaterial:
		sky = env.sky.sky_material
		if sky.get_shader_parameter("day") == null:
			sky = null
	var day: float = clampf(_dusk_base(sky, "shader:day"), 0.0, 1.0) if sky else 0.0
	if sky == null and is_instance_valid(world) and world.get("daylight") != null:
		day = clampf(float(world.get("daylight")), 0.0, 1.0)
	_dusk = clampf(amount, 0.0, 1.0) * day
	if _dusk <= 0.0005 and _dusk_set.size() <= 1:
		return
	if _dusk_lights.is_empty() and is_instance_valid(world):
		for n: Node in world.find_children("*", "DirectionalLight3D", true, false):
			_dusk_lights.append(n as DirectionalLight3D)
	if sky:
		_dusk_write(sky, "shader:day", 1.0 - _f("dusk_sky", 0.8) * _dusk)
	if env:
		_dusk_write(env, "ambient_light_energy", 1.0 - _f("dusk_ambient", 0.4) * _dusk)
	for l: DirectionalLight3D in _dusk_lights:
		if is_instance_valid(l):
			_dusk_write(l, "light_energy", 1.0 - _f("dusk_sun", 0.6) * _dusk)


## Everything the dusk touched, back as its owner left it.
func _dusk_restore() -> void:
	for e: Array in _dusk_set:
		if is_instance_valid(e[0]):
			var cur: float = _dusk_read(e[0], str(e[1]))
			if absf(cur - float(e[3])) <= 0.0002 * maxf(1.0, absf(cur)):
				_dusk_put(e[0], str(e[1]), float(e[2]))
	_dusk_set.clear()
	_dusk = 0.0


func _exit_tree() -> void:
	_dusk_restore()
	if _lap and is_instance_valid(_lap):
		_lap.stop()



# --- The beat -------------------------------------------------------------------------------------

static func _ease(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## Everything the picture shows at film second t. After the film (`settled`), the calm rest state.
func _apply(t: float) -> void:
	var crack_s: float = _f("crack_from_s", 2.0)
	var crack_e: float = _f("crack_to_s", 11.0)
	var front: float = lerpf(_f("crack_head_m", 0.0), _len + 2.0, _ease(t, crack_s, crack_e) * 0.5 + 0.5 * clampf((t - crack_s) / (crack_e - crack_s), 0.0, 1.0))
	var open: float = _ease(t, _f("open_from_s", 6.5), _f("open_to_s", 17.0))
	var glow: float = _ease(t, _f("glow_from_s", 9.0), _f("glow_to_s", 19.0))
	var lights: float = clampf((t - _f("lights_from_s", 13.0)) / _f("lights_over_s", 9.0), 0.0, 1.0) * 1.3
	var aur: float = _ease(t, _f("aurora_from_s", 16.0), _f("aurora_to_s", 29.0))
	if done:
		front = _len + 2.0
		open = 1.0
		glow = _f("glow_after", 0.7)
		lights = 1.3
		aur = _f("aurora_after", 0.55) * _near
	if _lead_mat:
		_lead_mat.set_shader_parameter("front", front)
		_lead_mat.set_shader_parameter("open", open)
		_lead_mat.set_shader_parameter("glow", glow)
		_lead_mat.set_shader_parameter("t_slow", _slow)
	if _pan_mat:
		_pan_mat.set_shader_parameter("show", 1.0 if done else _ease(t, 0.0, _f("pan_in_s", 1.6)))
	if _glow_mat:
		_glow_mat.set_shader_parameter("wake", lights)
	if _lamp:
		_lamp.light_energy = glow * _f("lamp_energy", 1.6)
	if _steam:
		_steam.emitting = open > 0.35
	if _tip:
		var running: bool = not done and t > crack_s and front > 0.5 and front < _len - 0.3
		var tp: Vector3 = _path_at(front)
		tp.y = _gy_at(front) + 0.1
		_tip.position = tp
		_chips.position = tp
		_tip.emitting = running
		_chips.emitting = running
	if _lead_mat:
		_lead_mat.set_shader_parameter("glow_gain", _f("glow_gain", 0.26))
	for m: ShaderMaterial in _aurora_mats:
		# One curtain after another: each has its own place in the swell.
		var at: float = float(m.get_meta("at", 0.0))
		var own: float = smoothstep(at, at + 0.5, aur) if not done else aur
		m.set_shader_parameter("strength", own * float(m.get_meta("k", 1.0)) * _f("aurora_strength", 1.0))
		m.set_shader_parameter("t_slow", _slow)


## The camera: one unbroken slow move. From the play camera to a low look along the crack past
## Lumi, out to the side and up as the water opens, then a tilt to the sky.
func _camera(t: float) -> void:
	if _cine == null or not is_instance_valid(_cine) or _cine.cam == null or not is_instance_valid(_cine.cam):
		return
	var sx: float = _side
	var mid_z: float = _len * 0.5
	var keys: Array = [
		[0.0, _cam_pts[0], Vector3(-sx * 2.0, 0.3, 10.0), 50.0],
		[_f("cam_k1_s", 10.0), _cam_pts[1], Vector3(-sx * 1.0, 0.2, 14.0), 50.0],
		# Across the water, the camp behind it.
		[_f("cam_k2_s", 19.0), _cam_pts[2], Vector3(-sx * 10.0, 0.5, mid_z + 2.0), 54.0],
		# Up: the water at the foot of the picture, the camp's lamps, the sky over them.
		[_f("cam_k3_s", 30.0), _cam_pts[3], Vector3(-sx * 14.0, _cam_pts[3].y + 3.2, mid_z + 3.0), 62.0],
		[_total(), _cam_pts[3] + Vector3(sx * 0.4, 0.0, -0.3), Vector3(-sx * 14.0, _cam_pts[3].y + 3.8, mid_z + 3.0), 62.0],
	]
	if Settings.reduced_motion:  # one still place; only the look rises
		for k: Array in keys:
			k[1] = _cam_pts[3]
	var pos: Vector3 = keys[0][1]
	var look: Vector3 = keys[0][2]
	var fov: float = keys[0][3]
	for i: int in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if t >= float(a[0]):
			var k: float = smoothstep(0.0, 1.0, clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
			pos = (a[1] as Vector3).lerp(b[1], k)
			look = (a[2] as Vector3).lerp(b[2], k)
			fov = lerpf(a[3], b[3], k)
	var eye: Vector3 = _o + _fb * pos
	# A spring arm from the water: the camera stops short of a wall between it and the lead.
	var anchor: Vector3 = _o + _fb * (_path_at(clampf(pos.z + 6.0, 1.0, _len - 1.0)) + Vector3(0, 1.4, 0))
	var blocked: float = _first_hit(anchor, eye)
	if blocked < INF:
		_arm = minf(_arm, maxf(2.0, blocked - 0.5) / maxf(anchor.distance_to(eye), 0.01))
	else:
		_arm = minf(1.0, _arm + get_process_delta_time() * 0.15)
	eye = anchor.lerp(eye, _arm)
	var want := Transform3D(Basis(), eye).looking_at(_o + _fb * look, _fb.y)
	# The first seconds ease over from wherever the play camera was.
	var k_in: float = smoothstep(0.0, 1.0, clampf(t / _f("cam_in_s", 3.0), 0.0, 1.0))
	var cam: Camera3D = _cine.cam
	cam.global_transform = _cam_from.interpolate_with(want, k_in)
	cam.fov = lerpf(_cam_fov_from, fov, k_in)


func _cue(id: String, at: float, fn: Callable) -> void:
	if _t >= at and not _cues.has(id):
		_cues[id] = true
		fn.call()


func _say(n: int) -> void:
	# WREN speaks only where her tower stands (story/wren.gd awake()).
	var wv: Variant = world.get("wren") if is_instance_valid(world) else null
	if wv is Wren and (wv as Wren).awake() and is_instance_valid(_cine) and _cine.running:
		_cine.wren(tr(LINES[n]), (wv as Wren).stage())  # a film's line goes straight to the bar
	_said = n + 1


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
			_apply(_t)
		return
	_lap_step(delta)
	if _ending:
		_apply(_t)
		if not _settled:
			# The film's last line may still be on the bar: the picture holds, dusk and all,
			# until the closing fade has gone to black. Then it becomes its rest state, so a
			# skip leaves the same world.
			_dusk_step(_ease(_t, _f("dusk_from_s", 9.0), _f("dusk_to_s", 18.0)))
			if not is_instance_valid(_cine) or not _cine.running:
				_fade_t += get_process_delta_time()
				if _fade_t >= 0.38:
					_settle()
		return
	_t += delta
	_apply(_t)
	_camera(_t)
	_dusk_step(_ease(_t, _f("dusk_from_s", 9.0), _f("dusk_to_s", 18.0)))
	var rec: bool = Audio.has_sound("ice_groan")
	var crack_at: float = _f("crack_from_s", 2.0)
	_cue("groan", _f("snd_groan_s", 1.6) if rec else maxf(crack_at - 0.4, 0.3), func() -> void:
		_snd("ice_groan", _f("snd_groan_db", -15.0), "groan", 0.5, -15.0)
		_soft_rumble())
	_cue("crack", crack_at, func() -> void: _snd("ice_crack", _f("snd_crack_db", -3.0), "", 1.0, 0.0, 0.0))
	_cue("creak", _f("snd_groan_2_s", 6.0) if rec else 5.0, func() -> void:
		_snd("ice_groan", _f("snd_groan_2_db", -20.0), "groan", 0.62, -20.0))
	_cue("lap", _f("snd_lap_s", 12.0), _lap_start)
	_cue("steam", _f("snd_steam_s", 12.5) if Audio.has_sound("steam_breath") else _f("open_from_s", 5.0) + 5.0, func() -> void:
		_snd("steam_breath", _f("snd_steam_db", -20.0), "steam", 0.6, -20.0))
	_cue("line0", _f("line_1_s", 14.0), _say.bind(0))
	_cue("shimmer", _f("aurora_from_s", 16.0) + _f("snd_shimmer_after_s", 4.0), func() -> void:
		_snd("aurora_shimmer", _f("snd_shimmer_db", -16.0), "sparkle", 0.7, -16.0, 0.0))
	_cue("line1", _f("line_2_s", 23.5), _say.bind(1))
	_dev_key("rime-finish-skip", "ui_cancel")
	_dev_key("rime-finish-pause", "ui_accept")
	var skipped: bool = is_instance_valid(_cine) and _cine.skipped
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


func _settle() -> void:
	if _settled:
		return
	_settled = true
	_t = _total()
	_apply(_t)
	_build_rim()
	_dusk_restore()  # under the fade: the day is back when the picture is


func _finish() -> void:
	if done:
		return
	done = true
	_t = _total()
	_apply(_t)
	_build_rim()
	_dusk_restore()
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
