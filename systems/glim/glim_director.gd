class_name GlimDirector
extends Node
## [buddy] Wires Glim into a district (one call from scenes/slice.gd): keeps his body (GlimBot)
## beside Lumi once he's repaired, runs the hex
## scanner (GlimScan: tap glim_scan = F / LT; auto-pulse from the Auto-Scan track), the Tidy Tug
## magnet for tiny pieces, and opens the Glim panel (a page of Juno's button; ui/glim_panel.gd).
## Dev hooks:
##   --glim                 Glim is already found
##   --glim-tiers=light:2,scan:3,auto:1,magnet:1   set upgrade tiers (implies --glim)
##   --glim-look=shells:sunset,glows:ember,tops:beanie   wear a look (implies --glim, unlocks it)
##   --glim-scan[=S]        pulse the scanner S game seconds after start (default 3), then every 6 s
##   --glim-scan-hold       keep the pulse parked mid-sweep (screenshots on slow renderers)
##   --glim-open[=S]        open the Glim panel after S wall-clock seconds
##   --glim-cam[=dist]      close-up camera on Glim (screenshots)
##   --glim-groove[=BPM]    Glim bobs to an imaginary song (music visuals without a song)
##   --glim-repair[=S]      [v4calm] the Repair Glim build is bought S game seconds in (default 4)
##   (--glim-cam frames the broken Glim on the pod while he isn't repaired)

signal guide_spoke(text: String)

const GuideVoice := preload("res://systems/glim/glim_guide.gd")
const GuideLight := preload("res://systems/glim/glim_projection.gd")
## [v4calm] Owner item 43: Glim is a little helper bot who followed Lumi and clung to the pod in the
## fall. Until he's repaired (the workbench Build entry "Repair Glim", data/camp.json builds.glim)
## he hangs on the crashed pod, dark (STUCK_NAME, a broken GlimBot on the pod). Buying the repair
## sets flags.glim_repaired (the objective) and flags.glim_repair_pending; the moment itself plays
## once no menu is open: sparks, he flickers awake, a happy chirp, and he floats over
## to Lumi and follows from then on. He is no longer found in the junk or at dusk.
const STUCK_NAME: String = "GlimStuck"
const STUCK_GROUP: String = "glim_stuck"
## Pod-local: on the shell just right of the door (the door faces -Z), at chest height.
const STUCK_POS := Vector3(0.80, 1.22, -0.47)
const BUILD_ID: String = "glim"
const HatArt := preload("res://systems/glim/glim_hats.gd")

var world: Node
var bot: GlimBot
var scan: GlimScan
var panel: GlimPanel
var guide := GuideVoice.new()
var _cooldown: float = 0.0
var _auto_t: float = 0.0
var _hold: float = -1.0
var _mag_t: float = 0.0
var _dusk_checked: bool = false
var _dev_scan_t: float = -1.0
var _pieces: int = 0
var _music_t: float = 0.0
var _moment: bool = false  # [v4calm] the repair moment is playing
var _dev_repair_at: float = -1.0  # [v4calm] --glim-repair
var _steps: MeshInstance3D  # the trail of ask_way() before Juno is up


static func attach(slice: Node) -> GlimDirector:
	var d := GlimDirector.new()
	d.name = "GlimDirector"
	d.world = slice
	slice.add_child(d)
	d._setup()
	return d


static func of(slice: Node) -> GlimDirector:
	return slice.get_node_or_null("GlimDirector") as GlimDirector if slice else null


