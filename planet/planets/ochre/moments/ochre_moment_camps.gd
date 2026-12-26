extends OchreMoment
## "B shift's camps": at five of the camps along the haul roads somebody of B shift left one thing that
## Lumi brings back to life: a kettle, a weather flag, a radio, a tally board and a string of lamps.
## One camp is one part; any order. A finished camp keeps a warm lantern.
##
## Which camps: _choose(), from the land's plan alone, so the same on every load of a planet. A planet
## with fewer fitting camps counts the missing ones as done.
## Only camps near Lumi are built (_near). All of a camp stands in its own frame `xf`: +Z to the road.
## Saved in state(): "done" [kinds], "wood" "010", "flag" steps, "dial", "aerial", "radio_off",
## "board" [numbers in hook order], "lamps" the switches that are on (bits).

const Props := preload("res://planet/planets/ochre/moments/ochre_moment_camps_props.gd")

const KINDS: Array[String] = ["kettle", "flag", "radio", "board", "lamps"]
const REACH_M: float = 640.0     # a camp this near a base can be walked to
const APART_M: float = 260.0
const CAMP_BUILD_M: float = 190.0
const CAMP_FREE_M: float = 260.0
const HALF := Vector2(5.0, 1.0)  # the ground every one of the five needs
const ROAD_KEEP_M: float = 5.3   # from the road's middle: past its lamps
const FRONT_M: float = 1.0       # Lumi stands this far before a thing

const WOODS: int = 3
const FLAG_STEPS: Array[String] = ["crank", "crank", "left", "crank", "crank", "right", "crank", "crank"]
const DIAL_GOOD: int = 4
const AERIAL_WAYS: int = 6
const AERIAL_GOOD: int = 2
const BOARD_START: Array[int] = [4, 2, 5, 1, 3]
const NAMES: Array[String] = ["Sam Okafor", "Mei Zhao", "Ana Quispe", "Lars Nygaard", "Priya Nair"]
const PLATE_COLS: Array[String] = ["paint:#a3372a", "paint:#2f7f7c", "paint:#c27a1c", "paint:#3b5f8a", "paint:#5d7a35"]
const TOGGLES: Array = [[2, 5], [0, 1, 2], [1, 4], [2, 3, 4]]  # the lamps of each switch: 1, 2 and 4 light them all
const TUNE: Array[int] = [0, 2, 4, 2, 5, 4, 2, 0, 1, 2, 4, 5, 4, 2, 1, 0]  # the station's few notes, steps of Audio's scale

var camps: Array[Dictionary] = []

var _carry: int = -1             # the firewood on Lumi's head
var _tune_at: int = 0


# --- Which camps, and where in them ------------------------------------------------------------------

func parts() -> int:
	return KINDS.size()


func plan() -> void:
	camps = _choose(all.land)
	for i: int in camps.size():
		var c: Dictionary = camps[i]
		c["kind"] = KINDS[i]
		var xf: Transform3D = c["xf"]
		keep_free(KINDS[i], xf * Transform3D(Basis(), Vector3(0, 0, 0.9)), HALF + Vector2(0.4, 1.4))
		_keep_wrecks_off(xf)
		if KINDS[i] == "kettle":
			c["woods"] = _wood_places(c)
			for w: int in (c["woods"] as Array).size():
				keep_free("wood%d" % w, c["woods"][w], Vector2(0.9, 0.9))
	_recount()


## The big wrecks of the trash (drums, barriers, cars) do not ask keep_free(): they have a list of their own.
func _keep_wrecks_off(xf: Transform3D) -> void:
	var s: OrbitSites = all.sites()
	var field: SphereField = s.so.globe.get("field") as SphereField if s != null and s.so != null and s.so.globe != null else null
	if field != null:
		for x: float in [-3.4, 0.0, 3.4]:
			var changed: PackedInt32Array = field.clear_piles_near(xf * Vector3(x, 0, 1.0), 3.0)
			var view: Object = all.world.get("view")
			for cell: int in changed if view != null and view.has_method("piles_changed") else PackedInt32Array():
				view.call("piles_changed", cell)


## Five camps with free ground before their shacks: near a base, apart from each other, on different
## roads and at different bases as far as there are any.
static func _choose(land: OchreHinter) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for p: Array in land.places("camp", Vector3.UP):
		var c: Dictionary = _look(land, p[0], p[1])
		if not c.is_empty():
			found.append(c)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["base_m"]) < float(b["base_m"]))
	var out: Array[Dictionary] = []
	for rule: int in 4:  # new road and new base; new road; new base; any
		for c: Dictionary in found:
			if out.size() >= KINDS.size():
				return out
			var ok: bool = true
			for o: Dictionary in out:
				var apart: float = (c["dir"] as Vector3).angle_to(o["dir"]) * land.terrain.R
				if apart < APART_M or (rule in [0, 1] and o["road"] == c["road"]) or (rule in [0, 2] and o["base"] == c["base"]):
					ok = false
			if ok:
				out.append(c)
	return out


