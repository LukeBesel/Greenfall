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


func _ready() -> void:
	if not DevHooks.args.is_empty() and not DevHooks.has("menu"):
		_go.call_deferred(false)
		return
	if DevHooks.has("title-walk"):  # [v10ui] the title's profile buttons clicked with a real mouse (tools/title_walk.gd)
		TitleWalk.attach(get_tree())
	if DevHooks.has("walk-pad-title"):  # [g4pad] the title played with a controller alone (tools/walk_pad_title.gd)
		(load("res://tools/walk_pad_title.gd") as GDScript).call("attach", get_tree())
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
	_build_stage()
	_build_ui()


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
	var mt: float = Calm.t(_t)  # [a11y] Reduced motion: the camera holds its opening frame
	var a: float = 0.2 + sin(mt * 0.07) * 0.55
	var r: float = 3.5
	_cam.position = Vector3(sin(a) * r, 1.15 + sin(mt * 0.21) * 0.08, -cos(a) * r)
	_cam.look_at(Vector3(0, 0.62, 0), Vector3.UP)


func _process(delta: float) -> void:
	_fit_song()  # [v6screens] the song's name changes as songs change
	if _cam == null:
		return
	_t += delta
	if _cine:
		_cine.step(delta)  # [pod2] camera and Lumi
	else:
		var mt: float = Calm.t(_t)  # [a11y] Reduced motion: Lumi stands still
		_pivot.position.y = 0.32 + sin(mt * 1.3) * 0.06
		_pivot.rotation.y = sin(mt * 0.35) * 0.35
		_pivot.rotation.z = sin(mt * 0.9) * 0.025
		_model.look_toward(_cam.global_position)
		_place_camera()
	if _intro_ms >= 0 and not _leaving:
		var s: float = (Time.get_ticks_msec() - _intro_ms) / 1000.0
		_fade.color.a = 1.0 - smoothstep(0.0, 1.1, s)
		_main.modulate.a = smoothstep(0.3, 0.6, s)
		_step_entrance(s)
		if s > _enter_end:
			_intro_ms = -1
			_end_entrance()
	if _plate:
		_plate.step(_focused_item(), delta, Settings.reduced_motion)


# --- UI -------------------------------------------------------------------------------
# [menus] The title's look (docs/ART_DIRECTION.md "Interface"): a flat graphite band on the left
# holds the wordmark, the menu as a typographic list and a footer (input hints, version line).
# Only the focused item gets a faint graphite plate with a slim amber marker, and the plate
# glides from item to item (hovering an item focuses it, so there is only ever one). No
# gradients, no glow, no scale juice. The wordmark and the items come in with a short stagger
# as the intro fade ends (a plain fade with Settings.reduced_motion).

const SCRIM := Color(0.026, 0.03, 0.034, 0.64)
const PLATE := Color(0.1, 0.105, 0.11, 0.66)
const WORD_INK := Color(0.96, 0.94, 0.89)
const ITEM_INK := Color(0.84, 0.84, 0.81)
const ITEM_INK_ON := Color(1.0, 0.98, 0.94)
const SUB_INK := Color(0.66, 0.67, 0.65)
const SUB_INK_ON := Color(0.79, 0.79, 0.76)
const MARKER_W: float = 3.0
## Sizes for a tall screen down to the shortest (interface scale 1.5 on 720p: 480 canvas px);
## _fit_title takes the first whose layout fits the screen's height.
##   ml/mt/mb margins, word/track the wordmark, rule its baseline to the rule, tagap the rule to
##   the tagline's caps, tag the tagline, item/prim/sub the list's sizes (prim: Continue / Play),
##   pad a row's air above the caps and under the last baseline, group the gap between the
##   profiles and the rest, gap the least room above the list, foot the gap above the footer,
##   band the scrim past the column.
const DENSITY: Array[Dictionary] = [
	{"ml": 84, "mt": 60, "mb": 30, "word": 66, "track": 6, "rule": 16, "tagap": 14, "tag": 17, "item": 24, "prim": 28, "sub": 15, "pad": 14, "group": 12, "gap": 24, "foot": 22, "band": 60, "tagline": true, "version": true, "hints": true},
	{"ml": 68, "mt": 42, "mb": 22, "word": 58, "track": 5, "rule": 14, "tagap": 12, "tag": 16, "item": 22, "prim": 25, "sub": 14, "pad": 11, "group": 10, "gap": 16, "foot": 16, "band": 50, "tagline": true, "version": true, "hints": true},
	{"ml": 48, "mt": 26, "mb": 14, "word": 46, "track": 4, "rule": 10, "tagap": 9, "tag": 15, "item": 20, "prim": 23, "sub": 13, "pad": 8, "group": 6, "gap": 10, "foot": 10, "band": 40, "tagline": true, "version": false, "hints": true},
	{"ml": 36, "mt": 14, "mb": 10, "word": 40, "track": 3, "rule": 8, "tagap": 6, "tag": 14, "item": 18, "prim": 21, "sub": 12, "pad": 5, "group": 4, "gap": 6, "foot": 6, "band": 30, "tagline": false, "version": false, "hints": false},
]
## Barlow's cap height (em): rows are spaced from the caps, not from the line box.
const CAP_EM: float = 0.7

