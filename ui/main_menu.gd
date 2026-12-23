extends Node3D
## Title screen: Aurora hovering over a sunset junk lot, a slow orbiting camera and the front-end
## menu (Continue or Play, the other profiles, New profile, Profiles, Settings, Quit).
## Any DevHooks flag (e.g. tools/shot.sh's --fresh --shot=...) skips straight to the game so the
## existing tooling keeps working; pass --menu to stay here (title screenshots), or
## --menu=settings|credits|confirm to open that sub-screen.
##   xvfb-run ... godot --path . --rendering-driver vulkan -- --menu --shot=screenshots/title.png --shot-delay=30 --quit-after=34

const GAME_SCENE: String = "res://scenes/slice.tscn"

var _cam: Camera3D
var _pivot: Node3D
var _model: PatchModel
var _cine: TitleCinematic  # [pod2]
var _t: float = 0.0
var _ui: Control
var _menu_box: VBoxContainer
var _main: Control
var _fade: ColorRect
var _settings: SettingsPanel
var _credits: Control
var _continue: Button  # the active profile's button when it has a save (the walks click it)
var _play: Button  # [v10ui] first launch: the one big button
var _new_profile: Button  # [v10ui] a new game in an empty profile (only once somebody has played)
var _profile_btns: Dictionary = {}  # [v10ui] slot -> the button that plays that profile
var _first_btn: Button
var _profiles_btn: Button  # [worlds2] save profiles, then worlds (ui/profile_picker.gd)
var _picker: ProfilePicker  # [worlds2]
var _leaving: bool = false
var _save: Dictionary = {}
## Intro fade start (wall clock: the first frames can be very slow while shaders compile, and
## engine delta is clamped then, so a tween could still be dark seconds later).
var _intro_ms: int = -1
var building: bool = false  # a first launch compiles the title's shaders first; the loader waits (ui/loading_screen.gd)


func _ready() -> void:
	if not DevHooks.args.is_empty() and not DevHooks.has("menu"):
		_go.call_deferred(false)
		return
	if DevHooks.has("title-walk"):  # [v10ui] the title's profile buttons clicked with a real mouse (tools/title_walk.gd)
		TitleWalk.attach(get_tree())
	if DevHooks.has("walk-pad-title"):  # [g4pad] the title played with a controller alone (tools/walk_pad_title.gd)
		(load("res://tools/walk_pad_title.gd") as GDScript).call("attach", get_tree())
	if DevHooks.has("walk-controller"):  # every screen on a controller alone (tools/walk_controller.gd)
		(load("res://tools/walk_controller.gd") as GDScript).call("attach", get_tree())
	if DevHooks.has("ui-audit"):  # [v6screens] layout audit of the title screen (tools/ui_audit_run.gd)
		UIAuditRun.attach_title(get_tree())
	# Nothing to save on the title screen: keep the autosave timer and focus-loss saves from
	# overwriting the player's slot with the blank in-memory state.
	SaveManager.enabled = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not DevHooks.has("menu-nosave"):  # [v7look] dev: the title as on a first launch
		_save = CradleMode.read_continue_save()
	if DevHooks.has("menu-long-save"):  # [v8ui] the longest Continue line (ui audit, title shots)
		_save = long_save()
	Tunes.setup_title(_save)  # [tunes] a random song (the synth score if there are no files)
	building = true
	process_mode = Node.PROCESS_MODE_DISABLED  # nothing to move or press yet
	await ShaderPreheat.title()
	process_mode = Node.PROCESS_MODE_INHERIT
	_build_stage()
	_build_ui()
	building = false
	_offer_quality()


## An install from before built-in graphics started on Low still runs on High. Its settings file does
## not say whether the player chose that, so the title asks, once.
func _offer_quality() -> void:
	var low: int = Settings.quality_offer() if DevHooks.args.is_empty() else -1
	if low < 0:
		return
	while Loader.active:  # not under the loading screen
		await get_tree().process_frame
	if not is_inside_tree() or _leaving:
		return
	var now_name: String = QualityDetect.preset_name(Settings.quality)
	var low_name: String = QualityDetect.preset_name(low)
	var box := ChoiceBox.ask(tr("Graphics"),
		tr("Graphics are set to {now}, which is heavy for this computer. {low} runs smoother. You can change this in Settings.").format({"now": now_name, "low": low_name}),
		[tr("Keep {preset}").format({"preset": now_name}), tr("Use {preset}").format({"preset": low_name})], false)
	box.chosen.connect(func(i: int) -> void:
		Settings.answer_quality_offer(QualityDetect.pick(QualityDetect.probe_info()), i == 1)
		if i == 1:
			Settings.apply_display()
			Settings.apply_quality_to_tree(self))


