class_name OchreSites
extends RefCounted
## [planet-ochre] Ochre's hub sites as placeable prefabs for the walkable globes. Each builds a
## compact local scene (about 60-100 m across) on a locally flat patch under `root`: local +Y is up,
## the origin is the site centre, nothing assumes a world origin, horizon or far terrain.
##   OchreSites.build(id, root, stage, restoration) -> Node3D
##     id           "hub_base" | "toppled_excavator" | "pit_fragment" | "oasis" (data/planets.json ochre.sites)
##     stage        base level 1..5: 1 ruined, 2-3 fixed up, 4-5 futuristic
##     restoration  0..1: how far the site's ground is restored (junk clears, plants and crops spread)
## Rebuild (free the returned node, call build again) when stage or restoration changes much.
## Fully trashed while ruined: tailings, crates, drill scrap and boulders over the whole patch.

const SITES: Array[String] = ["hub_base", "toppled_excavator", "pit_fragment", "oasis"]

# Radial paths in fortieths of a turn. The western path skirts the dome.
const TERRACE_PATHS := [5, 12, 25, 35]
## A base's sand lies this far above the globe's level ground, under everything laid on it.
const GROUND_LIFT_M: float = 0.012
const RUBBLE: String = "ochre_rubble"  # the big heaps of broken rock in _scatter
const SANDSTONE: Array[Color] = [Color(0.84, 0.7, 0.54), Color(0.78, 0.62, 0.47), Color(0.88, 0.76, 0.61), Color(0.76, 0.58, 0.44)]


static func _path_angle(a: float) -> float:
	var gap := PI
	for lane: int in TERRACE_PATHS:
		gap = minf(gap, absf(angle_difference(a, TAU * lane / 40.0)))
	return gap


static var _mats: Dictionary = {}
## Footprints to keep palms and scrap off (hero buildings, the silo, the dome): [Vector2 xz, radius].
static var _avoid: Array = []
## The terrain material of the site being built (the bench wall and other ground-like parts share it).
static var _tmat: ShaderMaterial
## How much of the usual planting the site being built gets (the glass flats and the slag stay sparse).
static var _green: float = 1.0
## Palms in the usual planting (the glass flats keep to low desert plants).
static var _palms: bool = true
## The ground patch of the site being built (its vertices, ring by ring along each spoke), so
## tracks, slabs and rails can lie on the drifts instead of cutting through them: ground_y().
static var _gv := PackedVector3Array()
static var _g_rings: int = 0
static var _g_spokes: int = 0
static var _g_radius: float = 1.0
## Level ground (x, z, radius) under the big things that stand at height 0: the drifts ran up to a
## metre deep through houses and trucks.
static var _flats: Array[Vector3] = []
## The cordon round the fallen digger (its two half widths) runs along a swept lane: its boards stand
## on level ground, low enough for the crew to walk over as before.
const CORDON := Vector2(34.0, 30.0)
static var _cordon: bool = false
const FLATS: Dictionary = {
	"start": [Vector3(17.0, -18.0, 7.0), Vector3(25.0, -21.0, 7.0), Vector3(-16.0, -19.0, 8.0), Vector3(-19.0, 1.0, 8.0), Vector3(-18.0, 5.0, 8.0), Vector3(-31.0, -5.0, 13.0), Vector3(26.0, 17.0, 11.0), Vector3(4.0, -26.0, 9.0), Vector3(-26.0, 19.0, 10.0), Vector3(24.0, 4.5, 8.0)],
	"hub_base": [Vector3(19.0, -12.0, 8.0), Vector3(-7.0, -21.0, 8.0), Vector3(-19.0, 1.0, 8.0), Vector3(-22.0, -15.0, 14.0), Vector3(22.0, 16.0, 11.0), Vector3(-23.0, 16.0, 10.0), Vector3(24.0, 4.5, 8.0)],
	"hub_base:slag": [Vector3(21.0, -17.0, 10.0), Vector3(-19.0, 1.0, 8.0), Vector3(-22.0, -14.0, 11.0), Vector3(22.0, 16.0, 11.0), Vector3(-23.0, 16.0, 10.0)],
	"hub_base:mirrors": [Vector3(21.0, -17.0, 7.0), Vector3(-22.0, -15.0, 15.0), Vector3(-23.0, 16.0, 9.0)],
	"toppled_excavator": [Vector3(-25.0, 11.0, 6.0)],
	"toppled_excavator:truck": [Vector3(-19.0, -18.0, 12.0), Vector3(2.0, -27.0, 6.0), Vector3(30.0, 8.0, 3.0)],
	"oasis": [Vector3(-27.0, 13.0, 12.0), Vector3(30.0, -12.0, 5.5), Vector3(25.0, 2.0, 3.0)],
}


static func build(id: String, root: Node3D, stage: int, restoration: float, opts: Dictionary = {}) -> Node3D:
	var budget: BuildBudget = BuildBudget.current
	BuildBudget.current = null  # in one go
	var site: Variant = _make.call(id, root, stage, restoration, opts)
	BuildBudget.current = budget
	return site as Node3D


## The same, a few ms a frame while a BuildBudget is open: a base that went up in one frame as Lumi
## came back to it stopped the game for up to a second. Null when the base went away meanwhile.
static func build_async(root: Node3D, id: String, stage: int, restoration: float, opts: Dictionary = {}) -> Node3D:
	return await _make(id, root, stage, restoration, opts)


## Between two steps of a build: hands the frame back once its share is used up. What the steps leave
## for each other in this script is put back afterwards, another base may have been built meanwhile.
## False when the site is gone or the game is closing.
static func breathe(site: Variant, at: String) -> bool:  # it may be freed already
	if not BuildBudget.due():
		return is_instance_valid(site) and not BuildBudget.closing
	var kept: Array = _kept()
	return await BuildBudget.breath("ochre:" + at) and _go_on(site, kept)


## Before _kb(): the building's mesh, mostly made on a worker. False when the site is gone.
static func _kb_ready(site: Variant, kind: String, stage: int, seed_v: int) -> bool:
	if not BuildBudget.active():
		return true
	var kept: Array = _kept()
	return await KitBuilding.warm(kind, kit_state(stage), seed_v, KIT_PALETTE) and _go_on(site, kept)


static func _kept() -> Array:
	return [_avoid, _tmat, _green, _palms, _gv, _g_rings, _g_spokes, _g_radius, _flats, _cordon]


static func _go_on(site: Variant, kept: Array) -> bool:
	_avoid = kept[0]
	_tmat = kept[1]
	_green = kept[2]
	_palms = kept[3]
	_gv = kept[4]
	_g_rings = kept[5]
	_g_spokes = kept[6]
	_g_radius = kept[7]
	_flats = kept[8]
	_cordon = kept[9]
	return is_instance_valid(site) and not (site as Node).is_queued_for_deletion()


static func _make(id: String, root: Node3D, stage: int, restoration: float, opts: Dictionary) -> Node3D:
	var site := Node3D.new()
	site.name = "OchreSite_" + id
	root.add_child(site)
	# [planet-ochre] Per-hub opts (SiteBuilders.site_opts): the hub's data entry picks a variant,
	# hub 0 is the start yard (its machines stand on VerdanceSite.START_YARD_ANCHORS).
	var hub: Dictionary = opts.get("hub", {}) if opts.get("hub") is Dictionary else {}
	var variant: String = str(hub.get("variant", ""))
	var start: bool = opts.has("hub_index") and int(opts["hub_index"]) == 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + stage * 31 + int(opts.get("seed", 0))
	var st: int = clampi(stage, 1, 5)
	var r: float = clampf(restoration, 0.0, 1.0)
	var tmat: ShaderMaterial = terrain_mat(r, st)
	# Strata and slopes follow the site's own up (a site on a globe is tilted in world space).
	var frame: Transform3D = root.global_transform if root.is_inside_tree() else root.transform
	tmat.set_shader_parameter("local_up", frame.basis.y.normalized())
	tmat.set_shader_parameter("local_origin", frame.origin)
	_avoid = []
	_tmat = tmat
	_green = {"glass": 0.36, "slag": 0.45, "mirrors": 0.6}.get(variant, 1.0)
	_palms = variant != "glass"
	_gv = PackedVector3Array()
	_flats = []
	_flats.assign(FLATS.get("start" if start else "%s:%s" % [id, variant], FLATS.get(id, [])))
	_cordon = id == "toppled_excavator" and variant != "truck"
	ground_look(tmat, id, variant, st, r)
	var party: Rect2 = evening_ground(hub)
	if start:
		site.set_meta("keep_clear", Museum.ground("ochre"))  # built later: no boulder or crate on its floor
	elif party.has_area():
		site.set_meta("keep_clear", party)
		_flats.append(Vector3(party.get_center().x, party.get_center().y, 6.5))
	var lm: Dictionary = {}
	match id:
		"hub_base":
			_ground(site, tmat, 46.0, 0.0, rng)
			lm = await _hub_base(site, st, r, rng, variant, start)
			if not await breathe(site, "yard"):
				return null
			_scatter(site, 44.0, 17.0, st, r, rng, 1100)
		"toppled_excavator":
			_ground(site, tmat, 48.0, 0.0, rng)
			if variant == "truck":
				lm = await OchreHubs.truck_stop(site, st, r, rng)
			else:
				await _toppled(site, st, r, rng)
				if not is_instance_valid(site):
					return null
				var wa: Vector3 = site.get_meta("wheel_at", Vector3(30.0, 10.0, 0.0))
				lm = {"pos": Vector3(wa.x - 9.0, 0, wa.z + 13.5), "top": Vector3(wa.x, wa.y + 10.5, wa.z)}
			if not await breathe(site, "wreck"):
				return null
			_scatter(site, 46.0, 13.0 if variant != "truck" else 15.0, st, r, rng, 1100)
		"pit_fragment":
			await _pit(site, tmat, st, r, rng)
		"oasis":
			_ground(site, tmat, 40.0, 1.0, rng)
			lm = await _oasis(site, st, r, rng, variant)
			if not await breathe(site, "spring"):
				return null
			_scatter(site, 38.0, 17.0, st, r, rng, 800)
		_:
			push_warning("OchreSites: unknown site %s" % id)
	if not await breathe(site, "scatter"):
		return null
	if st == 2 or st == 3:
		_clean_repaired(site)
	var dirt := tmat.duplicate() as ShaderMaterial
	dirt.set_shader_parameter("open_ground", true)
	KitMesh.own_dirt(site, dirt)
	if not lm.is_empty():
		site.set_meta("landmark", lm)  # [planet-ochre] HubPurpose.landmark(): {pos (the wake console), top (the beacon)}
	return site