var _scrim: ColorRect
var _col: VBoxContainer
var _plate: FocusPlate
var _items: Array[Button] = []
var _settings_btn: Button
var _quit_btn: Button
var _density: int = 0
var _quiet_focus: bool = false  # the focus moved by code or by the mouse: no blip
## The entrance: [control, start s, slide px, kind] (kind "rule" draws in from the left).
var _enter: Array = []
var _enter_end: float = 1.6


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = UITheme.get_theme()
	layer.add_child(_ui)

	# A flat graphite band on the left so the menu reads over the bright sky, a hairline at its edge.
	_scrim = ColorRect.new()
	_scrim.color = SCRIM
	_scrim.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_scrim.offset_right = 560.0
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_scrim)
	var edge := ColorRect.new()
	edge.color = UITheme.RUST
	edge.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	edge.offset_left = -1.0
	edge.offset_right = 0.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.add_child(edge)

	_main = MarginContainer.new()
	_main.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_main)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 0)
	_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_col.theme = _band_theme()
	_main.add_child(_col)

	# The wordmark: Barlow SemiBold, measured tracking, a hairline rule and the quiet tagline.
	var title := UITheme.label("GREENFALL", 66, WORD_INK)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	title.add_theme_constant_override("shadow_outline_size", 0)
	_col.add_child(title)
	_fit_refs["title"] = title  # [v6screens]
	var rule_gap := Control.new()
	_col.add_child(rule_gap)
	_fit_refs["rule_gap"] = rule_gap
	var rule := ColorRect.new()
	rule.color = Color(WORD_INK, 0.3)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(rule)
	_fit_refs["rule"] = rule
	var tag_gap := Control.new()
	_col.add_child(tag_gap)
	_fit_refs["tag_gap"] = tag_gap
	var tagline: Label = UITheme.label(tr("One small robot. One very big cleanup."), 17, Color(0.8, 0.8, 0.77))
	tagline.add_theme_font_override("font", UITheme.face("regular"))
	_col.add_child(tagline)
	_fit_refs["tagline"] = tagline  # [v6screens]
	if Demo.is_demo():  # [steam]
		var demo: Label = UITheme.label(tr("DEMO  ·  the first district").to_upper(), 13, Color(0.8, 0.8, 0.77))
		demo.add_theme_font_override("font", UITheme.face("semibold", 2))
		_col.add_child(demo)
		_fit_refs["demo"] = demo
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(spacer)
	_fit_refs["spacer"] = spacer

	# The list. Its rows reach SUB_PAD_L past the column on the left, so the plate hangs out
	# and the items' text lines up with the wordmark.
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_left", -int(SUB_PAD_L))
	_col.add_child(wrap)
	_plate = FocusPlate.new()
	wrap.add_child(_plate)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 0)
	wrap.add_child(_menu_box)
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
		_continue = _menu_button(tr("Continue"), _on_continue, subs, true)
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
		_play = _menu_button(tr("Play"), _play_profile.bind(active), "", true)
		_play.name = "Play"
		_profile_btns[active] = _play
		buttons.append(_play)
	else:
		if free_slot > 0:
			_new_profile = _menu_button(tr("New profile"), _play_profile.bind(free_slot))
			_new_profile.name = "NewProfile"
			buttons.append(_new_profile)
		_group_gap()
		_profiles_btn = _menu_button(tr("Profiles"), _open_profiles, tr("Rename, start over, delete"))
		_profiles_btn.name = "Profiles"
		buttons.append(_profiles_btn)
	_first_btn = buttons[0]
	if _play:
		_group_gap()
	if Demo.is_demo():  # [steam]
		var wl: Button = _menu_button(tr("Wishlist on Steam"), SteamService.open_store_page)
		wl.name = "Wishlist"
		buttons.append(wl)
	# [a11y] First launch: Settings says what is there for reading and comfort and opens on the
	# Accessibility tab, so it is set before the opening film (PR 83 review). Later: as before.
	if not active_played and others.is_empty():
		_settings_btn = _menu_button(tr("Settings"), _open_settings.bind(SettingsPanel.TABS.find("Accessibility")), tr("Text size, subtitles, motion"))
		_settings_btn.name = "SettingsFirst"
	else:
		_settings_btn = _menu_button(tr("Settings"), _open_settings)
		_settings_btn.name = "Settings"
	buttons.append(_settings_btn)
	# [v1menu] No Credits button (owner, 2026-11-08); the panel stays for --menu=credits.
	_quit_btn = _menu_button(tr("Quit"), func() -> void: get_tree().quit())
	_quit_btn.name = "Quit"
	buttons.append(_quit_btn)
	_chain_focus(buttons)

	# Footer: what the keys / buttons do (follows keyboard or pad), and the version line.
	var foot_gap := Control.new()
	_col.add_child(foot_gap)
	_fit_refs["foot_gap"] = foot_gap
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(footer)
	_fit_refs["footer"] = footer
	var hints := PromptLabel.new(tr("{ui_accept}  select     {ui_cancel}  back"), 13, Color(0.74, 0.75, 0.73))
	hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hints)
	_fit_refs["hints"] = hints
	var ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var ver_l: Label = UITheme.label(("v" + ver + "  ·  " if ver != "" else "") + tr("Made with Godot"), 12, Color(0.7, 0.71, 0.69, 0.75))
	ver_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(ver_l)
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
	_plan_entrance()
	_focus_quiet.call_deferred(buttons[0])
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