# --- 3D stage -------------------------------------------------------------------------

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PhysicalSkyMaterial.new()
	sm.rayleigh_coefficient = 3.2
	sm.rayleigh_color = Color(0.32, 0.42, 0.8)
	sm.mie_coefficient = 0.012
	sm.mie_eccentricity = 0.86
	sm.mie_color = Color(1.0, 0.7, 0.45)
	sm.turbidity = 10.0
	sm.sun_disk_scale = 2.0
	sm.ground_color = Color(0.32, 0.26, 0.22)
	sm.energy_multiplier = 1.3
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_intensity = 0.45
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	# Blend the far edge of the title set into the sky during the flyover.
	# Keep the entire pod and Lumi clear, even on the low preset.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 4.0
	env.fog_depth_end = 33.0
	env.fog_depth_curve = 1.5
	env.fog_light_color = Color(0.95, 0.66, 0.46)
	env.fog_sun_scatter = 0.35
	env.fog_sky_affect = 1.0
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.95, 0.8, 0.68)
	env.volumetric_fog_anisotropy = 0.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env.set_meta("no_sdfgi", true)  # SDFGI made the first launch build a second, larger set of every shader: 67 s more
	Settings.apply_render_quality(env, get_viewport())
	env.fog_density = 1.0
	env.ambient_light_energy *= 0.8

	# Low golden sun behind the robot (in view: warm rim and a glowing horizon), plus a cool fill
	# from the camera side so the face and paint still read.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-8, -30, 0)
	sun.light_color = Color(1.0, 0.66, 0.4)
	sun.light_energy = 2.4
	sun.light_angular_distance = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	Settings.apply_sun_quality(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28, 200, 0)
	fill.light_color = Color(0.62, 0.72, 1.0)
	fill.light_energy = 0.7
	add_child(fill)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	pm.material = AssetLib.pbr_material("dry_ground_rocks", 20.0)
	ground.mesh = pm
	add_child(ground)

	# Junk around the robot (near) and a few silhouettes further out.
	var props: Array = [
		["old_tyre", Vector3(1.5, 0.08, 0.7), Vector3(90, 0, 20)],
		["can_rusted", Vector3(0.9, 0, -0.9), Vector3(0, 40, 0)],
		["trashbag", Vector3(-1.6, 0, -0.6), Vector3(0, 70, 0)],
		["plastic_bottle_gallon", Vector3(-0.9, 0, 1.3), Vector3(0, 0, 90)],
		["cardboard_box_01", Vector3(2.3, 0, -1.6), Vector3(0, 25, 0)],
		["Barrel_01", Vector3(-2.6, 0, 1.8), Vector3(0, 0, 0)],
		["rusted_wheel_rim_01", Vector3(-1.9, 0.02, -2.2), Vector3(80, 0, 0)],
		["metal_trash_can", Vector3(3.2, 0, 1.9), Vector3(0, -30, 0)],
		["covered_car", Vector3(-7.5, 0, -6.0), Vector3(0, 35, 0)],
		["concrete_road_barrier", Vector3(6.5, 0, -5.0), Vector3(0, -20, 0)],
		["street_lamp_01", Vector3(-9.0, 0, 11.0), Vector3(0, 0, 0)],
		["dead_tree_trunk", Vector3(8.0, 0, 5.5), Vector3(0, 60, 0)],
		["utility_box_01", Vector3(4.6, 0, 6.8), Vector3(0, 200, 0)],
		# A little hope: the first flowers poking through.
		["flower_heliophila", Vector3(0.55, 0, 0.75), Vector3.ZERO],
		["dandelion_01", Vector3(-0.6, 0, 0.45), Vector3(0, 90, 0)],
		["grass_medium_01", Vector3(0.2, 0, 1.1), Vector3.ZERO],
	]
	for spec: Array in props:
		if not AssetLib.has_model(spec[0]):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = AssetLib.model_mesh(spec[0])
		mi.position = spec[1]
		mi.rotation_degrees = spec[2]
		add_child(mi)

	_scatter_junk()
	if DevHooks.has("title-skyline"):  # [v7look] the plain box skyline read as big untextured blocks in the haze;
		_build_skyline()                 # the horizon is the low sun's haze now

	_pivot = Node3D.new()
	add_child(_pivot)
	_model = PatchModel.new()
	var skin: String = str((_save.get("flags", {}) as Dictionary).get("patch_skin", ""))
	_model.set_meta("lumi_style", LumiStyle.from_save_flags(_save.get("flags", {}), skin))  # [style] the save's look
	_pivot.add_child(_model)
	if skin != "":
		_model.set_variant(skin)
	_model.set_happy(0.7)  # [v10ui] the round eyes Lumi has in play (0.9 rested between two shapes: doubled eyes)

	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.h_offset = -0.75  # shifts the robot to the right third, away from the menu
	add_child(_cam)
	_cam.current = true
	_place_camera()
	# [pod2] The slow title cinematic: high over the district, the crash site, down to Lumi cleaning.
	_cine = TitleCinematic.new()
	add_child(_cine)
	_cine.setup(self, _cam, _pivot, _model)


