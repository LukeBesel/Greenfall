class_name CoreCharge
extends Node
## Lumi's Bloom Core: the charge (0..1) its green-light core gets back from the life it grows.
## Fed by blooms (stats.plants_bloomed), this district's hex levels (plants/hex_levels.gd) and
## progress toward the Verdance Bloom milestone (systems/bloom.gd: Thriving hexes / districts /
## planet fraction). It never drops. 100% is exactly the Verdance Bloom, which plays the finale
## (story/bloom_finale.gd: the ark comes home). Milestone beats, each once:
##   25%  WREN's signal clears; a memory of the ark's garden deck (off-world flashback).
##   50%  Lumi's glow brightens for good (PatchModel.core_glow).
##   75%  That night the ark is seen as a moving star crossing the sky; afterwards it crosses
##        every night.
##  100%  The core is full (the Bloom finale).
## State: flags.core_charge (float, max so far), flags.core_beats (Array of reached milestones).
## Dev: --core-charge=0.6 sets the stored charge; --core-beat=25|50|75|100 plays that beat.

const START := 0.04
const BEATS: Array[int] = [25, 50, 75, 100]
const CHECK_S := 1.5
const WORK_GRACE_S := 24.0
## Weights: blooms, hex level points, Verdance Bloom progress (sum with START is 1.0).
const W_BLOOMS := 0.16
const BLOOMS_FULL := 40.0
const W_LEVELS := 0.2
const LEVELS_FULL := 300.0
const W_BLOOM := 0.6
const GLOW_DIM := 0.85
const GLOW_BRIGHT := 1.35

var world: Node
## Shown charge (eases toward the stored value).
var shown: float = START

var _t: float = 0.0
var _pending: Array[int] = []
var _busy: bool = false
var _work_wait := 0.0
var _star: Node3D


# --- Pure helpers (tests) ----------------------------------------------------------------

## Charge from the inputs. bloom_progress = 0..1 toward the Verdance Bloom. Never reaches 1.0
## until that milestone is actually done, so the finale and "core full" stay the same moment.
static func compute(blooms: float, level_points: float, bloom_progress_: float, bloom_done: bool) -> float:
	if bloom_done:
		return 1.0
	var c: float = START + W_BLOOMS * clampf(blooms / BLOOMS_FULL, 0.0, 1.0) \
		+ W_LEVELS * clampf(level_points / LEVELS_FULL, 0.0, 1.0) + W_BLOOM * clampf(bloom_progress_, 0.0, 1.0)
	return minf(c, 0.99)


## Smooth progress toward the Verdance Bloom from a Bloom.measure() dict (the milestone's own
## conditions, plus Thriving hexes as a stand-in for whole districts so it moves steadily).
static func bloom_progress(m: Dictionary) -> float:
	var ms: Dictionary = {}
	for x: Dictionary in Bloom.milestones():
		if str(x.get("id", "")) == "verdance_bloom":
			ms = x
	var p: float = Bloom.progress(ms, m) if not ms.is_empty() else 0.0
	var per_district: float = float(Bloom.cfg().get("thriving_district_ratio", 0.6)) * float(Bloom.cfg().get("default_land_hexes", 230))
	var need: float = 3.0 * per_district
	p = maxf(p, float(m.get("campaign", 0.0)))  # [beat] steps along the Cradle path
	return clampf(maxf(p, float(m.get("thriving_hexes", 0)) / maxf(need, 1.0)), 0.0, 1.0)


## [beat] 0..1 along the critical path to the Cradle: bases at level 5 (2 open the Dust Flats),
## each of the three frontiers visited, its base levelled and half its land Growing, then the
## Cradle Returns visited, its pad clean and the district Growing. Reaches ~0.72 on arriving at
## the Cradle (the 75% beat) and 1.0 only when the Cradle is complete (also the Verdance Bloom).
static func campaign_progress(frontier_hubs: Dictionary) -> float:
	var p: float = 0.03 * mini(Frontiers.bases_at_level(5), 2)
	for fid: String in ["dust_flats", "frozen_port", "sunken_city"]:
		if not frontier_hubs.has(fid) or not GameState.flags.get("frontier_seen_" + fid, false):
			continue
		var hi: int = int(frontier_hubs[fid])
		p += 0.08
		p += 0.08 * clampf((Frontiers.base_level(hi) - 1) / 4.0, 0.0, 1.0)
		p += 0.06 * clampf(Frontiers.growing_frac(hi) / 0.5, 0.0, 1.0)
	if frontier_hubs.has("cradle_returns") and GameState.flags.get("frontier_seen_cradle_returns", false):
		p += 0.1
		if GameState.flags.get("cradle_pad_clean", false):
			p += 0.08
		p += 0.14 * clampf(Frontiers.growing_frac(int(frontier_hubs["cradle_returns"])) / 0.7, 0.0, 1.0)
	if GameState.flags.get("cradle_returned", false):
		return 1.0
	return clampf(p, 0.0, 0.98)


