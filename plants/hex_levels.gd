class_name HexLevels
extends Node
## A level for every non-hub land hex: 0 Junk -> 1 Clean -> 2 Planted -> 3 Growing ->
## 4 Sustained (kept watered while growing) -> 5 Thriving (in bloom, sustained, wildlife).
## Levels never drop. Each level-up pays a reward, adds a small permanent bonus (faster growth,
## more seeds) and gets a little moment. Thresholds and rewards: data/hex_levels.json.
## Sustain is measured from the garden: every sample_s the share of planted slots with water > 0
## goes into a per-hex ring covering sustain_window_s; Sustained needs its mean >= sustain_ratio.

const LEVEL_COLORS: Array[Color] = [Color(0.6, 0.55, 0.5), Color(0.9, 0.9, 0.87), Color(0.78, 0.66, 0.45),
	Color(0.62, 0.86, 0.66), Color(0.45, 0.8, 1.0), Color(1.0, 0.78, 0.3)]
const MAX_LEVEL: int = 5

var world: Node
var cfg: Dictionary
var levels: Dictionary = {}  # hex id -> int level (tracked land hexes only)
var _window: int = 180
var _ring: Dictionary = {}  # hex id -> PackedByteArray of samples (0..100 % watered)
var _ring_i: Dictionary = {}  # hex id -> next write index
var _ring_n: Dictionary = {}  # hex id -> samples filled
var _ring_sum: Dictionary = {}  # hex id -> sum of samples in the ring
var _bonus: Dictionary = {}
var _tick: float = 0.0
var _data_acc: float = 0.0  # [beat]
var _stipend_acc: float = 0.0
## False in unit tests / catch-up: level-ups pay out and count but skip vfx/audio/toasts.
var celebrate: bool = true


## [orbB] Sparse (the globe): only cells that were cleaned are tracked (a 164k-cell globe would
## be sampled every second otherwise); untracked land cells read level 0. Saved in GameState.orbit.
var sparse: bool = false


func setup() -> void:
	cfg = Economy.read_json("res://data/hex_levels.json")
	_window = maxi(1, int(round(th("sustain_window_s", 180.0) / float(cfg.get("sample_s", 1.0)))))
	var field: HexField = world.field
	if sparse:  # [orbB]
		EventBus.hex_cleaned.connect(_on_cleaned_sparse)
	else:
		for id: int in field.hex_count():
			if field.hex_hub[id] == 0 and not field.is_water(id):
				levels[id] = 0
	_load()
	_recalc_bonus()
	add_to_group("persist")


## A level rule's number: while the ground greens by itself, data's "auto_<key>" where it has one
## (the pace of the self-greening levels, docs in data/hex_levels.json auto_doc), else <key>.
func th(key: String, def: float) -> float:
	if AutoGrow.on() and cfg.has("auto_" + key):
		return float(cfg["auto_" + key])
	return float(cfg.get(key, def))


func level_of(hid: int) -> int:
	if sparse and not levels.has(hid):  # [orbB]
		var f: HexField = world.field
		return 0 if hid >= 0 and hid < f.hex_count() and f.hex_hub[hid] == 0 and not f.is_water(hid) else -1
	return int(levels.get(hid, -1))


func _on_cleaned_sparse(hid: int, _c: Vector3, _b: BigNum) -> void:
	track(hid)


## [orbB] Sparse mode: start tracking a cell (once it is clean).
func track(hid: int) -> void:
	if is_instance_valid(world) and not levels.has(hid) and world.field.hex_hub[hid] == 0 and not world.field.is_water(hid):
		levels[hid] = 0


## Garden sows only tracked land. Start at Clean so landing and the first sample cannot
## both pay for the same work, even when the game is saved again before that sample.
func track_away(cleaned_land: PackedInt32Array) -> void:
	var field: SphereField = world.field as SphereField
	for hid: int in cleaned_land:
		if field.is_clean(hid) and level_of(hid) == 0:
			levels[hid] = 1
			field.cells.set_level(hid, 1)