## A carpet of litter and a few heaped piles: the world Aurora has come to clean.
func _scatter_junk() -> void:
	var ids: Array[String] = []
	for t: Dictionary in Economy.junk_types.values():
		for m: Dictionary in t.get("models", []):
			if AssetLib.has_model(str(m["id"])):
				ids.append(str(m["id"]))
	if ids.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var per: Dictionary = {}
	for i: int in 1400:
		var r: float = sqrt(rng.randf()) * 26.0
		var a: float = rng.randf() * TAU
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.length() < 1.3:
			continue  # keep a little clearing under the robot
		var id: String = ids[rng.randi() % ids.size()]
		var lie: bool = rng.randf() < 0.6
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if lie:
			b = b * Basis(Vector3.RIGHT if rng.randf() < 0.5 else Vector3.FORWARD, PI * 0.5)
		var sc: float = rng.randf_range(0.85, 1.2)
		if not per.has(id):
			per[id] = []
		(per[id] as Array).append(Transform3D(b.scaled(Vector3.ONE * sc), p + Vector3(0, 0.03 if lie else 0.0, 0)))
	# Heaps: denser clusters stacked a little higher.
	for h: int in 9:
		var c := Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-6, 22))
		if c.length() < 4.0:
			continue
		for k: int in 70:
			var off := Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
			var y: float = maxf(0.0, 1.1 - off.length() * 0.65) * rng.randf()
			var id2: String = ids[rng.randi() % ids.size()]
			var b2 := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
			if not per.has(id2):
				per[id2] = []
			(per[id2] as Array).append(Transform3D(b2, c + off + Vector3(0, y, 0)))
	for id3: String in per:
		var xs: Array = per[id3]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = AssetLib.model_mesh_lite(id3, 900)
		mm.instance_count = xs.size()
		for j: int in xs.size():
			mm.set_instance_transform(j, xs[j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)


## Hazy ruined city silhouettes on the horizon.
func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.46, 0.42, 0.42)  # [v7look] hazier: a far city, not near walls
	mat.roughness = 0.95
	for i: int in 26:
		var a: float = rng.randf_range(-PI, PI)
		var d: float = rng.randf_range(110.0, 170.0)  # [v7look] was 32-60 m: plain blocks filled the lens; now a low far skyline
		var size := Vector3(rng.randf_range(8, 16), rng.randf_range(6, 22), rng.randf_range(8, 16))
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(sin(a) * d, size.y * 0.5 - rng.randf_range(0.0, 3.0), cos(a) * d)
		mi.rotation = Vector3(rng.randf_range(-0.04, 0.04), rng.randf() * TAU, rng.randf_range(-0.06, 0.06))
		add_child(mi)


func _place_camera() -> void:
	# Slow swing across the front of the robot, keeping the low sun in the background.
	var a: float = 0.2 + sin(_t * 0.07) * 0.55
	var r: float = 3.5
	_cam.position = Vector3(sin(a) * r, 1.15 + sin(_t * 0.21) * 0.08, -cos(a) * r)
	_cam.look_at(Vector3(0, 0.62, 0), Vector3.UP)


func _process(delta: float) -> void:
	_fit_song()  # [v6screens] the song's name changes as songs change
	if _cam == null:
		return
	_t += delta
	if _cine:
		_cine.step(delta)  # [pod2] camera and Lumi
	else:
		_pivot.position.y = 0.32 + sin(_t * 1.3) * 0.06
		_pivot.rotation.y = sin(_t * 0.35) * 0.35
		_pivot.rotation.z = sin(_t * 0.9) * 0.025
		_model.look_toward(_cam.global_position)
		_place_camera()
	if _intro_ms >= 0 and not _leaving and Loader.busy():
		# The loading picture fades to this black, and only then does the title come up: the two are
		# never on screen at once.
		_intro_ms = Time.get_ticks_msec()
	elif _intro_ms >= 0 and not _leaving:
		_focus_first()
		var s: float = (Time.get_ticks_msec() - _intro_ms) / 1000.0
		_fade.color.a = 1.0 - smoothstep(0.0, 1.1, s)
		_main.modulate.a = smoothstep(0.35, 1.15, s)
		if s > 1.2:
			_intro_ms = -1


## The first button takes the focus once the menu shows, unless a sub-screen has it already. (While
## the loading screen still covers the title, Enter or A must not start a game unseen.)
func _focus_first() -> void:
	if _first_btn and _main.visible and get_viewport().gui_get_focus_owner() == null:
		_first_btn.grab_focus()