## Where a base celebrates once half of its land is clean (evenings.json, the first place in "at"): level, and
## nothing strewn on it. No area for a base without an evening.
static func evening_ground(hub: Dictionary) -> Rect2:
	var towns: Dictionary = TownEvenings.cfg("ochre").get("towns", {})
	var at: Array = (towns.get(str(hub.get("id", "")), {}) as Dictionary).get("at", [])
	return Rect2(float(at[0][0]) - 5.8, float(at[0][1]) - 5.8, 11.6, 11.6) if not at.is_empty() else Rect2()


## Each base's own ground, so two bases built from one prefab do not share a floor: Bench Cut
## stands on the pit's red gravel, Mirror Field on a pale salt floor, Slag Dunes on dark clinker,
## Sun-Glass Flats on sheets of fused glass with no crops, the truck stop on oil-darkened sand.
static func ground_look(m: ShaderMaterial, id: String, variant: String, stage: int, restore: float) -> void:
	match variant:
		"bench":
			m.set_shader_parameter("ground_tint", Vector3(1.0, 0.8, 0.7))
		"mirrors":
			m.set_shader_parameter("salt_floor", 0.8)
			m.set_shader_parameter("c_salt", Vector3(0.42, 0.37, 0.295))
		"slag":
			m.set_shader_parameter("slag_amt", lerpf(0.95, 0.55, restore) if stage <= 3 else 0.5)
		"glass":
			# Ruined: sheets of dull glass in a salt crust. Cleaned: the crust gives way to pale
			# swept ground (never the pit's red gravel), the sheets stay.
			m.set_shader_parameter("glass_amt", lerpf(0.8, 0.42, clampf(restore * 1.6, 0.0, 1.0)))
			m.set_shader_parameter("crop_amt", 0.0)
			m.set_shader_parameter("salt_floor", clampf(restore * 1.6, 0.0, 1.0))
			m.set_shader_parameter("c_salt", Vector3(0.42, 0.385, 0.33).lerp(Vector3(0.48, 0.4, 0.31), clampf(restore * 1.6, 0.0, 1.0)))
			m.set_shader_parameter("ground_tint", Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.06, 1.0, 0.92), restore))
		"truck":
			m.set_shader_parameter("ground_tint", Vector3(0.9, 0.86, 0.82))
		_:
			if id == "toppled_excavator":
				m.set_shader_parameter("ground_tint", Vector3(1.0, 0.9, 0.82))


# --- Materials (static, shared by every site) -------------------------------------------------------

static func _pal(key: String, fb: Color) -> Color:
	var a: Variant = (PlanetEnvs.entry("ochre").get("palette", {}) as Dictionary).get(key, [])
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return fb


## The Ochre terrain material for one site (its own restore / stage uniforms).
static func terrain_mat(restore: float, stage: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/ochre/ochre_terrain.gdshader")
	for pair: Array in [["tex_wall", "quarry_wall", "diff"], ["nrm_wall", "quarry_wall", "nor_gl"], ["tex_bench", "red_laterite_soil_stones", "diff"],
			["nrm_bench", "red_laterite_soil_stones", "nor_gl"], ["tex_sand", "sand_01", "diff"], ["tex_crack", "mud_cracked_dry_03", "diff"],
			["tex_leaf", "leafy_grass", "diff"], ["tex_soil", "farm_soil", "diff"]]:
		m.set_shader_parameter(pair[0], AssetLib.tex(pair[1], pair[2]))
	for k: String in ["ochre", "terracotta", "cream", "plum", "salt", "line"]:
		var u: String = {"ochre": "c_ochre", "terracotta": "c_terra", "cream": "c_cream", "plum": "c_plum", "salt": "c_salt", "line": "c_line"}[k]
		var c: Color = _pal(k, Color.WHITE)
		m.set_shader_parameter(u, Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("restore", restore)
	m.set_shader_parameter("stage", float(stage))
	# Salt crust reads as crust, not a white glare (it was overbright under the closest suns; at 0.74 it
	# still came out pure white on a graphics card, its cracks and texture gone).
	m.set_shader_parameter("c_salt", Vector3(0.42, 0.375, 0.305))
	m.set_shader_parameter("pan_amt", 0.0)
	return m


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"paint_ruin":
			m = Mats.worn_paint(_pal("rig_yellow", Color(0.86, 0.62, 0.12)), 0.42, 0.9, 3.0, 0.8)
		"paint_mid":
			m = Mats.worn_paint(_pal("rig_yellow", Color(0.86, 0.62, 0.12)).lerp(Color(0.92, 0.7, 0.3), 0.3), 0.93, 0.18, 3.0, 0.35)
		"paint_future":
			var w := StandardMaterial3D.new()
			w.albedo_color = Color(0.9, 0.87, 0.8)
			w.roughness = 0.32
			w.metallic = 0.15
			w.clearcoat_enabled = true
			w.clearcoat = 0.4
			m = w
		"rust_wall":
			m = Mats.worn_paint(Color(0.55, 0.42, 0.3), 0.35, 0.95, 7.0, 0.9)
		"wall_mid":
			m = Mats.worn_paint(_pal("cream", Color(0.9, 0.8, 0.62)).darkened(0.05), 0.9, 0.2, 7.0, 0.4)
		"corr_ruin":
			m = AssetLib.pbr_material("rusted_shutter", 0.3, Color(0.85, 0.7, 0.6), true)
		"corr":
			m = AssetLib.pbr_material("corrugated_iron", 0.3, Color(0.95, 0.9, 0.82), true)
		"steel":
			m = Mats.metal("steel")
		"dark":
			m = Mats.metal("dark_steel")
		"glass":
			m = Mats.glass(Color(0.08, 0.1, 0.12, 0.95), 0.08)
		"glass_broken":
			m = Mats.glass(Color(0.1, 0.1, 0.1, 0.35), 0.6)
		"concrete":
			m = AssetLib.pbr_material("concrete_wall_008", 0.25, Color(0.85, 0.78, 0.68), true)
		"sandstone":  # the quarry rock, cut fresh: the raw texture is far darker than the blocks
			var ss: StandardMaterial3D = OchreHubs.rock_mat().duplicate()
			ss.albedo_color = Color(1.75, 1.6, 1.45)
			m = ss
		"stump":
			var sm: StandardMaterial3D = OchreHubs.rock_mat().duplicate()  # grey-brown dead palm wood
			sm.albedo_color = Color(1.0, 0.82, 0.64)
			sm.uv1_scale = Vector3(1.6, 0.25, 1.6)
			m = sm
		"slab":
			m = AssetLib.pbr_material("dirty_concrete", 0.2, Color(0.9, 0.8, 0.7), true)
		"terra":
			m = AssetLib.pbr_material("red_brick", 0.5, Color(0.95, 0.62, 0.48), true)
		"cream":
			var c := StandardMaterial3D.new()
			c.albedo_color = _pal("cream", Color(0.9, 0.8, 0.62)).lightened(0.15)
			c.roughness = 0.6
			m = c
		"leaf":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.5, 0.66, 0.36)
			g.albedo_texture = AssetLib.tex("leafy_grass", "diff")
			g.uv1_triplanar = true
			g.uv1_scale = Vector3.ONE * 0.6
			g.roughness = 0.85
			m = g
		"line":
			var l := StandardMaterial3D.new()
			l.albedo_color = _pal("line", Color(0.78, 0.94, 1.0))
			l.emission_enabled = true
			l.emission = _pal("line", Color(0.78, 0.94, 1.0))
			l.emission_energy_multiplier = 0.7
			m = l
		"panel":
			var p := StandardMaterial3D.new()
			p.albedo_color = Color(0.06, 0.08, 0.17)
			p.metallic = 0.5
			p.roughness = 0.15
			m = p
		"vane":
			m = sail_mat(_pal("cream", Color(0.9, 0.8, 0.62)).lightened(0.25), 0.0, 0.0, 0.0)
		"rubber":
			m = Mats.rubber()
		"ballast":  # the rail bed: crushed red stone
			var bl: StandardMaterial3D = AssetLib.pbr_material("red_laterite_soil_stones", 0.45, Color(0.62, 0.5, 0.44), true)
			bl.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = bl
		"apron":  # poured concrete laid on the sand: the truck stop's forecourt, the depot's loading strip
			var ap: StandardMaterial3D = AssetLib.pbr_material("dirty_concrete", 0.16, Color(0.66, 0.6, 0.54), true)
			ap.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = ap
		"stack_brick":
			var sb: StandardMaterial3D = (AssetLib.pbr_material("red_brick", 0.45, Color(0.5, 0.33, 0.28), true) as StandardMaterial3D).duplicate()
			m = sb
		"mirror":
			var mr := StandardMaterial3D.new()
			mr.albedo_color = Color(0.82, 0.9, 0.96)
			mr.metallic = 1.0
			mr.roughness = 0.06
			mr.metallic_specular = 0.9
			mr.emission_enabled = true
			mr.emission = _pal("line", Color(0.78, 0.94, 1.0))
			mr.emission_energy_multiplier = 0.12
			m = mr
		"mirror_dusty":
			var md := StandardMaterial3D.new()
			md.albedo_color = Color(0.52, 0.42, 0.32)
			md.albedo_texture = AssetLib.tex("sand_01", "diff")
			md.uv1_triplanar = true
			md.uv1_scale = Vector3.ONE * 0.5
			md.metallic = 0.25
			md.roughness = 0.7
			m = md
		"glass_lake":
			var gk := StandardMaterial3D.new()
			gk.albedo_color = Color(0.16, 0.42, 0.37)
			gk.albedo_texture = AssetLib.tex("mud_cracked_dry_03", "diff")
			gk.uv1_triplanar = true
			gk.uv1_scale = Vector3.ONE * 0.12
			gk.metallic = 0.35
			gk.roughness = 0.18  # (0.07 threw both suns back as one white blaze)
			gk.metallic_specular = 0.5
			gk.emission_enabled = true
			gk.emission = Color(0.1, 0.3, 0.26)
			gk.emission_energy_multiplier = 0.2
			m = gk
		"water":
			var wm := ShaderMaterial.new()
			wm.shader = preload("res://planet/planets/ochre/ochre_water.gdshader")
			var oa: Color = _pal("oasis", Color(0.1, 0.55, 0.54))
			wm.set_shader_parameter("oasis_deep", Vector3(oa.r, oa.g, oa.b) * 0.45)
			wm.set_shader_parameter("oasis_shallow", Vector3(oa.r, oa.g, oa.b) * 1.3 + Vector3(0.1, 0.1, 0.1))
			wm.set_shader_parameter("tex_mud", AssetLib.tex("mud_cracked_dry_03", "diff"))
			wm.set_shader_parameter("sludge", Vector3(0.2, 0.15, 0.09))
			wm.set_shader_parameter("salt", Vector3(0.46, 0.42, 0.34))  # as the salt floor: paler came out pure white
			m = wm
		_:
			m = StandardMaterial3D.new()
	_mats[key] = m
	return m


static func sail_mat(cloth: Color, solar: float, wear: float, line: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/planets/ochre/ochre_sail.gdshader")
	sm.set_shader_parameter("cloth", Vector3(cloth.r, cloth.g, cloth.b))
	sm.set_shader_parameter("solar", solar)
	sm.set_shader_parameter("wear", wear)
	sm.set_shader_parameter("line_amt", line)
	var lc: Color = _pal("line", Color(0.78, 0.94, 1.0))
	sm.set_shader_parameter("line_col", Vector3(lc.r, lc.g, lc.b))
	return sm


static func machine_mats(stage: int) -> Dictionary:
	var d: Dictionary = {}
	for k: String in ["steel", "dark", "glass", "concrete", "terra", "cream", "leaf", "line", "vane"]:
		d[k] = mat(k)
	d["paint"] = mat("paint_ruin" if stage <= 1 else ("paint_mid" if stage <= 3 else "paint_future"))
	d["kit_state"] = kit_state(stage)
	return d


static func _paint(stage: int) -> Material:
	return mat("paint_ruin" if stage <= 1 else ("paint_mid" if stage <= 3 else "paint_future"))


# --- Ground and scatter -----------------------------------------------------------------------------------

## A round ground patch (terrain material): flat in the middle, low wind-built drifts and ripples
## toward the rim, which tucks a little below 0 so it melts into whatever surrounds it.
## in_mine: 1 = the mine's red gravel and salt crust (crops when restored), 0 = ochre sand.
static func _ground(site: Node3D, tmat: ShaderMaterial, radius: float, in_mine: float, rng: RandomNumberGenerator) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 26
	var spokes: int = 72
	_gv = PackedVector3Array()
	_g_rings = rings
	_g_spokes = spokes
	_g_radius = radius
	tmat.set_shader_parameter("rim_m", radius)
	for j: int in spokes + 1:
		var a: float = TAU * float(j % spokes) / spokes
		var bank := smoothstep(0.10, 0.24, _path_angle(a)) if in_mine > 0.5 else 1.0
		for i: int in rings + 1:
			var f: float = float(i) / rings
			var rr: float = radius * f * (1.0 + 0.08 * nz.get_noise_1d(a * 30.0) * f)
			var p := Vector3(cos(a) * rr, 0.0, sin(a) * rr)
			var drift: float = (nz.get_noise_2d(p.x, p.z) * 0.5 + 0.5) * 0.9 * smoothstep(0.45, 0.85, f)
			# The troughs stay above 0: the globe's own ground lies there and would show through them.
			var ripple: float = (1.0 + sin((p.x * 0.8 + p.z * 0.6) * 0.9 + nz.get_noise_2d(p.x * 3.0, p.z * 3.0) * 3.0)) * 0.05 * smoothstep(0.3, 0.6, f)
			p.y = GROUND_LIFT_M + bank * _level(p) * (drift + ripple) - 0.6 * smoothstep(0.85, 1.0, f)
			st.set_color(Color(0.0 if in_mine > 0.5 else 0.3, 1.0, 0.5, in_mine))
			st.set_uv(Vector2(a * rr, rr))
			st.set_uv2(Vector2(radius * f, 0.0))
			st.add_vertex(p)
			_gv.append(p)
	for j: int in spokes:
		for i: int in rings:
			var a0: int = j * (rings + 1) + i
			var b0: int = (j + 1) * (rings + 1) + i
			for idx: int in [a0, a0 + 1, b0, b0, a0 + 1, b0 + 1]:
				st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = tmat
	site.add_child(mi)


## 0 on the level ground under a big thing, 1 out in the drifts.
static func _level(p: Vector3) -> float:
	var k: float = 1.0
	for f: Vector3 in _flats:
		k = minf(k, smoothstep(f.z, f.z + 4.0, Vector2(p.x - f.x, p.z - f.y).length()))
	if _cordon:
		k = minf(k, smoothstep(1.2, 4.0, absf(Vector2(p.x / CORDON.x, p.z / CORDON.y).length() - 1.0) * CORDON.y))
	return k


## A place on the sand itself, for what stands or lies out in the drifts.
static func on_sand(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y + ground_y(p.x, p.z), p.z)


## The height of the site's ground patch at a site-local (x, z): the same triangles the patch
## draws, so anything laid at this height lies on the sand. 0 where there is no patch.
static func ground_y(x: float, z: float) -> float:
	if _gv.is_empty():
		return 0.0
	var a: float = fposmod(atan2(z, x), TAU)
	var j: int = mini(int(a / TAU * _g_spokes), _g_spokes - 1)
	var w: int = _g_rings + 1
	var i0: int = int(Vector2(x, z).length() / _g_radius * _g_rings)
	var from := Vector3(x, 60.0, z)
	for i: int in range(maxi(i0 - 4, 0), mini(i0 + 5, _g_rings)):
		var a0: Vector3 = _gv[j * w + i]
		var a1: Vector3 = _gv[j * w + i + 1]
		var b0: Vector3 = _gv[(j + 1) * w + i]
		var b1: Vector3 = _gv[(j + 1) * w + i + 1]
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, a0, a1, b0)
		if hit == null:
			hit = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, b0, a1, b1)
		if hit != null:
			return (hit as Vector3).y
	return _gv[j * w + clampi(i0, 0, _g_rings)].y