func level_def(l: int) -> Dictionary:
	var arr: Array = cfg.get("auto_levels" if AutoGrow.on() and cfg.has("auto_levels") else "levels", [])  # [v13goals]
	return arr[l] if l >= 0 and l < arr.size() else {}


func level_name(l: int) -> String:
	return tr(str(level_def(l).get("name", "Lv %d" % l)))


func count_at_least(l: int) -> int:
	var n: int = 0
	for id: int in levels:
		if int(levels[id]) >= l:
			n += 1
	return n


## Summed permanent bonus over all hexes (e.g. "grow_pct", "seed_pct"), capped by data.
func bonus(key: String) -> float:
	return float(_bonus.get(key, 0.0))


## Share of the sustain window filled with well-watered samples, 0..1 (for HUD hints).
func sustain_progress(hid: int) -> float:
	if not _ring_n.has(hid):
		return 0.0
	return clampf(float(_ring_n[hid]) / _window, 0.0, 1.0)


## Mean watered % over the samples in the ring so far (0..1).
func watered_ratio(hid: int) -> float:
	var n: int = int(_ring_n.get(hid, 0))
	return float(_ring_sum.get(hid, 0)) / (100.0 * n) if n > 0 else 0.0


func sustained_now(hid: int) -> bool:
	return int(_ring_n.get(hid, 0)) >= _window and watered_ratio(hid) >= float(cfg.get("sustain_ratio", 0.9))


## Short HUD readout for the hex Patch is looking at.
func describe(hid: int) -> String:
	var l: int = level_of(hid)
	if l < 0:
		return ""
	var s: String = tr("HEX  LV %d  %s") % [l, level_name(l).to_upper()]
	if AutoGrow.on():  # [v13goals] nothing to water: only what comes next
		if l < MAX_LEVEL:
			s += tr("      next: %s") % tr(str(level_def(l).get("hint", "")))
		return s
	if l == 3 or (l == 4 and not sustained_now(hid)):
		if _ring_n.has(hid) and watered_ratio(hid) >= float(cfg.get("sustain_ratio", 0.9)):
			s += tr("      SUSTAIN  %d%%") % int(sustain_progress(hid) * 100.0)
		elif _ring_n.has(hid):
			s += tr("      THIRSTY")
	if l < MAX_LEVEL:
		s += tr("      next: %s") % tr(str(level_def(l).get("hint", "")))
	return s


# --- Evaluation ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if Loader.active:  # no stipend or level pay behind a loading screen
		return
	step(delta)


## Advance the sampler by dt seconds; evaluates levels once per sample.
func step(dt: float) -> void:
	_tick += dt
	var ss: float = float(cfg.get("sample_s", 1.0))
	while _tick >= ss:
		_tick -= ss
		_sample_all()


## A finished hex has nothing left to sample: its level cannot rise, its water history is 100 % all
## through and its plants stand. It rests, and only its place in the history moves on (_cursor).
## A finished planet has 8,000 to 18,000 of them with 400,000 and more plants, and looking at every
## plant once a second was one long frame a second. Garden.touched wakes a hex whose plants changed.
var _rest: Dictionary = {}  # hex id -> _samples when it went to rest
var _samples: int = 0
var _live: Array = []  # the tracked hexes that do not rest, in the order of `levels`
var _live_of: int = -1  # levels.size() when _live was made, -1: make it again
var _counts: Dictionary = {}  # hex id -> _measure(), until its plants change


func _wake(hid: int) -> void:
	if not _rest.has(hid):
		return
	if _ring_i.has(hid):
		_ring_i[hid] = _cursor(hid)
	_rest.erase(hid)
	_live_of = -1


## The hex's next write index in its water history.
func _cursor(hid: int) -> int:
	var i := int(_ring_i[hid])
	return (i + _samples - int(_rest[hid])) % _window if _rest.has(hid) else i


## Nothing the next samples could change, while its plants stay as they are.
func _finished(hid: int, m: Vector3i, g: Garden) -> bool:
	var l := int(levels[hid])
	if m.x == 0:  # a street: it goes no higher than one under its best neighbour
		return not _ring_n.has(hid) and (l >= MAX_LEVEL or (l == MAX_LEVEL - 1 and int(g._soil_counts.get(hid, -1)) == 0))
	return l >= MAX_LEVEL and m.y == m.x and int(_ring_n.get(hid, 0)) >= _window and int(_ring_sum[hid]) == 100 * _window