# --- UI -------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = UITheme.get_theme()
	layer.add_child(_ui)

	# Soft dark shade on the left so the menu reads over the bright sky (ui/title_wash.gdshader).
	var wash := ColorRect.new()
	var wash_mat := ShaderMaterial.new()
	wash_mat.shader = preload("res://ui/title_wash.gdshader")
	wash.material = wash_mat
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(wash)

	_main = MarginContainer.new()
	_main.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main.add_theme_constant_override("margin_left", 84)
	_main.add_theme_constant_override("margin_top", 70)
	_main.add_theme_constant_override("margin_bottom", 48)
	_ui.add_child(_main)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_main.add_child(col)

	var title := UITheme.label("GREENFALL", 92, Color(1.0, 0.95, 0.86))
	title.add_theme_font_override("font", _title_font())
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.22))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.add_theme_constant_override("shadow_offset_x", 0)
	col.add_child(title)
	_fit_refs["title"] = title  # [v6screens]
	var bar := ColorRect.new()
	bar.color = UITheme.GOLD
	bar.custom_minimum_size = Vector2(96, 3)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bar)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	col.add_child(gap)
	var tagline: Label = UITheme.label(tr("One small robot. One very big cleanup."), 20, Color(0.92, 0.88, 0.8))
	col.add_child(tagline)
	_fit_refs["tagline"] = tagline  # [v6screens]
	if Demo.is_demo():  # [steam]
		col.add_child(UITheme.label(tr("DEMO  ·  the first district"), 15, UITheme.GOLD))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 10)
	_menu_box.custom_minimum_size = Vector2(340, 0)
	_menu_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(_menu_box)
	var buttons: Array[Button] = []
	if DevHooks.has("sample-worlds"):  # [worlds2] shots: a profile with some history
		WorldPicker.dev_sample(int(DevHooks.get_f("sample-worlds", 4.0)))
	if DevHooks.has("sample-profiles"):  # [v10ui] shots: the other slots played too (=2 or =3 in use)
		for n: int in range(2, int(DevHooks.get_f("sample-profiles", 3.0)) + 1):
			ProfileSlots.dev_summaries[n] = ProfileSlots.summary_from({"name": ["", "", "Mira", "Dad"][n], "worlds": [{"name": "Verdance", "slot": 0}]},
				{"stats": {"time_played": 2700.0 * n}, "currencies": {"cubes": BigNum.from_float(1200.0 * n).serialize()}}, n)
	# [v10ui] Owner, 20 Nov: "Remove new game button if we have profiles thing." The title had
	# Continue, New Game and Profiles: three ways into the same saves. Now the title lists the
	# profiles themselves: one button per profile that has been played (the one played last is
	# CONTINUE), and one way to start a new game: PLAY on a first launch, NEW PROFILE after that
	# (while a slot is free). Starting over, renaming and deleting are per profile, on the
	# Profiles page, each behind its own confirm step (ui/profile_picker.gd).
	var active: int = SaveManager.profile_slot
	var others: Array[int] = []
	var active_played := not _save.is_empty() or (_played(active) and not DevHooks.has("menu-nosave"))
	var free_slot: int = 0 if active_played else active
	for n: int in range(1, SaveManager.PROFILES + 1):
		if n == active:
			continue
		if not _played(n):
			if free_slot == 0:
				free_slot = n
		else:
			others.append(n)
	var pname: String = ProfileSlots.display_name(CradleMode.profile, active)
	if active_played:
		var subs: Array[String] = [pname]
		if not _save.is_empty():
			subs = _save_summary_variants()
		if not others.is_empty() and not _save.is_empty():  # several players: say whose this one is
			var named: Array[String] = []
			for v: String in subs:
				named.append(pname + "  ·  " + v)
			named.append(pname)
			subs = named
		_continue = _menu_button(tr("Continue"), _on_continue, subs)
		_continue.name = "Continue"
		_profile_btns[active] = _continue
		buttons.append(_continue)
	for n: int in others:
		var sm: Dictionary = ProfileSlots.summary(n)
		var line: String = ProfilePicker.summary_text(sm)[0]
		var ob: Button = _menu_button(str(sm["name"]), _play_profile.bind(n), [line, ProfileSlots.hours(float(sm["time_s"]))])
		ob.name = "Profile%d" % n
		_profile_btns[n] = ob
		buttons.append(ob)
	if not active_played and others.is_empty():  # first launch: one big button
		_play = _menu_button(tr("Play"), _play_profile.bind(active))
		_play.name = "Play"
		_play.add_theme_font_size_override("font_size", 30)
		_play.set_meta("tall", true)
		_play.custom_minimum_size.y = 76
		_profile_btns[active] = _play
		buttons.append(_play)
	else:
		if free_slot > 0:
			_new_profile = _menu_button(tr("New profile"), _play_profile.bind(free_slot))
			_new_profile.name = "NewProfile"
			buttons.append(_new_profile)
		_profiles_btn = _menu_button(tr("Profiles"), _open_profiles, tr("Rename, start over, delete"))
		_profiles_btn.name = "Profiles"
		buttons.append(_profiles_btn)
	_first_btn = buttons[0]
	if Demo.is_demo():  # [steam]
		buttons.append(_menu_button(tr("Wishlist on Steam"), SteamService.open_store_page))
	buttons.append(_menu_button(tr("Settings"), _open_settings))
	# [v1menu] No Credits button (owner, 2026-11-08); the panel stays for --menu=credits.
	buttons.append(_menu_button(tr("Quit"), func() -> void: FirstPicture.quit_game()))
	_all_buttons = buttons
	_chain_focus(buttons)
	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 26)
	col.add_child(spacer2)
	_fit_refs["spacer2"] = spacer2  # [v6screens]
	var ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var ver_l: Label = UITheme.label(("v" + ver + "   ·   " if ver != "" else "") + tr("Made with Godot"), 13, Color(1, 1, 1, 0.7))
	ver_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # [v8ui] its rect is its text, not the column (the song tag sits beside it)
	col.add_child(ver_l)
	_fit_refs["version"] = ver_l  # [v6screens]

	var song_tag := TitleSongTag.new()
	_ui.add_child(song_tag)  # [tunes] bottom-right "now playing" tag
	_fit_refs["song"] = song_tag  # [v6screens]
	_ui.resized.connect(_fit_title)
	_fit_title.call_deferred()
	_settings = SettingsPanel.new()
	_settings.closed.connect(_on_sub_closed.bind(2))
	_ui.add_child(_settings)
	_build_credits()
	_picker = ProfilePicker.new()  # [worlds2]
	_picker.go.connect(func() -> void: _go(true))
	_picker.closed.connect(_on_profiles_closed)
	_ui.add_child(_picker)

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.03, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade)
	_main.modulate.a = 0.0
	_intro_ms = Time.get_ticks_msec()
	# --menu=settings / --menu=credits / --menu=confirm open a sub-screen (screenshots).
	match DevHooks.get_s("menu", ""):
		"settings":
			_open_settings.call_deferred()
			_settings.select_tab(int(DevHooks.get_f("tab", 0.0)))
		"credits": _open_credits.call_deferred()
		"confirm":  # the start-over confirm of the active profile
			_dev_start_over.call_deferred()
		"round-new", "round-continue":  # [orbB] dev / export checks: New Game or Continue from the title
			_dev_start.call_deferred()
		"profiles":  # [worlds2]
			_open_profiles.call_deferred()
		"worlds":  # [worlds2] profile, then its worlds
			_dev_open_worlds.call_deferred()