func _setup() -> void:
	Glim.st()  # normalise the saved state
	_dev_hooks()
	Glim.remember_designs()  # include the progress of saves from before wing designs
	scan = GlimScan.new()
	scan.name = "GlimScan"
	scan.field = world.get("field") as HexField
	scan.world = world
	scan.hold_for_shot = DevHooks.has("glim-scan-hold")
	world.add_child(scan)
	panel = GlimPanel.new()
	panel.name = "GlimPanel"
	panel.world = world
	panel.director = self
	world.add_child(panel)
	EventBus.junk_scooped.connect(_on_scooped)
	EventBus.hex_cleaned.connect(_on_cleaned)
	var goals := world.get("goals") as Goals
	if goals:
		goals.completed.connect(_on_goal)
	Glim.hat_events.changed.connect(refresh)
	Glim.hat_events.found_nearby.connect(_show_hat_find)
	YardBuilds.events.built.connect(_on_yard_built)  # [v4calm]
	if Glim.is_found():  # [v4calm] saves from before the repair build: he's already with Lumi
		GameState.flags["glim_repaired"] = true
		GameState.flags["glim_ready"] = true
		if not YardBuilds.built(BUILD_ID):
			YardBuilds.mark_built(BUILD_ID)
	EventBus.upgrade_bought.connect(func(id: String, _lv: int) -> void:
		if id.begins_with("glim_"):
			refresh())
	_register_cosmetics()
	if Glim.is_found():
		_spawn(false)
	if DevHooks.has("glim-scan"):
		_dev_scan_t = DevHooks.get_f("glim-scan", 3.0)
	if DevHooks.has("glim-open"):
		get_tree().create_timer(DevHooks.get_f("glim-open", 2.0), true, false, true).timeout.connect(func() -> void: panel.open_panel())
	if DevHooks.has("glim-cam"):
		_cam.call_deferred()
	if DevHooks.has("glim-repair"):  # [v4calm] wall clock, like --shot-delay
		_dev_repair_at = DevHooks.get_f("glim-repair", 4.0)


func _dev_hooks() -> void:
	if DevHooks.has("glim") or DevHooks.has("glim-tiers") or DevHooks.has("glim-look"):
		Glim.set_found(true)
	if DevHooks.has("glim-tiers"):
		for pair: String in DevHooks.get_s("glim-tiers", "").split(",", false):
			var kv: PackedStringArray = pair.split(":")
			if kv.size() == 2:
				(Glim.st()["tiers"] as Dictionary)[kv[0]] = clampi(int(kv[1]), 0, Glim.max_tier(kv[0]))
	if DevHooks.has("glim-look"):
		for pair: String in DevHooks.get_s("glim-look", "").split(",", false):
			var kv: PackedStringArray = pair.split(":")
			if kv.size() == 2 and not Glim.look(kv[0], kv[1]).is_empty():
				var key: String = Glim.key_of(kv[0], kv[1])
				if not (key in (Glim.st()["owned"] as Array)):
					(Glim.st()["owned"] as Array).append(key)
				Glim.st()[kv[0]] = kv[1]


## The Locker (ui/locker_panel.gd) lists CosmeticTargets: Glim registers his looks editor there.
## The editor finds the live director through the world it is given (the registry is static).
func _register_cosmetics() -> void:
	register_cosmetics()


## Static callables only: the registry is static and outlives this node (a lambda here would
## capture a freed director after a district change).
static func register_cosmetics() -> void:
	CosmeticTargets.register("glim", {
		"name": "Juno",
		"order": 20,
		"editor": GlimDirector.make_looks_editor,
		"unlocked": Glim.can_style,
		"hint": "Repair Juno at the workbench",  # l10n [v4calm]
	})


static func make_looks_editor(w: Node) -> Control:
	var ed := GlimPanel.GlimLooksEditor.new()
	ed.director = GlimDirector.of(w)
	return ed


