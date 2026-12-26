extends "res://planet/planets/rime/fun/piece.gd"
## Ordinary moments of the settlers, frozen: beside the snowcat trail near every base stands a block of
## clear ice with a small scene in it. Lumi leans his warm belly on it, the ice melts from the outside, and
## the moment finishes: the toast lands. After that the scene stays, free of ice, for good.
##
## The parts: ice_moment.gd (what a scene is), ice_moments_table.gd and ice_moments_yard.gd (the scenes),
## ice_block.gd (the ice, the snow it stands in, what is solid), ice_block_shell.gdshader (its look).
## state: {"done": [names], "melt": {name: 0..1}}. found() and total() count them.
## Dev: --rime-ice-where prints where each one near Lumi stands. --rime-fun=ice_blocks
## [--rime-ice-there: he goes to its real place] [--rime-ice=NAME] [--rime-ice-melt=0.4 | --rime-ice-go] puts one before Lumi.

const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")
const Table := preload("res://planet/planets/rime/fun/ice_moments_table.gd")
const Yard := preload("res://planet/planets/rime/fun/ice_moments_yard.gd")
const Block := preload("res://planet/planets/rime/fun/ice_block.gd")

## Which moment stands near which base (two at home). The names are saved: never rename one.
const PLACES := [["breakfast", 0], ["snowball", 0], ["alarm", 1], ["washing", 2], ["letterbox", 3], ["snowman", 4],
	["chess", 5], ["radio", 6], ["paint", 7], ["skis", 8], ["cake", 9], ["swing", 10], ["hat", 11], ["bath", 12],
	["cards", 13], ["deckchair", 14], ["football", 15]]
const TALE_FLAGS := ["rime_light", "rime_lake", "rime_hall", "rime_tracks"]  # their sheets of ice are laid near bases too

const UP_M: float = 80.0      # nearer than this a block stands
const DOWN_M: float = 95.0
const TALE_M: float = 2.5     # room a block leaves beside a chapter's ice, at least
const LEAN_S: float = 0.6     # he leans in, and off again
const MELT_S: float = 7.5     # a whole block, leaning
const BELLY_M: float = 0.30   # from his middle to the ice
const WALK_M: float = 0.35    # he has walked off
const REACH_M: float = 1.5    # of air between him and the ice, at most
const PAUSE_S: float = 0.8    # the ice is gone, nothing has moved yet
const KEEP_S: float = 1.0

var _spots: Dictionary = {}   # name -> Transform3D, or null: no room anywhere
var _swept: Dictionary = {}
var _blocks: Dictionary = {}  # name -> Block, standing
var _makers: Dictionary = {}

var _at: String = ""          # the block he leans on
var _from := Vector3.ZERO     # where he stood when he began
var _gap: float = 0.0
var _leant: float = 0.0       # the gap his body is posed for
var _k: float = 0.0           # how far he leans, 0..1
var _hold: float = 0.0
var _unkept: float = 0.0
var _says: Array = []         # [seconds left, line]


func found() -> int:
	return (state.get("done", []) as Array).size()


func total() -> int:
	return PLACES.size()


func is_done(what: String) -> bool:
	return what in (state.get("done", []) as Array)


func _wake() -> void:
	_makers = Table.all()
	_makers.merge(Yard.all())


func _exit_tree() -> void:
	_lean_model(0.0)


# --- Where they stand -----------------------------------------------------------------------------------

func _tend() -> void:
	if land == null or not bool(land.call("is_settled")):
		return
	var here: Vector3 = lumi().global_position
	var asked: bool = false
	for p: Array in PLACES:
		var what: String = p[0]
		if (hubs[int(p[1])] * terrain.R).distance_to(here) > 700.0 if int(p[1]) < hubs.size() else true:
			if not _spots.has(what) or not _blocks.has(what):
				continue
		if not _spots.has(what):
			if not asked:  # one search a turn
				asked = true
				_spots[what] = _find(what, int(p[1]))
				if DevHooks.has("rime-ice-where") and _spots[what] is Transform3D:
					var f: Basis = SphereGrid.frame(hubs[0])
					var o: Vector3 = (_spots[what] as Transform3D) * Vector3(0.6, 0, 5.0)
					print("[rime-ice] %s: --orbit-spawn=%d,%d, %d m away" % [what, int(o.dot(f.x)), int(o.dot(f.z)), int(o.distance_to(here))])
			continue
		if _spots[what] == null:
			continue
		var spot: Transform3D = _spots[what]
		var m: float = spot.origin.distance_to(here)
		if _blocks.has(what):
			if m > DOWN_M or (_at != what and _on_tale_ice(spot.origin, TALE_M)):  # or a chapter lays its ice right here
				_take_down(what)
		elif m < UP_M:
			if _on_tale_ice(spot.origin, TALE_M):  # a story chapter's ice was laid here since
				_spots.erase(what)
				_swept.erase(what)  # trash can lie at its next place too
			else:
				_put_up(what)
				return