func _sample_all() -> void:
	_pay_stipend(float(cfg.get("sample_s", 1.0)))
	var g: Garden = world.get("garden") as Garden
	var settled: bool = g != null and sparse and g.sparse and AutoGrow.on()  # plants never dry out and every change is told
	if settled:
		for id: int in g.touched:
			_counts.erase(id)
			_wake(id)
		g.touched.clear()
	elif not _rest.is_empty() or not _counts.is_empty():
		_counts.clear()
		for id: int in _rest.keys():
			_wake(id)
	if _live_of != levels.size():
		_live_of = levels.size()
		_live = levels.keys() if _rest.is_empty() else levels.keys().filter(func(id: int) -> bool: return not _rest.has(id))
	_samples += 1
	var went := false  # some go to rest
	for id: int in _live:
		var m: Vector3i
		if settled and not g.touched.has(id) and _counts.has(id):
			m = _counts[id]
		else:
			m = _measure(id)
			if settled:
				_counts[id] = m
		# Clean ground that greens by itself is never thirsty, so the sustain window only counts
		# the time a hex has been Blooming: Lush comes sustain_window_s after Blooming, as its
		# own stage (it used to arrive in the same second: the window had filled while Grassy).
		if m.x > 0 and (not AutoGrow.on() or int(levels[id]) >= 3):
			_push(id, int(round(100.0 * float(m.y) / float(m.x))))
		elif _ring_n.has(id):
			_clear_ring(id)
		# Keep the real water history for mature blocks, too. Only the
		# promotion check can stop once a block reaches its final level.
		if settled and _finished(id, m, g):
			_rest[id] = _samples
			went = true
			continue
		if int(levels[id]) >= MAX_LEVEL:
			continue
		var target: int = _target_level(id, m)
		if target > int(levels[id]):
			_level_up(id, int(levels[id]), target)
	if went and _live_of >= 0:
		_live = _live.filter(func(id: int) -> bool: return not _rest.has(id))


## Garden stipend: Sustained and Thriving hexes pay a small steady trickle of cubes (bonus key
## "cubes_per_min", summed over hexes and capped like the other bonuses). It keeps a district whose
## junk is all gone moving toward the next base level instead of stalling.
func _pay_stipend(dt: float) -> void:
	# [beat] Thriving hexes also log wildlife notes, so research never stalls for good in a district
	# whose junk is gone. [money] They pay a small cube trickle (research costs cubes now).
	var data_min: float = bonus("wildlife_cubes_per_min")
	if data_min > 0.0:
		_data_acc += data_min * dt / 60.0
		if _data_acc >= 1.0:
			var wd: float = floorf(_data_acc)
			_data_acc -= wd
			GameState.add_currency("cubes", BigNum.from_float(wd))
			GameState.inc_stat("wildlife_cubes", wd)
	var per_min: float = bonus("cubes_per_min")
	if per_min <= 0.0:
		return
	_stipend_acc += per_min * dt / 60.0
	if _stipend_acc >= 1.0:
		var whole: float = floorf(_stipend_acc)
		_stipend_acc -= whole
		GameState.add_currency("cubes", BigNum.from_float(whole))
		GameState.inc_stat("garden_stipend", whole)


## (planted, watered, bloomed) slot counts of a hex.
func _measure(hid: int) -> Vector3i:
	var g: Garden = world.get("garden") as Garden
	if g == null or not g.hex_slots.has(hid):
		return Vector3i.ZERO
	var planted: int = 0
	var watered: int = 0
	var bloomed: int = 0
	# Read this hex from the current arrays. Fetching each property for
	# every single slot is expensive across a whole restored globe.
	var species := g.slot_species
	var water := g.slot_water
	var stage := g.slot_stage
	for s: int in g.hex_slots[hid]:
		if species[s] < 0:
			continue
		planted += 1
		if water[s] > 0.0:
			watered += 1
		if stage[s] >= 4:
			bloomed += 1
	return Vector3i(planted, watered, bloomed)