## Deferred from _build_ui (--menu=confirm) as a method: the active profile's Start over question.
func _dev_start_over() -> void:
	_open_profiles()
	_picker._new(SaveManager.profile_slot, false)


## Deferred from _build_ui (--menu=worlds) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_open_worlds() -> void:
	_open_profiles()
	_picker._continue(SaveManager.profile_slot)


## Deferred from _build_ui (--menu=round-new / round-continue) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_start() -> void:
	if DevHooks.get_s("menu", "") == "round-new" or not _played(SaveManager.profile_slot):
		_start_new()
	else:
		_on_continue()


func _title_font() -> FontVariation:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.55
	f.spacing_glyph = 10
	return f


## A big left-aligned menu entry with an amber edge on hover. Optional second line underneath.
## [v6screens] A short screen (interface scale 1.25 / 1.5) gets a compact title: smaller logo and
## margins, slimmer buttons, no tagline on the shortest, so Quit and the version line stay on screen
## (tools/ui_audit.gd). The song tag hides when it would run into the menu.
var _fit_refs: Dictionary = {}


func _fit_title() -> void:
	if _ui == null or _menu_box == null or _fit_refs.is_empty():
		return
	var h: float = _ui.size.y
	var compact: bool = h < 680.0
	# [v10ui] With a button per played profile the list can be taller than the room under the
	# title: then the small-screen sizes are used on a normal screen too.
	var rows_h: float = -10.0
	for c: Node in _menu_box.get_children():
		if c is Button:
			rows_h += (76.0 if bool((c as Button).get_meta("tall", false)) else 56.0) + 10.0
	var crowded: bool = not compact and rows_h > h - 350.0
	compact = compact or crowded
	var tiny: bool = h < 560.0
	_main.add_theme_constant_override("margin_top", 70 if not compact else (22 if tiny else 36))
	_main.add_theme_constant_override("margin_bottom", 48 if not compact else 16)
	(_fit_refs["title"] as Label).add_theme_font_size_override("font_size", 92 if not compact else (54 if tiny else 68))
	(_fit_refs["tagline"] as Control).visible = not tiny and not crowded
	(_fit_refs["spacer2"] as Control).custom_minimum_size.y = 26.0 if not compact else 6.0
	(_fit_refs["version"] as Control).visible = not tiny
	_menu_box.add_theme_constant_override("separation", 10 if not compact else 6)
	for c: Node in _menu_box.get_children():
		if c is Button:
			var tall: bool = bool((c as Button).get_meta("tall", false))
			(c as Button).custom_minimum_size.y = (76.0 if tall else 56.0) if not compact else (62.0 if tall else 44.0)
	_fit_rows(h, tiny)
	_fit_subs()
	_fit_song()


## [g7] With three played profiles at the largest interface scale on a 720p screen the list was
## taller than the screen even at the small sizes: SETTINGS was cut and QUIT fell off the bottom,
## out of reach of the mouse. The other profiles and NEW PROFILE are all on the Profiles page too,
## so they step back (last first) until the list fits; CONTINUE, PROFILES, SETTINGS and QUIT stay.
## `--menu --title-walk` plays this case (tools/title_walk.gd, step 3b).
var _all_buttons: Array[Button] = []
var _rows_shown: int = -1


