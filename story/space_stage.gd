class_name SpaceStage
extends SubViewportContainer
## A self-contained little film set for the story cinematics that happen off Verdance: its own
## 3D world in a SubViewport (so the game's sky, fog and lights stay untouched), shown full screen
## under the cinematic letterbox. Holds three sets, one visible at a time:
##   "space"  : starfield, Verdance below, the ark Cradle, meteors, the cargo pod.
##   "vault"  : the Cradle's seed vault, a small round room of glowing seed drawers (Lumi + tray).
##   "garden" : the ark's garden deck under the glass dome (a warm memory).
## A fourth, "planet", is only built when asked for (`only`): the stars and an empty root, for a scene that
## brings its own globe (ui/credits_roll.gd).
## Free it to drop everything; nothing outside it is touched.

const PLANET_R := 420.0
## [v9intro] The glow shell's radius over the planet's (the shader needs the same number).
const ATMO_K := 1.07
const VAULT_AT := Vector3(0, 0, 4000)
const GARDEN_AT := Vector3(0, 4000, 0)  # above the centre: the plants take "up" from it (plants/flora.gdshader)

var vp: SubViewport
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var planet: MeshInstance3D
var atmo: MeshInstance3D
var ark: CradleShip
var pod: Node3D
var lumi: PatchModel
var tray: Node3D
var vault_pod: Node3D
var alarm_light: SpotLight3D
## Camera shake amount (decays).
var shake: float = 0.0

var _sets: Dictionary = {}
var _set: String = ""
var _from := Transform3D()
var _to := Transform3D()
var _dur: float = 1.0
var _ct: float = 0.0
var _fov_from: float = 50.0
var _fov_to: float = 50.0
var _fx: Array[Dictionary] = []
var _planet_mat: ShaderMaterial
var _alarm: float = 0.0
var _t: float = 0.0
var _vault_lights: Array[OmniLight3D] = []
var _leaf_mat: StandardMaterial3D
var _leaf_mesh: ArrayMesh
## The Cradle's reply never cuts inside or follows a pod. Choose before entering the tree.
var orbit_only := false
## Build this one set and no other ("" = all three). Choose before entering the tree.
var only := ""
## In play a whole stage in one frame stopped the game for 3 s on the second MacBook (most of it: thinning the
## vault's plants). With this on, _ready() makes the empty stage alone and raise() builds the sets over many
## frames; has_set() says which stand. Choose before entering the tree (Cine.prepare_stage does).
var in_pieces := false
var _built: Array[String] = []
var _pano: PanoramaSkyMaterial
## [v9intro] Warm bounce light off the planet (fills the ark's belly, which was black on black).
var fill: DirectionalLight3D
## [v9intro] Drifting specks around the camera in the space set: they give speed and depth to a
## shot (stars are too far to move). motes_on shows them; they hang still in space (a moving
## camera streams past them) unless motes_vel gives them a speed of their own, in m/s.
var motes_vel := Vector3.ZERO
var motes_on: bool = false
var _motes: MultiMeshInstance3D
var _mote_pos: PackedVector3Array = PackedVector3Array()
const MOTES: int = 110
const MOTE_BOX: float = 46.0
const GLOW_SHADER := preload("res://art/shaders/cine_glow.gdshader")
## Twice the pixels, as two samples each did.
const PLAY_SCALE: float = 1.4
const PUFF_SHADER := preload("res://art/shaders/cine_puff.gdshader")
const TRAIL_SHADER := preload("res://art/shaders/cine_trail.gdshader")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Godot makes pipelines ahead only for the project's own antialiasing (none). A stage with another kind
	# makes each of its own in the frame that first draws it: the film does that behind the loading screen,
	# but in play it stopped the game for 0.65 s. There FXAA alone smooths the edges, or on the high presets
	# more pixels do.
	if not in_pieces:
		vp.msaa_3d = Viewport.MSAA_2X
	elif Settings.quality >= Settings.Quality.HIGH:
		vp.scaling_3d_scale = PLAY_SCALE
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if RenderingServer.get_current_rendering_method() != "gl_compatibility" else Viewport.SCREEN_SPACE_AA_DISABLED  # [qafix] QA #35
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_pano = PanoramaSkyMaterial.new()
	_pano.energy_multiplier = 1.0  # [g9film] the stars are drawn with their own range now (_stars)
	sky.sky_material = _pano
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.45)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0  # [g8film] was 1.15: the ark's deck clipped to flat white
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	env.set_meta("own_look", true)  # the quality preset leaves it alone (Settings.apply_quality_to_tree)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.05
	cam.far = 6000.0
	vp.add_child(cam)
	cam.current = true
	_build_lights()
	if in_pieces:
		return
	_pano.panorama = _stars()
	for id: String in _wanted():
		_build(id)
	show_set(_wanted()[0])


func _wanted() -> Array[String]:
	if only != "":
		return [only]
	return ["space"] if orbit_only else ["space", "vault", "garden"]


## Builds the sets over many frames, out of sight; for a stage that is `in_pieces`. The caller goes on
## meanwhile and looks at has_set(). Freeing the stage ends it.
func raise() -> void:
	var img: Array[Image] = []
	var task: int = BuildBudget.add_task(_paint_stars.bind(img), "stars")
	while BuildBudget.running(task):
		await StoryScene.frame(self)
	_pano.panorama = ImageTexture.create_from_image(img[0])
	await _piece()
	for id: String in _wanted():
		if id == "vault":
			for plant: Array in VAULT_PLANTS + [VAULT_CAN]:
				if AssetLib.has_model(str(plant[0])):
					await AssetLib.lite_ahead(str(plant[0]), int(plant[2]))
		await _build(id)
		if _set == "":
			show_set(id)
		await _piece()


func has_set(id: String) -> bool:
	return id in _built


func _build(id: String) -> void:
	match id:
		"space":
			await _build_space()
		"vault":
			await _build_vault()
		"garden":
			await _build_garden()
		"planet":
			_new_set("planet")
	_sets[id].visible = _set == id
	_built.append(id)


## Between two pieces of a set: the next frame when the stage is built in pieces, else nothing at all.
func _piece() -> void:
	if in_pieces:
		await StoryScene.frame(self)


## The empty root of a set, hidden until the set stands.
func _new_set(id: String, at := Vector3.ZERO) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.visible = false
	vp.add_child(root)
	_sets[id] = root
	return root


# --- Sets ------------------------------------------------------------------------------

## [v11film] Drawing on or off: the opening film builds the stage behind the loading screen and
## only starts drawing it when the film starts.
func set_live(on: bool) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## [v11film] One frame of the vault in its worst state (broken glass, wind, alarm), seen wide:
## drawn under the film's first black frames so its shaders are ready before the first cut to it.
func warm_view(step: int) -> void:
	show_set("vault")
	vault_wind = 1.0
	vault_breach = 1.0 if step > 0 else 0.0
	set_alarm(1.0 if step > 0 else 0.0)
	lumi.visible = true
	set_cam(Transform3D(Basis(), VAULT_AT + Vector3(-3.6, 2.2, -3.2)).looking_at(VAULT_AT + Vector3(0.6, 0.9, 1.6), Vector3.UP), 70.0)


func show_set(id: String) -> void:
	_set = id
	for k: String in _sets:
		(_sets[k] as Node3D).visible = k == id
	sun.visible = id != "vault"
	if fill:
		fill.visible = id == "space"
	match id:
		"space":
			# [g9film] One strong key (the sun) and a dim warm fill (the planet's bounce, see `fill`);
			# almost no ambient, so the shadow side of the ark and the planet's night side stay dark.
			env.background_energy_multiplier = 1.0
			# [g8film] One hard key and a deep shadow side, the planet's warm bounce from below as the
			# only fill (the hull was lit evenly white and clipped in the close shot of the dome).
			env.ambient_light_energy = 0.1
			env.adjustment_saturation = 1.05
			sun.light_energy = 1.55
			sun.light_color = Color(1.0, 0.95, 0.88)
		"vault":
			env.background_energy_multiplier = 1.0  # [v11film] the stars and the planet through the glass
			env.ambient_light_color = Color(0.3, 0.36, 0.42)
			env.ambient_light_energy = 0.4
		"garden":
			env.background_energy_multiplier = 0.6
			# A bright morning: a warm, low sun from the side and the dome's own daylight. (It was the picture
			# of a dark evening, with the memory's brown edge over it.)
			env.ambient_light_color = Color(0.86, 0.88, 0.84)
			env.ambient_light_energy = 1.3
			sun.light_energy = 3.0
			sun.light_color = Color(1.0, 0.88, 0.7)
			sun.rotation_degrees = Vector3(-34, 82, 0)


## [g9film] The sun's light travels along `dir` (world space); the planet's air glows on the side
## it lights. Each space shot can set its own (a film cheats its key light per shot).
const SUN_DIR := Vector3(-0.72, -0.41, -0.56)
var _atmo_mat: ShaderMaterial


func set_sun(dir: Vector3) -> void:
	var d: Vector3 = dir.normalized()
	var up: Vector3 = Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	sun.global_basis = Basis.looking_at(d, up)
	if _atmo_mat:
		_atmo_mat.set_shader_parameter("sun_dir", -d)


## [g9film] The fill (the planet's warm bounce) travels along `dir`; Vector3.ZERO puts it back
## under the ark, shining up.
func set_fill(dir: Vector3) -> void:
	if dir.length() < 0.01:
		fill.rotation_degrees = Vector3(62, -150, 0)
		return
	var d: Vector3 = dir.normalized()
	fill.global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)