static func stored() -> float:
	return float(GameState.flags.get("core_charge", START))


static func beats_done() -> Array:
	var v: Variant = GameState.flags.get("core_beats")
	if not (v is Array):
		v = []
		GameState.flags["core_beats"] = v
	# Saves come back from JSON as floats: keep whole numbers.
	var arr: Array = v
	for i: int in arr.size():
		if arr[i] is float:
			arr[i] = int(arr[i])
	return arr


## Raises the stored charge (never lowers it). Returns milestones newly crossed (in order).
static func store(c: float) -> Array[int]:
	var old: float = stored()
	# [pace2] On Verdance the core can't pass what the tech found so far allows (data/homeward.json
	# needs_tech): the Dust Flats, Sunken City, Frozen Port and the Cradle wait for return trips.
	var cap: float = Homeward.cap_for(0) if Homeward.current_planet() == 0 else 1.0
	var now: float = maxf(old, minf(clampf(c, 0.0, 1.0), cap))
	GameState.flags["core_charge"] = now
	var out: Array[int] = []
	for b: int in BEATS:
		if now * 100.0 >= float(b) - 0.001 and not (b in beats_done()):
			beats_done().append(b)
			out.append(b)
	return out


## [qa] Beats reached but not yet played through (flags.core_beats_played): a beat crossed while
## a screen was up, or a film cut short by a quit, used to be lost for good (store() marks it
## reached at once). Saves from before this count every reached beat as played.
static func owed() -> Array[int]:
	if not (GameState.flags.get("core_beats_played") is Array):
		GameState.flags["core_beats_played"] = beats_done().duplicate()
	var played: Array = GameState.flags["core_beats_played"]
	var out: Array[int] = []
	for b: Variant in beats_done():
		if not (int(b) in played) and not (float(b) in played):
			out.append(int(b))
	return out


static func mark_played(beat: int) -> void:
	owed()  # makes the list
	var played: Array = GameState.flags["core_beats_played"]
	if not (beat in played) and not (float(beat) in played):
		played.append(beat)


## GF-040: the 25% memory (the garden deck) can be watched again from the Codex once it has
## played. Only the film runs: no toast, no flag, no beat marked, so a rewatch changes nothing.
static func memory_seen() -> bool:
	var played: Variant = GameState.flags.get("core_beats_played", [])
	return played is Array and (25 in (played as Array) or 25.0 in (played as Array))


func can_replay_memory() -> bool:
	return memory_seen() and not _busy and _quiet()


func replay_memory() -> void:
	if not can_replay_memory():
		return
	_busy = true
	print("[core] rewatch 25%")
	await _beat_memory()
	_busy = false


## Lumi's core glow for the saved state: a little dim until the 50% beat, bright after.
static func glow_for_flags() -> float:
	return GLOW_BRIGHT if (50 in beats_done()) else GLOW_DIM


# --- Live node ---------------------------------------------------------------------------

func _ready() -> void:
	if DevHooks.has("core-charge"):
		GameState.flags["core_charge"] = clampf(DevHooks.get_f("core-charge", START), 0.0, 1.0)
	if not GameState.flags.has("core_charge"):
		GameState.flags["core_charge"] = START
	shown = stored()
	_queue_beats(owed())  # [qa] reached before, not played through (a quit mid-film): plays again
	_glow_model.call_deferred()
	if GameState.flags.get("bloom_finale_seen", false) and world:
		_park_ark.call_deferred()
	if DevHooks.has("core-beat"):
		var b: int = int(DevHooks.get_f("core-beat", 25.0))
		_busy = true  # hold the regular queue so the requested beat plays first
		get_tree().create_timer(DevHooks.get_f("core-beat-delay", 3.0)).timeout.connect(func() -> void:
			_busy = false
			_play(b))


## Deferred from _ready as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _park_ark() -> void:
	var at := Vector3(0, 0, 3)
	var cp: Variant = GameState.flags.get("cradle_park")  # [end] where the finale left it (over the home base)
	if cp is Array and (cp as Array).size() == 3:
		at = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	BloomFinale.park_ark(world, at)


