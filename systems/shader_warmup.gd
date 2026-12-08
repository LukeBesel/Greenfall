class_name ShaderWarmup
extends Node
## [intro2] Draws every material of a freshly loaded scene once, behind the loading screen, so the
## shaders and pipelines compile there instead of on the first gameplay frames (a hitch, or a
## flat-colour flash where a material isn't ready yet).
## For each viewport (the main one and any SubViewport with its own 3D world) a small rig of tiny
## quads, one per shader, sits just in front of that viewport's camera for a few frames, then is
## freed. The scene itself also renders underneath the cover meanwhile.
## [stutter] What the warm-up covers:
## - every shader in the whole tree, autoloads included (Vfx's bursts and floating text live under
##   the Vfx autoload, not the scene, and were never drawn before their first use in play);
## - one quad per shader, not per material object: pipelines belong to the shader, so 450 material
##   copies came down to the shaders they use (a material's next pass counts as its own shader);
## - in the game scene, the shaders recorded in data/shader_warm.json: materials made later in play
##   (robots, plants growing, effects, the rocket, Glim, night, the ending, menus) that the scene
##   does not hold yet at load (ShaderWatch, `--shader-watch --shader-watch-record`, refreshes it);
## - Label3D / Sprite3D: the engine's 2D-in-3D material per flag set (a label drawn in a new way
##   compiled on its first show);
## - canvas (2D) materials: Godot never precompiles those; a tiny rect per material draws once
##   under the cover;
## - on High and up, an omni light with shadows (Glim's lantern is the only one, and the first omni
##   shadow in a session compiles the cube-shadow pipelines of everything round it).
## The shaders the warm-up made stay alive for the session (`_kept`, small materials without the
## scene's textures), so a material made, freed and made again (the rocket's flame, a burst ring)
## does not compile its shader each time.

const MAX_MATERIALS: int = 900
const FRAMES: int = 5
## [v6qa] Materials shown a frame: compiling every pipeline in the one frame the rig appeared froze the
## loading screen for that frame (the warm-up frame). In batches the bar and Lumi keep moving; the
## total work is the same and the batches overlap the frames the loader shows anyway.
const BATCH: int = 64
const RECORD_PATH := "res://data/shader_warm.json"

## [stutter] key -> a light material (or Shader) holding that shader alive for the session.
static var _kept: Dictionary = {}
## [stutter] Keys the last warm-up drew (ShaderWatch counts them as seen).
static var warmed: Dictionary = {}
static var _placeholder: Texture2D
static var _recorded: Dictionary = {}
static var _recorded_read: bool = false

var _rigs: Array[Node] = []
var _frames: int = 0
var _need: int = FRAMES
var _count: int = 0
var _started: bool = false
var _pending: Array[Node] = []  # [v6qa] made, not yet shown
var stats: Dictionary = {}