## Text on the band needs no dark halo (the band gives the contrast): crisp type, the rest of
## the theme as everywhere (lookups fall through to _ui's theme).
static func _band_theme() -> Theme:
	var t := Theme.new()
	t.set_constant("shadow_outline_size", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 0)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	return t


## A little air between the profiles and the rest of the list (not a button: the walks and the
## focus chain only see buttons).
func _group_gap() -> void:
	if _menu_box.get_child_count() == 0 or _menu_box.get_child(-1).has_meta("group_gap"):
		return
	var g := Control.new()
	g.set_meta("group_gap", true)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_box.add_child(g)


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


# --- Fit to the screen -------------------------------------------------------------------
# [v6screens] A short screen (interface scale 1.25 / 1.5) or a long list (a row per played
# profile) gets the tighter sizes of DENSITY, so Quit and the footer stay on screen
# (tools/ui_audit.gd, tools/title_walk.gd). The song tag hides when it would run into the band.

var _fit_refs: Dictionary = {}


func _fit_title() -> void:
	if _ui == null or _menu_box == null or _fit_refs.is_empty():
		return
	var h: float = _ui.size.y
	for i: int in DENSITY.size():
		_apply_density(i)
		if _main.get_combined_minimum_size().y <= h + 0.5:
			break
	_fit_band()
	_fit_song()