func _spawn(reveal: bool) -> void:
	if bot:
		return
	var patch: Node3D = world.get("patch") as Node3D
	bot = GlimBot.new()
	bot.name = "Glim"
	world.add_child(bot)
	bot.target = patch
	bot.sky = world.get("sky_director")
	refresh()
	if patch:
		bot.snap_to_target()
		preload("res://systems/glim/glim_spill.gd").new().setup(self)
		GuideLight.new().setup(self)
	if reveal and patch and not Settings.reduced_motion:
		# Pops out of the junk just ahead of Lumi, then floats up to his shoulder.
		var from: Vector3 = patch.global_position + (patch.global_basis * Vector3(0, 0.3, -1.1))
		bot.global_position = from
		bot.scale = Vector3.ONE * 0.05
		var tw := bot.create_tween()
		tw.tween_property(bot, "scale", Vector3.ONE * 1.15, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(bot, "scale", Vector3.ONE, 0.2)
		Vfx.burst("big_sparkle", from, Color(0.5, 0.95, 1.0))
		Audio.play("chime", 1.4, -4.0)
		bot.scanning = 1.0


## Re-applies light, look and anything that follows the upgrade tiers.
func refresh() -> void:
	if bot:
		bot.set_light(Glim.value("light", "range", 6.0), Glim.value("light", "energy", 1.1))
		bot.apply_look()


## [v4calm] A broken Glim clinging to this pod (Intro.build_pod), unless he's already repaired.
static func cling_to(pod: Node3D) -> GlimBot:
	if pod == null or Glim.is_found():
		return null
	var g := GlimBot.new()
	g.name = STUCK_NAME
	g.broken = true
	g.add_to_group(STUCK_GROUP)
	pod.add_child(g)
	g.position = STUCK_POS
	var out := Vector3(STUCK_POS.x, 0.0, STUCK_POS.z).normalized()
	g.basis = Basis.looking_at(out, Vector3.UP)  # his face (-Z) out from the shell, his back on it
	return g


## The broken Glim on the crashed pod in this world (null if there is none).
func stuck_bot() -> GlimBot:
	for n: Node in get_tree().get_nodes_in_group(STUCK_GROUP):
		if n is GlimBot and is_instance_valid(n) and world.is_ancestor_of(n):
			return n as GlimBot
	return null


func _on_yard_built(id: String) -> void:
	if id == "locker":
		Glim.remember_designs()
		return
	if id != BUILD_ID or Glim.is_found():
		return
	GameState.flags["glim_repaired"] = true
	GameState.flags["glim_repair_pending"] = true
	print("[glim] repair bought at %.1f min played" % (float(GameState.stats.get("time_played", 0.0)) / 60.0))


# Keep the repair with the player who bought it. The pod or Lumi can leave during a tween.
func _repair_here(pilot: Variant, actor: Variant, planet: String, flags: Dictionary) -> bool:
	return SiteReach._alive(self) and SiteReach._alive(world) and world.get("launching") != true \
			and PlanetCfg.current == planet and is_same(GameState.flags, flags) \
			and SiteReach._alive(pilot) and world.get("patch") == pilot \
			and SiteReach._alive(actor) and world.is_ancestor_of(actor as Node)


func _repair_chirp(pilot: Variant, actor: Variant, planet: String, flags: Dictionary) -> void:
	if _repair_here(pilot, actor, planet, flags) and bot == actor:
		Audio.play("speech", 2.15, -12.0)


## [v4calm] The repair moment: short and special. Sparks on the pod, he flickers awake, a happy
## chirp, then he floats over to Lumi's shoulder and introduces himself when the radio clears.
func play_repair() -> void:
	if _moment or Glim.is_found():
		return
	_moment = true
	# A save during the sparks must resume the repair on Continue.
	GameState.flags["glim_repair_pending"] = true
	GameState.flags["glim_repaired"] = true
	var stuck: GlimBot = stuck_bot()
	var patch: Node3D = world.get("patch") as Node3D
	if stuck == null or patch == null:  # no pod here (tools): he simply appears beside Lumi
		_moment = false
		find_now("repair")
		return
	var planet: String = PlanetCfg.current
	var flags: Dictionary = GameState.flags
	var at: Vector3 = stuck.global_position
	var up: Vector3 = OrbitUp.up(at)
	Vfx.burst("sparkle", at, Color(1.0, 0.7, 0.3), 0.9)
	Audio.play("buzz", 1.8, -14.0, 0.04, "spark")
	await get_tree().create_timer(0.55).timeout
	if not _repair_here(patch, stuck, planet, flags):
		_moment = false
		return
	Vfx.burst("sparkle", at + up * 0.1, Color(0.5, 0.95, 1.0), 1.0)
	Audio.play("charge", 1.5, -12.0)
	stuck.broken = false
	stuck.wake = 0.0
	# A tween bound to the pod would never finish if it were freed, blocking the retry.
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if _repair_here(patch, stuck, planet, flags):
			stuck.wake = k, 0.0, 1.0, 1.1)
	await tw.finished
	if not _repair_here(patch, stuck, planet, flags):
		_moment = false
		return
	Vfx.burst("big_sparkle", at, Color(0.5, 0.95, 1.0))
	Audio.play("speech", 1.7, -12.0)  # a happy two-note chirp
	at = stuck.global_position
	var rot: Basis = stuck.global_basis
	stuck.queue_free()
	Glim.set_found(true)
	GameState.flags.erase("glim_repair_pending")
	_spawn(false)
	bot.target = null
	bot.global_position = at
	bot.global_basis = rot
	bot.scanning = 1.0
	GameState.flags["glim_hello"] = true
	GameState.inc_stat("glim_found")
	var flying: GlimBot = bot
	get_tree().create_timer(0.13).timeout.connect(_repair_chirp.bind(patch, flying, planet, flags))
	# He floats up and over to Lumi's shoulder, then follows as usual.
	var glide := create_tween()
	var from: Vector3 = at
	glide.tween_method(func(k: float) -> void:
		if _repair_here(patch, flying, planet, flags) and bot == flying:
			var dest: Vector3 = patch.global_position + patch.global_basis.orthonormalized() * GlimBot.FOLLOW_OFFSET
			var arc := Vector3.ZERO if Settings.reduced_motion else OrbitUp.up(dest) * sin(k * PI) * 1.2
			bot.global_position = from.lerp(dest, k * k * (3.0 - 2.0 * k)) + arc, 0.0, 1.0, 1.6)
	await glide.finished
	_moment = false
	if not _repair_here(patch, flying, planet, flags) or bot != flying:
		return
	bot.target = patch
	print("[glim] repaired at %.1f min played" % (float(GameState.stats.get("time_played", 0.0)) / 60.0))


