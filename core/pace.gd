class_name Pace
extends RefCounted
## [pace] The slow start (playtest #2): Lumi begins small and weak and earns his tools.
##   - Lift Strength (upgrade "lift_strength", stat lift_class): which junk sizes Lumi can scoop.
##     0 = small only, 1 = + medium (jerrycans, crates, rims), 2 = + large (tyres, TVs, fridges).
##   - Baler (upgrade "baler", stat baler_unlocked): the bale press in Lumi's chest. Before it is
##     bought, scooped junk is emptied into the yard trash bin (camp's TrashBin, group "trash_bin",
##     `deposit(volume) -> cubes paid`) or, without one, onto the scrap skip's scale pad, for a small
##     payout (data/patch.json "dump").
## Sizes come from HexField.piece_size when the field has it (world2), else from the piece's model
## base volume in data/junk.json (same thresholds as HexField.size_class).

const UP_BALER: String = "baler"
const UP_LIFT: String = "lift_strength"
const UP_SCOOP_SIZE: String = "multi_lock"
const SIZE_SMALL: int = 0
const SIZE_MEDIUM: int = 1
const SIZE_LARGE: int = 2
const MEDIUM_VOL: float = 1.5
const LARGE_VOL: float = 2.5
## Save version that introduced these upgrades (older saves are granted them, see migrate_save).
const SAVE_VERSION: int = 3
## How close Lumi rolls to the trash bin to empty his chest.
const BIN_RADIUS: float = 2.2

static var _model_vol: Dictionary = {}
static var _hint_t: int = 0
static var _buzz_t: int = -4000  # the heavy piece's buzz: it waits for a line, but it has none itself and holds none back
## [v3clear] When a scoop last met a piece too heavy to lift (ms; the objective card says so).
static var heavy_at: int = 0


static func size_class(base_vol: float) -> int:
	return SIZE_LARGE if base_vol >= LARGE_VOL else (SIZE_MEDIUM if base_vol >= MEDIUM_VOL else SIZE_SMALL)


static func baler_unlocked() -> bool:
	return Economy.stat("baler_unlocked") >= 0.5


## A fitted press is always available. Switching to hand pressing restores
## the Perfect cue and pause without removing or rebuying the upgrade.
const HAND_PRESS := "hand_press"
const MANUAL_COLLECT := "manual_collect"  # Auto Collect switched off: scoop by hand


static func auto_collect() -> bool:
	return GameState.level_of("auto_collect") > 0 and not CradleMode.profile.get(MANUAL_COLLECT, false)


static func set_auto_collect(enabled: bool) -> bool:
	if GameState.level_of("auto_collect") < 1 or auto_collect() == enabled:
		return false
	CradleMode.profile[MANUAL_COLLECT] = not enabled
	if CradleMode.persist and not CradleMode.save_profile():
		CradleMode.profile[MANUAL_COLLECT] = enabled
		return false
	return true


static func automatic_press() -> bool:
	return Economy.stat("auto_compactor") >= 1.0 and not CradleMode.profile.get(HAND_PRESS, false)


static func set_automatic_press(enabled: bool) -> bool:
	if GameState.level_of("auto_compactor") < 1 or enabled == automatic_press():
		return false
	# One choice for Lumi across every campaign planet, independent of
	# the age of a returning slot.
	CradleMode.profile[HAND_PRESS] = not enabled
	if CradleMode.persist and not CradleMode.save_profile():
		CradleMode.profile[HAND_PRESS] = enabled
		return false
	return true


## Largest size class Lumi can lift right now.
static func lift_class() -> int:
	return clampi(int(round(Economy.stat("lift_class"))), SIZE_SMALL, SIZE_LARGE)