## One camp: its road, its base and the free ground in it ({} when it is too far out or has none).
static func _look(land: OchreHinter, dir: Vector3, front: Vector3) -> Dictionary:
	var r: float = land.terrain.R
	var base_i: int = 0
	for i: int in land.hub_dirs.size():
		if land.hub_dirs[i].angle_to(dir) < land.hub_dirs[base_i].angle_to(dir):
			base_i = i
	var base_m: float = land.hub_dirs[base_i].angle_to(dir) * r
	if base_m > REACH_M:
		return {}
	var road: int = -1
	var foot := Vector3.ZERO
	for k: int in land.roads.size():
		for p: Vector3 in land.roads[k]:
			if road < 0 or p.dot(dir) > foot.dot(dir):
				road = k
				foot = p
	var side: Vector3 = -front.slide(foot).normalized()
	var along: Vector3 = side.cross(foot).normalized()
	var spots: Array = []
	for a: int in range(-22, 23):
		for o: int in 24:
			var off: float = ROAD_KEEP_M + HALF.y + 0.5 * o
			spots.append([absf(a) * 0.45 + (off - ROAD_KEEP_M), float(a), off])
	spots.sort()
	for s: Array in spots:
		var xf: Transform3D = _ground(land, land._at(foot, along, side, s[1], s[2]), -side)
		if _free(land, xf, HALF, ROAD_KEEP_M):
			return {"dir": xf.origin.normalized(), "xf": xf, "road": road, "base": base_i, "base_m": base_m}
	return {}


static func _ground(land: OchreHinter, dir: Vector3, front: Vector3) -> Transform3D:
	var f: Transform3D = land._frame(dir, front)
	f.origin = land.mesh_ground(dir)
	return f


## Whether a box on the ground is level, dry, off the roads (their middle `road_m` away) and clear of
## everything solid. A shack's porch and its fallen post stick out of its own footprint.
static func _free(land: OchreHinter, xf: Transform3D, half: Vector2, road_m: float) -> bool:
	var dir: Vector3 = xf.origin.normalized()
	var cell: int = land.grid.cell_at(dir)
	if land._is_shore(cell) or land._pad_gap(dir) < 12.0:
		return false
	var lo: float = INF
	var hi: float = -INF
	for q: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0.5, 0), Vector2(-0.5, 0)]:
		var h: float = land.terrain.height((xf * Vector3(q.x * half.x, 0, q.y * half.y)).normalized())
		lo = minf(lo, h)
		hi = maxf(hi, h)
	if hi - lo > 0.3 + half.x * 0.09:
		return false
	for o: int in land.grid.cells_within(dir, half.length() + 16.0):
		for p: Vector3 in land._pts_by_cell.get(o, PackedVector3Array()):
			var w: Vector3 = xf.basis.inverse() * (p * xf.origin.length() - xf.origin)
			if maxf(absf(w.x) - half.x, 0.0) < road_m and maxf(absf(w.z) - half.y, 0.0) < road_m \
					and Vector2(maxf(absf(w.x) - half.x, 0.0), maxf(absf(w.z) - half.y, 0.0)).length() < road_m:
				return false
		for s: Array in land.solids(o):
			var sxf: Transform3D = (s[1] as Transform3D).orthonormalized()
			var size: Vector2 = s[2]
			if str(s[0]).begins_with("shack") or s[0] == "shed":
				sxf.origin += sxf.basis.z * 0.8
				size += Vector2(1.2, 1.6)
			if Hinterland.rect_gap(xf, half * 2.0, sxf, size) < 0.7:
				return false
	return true