func _build_lights() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, 52, 0)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200.0
	vp.add_child(sun)
	fill = DirectionalLight3D.new()  # [v9intro] planet bounce, from below
	fill.rotation_degrees = Vector3(62, -150, 0)
	fill.light_color = Color(0.85, 0.66, 0.5)
	fill.light_energy = 0.3
	fill.shadow_enabled = false
	fill.light_cull_mask = 1
	vp.add_child(fill)


func _build_space() -> void:
	var root: Node3D = _new_set("space")
	_build_motes(root)
	planet = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = PLANET_R
	sm.height = PLANET_R * 2.0
	sm.radial_segments = 128
	sm.rings = 64
	planet.mesh = sm
	_planet_mat = ShaderMaterial.new()
	_planet_mat.shader = preload("res://art/shaders/space_planet.gdshader")
	planet.material_override = _planet_mat
	planet.position = Vector3(0, -PLANET_R - 60.0, -120.0)
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.layers = 4  # [g9film] the planet's own bounce (`fill`) does not light the planet
	root.add_child(planet)
	atmo = MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = PLANET_R * ATMO_K
	am.height = PLANET_R * ATMO_K * 2.0
	am.radial_segments = 128
	am.rings = 64
	atmo.mesh = am
	var amat := ShaderMaterial.new()
	amat.shader = preload("res://art/shaders/space_atmosphere.gdshader")
	amat.set_shader_parameter("shell", ATMO_K)
	amat.set_shader_parameter("strength", 0.94)
	amat.set_shader_parameter("tint", Color(0.24, 0.62, 1.0))
	amat.set_shader_parameter("sun_dir", sun.global_basis.z)
	_atmo_mat = amat
	atmo.material_override = amat
	atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(atmo)
	await _piece()
	ark = CradleShip.new()
	ark.in_pieces = in_pieces
	root.add_child(ark)
	if in_pieces:
		await ark.build()
	if orbit_only:
		return
	pod = Intro.build_pod()
	(pod.get_node("Scorch") as Node3D).visible = false
	pod.visible = false
	root.add_child(pod)


## The root node of a set ("space", "vault", "garden").
func root_of(id: String) -> Node3D:
	return _sets.get(id) as Node3D


func set_planet_green(g: float) -> void:
	_planet_mat.set_shader_parameter("green", g)


func set_fall_detail(on: bool) -> void:
	_planet_mat.set_shader_parameter("falling", on)


## [v11film] The seed vault is the inside of the ark's garden dome (the one on its back in the
## space set): a round glass room under white ribs, with the dead planet filling the glass on one
## side. It was a black void with tiles floating in it. In it: planting beds of real plants (ferns,
## shrubs, saplings, flowers), two warm garden lamps, a low wall of softly lit seed drawers, a
## planter table in the middle with the tray of seedlings under a grow lamp, a watering can, and
## the drop pod standing in its bay. `vault_breach` breaks the glass, `vault_wind` drags
## everything loose toward the hole and bends the plants, `vault_power` dims the lamps.
const VAULT_R: float = 5.2
const VAULT_SY: float = 0.86
## Where the storm breaks the glass, from the room's middle.
const VAULT_HOLE := Vector3(0.62, 0.55, -0.56)
var vault_breach: float = 0.0
var vault_wind: float = 0.0
var vault_power: float = 1.0
var vault_planet: MeshInstance3D
var _vault_dome: ShaderMaterial
var _vault_plants: Array[Node3D] = []
var _vault_lamps: Array[OmniLight3D] = []
var _vault_lamp_mats: Array[StandardMaterial3D] = []
var _vault_leaves: CPUParticles3D
var _vault_mist: CPUParticles3D
var _vault_drawers: Array[StandardMaterial3D] = []
var _grow_light: OmniLight3D
const GROW := Color(1.0, 0.9, 0.76)
var _grow_pendant: Node3D