static func _model_base_vol(model_id: String) -> float:
	if _model_vol.is_empty():
		var jd: Dictionary = Economy.read_json("res://data/junk.json")
		for t: Dictionary in jd.get("types", []):
			for m: Variant in t.get("models", []):
				if m is Dictionary:
					_model_vol[str(m.get("id", ""))] = float(m.get("vol", 1.0))
		for b: Variant in (jd.get("biomes", {}) as Dictionary).values():
			if not (b is Dictionary):
				continue
			for lst: Variant in ((b as Dictionary).get("models", {}) as Dictionary).values():
				for m: Variant in lst:
					if m is Dictionary and not _model_vol.has(str(m.get("id", ""))):
						_model_vol[str(m.get("id", ""))] = float(m.get("vol", 1.0))
	return float(_model_vol.get(model_id, 1.0))


## Size class of a field piece.
static func piece_size(field: Object, pid: int) -> int:
	var ps: Variant = field.get("piece_size")
	if ps is PackedByteArray and pid < (ps as PackedByteArray).size():
		return int((ps as PackedByteArray)[pid])
	var sc: int = SIZE_SMALL
	var pm: Variant = field.get("piece_model")
	if pm != null and pid < (pm as Array).size():
		sc = size_class(_model_base_vol(str(pm[pid])))
	else:
		sc = size_class(float(field.get("piece_vol")[pid]))
	# Without world2's piece_size the starting hexes may still hold big models; world2 swaps them
	# for small/medium ones, so count them as medium here (a no-op once that lands).
	if sc == SIZE_LARGE and field.has_method("hex_center") and field.get("piece_hex") != null:
		var c: Vector3 = field.call("hex_center", int(field.get("piece_hex")[pid]))
		if Vector2(c.x, c.z).length() <= float(field.get("hex_size")) * 1.9:
			sc = SIZE_MEDIUM
	return sc


## [v2feel] Whether Lumi can clean hex `h` with his current Lift Strength: the pieces he can't lift
## add up to no more than the part that sweeps away by itself once the hex counts as clean
## (field.clean_threshold, 95% on the globe). Objectives only pick hexes that pass.
static func hex_clearable(field: HexField, h: int, max_size: int = -1) -> bool:
	var lc: int = lift_class() if max_size < 0 else max_size
	if lc >= SIZE_LARGE or h < 0 or h >= field.hex_pieces.size():
		return true
	# [perf] The objective card asks this for up to 127 hexes four times a second: the arrays sit in
	# locals (piece_size's own lookup per piece was most of the cost) and the walk stops as soon as
	# the hex is over the limit. Same answer as summing every piece.
	var limit: float = (1.0 - field.clean_threshold) * field.hex_total[h] + 0.001
	var alive: PackedByteArray = field.piece_alive
	var vol: PackedFloat32Array = field.piece_vol
	var ps: PackedByteArray = field.piece_size
	var nps: int = ps.size()
	var heavy: float = 0.0
	for pid: int in field.hex_pieces[h]:
		if alive[pid] != 1:
			continue
		var sz: int = ps[pid] if pid < nps else piece_size(field, pid)
		if sz > lc:
			heavy += vol[pid]
			if heavy > limit:
				return false
	return heavy <= limit


static func can_lift(field: Object, pid: int, max_size: int = -1) -> bool:
	return piece_size(field, pid) <= (lift_class() if max_size < 0 else max_size)