## Marks on the ground (tyre ruts, oil, slab joints): thin, see-through, tinted by vertex colour,
## one draw call a site. They follow the ground and never collide.
static func marks_mat() -> StandardMaterial3D:
	if _mats.has("marks"):
		return _mats["marks"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.9
	m.metallic_specular = 0.2
	m.render_priority = 1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["marks"] = m
	return m


static func marks_begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## A ribbon on the ground along `pts` (site-local x, z), `half` wide each side, fading in and out
## over `fade` metres at its ends. `lift` keeps it clear of the sand.
static func mark_ribbon(st: SurfaceTool, pts: PackedVector2Array, half: float, col: Color, fade: float = 3.0, lift: float = 0.05) -> void:
	var fine := PackedVector2Array()
	for k: int in pts.size() - 1:
		var n: int = maxi(1, int(ceil(pts[k].distance_to(pts[k + 1]) / 0.8)))
		for s: int in n:
			fine.append(pts[k].lerp(pts[k + 1], float(s) / n))
	fine.append(pts[pts.size() - 1])
	var total: float = 0.0
	for k: int in fine.size() - 1:
		total += fine[k].distance_to(fine[k + 1])
	var run: float = 0.0
	var prev: Array = []
	for k: int in fine.size():
		var dir: Vector2 = (fine[mini(k + 1, fine.size() - 1)] - fine[maxi(k - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x) * half
		if k > 0:
			run += fine[k].distance_to(fine[k - 1])
		var al: float = col.a * clampf(minf(run, total - run) / maxf(fade, 0.01), 0.0, 1.0) if fade > 0.0 else col.a
		var l2: Vector2 = fine[k] + side
		var r2: Vector2 = fine[k] - side
		var cur: Array = [Vector3(l2.x, ground_y(l2.x, l2.y) + lift, l2.y), Vector3(r2.x, ground_y(r2.x, r2.y) + lift, r2.y), Color(col.r, col.g, col.b, al)]
		if k > 0:
			_mark_quad(st, prev[0], prev[1], cur[1], cur[0], prev[2], cur[2])
		prev = cur


## A blot on the ground (an oil stain, a scorch): a ragged disc, darkest in the middle.
static func mark_blot(st: SurfaceTool, at: Vector2, radius: float, col: Color, seed_v: int, lift: float = 0.045) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var c := Vector3(at.x, ground_y(at.x, at.y) + lift, at.y)
	var n: int = 11
	var rim: Array[Vector3] = []
	for k: int in n:
		var a: float = TAU * k / n
		var r: float = radius * rng.randf_range(0.68, 1.15)
		var q := at + Vector2(cos(a), sin(a)) * r
		rim.append(Vector3(q.x, ground_y(q.x, q.y) + lift, q.y))
	var edge := Color(col.r, col.g, col.b, 0.0)
	for k: int in n:
		var p0: Vector3 = rim[k]
		var p1: Vector3 = rim[(k + 1) % n]
		var m0: Vector3 = c.lerp(p0, 0.55)
		var m1: Vector3 = c.lerp(p1, 0.55)
		_tri_up(st, c, m1, m0, col, col, col)
		_tri_up(st, m0, m1, p1, col, col, edge)
		_tri_up(st, m0, p1, p0, col, edge, edge)


static func _mark_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col0: Color, col1: Color) -> void:
	# a, b on the earlier edge (left, right), c, d on the later one (right, left).
	_tri_up(st, a, d, c, col0, col1, col1)
	_tri_up(st, a, c, b, col0, col1, col0)


## One triangle facing up whatever order its corners come in (front faces wind clockwise from above).
static func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var flip: bool = (b - a).cross(c - a).y > 0.0
	for v: Array in ([[a, ca], [c, cc], [b, cb]] if flip else [[a, ca], [b, cb], [c, cc]]):
		st.set_color(v[1])
		st.set_normal(Vector3.UP)
		st.add_vertex(v[0])


static func marks_commit(site: Node3D, st: SurfaceTool, name_: String = "GroundMarks") -> void:
	var mesh: ArrayMesh = st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = marks_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 320.0
	mi.set_meta("no_collide", true)
	site.add_child(mi)


## A paved apron on the ground: a grid of cells `cell` metres wide over the rectangle `half` in the
## frame `t`, each lying on the sand (so it never floats over a drift) and skipped where `keep`
## says no. Drawn with `m`; too thin to collide.
static func apron(site: Node3D, t: Transform3D, half: Vector2, cell: float, m: Material, keep: Callable = Callable(), lift: float = 0.035) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = int(ceil(half.x * 2.0 / cell))
	var nz: int = int(ceil(half.y * 2.0 / cell))
	var at := func(ix: int, iz: int) -> Vector3:
		var p: Vector3 = t * Vector3(-half.x + half.x * 2.0 * ix / nx, 0, -half.y + half.y * 2.0 * iz / nz)
		return Vector3(p.x, ground_y(p.x, p.z) + lift, p.z)
	for ix: int in nx:
		for iz: int in nz:
			if keep.is_valid() and not bool(keep.call(ix, iz, nx, nz)):
				continue
			var a: Vector3 = at.call(ix, iz)
			var b: Vector3 = at.call(ix + 1, iz)
			var c: Vector3 = at.call(ix + 1, iz + 1)
			var d: Vector3 = at.call(ix, iz + 1)
			_tri_up(st, a, b, c, Color.WHITE, Color.WHITE, Color.WHITE)
			_tri_up(st, a, c, d, Color.WHITE, Color.WHITE, Color.WHITE)
	var mesh: ArrayMesh = st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Apron"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 700.0
	mi.set_meta("no_collide", true)
	site.add_child(mi)


## Stage 2-3 ("repaired") reads cleaner than ruined: the art kit's repaired wear is half rust,
## which on Ochre's pale paint looked as bad as the ruin. Every kit surface of a repaired site
## gets a twin of its material with the rust, grime and streaks turned well down (patched and
## dusty, not corroded). Twins are shared, so surfaces still batch.
static func _clean_repaired(site: Node3D) -> void:
	for n: Node in site.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(s)
			if m == null and mi.material_override == null:
				m = mi.mesh.surface_get_material(s)
			var twin: Material = _clean_twin(m)
			if twin:
				mi.set_surface_override_material(s, twin)


static func _clean_twin(m: Material) -> Material:
	var sm: ShaderMaterial = m as ShaderMaterial
	if sm == null or sm.shader != KitMat.SHADER or sm.resource_name.begins_with("rusty"):
		return null
	var key: String = "clean:%d" % sm.get_instance_id()
	if _mats.has(key):
		return _mats[key]
	var rust: Variant = sm.get_shader_parameter("rust")
	if rust == null or float(rust) < 0.25 or float(rust) > 0.6:
		_mats[key] = null
		return null
	var c: ShaderMaterial = sm.duplicate()
	for pair: Array in [["rust", 0.26], ["grime", 0.55], ["streaks", 0.36], ["patch_wear", 0.3], ["edge_wear", 0.7], ["dust", 0.7], ["fade", 0.6]]:
		var v: Variant = sm.get_shader_parameter(pair[0])
		if v != null:
			c.set_shader_parameter(pair[0], float(v) * float(pair[1]))
	_mats[key] = c
	return c



## Junk, scrap and boulders over the whole patch (fully trashed at restoration 0, clearing as it
## rises), and palms / succulents taking their place. Keeps clear of a central radius.
static func _scatter(site: Node3D, radius: float, clear_r: float, stage: int, restore: float, rng: RandomNumberGenerator, n_junk: int) -> void:
	var junk: Dictionary = OchreProps.junk_meshes()
	var ids: Array = junk.keys()
	var lists: Dictionary = {}
	var keep: int = int(float(n_junk) * (1.0 - restore) * (1.0 if stage <= 1 else 0.55))
	for i: int in keep:
		var a: float = rng.randf() * TAU
		var d: float = lerpf(clear_r, radius * 0.97, sqrt(rng.randf()))
		var id: String = ids[0] if rng.randf() < 0.3 else ids[rng.randi() % ids.size()]
		var big: float = rng.randf_range(1.0, 2.4) if str(id).begins_with("ochre_tailings") else rng.randf_range(0.9, 1.4)
		if rng.randf() < 0.05:
			id = RUBBLE
			big = rng.randf_range(4.0, 9.0)
		var lie: Basis = Basis(Vector3.FORWARD, PI * 0.5) if id == "ochre_drill_rod" else Basis()
		if stage >= 2 and _avoided(Vector2(cos(a) * d, sin(a) * d)):
			continue
		if not lists.has(id):
			lists[id] = []
		(lists[id] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * lie * Basis.from_scale(Vector3(big, big * (0.6 if big > 3.0 else 1.0), big)), on_sand(Vector3(cos(a) * d, -0.05, sin(a) * d))))
	for id: String in lists:
		_mm(site, OchreProps.rubble() if id == RUBBLE else junk[id], lists[id], 300.0, id == RUBBLE)
	# Boulders stay (natural); a ring of them where the patch meets the land.
	var rocks: Array = [[], [], []]
	for i: int in 90:
		var a: float = rng.randf() * TAU
		var d: float = radius * lerpf(0.55, 1.0, sqrt(rng.randf()))
		var s: float = pow(rng.randf(), 2.0) * 2.6 + 0.4
		var yaw := rng.randf() * TAU
		if site.has_meta("terrace_gates") and _path_angle(a) * d < 2.0 + s:
			continue
		if _avoided(Vector2(cos(a) * d, sin(a) * d)):
			continue  # no boulder in a building, on a lane or on the rails
		(rocks[i % 3] as Array).append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), on_sand(Vector3(cos(a) * d, -s * 0.15, sin(a) * d))))
	for k: int in 3:
		_mm(site, OchreProps.boulder(k + 1), rocks[k], 500.0, true, _pal(["ochre", "terracotta", "cream"][k], Color(0.8, 0.5, 0.3)).lerp(Color(0.8, 0.6, 0.42), 0.25))
	_plants(site, radius, clear_r, restore, rng)