func _build_vault() -> void:
	var root: Node3D = _new_set("vault", VAULT_AT)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.13, 0.15)
	dark.metallic = 0.4
	dark.roughness = 0.45
	# [g8film] The game's materials (docs/ART_DIRECTION.md 2, 3): shell white paint with grime from
	# the floor up, graphite frames, one service-orange band. It was three flat clean colours.
	var white: ShaderMaterial = panel_mat(0.0, 0.9, 0.5)
	var wall_m: ShaderMaterial = panel_mat(-0.5, 0.5, 0.7)
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.11, 0.085, 0.065)
	soil.roughness = 1.0
	var orange := StandardMaterial3D.new()
	orange.albedo_color = Color(0.82, 0.44, 0.15)
	orange.roughness = 0.55
	# Floor: a deck of plates, a lit ring round the middle, a walkway to the pod bay and the glass.
	var deck := StandardMaterial3D.new()
	deck.albedo_color = Color(0.3, 0.32, 0.35)
	deck.roughness = 0.6
	deck.metallic = 0.3
	# [g8film] The whole floor is deck plate a shade under the walkway (it was near black: Lumi's
	# own light drew a blue square on the one plate that could take light).
	var under := StandardMaterial3D.new()
	under.albedo_color = Color(0.27, 0.29, 0.32)
	under.roughness = 0.6
	under.metallic = 0.3
	var floor_mi := _mesh(root, ProcMesh.cyl(VAULT_R + 0.3, VAULT_R + 0.3, 0.2, 48), under, Vector3(0, -0.1, 0))
	floor_mi.name = "Floor"
	_mesh(root, ProcMesh.cyl(1.9, 1.9, 0.03, 40), deck, Vector3(0, 0.012, 0))
	for z: float in [2.6, -2.6]:
		var path := _mesh(root, ProcMesh.box(Vector3(1.5, 0.03, 3.4)), deck, Vector3(0, 0.012, z))
		path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := _mesh(root, ProcMesh.torus(1.86, 1.94, 48, 6), Mats.lamp(Color(0.86, 0.93, 0.9), 0.7), Vector3(0, 0.03, 0))
	ring.scale = Vector3(1, 0.3, 1)
	# The low wall the glass stands on, with a tangerine cap and rows of seed drawers.
	var wall := CylinderMesh.new()
	wall.top_radius = VAULT_R + 0.05
	wall.bottom_radius = VAULT_R + 0.05
	wall.height = 1.0
	wall.radial_segments = 48
	wall.cap_top = false
	wall.cap_bottom = false
	wall.flip_faces = true
	_mesh(root, wall, wall_m, Vector3(0, 0.5, 0))
	var cap := _mesh(root, ProcMesh.torus(VAULT_R - 0.08, VAULT_R + 0.12, 64, 6), orange, Vector3(0, 1.0, 0))
	cap.scale = Vector3(1, 0.6, 1)
	# [g9film] The low wall is a plain planter wall: warm-white panels between the dome's ribs, a
	# shadow line under the cap with a soft warm light strip in it, and a dark kick plate at the
	# floor. (It was three rows of drawer fronts with pull bars and status lights all the way round,
	# which read as filing cabinets.)
	var seam := StandardMaterial3D.new()
	seam.albedo_color = Color(0.3, 0.31, 0.32)
	seam.roughness = 0.6
	var kick := _mesh(root, ProcMesh.torus(VAULT_R - 0.04, VAULT_R + 0.03, 96, 4), seam, Vector3(0, 0.06, 0))
	kick.scale = Vector3(1, 1.2, 1)
	kick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var strip_m: StandardMaterial3D = Mats.lamp(Color(1.0, 0.84, 0.62), 0.6)  # warm: no green lamps on machines (docs/ART_DIRECTION.md)
	strip_m.albedo_color = Color(0.9, 0.85, 0.78)
	_vault_drawers.append(strip_m)
	var strip := _mesh(root, ProcMesh.torus(VAULT_R - 0.035, VAULT_R + 0.0, 96, 4), strip_m, Vector3(0, 0.86, 0))
	strip.scale = Vector3(1, 0.5, 1)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var post_xf: Array = []
	for col: int in 16:
		var a: float = TAU * (col + 0.5) / 16.0
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.34:
			continue  # the pod bay
		post_xf.append(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * (VAULT_R - 0.02) + Vector3(0, 0.5, 0)))
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 1.0, 0.05)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = post_xf.size()
	for i: int in post_xf.size():
		mm.set_instance_transform(i, post_xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = seam
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	# The glass dome (the ark's own dome shader, seen from inside) and the world outside it.
	_vault_dome = CradleShip.dome_material()
	_vault_dome.set_shader_parameter("ribs_round", 16.0)
	_vault_dome.set_shader_parameter("ribs_up", 4.0)
	_vault_dome.set_shader_parameter("rib_w", 0.008)
	_vault_dome.set_shader_parameter("rib", Color(0.2, 0.21, 0.23))  # graphite frames against the sky
	_vault_dome.set_shader_parameter("hole_dir", VAULT_HOLE)
	_vault_dome.set_shader_parameter("hole_size", 0.42)
	var glass := _mesh(root, CradleShip.dome_mesh(VAULT_R, VAULT_SY, 64, 16), _vault_dome, Vector3(0, 1.0, 0))
	glass.name = "Glass"
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vault_planet = MeshInstance3D.new()
	var psm := SphereMesh.new()
	psm.radius = PLANET_R
	psm.height = PLANET_R * 2.0
	psm.radial_segments = 96
	psm.rings = 48
	vault_planet.mesh = psm
	vault_planet.material_override = _planet_mat
	vault_planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vault_planet.layers = 2
	vault_planet.position = Vector3(40, -250, -540)
	root.add_child(vault_planet)
	var vsun := DirectionalLight3D.new()  # lights the planet outside the glass, and nothing else
	vsun.rotation_degrees = Vector3(-38, -28, 0)
	vsun.light_energy = 2.0
	vsun.light_color = Color(1.0, 0.95, 0.88)
	vsun.light_cull_mask = 2
	root.add_child(vsun)
	await _piece()
	# Planting beds: two crescents left and right of the walkway, edged in white, full of plants.
	_build_beds(root, soil, white)
	await _piece()
	# The planter table in the middle, the tray on it, the grow lamp over it.
	_mesh(root, ProcMesh.cyl(0.36, 0.5, 0.74, 24), white, Vector3(0, 0.37, 0))
	_mesh(root, ProcMesh.cyl(0.52, 0.52, 0.07, 24), white, Vector3(0, 0.775, 0))
	var lip := _mesh(root, ProcMesh.torus(0.5, 0.535, 32, 6), dark, Vector3(0, 0.79, 0))  # [g9film] graphite, not a second orange
	lip.scale = Vector3(1, 0.5, 1)
	tray = build_tray()
	tray.position = Vector3(0, 0.81, 0)
	root.add_child(tray)
	var arm := StandardMaterial3D.new()
	arm.albedo_color = Color(0.75, 0.76, 0.77)
	arm.roughness = 0.4
	arm.metallic = 0.5
	# The grow lamp hangs on a cable from the dome's crown (it stood on a pole that crossed Lumi's
	# face in the close shots at the table); in the storm the wind swings it toward the hole.
	_grow_pendant = Node3D.new()
	_grow_pendant.name = "GrowLamp"
	_grow_pendant.position = Vector3(0.04, 5.3, -0.02)
	root.add_child(_grow_pendant)
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(0.1, 0.11, 0.12)
	cable.roughness = 0.6
	_mesh(_grow_pendant, ProcMesh.cyl(0.006, 0.006, 3.36, 5), cable, Vector3(0, -1.68, 0))
	_mesh(_grow_pendant, ProcMesh.cyl(0.07, 0.2, 0.12, 16), white, Vector3(0, -3.43, 0))
	var bulb_m: StandardMaterial3D = Mats.lamp(Color(1.0, 0.82, 0.6), 1.3)
	_vault_lamp_mats.append(bulb_m)
	_mesh(_grow_pendant, ProcMesh.cyl(0.16, 0.16, 0.02, 16), bulb_m, Vector3(0, -3.5, 0))
	if AssetLib.has_model(str(VAULT_CAN[0])):
		var can := MeshInstance3D.new()
		can.mesh = AssetLib.model_mesh_lite(str(VAULT_CAN[0]), int(VAULT_CAN[2]))
		can.position = Vector3(-2.15, 0.0, 1.35)  # by the bed, clear of the close shots at the table
		can.rotation.y = 2.2
		can.scale = Vector3.ONE * (0.4 / maxf(0.1, AssetLib.model_aabb("watering_can_metal_01").size.y))
		root.add_child(can)
	# The drop pod in its bay, hatch open, facing the room: a hooded alcove in the wall.
	var hood := CylinderMesh.new()
	hood.top_radius = 1.5
	hood.bottom_radius = 1.5
	hood.height = 2.9
	hood.radial_segments = 28
	hood.cap_bottom = false
	hood.flip_faces = true
	var bay := _mesh(root, hood, dark, Vector3(0, 1.45, 4.25))
	bay.scale = Vector3(1, 1, 0.82)
	var bay_rim := _mesh(root, ProcMesh.torus(1.42, 1.56, 40, 6), Mats.lamp(Color(1.0, 0.7, 0.26), 0.35), Vector3(0, 0.03, 3.95))
	bay_rim.scale = Vector3(1, 0.3, 0.86)
	await _piece()
	vault_pod = Intro.build_pod()
	var gv: GlimBot = vault_pod.get_node_or_null(GlimDirector.STUCK_NAME) as GlimBot
	if gv:  # [v4calm] in the ark he's awake, perched on Lumi's pod; dark only after the fall
		gv.broken = false
		_matte(gv)
	(vault_pod.get_node("Scorch") as Node3D).visible = false
	vault_pod.position = Vector3(0, 0, 3.95)
	root.add_child(vault_pod)
	EscapePod.set_open(vault_pod, true)
	await _piece()
	var bay_lamp := OmniLight3D.new()
	bay_lamp.light_color = Color(1.0, 0.86, 0.7)  # [g8film] was orange: Glim and the pod read pink under it
	bay_lamp.light_energy = 0.7
	bay_lamp.omni_range = 3.0
	bay_lamp.position = Vector3(0, 2.5, 3.2)
	root.add_child(bay_lamp)
	_vault_lamps.append(bay_lamp)
	# Lights: the grow lamp's green over the tray, two warm garden lamps, a warm fill from the
	# planet's side, and a soft cool key with shadows.
	_grow_light = OmniLight3D.new()
	# [g8film] One warm lamp is the room's key and casts the shadows; the planet's bounce and a
	# little cool sky are the fill (it was a green lamp, two warm ones and a cool key at once).
	_grow_light.light_color = Color(1.0, 0.8, 0.56)
	_grow_light.light_energy = 2.6
	# Keep the hard contact shadows on the table. The outer wall has its own fill.
	_grow_light.omni_range = 3.5
	_grow_light.shadow_enabled = true
	_grow_light.position = Vector3(0, 1.75, 0)
	root.add_child(_grow_light)
	_vault_lights.append(_grow_light)
	for at: Vector3 in [Vector3(-2.9, 0, -1.6), Vector3(2.7, 0, 1.7)]:
		_mesh(root, ProcMesh.cyl(0.03, 0.045, 1.5, 8), arm, at + Vector3(0, 0.75, 0))
		var lm: StandardMaterial3D = Mats.lamp(Color(1.0, 0.82, 0.55), 1.3)
		_vault_lamp_mats.append(lm)
		_mesh(root, ProcMesh.cyl(0.057, 0.057, 0.09, 16), lm, at + Vector3(0, 1.535, 0))
		_mesh(root, ProcMesh.cyl(0.075, 0.142, 0.065, 20), dark, at + Vector3(0, 1.61, 0))
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.8, 0.52)
		o.light_energy = 0.6
		o.omni_range = 3.2
		o.position = at + Vector3(0, 1.6, 0)
		root.add_child(o)
		_vault_lamps.append(o)
		_vault_lights.append(o)
	var planet_fill := OmniLight3D.new()
	planet_fill.light_color = Color(0.68, 0.78, 0.94)
	planet_fill.light_energy = 1.25
	planet_fill.omni_range = 10.0
	planet_fill.position = Vector3(0.5, 2.2, -4.4)
	root.add_child(planet_fill)
	var key := OmniLight3D.new()
	key.light_color = Color(0.32, 0.82, 1.0)
	key.light_energy = 0.4
	key.omni_range = 9.0
	key.shadow_enabled = false
	key.position = Vector3(-1.4, 1.9, -1.35)
	root.add_child(key)
	_vault_lamps.append(key)
	alarm_light = SpotLight3D.new()
	alarm_light.light_color = Color(1.0, 0.45, 0.22)  # [g8film] emergency amber, not the hull's alarm red
	alarm_light.light_energy = 0.0
	alarm_light.spot_range = 9.0
	alarm_light.spot_angle = 52.0
	alarm_light.position = Vector3(0, 4.0, 2.4)
	root.add_child(alarm_light)
	_build_vault_wind(root)
	await _piece()
	lumi = PatchModel.new()
	root.add_child(lumi)
	lumi.position = Vector3(0, 0.15, -1.1)
	lumi.rotation.y = 0.0  # faces -Z by default; turned toward the tray by the cinematic


## Model, its size beside the others, and how many triangles are plenty for it.
const VAULT_PLANTS: Array[Array] = [["fern_02", 1.5, 2500], ["shrub_01", 1.0, 2500], ["shrub_02", 1.0, 2500], ["pine_sapling_small", 1.3, 2500],
	["periwinkle_plant", 1.6, 2000], ["flower_gazania", 1.5, 1500]]  # [g8film] no grass cards: cut down to a lite mesh they drew as flat green boards
const VAULT_CAN: Array = ["watering_can_metal_01", 1.0, 2500]


## The planting beds and what grows in them (each plant its own node, so the wind can bend it).
func _build_beds(root: Node3D, soil: StandardMaterial3D, _white: Material) -> void:
	var meshes: Array = []
	for k: Array in VAULT_PLANTS:
		if AssetLib.has_model(str(k[0])):
			meshes.append([AssetLib.model_mesh_lite(str(k[0]), int(k[2])), float(k[1])])
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# [g8film] Real planters: each bed is a raised graphite trough in nine straight lengths with
	# dark soil heaped a little over its rim. (The soil lay on the deck as flattened balls.)
	var trough := StandardMaterial3D.new()
	trough.albedo_color = Color(0.17, 0.18, 0.19)
	trough.roughness = 0.5
	trough.metallic = 0.5
	var trough_mesh := ProcMesh.rounded_box(Vector3(2.5, 0.34, 1.03), 0.045, 2)
	var bed_mesh := ProcMesh.rounded_box(Vector3(2.33, 0.06, 0.91), 0.025, 2)
	for side: float in [-1.0, 1.0]:
		for i: int in 9:
			var a: float = lerpf(-1.05, 1.05, i / 8.0)
			var c := Vector3(side * cos(a) * 3.45, 0.0, sin(a) * 3.45)
			var box := _mesh(root, trough_mesh, trough, c + Vector3(0, 0.17, 0))
			box.rotation.y = -a * side
			var mound := _mesh(root, bed_mesh, soil, c + Vector3(0, 0.334, 0))
			mound.rotation.y = box.rotation.y
			mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if meshes.is_empty():
			continue
		for i: int in 28:
			var a: float = lerpf(-1.04, 1.04, (i + rng.randf_range(-0.25, 0.25)) / 27.0)
			var r: float = rng.randf_range(2.75, 4.2)
			var m: Array = meshes[rng.randi() % meshes.size()]
			var aabb: AABB = (m[0] as Mesh).get_aabb()
			var want: float = rng.randf_range(0.74, 1.12) * float(m[1]) * (0.75 + 0.5 * (r - 2.5) / 2.0)
			# Sized by its height, but never wider than a bed plant should be (a flat grass patch
			# scaled by its height alone grew four metres across, into the close shots at the table).
			var sc: float = minf(want / maxf(0.2, aabb.size.y), 1.46 / maxf(0.2, maxf(aabb.size.x, aabb.size.z)))
			var plant := MeshInstance3D.new()
			plant.mesh = m[0]
			plant.position = Vector3(side * cos(a) * r, 0.36 - aabb.position.y * sc, sin(a) * r)
			plant.rotation.y = rng.randf() * TAU
			plant.scale = Vector3.ONE * sc
			plant.set_meta("rest", plant.basis)
			plant.set_meta("sway", rng.randf() * TAU)
			root.add_child(plant)
			_vault_plants.append(plant)