## HexField.find_scoop_target, skipping pieces heavier than `max_size`. Same zone and scoring.
static func find_scoop_target(field: HexField, origin: Vector3, forward: Vector3, reach: float, width: float, max_size: int, material: int = -1) -> int:
	if material < 0 and max_size >= SIZE_LARGE:
		return field.find_scoop_target(origin, forward, reach, width)
	if field is SphereField:  # [orbB] globe: pieces live per cell, "up" is radial
		return (field as SphereField).find_scoop_target_sized(origin, forward, reach, width, max_size, material)
	var fwd: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var best: int = -1
	var best_d: float = INF
	var near: Dictionary = {}
	for o: Vector3 in [Vector3.ZERO, fwd * reach, fwd * reach * 0.5 + right * width, fwd * reach * 0.5 - right * width]:
		var h: int = field.hex_at(origin + o)
		if h >= 0:
			near[h] = true
	for hid: int in near:
		if field.locked.has(hid):
			continue
		for pid: int in field.hex_pieces[hid]:
			if field.piece_alive[pid] == 0 or (material >= 0 and field.piece_type[pid] != material):
				continue
			var d: Vector3 = field.piece_pos[pid] - origin
			var z: float = d.dot(fwd)
			if z < -0.3 or z > reach:
				continue
			var x: float = absf(d.dot(right))
			if x > width * 0.5 + maxf(z, 0.0) * 0.25:
				continue
			var dist: float = z * z + x * x * 1.5
			if dist < best_d and piece_size(field, pid) <= max_size:
				best_d = dist
				best = pid
	return best


## Called when a scoop pulse found nothing liftable: if something too heavy is in the beam, say so
## (at most every few seconds).
## [v9b] The piece in the beam is marked every pulse (Vfx.heavy_mark: a ring and "Needs Lift N"), so
## a child sees which one won't come and why; the line under it says what to do. When the beam
## finds nothing at all but the hex Lumi works is unfinished and only too-heavy pieces are left in
## it, the same mark goes on the nearest of them with "This hex needs Lift N to finish".
static var heavy_need: int = 0  ## the Lift level the last too-heavy piece needs (the card's line)
static var heavy_hex: bool = false  ## that line was about a whole hex


static func heavy_hint(patch: Node3D, field: HexField, origin: Vector3, forward: Vector3, reach: float, width: float) -> void:
	var pid: int = field.find_scoop_target(origin, forward, reach, width)
	if pid >= 0 and can_lift(field, pid):
		return
	# [v9a] The hex of the piece in the beam, not of the beam's origin: standing on a stuck hex's
	# edge, the beam reached into it from the next hex and the card said "Too heavy" where the
	# piece's own hex can't finish (home walk: "This hex needs Lift 2" expected).
	var h: int = field.piece_hex[pid] if pid >= 0 and pid < field.piece_hex.size() else field.hex_at(origin)
	var stuck: bool = hex_stuck(field, h)
	if pid < 0 and stuck:
		pid = _nearest_alive(field, h, origin)
	if pid < 0:
		return
	var need: int = piece_size(field, pid)
	if stuck:
		need = hex_need(field, h)
	var at: Vector3 = field.piece_pos[pid]
	Vfx.heavy_mark(at, clampf(pow(maxf(field.piece_vol[pid], 0.05), 1.0 / 3.0) * 0.9, 0.6, 2.2), need)
	heavy_need = need
	heavy_hex = stuck
	heavy_at = Time.get_ticks_msec()  # [v3clear]
	var now: int = Time.get_ticks_msec()
	if now - maxi(_buzz_t, _hint_t) < 4000:
		return
	_buzz_t = now
	heavy_at = now  # [v3clear]
	# [v9d] No floating sentence: the piece's own label ("Needs Lift 2") and the card's hint say it once.
	Audio.play("buzz", 0.8, -12.0)


## [v9b] Hex `h` is unfinished, nothing left in it fits the scoop now, and what is left keeps it
## under the clean line: it can't finish until a Lift upgrade.
static func hex_stuck(field: HexField, h: int) -> bool:
	if h < 0 or h >= field.hex_pieces.size() or field.is_clean(h) or field.locked.has(h) or field.is_water(h):
		return false
	for pid: int in field.hex_pieces[h]:
		if field.piece_alive[pid] == 1 and can_lift(field, pid):
			return false
	return not hex_clearable(field, h)


## [v9b] The Lift level that lets hex `h` reach the clean line.
static func hex_need(field: HexField, h: int) -> int:
	for lv: int in range(lift_class() + 1, SIZE_LARGE + 1):
		if hex_clearable(field, h, lv):
			return lv
	return SIZE_LARGE


