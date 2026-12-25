extends Node
## Does the shader preparation (data/shader_preheat.json) know everything a find, a cosmetic or the rocket can
## bring on screen? What it doesn't know stops the game the first time it is seen (a hat's cloth: 5.6 s on the second
## MacBook, 23 Dec 2026). This builds every one of them, and lists each shader or set of material settings that
## nothing prepares, and each kind of vertices it is drawn with that a plain box doesn't stand for. 20 s:
##   godot --headless --path . res://tools/scene_freezes/find_audit.tscn
## With `-- --write` it adds them to the part of the list that is made in play, after loading.
## tests/test_finds_ready.gd runs the same check.

const Relics := preload("res://systems/field_relics.gd")
const Clues := preload("res://systems/usb_clues.gd")
const COMPRESSED: int = Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
## Vertex data a shader may read -> the words in its code that say so.
const READS: Dictionary = {
	Mesh.ARRAY_FORMAT_COLOR: ["COLOR"], Mesh.ARRAY_FORMAT_TEX_UV: ["UV"], Mesh.ARRAY_FORMAT_TEX_UV2: ["UV2"],
	Mesh.ARRAY_FORMAT_TANGENT: ["TANGENT", "BINORMAL", "NORMAL_MAP"], Mesh.ARRAY_FORMAT_CUSTOM0: ["CUSTOM0"],
	Mesh.ARRAY_FORMAT_CUSTOM1: ["CUSTOM1"], Mesh.ARRAY_FORMAT_CUSTOM2: ["CUSTOM2"], Mesh.ARRAY_FORMAT_CUSTOM3: ["CUSTOM3"]}


func _ready() -> void:
	await get_tree().process_frame
	var found: Dictionary = missing(self)
	for line: String in lines(found):
		print("[finds] " + line)
	print("[finds] %d finds and cosmetics, %d shaders or vertex formats not prepared" % [everything(self).size(), found.size()])
	if "--write" in OS.get_cmdline_user_args():
		write(found)
	get_tree().quit(0 if found.is_empty() else 1)