## What the breach drags toward the hole: torn leaves and a white mist of escaping air.
func _build_vault_wind(root: Node3D) -> void:
	var hole: Vector3 = vault_hole() - VAULT_AT
	var leaf_m := StandardMaterial3D.new()
	leaf_m.albedo_color = Color(0.3, 0.55, 0.22)
	leaf_m.roughness = 0.8
	leaf_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf_m.vertex_color_use_as_albedo = true
	var lq: ArrayMesh = torn_leaf_mesh(0.06)  # [g8film] a leaf's outline (it was a flat green rectangle)
	lq.surface_set_material(0, leaf_m)
	_vault_leaves = CPUParticles3D.new()
	_vault_leaves.mesh = lq
	_vault_leaves.amount = 90
	_vault_leaves.lifetime = 1.5
	_vault_leaves.local_coords = false
	_vault_leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_vault_leaves.emission_box_extents = Vector3(4.0, 0.4, 3.5)
	_vault_leaves.position = Vector3(0, 0.7, 0)
	_vault_leaves.direction = (hole - Vector3(0, 0.7, 0)).normalized()
	_vault_leaves.spread = 24.0
	_vault_leaves.initial_velocity_min = 3.0
	_vault_leaves.initial_velocity_max = 6.5
	_vault_leaves.gravity = (hole - Vector3(0, 0.7, 0)).normalized() * 5.0
	_vault_leaves.angular_velocity_min = -400.0
	_vault_leaves.angular_velocity_max = 400.0
	_vault_leaves.angle_max = 360.0
	_vault_leaves.scale_amount_min = 0.6
	_vault_leaves.scale_amount_max = 1.6
	var lg := Gradient.new()
	lg.set_color(0, Color(1, 1, 1, 0))
	lg.set_color(1, Color(1, 1, 1, 0))
	lg.add_point(0.15, Color(1, 1, 1, 1))
	lg.add_point(0.8, Color(1, 1, 1, 1))
	_vault_leaves.color_ramp = lg
	_vault_leaves.emitting = false
	_vault_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_vault_leaves)
	var mist_m := StandardMaterial3D.new()
	mist_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist_m.billboard_keep_scale = true
	mist_m.vertex_color_use_as_albedo = true
	mist_m.albedo_texture = EscapePod._soft_tex()
	mist_m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mq := QuadMesh.new()
	mq.size = Vector2.ONE
	mq.material = mist_m
	_vault_mist = CPUParticles3D.new()
	_vault_mist.mesh = mq
	_vault_mist.amount = 40
	_vault_mist.lifetime = 1.1
	_vault_mist.local_coords = false
	_vault_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_vault_mist.emission_sphere_radius = 2.6
	_vault_mist.position = Vector3(0.8, 1.6, -0.8)
	_vault_mist.direction = (hole - _vault_mist.position).normalized()
	_vault_mist.spread = 14.0
	_vault_mist.initial_velocity_min = 4.0
	_vault_mist.initial_velocity_max = 8.0
	_vault_mist.gravity = (hole - _vault_mist.position).normalized() * 9.0
	_vault_mist.scale_amount_min = 0.5
	_vault_mist.scale_amount_max = 1.3
	var mg := Gradient.new()
	mg.set_color(0, Color(0.9, 0.95, 1.0, 0.0))
	mg.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	mg.add_point(0.25, Color(0.9, 0.95, 1.0, 0.16))
	_vault_mist.color_ramp = mg
	_vault_mist.emitting = false
	_vault_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_vault_mist)


## [g8film] One torn leaf, `len` long along +X: a pointed oval, folded a little along its midrib.
static func torn_leaf_mesh(len: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 6
	var prev: Array = []
	for i: int in n + 1:
		var u: float = float(i) / n
		var hw: float = 0.24 * len * pow(sin(PI * u), 0.7) * (1.0 - 0.35 * u)
		var row: Array = [Vector3(u * len, 0.25 * hw, -hw), Vector3(u * len, 0.0, 0.0), Vector3(u * len, 0.25 * hw, hw)]
		if i > 0:
			for k: int in 2:
				for v: Vector3 in [prev[k], row[k], row[k + 1], prev[k], row[k + 1], prev[k + 1]]:
					st.set_color(Color.WHITE)
					st.add_vertex(v - Vector3(len * 0.5, 0, 0))
		prev = row
	st.generate_normals()
	return st.commit()


## [g8film] Painted, not polished: every plain material under `n` gets a satin finish (Glim read as
## glossy toy plastic beside the pod in the film's close shot).
static func _matte(n: Node) -> void:
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.material_override is BaseMaterial3D:
			var m: BaseMaterial3D = (mi.material_override as BaseMaterial3D).duplicate()
			if not m.emission_enabled:
				m.roughness = maxf(m.roughness, 0.62)
				m.metallic_specular = minf(m.metallic_specular, 0.35)
			mi.material_override = m
		elif mi.mesh:
			for si: int in mi.mesh.get_surface_count():
				var sm: Material = mi.get_active_material(si)
				if sm is BaseMaterial3D and not (sm as BaseMaterial3D).emission_enabled:
					var d: BaseMaterial3D = (sm as BaseMaterial3D).duplicate()
					d.roughness = maxf(d.roughness, 0.62)
					d.metallic_specular = minf(d.metallic_specular, 0.35)
					mi.set_surface_override_material(si, d)


## [g8film] The vault's painted metal (art/shaders/vault_panel.gdshader): grime climbs from
## object height y_low to y_high.
static func panel_mat(y_low: float, y_high: float, grime: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/vault_panel.gdshader")
	m.set_shader_parameter("y_low", y_low)
	m.set_shader_parameter("y_high", y_high)
	m.set_shader_parameter("grime_amt", grime)
	return m


## Drop every leaf and wisp in the air (a shot that starts in still air starts clean).
func vault_clear_fx() -> void:
	for p: CPUParticles3D in [_vault_leaves, _vault_mist]:
		p.emitting = false
		p.restart()
		p.emitting = false


## The hole in the vault's glass, in the stage's world space.
static func vault_hole() -> Vector3:
	return VAULT_AT + Vector3(0, 1.0, 0) + Vector3(VAULT_HOLE.x * VAULT_R, VAULT_HOLE.y * VAULT_R * VAULT_SY, VAULT_HOLE.z * VAULT_R)


func _update_vault(_delta: float) -> void:
	if _set != "vault":
		return
	_vault_dome.set_shader_parameter("breach", clampf(vault_breach, 0.0, 1.0))
	var w: float = clampf(vault_wind, 0.0, 1.0)
	_vault_leaves.emitting = w > 0.05
	_vault_mist.emitting = w > 0.05
	_vault_leaves.speed_scale = lerpf(0.6, 1.3, w)
	# Plants sway a little in still air and lean hard toward the hole in the wind.
	var pull := Vector3(VAULT_HOLE.x, 0.0, VAULT_HOLE.z).normalized()
	var axis: Vector3 = pull.cross(Vector3.UP).normalized()
	for p: Node3D in _vault_plants:
		var rest: Basis = p.get_meta("rest")
		var ph: float = float(p.get_meta("sway"))
		var lean: float = 0.03 * sin(_t * 0.9 + ph) + w * (0.42 + 0.14 * sin(_t * 13.0 + ph * 3.0))
		p.basis = Basis(axis, -lean) * rest
	var pw: float = clampf(vault_power, 0.0, 1.0)
	var fl: float = pw
	if _alarm > 0.05:
		fl = pw * alarm_flicker(_t, Settings.calm_light())
	for i: int in _vault_lamps.size():
		_vault_lamps[i].light_energy = [0.7, 0.6, 0.6, 1.6][mini(i, 3)] * fl
	for m: StandardMaterial3D in _vault_lamp_mats:
		m.emission_energy_multiplier = 1.3 * fl
	for m: StandardMaterial3D in _vault_drawers:
		m.emission_energy_multiplier = 0.7 * fl
	_grow_light.light_energy = 1.75 * lerpf(0.45, 1.0, pw)
	var swing: float = 0.02 * sin(_t * 0.8) + w * (0.32 + 0.1 * sin(_t * 6.0))
	_grow_pendant.basis = Basis(axis, swing)  # its foot goes the way the air goes


## The vault's lamps while the alarm is on (share of their light). Calm: a steady, lower light.
static func alarm_flicker(t: float, calm: bool) -> float:
	return 0.8 if calm else 0.55 + (0.45 if fmod(t * 7.0 + sin(t * 31.0), 1.0) > 0.35 else 0.0)


## A small white tray of seedlings: dark soil and a dozen young plants, each a thin stem with two
## round seed leaves; a few are a little further on and have a second pair.
## One seed leaf, 1 long along +X from its stalk: an oval a little wider past the middle, its edges
## curled up and its tip drooping (scaled down to a few centimetres by the tray).
static func seed_leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 9
	var rows: Array = []
	for i: int in n + 1:
		var u: float = float(i) / n
		var hw: float = 0.34 * sin(PI * pow(u, 0.8))
		var y: float = 0.06 * sin(PI * u) - 0.16 * u * u
		rows.append([Vector3(u, y + 0.35 * hw * hw, -hw), Vector3(u, y, 0.0), Vector3(u, y + 0.35 * hw * hw, hw)])
	for i: int in n:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for side: int in 2:
			var p0: Vector3 = a[side]
			var p1: Vector3 = a[side + 1]
			var q0: Vector3 = b[side]
			var q1: Vector3 = b[side + 1]
			for v: Vector3 in [p0, q0, q1, p0, q1, p1]:
				st.set_uv(Vector2(v.x, v.z + 0.5))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# Batch repeated nursery fittings so the portable tray also works in the pod.
static func _tray_set(t: Node3D, mesh: Mesh, mat: Material, points: Array[Vector3]) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = points.size()
	for i in points.size():
		group.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))
	var fittings := MultiMeshInstance3D.new()
	fittings.multimesh = group
	fittings.material_override = mat
	t.add_child(fittings)