static func _nearest_alive(field: HexField, h: int, at: Vector3) -> int:
	var best: int = -1
	var bd: float = INF
	for pid: int in field.hex_pieces[h]:
		if field.piece_alive[pid] == 1:
			var d: float = field.piece_pos[pid].distance_squared_to(at)
			if d < bd:
				bd = d
				best = pid
	return best


## The line for the last too-heavy find.
static func heavy_line() -> String:
	if heavy_hex:
		return TranslationServer.translate("This hex needs Lift %d to finish. Upgrade at the workbench.") % heavy_need
	return TranslationServer.translate("Too heavy: this needs Lift %d. Upgrade at the workbench.") % heavy_need



## [orbC] When pressing a bale is the move. The player may press at any fill once the Baler is
## bought; this decides when the game says so (the hint below) and when the bot presses, so nobody
## waits forever with a chest just under the press threshold: at PRESS_AT full, or at least
## PRESS_SOON full when nothing within PRESS_LOOK_M can go in (every piece there too heavy for Lift
## Strength, or none left).
const PRESS_AT: float = 0.9
const PRESS_SOON: float = 0.5
const PRESS_LOOK_M: float = 6.0


## A chest without a press timer has no press in progress.
static func _pressing(patch: Node3D) -> bool:
	var left: Variant = patch.get("_cubing")
	return left != null and float(left) > 0.0


static func press_ready(patch: Node3D, field: HexField) -> bool:
	var comp: Compartment = patch.get("compartment")
	if comp == null or comp.is_empty() or comp.pending > 0.0 or not baler_unlocked():
		return false
	if _pressing(patch):
		return false
	var r: float = comp.ratio(float(patch.call("capacity")))
	if r >= PRESS_AT:
		return true
	return press_rule(r, r >= PRESS_SOON and field != null and not liftable_near(field, patch.call("scoop_origin"), PRESS_LOOK_M))


## The decision itself: chest share `r`, and whether nothing near can go in.
static func press_rule(r: float, nothing_fits: bool) -> bool:
	return r >= PRESS_AT or (r >= PRESS_SOON and nothing_fits)


## True if a piece Lumi can lift lies within `r` metres of `at`.
static func liftable_near(field: HexField, at: Vector3, r: float) -> bool:
	for pid: int in field.pieces_within(at, r):
		if field.piece_alive[pid] == 1 and not field.locked.has(field.piece_hex[pid]) and can_lift(field, pid):
			return true
	return false


## When a line about the full chest last floated over Lumi (ms): "Nothing here fits" (press_hint) and
## "Your chest is full" (Objectives._float_full). Both came up in the same frame, printed on each other:
## each now waits until the other one has left the screen.
static var press_line_at: int = -10000
static var full_line_at: int = -10000


static func line_showing(at: int) -> bool:
	return Time.get_ticks_msec() - at < int(Vfx.LINE_S * 1000.0)


## The prompt for that state: shown (at most every few seconds) when the scoop finds nothing.
static func press_hint(patch: Node3D, field: HexField) -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _hint_t < 4000 or line_showing(full_line_at) or not press_ready(patch, field):
		return false
	_hint_t = now
	press_line_at = now
	Vfx.float_text(patch.global_position + patch.call("up") * 1.9, TranslationServer.translate("Nothing here fits. Press [%s] to make a bale.") % Settings.bale_prompt(), Color(0.85, 1.0, 0.7), 0.4, 0.8)
	Audio.play("ding", 1.2, -12.0)
	return true


## Pressed the bale key without a Baler: a short hint instead.
static func baler_hint(patch: Node3D) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _hint_t < 2500:
		return
	_hint_t = now
	Audio.play("buzz", 1.2, -10.0)
	# [h4] a line over "Your chest is full", which is often still there: the two were printed on each other
	Vfx.float_text(patch.global_position + OrbitUp.up(patch.global_position) * 2.55, TranslationServer.translate("No Baler yet. Bring your chest to the bin."), Color(1.0, 0.85, 0.5), 0.4, 0.7)