static func _avoided(p: Vector2) -> bool:
	for a: Array in _avoid:
		if p.distance_to(a[0]) < float(a[1]):
			return true
	return false


static func _plants(site: Node3D, radius: float, clear_r: float, restore: float, rng: RandomNumberGenerator) -> void:
	if restore < 0.05:
		return
	var kinds: Array = [[OchreProps.palm(1), 0.11], [OchreProps.palm(2), 0.11], [OchreProps.agave(1), 0.3], [OchreProps.agave(2), 0.2], [OchreProps.aloe(1), 0.14], [OchreProps.barrel_cactus(), 0.14]]
	var lists: Array = []
	for k: Array in kinds:
		lists.append([])
	var n: int = int(70.0 * restore * _green)
	for i: int in n:
		var a: float = rng.randf() * TAU
		var d: float = lerpf(clear_r + 1.0, radius * 0.95, sqrt(rng.randf()))
		if _avoided(Vector2(cos(a) * d, sin(a) * d)):
			continue
		var r: float = rng.randf() if _palms else rng.randf_range(0.23, 1.0)
		var k: int = 0
		var acc: float = 0.0
		for j: int in kinds.size():
			acc += float(kinds[j][1])
			if r <= acc:
				k = j
				break
		var s: float = rng.randf_range(0.8, 1.25) * (1.0 if k < 2 else 1.4)
		(lists[k] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s), on_sand(Vector3(cos(a) * d, -0.05, sin(a) * d))))
	for k: int in kinds.size():
		_mm(site, kinds[k][0], lists[k], 400.0, k < 2)


static func _mm(site: Node3D, mesh: Mesh, xfs: Array, vis: float, shadows: bool, tint: Color = Color(-1, 0, 0)) -> void:
	xfs = Museum.off_ground(xfs, site.get_meta("keep_clear", Rect2()))
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tint.r >= 0.0
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		if mm.use_colors:
			mm.set_instance_color(i, tint)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = vis
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(mmi)


# --- Kit helpers (art/kit, Moon Sweepers bar) -------------------------------------------------------------

## Ochre's kit palette: sand-white shells, oxide-red accents, ledger-yellow rails.
const KIT_PALETTE: Dictionary = {"main": "#c4b8a2", "accent": "red", "pipe": "orange", "rail": "yellow", "pole": "slate",
	"crate": "#c8743a", "barrel": "red", "broken_main": "#8a7a64", "broken_accent": "#5e3426", "flower_a": "#e86a3a", "flower_b": "#f2d8a0"}


static func kit_state(stage: int) -> String:
	return "broken" if stage <= 1 else ("repaired" if stage <= 3 else "restored")


## A ready-made kit building (with its own plates, clutter and lamps), lit from stage 2.
static func _kb(site: Node3D, kind: String, pos: Vector3, yaw_deg: float, stage: int, seed_v: int, scale_: float = 1.0) -> KitBuilding:
	var k: KitBuilding = KitBuilding.create(kind, kit_state(stage), seed_v, KIT_PALETTE, stage >= 2)
	k.position = pos
	k.rotation_degrees.y = yaw_deg
	k.scale = Vector3.ONE * scale_
	var fp: Vector2 = KitBuilding.FOOTPRINT.get(kind, Vector2(10, 10))
	_avoid.append([Vector2(pos.x, pos.z), fp.length() * 0.5 * scale_ + 2.5])
	site.add_child(k)
	return k


## Commits a site builder into a MeshInstance3D and adds its prop lights when powered.
static func _kit_commit(site: Node3D, b: KitMesh.Builder, stage: int, name_: String) -> void:
	var mi: MeshInstance3D = KitMesh.instance(b, kit_state(stage), stage >= 2)
	mi.name = name_
	site.add_child(mi)
	if stage >= 2:
		for l: Dictionary in b.lights:
			var o := OmniLight3D.new()
			o.position = l["pos"]
			o.light_color = l["color"]
			o.omni_range = float(l["range"])
			o.light_energy = float(l["energy"])
			o.shadow_enabled = false
			site.add_child(o)


static func _plates(site: Node3D, size: Vector2, pos: Vector3, yaw_deg: float, stage: int, seed_v: int) -> void:
	var g: Node3D = KitMesh.ground_patch(size, kit_state(stage), seed_v, {"palette": KIT_PALETTE})
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	site.add_child(g)