static func build_tray() -> Node3D:
	var t := Node3D.new()
	t.name = "SeedTray"
	var white: ShaderMaterial = panel_mat(-0.05, 0.05, 0.35)
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.12, 0.085, 0.06)
	soil.roughness = 1.0
	# Leaves: a living green that glows a little (brighter when Lumi hums to them); stems pale.
	var leaf := Mats.lamp(Color(0.2, 0.58, 0.18), 0.75)
	leaf.albedo_color = Color(0.3, 0.45, 0.2)  # olive, lit by the lamp like everything else
	leaf.roughness = 0.55
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	t.set_meta("leaf", leaf)
	var stem_m := StandardMaterial3D.new()
	stem_m.albedo_color = Color(0.5, 0.58, 0.34)
	stem_m.roughness = 0.6
	stem_m.emission_enabled = true
	stem_m.emission = Color(0.3, 0.55, 0.25)
	stem_m.emission_energy_multiplier = 0.04
	var body := MeshInstance3D.new()
	body.mesh = ProcMesh.rounded_box(Vector3(0.62, 0.1, 0.42), 0.03, 2)
	body.material_override = white
	body.position = Vector3(0, 0.05, 0)
	t.add_child(body)
	var bezel := StandardMaterial3D.new()
	bezel.albedo_color = Color(0.13, 0.18, 0.21)
	bezel.metallic = 0.48
	bezel.roughness = 0.32
	var light := Mats.lamp(Color(0.09, 0.85, 0.92), 1.55)
	_tray_set(t, ProcMesh.rounded_box(Vector3(0.624, 0.043, 0.424), 0.018, 3), bezel, [Vector3(0, 0.056, 0)])
	var sockets: Array[Vector3] = []
	var plugs: Array[Vector3] = []
	var leds: Array[Vector3] = []
	for i in 4:
		var x := (i - 1.5) * 0.14
		for j in 3:
			sockets.append(Vector3(x, 0.103, (j - 1) * 0.12))
			plugs.append(Vector3(x, 0.105, (j - 1) * 0.12))
		for side in [-1, 1]:
			leds.append(Vector3(x, 0.056, side * 0.212))
	_tray_set(t, ProcMesh.cyl(0.056, 0.058, 0.016, 24), bezel, sockets)
	_tray_set(t, ProcMesh.cyl(0.046, 0.049, 0.014, 24), soil, plugs)
	_tray_set(t, ProcMesh.rounded_box(Vector3(0.09, 0.005, 0.002), 0.001, 2), light, leds)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var stem_mesh: CylinderMesh = ProcMesh.cyl(0.0024, 0.0034, 1.0, 6)
	var leaf_mesh: ArrayMesh = seed_leaf_mesh()
	for i: int in 4:
		for j: int in 3:
			var p := Vector3(-0.21 + i * 0.14, 0.112, -0.12 + j * 0.12) + Vector3(rng.randf_range(-0.012, 0.012), 0, rng.randf_range(-0.012, 0.012))
			var big: bool = (i + j * 2) % 5 == 1
			var h: float = rng.randf_range(0.07, 0.1) * (1.55 if big else 1.0)
			var plant := Node3D.new()
			plant.position = p
			plant.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
			t.add_child(plant)
			var stem := MeshInstance3D.new()
			stem.mesh = stem_mesh
			stem.material_override = stem_m
			stem.scale = Vector3(1, h, 1)
			stem.position = Vector3(0, h * 0.5, 0)
			plant.add_child(stem)
			# Two round seed leaves at the top, lifted like open hands; the bigger ones have their
			# first pair of true leaves above them, smaller and turned a quarter round.
			for pair: int in (2 if big else 1):
				var y: float = h * (1.0 if pair == 0 else 0.7)
				var sz: float = rng.randf_range(0.046, 0.056) * (1.15 if big else 1.0) * (1.0 if pair == 0 else 1.15)
				if big and pair == 0:
					sz *= 0.62  # the new pair on top is the small one
				for s: float in [0.0, PI]:
					var lf := MeshInstance3D.new()
					lf.mesh = leaf_mesh
					lf.material_override = leaf
					var lift: float = rng.randf_range(0.3, 0.55) if pair == 0 else rng.randf_range(0.1, 0.3)
					lf.basis = Basis(Vector3.UP, s + PI * 0.5 * pair) * Basis(Vector3(0, 0, 1), lift) * Basis().scaled(Vector3.ONE * sz)
					lf.position = Vector3(0, y, 0)
					plant.add_child(lf)
	return t


## [h9look] The ark's garden deck, planted with the game's own plants (plants/flora_kit.gd): lawn, raised
## flower beds along a paved walk, trees under the ribbed glass. (It was balls on sticks and coloured
## dots, the one toy-like picture in the story.)
func _build_garden() -> void:
	var root: Node3D = _new_set("garden", GARDEN_AT)
	if only == "garden":  # else the vault's Lumi comes over
		lumi = PatchModel.new()
		root.add_child(lumi)
	_mesh(root, ProcMesh.cyl(30.0, 30.0, 0.4, 64), AssetLib.pbr_material("leafy_grass", 0.35, Color(0.52, 0.76, 0.46), true), Vector3(0, -0.2, 0))
	var pm := _mesh(root, ProcMesh.box(Vector3(1.6, 0.05, 40.0)), AssetLib.pbr_material("concrete_pavement", 0.4, Color(0.95, 0.88, 0.76), true), Vector3(1.4, 0.0, 0))
	pm.rotation.y = 0.25
	await _piece()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var plants: Dictionary = {}  # mesh name -> Array of [Transform3D, Color]
	# Trees, none in the walk, in the beds or between the camera and Lumi.
	var a0 := Vector2(7.5, 10.0)
	var a1 := Vector2(-0.6, -1.0)
	for i: int in 60:
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(8.0, 26.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var flat := Vector2(p.x, p.z)
		if _off_walk(p) < 2.6 or flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, a0, a1)) < 5.0:
			continue
		_plant(plants, FloraKit.tree(rng.randi() % 4, 2 if r > 11.0 else 1, false), p, rng.randf_range(0.8, 1.15), rng, Color.WHITE)
	# The beds: two rows beside the walk, each bed one kind of flower.
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.11, 0.085, 0.065)
	soil.roughness = 1.0
	var trough := StandardMaterial3D.new()
	trough.albedo_color = Color(0.17, 0.18, 0.19)
	trough.roughness = 0.5
	trough.metallic = 0.5
	var rim := ProcMesh.rounded_box(Vector3(1.1, 0.3, 2.6), 0.045, 2)
	var top := ProcMesh.rounded_box(Vector3(0.96, 0.06, 2.46), 0.025, 2)
	var petals: Array[Color] = [Color(1.0, 0.8, 0.25), Color(0.95, 0.36, 0.34), Color(0.95, 0.93, 0.88), Color(0.55, 0.5, 0.95), Color(0.95, 0.6, 0.75)]
	var turn := Basis(Vector3.UP, 0.25)
	var bed: int = 0
	for row: float in [-1.75, 1.75, -3.6]:
		for j: int in 6:
			var c: Vector3 = Vector3(1.4, 0, 0) + turn * Vector3(row, 0, -1.6 - j * 3.1)
			bed += 1
			_mesh(root, rim, trough, c + Vector3(0, 0.15, 0)).basis = turn
			_mesh(root, top, soil, c + Vector3(0, 0.29, 0)).basis = turn
			for f: int in 26:
				var at: Vector3 = c + turn * Vector3(rng.randf_range(-0.42, 0.42), 0.31, rng.randf_range(-1.15, 1.15))
				_plant(plants, FloraKit.FLOWERS[bed % FloraKit.FLOWERS.size()], at, rng.randf_range(0.38, 0.6), rng, petals[bed % petals.size()])
	# The lawn: thick near the camera, thinner toward the glass.
	for i: int in 2600:
		var r2: float = 22.0 * pow(rng.randf(), 0.8)
		var b: float = rng.randf() * TAU
		var q := Vector3(1.0 + cos(b) * r2, 0, sin(b) * r2)
		if _off_walk(q) < 1.0 or (q.z < 0.6 and _off_walk(q) < 4.6 and q.z > -19.0):
			continue
		_plant(plants, "grass_a" if rng.randf() < 0.5 else "grass_b", q, rng.randf_range(0.35, 0.65), rng, Color.WHITE)
	await _piece()
	for nm: String in plants:
		var list: Array = plants[nm]
		if FloraKit.mesh(nm) == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = FloraKit.mesh(nm)
		mm.instance_count = list.size()
		for i: int in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_custom_data(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = FloraKit.material()
		if nm.begins_with("grass"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	await _piece()
	# The great glass dome overhead with white ribs.
	var dome := SphereMesh.new()
	dome.radius = 30.0
	dome.height = 30.0
	dome.is_hemisphere = true
	dome.radial_segments = 64
	dome.rings = 16
	dome.flip_faces = true
	var dm := Mats.glass(Color(0.6, 0.85, 0.95, 0.12), 0.02)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.emission_enabled = true  # daylight in the glass: black space behind it made the deck a night
	dm.emission = Color(0.62, 0.74, 0.76)
	dm.emission_energy_multiplier = 2.6
	dm.disable_receive_shadows = true  # the trees' shadows stood on the glass as black discs
	# Its flat underside lies below the deck: level with the lawn, the lawn flickered in the glass's colour.
	var dmi := _mesh(root, dome, dm, Vector3(0, -0.8, 0))
	dmi.name = "Dome"
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rib_m := StandardMaterial3D.new()
	rib_m.albedo_color = Color(0.9, 0.9, 0.88)
	for k: int in 12:
		var rib := _mesh(root, ProcMesh.torus(29.7, 30.1, 64, 4), rib_m, Vector3.ZERO)
		rib.rotation = Vector3(PI * 0.5, TAU * k / 24.0, 0)
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.85, 0.6)
	warm.light_energy = 1.0
	warm.omni_range = 14.0
	warm.position = Vector3(2, 5, 4)
	root.add_child(warm)


## Metres from the middle of the garden's walk.
static func _off_walk(p: Vector3) -> float:
	return absf((Basis(Vector3.UP, -0.25) * (p - Vector3(1.4, 0, 0))).x)


static func _plant(into: Dictionary, nm: String, at: Vector3, size: float, rng: RandomNumberGenerator, petal: Color) -> void:
	if not into.has(nm):
		into[nm] = []
	var pose := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * size)
	(into[nm] as Array).append([Transform3D(pose, at), Color(petal.r, petal.g, petal.b, rng.randf() * 0.98)])


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## [g9film] Deep space, not a dotted pattern: most stars are at the edge of seeing, a few are
## bright, and they thicken a little along a faint band. (It was nine thousand dots of much the
## same brightness at 2.3 times the energy, which read as a printed pattern behind everything.)
static func _stars() -> ImageTexture:
	return ImageTexture.create_from_image(_star_image())