## What missing() found, in words: also what tests/test_finds_ready.gd shows.
static func lines(found: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in found:
		out.append("%s%s: %s" % ["" if found[key]["listed"] else "NOT LISTED ", key, ", ".join((found[key]["on"] as Dictionary).keys().slice(0, 6))])
		if not (found[key]["formats"] as Dictionary).is_empty():
			out.append("    vertex formats: %s" % ", ".join((found[key]["formats"] as Dictionary).keys()))
	return out


## name -> what builds it: every find, keepsake, hat, look and cosmetic of the game, and the rocket.
static func everything(host: Node) -> Dictionary:
	var out: Dictionary = {}
	for h: Dictionary in Glim.looks("hats"):
		out["hat " + str(h["id"])] = GlimHats.prop.bind(str(h["id"]))
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/eggs.json"))["eggs"]:
		out["curiosity " + str(e["kind"])] = EggProps.build.bind(str(e["kind"]))
	for i: int in 4:
		out["gnome %d" % i] = EggProps.gnome.bind(i)
		out["poster %d" % i] = EggProps.poster.bind(i)
	var planets: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/treasures.json"))["planets"]
	for pid: String in planets:
		for t: Dictionary in planets[pid]["treasures"] + Treasures.others(pid):
			out["keepsake " + str(t["kind"])] = TreasureProps.build.bind(str(t["kind"]))
	for id: String in ["ferry_blue", "lenses", "fare", "radio"]:
		out["relic " + id] = Relics.model.bind(id)
	out["mixtape stick"] = Clues.model
	out["CD"] = CdFinds.build_cd
	out["scratched CD"] = CdFinds.build_cd.bind(true)
	out["first CD"] = CdFinds.build_first_cd
	out["old television"] = VisionTvs.build_tv
	for d: Dictionary in OddFinds.cfg()["finds"]:
		out["odd find " + str(d["id"])] = OddProps.build.bind(str(d["id"]))
	for id: String in ["crate", "mat", "gnome_hat", "teddy_arm"]:
		out["odd " + id] = OddProps.build.bind(id)
	for s: Dictionary in Contracts.shop():
		if str(s.get("kind", "")) == "livery":
			out["robot extra " + str(s["id"])] = Liveries.build.bind(str(s["id"]))
	for slot: String in LumiStyle.PART_SLOTS:
		for o: Dictionary in LumiStyle.options(slot):
			out["Lumi %s %s" % [slot, o["id"]]] = _lumi.bind({slot: str(o["id"])}, host)
	for id: String in LumiStyle.preset_ids():
		out["Lumi look " + id] = _lumi.bind(LumiStyle.preset(id), host)
	for slot: String in ["designs", "hats", "shells", "glows", "tops"]:
		for l: Dictionary in Glim.looks(slot):
			out["Juno %s %s" % [slot, l["id"]]] = _juno.bind(slot, str(l["id"]), host)
	out["rocket, new"] = _rocket.bind(1, ShipModel.COND_SOUND, [], host)
	out["rocket, crashed"] = _rocket.bind(1, ShipModel.COND_WRECK, [], host)
	out["rocket, patched"] = _rocket.bind(1, ShipModel.COND_PATCHED, [], host)  # held by straps
	out["rocket, mended"] = _rocket.bind(1, ShipModel.COND_PATCHED, ShipModel.PIECES, host)
	for look: int in range(1, ShipTiers.MAX_LOOK + 1):
		out["rocket Mk %d" % look] = _rocket.bind(look, ShipModel.COND_SOUND, ShipModel.PIECES, host)
	out["rocket smoke and dust"] = _flight.bind(host)
	return out


## Both dress in _ready(), so they stand in the tree while they are looked at.
static func _lumi(style: Dictionary, host: Node) -> Node3D:
	var m := PatchModel.new()
	m.set_meta("lumi_style", LumiStyle.normalize(style))
	m.preview_variant = str(LumiStyle.normalize(style)["bonus"])
	host.add_child(m)
	return m


static func _juno(slot: String, id: String, host: Node) -> Node3D:
	var b := GlimBot.new()
	b.set_meta("display_model", true)
	host.add_child(b)
	match slot:  # past the locks of the Locker
		"designs": b._preview = id
		"hats": b._preview_hat = id
		"shells": b._try_shell = id
		"glows": b._try_glow = id
	b._apply_paint()
	return b


static func _rocket(look: int, condition: int, pieces: Array, host: Node) -> Node3D:
	var s := ShipModel.new()
	host.add_child(s)
	s.set_look(look, PackedStringArray(pieces), condition)
	return s


## What the first flight throws up: the dust of the engines, the smoke, sparks and rubble of the crash.
static func _flight(host: Node) -> Node3D:
	var hop := HubHop.new()
	host.add_child(hop)
	hop._need_fx()
	hop._build_crash()
	return hop


## key of the list -> {"listed", "formats" (hex, not prepared), "on" (names)}, for what is not prepared.
static func missing(host: Node) -> Dictionary:
	var ready: Array = prepared()
	var out: Dictionary = {}
	var all: Dictionary = everything(host)
	for what: String in all:
		var n: Node3D = (all[what] as Callable).call()
		if n == null:
			continue
		for g: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
			if g is GeometryInstance3D:
				_look(g, what, ready[0], ready[1], out)
		n.free()
	return out


## What the shared list makes ready: [names of shaders and materials, name -> vertex formats].
static func prepared() -> Array:
	var listed: Dictionary = {}
	for part: String in ["", "later_"]:
		for item: Variant in ShaderPreheat._listed(part):
			listed[_name_of(item)] = true
	var layouts: Dictionary = ShaderPreheat._layouts().duplicate(true)
	var late: Dictionary = ShaderPreheat._layouts("later_layouts")
	for key: String in late:
		(layouts.get_or_add(key, []) as Array).append_array(late[key])
	return [listed, layouts]


static func _name_of(item: Variant) -> String:
	if item is Dictionary and (item as Dictionary).has("code"):
		return "code %d" % hash(item["code"])
	return ShaderPreheat._key(item)


static func _look(g: GeometryInstance3D, what: String, listed: Dictionary, layouts: Dictionary, out: Dictionary) -> void:
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	elif g is CPUParticles3D:
		mesh = (g as CPUParticles3D).mesh
	if mesh == null:
		return
	for i: int in mesh.get_surface_count():
		var m: Material = g.material_override
		if m == null and g is MeshInstance3D:
			m = (g as MeshInstance3D).get_active_material(i)
		if m == null:
			m = mesh.surface_get_material(i)
		while m:
			_note(m, (mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else 0, what, listed, layouts, out)
			m = m.next_pass


static func _note(m: Material, format: int, what: String, listed: Dictionary, layouts: Dictionary, out: Dictionary) -> void:
	var item: Variant = null
	var code: String = ""
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sh: Shader = (m as ShaderMaterial).shader
		code = sh.code
		item = sh.resource_path if sh.resource_path.begins_with("res://") and not sh.resource_path.contains("::") else {"code": code}
	elif m is BaseMaterial3D:
		item = ShaderPreheat.settings_of(m)
	if item == null or not ShaderWarmup._spatial(m):
		return
	var key: String = _name_of(item)
	var hex: String = "%x" % (format & (0xffffff | COMPRESSED))
	var odd: bool = format != 0 and _read(format, m, code) != _read(0x1017, m, code) and hex not in (layouts.get(key, []) as Array)
	if listed.has(key) and not odd:
		return
	var e: Dictionary = out.get_or_add(key, {"listed": listed.has(key), "formats": {}, "on": {}, "item": item})
	e["on"][what] = true
	if odd:
		e["formats"][hex] = true


## The part of a vertex format that this material's shader reads, and whether it is packed: what a pipeline is
## made for.
static func _read(format: int, m: Material, code: String) -> int:
	var out: int = format & COMPRESSED
	if m is BaseMaterial3D:
		var b: BaseMaterial3D = m
		out |= format & Mesh.ARRAY_FORMAT_TEX_UV
		if b.vertex_color_use_as_albedo:
			out |= format & Mesh.ARRAY_FORMAT_COLOR
		if b.normal_enabled or b.anisotropy_enabled or b.heightmap_enabled:
			out |= format & Mesh.ARRAY_FORMAT_TANGENT
		return out
	for bit: int in READS:
		for word: String in READS[bit]:
			if RegEx.create_from_string("\\b%s\\b" % word).search(code):
				out |= format & bit
	return out


## Adds what is missing to the parts of the list that are made after loading.
static func write(found: Dictionary) -> void:
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ShaderPreheat.LIST))
	for key: String in found:
		var item: Variant = found[key]["item"]
		if key.begins_with("code "):
			print("[finds] made in code, give it a file first: %s" % key)
			continue
		if not found[key]["listed"]:
			var part: String = "later_shaders" if item is String else "later_materials"
			(list.get_or_add(part, []) as Array).append(item)
		var formats: Dictionary = found[key]["formats"]
		if not formats.is_empty():
			(list.get_or_add("later_layouts", {}).get_or_add(key, []) as Array).append_array(formats.keys())
	for part: String in ["later_shaders", "later_materials"]:
		(list[part] as Array).sort_custom(func(a: Variant, b: Variant) -> bool: return ShaderPreheat._key(a) < ShaderPreheat._key(b))
	var f := FileAccess.open(ShaderPreheat.LIST, FileAccess.WRITE)
	f.store_string(JSON.stringify(list, "\t") + "\n")
	print("[finds] written to %s" % ShaderPreheat.LIST)