func start(scene: Node) -> void:
	_started = true
	# Headless runs and screenshot tooling (software Vulkan, slow frames) need just one pass.
	_need = 1 if DisplayServer.get_name() == "headless" or DevHooks.has("shot") else FRAMES
	var batched: bool = _need > 1  # [v6qa] headless and shot runs compile nothing: one pass as before
	var root: Node = scene.get_tree().root if scene.is_inside_tree() else scene
	var main_vp: Viewport = scene.get_viewport() if scene.is_inside_tree() else null
	var by_vp: Dictionary = {}  # Viewport -> {key -> Material}
	var flat_by_vp: Dictionary = {}  # Viewport -> {key -> descriptor}
	var canvas: Dictionary = {}  # key -> Material
	var objects: int = 0
	var key_of: Dictionary = {}  # material instance id -> key (a material is keyed once)
	for n: Node in root.find_children("*", "", true, false):
		if n is GeometryInstance3D:
			var gi: GeometryInstance3D = n
			var vp: Viewport = gi.get_viewport()
			if vp == null:
				continue
			if not by_vp.has(vp):
				by_vp[vp] = {}
				flat_by_vp[vp] = {}
			if (gi is Label3D or gi is SpriteBase3D) and gi.material_override == null:
				var fe: Array = ShaderWatch.flat3d_entry(gi)
				(flat_by_vp[vp] as Dictionary)[fe[0]] = fe[1]
			for m: Material in _materials_of(gi):
				var mm: Material = m
				var depth: int = 0
				while mm != null and depth < 4:  # a next pass is a shader of its own
					objects += 1
					var id: int = mm.get_instance_id()
					if not key_of.has(id):
						key_of[id] = _key(mm) if _spatial(mm) else ""
					var k: String = key_of[id]
					if k != "" and not (by_vp[vp] as Dictionary).has(k):
						(by_vp[vp] as Dictionary)[k] = mm
					mm = mm.next_pass
					depth += 1
		elif n is CanvasItem and (n as CanvasItem).material != null:
			var cm: Material = (n as CanvasItem).material
			if not key_of.has(cm.get_instance_id()):
				key_of[cm.get_instance_id()] = _key(cm) if _canvas(cm) else ""
			var ck: String = key_of[cm.get_instance_id()]
			if ck != "" and not canvas.has(ck):
				canvas[ck] = cm
	# [stutter] Shaders the game makes later in play (data/shader_warm.json), for the game scene.
	var extra: int = 0
	if main_vp != null and _wants_recorded(scene):
		if not by_vp.has(main_vp):
			by_vp[main_vp] = {}
			flat_by_vp[main_vp] = {}
		for k: String in recorded():
			var d: Dictionary = recorded()[k]
			match str(d.get("type", "")):
				"base", "shader", "canvas_item":
					if canvas.has(k) or (by_vp[main_vp] as Dictionary).has(k):
						continue
					var mat: Material = material_from(k, d)
					if mat and _spatial(mat):
						(by_vp[main_vp] as Dictionary)[k] = mat
						extra += 1
					elif mat and _canvas(mat):
						canvas[k] = mat
						extra += 1
				"flat3d":
					if not (flat_by_vp[main_vp] as Dictionary).has(k):
						(flat_by_vp[main_vp] as Dictionary)[k] = d
						extra += 1
	# Keep every shader alive for the session.
	for vp: Viewport in by_vp:
		var mats: Dictionary = by_vp[vp]
		for k: String in mats:
			_keep(k, mats[k])
	for k2: String in canvas:
		_keep(k2, canvas[k2])
	var quads: int = 0
	for vp: Viewport in by_vp:
		var cam: Camera3D = vp.get_camera_3d()
		if cam == null:
			continue
		var rig := Node3D.new()
		rig.name = "ShaderWarmupRig"
		cam.add_child(rig)
		var mats2: Array = (by_vp[vp] as Dictionary).values()
		if mats2.size() > MAX_MATERIALS:
			mats2.resize(MAX_MATERIALS)
		var flats: Dictionary = flat_by_vp[vp]
		var total: int = mats2.size() + flats.size()
		var side: int = int(ceil(sqrt(float(maxi(total, 1)))))
		var quad := QuadMesh.new()
		quad.size = Vector2(0.004, 0.004)
		var z: float = -maxf(cam.near * 4.0, 0.5)
		var i: int = 0
		for m: Material in mats2:
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batched else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # [v6qa] the shadow (depth) pass's pipelines too
			mi.position = _cell(i, side, z)
			rig.add_child(mi)
			_queue(mi, batched)
			i += 1
		for k: String in flats:  # [stutter] Label3D / Sprite3D variants
			var g: GeometryInstance3D = _flat3d(flats[k])
			if g == null:
				continue
			g.position = _cell(i, side, z)
			rig.add_child(g)
			_queue(g, batched)
			i += 1
		quads += i
		if batched and vp == main_vp and Settings.quality >= Settings.Quality.HIGH:
			# [stutter] Glim's lantern (OmniLight3D, shadows on High+) is the game's only shadowed omni
			# light and comes later: the first omni shadow compiles a cube-shadow pipeline for every
			# caster round it. One small shadowed omni over the rig, under the cover, does it here.
			var ol := OmniLight3D.new()
			ol.name = "WarmOmni"
			ol.shadow_enabled = true
			ol.omni_range = 0.6
			ol.light_energy = 0.01
			ol.position = Vector3(0.0, 0.0, z + 0.1)
			rig.add_child(ol)
		_rigs.append(rig)
	if not canvas.is_empty():  # [stutter] canvas materials: a 2 px rect each, under the loading cover
		var cl := CanvasLayer.new()
		cl.name = "ShaderWarmupCanvas"
		cl.layer = 119  # the loading screen is layer 120
		add_child(cl)
		var j: int = 0
		for k3: String in canvas:
			var r := ColorRect.new()
			r.material = canvas[k3]
			r.size = Vector2(2, 2)
			r.position = Vector2(8 + (j % 40) * 3, 8 + (j / 40) * 3)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cl.add_child(r)
			_queue(r, batched)
			j += 1
		_rigs.append(cl)
	_count = quads + canvas.size()
	for vp: Viewport in by_vp:
		for k: String in (by_vp[vp] as Dictionary):
			warmed[k] = true
		for k: String in (flat_by_vp[vp] as Dictionary):
			warmed[k] = true
	for k: String in canvas:
		warmed[k] = true
	stats = {"objects": objects, "shaders": quads, "canvas": canvas.size(), "recorded": extra, "kept": _kept.size()}
	print("[warmup] %d shaders across %d viewports (%d material uses; %d recorded from play, %d canvas)" % [quads, _rigs.size() - (1 if not canvas.is_empty() else 0), objects, extra, canvas.size()])