func find_now(reason: String = "junk") -> void:
	if Glim.is_found():
		return
	Glim.set_found(true)
	GameState.flags["glim_repaired"] = true  # [v4calm]
	GameState.flags["glim_ready"] = true
	if not YardBuilds.built(BUILD_ID):
		YardBuilds.mark_built(BUILD_ID)
	for n: Node in get_tree().get_nodes_in_group(STUCK_GROUP):
		n.queue_free()
	_spawn(true)
	if reason == "repair":
		GameState.flags.erase("glim_repair_pending")
		GameState.flags["glim_hello"] = true
		GameState.inc_stat("glim_found")
		print("[glim] repaired (no pod in this world)")
		return
	GameState.flags["glim_hello"] = true
	if reason == "dusk":
		EventBus.toast.emit(tr("A small lantern robot wakes in the trash beside you. This is Juno. He lights the way at night."), "story")
	else:
		EventBus.toast.emit(tr("Something in the trash blinks at you. This is Juno, a small lantern robot. He lights the way at night."), "story")

	GameState.inc_stat("glim_found")
	print("[glim] found (%s) at %.1f min played" % [reason, float(GameState.stats.get("time_played", 0.0)) / 60.0])


func _on_scooped(_type_id: String, _pos: Vector3) -> void:
	_pieces += 1
	if Glim.is_found():
		return
	var scooped: int = _pieces + int(GameState.stats.get("glim_pieces", 0.0))
	GameState.stats["glim_pieces"] = float(scooped)
	_pieces = 0
	# [v4calm] item 43: no more finding him in the junk; the workbench repair brings him back