static func _paint_stars(out: Array[Image]) -> void:
	out.append(_star_image())


static func _star_image() -> Image:
	var w: int = 4096
	var h: int = 2048
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.002, 0.0025, 0.005))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# A faint band where the stars crowd.
	for i: int in 40000:
		var x: int = rng.randi() % w
		var y: int = clampi(int(h * 0.42 + sin(float(x) / w * TAU) * h * 0.12 + rng.randfn(0.0, h * 0.06)), 0, h - 1)
		img.set_pixel(x, y, img.get_pixel(x, y) + Color(0.004, 0.004, 0.0055))
	for i: int in 6500:
		var x: int = rng.randi() % w
		var y: int = rng.randi() % h
		if rng.randf() < 0.35:  # some of them along the band
			y = clampi(int(h * 0.42 + sin(float(x) / w * TAU) * h * 0.12 + rng.randfn(0.0, h * 0.05)), 0, h - 1)
		var b: float = 0.02 + pow(rng.randf(), 9.0) * 0.9
		var tint: float = rng.randf()
		var c := Color(0.85 + tint * 0.15, 0.86 + tint * 0.08, 1.0 - tint * 0.12) * b
		img.set_pixel(x, y, img.get_pixel(x, y) + c)
		if b > 0.45:  # the few bright ones get a soft edge
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(posmod(x + o.x, w), clampi(y + o.y, 0, h - 1))
				img.set_pixelv(q, img.get_pixelv(q) + c * 0.18)
	return img


# --- Camera -----------------------------------------------------------------------------

## Move the camera from one framing to another over dur seconds (smoothstep).
func shot(from: Vector3, from_look: Vector3, to: Vector3, to_look: Vector3, dur: float, fov_from: float = 50.0, fov_to: float = -1.0) -> void:
	_from = Transform3D(Basis(), from).looking_at(from_look, Vector3.UP)
	_to = Transform3D(Basis(), to).looking_at(to_look, Vector3.UP)
	_dur = maxf(dur, 0.01)
	_ct = 0.0
	_fov_from = fov_from
	_fov_to = fov_from if fov_to < 0.0 else fov_to
	cam.global_transform = _from
	cam.fov = fov_from


## Hold the camera in place but keep it pointed at a moving target.
func aim(pos: Vector3, look: Vector3, fov: float = 50.0) -> void:
	_dur = -1.0
	cam.global_transform = Transform3D(Basis(), pos).looking_at(look, Vector3.UP)
	cam.fov = fov


## [v9intro] Put the camera exactly here (the caller animates it every frame).
func set_cam(xf: Transform3D, fov: float) -> void:
	_dur = -1.0
	cam.global_transform = xf
	cam.fov = fov


func set_alarm(a: float) -> void:
	_alarm = a
	ark.alarm = a


# --- Effects ----------------------------------------------------------------------------
# [v9intro] Every effect here is soft: it is born small and faint, and dies by fading, never by
# being cut off, and none of them shows a hard disc or a stick (the old blast was a solid white
# ball, the puffs flat circles, the meteors a ball on a rod).