func _queue(n: Node, batched: bool) -> void:
	if batched:
		n.set("visible", false)
		_pending.append(n)


static func _cell(i: int, side: int, z: float) -> Vector3:
	var gx: float = (float(i % side) / maxf(side - 1, 1) - 0.5) * 0.3
	var gy: float = (float(i / side) / maxf(side - 1, 1) - 0.5) * 0.2
	return Vector3(gx, gy, z)


## The shader key ShaderWatch uses (one pipeline set per key).
static func _key(m: Material) -> String:
	var e: Array = ShaderWatch.material_entry(m)
	return str(e[0]) if not e.is_empty() else "obj:%d" % m.get_instance_id()


static func _keep(k: String, m: Material) -> void:
	if _kept.has(k) or k.begins_with("obj:"):
		return
	if m is ShaderMaterial:  # the very Shader object: a copy of its code would compile again
		var sm := ShaderMaterial.new()
		sm.shader = (m as ShaderMaterial).shader
		_kept[k] = sm
		return
	var e: Array = ShaderWatch.material_entry(m)
	if e.is_empty():
		return
	var light: Material = material_from(k, e[1])
	if light:
		_kept[k] = light


static func _wants_recorded(scene: Node) -> bool:
	return not scene.scene_file_path.ends_with("main_menu.tscn")


static func recorded() -> Dictionary:
	if not _recorded_read:
		_recorded_read = true
		if FileAccess.file_exists(RECORD_PATH):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECORD_PATH))
			if d is Dictionary:
				_recorded = (d as Dictionary).get("keys", {})
	return _recorded


## A material with the given key's shader and nothing else (no textures of the scene's: a 1 px
## placeholder stands in for each set texture slot, which is what picks the shader).
static func material_from(k: String, d: Dictionary) -> Material:
	if _kept.has(k):
		return _kept[k]
	match str(d.get("type", "")):
		"shader":
			var sh: Shader = null
			if d.has("path"):
				if not ResourceLoader.exists(str(d["path"])):
					return null
				sh = load(str(d["path"])) as Shader
			elif d.has("code"):
				sh = shared_shader(str(d["code"]))
			if sh == null:
				return null
			var sm := ShaderMaterial.new()
			sm.shader = sh
			return sm
		"base":
			var cls: String = str(d.get("class", "StandardMaterial3D"))
			if not ClassDB.class_exists(cls) or not ClassDB.is_parent_class(cls, "BaseMaterial3D"):
				return null
			var bm: BaseMaterial3D = ClassDB.instantiate(cls)
			var props: Dictionary = d.get("props", {})
			for p: String in props:
				if not (p in bm):
					continue
				var v: Variant = props[p]
				if str(v) == "tex":
					bm.set(p, _tex())
				elif typeof(v) == TYPE_FLOAT:
					bm.set(p, int(v) if typeof(bm.get(p)) == TYPE_INT else v)
				else:
					bm.set(p, v)
			return bm
		"canvas_item":
			var cim := CanvasItemMaterial.new()
			var p2: Dictionary = d.get("props", {})
			cim.blend_mode = int(p2.get("blend_mode", 0)) as CanvasItemMaterial.BlendMode
			cim.light_mode = int(p2.get("light_mode", 0)) as CanvasItemMaterial.LightMode
			cim.particles_animation = bool(p2.get("particles_animation", false))
			return cim
	return null