## Beside the trail, on a run that leaves this base: the first free place of a fixed, seeded row.
func _find(what: String, site: int) -> Variant:
	var half: Vector3 = _size_of(what)
	var r: float = Vector2(half.x, half.z).length() + 0.4
	var runs: Array = (land.get("_edges") as Array).filter(func(e: Dictionary) -> bool: return int(e["a"]) == site or int(e["b"]) == site)
	if runs.is_empty():
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([4471, what])
	var first: float = 92.0 if site == 0 else 135.0
	var turn: int = rng.randi()
	for tight: bool in [false, true]:
		for k: int in 90:
			var e: Dictionary = runs[(turn + k) % runs.size()]
			var m: float = first + k * 2.6 + rng.randf() * 26.0
			var side: float = 1.0 if rng.randf() < 0.7 else -1.0
			var lat: float = 9.5 + rng.randf_range(9.0, 17.0) if side > 0.0 else -rng.randf_range(12.0, 18.0)
			if tight:
				lat += 14.0 * side
			if m > float(e["len"]) * 0.5:
				continue
			var s: float = m if int(e["a"]) == site else float(e["len"]) - m
			var dir: Vector3 = land.call("_dir", e, s, lat)
			if not _fits(dir, r):
				continue
			var trail: Vector3 = ((land.call("_dir", e, s, lat - side) as Vector3) - dir).normalized()
			return _frame_at(dir, trail.rotated(dir, rng.randf_range(-0.3, 0.3)), half)
	return null


func _fits(dir: Vector3, r: float) -> bool:
	var at: Vector3 = ground(dir)
	for h: Vector3 in hubs:
		if h.angle_to(dir) * terrain.R < 62.0:
			return false
	if not spot_free(at, r, false) or _on_tale_ice(at, maxf(r, TALE_M)):  # (no place that _tend() gives up again)
		return false
	if keep_out != null and keep_out.in_building(dir):
		return false
	for other: Variant in _spots.values():
		if other is Transform3D and (other as Transform3D).origin.distance_to(at) < 45.0:
			return false
	return true


func _on_tale_ice(at: Vector3, r: float) -> bool:
	for flag: String in TALE_FLAGS:
		var kept: Variant = GameState.flags.get(flag)
		if kept is Dictionary:
			for p: Array in ((kept as Dictionary).get("ice", {}) as Dictionary).values():
				if (Vector3(p[0], p[1], p[2]).normalized() * terrain.R).distance_to(at.normalized() * terrain.R) < float(p[3]) + r + 5.0:
					return true
	return false


## The scene's level floor, laid on the highest ground under it, its front turned to `front`.
func _frame_at(dir: Vector3, front: Vector3, half: Vector3) -> Transform3D:
	var up: Vector3 = dir.normalized()
	var z: Vector3 = front.slide(up).normalized()
	var b := Basis(up.cross(z).normalized(), up, z)
	var top: float = -INF
	for i: int in 5:
		for j: int in 5:
			var q: Vector3 = up * terrain.R + b.x * (i - 2) * 0.5 * half.x + b.z * (j - 2) * 0.5 * half.z
			top = maxf(top, ground(q).dot(up))
	return Transform3D(b, up * (top + 0.02))


func _size_of(what: String) -> Vector3:
	var m: Moment = (_makers[what] as GDScript).new()
	m.id = what
	m.build()
	var half: Vector3 = m.half * Block.SIZE
	m.free()
	return half


func _put_up(what: String) -> void:
	var spot: Transform3D = _spots[what]
	var m: Moment = (_makers[what] as GDScript).new()
	m.id = what
	m.name = what.to_pascal_case()
	var b: Block = Block.new()
	b.name = "Ice_" + what
	add_child(b)
	b.global_transform = spot
	var inv: Transform3D = spot.affine_inverse()
	b.stand(m, is_done(what), float((state.get("melt", {}) as Dictionary).get(what, 0.0)), func(q: Vector2) -> float: return (inv * ground(spot * Vector3(q.x, 0, q.y))).y)
	_blocks[what] = b
	_sweep(what, spot, b.half)
	if not b.open_:
		usable(b, maxf(b.half.x, b.half.z) + 1.35, _words.bind(what), _lean_on.bind(what), _can_lean.bind(what))