## The level a hex qualifies for right now (ignores the never-drop rule).
func _target_level(hid: int, m: Vector3i) -> int:
	if not world.field.is_clean(hid):
		return 0
	var g: Garden = world.get("garden") as Garden
	if g == null or not g.hex_slots.has(hid):
		return 1
	var total: int = (g.hex_slots[hid] as PackedInt32Array).size()
	if AutoGrow.on():  # [v13goals] the soil that can grow; a hex with none (all street) follows its green neighbours
		total = g.soil_count(hid)
		if total == 0:
			return _paved_level(hid)
	if total == 0 or m.x < maxi(1, ceili(th("planted_min_frac", 0.25) * total)):
		return 1
	var life: float = float(g.hex_life.get(hid, 0.0))
	if life < th("growing_life", 0.35):
		return 2
	if not sustained_now(hid) or life < th("lush_life", 0.0):  # [regions] self-greening: Lush is its own step, not Blooming's twin
		return 3
	if m.z < m.x or life < th("thriving_life", 0.8):
		return 4
	return 5


## [v13goals] A clean hex with no soil at all (a street, a square): one level under its greenest
## clean neighbour, so the town round a green block comes up with it.
func _paved_level(hid: int) -> int:
	var best: int = 1
	var f: HexField = world.field
	if f is SphereField:
		for n: int in (f as SphereField).grid.neighbors(hid):
			if levels.has(n):
				best = maxi(best, int(levels[n]) - 1)
	return clampi(best, 1, MAX_LEVEL)


func _push(hid: int, v: int) -> void:
	_wake(hid)
	if not _ring.has(hid):
		var b := PackedByteArray()
		b.resize(_window)
		b.fill(0)
		_ring[hid] = b
		_ring_i[hid] = 0
		_ring_n[hid] = 0
		_ring_sum[hid] = 0
	var ring: PackedByteArray = _ring[hid]
	var i: int = _ring_i[hid]
	if int(_ring_n[hid]) >= _window:
		_ring_sum[hid] = int(_ring_sum[hid]) - ring[i]
	else:
		_ring_n[hid] = int(_ring_n[hid]) + 1
	# A steady supply still advances time without copying the buffer.
	if ring[i] != v:
		ring[i] = v
		_ring[hid] = ring
	_ring_sum[hid] = int(_ring_sum[hid]) + v
	_ring_i[hid] = (i + 1) % _window


## A waterer robot finished this hex: it comes to Blooming now if its plants are there, and `share`
## of the wait for Lush is over. Lush still needs the plants (lush_life). Levels past Clean pay nothing.
func tended(hid: int, share: float) -> void:
	if not levels.has(hid) or int(levels[hid]) >= 4:
		return
	if int(levels[hid]) < 3 and _target_level(hid, _measure(hid)) >= 3:
		_level_up(hid, int(levels[hid]), 3)
	if int(levels[hid]) == 3:
		for i: int in int(_window * share) - int(_ring_n.get(hid, 0)):
			_push(hid, 100)


func _clear_ring(hid: int) -> void:
	_wake(hid)
	_ring.erase(hid)
	_ring_i.erase(hid)
	_ring_n.erase(hid)
	_ring_sum.erase(hid)


func _level_up(hid: int, from: int, to: int) -> void:
	levels[hid] = to
	var reward: Dictionary = {}
	for l: int in range(from + 1, to + 1):
		var r: Dictionary = level_def(l).get("reward", {})
		for k: String in r:
			reward[k] = float(reward.get(k, 0.0)) + float(r[k])
		GameState.inc_stat("hex_lvl_%d" % l)
	for k: String in reward:
		if float(reward[k]) > 0.0:
			GameState.add_currency(k, BigNum.from_float(float(reward[k])))
	GameState.inc_stat("hex_level_ups", to - from)
	# A loaded crew can have thousands of newly clean blocks awaiting
	# this same sample. Keep the running total current for each event.
	_add_bonus(from, to)
	_cap_bonus()
	if celebrate and (not AutoGrow.on() or _near_lumi(hid)):  # [v13goals] it happens all over the planet by itself: only a moment where Lumi is
		_celebrate(hid, to, reward)
	EventBus.hex_level_changed.emit(hid, to)


