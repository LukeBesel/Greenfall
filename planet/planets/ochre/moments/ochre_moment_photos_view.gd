extends Node
## What Lumi sees through an old camera of Sam's (ochre_moment_photos.gd): the view moves behind the
## lens, the brown old picture lies over the same place, and slowly becomes the place as it is now.
## The old picture is the live view taken without its new green, so the two fit to the pixel. Both are
## kept small beside the album's pictures for the board at the truck stop.

const SHADER: Shader = preload("ochre_moment_photos.gdshader")
const Art: GDScript = preload("ochre_moment_photos_art.gd")
const AREA := Vector2(660.0, 440.0)   # the picture on a 1280 x 720 screen, in its middle
const BORDER: float = 20.0
const FOOT: float = 60.0              # the white below it, with Sam's words
const TAKE := Vector2i(960, 640)
const FAR_M: float = 3000.0
const HOLD_S: float = 3.0
const FADE_S: float = 5.5
const AFTER_S: float = 3.2
const DARK: float = 0.6               # SkyDirector.daylight below this counts as night
const MORNING: float = 0.4

var world: Node
var film: Cine
var rect: ColorRect
var words: Label

var _mat: ShaderMaterial
var _hidden: Dictionary = {}  # geometry -> its layers
var _tasks: Array[int] = []
var _held: SkyDirector      # its hour stands still while the film runs
var _was_frozen: bool = false


## The frame's place on a screen this big: the picture, and the scale of everything on it.
static func layout(screen: Vector2) -> Array:
	var k: float = minf(screen.y / 720.0, screen.x / 1280.0)
	var size: Vector2 = AREA * k
	return [Rect2((screen - size) * 0.5, size), k]


## The screen's upright angle of view that shows `fov` inside the picture.
static func screen_fov(fov: float, screen: Vector2) -> float:
	var r: Rect2 = layout(screen)[0]
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * screen.y / r.size.y))


static func file(kind: String, old: bool) -> String:
	return PhotoAlbum.dir().path_join("ochre_sam_%s_%s.jpg" % [kind, "then" if old else "now"])


## Shows it and gives everything back. `eye`: where the lens is, -Z the way it looks.
func play(kind: String, eye: Transform3D, fov: float, text: String, lumi_at: Transform3D) -> void:
	film = Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 7000.0
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var from: Transform3D = film.cam.global_transform
	var from_fov: float = 58.0
	if is_instance_valid(film._prev_cam):
		from_fov = film._prev_cam.fov
	film.cam.fov = from_fov
	var to_fov: float = screen_fov(fov, screen)
	Audio.play("servo", 0.8, -10.0)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var dark := sky != null and sky.daylight < DARK
	if dark or Settings.reduced_motion:  # change lenses under the fade
		film.fade_to(1.0, 0.6)
		if not await film.hold(0.7):
			if dark:
				_held = sky
				_was_frozen = sky.frozen
				sky.time_of_day = MORNING
				sky.spin = sky.phase_for(MORNING, eye.origin)
				sky.frozen = true
			film.cam.global_transform = eye
			film.cam.fov = to_fov
			await film.hold(0.8)
			film.fade_to(0.0, 0.8)
			if not dark:
				await film.hold(0.35)  # same 1.85 seconds as the daylight move
	else:
		film.cam.create_tween().tween_method(func(k: float) -> void:
			film.cam.global_transform = from.interpolate_with(eye, k)
			film.cam.fov = lerpf(from_fov, to_fov, k), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await film.hold(1.85)
	if not film.skipped:
		_step_behind(lumi_at)
		await _show(kind, eye, fov, text)
	await film.end()
	queue_free()


func _show(kind: String, eye: Transform3D, fov: float, text: String) -> void:
	var then: Image = await _take(eye, fov, true)
	if film.skipped:
		return
	var now: Image = await _take(eye, fov, false)
	if then != null and now != null:
		_keep(then, now, kind)
	else:
		then = Art.picture(kind)
	_lay(ImageTexture.create_from_image(then), text)
	Audio.play("clink", 0.8, -9.0)
	var tw: Tween = rect.create_tween()
	tw.tween_method(_slide, 1.0, 0.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(HOLD_S)
	tw.tween_callback(func() -> void: Audio.play("chime", 0.7, -12.0))
	tw.tween_method(func(k: float) -> void: _mat.set_shader_parameter("old", k), 1.0, 0.0, FADE_S).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(k: float) -> void: _mat.set_shader_parameter("shade", k), 0.5, 0.0, FADE_S)
	tw.tween_method(func(k: float) -> void:
		_mat.set_shader_parameter("paper", k)
		words.modulate.a = k, 1.0, 0.0, 1.4)
	if await film.hold(1.1 + HOLD_S + FADE_S + 1.4):
		return
	await film.hold(AFTER_S)


## Lumi stands behind the tripod like a photographer, and nobody is in the picture.
func _step_behind(at: Transform3D) -> void:
	var lumi: Patch = world.get("patch") as Patch
	if lumi != null:
		lumi.place_on_sphere(at.origin + at.basis.y * 0.4, at.basis.z)
		_hide(lumi)
	for c: Node in world.get_children():
		if c is GlimDirector and is_instance_valid((c as GlimDirector).bot):
			_hide((c as GlimDirector).bot)
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.parked() != null:
		_hide(sites.hop.parked())
	# The game's own marks are not in the picture.
	for n: Node in world.find_children("LandmarkBeacon", "", true, false) + world.find_children("*", "Waypoint", true, false):
		_hide(n)


func _hide(root: Node) -> void:
	for g: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).layers != 0:
			_hidden[g] = (g as GeometryInstance3D).layers
			LiveLayers.put(g as GeometryInstance3D, 0)