## No trash may lie inside the ice, where nobody could reach it. All round it, it stays.
func _sweep(what: String, spot: Transform3D, half: Vector3) -> void:
	if _swept.has(what):
		return
	_swept[what] = true
	var r: float = maxf(half.x, half.z) + 0.5
	land.call("clear_disc", spot.origin.normalized(), r + 2.5)
	var orbit: Variant = world.get("orbit")
	var globe: OrbitPlanet = orbit.get("globe") as OrbitPlanet if orbit != null else null
	if globe == null or keep_out == null or globe.field == null:
		return
	keep_out.add_clear_box(spot, Vector2(half.x + 0.4, half.z + 0.4), true)
	globe.field.bare = keep_out.bare_ground
	for c: int in globe.field.clear_piles_near(spot.origin, r):
		globe.junk_view.piles_changed(c)
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null:
		sites.sweep_ground(spot.origin, r + 2.0)


func _take_down(what: String) -> void:
	if _at == what:
		_walk_off()
	unusable(_blocks[what])
	(_blocks[what] as Node).queue_free()
	_blocks.erase(what)


# --- Leaning --------------------------------------------------------------------------------------------

func _words(what: String) -> String:
	return tr("lean on it again") if (_blocks[what] as Block).melt > 0.0 else tr("lean on the ice")


func _can_lean(what: String) -> bool:
	if _at != "" or not _blocks.has(what):
		return false
	var b: Block = _blocks[what]
	return not b.open_ and b.visible and _gap_to(b) < REACH_M


## Metres of air between him and the ice.
func _gap_to(b: Block) -> float:
	var l: Vector3 = b.global_transform.affine_inverse() * lumi().global_position
	return Vector2(maxf(absf(l.x) - b.half.x, 0.0), maxf(absf(l.z) - b.half.z, 0.0)).length()


func _lean_on(what: String) -> void:
	if not _can_lean(what):
		return
	var b: Block = _blocks[what]
	var me: Node3D = lumi()
	_at = what
	_from = me.global_position
	b.lean_at(b.wall_at(_from))
	var to: Vector3 = _to_wall(b)
	_gap = _reach(to)
	var motor: SphereMotor = me.get("sphere_motor") as SphereMotor
	if motor != null and to.length() > 0.05:
		motor.face(me, to.normalized())
	sound("ri_lean_ice", "", 1.0, -10.0)


func _to_wall(b: Block) -> Vector3:
	var p: Vector3 = lumi().global_position
	return (b.global_transform * b.wall_at(p) - p).slide(up_at(p))


## How far his body leans out to touch the ice.
func _reach(to: Vector3) -> float:
	return clampf(to.length() - BELLY_M, 0.0, 1.4)


## Only his own steps are walking off. A bale that drops out behind his back shoves him a little: he leans on.
func _walked_off(b: Block, delta: float) -> bool:
	if lumi() == null or _gap_to(b) > REACH_M:
		return true
	var now: Vector3 = lumi().global_position
	var motor: SphereMotor = lumi().get("sphere_motor") as SphereMotor
	if motor != null and motor.hv.length() < 0.3:
		_from = now
		_gap = move_toward(_gap, _reach(_to_wall(b)), delta)
	return now.distance_to(_from) > WALK_M


func _walk_off() -> void:
	if _at == "":
		return
	var b: Block = _blocks.get(_at)
	if b != null:
		b.set_warmth(0.0)
		_note(_at, b.melt)
	_at = ""


func _note(what: String, melt: float) -> void:
	_unkept = 0.0
	if melt > 0.0 and not is_done(what):
		(state.get_or_add("melt", {}) as Dictionary)[what] = snappedf(melt, 0.001)
		keep()


func _live(delta: float) -> void:
	if _blocks.is_empty() and _k <= 0.0 and _says.is_empty():
		return
	for what: String in _blocks:
		var b: Block = _blocks[what]
		if not b.visible:
			b.work()
		elif b.running() and _hold <= 0.0:
			for c: Array in b.run(delta):
				_sound_at(b, c)
	_hold = maxf(_hold - delta, 0.0)
	if not _says.is_empty():
		_says[0] = float(_says[0]) - delta
		if float(_says[0]) <= 0.0:
			if not quiet():
				Subtitles.say(str(_says[1]), "glim")
			_says = []
	if _at != "":
		_melt(delta)
	var want: float = 1.0 if _at != "" else 0.0
	if _k != want or _gap != _leant:
		_leant = _gap
		_k = move_toward(_k, want, delta / LEAN_S)
		_lean_model(smoothstep(0.0, 1.0, _k))