## Deferred from _ready as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _glow_model() -> void:
	var model: PatchModel = _model()
	if model:
		model.core_glow = glow_for_flags()


func _model() -> PatchModel:
	if world == null or world.get("patch") == null:
		return null
	return world.patch.get("model") as PatchModel


func measure() -> float:
	var blooms: float = float(GameState.stats.get("plants_bloomed", 0.0))
	var levels: float = 0.0
	if world and world.get("hex_levels") != null:
		var hl: HexLevels = world.hex_levels
		for id: int in hl.levels:
			levels += float(hl.levels[id])
	var bl: Node = world.get_node_or_null("Bloom") if world else null
	var m: Dictionary = (bl as Bloom).measure_now() if bl is Bloom else {}
	return compute(blooms, levels, bloom_progress(m), Bloom.is_done("verdance_bloom"))


## Charge and light belong to each planet. The garden memory and the
## first sight of the Cradle tell Verdance's story. Retire only this
## world's copy, including any old film that was pending at departure.
func _queue_beats(beats: Array[int]) -> void:
	for beat: int in beats:
		if beat in [25, 75] and Homeward.current_planet() != 0:
			mark_played(beat)
		else:
			_pending.append(beat)


func _process(delta: float) -> void:
	shown = lerpf(shown, stored(), clampf(delta * 2.0, 0.0, 1.0))
	_update_star()
	_t += delta
	if _t < CHECK_S or world == null:
		return
	_t = 0.0
	_queue_beats(store(measure()))
	if not _pending.is_empty() and not _busy and _quiet():
		if _pending[0] in [25, 75] and not _can_film(world.get("patch") as Patch):
			_work_wait += CHECK_S
			return
		_work_wait = 0.0
		_play(_pending.pop_front())


## Never take the camera on the deck or in the middle of a bale press.
## Give Lumi time to unload or finish a scoop and let the radio finish.
## A long haul or an automatic collector mustn't postpone a memory forever.
func _can_film(player: Patch) -> bool:
	if player != null and (player._cubing > 0.0 or Bellford.deck_at(player.global_position)):
		return false
	if _work_wait >= WORK_GRACE_S:
		return true
	if player != null and (not player.carried.is_empty() or player.compartment.pending > 0.0):
		return false
	return not is_instance_valid(Subtitles.current) or not Subtitles.current.is_busy()


## Nothing else owns the screen right now.
func _quiet() -> bool:
	if world.has_method("any_modal_open") and world.any_modal_open():
		return false
	# The map (M) and the rocket's list don't pause: a beat's film under them lost the controls'
	# hand-back both ways (tests/test_core_beat_overlay.gd).
	var orb: Variant = world.get("orbit")
	if orb is SliceOrbit and (orb as SliceOrbit).overlay_open():
		return false
	if bool(world.get("launching")):
		return false
	# Not during a rocket flight between bases: a beat's film took the camera with Lumi in the air,
	# and he landed with his controls still held (all-bases walk, Stack Works -> Crane Court).
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ != null and os_.hop != null and os_.hop.flying:
		return false
	if os_ != null and os_.purpose != null and os_.purpose.title_node() != null:
		return false  # nor over a base's arrival title: the film hid the HUD and the name was never seen
	var intro: Variant = world.get("intro")
	if intro is Intro and (intro as Intro).busy():
		return false
	var fs: Variant = world.get("first_seed")
	if fs is FirstSeed and bool((fs as FirstSeed).get("_active")):
		return false
	return not BloomFinale.playing and not CradleAnswers.playing and not Homecoming.playing  # [home]


func _play(beat: int) -> void:
	if _busy:
		return
	_busy = true
	print("[core] beat %d%%" % beat)
	match beat:
		25:
			# The film already names the milestone. Signal clarity belongs to the tower tiers (GF-034), so the toast does not mention WREN.
			var skipped := await _beat_memory()
			if skipped or not Settings.subtitles_enabled:
				EventBus.toast.emit(tr("Bloom Core 25%. Lumi's core is a quarter full of green light."), "story")
		50:
			await _beat_glow()
		75:
			await _beat_ark_star()
		100:
			EventBus.toast.emit(tr("Bloom Core 100%. Lumi's core is full of green light."), "story")
			var bl: Node = world.get_node_or_null("Bloom")
			if DevHooks.get_f("core-beat", 0.0) == 100.0 and bl is Bloom:
				(bl as Bloom).play_finale(true)
	mark_played(beat)  # [qa] only once it has played through (or was skipped)
	_busy = false


# --- 25%: the signal clears, a memory of the garden deck ---------------------------------