static func _show_again(them: Dictionary) -> void:
	for g: Variant in them:
		if is_instance_valid(g):
			LiveLayers.put(g as GeometryInstance3D, int(them[g]))
	them.clear()


## The view as a picture. `old`: without the plants that came since. Null where nothing is drawn.
func _take(eye: Transform3D, fov: float, old: bool) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var green: Dictionary = {}
	if old:
		for g: Node in world.find_children("*", "GeometryInstance3D", true, false):
			if (g as GeometryInstance3D).layers != 0 and _is_plant(g as GeometryInstance3D):
				green[g] = (g as GeometryInstance3D).layers
				LiveLayers.put(g as GeometryInstance3D, 0)
	var vp := SubViewport.new()
	vp.size = TAKE
	vp.world_3d = get_viewport().find_world_3d()
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = FAR_M
	vp.add_child(cam)
	add_child(vp)
	cam.global_transform = eye
	cam.current = true
	await RenderingServer.frame_post_draw
	_show_again(green)
	var img: Image = await _read(vp)
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _is_plant(g: GeometryInstance3D) -> bool:
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	var m: Material = g.material_override
	if m == null and mesh != null and mesh.get_surface_count() > 0:
		m = mesh.surface_get_material(0)
	if not m is ShaderMaterial or (m as ShaderMaterial).shader == null:
		return false
	var path: String = (m as ShaderMaterial).shader.resource_path.get_file()
	return path.contains("foliage") or path.contains("flora") or path.contains("grass")


## As the album reads its pictures (systems/extras/album.gd): without a stop where the renderer can.
func _read(vp: SubViewport) -> Image:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	if rd != null:
		var rid: RID = RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
		var got: Array = []
		if rid.is_valid() and rd.texture_get_data_async(rid, 0, func(data: PackedByteArray) -> void: got.append(data)) == OK:
			for i: int in 30:
				await get_tree().process_frame
				if not got.is_empty():
					break
			if not got.is_empty() and (got[0] as PackedByteArray).size() == TAKE.x * TAKE.y * 4:
				return Image.create_from_data(TAKE.x, TAKE.y, false, Image.FORMAT_RGBA8, got[0])
	return vp.get_texture().get_image()


func _keep(then: Image, now: Image, kind: String) -> void:
	DirAccess.make_dir_recursive_absolute(PhotoAlbum.dir())
	var small: Array[Image] = [then.duplicate() as Image, now.duplicate() as Image]
	var paths: Array[String] = [ProjectSettings.globalize_path(file(kind, true)), ProjectSettings.globalize_path(file(kind, false))]
	Art.wear()
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		for i: int in 2:
			small[i].resize(Art.SIZE.x, Art.SIZE.y, Image.INTERPOLATE_LANCZOS)
			if i == 0:
				small[i] = Art.age(small[i])
			small[i].convert(Image.FORMAT_RGB8)
			small[i].save_jpg(paths[i], 0.88), false, "Sam's photograph"))


func _lay(picture: Texture2D, text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30  # under the film's bars
	add_child(layer)
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("picture", picture)
	rect.material = _mat
	layer.add_child(rect)
	words = UITheme.label(text, 20, Color(0.25, 0.17, 0.11))
	words.add_theme_font_override("font", hand())
	words.add_theme_constant_override("outline_size", 0)
	words.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(words)
	_slide(1.0)


## 1: below the screen, 0: over the view. The rest of the screen gets a little darker with it.
func _slide(k: float) -> void:
	var screen: Vector2 = rect.get_viewport_rect().size
	var l: Array = layout(screen)
	var r: Rect2 = l[0]
	var s: float = l[1]
	if Settings.reduced_motion:
		_mat.set_shader_parameter("old", 1.0 - k)
		_mat.set_shader_parameter("paper", 1.0 - k)
		words.modulate.a = 1.0 - k
	else:
		r.position.y += k * (screen.y - r.position.y + BORDER * s)
	_mat.set_shader_parameter("screen", screen)
	_mat.set_shader_parameter("area", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	_mat.set_shader_parameter("border", BORDER * s)
	_mat.set_shader_parameter("foot", FOOT * s)
	_mat.set_shader_parameter("shade", 0.5 * (1.0 - k))
	words.add_theme_font_size_override("font_size", int(21.0 * s))
	words.position = Vector2(r.position.x, r.end.y + 6.0 * s)
	words.size = Vector2(r.size.x, (FOOT - 12.0) * s)


## The interface's letters, leaning: Sam's hand.
static func hand() -> Font:
	var f: FontVariation = (UITheme.face("medium", 0) as FontVariation).duplicate()
	f.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.22, 1.0), Vector2.ZERO)
	return f


func _exit_tree() -> void:
	if is_instance_valid(_held):
		_held.frozen = _was_frozen
	_show_again(_hidden)
	for id: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