## The Ledger ore silo in kit parts: bevelled drum on a braced frame, ribs, a cone hopper, a
## caged ladder, a conveyor gallery to the yard, hazard bands, a label decal. Broken: rust
## patches, the gallery fallen, the roof cap missing.
static func ore_silo(b: KitMesh.Builder, t: Transform3D, stage: int) -> void:
	var broken: bool = stage <= 1
	var X := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return t * KitMesh.xf(p, r)
	b.add("concrete", KitMesh.bevel_cylinder(5.0, 0.7, 0.12, 12), X.call(Vector3.ZERO))
	for x: float in [-2.7, 2.7]:
		for z: float in [-2.7, 2.7]:
			b.box("dark_steel", Vector3(0.45, 6.2, 0.45), X.call(Vector3(x, 3.8, z)))
			b.box("concrete", Vector3(0.9, 0.5, 0.9), X.call(Vector3(x, 0.95, z)))
	for z: float in [-2.7, 2.7]:
		b.rod("dark_steel", t * Vector3(-2.7, 1.2, z), t * Vector3(2.7, 6.4, z), 0.09)
		b.rod("dark_steel", t * Vector3(z, 1.2, -2.7), t * Vector3(z, 6.4, 2.7), 0.09)
	b.add("paint:main" if not broken else "rusty", KitMesh.lathe(PackedVector3Array([Vector3(0.7, 0, 0), Vector3(4.2, 3.8, 1), Vector3(4.2, 4.0, 1)]), 24), X.call(Vector3(0, 3.2, 0)))
	b.add("paint:main", KitMesh.bevel_cylinder(4.2, 10.0, 0.12, 28), X.call(Vector3(0, 7.2, 0)))
	for k: int in 5:
		b.add("paint:accent" if k % 2 == 0 else "dark_steel", KitMesh.bevel_cylinder(4.32, 0.28, 0.06, 28), X.call(Vector3(0, 7.6 + k * 2.2, 0)))
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.box("dark_steel", Vector3(0.16, 9.6, 0.16), X.call(Vector3(cos(a) * 4.24, 12.2, sin(a) * 4.24), Vector3(0, -rad_to_deg(a), 0)))
	b.add("hazard", KitMesh.bevel_cylinder(4.25, 0.35, 0.04, 28), X.call(Vector3(0, 7.25, 0)))
	if not broken:
		b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(4.4, 0, 0), Vector3(4.4, 0.3, 1), Vector3(1.0, 1.9, 1), Vector3(0.6, 2.1, 0)]), 28), X.call(Vector3(0, 17.2, 0)))
		KitProps.vent(b, X.call(Vector3(0, 19.3, 0.6), Vector3(-90, 0, 0)), Vector2(0.9, 0.6))
	KitProps.ladder(b, X.call(Vector3(0, 0.7, 4.35)), 16.4)
	for k: int in range(1, 6):  # the lowest pair held on to the air beside the hopper
		b.rod("paint:rail", t * Vector3(-0.5, 3.0 + k * 2.6, 4.1), t * Vector3(-0.5, 3.0 + k * 2.6, 5.0), 0.04)
		b.rod("paint:rail", t * Vector3(0.5, 3.0 + k * 2.6, 4.1), t * Vector3(0.5, 3.0 + k * 2.6, 5.0), 0.04)
	b.decal("label_scrap", Vector2(3.0, 0.75), X.call(Vector3(0, 13.5, 4.33)))
	b.decal("num_01", Vector2(1.2, 1.2), X.call(Vector3(-2.2, 10.5, 3.7), Vector3(0, -30, 0)))
	# Conveyor gallery: a boxed truss with a walkway, down to a transfer tower by the yard.
	var g0 := Vector3(-1.5, 16.0, 0)
	var g1 := Vector3(-16.0, 4.0, 2.0) if not broken else Vector3(-14.0, 0.4, 4.5)
	var d: Vector3 = (g1 - g0)
	var n: int = 7
	for k: int in n + 1:
		var p: Vector3 = g0 + d * (float(k) / n)
		for z: float in [-0.9, 0.9]:
			if k < n:
				var q: Vector3 = g0 + d * (float(k + 1) / n)
				b.rod("paint:accent", t * (p + Vector3(0, 0, z)), t * (q + Vector3(0, 0, z)), 0.1)
				b.rod("paint:accent", t * (p + Vector3(0, 1.4, z)), t * (q + Vector3(0, 1.4, z)), 0.08)
				b.rod("dark_steel", t * (p + Vector3(0, 0, z)), t * (q + Vector3(0, 1.4, z)), 0.05)
		b.box("paint:main", Vector3(0.3, 1.5, 2.0), X.call(p + Vector3(0, 0.7, 0)))
		if not broken and k > 0 and k < n and k % 2 == 0:
			b.box("dark_steel", Vector3(0.6, p.y, 0.6), X.call(Vector3(p.x, p.y * 0.5, p.z)))
	b.tube("rubber", PackedVector3Array([t * (g0 + Vector3(0, 0.25, 0)), t * (g1 + Vector3(0, 0.25, 0))]), 0.35, 8)
	b.box("paint:main", Vector3(3.0, 5.2, 3.0), X.call(Vector3(-17.0, 2.6, 2.0)))
	b.box("paint:accent", Vector3(3.2, 0.3, 3.2), X.call(Vector3(-17.0, 5.3, 2.0)))
	if broken:
		KitProps.debris(b, X.call(Vector3(-8.0, 0, 4.0)), 6.0, 18)


## The oasis greenhouse dome (about 15 m across, 8 m tall): a bevelled concrete ring wall, a
## ribbed glass dome with a lantern cap, an airlock porch, vents and a decal. Broken: bare ribs
## with gaps, shattered glass, debris. Restored: green inside, lit lantern and porch lamps.
## Pale aqua greenhouse glass: clear, cool, a bright fresnel rim, the planting showing through.
static func dome_glass() -> StandardMaterial3D:
	if _mats.has("dome_glass"):
		return _mats["dome_glass"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.92, 0.95, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.04
	m.metallic = 0.1
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.3
	_mats["dome_glass"] = m
	return m


static func greenhouse(b: KitMesh.Builder, t: Transform3D, stage: int, site: Node3D = null) -> void:
	var broken: bool = stage <= 1
	var X := func(p: Vector3, r: Vector3 = Vector3.ZERO) -> Transform3D: return t * KitMesh.xf(p, r)
	var R: float = 7.5
	b.add("concrete", KitMesh.bevel_cylinder(R + 0.5, 1.2, 0.12, 32), X.call(Vector3.ZERO))
	b.add("paint:accent", KitMesh.bevel_cylinder(R + 0.55, 0.25, 0.05, 32), X.call(Vector3(0, 1.2, 0)))
	var prof := PackedVector3Array()
	for k: int in 9:
		var a: float = PI * 0.5 * float(k) / 8.0
		prof.append(Vector3(cos(a) * R, 1.45 + sin(a) * 6.3, 1.0 if k in [0, 8] else 0.0))
	if not broken:
		if site:
			var gl := MeshInstance3D.new()
			gl.name = "DomeGlass"
			gl.mesh = OchreProps._prim_mesh(KitMesh.lathe(prof, 24), Vector3.ZERO)
			gl.transform = t
			gl.material_override = dome_glass()
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			site.add_child(gl)
		else:
			b.add("glass", KitMesh.lathe(prof, 24), X.call(Vector3.ZERO))
	var ribs: int = 16
	for i: int in ribs:
		if broken and i % 5 == 2:
			continue
		var a: float = TAU * i / ribs
		var pts := PackedVector3Array()
		for k: int in 9:
			var e: float = PI * 0.5 * float(k) / 8.0
			var r: float = cos(e) * (R + 0.08)
			pts.append(t * Vector3(cos(a) * r, 1.45 + sin(e) * 6.38, sin(a) * r))
		b.tube("paint:main", pts, 0.09, 6)
	for k: int in 3:
		var e: float = PI * 0.5 * float(k + 1) / 4.0
		var r: float = cos(e) * (R + 0.1)
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r + 0.08, 0.06, 1), Vector3(r, 0.12, 1)]), 32), X.call(Vector3(0, 1.45 + sin(e) * 6.4 - 0.06, 0)))
	b.add("paint:accent", KitMesh.bevel_cylinder(1.1, 0.9, 0.08, 12), X.call(Vector3(0, 7.6, 0)))
	b.add("trim:warm", KitMesh.bevel_cylinder(1.12, 0.08, 0.02, 12), X.call(Vector3(0, 8.1, 0)))
	# Airlock porch with a hatch, lamp, label.
	var porch: Transform3D = X.call(Vector3(0, 0, R + 1.2))
	b.box("paint:main", Vector3(3.2, 3.0, 2.6), porch * KitMesh.xf(Vector3(0, 1.5, 0)))
	b.box("paint:accent", Vector3(3.4, 0.3, 2.8), porch * KitMesh.xf(Vector3(0, 3.1, 0)))
	KitProps.hatch(b, porch * KitMesh.xf(Vector3(0, 0, 1.31)), Vector2(1.3, 2.2), kit_state(stage))
	b.decal("label_seeds", Vector2(1.8, 0.45), porch * KitMesh.xf(Vector3(0, 2.6, 1.32)))
	KitProps.vent(b, X.call(Vector3(R + 0.1, 0.6, 0), Vector3(0, 90, 0)), Vector2(1.0, 0.6))
	KitProps.vent(b, X.call(Vector3(-R - 0.1, 0.6, 0), Vector3(0, -90, 0)), Vector2(1.0, 0.6))
	if broken:
		KitProps.debris(b, X.call(Vector3.ZERO), R, 30)
	elif stage >= 4:
		for k: int in 7:
			var a: float = TAU * k / 7.0
			KitProps.bush(b, X.call(Vector3(cos(a) * 4.0, 1.2, sin(a) * 4.0)), 0.9)
			KitProps.bush(b, X.call(Vector3(cos(a + 0.4) * 2.0, 1.2, sin(a + 0.4) * 2.0)), 0.7)


# --- Hub base: the Ledger's haul depot ------------------------------------------------------------------