static func glow_mat(col: Color, power: float = 2.2, strength: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("strength", strength)
	return m


static func puff_mat(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PUFF_SHADER
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("seed", randf() * 40.0)
	return m


## A streaming fire / light trail material for an open CylinderMesh (its side UVs run 0..0.5).
static func trail_mat(hot: Color, cool: Color, strength: float = 1.0, head_at_top: bool = false, speed: float = 3.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TRAIL_SHADER
	m.set_shader_parameter("hot", hot)
	m.set_shader_parameter("cool", cool)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("head_at_top", 1.0 if head_at_top else 0.0)
	m.set_shader_parameter("speed", speed)
	m.set_shader_parameter("v_scale", 2.0)
	return m


## A meteor from a to b over dur seconds: a tumbling, cracked rock that burns on its leading side,
## wrapped in fire that tears off it, with a long thin trail and a few broken pieces alongside.
## (A tester saw the last version as "white balls with flat, straight streaks".)
func meteor(a: Vector3, b: Vector3, dur: float, size_: float = 1.0) -> void:
	var n := Node3D.new()
	(_sets[_set] if _sets.has(_set) else _sets["space"]).add_child(n)  # [v11film] also past the vault's glass
	n.look_at_from_position(a, b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", b, dur)
	tw.tween_callback(n.queue_free)
	_burning_rock(n, Vector3.ZERO, size_, dur, true)
	for k: int in 2:  # pieces that broke off, a little behind
		var side := Vector2.from_angle(randf() * TAU) * randf_range(0.9, 1.7) * size_
		_burning_rock(n, Vector3(side.x, side.y, randf_range(1.5, 5.0) * size_), size_ * randf_range(0.16, 0.3), dur, false)


## One rock at `at` under `n` (which flies along -Z).
func _burning_rock(n: Node3D, at: Vector3, r: float, dur: float, main: bool) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = _meteor_rock()
	rock.material_override = _meteor_mat
	rock.scale = Vector3(0.44, 0.38, 0.5) * r
	rock.position = at
	rock.rotation.z = randf() * TAU
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(rock)
	# It turns about its own path, so the burning side stays in front.
	n.create_tween().tween_property(rock, "rotation:z", rock.rotation.z + randf_range(2.5, 5.0) * dur, dur)
	if main:
		var glow := MeshInstance3D.new()
		glow.mesh = ProcMesh.sphere(1.0, 16, 10)
		glow.material_override = glow_mat(Color(1.0, 0.6, 0.28), 2.6, 0.75)
		glow.scale = Vector3(0.95, 0.95, 1.15) * r
		glow.position = at + Vector3(0, 0, -0.12 * r)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(glow)
	# Fire close behind the rock, wide and ragged, then the trail it leaves.
	_meteor_tail(n, at, 0.5 * r, 0.1 * r, (7.0 if main else 10.0) * r, Color(1.0, 0.82, 0.55), Color(1.0, 0.34, 0.08), 2.0, 9.0, 4.0)
	if main:
		_meteor_tail(n, at, 0.2 * r, 0.02 * r, 30.0 * r, Color(1.0, 0.62, 0.34), Color(0.75, 0.2, 0.08), 0.85, 5.0, 1.6)


func _meteor_tail(n: Node3D, at: Vector3, wide: float, thin: float, length: float, hot: Color, cool: Color, strength: float, streaks: float, speed: float) -> void:
	var tail := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = thin
	tm.bottom_radius = wide
	tm.height = length
	tm.radial_segments = 12
	tm.rings = 6
	tm.cap_top = false
	tm.cap_bottom = false
	tail.mesh = tm
	var m: ShaderMaterial = trail_mat(hot, cool, strength, false, speed)
	m.set_shader_parameter("streaks", streaks)
	tail.material_override = m
	tail.rotation.x = PI * 0.5  # the thin end trails behind (+Z), the wide end sits on the rock
	tail.position = at + Vector3(0, 0, length * 0.5 - wide * 0.5)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(tail)


static var _rock_mesh: ArrayMesh
static var _meteor_mat: StandardMaterial3D


## A lumpy unit rock. Its colours are the heat: white-yellow in front (-Z), glowing cracks along the
## sides, dark stone behind. Unshaded, so it needs no light of its own out in space.
static func _meteor_rock() -> Mesh:
	if _rock_mesh:
		return _rock_mesh
	var lumps := FastNoiseLite.new()
	lumps.seed = 7
	lumps.frequency = 0.9
	lumps.fractal_octaves = 3
	var cracks := FastNoiseLite.new()
	cracks.seed = 11
	cracks.noise_type = FastNoiseLite.TYPE_CELLULAR
	cracks.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cracks.frequency = 1.4
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 36
	ball.rings = 20
	var arr: Array = ball.get_mesh_arrays()
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	for i: int in pts.size():
		var p: Vector3 = pts[i]
		var front: float = smoothstep(-0.15, 0.95, -p.z)
		var crack: float = 1.0 - smoothstep(0.02, 0.2, absf(cracks.get_noise_3dv(p) + 1.0))
		var heat: float = clampf(front + crack * 0.55 * smoothstep(-0.9, 0.3, -p.z), 0.0, 1.0)
		var stone: Color = Color(0.05, 0.043, 0.04) * (0.7 + 0.6 * maxf(p.y, 0.0))
		var c: Color = stone.lerp(Color(0.62, 0.12, 0.02), smoothstep(0.05, 0.4, heat))
		cols.append(c.lerp(Color(1.0, 0.72, 0.4), smoothstep(0.4, 1.0, heat)))
		pts[i] = p * (1.0 + 0.55 * lumps.get_noise_3dv(p))
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	_rock_mesh = ArrayMesh.new()
	_rock_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meteor_mat = StandardMaterial3D.new()
	_meteor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_meteor_mat.vertex_color_use_as_albedo = true
	_meteor_mat.albedo_color = Color(2.4, 2.4, 2.4)  # over white, so the front blooms
	_meteor_mat.disable_fog = true
	return _rock_mesh


const CALM_BLAST_GAP_S: float = 1.0
var _lit_at: float = -INF


## A hit: a short, hard flash and a light pulse, with sparks (and, with `chunks`, a few dark bits of
## hull). [g9film] It was a white ball swelling to five times its size, an orange bloom, a ring racing
## outward and a spray of white boxes: a glow blob. Now the flash is over in a quarter second, and
## what lasts is what the hit leaves behind (the wound: Intro._ark_wounds).
## With Less flashing it has half the light, and hits close together (CALM_BLAST_GAP_S) share one flash.
func blast(pos: Vector3, scale_k: float = 1.0, col: Color = Color(1.0, 0.7, 0.35), chunks: bool = true) -> void:
	var calm: bool = Settings.calm_light()
	if not calm or _t - _lit_at >= CALM_BLAST_GAP_S:
		_lit_at = _t
		_blast_light(pos, scale_k, col, 0.5 if calm else 1.0)
	# Small hits throw short, thin sparks. From full size up they stay one metre streaks.
	sparks(pos, int(16 * clampf(scale_k, 0.5, 2.0)), 14.0 * scale_k, Vector3.ZERO, minf(scale_k, 1.0))
	if chunks:
		debris(pos, 5, 5.0 * scale_k, 0.5 * scale_k)
	shake = maxf(shake, 0.4 * scale_k)


## The flash of a hit; `k_light`: how much of its light.
func _blast_light(pos: Vector3, scale_k: float, col: Color, k_light: float) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	var n := Node3D.new()
	holder.add_child(n)
	n.global_position = pos
	var tw := n.create_tween().set_parallel(true)
	for k: int in 2:
		var ball := MeshInstance3D.new()
		ball.mesh = ProcMesh.sphere(1.0, 16, 10)
		var c: Color = Color(1.0, 0.97, 0.92) if k == 0 else col
		var m: ShaderMaterial = glow_mat(c, 2.0 if k == 0 else 3.0, (3.0 if k == 0 else 1.1) * k_light)
		ball.material_override = m
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.scale = Vector3.ONE * (1.2 if k == 0 else 0.8) * scale_k
		n.add_child(ball)
		var grow: float = (1.9 if k == 0 else 2.6) * scale_k
		var life: float = 0.22 if k == 0 else 0.6
		tw.tween_property(ball, "scale", Vector3.ONE * grow, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(m, "shader_parameter/strength", 0.0, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 10.0 * k_light
	light.omni_range = 22.0 * scale_k
	n.add_child(light)
	tw.tween_property(light, "light_energy", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_interval(0.3)
	tw.chain().tween_callback(n.queue_free)


## Something gentle happens here (the seedlings are home): a soft glow that swells and fades over
## `dur` seconds with its light on what stands around it, and a few small leaves lifting out of it.
func soft_glow(pos: Vector3, radius: float, col: Color, leaves: int = 0, dur: float = 2.6) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	var n := Node3D.new()
	n.name = "SoftGlow"
	holder.add_child(n)
	n.global_position = pos
	var ball := MeshInstance3D.new()
	ball.mesh = ProcMesh.sphere(1.0, 24, 14)
	var m: ShaderMaterial = glow_mat(col, 2.6, 0.0)
	ball.material_override = m
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.scale = Vector3.ONE * radius * 0.7
	n.add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 0.0
	light.omni_range = radius * 5.0
	light.light_specular = 0.0  # no green dot in Lumi's visor
	light.shadow_enabled = false
	n.add_child(light)
	var rise := dur * 0.3
	var tw := n.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(ball, "scale", Vector3.ONE * radius, dur).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "shader_parameter/strength", 0.4, rise).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(light, "light_energy", 1.1, rise).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(m, "shader_parameter/strength", 0.0, dur - rise).set_ease(Tween.EASE_IN_OUT).set_delay(rise)
	tw.tween_property(light, "light_energy", 0.0, dur - rise).set_ease(Tween.EASE_IN_OUT).set_delay(rise)
	tw.chain().tween_callback(n.queue_free)
	for i: int in leaves:
		var a := TAU * (i + randf() * 0.6) / leaves
		var out := Vector3(cos(a), 0.0, sin(a))
		leaf(pos + out * radius * randf_range(0.15, 0.4), out * randf_range(0.02, 0.07) + Vector3.UP * randf_range(0.16, 0.34), 0.28, 0.25)


## [g9film] Sparks: short white-hot streaks flying straight out and dying in under a second.
## `size_` scales their length and thickness (1 = about a metre long, for a hit on the ark).
var _spark_mat: StandardMaterial3D
var _spark_mesh: BoxMesh


func sparks(pos: Vector3, count: int, speed: float, dir := Vector3.ZERO, size_: float = 1.0) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	if _spark_mat == null:
		_spark_mat = Mats.lamp(Color(1.0, 0.72, 0.4), 5.0)
		_spark_mat.albedo_color = Color(1.0, 0.8, 0.55)
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.05, 0.05, 1.0)
	for i: int in count:
		var d := MeshInstance3D.new()
		d.mesh = _spark_mesh
		d.material_override = _spark_mat
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(d)
		var v: Vector3 = (Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() + dir).normalized() * speed * randf_range(0.4, 1.1)
		var up: Vector3 = Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT
		d.global_transform = Transform3D(Basis.looking_at(v, up).scaled_local(Vector3(1, 1, randf_range(0.6, 1.6)) * size_), pos)
		var life: float = randf_range(0.45, 1.0)
		_fx.append({"node": d, "vel": v, "spin": Vector3.ZERO, "life": life, "life0": life})


## [g9film] The light of a fire that keeps burning at `pos` (the ark's hit engine block): call it
## every frame the wound shows; it flickers slowly and goes out by itself when not called.
var _wound_light: OmniLight3D
var _wound_glow: MeshInstance3D
var _wound_seen: int = -1


func wound(pos: Vector3, k: float) -> void:
	if _wound_light == null:
		_wound_light = OmniLight3D.new()
		_wound_light.light_color = Color(1.0, 0.56, 0.26)
		_wound_light.omni_range = 9.0
		_wound_light.shadow_enabled = false
		_sets["space"].add_child(_wound_light)
		_wound_glow = MeshInstance3D.new()
		_wound_glow.mesh = ProcMesh.sphere(1.0, 12, 8)
		_wound_glow.material_override = glow_mat(Color(1.0, 0.56, 0.24), 2.4, 1.0)
		_wound_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wound_light.add_child(_wound_glow)
	var fl: float = 1.0 if Settings.calm_light() else 1.0 + 0.22 * sin(_t * 7.0) + 0.12 * sin(_t * 17.3 + 1.0)
	_wound_light.visible = true
	_wound_light.global_position = pos + Vector3(0, 0.6, 0)
	_wound_light.light_energy = k * 2.2 * fl
	_wound_glow.position = Vector3(0, -0.6, 0)
	_wound_glow.scale = Vector3.ONE * 1.3 * k * (0.9 + 0.1 * fl)
	(_wound_glow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.9 * fl)
	_wound_seen = Engine.get_process_frames()


## Chunks of hull flying outward and tumbling (they shrink away at the end, they don't pop).
func debris(pos: Vector3, count: int, speed: float, size_: float = 1.0, dir := Vector3.ZERO) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	var hull_m := StandardMaterial3D.new()
	hull_m.albedo_color = Color(0.3, 0.3, 0.31)  # [g9film] torn plate and frame, not white boxes
	hull_m.roughness = 0.6
	var hot := Mats.lamp(Color(1.0, 0.55, 0.2), 2.0)
	for i: int in count:
		var d := MeshInstance3D.new()
		d.mesh = ProcMesh.box(Vector3(randf_range(0.1, 0.5), randf_range(0.05, 0.2), randf_range(0.1, 0.6)) * size_)
		d.material_override = hot if i % 4 == 0 else hull_m
		holder.add_child(d)
		d.global_position = pos
		var v: Vector3 = (Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() + dir).normalized() * speed * randf_range(0.4, 1.2)
		var life: float = randf_range(2.0, 4.0)
		_fx.append({"node": d, "vel": v, "spin": Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), "life": life, "life0": life})


## [g8film] Broken glass: thin shards flying out along `dir` and tumbling, each catching the sun
## as it turns (the dome's panes when the storm breaks it).
var _shard_mat: StandardMaterial3D
var _shard_meshes: Array[ArrayMesh] = []


func glass_burst(pos: Vector3, dir: Vector3, count: int, speed: float, size_: float = 1.0, spread: float = 0.75) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	if _shard_mat == null:
		_shard_mat = StandardMaterial3D.new()
		_shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shard_mat.albedo_color = Color(0.82, 0.93, 0.97, 0.42)
		_shard_mat.metallic = 0.35
		_shard_mat.roughness = 0.04
		_shard_mat.metallic_specular = 1.0
		_shard_mat.emission_enabled = true
		_shard_mat.emission = Color(0.8, 0.92, 1.0)
		_shard_mat.emission_energy_multiplier = 0.12
		_shard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i: int in 6:  # six shard outlines: long splinters and broad three- and four-cornered plates
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var long_k: float = rng.randf_range(0.6, 2.4)
			var pts: Array[Vector3] = [Vector3(-0.5 * long_k, 0, rng.randf_range(-0.3, 0.3)), Vector3(0.5 * long_k, 0, rng.randf_range(-0.15, 0.15)), Vector3(rng.randf_range(-0.2, 0.3), 0, rng.randf_range(0.35, 0.6))]
			if i % 2 == 0:
				pts.append(Vector3(rng.randf_range(-0.6, -0.3) * long_k, 0, rng.randf_range(0.3, 0.5)))
			for k: int in pts.size() - 2:
				for v: Vector3 in [pts[0], pts[k + 1], pts[k + 2]]:
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
			_shard_meshes.append(st.commit())
	var d0: Vector3 = dir.normalized()
	for i: int in count:
		var d := MeshInstance3D.new()
		d.mesh = _shard_meshes[i % _shard_meshes.size()]
		d.material_override = _shard_mat
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(d)
		var off := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		d.global_position = pos + (off - d0 * off.dot(d0)) * 0.9 * size_
		d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		d.scale = Vector3.ONE * size_ * randf_range(0.25, 1.0)
		var v: Vector3 = (d0 + off.normalized() * spread * randf()).normalized() * speed * randf_range(0.35, 1.25)
		var life: float = randf_range(2.6, 4.5)
		_fx.append({"node": d, "vel": v, "spin": Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)), "life": life, "life0": life})


## [v11film] A torn leaf tumbling away (the garden pouring out of the broken dome). A leaf lifting
## in still air is smaller (`size_`) and turns slowly (`tumble`).
func leaf(pos: Vector3, vel: Vector3, size_: float = 1.0, tumble: float = 1.0) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	if _leaf_mat == null:
		_leaf_mat = Mats.lamp(Color(0.35, 0.8, 0.4), 0.08)  # [g8film] was 1.3: the leaves glowed like lamps
		_leaf_mat.albedo_color = Color(0.3, 0.62, 0.28)
		_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var d := MeshInstance3D.new()
	if _leaf_mesh == null:
		_leaf_mesh = torn_leaf_mesh(1.0)
	d.mesh = _leaf_mesh
	d.scale = Vector3.ONE * randf_range(0.14, 0.26) * size_
	d.material_override = _leaf_mat
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(d)
	d.global_position = pos
	var life: float = randf_range(2.2, 3.6)
	_fx.append({"node": d, "vel": vel, "spin": Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7)) * tumble, "life": life, "life0": life})