func _apply_density(i: int) -> void:
	_density = i
	var d: Dictionary = DENSITY[i]
	_main.add_theme_constant_override("margin_left", int(d["ml"]))
	_main.add_theme_constant_override("margin_top", int(d["mt"]))
	_main.add_theme_constant_override("margin_bottom", int(d["mb"]))
	var title: Label = _fit_refs["title"]
	var wf: Font = _word_font(int(d["track"]))
	var ws: int = int(d["word"])
	title.add_theme_font_override("font", wf)
	title.add_theme_font_size_override("font_size", ws)
	# The label's box ends under the descenders; the rule sits a measured step under the baseline.
	(_fit_refs["rule_gap"] as Control).custom_minimum_size.y = maxf(0.0, float(d["rule"]) - wf.get_descent(ws))
	var tagline: Label = _fit_refs["tagline"]
	tagline.visible = bool(d["tagline"])
	var ts: int = int(d["tag"])
	tagline.add_theme_font_size_override("font_size", ts)
	var tl := TextLine.new()
	tl.add_string(tagline.text, tagline.get_theme_font("font"), ts)
	(_fit_refs["tag_gap"] as Control).custom_minimum_size.y = maxf(0.0, float(d["tagap"]) - (tl.get_line_ascent() - CAP_EM * ts)) if tagline.visible else 0.0
	(_fit_refs["spacer"] as Control).custom_minimum_size.y = float(d["gap"])
	for c: Node in _menu_box.get_children():
		if c.has_meta("group_gap"):
			(c as Control).custom_minimum_size.y = float(d["group"])
	for b: Button in _items:
		_size_item(b, d)
	(_fit_refs["foot_gap"] as Control).custom_minimum_size.y = float(d["foot"])
	var footer: Control = _fit_refs["footer"]
	(_fit_refs["hints"] as Control).visible = bool(d["hints"])
	(_fit_refs["version"] as Control).visible = bool(d["version"])
	footer.visible = bool(d["hints"]) or bool(d["version"])
	(_fit_refs["foot_gap"] as Control).visible = footer.visible
	_fit_subs()


## A row's layout from its fonts: `pad` of air above the name's caps and under the last
## baseline, the second line a measured step under the name. The button centres its text in
## the content box, which is never shorter than the font's full height (the CJK fallbacks make
## that taller than Barlow's own), so the margins are worked out from both.
func _size_item(b: Button, d: Dictionary) -> void:
	var fs: int = int(d["prim"]) if bool(b.get_meta("primary", false)) else int(d["item"])
	b.add_theme_font_size_override("font_size", fs)
	var font: Font = b.get_theme_font("font")
	var pad: float = float(d["pad"])
	var tl := TextLine.new()
	tl.add_string(b.text, font, fs)
	var asc: float = tl.get_line_ascent()
	var desc: float = tl.get_line_descent()
	var fh: float = maxf(font.get_height(fs), asc + desc)
	var mt: float = maxf(0.0, pad + CAP_EM * fs - asc - (fh - asc - desc) * 0.5)
	var base: float = mt + (fh - asc - desc) * 0.5 + asc  # the name's baseline
	var hh: float = base + pad
	var l: Label = b.get_meta("sub_label") as Label if b.has_meta("sub_label") else null
	if l != null:
		var ss: int = int(d["sub"])
		l.add_theme_font_size_override("font_size", ss)
		var sf: Font = l.get_theme_font("font")
		var sl := TextLine.new()
		sl.add_string(l.text, sf, ss)
		var sub_base: float = base + 0.4 * fs + CAP_EM * ss
		var top: float = sub_base - sl.get_line_ascent()
		var bottom: float = top + maxf(sf.get_height(ss), sl.get_size().y)
		hh = maxf(sub_base + pad, bottom)
		l.offset_top = top
		l.offset_bottom = bottom
	hh = ceilf(hh)
	var sb: StyleBoxEmpty = b.get_meta("sb")
	sb.content_margin_left = SUB_PAD_L
	sb.content_margin_right = SUB_PAD_R
	sb.content_margin_top = mt
	sb.content_margin_bottom = maxf(0.0, hh - mt - fh)
	b.custom_minimum_size.y = hh
	b.update_minimum_size()