# --- Emptying the chest (before the Baler) -------------------------------------------------

## Cubes paid for dumping `contents` (type -> volume) loose, without the trash bin's own rate.
static func dump_value(contents: Dictionary) -> float:
	var cfg: Dictionary = Economy.read_json("res://data/patch.json").get("dump", {}) if _dump_cfg.is_empty() else _dump_cfg
	_dump_cfg = cfg
	var v: float = 0.0
	for t: String in contents:
		v += float(contents[t]) * float(Economy.junk_types.get(t, {}).get("value", 1.0))
	return v * float(cfg.get("mult", 0.5)) * Economy.stat("cube_value_mult") * Hub.trade_mult()  # [v6pace] restored far hubs

static var _dump_cfg: Dictionary = {}


## True while Lumi may empty his chest loose (no Baler yet, or data allows it after).
static func dump_allowed() -> bool:
	if not baler_unlocked():
		return true
	if _dump_cfg.is_empty():
		_dump_cfg = Economy.read_json("res://data/patch.json").get("dump", {})
	return bool(_dump_cfg.get("after_baler", false))


## The restart checklist sends Lumi straight to the bench after his first unload.
## Count the sale before paying any shortfall so a saved profile cannot repeat it.
## [slowspots] After the first unload only a load of COUNTS_FROM of the chest is a "fill the bin" trip:
## a visit with a piece or two pays as before but does not tick the goal.
const COUNTS_FROM: float = 0.75


static func _finish_dump(paid: float, full: float = 1.0) -> float:
	if full < COUNTS_FROM and float(GameState.stats.get("junk_dumps", 0)) > 0.0:
		return paid
	GameState.inc_stat("junk_dumps")
	if GameState.stats["junk_dumps"] != 1.0 or Homeward.current_planet() != 0:
		return paid
	if int(GameState.flags.get("tutorial_step", 0)) >= Tutorial.STEPS.size() or int(GameState.stats.get("upgrades_bought", 0)) > 0:
		return paid
	if GameState.level_of("compartment_size") > 0:
		return paid
	var price: BigNum = Economy.upgrade_cost("compartment_size")
	var balance: BigNum = GameState.get_currency("cubes")
	if balance.gte(price):
		return paid
	var shortfall: BigNum = price.sub(balance)
	GameState.add_currency("cubes", shortfall)
	return paid + shortfall.to_float()


## Empties Lumi's chest into `into` (a TrashBin with deposit(volume), else pays dump_value) and
## shows the payout at `at`. Returns cubes paid (0 if nothing happened).
static func dump_compartment(patch: Node3D, at: Vector3, into: Object = null) -> float:
	var comp: Compartment = patch.get("compartment")
	if comp == null or comp.is_empty() or comp.pending > 0.0 or _pressing(patch):
		return 0.0
	var vol: float = comp.fill
	var contents: Dictionary = comp.take_all()
	if patch is Patch and patch.world:
		var events := patch.world.get("events") as WorldEvents
		if events and events.streak:
			events.finish_load()
	var paid: float = 0.0
	if into != null and into.has_method("deposit"):
		paid = float(into.call("deposit", vol))  # camp's TrashBin pays (its tier rate) and returns it
	else:
		paid = dump_value(contents)
		GameState.add_currency("cubes", BigNum.from_float(paid))
	var cap: float = float(patch.call("capacity"))
	paid = _finish_dump(paid, vol / maxf(cap, 0.001))
	EventBus.compartment_changed.emit(0.0, cap)
	var model: Node = patch.get("model")
	if model and model.has_method("set_fill"):
		model.call("set_fill", 0.0, [0.9, 1.0])
	FeelFx.loose_sold(patch as Patch, at, contents, paid)
	return paid