func _fit_rows(h: float, tiny: bool) -> void:
	var extra: Array[Button] = []
	for n: int in _profile_btns:
		var b: Button = _profile_btns[n]
		if is_instance_valid(b) and b != _continue and b != _play:
			extra.append(b)
	if _new_profile != null:
		extra.append(_new_profile)
	for b: Button in extra:
		b.visible = true
	var head: float = (22.0 if tiny else 36.0) + (72.0 if tiny else 90.0) + 3.0 + 12.0 + 6.0 + 16.0
	while not extra.is_empty() and head + _menu_box.get_combined_minimum_size().y > h:
		var b: Button = extra.pop_back()
		if b.has_focus() and _first_btn:
			_first_btn.grab_focus()
		b.visible = false
	var shown: Array[Button] = []
	for b: Button in _all_buttons:
		if is_instance_valid(b) and b.visible:
			shown.append(b)
	if _rows_shown != shown.size():
		_rows_shown = shown.size()
		_chain_focus(shown)


## [v8ui] Owner item 76: the Continue line ("Verdance · 51m · 1.75K cubes · 8 Nov 19:30") ran out of
## the fixed 340 px button: the line is a free child Label of the Button, so nothing sized the
## button to it. Now every menu button gets as wide as its widest second line needs, up to
## SUB_MAX_FRAC of the screen (at most SUB_MAX_W); a line that still doesn't fit drops its tail
## parts (the clock, then the date) and only as the last resort is cut with an ellipsis.
const BTN_W: float = 340.0
const SUB_MAX_W: float = 560.0
const SUB_MAX_FRAC: float = 0.5
const SUB_PAD_L: float = 22.0
const SUB_PAD_R: float = 20.0


func _fit_subs() -> void:
	var max_w: float = clampf(_ui.size.x * SUB_MAX_FRAC, BTN_W, SUB_MAX_W)
	var picks: Array = []
	var need_w: float = BTN_W
	for c: Node in _menu_box.get_children():
		var l: Label = c.get_meta("sub_label") as Label if c.has_meta("sub_label") else null
		if l == null:
			continue
		var widths: Array[float] = []
		var font: Font = l.get_theme_font("font")
		var fs: int = l.get_theme_font_size("font_size")
		for v: String in c.get_meta("sub_variants", []):
			widths.append(font.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + SUB_PAD_L + SUB_PAD_R)
		var k: int = pick_fit(widths, max_w)
		picks.append([l, (c.get_meta("sub_variants") as Array)[k], widths[k] > max_w + 0.5])
		need_w = maxf(need_w, minf(widths[k], max_w))
	_menu_box.custom_minimum_size.x = ceilf(need_w)
	for p: Array in picks:
		var l: Label = p[0]
		l.text = p[1]
		l.clip_text = p[2]
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if p[2] else TextServer.OVERRUN_NO_TRIMMING


## The first variant (longest first) whose width fits `max_w`, else the last (shortest) one.
static func pick_fit(widths: Array[float], max_w: float) -> int:
	for i: int in widths.size():
		if widths[i] <= max_w + 0.5:
			return i
	return maxi(0, widths.size() - 1)


## A save whose Continue line is about as long as one gets (12h 51m, 999.99K cubes, a two-digit day).
static func long_save() -> Dictionary:
	var t: int = Time.get_unix_time_from_datetime_dict({"year": 2026, "month": 11, "day": 28, "hour": 19, "minute": 30, "second": 0})
	t -= int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return {"stats": {"time_played": 12.0 * 3600.0 + 51.0 * 60.0}, "currencies": {"cubes": BigNum.from_float(999990.0).serialize()}, "saved_unix": float(t)}


func _fit_song() -> void:
	var song: Control = _fit_refs.get("song") as Control
	if song == null or _ui == null or song.get_child_count() == 0:
		return
	var hb: Control = song.get_child(0) as Control
	var ver: Control = _fit_refs.get("version") as Control
	var menu_right: float = 84.0 + maxf(_menu_box.get_combined_minimum_size().x, ver.get_combined_minimum_size().x if ver != null and ver.visible else 0.0) + 24.0
	var fits: bool = _main.visible and _ui.size.x - 36.0 - hb.get_combined_minimum_size().x > menu_right
	if song.visible != fits:
		song.visible = fits