const NEAR_M: float = 30.0
func _near_lumi(hid: int) -> bool:
	var pt: Variant = world.get("patch") if world else null
	return pt is Node3D and (pt as Node3D).is_inside_tree() and (pt as Node3D).global_position.distance_to(world.field.hex_center(hid)) < NEAR_M


static func reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for k: String in Currencies.IDS:  # [money]
		if float(reward.get(k, 0.0)) > 0.0:
			parts.append(L10nFmt.amount(k, float(reward[k]), true))  # [i18n2]
	return "  ".join(parts)


func _celebrate(hid: int, to: int, reward: Dictionary) -> void:
	var c: Vector3 = world.field.hex_center(hid)
	var col: Color = LEVEL_COLORS[clampi(to, 0, MAX_LEVEL)]
	var nm: String = level_name(to)
	var up: Vector3 = world.field.call("up_at", c) if world.field.has_method("up_at") else Vector3.UP  # [orbB] radial on the globe
	Vfx.burst("big_sparkle" if to >= 4 else "sparkle", c + up * 0.5, col, 1.0 if to >= 4 else 2.0)
	Vfx.ring(c, world.field.hex_size * 1.05, Color(col.r, col.g, col.b, 0.85), 0.9)
	Vfx.float_text(c + up * 2.0, tr("HEX LV %d  %s") % [to, nm.to_upper()], col, 1.3 if to < 4 else 1.7, 2.2)
	Audio.play_turn_at("sparkle" if to < 4 else "chime", c, 0.9 + 0.08 * to, -6.0 if to < 4 else -3.0, 16.0, 60.0, "chime")  # [sound] takes its turn with the stingers;  # [v9s] softer far off; [polish] silent past 60 m (a crew levels hexes all over the planet)
	if to == MAX_LEVEL and Fauna.bird_call_ok(0.0, "bird"):  # [polish] a crew finishing hexes played a trill each time, outside the birds' shared clock
		Audio.play_at("bird", c, 1.0, -12.0, 0.06, "", 16.0, 60.0)  # [v9s] was jitter 0: the same trill every time
	if not AutoGrow.on() or reward_text(reward) != "":  # [v13goals] a quiet level-up (the hex's own FX shows it)
		EventBus.toast.emit(tr("Hex Lv %d  %s.   %s") % [to, nm, reward_text(reward)], "reward")  # [v4calm] item 49: hex level-ups are reward chatter (the hex's own FX shows it)


func _recalc_bonus() -> void:
	_bonus = {}
	for id: int in levels:
		_add_bonus(0, int(levels[id]))
	_cap_bonus()


## Bonuses are permanent. Load includes every earned level, then each
## promotion contributes only the thresholds it crossed.
func _add_bonus(from: int, to: int) -> void:
	for l: int in range(from + 1, to + 1):
		var b: Dictionary = level_def(l).get("bonus", {})
		for k: String in b:
			_bonus[k] = float(_bonus.get(k, 0.0)) + float(b[k])


func _cap_bonus() -> void:
	var caps: Dictionary = cfg.get("auto_bonus_caps" if AutoGrow.on() and cfg.has("auto_bonus_caps") else "bonus_caps", {})  # [v13goals]
	for k: String in _bonus:
		if caps.has(k):
			_bonus[k] = minf(float(_bonus[k]), float(caps[k]))


# --- Persistence -----------------------------------------------------------------------

func persist_save() -> void:
	if sparse:  # [orbB] the globe saves it in GameState.orbit (scenes/slice_orbit.gd)
		return
	GameState.world["hex_levels"] = persist()


func persist() -> Dictionary:
	return encode.callv(persist_args(false))