## [v9a] After the Baler the bin takes no loose trash. A chest walked up to it got no word at all
## (goal audit): say what to do instead, at most every few seconds.
static func bin_refused_hint(patch: Node3D, bin_pos: Vector3) -> void:
	var comp: Compartment = patch.get("compartment") if patch else null
	if comp == null or comp.is_empty() or dump_allowed():
		return
	var d: Vector3 = patch.global_position - bin_pos
	d -= bin_pos.normalized() * d.dot(bin_pos.normalized())
	var now: int = Time.get_ticks_msec()
	if d.length() > BIN_RADIUS or now - _hint_t < 5000:
		return
	_hint_t = now
	Audio.play("buzz", 1.2, -12.0)
	Vfx.float_text(patch.global_position + OrbitUp.up(patch.global_position) * 1.9, TranslationServer.translate("The bin only takes bales now. Press [%s] to make one for the scale.") % Settings.bale_prompt(), Color(1.0, 0.85, 0.5), 0.45, 0.8)


## Per-frame check from the depot (and anything else Lumi can empty into): dumps when Lumi is
## within `radius` of `pos` with junk in his chest and dumping is allowed.
static func try_dump(patch: Node3D, pos: Vector3, radius: float, into: Object = null, mouth: Vector3 = Vector3.INF) -> float:
	if patch == null or not dump_allowed():
		return 0.0
	var d: Vector3 = patch.global_position - pos
	if JunkCube.planet_radius > 0.0:  # [orbit] round planet: drop the local-up part
		d -= pos.normalized() * d.dot(pos.normalized())
	else:
		d.y = 0.0
	if d.length() > radius:
		return 0.0
	# The approach radius is measured from the scale or bin body. The load lands in the chute.
	return dump_compartment(patch, mouth if mouth.is_finite() else pos + OrbitUp.up(pos) * 0.8, into)