## [stutter] One Shader object per shader code for the session. A shader made in code with
## `Shader.new()` compiles every time a new object is made (per robot, per effect); the game's
## code shaders come from here instead, so the warm-up's recorded copy is the one play uses.
static var _shared_code: Dictionary = {}  # code hash -> Shader


static func shared_shader(code: String) -> Shader:
	var h: int = code.hash()
	var sh: Shader = _shared_code.get(h)
	if sh == null or sh.code != code:
		sh = Shader.new()
		sh.code = code
		_shared_code[h] = sh
	return sh


static func _tex() -> Texture2D:
	if _placeholder == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 1))
		_placeholder = ImageTexture.create_from_image(img)
	return _placeholder


## A Label3D / Sprite3D drawn with the given flags (ShaderWatch.flat3d_entry).
static func _flat3d(d: Dictionary) -> GeometryInstance3D:
	var g: GeometryInstance3D
	if str(d.get("class", "")) == "Label3D":
		var l := Label3D.new()
		l.text = "."
		l.pixel_size = 0.0005
		l.font_size = 8
		l.outline_size = 0
		g = l
	else:
		var s := Sprite3D.new()
		s.texture = _tex()
		s.pixel_size = 0.004
		g = s
	var props: Dictionary = d.get("props", {})
	for p: String in props:
		if p in g:
			var v: Variant = props[p]
			g.set(p, int(v) if typeof(v) == TYPE_FLOAT and typeof(g.get(p)) == TYPE_INT else v)
	return g


static func _canvas(m: Material) -> bool:
	if m is CanvasItemMaterial:
		return true
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM
	return false


static func _spatial(m: Material) -> bool:
	if m is BaseMaterial3D:
		return true
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return sh != null and sh.get_mode() == Shader.MODE_SPATIAL
	return false


static func _materials_of(gi: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if gi.material_override:
		out.append(gi.material_override)
	if gi.material_overlay:
		out.append(gi.material_overlay)
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		var mi: MeshInstance3D = gi
		mesh = mi.mesh
		if mesh:
			for i: int in mesh.get_surface_count():
				var o: Material = mi.get_surface_override_material(i)
				if o:
					out.append(o)
	elif gi is MultiMeshInstance3D:
		var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
		mesh = mm.mesh if mm else null
	elif gi is CPUParticles3D:
		mesh = (gi as CPUParticles3D).mesh
	if mesh and gi.material_override == null:
		for i: int in mesh.get_surface_count():
			var sm: Material = mesh.surface_get_material(i)
			if sm:
				out.append(sm)
	return out


func _process(_delta: float) -> void:
	if not _started:
		return
	if not _pending.is_empty():  # [v6qa] the next batch; the frame count starts once all are shown
		for k: int in mini(BATCH, _pending.size()):
			var n: Node = _pending.pop_back()
			if is_instance_valid(n):
				n.set("visible", true)
		return
	_frames += 1
	if _frames >= _need:
		for r: Node in _rigs:
			if is_instance_valid(r):
				r.queue_free()
		_rigs.clear()


func progress() -> float:
	var batches: int = ceili(float(_count) / BATCH) if _need > 1 else 0
	var left: int = ceili(float(_pending.size()) / BATCH)
	return clampf(float(batches - left + _frames) / float(batches + _need), 0.0, 1.0)


func finished() -> bool:
	return _started and _frames >= _need


func _exit_tree() -> void:
	for r: Node in _rigs:
		if is_instance_valid(r):
			r.queue_free()