## The wordmark's face: Barlow SemiBold with the given tracking and no fallbacks (the CJK ones
## would make its line box a third taller and push the rule away from the letters).
static var _word_fonts: Dictionary = {}


static func _word_font(track: int) -> Font:
	if not _word_fonts.has(track):
		var src: Font = load(str(UITheme.FACES["semibold"])) as Font
		var f: Font = src
		if src is FontFile:
			f = (src as FontFile).duplicate() as FontFile
			(f as FontFile).fallbacks = []
		var v := FontVariation.new()
		v.base_font = f
		v.spacing_glyph = track
		_word_fonts[track] = v
	return _word_fonts[track]


## The band behind the column: as wide as the column plus some air.
func _fit_band() -> void:
	var d: Dictionary = DENSITY[_density]
	_scrim.offset_right = roundf(float(d["ml"]) + _col.get_combined_minimum_size().x + float(d["band"]))


## [v8ui] Owner item 76: the Continue line ("Verdance · 51m · 1.75K cubes · 8 Nov 19:30") ran out of
## the fixed 340 px button: the line is a free child Label of the Button, so nothing sized the
## button to it. Now a second line may be as wide as the column the wordmark sets (the rows,
## the rule and the plate then share one right edge; at least BTN_W, at most SUB_MAX_W); a line
## that doesn't fit drops its tail parts (the clock, then the date) and only as the last resort
## is cut with an ellipsis.
const BTN_W: float = 240.0
const SUB_MAX_W: float = 560.0
const SUB_PAD_L: float = 20.0
const SUB_PAD_R: float = 16.0


func _fit_subs() -> void:
	var word_w: float = (_fit_refs["title"] as Control).get_combined_minimum_size().x
	var max_w: float = clampf(word_w + SUB_PAD_L, BTN_W, SUB_MAX_W)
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
	var song: TitleSongTag = _fit_refs.get("song") as TitleSongTag
	if song == null or _ui == null or song.get_child_count() == 0:
		return
	var d: Dictionary = DENSITY[_density]
	song.place(float(d["mb"]) + 6.0, float(d["mb"]))  # its foot on the footer's line
	var fits: bool = _ui.size.x - (float(d["mb"]) + 6.0) - song.plate_width() > _scrim.offset_right + 24.0
	fits = fits and _list_open()  # not peeking out from under Settings or the Profiles page
	if song.visible != fits:
		song.visible = fits


# --- The list ---------------------------------------------------------------------------

## A list item: its name, and an optional second line in a smaller, quieter face. `sub` is the
## line, or a list of versions of it from longest to shortest (_fit_subs). `primary`: Continue /
## Play, a size up and a weight heavier.
func _menu_button(text: String, cb: Callable, sub: Variant = "", primary: bool = false) -> Button:
	var subs: Array = sub if sub is Array else ([sub] if str(sub) != "" else [])
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("primary", primary)
	b.set_meta("own_focus_ring", true)  # the focus plate under the list draws it (UIAudit)
	b.add_theme_font_override("font", UITheme.face("semibold" if primary else "medium"))
	var sb := StyleBoxEmpty.new()  # margins per density (_size_item)
	b.set_meta("sb", sb)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", ITEM_INK)
	b.add_theme_color_override("font_hover_color", ITEM_INK_ON)
	b.add_theme_color_override("font_focus_color", ITEM_INK_ON)
	b.add_theme_color_override("font_pressed_color", UITheme.GOLD)
	b.add_theme_color_override("font_hover_pressed_color", UITheme.GOLD)
	if not subs.is_empty():
		var l := UITheme.label(str(subs[0]), 15, SUB_INK)
		l.add_theme_font_override("font", UITheme.face("regular"))
		l.set_anchors_preset(Control.PRESET_TOP_WIDE)  # offsets from the top (_size_item)
		l.offset_left = SUB_PAD_L
		l.offset_right = -SUB_PAD_R  # [v8ui] never past the button's right edge
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)
		b.set_meta("sub_label", l)
		b.set_meta("sub_variants", subs)
	b.pressed.connect(func() -> void:
		UISfx.play(&"confirm")  # [menus] the interface's own quiet sounds (audio/ui_sfx.gd)
		cb.call())
	b.mouse_entered.connect(func() -> void:  # hover is focus: one highlighted item, mouse or pad
		if not _leaving and b.is_visible_in_tree() and not b.has_focus() and _main.process_mode != Node.PROCESS_MODE_DISABLED:
			_focus_quiet(b))
	b.focus_entered.connect(_on_item_focus.bind(b, true))
	b.focus_exited.connect(_on_item_focus.bind(b, false))
	_menu_box.add_child(b)
	_items.append(b)
	return b