## The nearest trash bin node (camp's TrashBin, group "trash_bin") or null.
static func trash_bin(tree: SceneTree, near: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d: float = INF
	for n: Node in tree.get_nodes_in_group("trash_bin"):
		if n is Node3D and n.has_method("deposit"):
			var dd: float = (n as Node3D).global_position.distance_to(near)
			if dd < best_d:
				best_d = dd
				best = n
	return best


# --- Saves ---------------------------------------------------------------------------------

## Saves from before the slow start keep what they had: Baler, full Lift Strength, and enough
## Compartment Size / Scoop Speed levels to cover the lower base capacity and scoop rate.
static func migrate_save(d: Dictionary) -> Dictionary:
	var ups: Dictionary = d.get("upgrades", {})
	ups[UP_BALER] = maxi(1, int(ups.get(UP_BALER, 0)))
	ups[UP_LIFT] = maxi(2, int(ups.get(UP_LIFT, 0)))
	var grant: Dictionary = Economy.read_json("res://data/patch.json").get("old_save_grant", {})
	for id: String in grant:
		ups[id] = int(ups.get(id, 0)) + int(grant[id])
	d["upgrades"] = ups
	var flags: Dictionary = d.get("flags", {})
	flags["pace_migrated"] = true
	d["flags"] = flags
	return d


## Dev shortcuts that jump into the mid/late game (--hub-level, --future, late/cradle starts) grant
## the early unlocks too, so those runs can bale and lift as before.
static func grant_early_unlocks() -> void:
	GameState.upgrades[UP_BALER] = maxi(1, GameState.level_of(UP_BALER))
	GameState.upgrades[UP_LIFT] = maxi(2, GameState.level_of(UP_LIFT))


# --- Magnet Arm ----------------------------------------------------------------------------

## The pull list belongs to one arm. A new world can reuse piece numbers
## after travel, and a lock or scoop can change between two target scans.
class MagnetArm extends RefCounted:
	var _ids := PackedInt32Array()
	var _reacquire := 0.0
	var _field_id := 0

	func step(field: HexField, view: Object, origin: Vector3, radius: float, delta: float,
			limit: int, lift: int, velocity: Vector3 = Vector3.ZERO, boosting: bool = false, preferred: int = -1) -> void:
		if radius <= 0.0 or delta <= 0.0 or limit < 1:
			return
		_reacquire -= delta
		if _reacquire <= 0.0 or _field_id != field.get_instance_id():
			_field_id = field.get_instance_id()
			_reacquire = 0.35
			var nearest: Array = []
			for pid: int in field.pieces_within(origin, radius):
				if _loose(field,pid,lift):
					nearest.append([_rank(field, pid, origin, radius, preferred), pid])
			nearest.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])
			_ids.clear()
			for i in mini(limit,nearest.size()):
				_ids.append(nearest[i][1])
		var sphere := field as SphereField
		for i in mini(limit,_ids.size()):
			var pid := _ids[i]
			if not _loose(field,pid,lift):
				continue
			var at := field.piece_pos[pid]
			var toward := origin - at
			if toward.length_squared() > radius*radius:
				continue
			var normal := at.normalized() if sphere else Vector3.UP
			toward = toward.slide(normal)
			var dist := toward.length()
			# The scoop reaches only 0.30 m behind its mouth. A loose piece
			# settling farther back can occupy a pull slot indefinitely.
			if dist <= 0.25:
				continue
			# Faster treads can outrun the arm even while scooping. Give
			# trailing pieces room to catch up during an ordinary sweep.
			# A travel boost keeps the normal pull speed.
			var receding_speed := maxf(0.0, velocity.dot(toward) / dist)
			var pull_limit := 2.2 if boosting else maxf(2.2, receding_speed * 1.5)
			var amount := minf(clampf(dist * 1.6 + receding_speed, 0.4, pull_limit) * delta, dist - 0.20)
			var dest := at + toward * (amount / dist)
			if sphere:
				dest = dest.normalized() * at.length()
				# Moving scrap never transfers its cleanup credit to a new
				# block. Keep it inside its own border, or let it return.
				var owner := field.piece_hex[pid]
				if sphere.hex_at_exact(dest) != owner:
					if sphere.hex_at_exact(at) == owner or (dest - at).dot(sphere.grid.centers[owner]) <= 0.0:
						continue
			view.call("move_piece",pid,dest)

	# Candidates have already passed the range and loose-piece filters.
	# A negative score puts marked pieces first, still nearest first within each group.
	static func _rank(field: HexField, pid: int, origin: Vector3, radius: float, preferred: int) -> float:
		var distance := origin.distance_squared_to(field.piece_pos[pid])
		if preferred >= 0 and field.piece_hex[pid] == preferred:
			return distance - radius * radius - 1.0
		return distance

	static func nearest_loose(field: HexField, origin: Vector3, radius: float, lift: int, preferred: int = -1) -> int:
		var closest := -1
		var best := radius * radius
		for pid: int in field.pieces_within(origin, radius):
			if not _loose(field, pid, lift):
				continue
			var distance := _rank(field, pid, origin, radius, preferred)
			if distance <= best:
				closest = pid
				best = distance
		return closest

	static func _loose(field: HexField,pid: int,lift: int) -> bool:
		if pid < 0 or pid >= field.piece_alive.size() or field.piece_alive[pid] == 0:
			return false
		if pid < field.piece_embed.size() and field.piece_embed[pid] > 0.0:
			return false
		if field is SphereField and pid < field.piece_hex.size() and (field as SphereField).locked.has(field.piece_hex[pid]):
			return false
		return Pace.can_lift(field,pid,lift)


# --- Unlock flags (for flag-gated events, requests and goals) ------------------------------

## Mirrors the unlock upgrades into GameState.flags: has_baler, has_lift_medium, has_lift_large.
## data/events.json requires.flag and request templates' "requires" read these.
static func sync_flags() -> void:
	GameState.flags["has_baler"] = baler_unlocked()
	GameState.flags["has_lift_medium"] = lift_class() >= SIZE_MEDIUM
	GameState.flags["has_lift_large"] = lift_class() >= SIZE_LARGE