## Kit-built depot (art/kit): plated yard (never a slab), the ore silo with its conveyor gallery
## from the start; the site office (module_medium), workshop (hangar), crusher (machine_housing)
## and fuel/water tank farm arrive as Hub builds from stage 2 (owner: minimal start yard).
## Broken: rust, missing plates, debris, no light. Repaired: patched and lit. Restored: fresh
## paint, planters, solar panels, painted floor lines.
static func _hub_base(site: Node3D, stage: int, _restore: float, _rng: RandomNumberGenerator, variant: String = "", start: bool = false) -> Dictionary:
	# [planet-ochre] The start yard (hub 0) keeps the middle free for the yard's own machines
	# (VerdanceSite.START_YARD_ANCHORS, |x|, |z| < 11 m, and the lane north |x| < 2.5 m): the silo
	# turns its gallery away, the trucks and crates stand round the edge. Other depots are the
	# hero's: the silo (default), the mirror field ("mirrors"), the wind pump ("bench") or the
	# smelter stack ("slag").
	var st: String = kit_state(stage)
	_plates(site, Vector2(30.0, 24.0), Vector3(0, 0, 0), 0.0, stage, 41)
	if not await breathe(site, "plates"):
		return {}
	var b := KitMesh.Builder.new(4100 + stage, KIT_PALETTE, st)
	var lm: Dictionary = {}
	match variant:
		"mirrors":
			lm = OchreHubs.mirror_field(site, b, stage)
		"bench":
			lm = OchreHubs.bench_wall(site, stage, _rng)
		"slag":
			var sp := Vector3(19.0, 0, -13.0)
			lm = OchreLandmarks.smelter_stack(site, sp, atan2(-sp.x, -sp.z), stage)
			_avoid.append([Vector2(sp.x, sp.z), 13.0])
			OchreHubs.slag_heaps(site, stage, _rng)
		_:
			if start:
				ore_silo(b, KitMesh.xf(Vector3(17.0, 0, -18.0), Vector3(0, 180, 0)), stage)
				_avoid.append([Vector2(17.0, -18.0), 7.0])
				lm = {"pos": Vector3(15.5, 0, -12.0), "top": Vector3(17.0, 19.5, -18.0)}
				OchreHubs.depot_works(site, b, stage)
			else:
				ore_silo(b, KitMesh.xf(Vector3(19.0, 0, -12.0)), stage)
				_avoid.append([Vector2(19.0, -12.0), 7.0])
				lm = {"pos": Vector3(17.0, 0, -6.0), "top": Vector3(19.0, 19.5, -12.0)}
	_avoid.append([Vector2(2.0, -7.0), 7.0])
	if not await breathe(site, "landmark"):
		return {}
	# Yard clutter: crate stacks, barrels, lamp posts, a hazard barrier line.
	var crates: Array = [Vector3(-11.0, 0, 8.5), Vector3(9.0, 0, 9.0)] if not start else [Vector3(-14.5, 0, 12.5), Vector3(13.5, 0, 13.0)]
	KitProps.crate_stack(b, KitMesh.xf(on_sand(crates[0]), Vector3(0, 20, 0)), 5, st)
	KitProps.crate_stack(b, KitMesh.xf(on_sand(crates[1]), Vector3(0, -15, 0)), 3, st)
	var bz: float = -9.5 if not start else -13.5
	for k: int in 5:
		KitProps.barrel(b, KitMesh.xf(on_sand(Vector3(-13.5 + k * 0.75, 0, bz))), "paint:barrel", stage <= 1 and k % 2 == 1)
	if not start:  # the start yard has its own corner lamps (lamps_0..3)
		for p: Vector3 in [Vector3(-14.5, 0, 11.5), Vector3(14.5, 0, -11.0) if variant == "" else Vector3(-14.5, 0, -11.0), Vector3(14.0, 0, 11.5)]:
			KitProps.lamp_post(b, KitMesh.xf(on_sand(p)), 4.5, st)
	var hz: float = 12.6 if not start else 14.2
	for k: int in 6:
		b.box("hazard", Vector3(1.6, 0.8, 0.35), KitMesh.xf(on_sand(Vector3(-6.0 + k * 1.9, 0.4, hz)), Vector3(0, 0, (8.0 if stage <= 1 and k % 3 == 0 else 0.0))))
	if stage <= 1 and not start:
		KitProps.debris(b, KitMesh.xf(Vector3(0, 0, 0)), 13.0, 40)
	if stage >= 4:
		for k: int in 4:
			KitProps.planter(b, KitMesh.xf(on_sand(Vector3(-9.0 + k * 3.0, 0, 11.0 if not start else 15.5))), 2.2, st)
		if variant == "" or variant == "bench":
			# Two short rows: one row of six was a fence up to the building south of it, its last
			# panel stood in that wall, and Lumi got wedged behind it. Low, so he shows over them.
			for k: int in 6:
				KitProps.solar_panel(b, KitMesh.xf(Vector3(24.0 + 3.2 * floorf(k / 3.0), 0, -2.0 + (k % 3) * 2.6), Vector3(0, 90, 0)), Vector2(2.4, 1.4), st, 0.5)
		if not start:
			b.decal("arrow", Vector2(1.6, 1.6), KitMesh.xf(Vector3(0, 0.07, 0), Vector3(-90, 0, 0)))
			b.decal("chevrons", Vector2(3.0, 0.8), KitMesh.xf(Vector3(0, 0.07, 6.0), Vector3(-90, 0, 0)))
	if not await breathe(site, "clutter"):
		return {}
	_kit_commit(site, b, stage, "Depot")
	if not await breathe(site, "clutter mesh"):
		return {}
	# Every depot has the same pad and step-off. Keep the camera lane clear even before repair.
	# At the start yard the big office stands on this side: the truck parks along its south wall, with
	# more than a metre of way all round it (it stood with its cab in that wall).
	var t1 := Transform3D(Basis(Vector3.UP, 0.2), Vector3(-18.0, 0.0, 5.0)) if start else Transform3D(Basis(Vector3.UP, 1.75), Vector3(-19.0, 0.0, 1.0))
	var t2 := Transform3D(Basis(Vector3.UP, 2.6), Vector3(-16.0, 0.0, -19.0)) if start else Transform3D(Basis(Vector3.UP, -1.59), Vector3(-7.0, 0.0, -21.0))
	# The depot keeps both haul trucks; the other bases have one each, or none among the mirrors,
	# so their own landmark is what the eye finds.
	var parked: bool = variant == "" or variant == "slag"
	var wrecked: bool = stage <= 3 and (variant == "" or variant == "bench")
	var tb := OchreProps.Batch.new()
	if parked:
		OchreSites.truck(tb, t1, _paint(stage), stage <= 1)
	if wrecked:
		# The chassis runs along X. Roll onto the intact wheels and sink the hubs into the dust.
		var wreck := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 2.85, 0))
		OchreSites.truck(tb, t2 * wreck if stage <= 1 else t2, _paint(stage), stage <= 1)
	if not await breathe(site, "trucks"):
		return {}
	tb.flush(site, true, 700.0)
	if not await breathe(site, "truck meshes"):
		return {}
	if parked:
		OchreExcavator.truck_detail(site, t1, kit_state(stage), 1)
	if wrecked and stage >= 2:
		OchreExcavator.truck_detail(site, t2, kit_state(stage), 2)
	if not await breathe(site, "truck plates"):
		return {}
	# Hub builds (stage 2+). Each base gets the buildings its work needs, not one fixed set.
	if stage >= 2:
		match variant:
			"bench":  # a field office, and a greenhouse for the bench farms
				if not await _kb_ready(site, "module_medium", stage, 51):
					return {}
				_kb(site, "module_medium", Vector3(-20.0, 0, -15.0), 15.0, stage, 51, 1.3)
				if not await breathe(site, "module medium"):
					return {}
				if not await _kb_ready(site, "greenhouse", stage, 52):
					return {}
				_kb(site, "greenhouse", Vector3(21.0, 0, 15.0), -100.0, stage, 52)
				if not await breathe(site, "greenhouse"):
					return {}
			"mirrors":  # the control room and the power house
				if not await _kb_ready(site, "module_large", stage, 51):
					return {}
				_kb(site, "module_large", Vector3(-20.0, 0, -15.0), 15.0, stage, 51, 1.4)
				if not await breathe(site, "module large"):
					return {}
				if not await _kb_ready(site, "machine_housing", stage, 53):
					return {}
				_kb(site, "machine_housing", Vector3(-21.0, 0, 15.0), 70.0, stage, 53, 1.25)
				if not await breathe(site, "machine housing"):
					return {}
			"slag":  # the smelter office, the casting shed, the quench tanks
				if not await _kb_ready(site, "module_medium", stage, 51):
					return {}
				_kb(site, "module_medium", Vector3(-21.0, 0, -14.0), 15.0, stage, 51, 1.3)
				if not await breathe(site, "module medium"):
					return {}
				if not await _kb_ready(site, "hangar", stage, 52):
					return {}
				_kb(site, "hangar", Vector3(20.0, 0, 15.0), -100.0, stage, 52)
				if not await breathe(site, "hangar"):
					return {}
				if not await _kb_ready(site, "tank_farm", stage, 54):
					return {}
				_kb(site, "tank_farm", Vector3(-21.0, 0, 15.0), 70.0, stage, 54)
				if not await breathe(site, "tank farm"):
					return {}
			_:
				if not await _kb_ready(site, "module_large", stage, 51):
					return {}
				_kb(site, "module_large", Vector3(-20.0, 0, -15.0) if not start else Vector3(-24.0, 0, -6.0), 15.0 if not start else 195.0, stage, 51, 1.55)  # the hero: site office
				if not await breathe(site, "module large"):
					return {}
				if not await _kb_ready(site, "hangar", stage, 52):
					return {}
				_kb(site, "hangar", Vector3(20.0, 0, 15.0) if not start else Vector3(24.0, 0, 16.0), -100.0, stage, 52)
				if not await breathe(site, "hangar"):
					return {}
				if not await _kb_ready(site, "machine_housing", stage, 53):
					return {}
				_kb(site, "machine_housing", Vector3(8.0, 0, -19.0) if not start else Vector3(4.0, 0, -24.0), 0.0, stage, 53)
				if not await breathe(site, "machine housing"):
					return {}
				if not await _kb_ready(site, "tank_farm", stage, 54):
					return {}
				_kb(site, "tank_farm", Vector3(-21.0, 0, 15.0) if not start else Vector3(-24.0, 0, 18.0), 70.0, stage, 54)
				if not await breathe(site, "tank farm"):
					return {}
	return lm


## A haul truck, mounted where the batch is flushed. The look follows the stage's paint: rusted in
## ruins, rig yellow once cleaned, cream at the last stage (OchreHaulTruck).
static func truck(b: OchreProps.Batch, xf: Transform3D, paint: Material, ruined: bool) -> void:
	var look: String = "TruckRuin" if ruined else ("TruckFuture" if paint == mat("paint_future") else "Truck")
	b.mounts.append(OchreHaulTruck.mount.bind(xf, look))


# --- Landmark sites ------------------------------------------------------------------------------------

## The toppled bucket-wheel excavator: boom snapped, mast down, wheel on its side; scree and
## scrap round it. Futuristic: overgrown planter wreck (greenery in the buckets and on the house).
static func _toppled(site: Node3D, stage: int, _restore: float, _rng: RandomNumberGenerator) -> void:
	var hidden := Node3D.new()
	hidden.visible = false
	site.add_child(hidden)
	var fut := Node3D.new()
	fut.visible = stage >= 4
	site.add_child(fut)
	# The machine lies along the north side, clear of the landing pad and the yard's own spots in
	# the middle (it used to sit on them: the door spot was cut off).
	var xf := Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(0.0, -0.3, -25.0))
	_avoid.append([Vector2(0.0, -25.0), 16.0])
	var ex: Dictionary = OchreExcavator.build({"always": site, "future": fut}, xf, machine_mats(stage), "fallen", 31)
	if not await breathe(site, "excavator"):
		return
	site.set_meta("wheel_at", ex.get("wheel_at", Vector3(30.0, 10.0, 0.0)))
	if stage <= 1:
		var wa: Vector3 = site.get_meta("wheel_at")
		OchreLandmarks.drifts(site, Vector3(wa.x, 0, wa.z), 5.5, 7, 311, 3.4)
	# Kit dressing: a cordon round the wreck, salvage clutter, a salvage hut and lamps once
	# the site is worked, planters at the futuristic stage.
	var st: String = kit_state(stage)
	if not await breathe(site, "drifts"):
		return
	var b := KitMesh.Builder.new(3100 + stage, KIT_PALETTE, st)
	for k: int in 18:
		var a: float = TAU * k / 18.0
		var p := Vector3(cos(a) * CORDON.x, 0, sin(a) * CORDON.y)
		var tilt: float = (_rng.randf_range(-35.0, 35.0) if stage <= 1 and k % 3 == 0 else 0.0)
		b.box("hazard", Vector3(1.8, 0.75, 0.3), KitMesh.xf(p + Vector3(0, 0.38, 0), Vector3(tilt, -rad_to_deg(a) + 90.0, 0)))
	KitProps.crate_stack(b, KitMesh.xf(on_sand(Vector3(16.0, 0, -5.0)), Vector3(0, 30, 0)), 5, st)
	for k: int in 4:
		KitProps.barrel(b, KitMesh.xf(on_sand(Vector3(18.0 + k * 0.8, 0, -1.5))), "paint:barrel", stage <= 1 and k % 2 == 0)
	if stage <= 1:
		KitProps.debris(b, KitMesh.xf(Vector3(4.0, 0, 6.0)), 18.0, 50)
	else:
		for p: Vector3 in [Vector3(26.0, 0, -6.0), Vector3(-24.0, 0, 16.0), Vector3(6.0, 0, 27.0)]:
			KitProps.lamp_post(b, KitMesh.xf(on_sand(p)), 4.5, st)
		if not await _kb_ready(site, "module_small", stage, 61):
			return
		_kb(site, "module_small", Vector3(-25.0, 0, 11.0), 60.0, stage, 61)
	if stage >= 4:
		for k: int in 5:
			KitProps.planter(b, KitMesh.xf(on_sand(Vector3(-14.0 + k * 3.0, 0, 22.0)), Vector3(0, 10, 0)), 2.2, st)
	if not await breathe(site, "cordon"):
		return
	_kit_commit(site, b, stage, "Cordon")