func _on_item_focus(b: Button, on: bool) -> void:
	if b.has_meta("sub_label"):
		(b.get_meta("sub_label") as Label).add_theme_color_override("font_color", SUB_INK_ON if on else SUB_INK)
	if on and not _quiet_focus and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		UISfx.play(&"focus")  # the d-pad / arrows moved it ([menus] a click's focus: its confirm only)


## Moves the focus without the blip (start, back from a sub-screen, mouse hover).
func _focus_quiet(b: Control) -> void:
	if b == null or not is_instance_valid(b) or not b.is_inside_tree():
		return
	_quiet_focus = true
	b.grab_focus()
	_quiet_focus = false


## The list item that has the focus, or null.
func _focused_item() -> Button:
	if _main == null or not _main.is_visible_in_tree():
		return null
	var f: Control = get_viewport().gui_get_focus_owner()
	return f as Button if f != null and f.get_parent() == _menu_box else null


func _chain_focus(list: Array[Button]) -> void:
	for i: int in list.size():
		var b: Button = list[i]
		b.focus_neighbor_top = b.get_path_to(list[wrapi(i - 1, 0, list.size())])
		b.focus_neighbor_bottom = b.get_path_to(list[wrapi(i + 1, 0, list.size())])
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)


## The faint graphite plate and slim amber marker under the focused item. It glides to the next
## item (an ease-out, no overshoot; a jump with reduced motion) and fades when the focus leaves
## the list.
class FocusPlate extends Control:
	var _cur := Rect2()
	var _a: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func step(b: Button, delta: float, snap: bool) -> void:
		var want: float = 0.0
		if b != null:
			var r := Rect2(b.position, b.size)  # the list sits at this control's origin
			want = b.modulate.a
			if _a <= 0.01 or snap:
				_cur = r
			else:
				var k: float = 1.0 - exp(-delta * 20.0)
				_cur = Rect2(_cur.position.lerp(r.position, k), _cur.size.lerp(r.size, k))
				if _cur.position.distance_to(r.position) < 0.25 and absf(_cur.size.y - r.size.y) < 0.25:
					_cur = r
		var a: float = want if (snap or want > _a) else move_toward(_a, want, delta * 6.0)
		if a != _a or b != null:
			_a = a
			queue_redraw()

	func _draw() -> void:
		if _a <= 0.01:
			return
		draw_rect(_cur, Color(PLATE, PLATE.a * _a))
		draw_rect(Rect2(_cur.position, Vector2(MARKER_W, _cur.size.y)), Color(UITheme.GOLD, _a))


# --- Entrance ---------------------------------------------------------------------------

