extends TextureRect
## A live close-up of the pilot, then of Juno once he's repaired. Uses the
## equipped model, including paint and accessories, in its own small viewport.
static var _studio: Environment

const SMOOTH := 1.4

var port: SubViewport
var bot: GlimBot
var pilot: PatchModel
var _camera: Camera3D
var _elapsed := 0.0
var _juno := false
var _tiny := false
var _turn := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	texture_filter = TEXTURE_FILTER_LINEAR


func _ready() -> void:
	set_process(_juno and not _tiny)


## All portraits use the same horizon and lights. Keep one sky alive
## across rapid shelf changes. GLES3 queues two radiance textures per sky
## and can allocate them after a thumbnail disappears in the same frame.
static func _studio_environment() -> Environment:
	if _studio != null:
		return _studio
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c0d8e8")
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# A soft horizon for polished metal and the visor.
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("849aba")
	mat.sky_horizon_color = Color("f8daa0")
	mat.ground_horizon_color = Color("785a43")
	mat.ground_bottom_color = Color("172434")
	sky.sky_material = mat
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_studio = env
	return _studio


func _setup(tiny: bool) -> void:
	_tiny = tiny
	port = SubViewport.new()
	port.size = Vector2i(300,220) if tiny else Vector2i(1008,690)
	port.own_world_3d = true
	port.transparent_bg = true
	# Twice the pixels, not MSAA: the only pipelines Godot makes ahead are for views without it, and the
	# first portrait stopped the game for a second while its own were made.
	port.scaling_3d_scale = SMOOTH
	add_child(port)
	_camera = Camera3D.new()
	_camera.environment = _studio_environment()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	port.add_child(_camera)
	for item in [[Vector3(-39,136,0),Color("ffdbac"),0.84], [Vector3(-19,-42,0),Color("ffaf65"),2.1], [Vector3(-28,-107,0),Color("98ddfa"),0.48]]:
		var key := DirectionalLight3D.new()
		key.rotation_degrees = item[0]
		key.light_color = item[1]
		key.light_energy = item[2]
		port.add_child(key)
	texture = port.get_texture()


func show_bot(found: bool, tiny := false, slot := "", id := "") -> void:
	if not is_inside_tree():
		ready.connect(show_bot.bind(found,tiny,slot,id),CONNECT_ONE_SHOT)
		return
	_juno = found
	if DisplayServer.get_name() == "headless":
		return
	if not port:
		_setup(tiny)
	if bot:
		bot.visible = found
		bot.set_process(found and not tiny)
	if pilot:
		pilot.visible = not found
		pilot.set_process(not found)
	if found:
		if not bot:
			bot = GlimBot.new()
			bot.set_meta("display_model",true)
			port.add_child(bot)
			bot.light.shadow_enabled = false
			LiveLayers.shine_on(bot.light, 0)
		bot.apply_look()
		if slot == "designs":
			bot.preview_design(id)
		elif slot == "hats":
			bot.preview_hat(id)
		elif slot in ["shells","glows"]:
			bot.preview_finish(slot,id)
			if tiny and slot == "shells":
				# Reveal the crown and the visor shape in the skin catalog.
				# The large live fitting still includes the player's hat.
				bot.preview_hat("")
		bot.set_process(not tiny)
		var hatted := (id != "" if slot == "hats" else Glim.equipped_hat() != "")
		if tiny and slot == "shells":
			hatted = false
		_camera.size = 0.655 if hatted else (0.477 if tiny else 0.53)
		_camera.position = Vector3(-0.48 if not tiny else -0.26,0.22,-1.2)
		_camera.look_at(Vector3(0,0.066 if hatted else 0.016,0))
	else:
		if not pilot:
			pilot = PatchModel.new()
			pilot.set_meta("lumi_style",LumiStyle.current())
			port.add_child(pilot)
			pilot.set_happy(0.95)
		else:
			LumiStyle.apply(pilot,LumiStyle.current())
		_camera.size = 1.94
		_camera.position = Vector3(-1.4,1.45,-3.4)
		_camera.look_at(Vector3(0,0.78,0))
	port.render_target_update_mode = SubViewport.UPDATE_ONCE if tiny else SubViewport.UPDATE_WHEN_VISIBLE
	set_process(not tiny)


func sleep() -> void:
	set_process(false)
	if bot:
		bot.set_process(false)
	if pilot:
		pilot.set_process(false)
	if port:
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not port:
		return
	_elapsed += delta
	var bot_model: Node3D = bot if _juno else pilot
	if bot:
		var d := Tunes.director()
		bot.music_bpm = Tunes.bpm() if d and d.on_air() and not d.listening_paused else 0.0

	if Settings.reduced_motion:
		bot_model.rotation = Vector3.ZERO
		return
	var x := clampf(get_local_mouse_position().x / maxf(1,size.x)-0.5,-0.6,0.6)
	_turn = lerpf(_turn, x*0.19, 1.0-exp(-delta*5))
	bot_model.rotation.y = _turn + sin(_elapsed*0.74)*0.09
	bot_model.rotation.z = 0.0 if _juno else 0.035 + 0.046*sin(_elapsed*1.14)
	if pilot and not _juno:
		pilot.position.y = sin(_elapsed*2.1)*0.038