## A fragment of the open pit: five stepped benches carved into a 90 m patch, wandering edges,
## gullies, a haul ramp, sand banked at each wall foot, tailings on every bench. Restored: crops in
## rows along the benches, a water channel at each wall foot, vines (all in the terrain shader).
static func _pit(site: Node3D, tmat: ShaderMaterial, stage: int, restore: float, rng: RandomNumberGenerator) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.02
	var steps: int = 5
	var step_h: float = 5.0
	var pitch: float = 7.0
	var wall: float = 2.2
	var r_floor: float = 9.0
	var r_out: float = r_floor + steps * pitch + 6.0
	# Profile rings (radius, height, flat, across, level).
	var prof: Array = []
	prof.append([0.0, -steps * step_h, 1.0, 0.5, 0])
	prof.append([r_floor * 0.6, -steps * step_h, 1.0, 0.5, 0])
	for k: int in steps:
		var r0: float = r_floor + k * pitch
		var y0: float = -float(steps - k) * step_h
		for f: float in [0.0, 0.15, 0.5, 0.85, 1.0]:
			var w: float = f * f * (3.0 - 2.0 * f)
			prof.append([r0 + f * wall, y0 + w * step_h, 0.0, f, k])
		for f: float in [0.08, 0.25, 0.5, 0.75, 0.95]:
			prof.append([r0 + wall + f * (pitch - wall), y0 + step_h, 1.0, f, k + 1])
	prof.append([r_out, 0.0, 1.0, 0.5, steps])
	prof.append([r_out + 8.0, -0.6, 1.0, 0.5, steps])
	var spokes: int = 120
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gul: Array = []
	for i: int in 7:
		gul.append([rng.randf() * TAU, rng.randf_range(0.04, 0.09), rng.randf_range(1.5, 3.0)])
	var ramp_a0: float = rng.randf() * TAU
	for j: int in spokes + 1:
		var a: float = TAU * float(j % spokes) / spokes
		for p: Array in prof:
			var rr: float = float(p[0])
			var wob: float = nz.get_noise_2d(cos(a) * 60.0, sin(a) * 60.0 + rr * 0.5) * 2.2 * clampf(rr / 15.0, 0.0, 1.0)
			var y: float = float(p[1])
			if float(p[2]) > 0.5 and int(p[4]) > 0:
				y += 0.7 * smoothstep(0.65, 1.0, float(p[3]))
				y += nz.get_noise_2d(cos(a) * 30.0 + 100.0, sin(a) * 30.0) * 0.8
			for g: Array in gul:
				var da: float = absf(wrapf(a - float(g[0]), -PI, PI))
				if da < float(g[1]) * 2.0 and (float(p[2]) < 0.5 or float(p[3]) < 0.25):
					y -= float(g[2]) * exp(-pow(da / float(g[1]), 2.0))
			# Haul ramp: a spiral lane that smooths the steps along one side.
			var dr: float = wrapf(a - ramp_a0, 0.0, TAU)
			if dr < 2.4 and rr > r_floor and rr < r_out - 4.0:
				var t: float = dr / 2.4
				var lane_r: float = lerpf(r_floor + 3.0, r_out - 6.0, t)
				var lane_y: float = lerpf(-steps * step_h, 0.0, t)
				var m: float = 1.0 - smoothstep(2.5, 5.0, absf(rr - lane_r))
				y = lerpf(y, lane_y, m)
			var pos := Vector3(cos(a) * (rr + wob), y, sin(a) * (rr + wob))
			st.set_color(Color(float(p[4]) / float(steps + 1), p[2], p[3], 1.0 if rr < r_out - 1.0 else 0.0))
			st.set_uv(Vector2(a * rr, rr * 2.4))
			st.add_vertex(pos)
	var n: int = prof.size()
	for j: int in spokes:
		for i: int in n - 1:
			var a0: int = j * n + i
			var b0: int = (j + 1) * n + i
			for idx: int in [a0, a0 + 1, b0, b0, a0 + 1, b0 + 1]:
				st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "PitFragment"
	mi.mesh = st.commit()
	mi.material_override = tmat
	site.add_child(mi)
	if not await breathe(site, "pit"):
		return
	# Tailings on every bench, crates and drill scrap; boulders at wall feet.
	var junk: Dictionary = OchreProps.junk_meshes()
	var ids: Array = junk.keys()
	var lists: Dictionary = {}
	var rocks: Array = [[], [], []]
	for k: int in steps + 1:
		var rr0: float = r_floor + (k - 1) * pitch + wall if k > 0 else 0.0
		var y: float = -float(steps - k) * step_h
		for i: int in int(160 * (1.0 - restore)):
			var a: float = rng.randf() * TAU
			var rr: float = rr0 + rng.randf() * (pitch - wall if k > 0 else r_floor)
			var id: String = ids[0] if rng.randf() < 0.35 else ids[rng.randi() % ids.size()]
			var s: float = rng.randf_range(1.0, 2.2)
			if not lists.has(id):
				lists[id] = []
			(lists[id] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s), Vector3(cos(a) * rr, y + 0.1, sin(a) * rr)))
		for i: int in 26:
			var a: float = rng.randf() * TAU
			var rr: float = r_floor + k * pitch - rng.randf() * 1.5
			var s: float = pow(rng.randf(), 2.0) * 1.6 + 0.3
			(rocks[i % 3] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s), Vector3(cos(a) * rr, y, sin(a) * rr)))
	for id: String in lists:
		_mm(site, junk[id], lists[id], 300.0, false)
	for k: int in 3:
		_mm(site, OchreProps.boulder(k + 4), rocks[k], 400.0, true, _pal(["ochre", "terracotta", "plum"][k], Color(0.8, 0.5, 0.3)).lerp(Color(0.8, 0.6, 0.42), 0.3))
	if not await breathe(site, "tailings"):
		return
	# A pond on the floor (sludge -> oasis) and palms on the lower benches once restored.
	var pond := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r_floor * 0.75
	disc.bottom_radius = r_floor * 0.75
	disc.height = 0.1
	disc.radial_segments = 40
	pond.mesh = disc
	pond.position = Vector3(0, -steps * step_h + 0.15, 0)
	var wm: ShaderMaterial = (mat("water") as ShaderMaterial).duplicate()
	wm.set_shader_parameter("pond_r", disc.top_radius)
	wm.set_shader_parameter("clean", clampf(restore * 2.5, 0.0, 1.0) if stage >= 2 else 0.0)
	pond.material_override = wm
	site.add_child(pond)
	if restore > 0.05:
		var palms: Array = []
		for i: int in int(14 * restore):
			var a: float = rng.randf() * TAU
			var k: int = rng.randi_range(0, mini(steps, int(restore * steps) + 1))
			var rr: float = (r_floor * 0.85 if k == 0 else r_floor + (k - 1) * pitch + wall + 1.0) + rng.randf() * 1.2
			palms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * rr, -float(steps - k) * step_h, sin(a) * rr)))
		_mm(site, OchreProps.palm(2), palms, 400.0, true)
	if not await breathe(site, "palms"):
		return
	# Kit dressing: rim railings and lamps, a pump house on the rim, an irrigation pipe from the
	# floor pond up the ramp once restored; scrap barrels and crates on the benches while ruined.
	var kst: String = kit_state(stage)
	var kb := KitMesh.Builder.new(5100 + stage, KIT_PALETTE, kst)
	var rim: float = r_out - 2.0
	if stage >= 2:
		for k: int in 10:
			var a0: float = TAU * k / 10.0 + 0.1
			var a1: float = a0 + TAU / 14.0
			KitProps.railing(kb, Transform3D.IDENTITY, Vector3(cos(a0) * rim, 0.0, sin(a0) * rim), Vector3(cos(a1) * rim, 0.0, sin(a1) * rim), 1.0, "paint:rail", kst)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.5
			KitProps.lamp_post(kb, KitMesh.xf(Vector3(cos(a) * (rim + 2.0), 0, sin(a) * (rim + 2.0))), 4.5, kst)
		if not await _kb_ready(site, "machine_housing", stage, 71):
			return
		_kb(site, "machine_housing", Vector3(cos(ramp_a0) * (r_out + 6.0), 0, sin(ramp_a0) * (r_out + 6.0)), -rad_to_deg(ramp_a0) - 90.0, stage, 71)
		if not await _kb_ready(site, "tower", stage, 72):
			return
		_kb(site, "tower", Vector3(cos(ramp_a0 + PI) * (r_out + 4.0), 0, sin(ramp_a0 + PI) * (r_out + 4.0)), 0.0, stage, 72, 1.6)  # the hero: pump tower
	if stage >= 4:
		var pts := PackedVector3Array()
		for k: int in 9:
			var t: float = float(k) / 8.0
			var a: float = ramp_a0 + t * 2.4
			var rr: float = lerpf(r_floor + 3.0, r_out - 6.0, t)
			pts.append(Vector3(cos(a) * (rr + 3.2), lerpf(-steps * step_h, 0.0, t) + 0.5, sin(a) * (rr + 3.2)))
		KitProps.pipe_run(kb, Transform3D.IDENTITY, pts, 0.18, "paint:pipe")
	if stage <= 1:
		for k: int in 3:
			var a: float = rng.randf() * TAU
			var rr: float = r_floor + (k + 1) * pitch + wall + 2.0
			KitProps.crate_stack(kb, KitMesh.xf(Vector3(cos(a) * rr, -float(steps - k - 1) * step_h, sin(a) * rr), Vector3(0, rng.randf() * 180.0, 0)), 3, kst)
			KitProps.barrel(kb, KitMesh.xf(Vector3(cos(a + 0.05) * rr, -float(steps - k - 1) * step_h, sin(a + 0.05) * rr)), "paint:barrel", true)
	if not await breathe(site, "rim"):
		return
	_kit_commit(site, kb, stage, "PitKit")