func _beat_memory() -> bool:
	var c := Cine.new()
	c.world = world
	world.add_child(c)
	c.begin()
	var p: Vector3 = (world.patch as Node3D).global_position
	var model: PatchModel = _model()
	var up: Vector3 = WorldUp.at(world, p)  # [orbE] local up on a round planet
	var front: Vector3 = -(world.patch as Node3D).global_transform.basis.z
	front -= up * front.dot(up)
	front = front.normalized() if front.length() > 0.1 else WorldUp.flat(world, p, Vector3.FORWARD)
	var side: Vector3 = front.cross(up).normalized()
	c.cam.global_transform = Transform3D(Basis(), p + front * 2.6 + side * 0.9 + up * 1.2).looking_at(p + up * 0.8, up)
	if model:
		model.flash()
		model.set_happy(1.0)
	Audio.film_cue("chime", 1.2, -8.0)
	c.caption(tr("Bloom Core  25%"))
	c.wren(tr("There. Your core is a quarter full, Lumi. I can see your glow from up here."), 1)  # GF-034: clarity belongs to the tower tiers, not the core
	if await c.hold(4.6):
		await c.end()
		return true
	c.fade_to(1.0, 0.6)
	if await c.hold(0.7):
		await c.end()
		return true
	var st: SpaceStage = c.open_stage()
	st.show_set("garden")
	c.memory_tint(true)
	var g: Vector3 = SpaceStage.GARDEN_AT
	var lumi: PatchModel = st.lumi
	lumi.reparent(st.root_of("garden"), false)
	lumi.position = Vector3(0.6, 0.15, 1.2)
	lumi.rotation.y = 0.6
	lumi.set_happy(1.0)
	st.env.adjustment_saturation = 0.8
	st.shot(g + Vector3(5.5, 2.4, 7.5), g + Vector3(0.3, 1.0, 1.0), g + Vector3(3.2, 1.6, 4.6), g + Vector3(0.4, 0.9, 1.0), 11.0, 44.0, 40.0)
	c.fade_to(0.0, 1.2)
	c.caption(tr("A memory  ·  the garden deck of the Cradle"))
	var t: float = 0.0
	var said: int = 0
	while t < 10.5 and not c.skipped:
		if get_tree().paused:  # [beat] the pause menu holds the scene
			await get_tree().process_frame
			continue
		t += get_process_delta_time()
		lumi.beam_at(g + Vector3(0.1 + sin(t * 0.8) * 0.3, 0.1, 0.3))
		if t > 1.0 and said == 0:
			said = 1
			c.wren(tr("Remember the garden deck? You checked every bed twice, just to be sure."), 2)
		if t > 5.8 and said == 1:
			said = 2
			c.wren(tr("Every patch you clean down there turns into a bed like these. You're not lost, Lumi. You're bringing it back."), 2)
		await get_tree().process_frame
	lumi.beam_at(null)
	await c.end()
	return c.skipped


# --- 50%: the glow comes back -------------------------------------------------------------

func _beat_glow() -> void:
	var model: PatchModel = _model()
	var p: Vector3 = (world.patch as Node3D).global_position
	if model:
		var tw := model.create_tween()
		tw.tween_property(model, "core_glow", 2.4, 0.5)
		tw.tween_property(model, "core_glow", GLOW_BRIGHT, 1.6)
		model.flash()
		model.set_happy(1.0)
	var gu: Vector3 = WorldUp.at(world, p)  # [orbB] local up on a round planet
	Vfx.burst("big_sparkle", p + gu * 1.0, Color(0.5, 1.0, 0.85), 1.2)
	Vfx.burst("sparkle", p + gu * 0.6, Color(0.7, 1.0, 0.6), 1.0)
	Audio.play("fanfare", 1.3, -10.0)
	if Homeward.current_planet() == 0:
		EventBus.toast.emit(tr("Bloom Core 50%: Lumi's glow is back, brighter than it has been in years."), "story")
		if world.get("wren") != null:
			world.wren.line_started.emit(tr("Half charged. You are glowing, Lumi."), 2)
	await get_tree().create_timer(2.0).timeout


# --- 75%: the ark crosses the night sky ---------------------------------------------------