func _on_cleaned(_id: int, centre: Vector3, _bonus: BigNum) -> void:
	if bot == null:
		return
	Glim.remember_designs()
	if bot.global_position.distance_squared_to(centre) < 24.0 * 24.0:
		bot.celebrate()


## The first tenth is a planet-wide accomplishment, even if the last
## block was a crew's work on the far side. Quiet goals fold on Continue.
var _first_flock := false


func _on_goal(i: int) -> void:
	var goals := world.get("goals") as Goals
	if not goals.quiet and goals.chain[i].id == "pct_17" and Homeward.first_repair_route():
		_first_flock = true


func _welcome_flock() -> void:
	if _blocked() or Loader.active or Subtitles.film_holds_toasts or SaveManager.in_flight() or not bot.is_visible_in_tree():
		return
	_first_flock = false
	bot.celebrate(1.6)
	var life := world.get_node_or_null("Flutter") as Flutter
	if life:
		life.rise_past(bot.global_transform.orthonormalized())


## A real miniature rises out of the cleared patch and Juno stows it. The
## ownership change already happened, so travel never strands a pickup.
func _show_hat_find(id: String, center: Vector3) -> void:
	if not is_instance_valid(bot) or not bot.is_inside_tree():
		return
	var prop := HatArt.prop(id)
	world.add_child(prop)
	var up := bot.global_basis.y.normalized()
	var camera := bot.get_viewport().get_camera_3d()
	var forward := camera.global_position - bot.global_position if camera else -bot.global_basis.z
	var scale := prop.scale.x
	var basis := SphereMath.basis_from_up_fwd(up, forward).scaled(Vector3.ONE * scale)
	var spot := center + up * 1.25
	var nearby := center.distance_squared_to(bot.global_position) < 18.0 * 18.0
	var seen := nearby and (not camera or camera.is_position_in_frustum(spot))
	var tween := prop.create_tween()
	if Settings.reduced_motion or not seen:
		prop.global_transform = Transform3D(basis, bot.global_position + up * 0.62)
		tween.tween_interval(1.8)
	else:
		prop.global_transform = Transform3D(basis, center + up * 0.25)
		tween.tween_property(prop, "global_position", spot, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.4)
		tween.tween_method(func(t: float) -> void:
			if not is_instance_valid(bot):
				return
			var arc := spot.lerp(bot.global_position, t) + up * (4.0 * t * (1.0 - t))
			var size := 1.0 - smoothstep(0.68, 1.0, t) * 0.98
			prop.global_transform = Transform3D(basis.scaled(Vector3.ONE * size), arc)
		, 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(prop.queue_free)


func _blocked() -> bool:
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	var juno := JunoHub.of(world)
	if (panel and panel.is_open) or (juno and juno.is_open):
		return true
	var intro: Node = world.get("intro")
	if intro and intro.has_method("busy") and bool(intro.call("busy")):
		return true
	return bool(world.get("launching")) if world.get("launching") != null else false


## A film, an old TV's picture, a map or a flight between bases has the screen: Juno's own pings
## and the scan key wait. The ring ran through the picture and the whoosh played over it.
func _picture_up() -> bool:
	return StoryScene.busy(world) or SaveManager.in_flight() \
			or (world.has_method("any_screen_open") and bool(world.call("any_screen_open")))


## The hexes a pulse covers: Lumi's own (ring 0) or the rings around it.
static func scan_hexes(f: HexField, pos: Vector3, ring: int) -> Array[int]:
	var hexes: Array[int] = []
	if ring > 0:
		hexes = f.hexes_near(pos, ring)
	else:
		hexes.append(f.hex_at(pos))
	return hexes


func parts_scan_ready(ob: Objectives) -> bool:
	if _cooldown > 0.0 or _moment or not bot or not scan or not scan.field or scan.holds_guide() or _blocked():
		return false
	var metal := ob.parts_metal()
	if metal < 0 or world.get("bot") != null:
		return false
	var patch := world.get("patch") as Patch
	var ring := int(Glim.value("scan", "ring", 0.0))
	return scan.can_mark_metal(scan_hexes(scan.field, patch.global_position, ring), metal)


## Pulse the scanner over Lumi's hex (and the rings around it at higher tiers).
func do_scan(manual: bool = true) -> int:
	if bot == null or scan == null or scan.field == null:
		return -1
	var patch: Node3D = world.get("patch") as Node3D
	if patch == null:
		return -1
	var f: HexField = scan.field
	var ring: int = int(Glim.value("scan", "ring", 0.0))
	var hexes: Array[int] = scan_hexes(f, patch.global_position, ring)
	var metal := -1
	if manual:
		var ob := world.get("objectives") as Objectives
		if Contracts.metal_request_active():
			metal = Economy.junk_ids.find("metal")
		elif ob:
			metal = ob.parts_metal()
	var n: int = scan.pulse(patch.global_position, hexes, metal)
	scan.asked = manual
	bot.scanning = 1.0
	if manual:  # Auto-Scan has a timer of its own: his ping must not refuse the player's press
		_cooldown = Glim.value("scan", "cooldown", 8.0)
	Audio.play("whoosh", 1.9, -14.0 if manual else -20.0)
	if DevHooks.has("glim-scan"):
		print("[glim] scan: %d hexes, %d pieces marked (%d too big), ring %d" % [hexes.size(), n, scan.last_big, ring])
	if manual:
		GameState.inc_stat("glim_scans")
		Glim.remember_designs()
		if n == 0:
			Vfx.float_text(bot.global_position + OrbitUp.up(bot.global_position) * 0.45, tr("Nothing left here."), Color(0.6, 0.95, 1.0), 0.8, 0.8)
		elif scan.last_big > 0 and scan.last_big == n:
			Vfx.float_text(bot.global_position + OrbitUp.up(bot.global_position) * 0.45, tr("Only big pieces left."), Color(1.0, 0.7, 0.35), 0.8, 0.8)
	return n


func _guide_tick(delta: float) -> void:
	if not is_instance_valid(bot) or _moment or (panel and panel.is_open) or (scan and scan.holds_guide()):
		return
	var line := guide.tick(delta, world)
	if line != "":
		guide_spoke.emit(line)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if not Glim.is_found():
		_tick_repair()  # [v4calm] (was _check_dusk: no more finding him at dusk)
		return
	if bot == null:
		_spawn(false)
	elif not _moment and bot.target == null and SiteReach._alive(bot) and SiteReach._alive(world):
		# A replacement pilot can arrive after the repair glide has ended.
		var pilot: Variant = world.get("patch")
		if SiteReach._alive(pilot) and world.get("launching") != true:
			bot.target = pilot as Node3D
	if _first_flock:
		_welcome_flock()
	_guide_tick(delta)
	_input_poll(delta)
	# Auto-Scan: pings on his own while there's junk left in Lumi's hex.
	var every: float = Glim.value("auto", "every", 0.0)
	if every > 0.0 and not _blocked():
		_auto_t += delta
		if _auto_t >= every and not scan.active():
			_auto_t = 0.0
			var f: HexField = scan.field
			var patch: Node3D = world.get("patch") as Node3D
			if f and patch and not _picture_up():
				var h: int = f.hex_at(patch.global_position)
				if h >= 0 and not f.is_clean(h) and f.hex_hub[h] == 0:
					do_scan(false)
	if _dev_scan_t >= 0.0:
		_dev_scan_t -= delta
		if _dev_scan_t < 0.0:
			do_scan(true)
			_dev_scan_t = 6.0
	_music_t -= delta
	if _music_t <= 0.0:  # [tunes] bob to found songs once Glim has the Music upgrade
		_music_t = 0.25
		bot.music_bpm = Glim.song_bpm() if Glim.has_music() and Glim.song_playing() != "" else 0.0
		var dance := LumiDance.of(world)
		if dance:  # Lumi dances: he bobs along on the same beat, also before the Music upgrade
			bot.music_bpm = LumiDance.bpm_of(dance.song)
			bot.sync_beat(dance.beat)
		if DevHooks.has("glim-groove"):
			bot.music_bpm = DevHooks.get_f("glim-groove", 100.0)
	_mag_t += delta
	if _mag_t >= 0.1:
		_magnet(_mag_t)
		_mag_t = 0.0


func _input_poll(_delta: float) -> void:
	if _hold == -1.0 and not Input.is_action_pressed("glim_scan"):
		return  # nearly every frame: no key, nothing to look up
	if world.get("bot") != null or InputGuard.behind() or _blocked() or _picture_up():
		# A press that is still down when a menu shuts is spent: it must not scan on its release.
		_hold = -2.0 if Input.is_action_pressed("glim_scan") else -1.0
		return
	if Input.is_action_pressed("glim_scan"):
		if _hold == -1.0:
			_hold = 0.0
	else:
		if _hold >= 0.0:
			ask_scan()
		_hold = -1.0


## A scan the player asked for (Juno's Scan tab, or the old key).
func ask_scan() -> void:
	if _cooldown <= 0.0:
		do_scan(true)
	else:
		Audio.play("buzz", 1.6, -16.0)
		Refuse.say(tr("Juno is still scanning. Try again in a moment."))  # [v9d] say why


## "Show me the way" (Juno's bar): the goal card comes up again, the marker swells, the trail is longer
## for a while, and Juno says the task, also when he has said it before. Before he is repaired the
## same tab stands under Lumi's name and shows the way without a voice. An answer to a question, so it
## comes with the guide switched off too.
func ask_way() -> void:
	var ob := world.get("objectives") as Objectives
	if ob == null or ob.guide_off():
		return
	ob.show_way()
	var hud := world.get("hud") as HUD
	if hud:
		hud.show_goal_card(Objectives.WAY_S)
	if not Glim.is_found():
		if not is_instance_valid(_steps) and world.get("patch") is Node3D:
			var light := GuideLight.new()
			light.setup(self)
			_steps = light
		return
	if _moment:
		return
	var line := guide.say_again(world)
	if line != "":
		guide_spoke.emit(line)


## Lost but busy (Objectives._lost_tick). False while Juno can't speak now.
func say_lost() -> bool:
	if not is_instance_valid(bot) or _moment or _blocked() or (scan and scan.active()):
		return false
	var line := guide.say_again(world, true)
	if line == "":
		return false
	guide_spoke.emit(line)
	return true


## [v4calm] Before the repair: the Build entry opens once the signal tower stands (the objective
## follows it), and a bought repair plays its moment as soon as no menu is open.
func _tick_repair() -> void:
	if _moment:
		return
	if _dev_repair_at >= 0.0 and DevHooks._elapsed >= _dev_repair_at:
		_dev_repair_at = -1.0
		GameState.flags["glim_ready"] = true
		if not YardBuilds.built(BUILD_ID):
			YardBuilds.mark_built(BUILD_ID)
			_on_yard_built(BUILD_ID)
	if not GameState.flags.get("glim_ready", false) and SignalTower.tier() >= 1:
		GameState.flags["glim_ready"] = true
	# Older saves made during the sparks may have paid for the repair
	# and cleared the pending bit before the companion actually appeared.
	if GameState.flags.get("glim_repaired", false) and not Glim.is_found():
		GameState.flags["glim_repair_pending"] = true
	if GameState.flags.get("glim_repair_pending", false) and not _blocked():
		play_repair()


## Before he's found, the first dusk found him anyway (unused since v4calm: kept for reference).
func _check_dusk() -> void:
	var sd: Node = world.get("sky_director")
	if sd == null:
		return
	var tod: float = float(sd.get("time_of_day"))
	if tod > 0.74 and tod < 0.8 and float(GameState.stats.get("time_played", 0.0)) > 60.0:
		find_now("dusk")


## Tidy Tug: tiny pieces near Lumi scoot gently toward him (never into the hopper by themselves).
func _magnet(dt: float) -> void:
	var r: float = Glim.value("magnet", "radius", 0.0)
	if r <= 0.0:
		return
	var patch: Node3D = world.get("patch") as Node3D
	var f: HexField = scan.field
	var view: Node = world.get("view")
	if patch == null or f == null or view == null:
		return
	var max_vol: float = Glim.value("magnet", "max_vol", 0.4)
	var me: Vector3 = patch.global_position
	for pid: int in f.pieces_within(me, r):
		if f.visual_vol(pid) > max_vol or not Pace.can_lift(f, pid):
			continue
		var to_me: Vector3 = me - f.piece_pos[pid]
		if OrbitUp.on_globe():  # [orbB] along the ground
			to_me -= OrbitUp.up(me) * to_me.dot(OrbitUp.up(me))
		else:
			to_me.y = 0.0
		var d: float = to_me.length()
		if d > 1.1:
			view.call("move_piece", pid, f.piece_pos[pid] + to_me / d * minf(1.2 * dt, d - 1.1))


func _cam() -> void:
	if bot == null:  # [v4calm] the broken Glim on the pod (and the repair moment)
		_cam_stuck()
		return
	var cam: Node = world.get("cam")
	if cam == null:
		return
	var c3: Camera3D = cam.get_viewport().get_camera_3d()
	if c3 == null:
		return
	var dist: float = DevHooks.get_f("glim-cam", 1.2)
	cam.set("input_enabled", false)
	cam.set_process(false)
	cam.set_physics_process(false)
	var follow := func() -> void:
		if bot and is_instance_valid(c3):
			var p: Vector3 = bot.global_position
			var b: Basis = Basis(Vector3.UP, (world.patch as Node3D).global_rotation.y)
			var eye: Vector3 = p + b * Vector3(-0.55, 0.18, -1.0).normalized() * dist
			c3.global_position = eye
			c3.look_at(p + Vector3(0, -0.02, 0), Vector3.UP)
			c3.fov = 40.0
	get_tree().process_frame.connect(follow)


## [v4calm] Dev: a fixed camera in front of the broken Glim on the pod; it follows him once he's up.
## Re-applied every frame (the loader and the camera rig reset the view while the world settles).
func _cam_stuck() -> void:
	var dist: float = DevHooks.get_f("glim-cam", 2.4)
	var state: Dictionary = {}
	var follow := func() -> void:
		if not state.has("eye"):
			var st: GlimBot = stuck_bot()
			if st == null:
				return
			var p0: Vector3 = st.global_position
			var up: Vector3 = OrbitUp.up(p0)
			var face: Vector3 = (st.global_basis * Vector3(0, 0, -1)).normalized()
			var side: Vector3 = face.cross(up).normalized()
			state["p0"] = p0
			state["up"] = up
			state["eye"] = p0 + (face * 1.0 + up * 0.25 + side * 0.45).normalized() * dist
			print("[glim] glim-cam on the broken Juno at %s" % str(p0))
			var own := Camera3D.new()  # our own camera: the rig keeps driving its own
			own.name = "GlimShotCam"
			world.add_child(own)
			state["cam"] = own
		var c3: Camera3D = state["cam"]
		if not c3.current:
			c3.make_current()
		var p: Vector3 = state["p0"]
		if bot and is_instance_valid(bot):
			p = bot.global_position
		c3.global_position = state["eye"]
		c3.look_at(p, state["up"])
		c3.fov = 50.0
	get_tree().process_frame.connect(follow)