## Three places round the stove where a bundle of wood lies, each in another direction.
func _wood_places(c: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var xf: Transform3D = c["xf"]
	for w: int in WOODS:
		var got := false
		for ring: int in 8:
			for turn: int in 9:
				@warning_ignore("integer_division")
				var a: float = TAU * w / WOODS + (0.25 if turn % 2 == 0 else -0.25) * ((turn + 1) / 2)
				var at: Vector3 = xf * (Vector3(sin(a), 0, cos(a)) * (12.0 - 0.9 * ring if ring < 5 else 10.0 + 2.0 * (ring - 4)))
				var f: Transform3D = _ground(all.land, at.normalized(), xf.basis.z.rotated(xf.basis.y, 1.1 + w * 2.0))
				if not got and _free(all.land, f, Vector2(0.9, 0.9), 4.6) and Hinterland.rect_gap(f, Vector2.ONE, xf, HALF * 2.0) > 1.0:
					out.append(f)
					got = true
		if not got:  # beside the stove there is always room
			out.append(_ground(all.land, (xf * Vector3(-4.2 + 1.2 * w, 0, 0.3)).normalized(), xf.basis.x))
	return out


func _lumi() -> Vector3:
	return all.land.focus.global_position


## The camp nearest to Lumi; `open_only`: of those with something left to do. {} when there is none.
func _nearest(open_only: bool) -> Dictionary:
	var best: Dictionary = {}
	for c: Dictionary in camps:
		if (not open_only or not _finished(c["kind"])) and (best.is_empty() or _far(c) < _far(best)):
			best = c
	return best


func _far(c: Dictionary) -> float:
	return (c["xf"] as Transform3D).origin.distance_to(_lumi())


func _here() -> Dictionary:
	var c: Dictionary = _nearest(true)
	return c if not c.is_empty() else _nearest(false)


func base() -> int:
	if camps.is_empty() or not is_instance_valid(all.land.focus):
		return 0
	return int(_here()["base"])


## Its places lie up to REACH_M from a base: it counts as near as soon as one of them can be walked to.
## Which camps really stand is tend()'s work.
func distance_m(pos: Vector3) -> float:
	var best: float = INF
	for c: Dictionary in camps:
		best = minf(best, (c["xf"] as Transform3D).origin.distance_to(pos))
	return maxf(best - 330.0, 0.0)


func can_build() -> bool:
	return not camps.is_empty()


## Without a base: the camp Lumi is at (the dev pictures measure their camera in it).
func site_xf(site: int = -1) -> Transform3D:
	return super(site) if site >= 0 or camps.is_empty() else _nearest(false)["xf"]


# --- What is done --------------------------------------------------------------------------------------

func _finished(kind: String) -> bool:
	return (state().get("done", []) as Array).has(kind)


func _recount() -> void:
	set_count(maxi(count(), KINDS.size() - camps.size() + (state().get("done", []) as Array).size()))


func _finish(c: Dictionary) -> void:
	if _finished(c["kind"]):
		return
	var done: Array = state().get("done", [])
	done.append(c["kind"])
	state()["done"] = done
	var n: int = KINDS.size() - camps.size() + done.size()
	did_part(n, (c["xf"] as Transform3D) * Vector3(0, 1.6, 0.5), tr("All five camps of B shift work again."))
	if done.size() == 1:
		say(tr("Somebody of B shift left that behind. It works again. There are more camps along the roads."))
	elif n == KINDS.size():
		say(tr("Five camps, and each one looks lived in. B shift would like that."))
	_lantern(c)
	_prompts(c)


func finish_all() -> void:
	var s: Dictionary = state()
	s["done"] = camps.map(func(c: Dictionary) -> String: return c["kind"])
	s["wood"] = "1".repeat(WOODS)
	s["flag"] = FLAG_STEPS.size()
	s["dial"] = DIAL_GOOD
	s["aerial"] = AERIAL_GOOD
	s["board"] = [1, 2, 3, 4, 5]
	s["lamps"] = _switches_left(0)
	super()


## The point to go to next in a camp, in its frame or (firewood) in the world. null: nothing left.
func _next(c: Dictionary) -> Variant:
	var s: Dictionary = state()
	var at := Vector3.ZERO
	match str(c["kind"]):
		"kettle":
			if _carry < 0:
				var best: Variant = null
				for w: int in WOODS:
					var p: Vector3 = (c["woods"][w] as Transform3D).origin
					if _wood()[w] == "0" and (best == null or p.distance_to(_lumi()) < (best as Vector3).distance_to(_lumi())):
						best = p
				return best
		"flag":
			var step: int = int(s.get("flag", 0))
			if step < FLAG_STEPS.size() and FLAG_STEPS[step] != "crank":
				at.x = _side(FLAG_STEPS[step]) * Props.POST_X
		"radio":
			if _dial() == DIAL_GOOD:
				at.x = Props.MAST_X
		"board":
			var row: Array[int] = _board()
			var best_d: float = INF
			for g: int in row.size() - 1:
				var d: float = (_front(c, _gap_x(g)) - _lumi()).length()
				if row[g] > row[g + 1] and d < best_d:
					best_d = d
					at.x = _gap_x(g)
		"lamps":
			var left: int = _switches_left(_pressed())
			var best_d2: float = INF
			for k: int in TOGGLES.size():
				var d2: float = (_front(c, Props.SWITCH_X[k]) - _lumi()).length()
				if left & (1 << k) and d2 < best_d2:
					best_d2 = d2
					at.x = Props.SWITCH_X[k]
	return _front(c, at.x)


## On the ground before the thing at x.
func _front(c: Dictionary, x: float) -> Vector3:
	return (c["xf"] as Transform3D) * Vector3(x, 0, FRONT_M)


func target() -> Variant:
	if camps.is_empty() or is_done() or not is_instance_valid(all.land.focus):
		return null
	var c: Dictionary = _nearest(true)
	return null if c.is_empty() else _next(c)


# --- Standing and going -------------------------------------------------------------------------------

func build() -> void:
	tend(_lumi())


func tend(lumi: Vector3) -> void:
	var dark: float = _dark()
	for c: Dictionary in camps:
		var d: float = (c["xf"] as Transform3D).origin.distance_to(lumi)
		if not c.has("root") and d < CAMP_BUILD_M:
			_put_up(c)
		elif c.has("root") and d > CAMP_FREE_M:
			_take_down(c)
		if not c.has("root"):
			continue
		if _finished(c["kind"]):
			(c["light"] as OmniLight3D).light_energy = 5.0 * sqrt(dark)
			(c["light"] as OmniLight3D).visible = dark > 0.03
		for h: MeshInstance3D in c["halos"]:
			((h.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("dark", dark)
		if c["kind"] == "board":
			_lean_plates(c, lumi)
		elif c["kind"] == "radio":
			_play_tune(c, d)


func _dark() -> float:
	var sky: SkyDirector = all.world.get("sky_director") as SkyDirector
	return TownLife.dusk(sky.time_of_day) if sky != null else 0.0


func clear() -> void:
	for c: Dictionary in camps:
		_take_down(c)
	super()


func _take_down(c: Dictionary) -> void:
	if not c.has("root"):
		return
	if c["kind"] == "kettle":
		_carry = -1  # what he carried lies in its old place again
		set_process(false)
	_drop_prompts(c)
	(c["root"] as Node3D).queue_free()
	for key: String in ["root", "n", "uses", "light", "halos", "glass", "tw"]:
		c.erase(key)


func _put_up(c: Dictionary) -> void:
	var root := Node3D.new()
	put(root, c["xf"])
	c["root"] = root
	c["n"] = {}      # name -> node, what moves or lights
	c["uses"] = []
	c["tw"] = {}
	var post: Vector3 = {"kettle": Vector3(-1.9, 0, -0.35), "flag": Vector3(-1.25, 0, -0.45), "radio": Vector3(-1.75, 0, -0.25), "board": Vector3(0, 0.62, 0.5), "lamps": Vector3(0, 0.9, 0.3)}[c["kind"]]
	_make_lantern(c, post + Props.LANTERN_AT, c["kind"] in ["kettle", "flag", "radio"])
	call("_make_" + str(c["kind"]), c)
	_show(c, false)
	_lantern(c)
	_prompts(c)


func _add(c: Dictionary, name_: String, n: Node3D, xf: Transform3D = Transform3D.IDENTITY) -> Node3D:
	(c["root"] as Node3D).add_child(n)
	n.transform = xf
	if name_ != "":
		c["n"][name_] = n
	return n


func _block(c: Dictionary, at: Vector3, size: Vector3) -> void:
	var b: StaticBody3D = solid((c["xf"] as Transform3D) * Transform3D(Basis(), at), size)
	b.reparent(c["root"])


## Every light of a finished camp: one lamp without shadows, one soft halo, the lantern's own glass.
func _make_lantern(c: Dictionary, at: Vector3, glass: bool) -> void:
	var l := OmniLight3D.new()
	l.light_color = OchreLampLine.WARM
	l.omni_range = 13.0
	l.shadow_enabled = false
	l.visible = false
	_add(c, "", l, Transform3D(Basis(), at + Vector3(0, 0, 0.3)))
	c["light"] = l
	c["halos"] = [_add(c, "", Props.halo(OchreLampLine.WARM, 1.5), Transform3D(Basis(), at))] if glass else []
	if glass:
		c["glass"] = _add(c, "", Props.bulb(0.12, Color(1.0, 0.7, 0.34), false), Transform3D(Basis(), at))


func _lantern(c: Dictionary) -> void:
	if not c.has("root"):
		return
	var on: bool = _finished(c["kind"])
	if c.has("glass"):
		(c["halos"][0] as Node3D).visible = on
	(c["light"] as Node3D).visible = false  # tend() lights it by the hour
	if c.has("glass"):
		_glow(c, "lantern", c["glass"], on)


# --- Prompts: which there are follows from the state -----------------------------------------------------

func _drop_prompts(c: Dictionary) -> void:
	for n: Node3D in c.get("uses", []):
		drop_use(n)
		n.queue_free()
	c["uses"] = []


func _use(c: Dictionary, at: Transform3D, words: String, radius: float, on_use: Callable) -> void:
	(c["uses"] as Array).append(use_at(at, words, on_use, radius))


func _prompts(c: Dictionary) -> void:
	if not c.has("root"):
		return
	_drop_prompts(c)
	var up := (c["xf"] as Transform3D).basis
	var done: bool = _finished(c["kind"])
	match str(c["kind"]):
		"kettle":
			if done:
				_use(c, Transform3D(up, _front(c, 0)), tr("%s   let the kettle whistle"), 1.9, _whistle.bind(c))
			elif _carry >= 0:
				_use(c, Transform3D(up, _front(c, 0)), tr("%s   put the wood in the stove"), 2.2, _stoke.bind(c))
			else:
				for w: int in WOODS:
					if _wood()[w] == "0":
						_use(c, c["woods"][w], tr("%s   pick up the firewood"), 2.2, _pick_up.bind(c, w))
		"flag":
			if not done:
				var step: String = FLAG_STEPS[int(state().get("flag", 0))]
				if step == "crank":
					_use(c, Transform3D(up, _front(c, 0)), tr("%s   turn the winch"), 1.9, _raise.bind(c))
				else:
					_use(c, Transform3D(up, _front(c, _side(step) * Props.POST_X)), tr("%s   free the rope"), 1.9, _raise.bind(c))
		"radio":
			if done:
				_use(c, Transform3D(up, _front(c, 0)), tr("%s   switch the radio on") if bool(state().get("radio_off", false)) else tr("%s   switch the radio off"), 1.9, _switch_radio.bind(c))
			else:
				_use(c, Transform3D(up, _front(c, 0)), tr("%s   turn the dial"), 1.9, _tune.bind(c, "dial"))
				_use(c, Transform3D(up, _front(c, Props.MAST_X)), tr("%s   turn the antenna"), 1.6, _tune.bind(c, "aerial"))
		"board":
			for g: int in (0 if done else Props.HOOKS - 1):
				_use(c, Transform3D(up, _front(c, _gap_x(g))), tr("%s   swap these two names"), 1.6, _swap.bind(c, g))
		"lamps":
			for k: int in (0 if done else TOGGLES.size()):
				_use(c, Transform3D(up, _front(c, Props.SWITCH_X[k])), tr("%s   throw the switch"), 1.6, _throw.bind(c, k))


## The camp as the save has it: at once, or with a short calm motion.
func _show(c: Dictionary, moving: bool) -> void:
	if c.has("root"):
		call("_show_" + str(c["kind"]), c, moving)


## One tween per thing: a new one ends the old one.
func _tween(c: Dictionary, key: String, n: Node) -> Tween:
	var old: Tween = c["tw"].get(key)
	if old != null and old.is_valid():
		old.kill()
	var tw: Tween = n.create_tween()
	c["tw"][key] = tw
	return tw


func _glow(c: Dictionary, key: String, mi: MeshInstance3D, on: bool, moving: bool = true) -> void:
	var m: StandardMaterial3D = Props.bulb_mat(mi)
	if moving:
		_tween(c, "glow_" + key, mi).tween_property(m, "emission_energy_multiplier", Props.glow_of(on), 0.45)
	else:
		m.emission_energy_multiplier = Props.glow_of(on)


# --- 1: the kettle -------------------------------------------------------------------------------------

func _wood() -> String:
	return str(state().get("wood", "")).rpad(WOODS, "0")


func _make_kettle(c: Dictionary) -> void:
	_add(c, "", kit(1, Props.stove))
	_add(c, "kettle", kit(2, Props.kettle), Transform3D(Basis(Vector3.UP, -0.4).scaled(Vector3.ONE * 1.25), Vector3(0, Props.STOVE_TOP - 0.01, 0.12)))
	var fire: MeshInstance3D = Props.bulb(0.15, Color(1.0, 0.42, 0.1), false)
	Props.bulb_mat(fire).albedo_color = Color(0.06, 0.03, 0.02)
	_add(c, "fire", fire, Transform3D(Basis.from_scale(Vector3(1.15, 0.95, 0.2)), Props.FIRE_AT))
	for w: int in WOODS:
		var log_: Node3D = kit(3, Props.firewood)
		_add(c, "wood%d" % w, log_)
		log_.global_transform = c["woods"][w]
	var steam: CPUParticles3D = _steam()
	_add(c, "steam", steam, Transform3D(Basis(), Vector3(0.45, Props.STOVE_TOP + 0.4, 0.31)))
	_block(c, Vector3(0, 0, -0.05), Vector3(1.0, 1.15, 1.0))
	_block(c, Vector3(2.25, 0, -0.1), Vector3(1.75, 0.55, 0.75))


static func _steam() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 2.4
	p.local_coords = true  # its up is the camp's up, wherever on the planet
	p.direction = Vector3(0.12, 1, 0)
	p.spread = 7.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.7
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.62
	q.material = Vfx._quad_material(Vfx._soft_tex, false)
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


func _show_kettle(c: Dictionary, moving: bool) -> void:
	for w: int in WOODS:
		(c["n"]["wood%d" % w] as Node3D).visible = _wood()[w] == "0"
	var full: bool = not _wood().contains("0")
	(c["n"]["steam"] as CPUParticles3D).emitting = full
	_glow(c, "fire", c["n"]["fire"], full, moving)
	if not full:
		Props.bulb_mat(c["n"]["fire"]).emission_energy_multiplier = 0.04 + 0.12 * _wood().count("1")


func _pick_up(c: Dictionary, w: int) -> void:
	if _carry >= 0 or _wood()[w] == "1":
		return
	_carry = w
	Audio.play("clink", 0.7, -8.0)
	set_process(true)
	_prompts(c)


func _ready() -> void:
	set_process(false)


## Only while he carries wood: it rides on his head. On the way into the rocket and out of it only his
## model moves (HubHop._board_pose), his body stands beside the ship: the wood stayed there in the air.
func _process(_delta: float) -> void:
	for c: Dictionary in camps:
		if c["kind"] == "kettle" and _carry >= 0 and c.has("root") and is_instance_valid(all.land.focus):
			var model: Node3D = all.land.focus.get("model") as Node3D
			var f: Transform3D = (model if model != null else all.land.focus).global_transform.orthonormalized()
			var log_: Node3D = c["n"]["wood%d" % _carry]
			log_.global_transform = f * Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 0.8), CARRY_AT)
			log_.visible = all.land.focus.is_visible_in_tree()  # aboard the rocket he is hidden, what he carries too


const CARRY_AT := Vector3(0, 1.25, -0.15)  # on top of his head, behind the antenna


func _stoke(c: Dictionary) -> void:
	if _carry < 0:
		return
	var bits: String = _wood()
	bits[_carry] = "1"
	state()["wood"] = bits
	var log_: Node3D = c["n"]["wood%d" % _carry]
	_carry = -1
	set_process(false)
	var from: Transform3D = log_.transform
	var to := Transform3D(Basis().scaled(Vector3.ONE * 0.3), Props.FIRE_AT)
	var tw: Tween = _tween(c, "stoke", log_)
	tw.tween_method(func(k: float) -> void:
		log_.transform = from.interpolate_with(to, k)
		log_.position.y += sin(k * PI) * 0.35, 0.0, 1.0, 0.6)
	tw.tween_callback(func() -> void:
		Audio.play_at("thud", log_.global_position, 1.3, -10.0)
		_show(c, true))
	if bits.contains("0"):
		_prompts(c)
	else:
		Audio.play_at("steam", (c["xf"] as Transform3D).origin, 0.8, -8.0)
		_finish(c)


func _whistle(c: Dictionary) -> void:
	var at: Vector3 = (c["n"]["steam"] as Node3D).global_position
	Audio.play_at("steam", at, 1.5, -7.0)
	Vfx.burst("steam", at, Color(1, 1, 1, 0.6), 0.6)
	var k: Node3D = c["n"]["kettle"]
	var tw: Tween = _tween(c, "whistle", k)
	for a: float in [0.05, -0.05, 0.03, 0.0]:
		tw.tween_property(k, "rotation:z", a, 0.12)


# --- 2: the weather flag -------------------------------------------------------------------------------

static func _side(step: String) -> float:
	return -1.0 if step == "left" else 1.0


func _make_flag(c: Dictionary) -> void:
	_add(c, "", kit(10, Props.flag_pole))
	_add(c, "crank", kit(11, Props.crank), Transform3D(Basis(), Props.CRANK_AT))
	_add(c, "flag", Props.flag())
	for i: int in FLAG_STEPS.size():
		if FLAG_STEPS[i] != "crank":
			_add(c, "rope%d" % i, kit(12 + i, Props.caught_rope.bind(_side(FLAG_STEPS[i]), _flag_y(i) - 1.2)))
	_block(c, Vector3.ZERO, Vector3(0.6, 2.2, 0.5))
	for s: float in [-1.0, 1.0]:
		_block(c, Vector3(s * Props.POST_X, 0, 0), Vector3(0.3, 1.2, 0.3))


static func _flag_y(step: int) -> float:
	var up: int = FLAG_STEPS.slice(0, step).count("crank")
	return lerpf(Props.FLAG_LOW, Props.FLAG_TOP, float(up) / FLAG_STEPS.count("crank"))


func _show_flag(c: Dictionary, moving: bool) -> void:
	var step: int = int(state().get("flag", 0))
	var up: int = FLAG_STEPS.slice(0, step).count("crank")
	var flag: MeshInstance3D = c["n"]["flag"]
	var to := Vector3(0.09, _flag_y(step), 0.0)
	var wind: float = 1.0 if step >= FLAG_STEPS.size() else 0.6 * float(up) / FLAG_STEPS.count("crank")
	var mat: ShaderMaterial = flag.material_override
	for i: int in FLAG_STEPS.size():
		if c["n"].has("rope%d" % i):
			(c["n"]["rope%d" % i] as Node3D).visible = step == i
	var crank: Node3D = c["n"]["crank"]
	if not moving:
		flag.position = to
		mat.set_shader_parameter("wind", wind)
		crank.rotation.x = -PI * 1.5 * up
		return
	var from: float = float(mat.get_shader_parameter("wind"))
	var tw: Tween = _tween(c, "flag", flag).set_parallel()
	tw.tween_property(flag, "position", to, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(w: float) -> void: mat.set_shader_parameter("wind", w), from, wind, 1.6)
	tw.tween_property(crank, "rotation:x", -PI * 1.5 * up, 1.0).set_trans(Tween.TRANS_SINE)


func _raise(c: Dictionary) -> void:
	var step: int = int(state().get("flag", 0))
	if step >= FLAG_STEPS.size():
		return
	state()["flag"] = step + 1
	var at: Vector3 = (c["xf"] as Transform3D).origin
	if FLAG_STEPS[step] == "crank":
		Audio.play_at("servo", at, 0.8 + 0.05 * step, -9.0)
		if step + 1 < FLAG_STEPS.size() and FLAG_STEPS[step + 1] != "crank":
			Audio.play_at("clunk", at, 0.8, -8.0)
	else:
		Audio.play_at("whoosh", at, 1.3, -10.0)
	_show(c, true)
	if step + 1 == FLAG_STEPS.size():
		Audio.play_at("whoosh", at, 0.7, -6.0)
		_finish(c)
	else:
		_prompts(c)


# --- 3: the radio ----------------------------------------------------------------------------------------

func _dial() -> int:
	return int(state().get("dial", 0))


func _aerial() -> int:
	return int(state().get("aerial", 0))


## 0 to 5: how many of the lamps on the set are lit. The dial and the antenna count for themselves.
static func strength(dial: int, aerial: int) -> int:
	var a: int = absi(dial - DIAL_GOOD)
	var b: int = absi(aerial - AERIAL_GOOD)
	return maxi(5 - mini(a, Props.NOTCHES - a) - mini(b, AERIAL_WAYS - b), 0)


func _make_radio(c: Dictionary) -> void:
	_add(c, "", kit(20, Props.radio))
	_add(c, "knob", kit(21, Props.knob), Transform3D(Basis(), Props.KNOB_AT))
	_add(c, "aerial", kit(22, Props.aerial), Transform3D(Basis(), Vector3(Props.MAST_X, Props.MAST_TOP, 0)))
	var glass := MeshInstance3D.new()
	var pane := BoxMesh.new()
	pane.size = Vector3(1.0, 0.13, 0.012)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.38, 0.2)
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color(1.0, 0.66, 0.28)
	pane.material = m
	glass.mesh = pane
	_add(c, "scale", glass, Transform3D(Basis(), Props.SCALE_AT + Vector3(0, 0.03, -0.006)))
	var needle := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.022, 0.17, 0.012)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.7, 0.06, 0.03)
	bar.material = red
	needle.mesh = bar
	_add(c, "needle", needle)
	for i: int in 5:
		_add(c, "bar%d" % i, Props.bulb(0.085, Color(0.35, 1.0, 0.2), false), Transform3D(Basis(), Vector3(-0.48 + 0.24 * i, 1.75, 0)))
		(c["halos"] as Array).append(_add(c, "halo%d" % i, Props.halo(Color(0.45, 1.0, 0.3), 0.7), Transform3D(Basis(), Vector3(-0.48 + 0.24 * i, 1.75, 0))))
	_block(c, Vector3.ZERO, Vector3(2.1, 1.68, 0.78))
	_block(c, Vector3(Props.MAST_X, 0, 0), Vector3(0.5, 2.4, 0.4))