## Who comes in when: the wordmark, its rule drawing in, the tagline, then each item with a
## short stagger, then the footer. Wall clock (as the intro fade): the first frames can be slow.
func _plan_entrance() -> void:
	var calm: bool = Settings.reduced_motion
	_enter.clear()
	if DevHooks.has("ui-audit"):
		return  # the layout audit samples the screen right after the scene's long first frame: no entrance
	var at: float = 0.5  # (the black intro fade is mostly gone by then: it ends at 1.1 s)
	_enter.append([_fit_refs["title"], at, 0.0, "fade"])
	_enter.append([_fit_refs["rule"], at + 0.12, 0.0, "fade" if calm else "rule"])
	_enter.append([_fit_refs["tagline"], at + 0.22, 0.0, "fade"])
	if _fit_refs.has("demo"):
		_enter.append([_fit_refs["demo"], at + 0.26, 0.0, "fade"])
	at += 0.3
	for b: Button in _items:
		_enter.append([b, at, 0.0 if calm else -14.0, "slide"])
		at += 0.0 if calm else 0.045
	_enter.append([_fit_refs["footer"], at + 0.12, 0.0, "fade"])
	_enter_end = at + 0.12 + ENTER_S + 0.05
	_step_entrance(0.0)


const ENTER_S: float = 0.34


func _step_entrance(s: float) -> void:
	for e: Array in _enter:
		var c: Control = e[0]
		if not is_instance_valid(c):
			continue
		var k: float = clampf((s - float(e[1])) / ENTER_S, 0.0, 1.0)
		var t: float = 1.0 - pow(1.0 - k, 3.0)  # ease out, no overshoot
		c.modulate.a = t
		match str(e[3]):
			"slide":
				c.position.x = float(e[2]) * (1.0 - t)  # (rows sit at x 0 in their box)
			"rule":
				c.scale.x = maxf(t, 0.001)


func _end_entrance() -> void:
	for e: Array in _enter:
		var c: Control = e[0]
		if is_instance_valid(c):
			c.modulate.a = 1.0
			c.scale = Vector2.ONE
	_enter.clear()
	_menu_box.queue_sort()  # the rows back on the box's own places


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
		_picker._use(n)
		if ProfilePicker.start_new_game():
			_go(true)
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
	_picker.open_picker()


func _on_profiles_closed(changed: bool) -> void:
	if changed:  # another profile is active now: rebuild the menu (Continue, summaries)
		get_tree().reload_current_scene()
		return
	_on_sub_closed(4)


func _open_settings(tab: int = -1) -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.visible = false
	_scrim.visible = false  # the panel dims the whole screen itself
	if tab >= 0:
		_settings.open_panel_at(tab)
	else:
		_settings.open_panel()


func _open_credits() -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.visible = false
	_scrim.visible = false
	_credits.visible = true
	_credits.modulate.a = 0.0
	create_tween().tween_property(_credits, "modulate:a", 1.0, 0.2)
	(_credits.get_meta("back") as Button).call_deferred("grab_focus")


## Back from a sub-screen (1 = credits, 2 = settings, 4 = profiles): refocus the item that opened it.
func _on_sub_closed(which: int) -> void:
	_credits.visible = false
	_main.process_mode = Node.PROCESS_MODE_INHERIT
	_main.visible = true
	_scrim.visible = true
	var target: Button = _first_btn
	if which == 2 and _settings_btn:
		target = _settings_btn
	elif which == 4 and _profiles_btn:  # [worlds2]
		target = _profiles_btn
	_focus_quiet(target)


## Is the list itself up (no sub-screen over it)?
func _list_open() -> bool:
	return _main != null and _main.visible and _main.process_mode != Node.PROCESS_MODE_DISABLED \
		and not (_credits != null and _credits.visible) and not (_settings != null and _settings.is_open) \
		and not (_picker != null and _picker.visible)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or _ui == null:
		return
	if event.is_action_pressed("ui_cancel"):
		if _credits.visible:
			UISfx.play(&"back")  # [menus]
			_on_sub_closed(1)
			get_viewport().set_input_as_handled()
		elif _list_open() and _quit_btn != null and not _quit_btn.has_focus():
			# [menus] Back on the title's own list goes to Quit (it never quits by itself).
			UISfx.play(&"back")
			_focus_quiet(_quit_btn)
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
	back.pressed.connect(func() -> void:
		UISfx.play(&"back")  # [menus]
		_on_sub_closed(1))
	UITheme.juice(back, 1.02)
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