func _melt(delta: float) -> void:
	var b: Block = _blocks[_at]
	if _walked_off(b, delta):
		_walk_off()
		return
	b.set_warmth(_k)
	if _k < 1.0:
		return
	var before: float = b.melt
	b.set_melt(b.melt + delta / MELT_S)
	for step: float in [0.02, 0.35, 0.68]:  # it ticks and settles as it goes
		if before < step and b.melt >= step:
			sound("ri_ice_melts", "ice_crack", 1.25 + step * 0.4, -20.0)
	_unkept += delta
	if _unkept > KEEP_S:
		_note(_at, b.melt)
	if b.melt >= 1.0:
		_free(_at)


func _free(what: String) -> void:
	var b: Block = _blocks[what]
	(state.get_or_add("done", []) as Array).append(what)
	(state.get("melt", {}) as Dictionary).erase(what)
	keep()
	unusable(b)
	b.set_warmth(0.0)
	_at = ""
	_hold = PAUSE_S
	b.let_go()
	var line: String = _line(what)
	if line != "":
		_says = [PAUSE_S + b.moment.length + 0.6, line]
	var model: PatchModel = lumi().get("model") as PatchModel
	if model != null:
		model.set_happy(1.0)
		get_tree().create_timer(PAUSE_S + b.moment.length + 1.0).timeout.connect(func() -> void:
			if is_instance_valid(model):
				model.set_happy(0.5))


## Juno has something to say about a few of them.
func _line(what: String) -> String:
	match what:
		"breakfast":
			return tr("All those years in the air, and it still landed on the plate.")
		"alarm":
			return tr("Somebody here was not a morning person.")
		"letterbox":
			return tr("Mostly bills, I expect.")
		"snowman":
			return tr("I think he was better off before we helped.")
		"cards":
			return tr("It held longer than most things on Rime.")
	return ""


## He goes up to the ice and tips against it, belly first (only the model: he can walk off at any time).
func _lean_model(k: float) -> void:
	if world == null or not is_instance_valid(world) or lumi() == null:
		return
	var model: Node3D = lumi().get("model") as Node3D
	if model == null:
		return
	model.position = Vector3(0.0, 0.0, -_gap * k)
	model.rotation = Vector3(-0.17 * k, 0.0, 0.0)


func _sound_at(b: Block, c: Array) -> void:
	var at: Vector3 = b.global_position + b.global_basis.y * 0.8
	var ours: String = c[1]
	var old: String = c[2]
	if ours != "" and Audio.has_sound(ours):
		Audio.play_at(ours, at, 1.0, float(c[4]))
	elif old != "":
		Audio.play_at(old, at, float(c[3]), float(c[4]))


# --- Dev --------------------------------------------------------------------------------------------------

func dev_show() -> void:
	var what: String = DevHooks.get_s("rime-ice", "breakfast")
	if not _makers.has(what):
		print("[rime-ice] one of ", _makers.keys())
		return
	if DevHooks.has("rime-ice-there"):  # he goes to where it really stands
		var site: int = 0
		for p: Array in PLACES:
			site = int(p[1]) if p[0] == what else site
		_spots[what] = _find(what, site)
		var motor: SphereMotor = lumi().get("sphere_motor") as SphereMotor
		if _spots[what] is Transform3D and motor != null:
			var spot: Transform3D = _spots[what]
			motor.place(lumi() as CharacterBody3D, spot * Vector3(-0.6, 0, _size_of(what).z + 1.0), -spot.basis.z)
			while not _blocks.has(what) or not (_blocks[what] as Block).visible:
				await get_tree().process_frame
			print("[rime-ice] at %s, %s" % [what, spot.origin])
			if DevHooks.has("rime-ice-go"):
				_lean_on(what)
		return
	if _blocks.has(what):
		_take_down(what)
	var up: Vector3 = up_at(lumi().global_position)
	var ahead: Vector3 = -lumi().global_basis.z.slide(up).normalized()
	var half: Vector3 = _size_of(what)
	_spots[what] = _frame_at(ground(lumi().global_position + ahead * (half.z + DevHooks.get_f("rime-ice-m", 1.6))).normalized(), -ahead, half)
	(state.get_or_add("melt", {}) as Dictionary)[what] = DevHooks.get_f("rime-ice-melt", 0.0)
	_put_up(what)
	if DevHooks.has("rime-ice-go"):
		while not (_blocks[what] as Block).visible:
			await get_tree().process_frame
		_lean_on(what)