## `sub` is the second line, or a list of versions of it from longest to shortest (_fit_subs).
func _menu_button(text: String, cb: Callable, sub: Variant = "") -> Button:
	var subs: Array = sub if sub is Array else ([sub] if str(sub) != "" else [])
	sub = str(subs[0]) if not subs.is_empty() else ""
	var b := Button.new()
	b.text = text.to_upper()
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340, 56 if sub == "" else 76)
	b.set_meta("tall", sub != "")  # [v6screens] _fit_title
	b.add_theme_font_size_override("font_size", 21)
	var pad_l: int = 22
	var normal: StyleBoxFlat = UITheme.box(Color(0.05, 0.055, 0.06, 0.55), Color(1, 1, 1, 0.1), 1, 3, 12)
	var hover: StyleBoxFlat = UITheme.box(Color(0.1, 0.09, 0.07, 0.8), UITheme.GOLD, 1, 3, 12)
	hover.border_width_left = 4
	var pressed: StyleBoxFlat = hover.duplicate()
	pressed.bg_color = Color(0.22, 0.15, 0.06, 0.9)
	for sb: StyleBoxFlat in [normal, hover, pressed]:
		sb.content_margin_left = pad_l
		if sub != "":
			sb.content_margin_bottom = 30
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_color_override("font_focus_color", UITheme.GOLD)
	if sub != "":
		var l := UITheme.label(sub, 13, Color(0.8, 0.8, 0.76))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_left = pad_l
		l.offset_top = -32
		l.offset_bottom = -12
		l.offset_right = -SUB_PAD_R  # [v8ui] never past the button's right edge
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		b.set_meta("sub_label", l)
		b.set_meta("sub_variants", subs)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		cb.call())
	b.focus_entered.connect(func() -> void: Audio.play("focus", 1.6, -18.0, 0.0))
	UITheme.juice(b, 1.03)
	_menu_box.add_child(b)
	return b


func _chain_focus(list: Array[Button]) -> void:
	for i: int in list.size():
		var b: Button = list[i]
		b.focus_neighbor_top = b.get_path_to(list[wrapi(i - 1, 0, list.size())])
		b.focus_neighbor_bottom = b.get_path_to(list[wrapi(i + 1, 0, list.size())])
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)


func _save_summary() -> String:
	var stats: Dictionary = _save.get("stats", {})
	var secs: int = int(float(stats.get("time_played", 0.0)))
	@warning_ignore("integer_division")
	var played: String = tr("%dh %02dm") % [secs / 3600, (secs / 60) % 60] if secs >= 3600 else tr("%dm") % maxi(1, secs / 60)
	var cubes: float = 0.0
	var cur: Dictionary = _save.get("currencies", {})
	if cur.has("cubes"):
		cubes = BigNum.from_serialized(cur["cubes"]).to_float()
	# TRANSLATORS: Continue button subtitle: the planet, play time, cube count (e.g. "Verdance · 1h 05m · 3.4K cubes").
	# [v7play] The planet's name, not "Hub N": on the globe current_hub is the flat world's and was always 1.
	var parts: Array[String] = [tr(CradleMode.world_name()), played, Currencies.local_amount(cubes, Currencies.world_planet())]  # [planets-money] that world's money
	var saved: float = float(_save.get("saved_unix", 0.0))
	if saved > 0.0:
		var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(saved + Time.get_time_zone_from_system().get("bias", 0) * 60))
		var months: Array[String] = [tr("Jan"), tr("Feb"), tr("Mar"), tr("Apr"), tr("May"), tr("Jun"), tr("Jul"), tr("Aug"), tr("Sep"), tr("Oct"), tr("Nov"), tr("Dec")]
		parts.append("%d %s %02d:%02d" % [dt["day"], months[int(dt["month"]) - 1], dt["hour"], dt["minute"]])
	return "  ·  ".join(parts)


## [v8ui] The Continue line from longest to shortest: in full, without the clock time, without
## the date (_fit_subs takes the first that fits the button).
func _save_summary_variants() -> Array[String]:
	var full: String = _save_summary()
	var out: Array[String] = [full]
	var parts: PackedStringArray = full.split("  ·  ")
	if parts.size() > 3:
		var date: String = parts[3]
		var sp: int = date.rfind(" ")
		if sp > 0:
			parts[3] = date.left(sp)
			out.append("  ·  ".join(parts))
		parts.resize(3)
		out.append("  ·  ".join(parts))
	return out


# --- Actions --------------------------------------------------------------------------

func _on_continue() -> void:
	if _save.is_empty():
		_open_profiles()
		return
	_go(true)


## [v10ui] Whether somebody has played in profile n (a slot that was only renamed, or started over
## and never played, is still free).
static func _played(n: int) -> bool:
	if ProfileSlots.dev_summaries.has(n):
		return not bool(ProfileSlots.dev_summaries[n]["empty"])
	var dir: String = SaveManager.profile_dir(n)
	if not DirAccess.dir_exists_absolute(dir):  # never played: no folder yet (listing it logs an error)
		return false
	for nm: String in DirAccess.get_files_at(dir):
		if nm.begins_with("slot_") and (nm.ends_with(".save") or nm.ends_with(".save.tmp")):
			return true
	return false


## [v10ui] A profile's button on the title: continue it, or start a new game in it if it is empty
## (the opening film plays as for any new game). Other profiles are never touched.
func _play_profile(n: int) -> void:
	if not _played(n):
		_open_profiles()
		_picker._new(n, true)
	elif n == SaveManager.profile_slot:
		_on_continue()
	else:
		if (ProfileSlots.read_profile(n).get("worlds", []) as Array).size() > 1:
			_open_profiles()  # the world list shows over the Profiles page
		_picker._continue(n)


func _start_new() -> void:
	if ProfilePicker.start_new_game():
		_go(true)