## What encode() needs. `own`: copies that later samples on this thread cannot reach.
func persist_args(own: bool) -> Array:
	var all: Array = [world.field.hex_count(), levels, _ring, _ring_i, _ring_n, _rest, _samples, _window]
	return all.map(func(v: Variant) -> Variant: return (v as Dictionary).duplicate(true) if v is Dictionary else v) if own else all


## The saved form, from plain data only (the save thread runs it too, plants/hex_save_job.gd).
## A Thriving hex watered all through its window is written as ["", cursor, samples]: 560 characters
## a hex, 10 MB of a finished Anvil's save. A game from before this leaves such a history out, and
## the hex, at the top level already, simply fills a new one.
static func encode(count: int, p_levels: Dictionary, ring: Dictionary, ring_i: Dictionary, ring_n: Dictionary, rest: Dictionary, samples_now: int, window: int) -> Dictionary:
	var raw := PackedByteArray()
	raw.resize(count)
	raw.fill(0)
	for id: int in p_levels:
		raw[id] = int(p_levels[id])
	var rings: Dictionary = {}
	# Mature cells often have identical histories. Encode each distinct buffer
	# once for this save, keeping every cell's cursor and sample count independent.
	var encoded: Dictionary = {}
	for id: int in ring:
		var cursor := int(ring_i[id])
		if rest.has(id):
			cursor = (cursor + samples_now - int(rest[id])) % window
		var samples: PackedByteArray = ring[id]
		if raw[id] >= MAX_LEVEL and (rest.has(id) or (int(ring_n[id]) >= window and samples.count(100) == window)):
			rings[str(id)] = ["", cursor, int(ring_n[id])]
			continue
		if not encoded.has(samples):
			encoded[samples] = Marshalls.raw_to_base64(samples)
		rings[str(id)] = [encoded[samples], cursor, int(ring_n[id])]
	return {"levels": Marshalls.raw_to_base64(raw), "rings": rings, "window": window}


func _load() -> void:
	var d: Dictionary = GameState.world.get("hex_levels", {}) if not sparse else GameState.orbit.get("hex_levels", {})  # [orbB]
	if d.has(GardenSaveJob.MARK):  # an autosave still writing: take its levels back first
		SaveManager.finish_write()
		d = GameState.orbit.get("hex_levels", {})
	var raw: PackedByteArray = Marshalls.base64_to_raw(str(d.get("levels", ""))) if d.has("levels") else PackedByteArray()
	if sparse and raw.size() == world.field.hex_count():  # [orbB] cleaned cells come back tracked
		for id: int in raw.size():
			if raw[id] > 0:
				track(id)
		# A save between hex_cleaned and the next sample still has a zero
		# level byte. Only recorded, clean land qualifies for that first sample.
		var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
		var field := world.field as SphereField
		for key: Variant in paid:
			if not paid[key] or not str(key).is_valid_int():
				continue
			var id := int(str(key))
			if id >= 0 and id < raw.size() and raw[id] == 0 and world.field.is_clean(id):
				track(id)
				if field and field.cells.level[id] > 0:
					raw[id] = field.cells.level[id]  # never replay a level already recorded on the globe
	if raw.size() != world.field.hex_count():
		# Old save (or fresh field): catch up silently to what each hex already shows, no rewards.
		for id: int in levels:
			levels[id] = mini(_target_level(id, _measure(id)), 3)
		return
	for id: int in levels:
		levels[id] = clampi(int(raw[id]), 0, MAX_LEVEL)
	if int(d.get("window", 0)) != _window:
		return
	var rings: Dictionary = d.get("rings", {})
	for k: Variant in rings:
		var id: int = int(str(k))
		var e: Array = rings[k]
		var b := PackedByteArray()
		if str(e[0]) == "":  # watered all through (encode)
			b.resize(_window)
			b.fill(100)
		else:
			b = Marshalls.base64_to_raw(str(e[0]))
		if b.size() != _window or not levels.has(id):
			continue
		_ring[id] = b
		_ring_i[id] = int(e[1]) % _window
		_ring_n[id] = clampi(int(e[2]), 0, _window)
		var sum: int = 0
		for v: int in b:
			sum += v
		_ring_sum[id] = sum