## One length of terrace wall, along X from the ground up: courses of cut sandstone, two blocks to a
## course with the joints staggered. Ruined: the blocks have shifted and some along the top are
## broken down. The stones stay inside a plain wall 0.6 m thick, which is what walks were tested on.
static func _terrace_wall(b: OchreProps.Batch, t: Transform3D, length: float, height: float, courses: int, stage: int, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var rise: float = height / courses
	var rock: Material = mat("sandstone")
	var ruined: bool = stage <= 1
	for c: int in courses:
		var split: float = length * ((0.36 if c % 2 == 0 else 0.62) + rng.randf_range(-0.06, 0.06))
		for side: int in 2:
			var from: float = 0.0 if side == 0 else split
			var wide: float = (split if side == 0 else length - split) - 0.008
			var tall: float = rise
			if ruined and c == courses - 1 and rng.randf() < 0.3:
				tall *= rng.randf_range(0.62, 0.85)
			var deep: float = 0.6 - (rng.randf_range(0.02, 0.12) if ruined else rng.randf_range(0.0, 0.04))
			var shift: float = rng.randf_range(-1.0, 1.0) * (0.6 - deep) * 0.5
			var turn: float = rng.randf_range(-1.6, 1.6) if ruined else 0.0
			var tint: Color = SANDSTONE[rng.randi() % SANDSTONE.size()].darkened(rng.randf_range(0.0, 0.16) + (0.1 if ruined else 0.0))
			b.add(OchreProps.cut_stone(rng.randi() % 4), t * Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(turn), 0)) * Basis.from_scale(Vector3(wide, tall, deep)), Vector3(from + wide * 0.5 - length * 0.5, c * rise, shift)), rock, tint)


## The oasis: a spring pool ringed with flat stones, terraced garden beds stepping up round it,
## shade sails. Ruined: a salt-crusted sludge pan, palm stumps, scrap in the beds.
static func _oasis(site: Node3D, stage: int, restore: float, rng: RandomNumberGenerator, variant: String = "") -> Dictionary:
	var b := OchreProps.Batch.new()
	var pond := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 11.0
	disc.bottom_radius = 11.0
	disc.height = 0.1
	disc.radial_segments = 48
	pond.mesh = disc
	pond.position = Vector3(0, 0.05, 0)
	var wm: ShaderMaterial = (mat("water") as ShaderMaterial).duplicate()
	wm.set_shader_parameter("pond_r", disc.top_radius)
	wm.set_shader_parameter("clean", clampf(restore * 2.0, 0.0, 1.0) if stage >= 2 else 0.05)
	pond.material_override = wm
	if variant == "glass":  # Sun-Glass Flats: the pan is one sheet of fused glass, not water (OchreHubs.glass_works)
		pond.free()
	else:
		site.add_child(pond)
	var ost: String = kit_state(stage)
	var okb := KitMesh.Builder.new(6100 + stage, KIT_PALETTE, ost)
	# Rim stones and three low terrace rings of bevelled block walls (garden beds when restored).
	for i: int in 44:
		var a: float = TAU * i / 44.0 + rng.randf_range(-0.03, 0.03)
		var s: float = rng.randf_range(0.6, 1.1)
		b.add(OchreProps.boulder(7), Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(s * 1.3, s * 0.5, s)), Vector3(cos(a) * 11.4, -0.1, sin(a) * 11.4)), mat("sandstone"), SANDSTONE[i % SANDSTONE.size()])
	var openings := PackedVector2Array()
	for k: int in 3:
		if not await breathe(site, "terrace"):
			return {}
		var r0: float = 15.0 + k * 5.5
		var segs: int = 40
		for i: int in segs:
			var a: float = TAU * (i + 0.5) / segs
			# Keep the original openings for returning saves. Four radial paths
			# let Lumi cross all three beds without circling each wall.
			if i in TERRACE_PATHS or i + 1 in TERRACE_PATHS or (i + k * 3) % 13 == 0:
				openings.append(Vector2.from_angle(a) * r0)
				continue
			okb.rng.randf()  # the wall used to be one kit box; its dice decide where the scrap below lies
			_terrace_wall(b, KitMesh.xf(Vector3(cos(a) * r0, 0.0, sin(a) * r0), Vector3(0, -rad_to_deg(a) + 90.0, 0)), TAU * r0 / segs + 0.02, 0.7 + k * 1.0, k + 1, stage, hash(Vector2i(k, i)))
			if restore > 0.3 and (i + k) % 2 == 0 and variant != "glass":
				b.add(ProcMesh.sphere(0.9, 8, 4), ProcMesh.xf(Vector3(cos(a) * (r0 + 1.6), 0.45 + k * 0.5, sin(a) * (r0 + 1.6)), Vector3.ZERO, Vector3(1.3, 0.6, 1.3)), mat("leaf"))
	if not await breathe(site, "terraces"):
		return {}
	# The projection follows these same gaps, including the second oasis.
	site.set_meta("terrace_gates", openings)
	# Palms: stumps while ruined, a ring of date palms once restored.
	var palms: Array = []
	for i: int in 4:
		var a: float = TAU * i / 4.0 + 0.4 + rng.randf_range(-0.15, 0.15)
		var p := Vector3(cos(a) * 13.2, 0, sin(a) * 13.2)
		if variant == "glass":
			continue
		if restore < 0.15 or stage <= 1:
			b.add(OchreProps.kcyl(0.2, 0.3, rng.randf_range(0.6, 2.6), 7), ProcMesh.xf(p + Vector3(0, 0.6, 0), Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12))), mat("stump"))
		else:
			palms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.9, 1.25)), p))
	_mm(site, OchreProps.palm(3), palms, 400.0, true)
	if stage >= 2:
		for k: int in 3:
			var a: float = TAU * k / 3.0 + 0.5
			var c := Vector3(cos(a) * 24.0, 0, sin(a) * 24.0)
			var corners: Array[Vector3] = [c + Vector3(-3, 4.2, -2), c + Vector3(3, 5.0, -2), c + Vector3(0, 3.6, 3)]
			var mi := MeshInstance3D.new()
			mi.mesh = OchreProps.sail_mesh(corners, 0.35)
			mi.material_override = sail_mat(Color(0.95, 0.92, 0.85) if stage >= 4 else Color(0.93, 0.74, 0.38), 0.0, 0.0 if stage >= 4 else 0.6, 0.6 if stage >= 4 else 0.0)
			site.add_child(mi)
			for cc: Vector3 in corners:
				b.beam(Vector3(cc.x, 0, cc.z), cc, 0.12, mat("steel"))
	if not await breathe(site, "sails"):
		return {}
	b.flush(site, true, 600.0)
	if not await breathe(site, "terrace meshes"):
		return {}
	# Kit dressing: the spring's pump house and header tank (Hub builds, stage 2+), pipes out to
	# the beds and planters when restored, lamps; scrap barrels in the dry pan while ruined.
	var lm: Dictionary = {}
	if variant == "glass":  # [planet-ochre] Sun-Glass Flats: the survey mast instead of the dome, glass shards in the pan
		var mp := Vector3(-27.0, 0, 13.0)
		lm = OchreLandmarks.survey_mast(site, mp, atan2(-mp.x, -mp.z), stage)
		_avoid.append([Vector2(mp.x, mp.z), 14.0])
		# The kit builder's own dice decide where the pan's scrap lies below; the racks must not
		# reshuffle it (the yard's build spots were laid out round that scrap).
		var dice: int = okb.rng.state
		OchreHubs.glass_works(site, okb, stage, restore, rng)
		okb.rng.state = dice
	else:
		greenhouse(okb, KitMesh.xf(Vector3(-27.0, 0, 13.0), Vector3(0, 60, 0)) * Transform3D(Basis.from_scale(Vector3.ONE * 1.45), Vector3.ZERO), stage, site)  # the hero
		_avoid.append([Vector2(-27.0, 13.0), 14.0])
		lm = {"pos": Vector3(-17.5, 0, 6.5), "top": Vector3(-27.0, 13.5, 13.0)}
		if stage <= 1:
			OchreLandmarks.drifts(site, Vector3(-27.0, 0, 13.0), 11.5, 9, 611, 3.0)
		elif stage >= 3:
			# The spring runs: from the dome's wall down a stone flume into the pool.
			var out := Vector3(27.0, 0, -13.0).normalized()
			OchreLandmarks.flume(site, okb, Vector3(-27.0, 0, 13.0) + out * 11.3, out * -10.4, 2.3, 0.9)
	if not await breathe(site, "dome"):
		return {}
	if stage >= 2:
		if not await _kb_ready(site, "module_small", stage, 81):
			return {}
		_kb(site, "module_small", Vector3(30.0, 0, -12.0), -110.0, stage, 81)
		KitProps.tank(okb, KitMesh.xf(Vector3(25.0, 0, 2.0)), 1.6, 4.0, "paint:main", ost)
		for k: int in 3:
			var a: float = TAU * k / 3.0 + 1.2
			KitProps.lamp_post(okb, KitMesh.xf(on_sand(Vector3(cos(a) * 32.0, 0, sin(a) * 32.0))), 4.5, ost)
	if stage >= 4 and variant != "glass":  # the flats have no beds to water
		for k: int in 3:
			var a: float = TAU * k / 3.0 + 0.2
			KitProps.pipe_run(okb, Transform3D.IDENTITY, PackedVector3Array([on_sand(Vector3(25.0, 0.14, 2.0)), on_sand(Vector3(cos(a) * 22.0, 0.14, sin(a) * 22.0)), on_sand(Vector3(cos(a) * 12.5, 0.14, sin(a) * 12.5))]), 0.12, "paint:pipe")
			KitProps.planter(okb, KitMesh.xf(on_sand(Vector3(cos(a + 0.5) * 27.0, 0, sin(a + 0.5) * 27.0)), Vector3(0, -rad_to_deg(a + 0.5), 0)), 2.4, ost)
	if stage <= 1:
		KitProps.debris(okb, KitMesh.xf(Vector3(0, 0.05, 0)), 9.0, 22)
		for k: int in 3:
			KitProps.barrel(okb, KitMesh.xf(Vector3(-4.0 + k * 3.0, 0.05, 2.0 - k)), "paint:barrel", true)
	if not await breathe(site, "pipes"):
		return {}
	_kit_commit(site, okb, stage, "OasisKit")
	return lm