## Fades out and loads the game. slice.gd loads the save if one exists (and no --fresh).
func _go(fade: bool) -> void:
	if _leaving:
		return
	_leaving = true
	if fade and _fade:
		_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		var tw: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(_fade, "color:a", 1.0, 0.45)
		tw.tween_callback(_load_game)  # [intro2] loading screen
	else:
		_load_game()


## Saving goes back on only as the loading screen takes over (SaveManager refuses to save behind
## it): during the fade the save is not loaded yet, and a focus loss then (a click on another
## window) wrote the title's blank state over the player's slot.
func _load_game() -> void:
	SaveManager.enabled = not (DevHooks.has("fresh") or DevHooks.has("nosave"))
	Loader.goto(GAME_SCENE)


## [worlds2] Save profiles: pick a profile (and then a world), start over in one, rename or delete.
func _open_profiles() -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.visible = false
	_picker.open_picker()


func _on_profiles_closed(changed: bool) -> void:
	if changed:  # another profile is active now: rebuild the menu (Continue, summaries)
		get_tree().reload_current_scene()
		return
	_on_sub_closed(4)


func _open_settings() -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.visible = false
	_settings.open_panel()


func _open_credits() -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.visible = false
	_credits.visible = true
	_credits.modulate.a = 0.0
	create_tween().tween_property(_credits, "modulate:a", 1.0, 0.2)
	(_credits.get_meta("back") as Button).call_deferred("grab_focus")


## Back from a sub-screen (1 = credits, 2 = settings, 4 = profiles): refocus the right button.
func _on_sub_closed(which: int) -> void:
	_credits.visible = false
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_main.visible = true
	var target: Button = _profiles_btn if which == 4 and _profiles_btn else _first_btn  # [worlds2]
	for c: Node in _menu_box.get_children():
		var b: Button = c as Button
		if b and ((which == 1 and b.text == tr("Credits").to_upper()) or (which == 2 and b.text == tr("Settings").to_upper())):
			target = b
	target.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _ui == null:
		return
	if event.is_action_pressed("ui_cancel"):
		if _credits.visible:
			_on_sub_closed(1)
			get_viewport().set_input_as_handled()


func _build_credits() -> void:
	_credits = CenterContainer.new()
	_credits.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits.visible = false
	_ui.add_child(_credits)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(720, 0)
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.065, 0.07, 0.88), UITheme.RUST, 1, 6, 22))
	_credits.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	vb.add_child(UITheme.label(tr("CREDITS"), 30, UITheme.GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", 15)
	rt.add_theme_font_size_override("bold_font_size", 17)
	rt.add_theme_color_override("default_color", UITheme.CREAM)
	rt.text = _credits_bbcode()
	scroll.add_child(rt)
	var back := Button.new()
	back.text = tr("Back")
	back.custom_minimum_size = Vector2(150, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(_on_sub_closed.bind(1))
	UITheme.juice(back)
	vb.add_child(back)
	_credits.set_meta("back", back)


## docs/CREDITS.md condensed: intro paragraphs, then "Asset - author" per table row, by type.
func _credits_bbcode() -> String:
	var gold: String = UITheme.GOLD.to_html(false)
	var muted: String = UITheme.MUTED.to_html(false)
	var out: String = tr("[b][color=#%s]GREENFALL[/color][/b]\nCode, procedural meshes, synthesized audio and writing are original to Greenfall.\n\n") % gold
	out += tr("Music by Lucas") + "\n\n"  # [tunes]
	var f := FileAccess.open("res://docs/CREDITS.md", FileAccess.READ)
	if f == null:
		return out + tr("Third-party assets: CC0, Poly Haven (polyhaven.com).")
	var by_type: Dictionary = {}
	var order: Array[String] = []
	var tail: Array[String] = []
	var in_tail: bool = false
	while not f.eof_reached():
		var line: String = f.get_line().strip_edges()
		if line.begins_with("| ") and not line.begins_with("| Asset") and not line.begins_with("|---"):
			var cells: PackedStringArray = line.split("|", false)
			if cells.size() >= 3:
				var asset: String = cells[0].strip_edges()
				var paren: int = asset.find(" (`")
				if paren > 0:
					asset = asset.substr(0, paren)
				var kind: String = cells[1].strip_edges().capitalize()
				if not by_type.has(kind):
					by_type[kind] = []
					order.append(kind)
				(by_type[kind] as Array).append(tr("%s [color=#%s]by %s[/color]") % [asset, muted, cells[2].strip_edges()])
		elif line.begins_with("## "):
			in_tail = true
			tail.append("[b][color=#%s]%s[/color][/b]" % [gold, line.substr(3).to_upper()])
		elif in_tail and line != "":
			tail.append(line)
		elif line.begins_with("All third-party"):
			out += line.replace("(https://polyhaven.com)", "(polyhaven.com)") + "\n\n"
	for kind: String in order:
		out += "[b][color=#%s]%sS[/color][/b]\n" % [gold, kind.to_upper()]
		out += "\n".join(PackedStringArray(by_type[kind])) + "\n\n"
	out += "\n".join(PackedStringArray(tail))
	return out