func _radio_on() -> bool:
	return not bool(state().get("radio_off", false))


func _show_radio(c: Dictionary, moving: bool) -> void:
	var lit: int = strength(_dial(), _aerial()) if _radio_on() else 0
	for i: int in 5:
		_glow(c, "bar%d" % i, c["n"]["bar%d" % i], i < lit, moving)
		(c["n"]["halo%d" % i] as Node3D).visible = i < lit
	var m: StandardMaterial3D = Props.bulb_mat(c["n"]["scale"])
	m.emission_energy_multiplier = (1.5 if _finished("radio") else 0.7) if _radio_on() else 0.05
	var at: Vector3 = Props.SCALE_AT + Vector3((_dial() - 2.5) * Props.NOTCH_M, 0.02, 0.008)
	var turn: float = -deg_to_rad(50.0) * (_dial() - 2.5)
	var way: float = TAU * _aerial() / AERIAL_WAYS
	var needle: Node3D = c["n"]["needle"]
	var knob: Node3D = c["n"]["knob"]
	var aerial: Node3D = c["n"]["aerial"]
	if not moving:
		needle.position = at
		knob.rotation.z = turn
		aerial.rotation.y = way
		return
	var tw: Tween = _tween(c, "radio", needle).set_parallel()
	tw.tween_property(needle, "position", at, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(knob, "rotation:z", turn, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_property(aerial, "rotation:y", aerial.rotation.y + angle_difference(aerial.rotation.y, way), 0.9).set_trans(Tween.TRANS_SINE)


## One notch on. Hiss, less of it the better the station comes in, and a note under it.
func _tune(c: Dictionary, what: String) -> void:
	if _finished("radio"):
		return
	state()[what] = (int(state().get(what, 0)) + 1) % (Props.NOTCHES if what == "dial" else AERIAL_WAYS)
	var good: int = strength(_dial(), _aerial())
	var at: Vector3 = (c["xf"] as Transform3D).origin
	Audio.play_at("click" if what == "dial" else "servo", at, 1.0, -10.0)
	if good < 5:
		Audio.play_at("steam", at, 1.7, -11.0 - 3.0 * good)
	if good > 0:
		Audio.play_at("chime", at, Audio.scale_pitch(good) * 0.6, -20.0 + 2.0 * good, 0.0)
	if good == 5:
		_tune_at = 0
		_finish(c)
	_show(c, true)


func _switch_radio(c: Dictionary) -> void:
	state()["radio_off"] = _radio_on()
	Audio.play_at("click", (c["xf"] as Transform3D).origin, 0.9, -8.0)
	_tune_at = 0
	_show(c, true)
	_prompts(c)


## The clear station: a few soft notes, a rest, again. tend() keeps the time.
func _play_tune(c: Dictionary, d: float) -> void:
	if not _finished("radio") or not _radio_on() or d > 28.0:
		return
	if _tune_at % 2 == 0:
		@warning_ignore("integer_division")
		var i: int = _tune_at / 2
		if i < TUNE.size():
			Audio.play_at("chime", (c["xf"] as Transform3D) * Vector3(0, 1.3, 0), Audio.scale_pitch(TUNE[i]) * 0.5, -21.0, 0.0, "", 7.0, 32.0)
	_tune_at = (_tune_at + 1) % (TUNE.size() * 2 + 14)


# --- 4: the tally board ------------------------------------------------------------------------------------

## The numbers on the hooks, left to right.
func _board() -> Array[int]:
	var out: Array[int] = []
	for n: Variant in state().get("board", BOARD_START):
		out.append(int(n))
	return out


static func _gap_x(g: int) -> float:
	return (Props.hook_x(g) + Props.hook_x(g + 1)) * 0.5


func _make_board(c: Dictionary) -> void:
	_add(c, "", kit(30, Props.board))
	for n: int in range(1, Props.HOOKS + 1):
		_add(c, "plate%d" % n, Props.name_plate(n, NAMES[n - 1], PLATE_COLS[n - 1]))
		_add(c, "lamp%d" % (n - 1), Props.bulb(0.075, Color(1.0, 0.68, 0.3), false), Transform3D(Basis(), Vector3(Props.hook_x(n - 1) + 0.27, 2.06, 0.09)))
		Props.hook_number(c["root"], n - 1)
	_block(c, Vector3(0, 0, -0.08), Vector3(9.4, 2.4, 0.3))


func _show_board(c: Dictionary, moving: bool) -> void:
	var row: Array[int] = _board()
	for i: int in row.size():
		_glow(c, "hook%d" % i, c["n"]["lamp%d" % i], row[i] == i + 1, moving)
		var plate: Node3D = c["n"]["plate%d" % row[i]]
		var to := Vector3(Props.hook_x(i), Props.HOOK_Y, 0.18)
		if not moving:
			plate.position = to
		elif not plate.position.is_equal_approx(to):
			var from: Vector3 = plate.position
			var bow: float = 0.3 if to.x > from.x else 0.12  # one passes before the other
			_tween(c, "plate%d" % row[i], plate).tween_method(func(k: float) -> void:
				plate.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.12, sin(k * PI) * bow), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)


## The two names E would swap lean out a little.
func _lean_plates(c: Dictionary, lumi: Vector3) -> void:
	var row: Array[int] = _board()
	var gap: int = -1
	var best: float = 1.6
	for g: int in (0 if _finished("board") else row.size() - 1):
		var d: float = (_front(c, _gap_x(g)) - lumi).slide((c["xf"] as Transform3D).basis.y).length()
		if d < best:
			best = d
			gap = g
	for i: int in row.size():
		var plate: Node3D = c["n"]["plate%d" % row[i]]
		var to: float = -0.24 if gap >= 0 and i in [gap, gap + 1] else 0.0
		if not is_equal_approx(float(plate.get_meta("lean", 0.0)), to):
			plate.set_meta("lean", to)
			_tween(c, "lean%d" % row[i], plate).tween_property(plate, "rotation:x", to, 0.25)


func _swap(c: Dictionary, g: int) -> void:
	var row: Array[int] = _board()
	if _finished("board"):
		return
	var a: int = row[g]
	row[g] = row[g + 1]
	row[g + 1] = a
	state()["board"] = row
	Audio.play_at("clink", (c["xf"] as Transform3D).origin, 0.9, -6.0)
	_show(c, true)
	if row == [1, 2, 3, 4, 5]:
		_finish(c)


# --- 5: the string of lamps ----------------------------------------------------------------------------------

func _pressed() -> int:
	return int(state().get("lamps", 0))


## Which lamps are lit with these switches on (bits).
static func lit_by(switches: int) -> int:
	var lit: int = 0
	for k: int in TOGGLES.size():
		if switches & (1 << k):
			for lamp: int in TOGGLES[k]:
				lit ^= 1 << lamp
	return lit


## The fewest switches still to throw from here until every lamp is lit (bits). 0: they all are.
static func _switches_left(now: int) -> int:
	var best: int = -1
	var best_n: int = 99
	for want: int in 1 << TOGGLES.size():
		if lit_by(want) == (1 << Props.LAMPS) - 1:
			var left: int = want ^ now
			var n: int = 0
			for k: int in TOGGLES.size():
				n += (left >> k) & 1
			if n < best_n:
				best_n = n
				best = left
	return best


func _make_lamps(c: Dictionary) -> void:
	_add(c, "", kit(50, Props.lamp_string.bind(TOGGLES)))
	for i: int in Props.LAMPS:
		_add(c, "lamp%d" % i, Props.bulb(0.21, Props.LAMP_COLS[i], false), Transform3D(Basis(), Props.lamp_at(i)))
		(c["halos"] as Array).append(_add(c, "halo%d" % i, Props.halo(Props.LAMP_COLS[i], 1.1), Transform3D(Basis(), Props.lamp_at(i))))
	for k: int in TOGGLES.size():
		var at := Vector3(Props.SWITCH_X[k], 1.12, 0.1)
		_add(c, "", Props.switch_dots(TOGGLES[k]), Transform3D(Basis(), at))
		_add(c, "lever%d" % k, kit(51, Props.lever), Transform3D(Basis(), at + Vector3(-0.23, 0, 0.1)))
		_block(c, Vector3(Props.SWITCH_X[k], 0, 0.08), Vector3(0.74, 1.4, 0.24))
	for s: float in [-1.0, 1.0]:
		_block(c, Vector3(s * Props.LAMP_X, 0, 0), Vector3(0.4, 2.4, 0.4))


func _show_lamps(c: Dictionary, moving: bool) -> void:
	var lit: int = lit_by(_pressed())
	for i: int in Props.LAMPS:
		_glow(c, "lamp%d" % i, c["n"]["lamp%d" % i], (lit >> i) & 1 == 1, moving)
		(c["n"]["halo%d" % i] as Node3D).visible = (lit >> i) & 1 == 1
	for k: int in TOGGLES.size():
		var lever: Node3D = c["n"]["lever%d" % k]
		var to: float = -0.75 if (_pressed() >> k) & 1 else 0.75
		if moving:
			_tween(c, "lever%d" % k, lever).tween_property(lever, "rotation:x", to, 0.2)
		else:
			lever.rotation.x = to


func _throw(c: Dictionary, k: int) -> void:
	if _finished("lamps"):
		return
	state()["lamps"] = _pressed() ^ (1 << k)
	Audio.play_at("clunk", (c["xf"] as Transform3D).origin, 1.2, -7.0)
	_show(c, true)
	if lit_by(_pressed()) == (1 << Props.LAMPS) - 1:
		_finish(c)


# --- Dev ------------------------------------------------------------------------------------------------------

## tools/ochre_moment_preview.gd: Lumi set down right before each thing the marker shows, a picture of
## every camp as he finds it, half way, and as he leaves it.
func demo(preview: Node) -> void:
	for c: Dictionary in camps:
		print("[ochre-moment] %s: base %d (%d m), road %d" % [c["kind"], c["base"], int(c["base_m"]), c["road"]])
	var seen: String = ""
	var presses: int = 0
	for i: int in 60:
		if is_done():
			break
		var c: Dictionary = _nearest(true)
		if seen != c["kind"]:
			if seen != "":
				await preview.call("wait", 2.5)
				var last: OmniLight3D = _nearest(false)["light"]
				print("[ochre-moment] light: dark %.2f, energy %.1f, %s" % [_dark(), last.light_energy, "on" if last.is_visible_in_tree() else "off"])
				await preview.call("picture", self)
			seen = c["kind"]
			presses = 0
			await _stand(preview, _front(c, 1.5) + (c["xf"] as Transform3D).basis.z * 1.2, c)
			await preview.call("wait", 3.0)
			await preview.call("picture", self)
		await _stand(preview, _next(c), c)
		var words: String = (all.world.get("interactables") as Interactables).prompt(_lumi())
		preview.call("check", "%s: a prompt at the marker: %s" % [seen, words], words != "")
		await preview.call("press")
		presses += 1
		if presses == (1 if seen == "kettle" else 2):
			await preview.call("picture", self)
		await preview.call("wait", 0.9)


func _stand(preview: Node, at: Vector3, c: Dictionary) -> void:
	var up: Vector3 = at.normalized()
	(preview.get("lumi") as Patch).place_on_sphere(at + up * 0.6, -(c["xf"] as Transform3D).basis.z.slide(up).normalized())
	await preview.call("wait", 0.8)