## Soft puffs (venting air, smoke, heat) drifting along vel. They swell from small, and fade.
func puff(pos: Vector3, vel: Vector3, col: Color = Color(0.9, 0.92, 0.95, 0.5), size_: float = 1.0, life_: float = 1.6) -> void:
	var holder: Node3D = _sets[_set] if _sets.has(_set) else _sets["space"]
	var p := MeshInstance3D.new()
	p.mesh = ProcMesh.sphere(0.5 * size_, 12, 8)
	var m: ShaderMaterial = puff_mat(Color(col.r, col.g, col.b, 0.0))
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(p)
	p.global_position = pos
	p.scale = Vector3.ONE * 0.45
	_fx.append({"node": p, "vel": vel, "spin": Vector3.ZERO, "life": life_, "life0": life_, "grow": 1.5 * size_ * 1.6 / life_, "fade": m, "col": col})


## Musical notes drifting up from Lumi while it hums.
func note(pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = ["♪", "♫", "♩"][randi() % 3]
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = Color(0.6, 1.0, 0.75, 0.0)
	l.outline_size = 0
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	_sets["vault"].add_child(l)
	l.global_position = pos
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position", l.position + Vector3(randf_range(-0.25, 0.25), 0.9, randf_range(-0.1, 0.1)), 2.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(l, "modulate:a", 0.9, 0.5)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(l.queue_free)


# --- [v9intro] Drifting specks ------------------------------------------------------------

func _build_motes(root: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	mm.mesh = sm
	mm.instance_count = MOTES
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in MOTES:
		_mote_pos.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * MOTE_BOX)
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 0.52, 0.56)
	_motes.material_override = m
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.visible = false
	_motes.top_level = true
	root.add_child(_motes)


func _update_motes(delta: float) -> void:
	if _motes == null:
		return
	var on: bool = _set == "space" and motes_on
	_motes.visible = on
	if not on:
		return
	var mm: MultiMesh = _motes.multimesh
	var c: Vector3 = cam.global_position
	var stretch: float = clampf(motes_vel.length() * 0.008, 0.0, 1.0)
	var along: Vector3 = motes_vel.normalized()
	var b := Basis()
	if stretch > 0.05:  # fast: each speck smears into a short streak along its path
		var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		b = Basis(side, along.cross(side), along)
	for i: int in MOTES:
		var p: Vector3 = _mote_pos[i] + motes_vel * delta
		# Keep every speck in a box round the camera: one that leaves comes back on the far side.
		p.x = c.x + wrapf(p.x - c.x, -MOTE_BOX, MOTE_BOX)
		p.y = c.y + wrapf(p.y - c.y, -MOTE_BOX, MOTE_BOX)
		p.z = c.z + wrapf(p.z - c.z, -MOTE_BOX, MOTE_BOX)
		_mote_pos[i] = p
		var sz: float = 0.05 + 0.07 * float(i % 5) / 4.0
		if p.distance_squared_to(c) < 64.0:
			sz = 0.0  # never a big blob right in front of the lens
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(sz, sz, sz * (1.0 + stretch * 9.0))), p))


## Smooth camera shake: a few slow sines, so it rumbles instead of buzzing.
static func shake_offset(t: float, amount: float) -> Vector3:
	return Vector3(sin(t * 23.0) + sin(t * 37.3 + 1.3) * 0.6, sin(t * 29.1 + 0.7) + sin(t * 41.7) * 0.6, sin(t * 19.7 + 2.1)) * amount


## How much of a hit's shake reaches the film's camera: Camera shake, and none with Reduced motion.
static func shake_share() -> float:
	return 0.0 if Settings.reduced_motion else Settings.shake_intensity


func _process(delta: float) -> void:
	_t += delta
	if _dur > 0.0:
		_ct += delta
		var k: float = clampf(_ct / _dur, 0.0, 1.0)
		var e: float = k * k * (3.0 - 2.0 * k)
		cam.global_transform = _from.interpolate_with(_to, e)
		cam.fov = lerpf(_fov_from, _fov_to, e)
	if shake > 0.0:
		var o: Vector3 = shake_offset(_t, shake * shake_share())
		cam.global_position += o * 0.12
		cam.rotate_object_local(Vector3(0, 0, 1), o.z * 0.006)
		shake = maxf(0.0, shake - delta * 0.8)
	_update_motes(delta)
	_update_vault(delta)
	# [g8film] Vault alarm: one slow amber emergency lamp on the pod bay's side of the room, a tint
	# in the shadows and never the key; the room's own lamps keep their colour and lose power. (A red
	# beacon swept the room at nine times a lamp's strength and every lamp turned red: the whole
	# picture, Lumi included, went salmon pink. Stage 1 meant to change this and its edit never applied.)
	if alarm_light:
		alarm_light.light_energy = _alarm * (0.5 + 0.2 * sin(_t * 2.6))
		alarm_light.rotation = Vector3(-1.25, 0.0, 0)
		for i: int in _vault_lights.size():
			_vault_lights[i].light_color = (Color(1.0, 0.8, 0.56) if i == 0 else Color(1.0, 0.8, 0.52)).lerp(CradleShip.ALARM, _alarm * 0.1)
	var i: int = _fx.size() - 1
	while i >= 0:
		var f: Dictionary = _fx[i]
		var n: Node3D = f["node"]
		f["life"] = float(f["life"]) - delta
		if not is_instance_valid(n) or float(f["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_fx.remove_at(i)
			i -= 1
			continue
		n.position += (f["vel"] as Vector3) * delta
		n.rotation += (f["spin"] as Vector3) * delta
		var life: float = float(f["life"])
		var age: float = float(f.get("life0", life)) - life
		if f.has("grow"):
			n.scale += Vector3.ONE * float(f["grow"]) * delta
			var fm: ShaderMaterial = f["fade"]
			var col: Color = f["col"]
			col.a *= clampf(age / 0.18, 0.0, 1.0) * clampf(life / (float(f["life0"]) * 0.7), 0.0, 1.0)
			fm.set_shader_parameter("tint", col)
		elif life < 0.4:
			# Shrink from its own size: this set every scale to 1 first, so a small spark, leaf or
			# shard jumped to a metre long just before it went.
			if not f.has("scale0"):
				f["scale0"] = n.scale
			n.scale = (f["scale0"] as Vector3) * (life / 0.4)
		i -= 1