func _beat_ark_star() -> void:
	var c := Cine.new()
	c.world = world
	world.add_child(c)
	c.begin()
	c.fade_to(1.0, 0.8)
	if await c.hold(0.9):
		await c.end()
		return
	var sd: SkyDirector = world.get("sky_director") as SkyDirector
	var tod: float = sd.time_of_day if sd else 0.0
	var froze: bool = sd.frozen if sd else false
	if sd:
		sd.frozen = true
		sd.time_of_day = 0.02
	var patch: Node3D = world.patch
	var p: Vector3 = patch.global_position
	var model: PatchModel = _model()
	# Low behind Lumi, looking up past it at the sky.
	var up: Vector3 = WorldUp.at(world, p)  # [orbE] local up on a round planet
	var fwd: Vector3 = -patch.global_transform.basis.z
	fwd -= up * fwd.dot(up)
	fwd = fwd.normalized() if fwd.length() > 0.1 else WorldUp.flat(world, p, Vector3.FORWARD)
	var right: Vector3 = fwd.cross(up).normalized()
	var cam_pos: Vector3 = p - fwd * 3.2 + up * 0.55 + right * 0.8
	var look: Vector3 = p + fwd * 20.0 + up * 13.0
	c.cam.global_transform = Transform3D(Basis(), cam_pos).looking_at(look, up)
	c.cam.fov = 58.0
	c.caption(tr("That night..."))
	c.fade_to(0.0, 1.4)
	var star: Node3D = _build_star(4.0)
	world.add_child(star)
	var basis: Basis = c.cam.global_transform.basis
	var f: Vector3 = -basis.z
	var r: Vector3 = basis.x
	var u: Vector3 = basis.y
	var t: float = 0.0
	var dur: float = 14.0
	var said: int = 0
	while t < dur and not c.skipped:
		if get_tree().paused:  # [beat] the pause menu holds the scene
			await get_tree().process_frame
			continue
		t += get_process_delta_time()
		var k: float = clampf((t - 1.5) / (dur - 2.0), 0.0, 1.0)
		var dir: Vector3 = (f + r * lerpf(-0.75, 0.75, k) + u * (0.18 + 0.12 * sin(k * PI))).normalized()
		star.global_position = c.cam.global_position + dir * 420.0
		if model:
			model.look_toward(p + dir * 30.0)
		if t > 2.5 and said == 0:
			said = 1
			c.caption("")
			c.wren(tr("Lumi, look up. That light. West to east, steady, not twinkling."), 2)
			if model:
				model.set_happy(1.0)
		if t > 7.0 and said == 1:
			said = 2
			c.wren(tr("That's the Cradle. I can see your lamp from here. Can you see mine?"), 2)
			Audio.film_cue("chime", 0.9, -10.0)
		await get_tree().process_frame
	await c.end()
	star.queue_free()
	if sd:
		sd.time_of_day = tod
		sd.frozen = froze
	if model:
		model.look_toward(null)
	EventBus.toast.emit(tr("Bloom Core 75%. Look for the Cradle crossing the night sky."), "story")


## The ark seen from the ground: a bright steady point with a soft halo (no fog on it).
static func _build_star(size: float = 3.0) -> Node3D:
	var n := Node3D.new()
	n.name = "ArkStar"
	var core := MeshInstance3D.new()
	core.mesh = ProcMesh.sphere(0.45 * size, 10, 6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 1.0, 1.0)
	m.disable_fog = true
	core.material_override = m
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(core)
	var halo := Sprite3D.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.6, 1.0, 0.95, 0.9))
	grad.set_color(1, Color(0.3, 0.9, 1.0, 0.0))
	g.gradient = grad
	g.width = 64
	g.height = 64
	halo.texture = g
	halo.pixel_size = 0.12 * size
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded = false
	halo.transparent = true
	halo.no_depth_test = false
	halo.modulate = Color(1, 1, 1, 0.85)
	n.add_child(halo)
	return n


## After the 75% beat the ark crosses the sky every night, west to east.
func _update_star() -> void:
	if not (75 in beats_done()) or world == null:
		if _star:
			_star.visible = false
		return
	var sd: SkyDirector = world.get("sky_director") as SkyDirector
	var cam: Camera3D = get_viewport().get_camera_3d()
	if sd == null or cam == null or _busy:
		if _star:
			_star.visible = false
		return
	# Night runs from 0.8 through midnight to 0.2.
	var n: float = fmod(sd.time_of_day + 0.2, 1.0) / 0.4
	if n > 1.0:
		if _star:
			_star.visible = false
		return
	if _star == null:
		_star = _build_star(2.4)
		world.add_child(_star)
	_star.visible = true
	var a: float = lerpf(PI, 0.0, n)
	var e: float = deg_to_rad(25.0 + 40.0 * sin(n * PI))
	_star.global_position = cam.global_position + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e) * 0.4 - 0.3).normalized() * 420.0
