class_name TideSiteLooks
extends RefCounted
## [planet-tidewell] What makes each of Tidewell's twelve bases its own place. data/planets.json
## hubs[] gives a base its prefab and a "variant"; TideSite hands itself to this file, which
## - prepare(site): the base's paint job (hut colours, hull and boom colours) before anything is built;
## - land(site) / bed(site, x, z) / land_mesh(site) / sea_mesh(site, r): the stilt yards' own ground.
##   The yard stands on the planet's ground (site y = 0) inside a low sand bund; the site's sea is
##   cut away over it, so Lumi and the machines stand on what the player sees;
## - dress(site): the base's own props in the site's stage groups (always / ruin / green / future)
##   and its name board;
## - restage(site): what follows the stage (grass on the hill).
## Variants (prefab): home, hill (hub_stilts); quay, ferry (hub_raft); pier (wreck); far (dredge_rig);
## kelp (reef_garden); rocks (buoy_field). A base without a variant is the prefab as designed.
## Everything here is kit meshes in a few draw calls per stage group (KitMesh.Builder / PropBatch).

## variant -> {prefab, palette (TideProps.builder: "cream" = main, "teal" = accent), keys (TideProps.m
## overrides), board (name board paint), rig_number}.
const LOOKS: Dictionary = {
	"home": {"prefab": "hub_stilts", "board": "#f1ead8"},
	"hill": {"prefab": "hub_stilts", "palette": {"main": "#ead9b8", "accent": "#4c7d5e"}, "board": "#4c7d5e"},
	"quay": {"prefab": "hub_raft", "palette": {"main": "#e9e4d6", "accent": "#27466b"}, "keys": {"orange": "paint:#27466b"}, "board": "#27466b"},
	"ferry": {"prefab": "hub_raft", "palette": {"main": "#f0e6cf", "accent": "#a8392c"}, "keys": {"orange": "paint:#f0e6cf", "ledger": "paint:#a8392c"}, "board": "#a8392c"},
	"pier": {"prefab": "wreck", "palette": {"main": "#d9cfb8", "accent": "#8c3b30"}, "keys": {"hull": "paint:#2f4a44", "navy": "paint:#2f4a44", "ledger": "paint:#cfc7b2"}, "board": "#8c3b30"},
	"far": {"prefab": "dredge_rig", "keys": {"hull": "paint:#7c342b", "navy": "paint:#7c342b", "ledger": "paint:#ddd6c6", "orange": "paint:#ddd6c6"}, "board": "#7c342b", "rig_number": 2},
	"kelp": {"prefab": "reef_garden", "board": "#5d6b2c"},
	"rocks": {"prefab": "buoy_field", "board": "#3c4650"},
}
## Name board paint of the six bases that are the prefab as designed.
const BOARD_PLAIN: Dictionary = {"hub_stilts": "#f1ead8", "hub_raft": "#2f6f73", "wreck": "#33414f", "dredge_rig": "#f5b324", "reef_garden": "#c7614f", "buoy_field": "#b5392b"}
## Where the name board stands on a rocket berth (the berth's own frame: x, z, yaw), on the edge
## that has no ramp.
const BOARD_BERTH: Dictionary = {"hub_stilts": [-4.6, 6.4, 0.0], "buoy_field": [-4.6, 6.4, 0.0], "hub_raft": [6.45, 1.5, PI * 0.5], "wreck": [-6.45, 1.5, PI * 0.5]}
## Where the name board stands when the prefab has no rocket berth (site metres, yaw).
const BOARD_AT: Dictionary = {"dredge_rig": [Vector3(-4.0, 0, -12.5), 0.35], "reef_garden": [Vector3(-7.5, 0, -8.5), 0.7]}

## The stilt yards' ground: the pan (the level yard on the planet's own ground: centre, half size),
## dunes [centre x, z, radius, height] and how wide the beach is.
const LANDS: Dictionary = {
	"": {"c": Vector2(1.5, 0.0), "half": Vector2(18.5, 13.5), "beach": 8.0, "dunes": [[30.0, 15.0, 11.0, 1.9], [-27.0, 12.0, 9.0, 1.5]]},
	"home": {"c": Vector2(1.5, 0.0), "half": Vector2(18.5, 13.5), "beach": 8.0, "apron": true, "dunes": [[31.0, 17.0, 10.0, 1.7], [-27.0, 13.0, 9.0, 1.4]]},
	"hill": {"c": Vector2(-2.0, 0.0), "half": Vector2(15.0, 13.5), "beach": 7.0, "dunes": [[29.5, 3.0, 15.5, 6.6], [-26.0, 14.0, 8.0, 1.3]]},
}
const PAN_CORNER: float = 5.0
const BERM_H: float = 0.44
const LAND_STEP: float = 1.25
const LAND_HALF: float = 46.25
## The sea is cut away inside this distance from the yard's outline (under the bund's crest).
const SEA_EDGE: float = 1.5


static func variant_of(site: TideSite) -> String:
	var v: String = str(site.hub.get("variant", ""))
	return v if LOOKS.has(v) and str(LOOKS[v]["prefab"]) == site.site_id else ""


## Before the prefab is built: the base's variant and paint job.
static func prepare(site: TideSite) -> void:
	site.variant = variant_of(site)
	var look: Dictionary = LOOKS.get(site.variant, {})
	site.look_keys = look.get("keys", {})
	site.look_palette = look.get("palette", {})
	if site.site_id == "hub_stilts":
		site.land = LANDS[site.variant if LANDS.has(site.variant) else ""]


static func rig_number(site: TideSite) -> int:
	return int((LOOKS.get(site.variant, {}) as Dictionary).get("rig_number", 0))


static func _b(site: TideSite, group: String, salt: int = 0) -> KitMesh.Builder:
	var pal: Dictionary = TideProps.PALETTES["tidewell"] if site.look_palette.is_empty() else site.look_palette
	return KitMesh.Builder.new(hash(site.site_id + site.variant) % 100000 + salt, pal, str(TideProps.GROUP_STATE.get(group, "repaired")))


static func _rng(site: TideSite, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(site.site_id + ":" + site.variant) + salt
	return r


static func _flush(site: TideSite, b: KitMesh.Builder, group: String, nm: String, collide: bool = true) -> void:
	var mi: MeshInstance3D = TideProps.flush(site, b, group)
	if mi:
		mi.name = nm
		if not collide:
			mi.set_meta("no_collide", true)  # SitePrefab.collision_for: thin dressing, never a wall


# --- The stilt yards' ground ------------------------------------------------------------------

## Signed distance (m) to the pan's rounded outline: negative on the yard.
static func pan_d(land: Dictionary, x: float, z: float) -> float:
	var c: Vector2 = land["c"]
	var half: Vector2 = land["half"]
	var q := Vector2(absf(x - c.x), absf(z - c.y)) - half + Vector2(PAN_CORNER, PAN_CORNER)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - PAN_CORNER


## Ground height (site metres; the sea is at TidewellEnv.SEA_Y, the yard at 0) and reef mask.
static func bed(site: TideSite, x: float, z: float) -> Vector2:
	var land: Dictionary = site.land
	var d: float = pan_d(land, x, z)
	if d < -0.9:
		return Vector2(-0.35, 0.0)  # under the planet's own ground: the yard itself
	var nz: FastNoiseLite = site._bed_noise
	var n1: float = nz.get_noise_2d(x * 9.0, z * 9.0)
	var n2: float = nz.get_noise_2d(x * 3.0 + 80.0, z * 3.0)
	var crest: float = BERM_H + n1 * 0.07
	var h: float
	if d < 1.1:
		h = lerpf(-0.35, crest, smoothstep(-0.9, 1.1, d))
	else:
		# The beach is narrow to the north (the berth) and the south, wide east and west.
		var c: Vector2 = land["c"]
		var dir: Vector2 = (Vector2(x, z) - c).normalized()
		var w: float = float(land["beach"]) * lerpf(0.5, 1.15, absf(dir.x)) * (1.0 + n2 * 0.45)
		var flat: float = 2.4
		if bool(land.get("apron", false)):  # the salt works' level apron east of the yard
			flat += 11.0 * smoothstep(0.55, 0.9, dir.x) * (1.0 - smoothstep(9.0, 13.0, absf(z - c.y)))
		var t: float = clampf((d - flat) / maxf(w, 1.0), 0.0, 1.0)
		h = lerpf(crest, -2.7, t * t * (3.0 - 2.0 * t)) + n1 * 0.12 * t
	var edge: float = 1.0 - smoothstep(39.0, 45.0, Vector2(x, z).length())
	for dn: Array in land["dunes"]:
		var s: float = clampf(1.0 - Vector2(x - float(dn[0]), z - float(dn[1])).length() / float(dn[2]), 0.0, 1.0)
		if s <= 0.0:
			continue
		var bell: float = float(dn[3]) * s * s * (3.0 - 2.0 * s) * (1.0 + n2 * 0.25) - 0.5
		h = maxf(h, bell * smoothstep(0.2, 4.5, d) * edge)
	return Vector2(h, 0.0)


## The stilt yard's land: the bund round the yard, the beaches and dunes (never the yard itself:
## the planet's ground shows there). Solid ground (WORLD), so Lumi walks over the bund and up a hill.
static func land_mesh(site: TideSite, mat: Material) -> MeshInstance3D:
	var n: int = int(LAND_HALF * 2.0 / LAND_STEP) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz: int in n:
		for ix: int in n:
			hs[iz * n + ix] = bed(site, -LAND_HALF + ix * LAND_STEP, -LAND_HALF + iz * LAND_STEP).x
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var ids := PackedInt32Array()
	ids.resize(n * n)
	ids.fill(-1)
	var count: int = 0
	for iz: int in n - 1:
		for ix: int in n - 1:
			var corners: Array[int] = [iz * n + ix, iz * n + ix + 1, (iz + 1) * n + ix, (iz + 1) * n + ix + 1]
			var top: float = -INF
			var low: float = INF
			for c: int in corners:
				top = maxf(top, hs[c])
				low = minf(low, hs[c])
			@warning_ignore("integer_division")
			var deep_in: bool = pan_d(site.land, -LAND_HALF + (corners[0] % n + 0.5) * LAND_STEP, -LAND_HALF + (corners[0] / n + 0.5) * LAND_STEP) < -3.0
			if top < -2.3 or deep_in:
				continue  # deep water, or well inside the yard (its rim dips under the planet's ground)
			for c: int in corners:
				if ids[c] < 0:
					ids[c] = count
					count += 1
					@warning_ignore("integer_division")
					st.add_vertex(Vector3(-LAND_HALF + (c % n) * LAND_STEP, hs[c], -LAND_HALF + (c / n) * LAND_STEP))
			for c: int in [0, 1, 2, 1, 3, 2]:
				st.add_index(ids[corners[c]])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Islet"
	mi.mesh = st.commit()
	mi.material_override = mat
	site._groups["always"].add_child(mi)
	var body := StaticBody3D.new()
	body.name = "LandBody"
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	site._groups["always"].add_child(body)
	return mi


## The site's sea with the yard cut out of it (TidewellEnv._polar_mesh's rings; the cut runs under
## the bund's crest, which stands over the water).
static func sea_mesh(site: TideSite, r_out: float) -> ArrayMesh:
	var rs := PackedFloat32Array([0.0])
	var r: float = 0.0
	while r < r_out:
		r += clampf(0.9 + r * 0.06, 0.9, 140.0)
		rs.append(minf(r, r_out))
	var segs: int = 144
	var pts := PackedVector3Array([Vector3.ZERO])
	for i: int in range(1, rs.size()):
		for j: int in segs:
			var a: float = TAU * float(j) / segs
			pts.append(Vector3(cos(a) * rs[i], 0.0, sin(a) * rs[i]))
	# Rings inside the bund are dropped; the ring that crosses it is drawn in to the crest line,
	# so the water's edge runs under the bund's top instead of in steps across the yard.
	var dry := PackedByteArray()
	dry.resize(pts.size())
	for i: int in pts.size():
		var d: float = pan_d(site.land, pts[i].x, pts[i].z)
		dry[i] = 1 if d < SEA_EDGE else 0
		if d < SEA_EDGE:
			var g := Vector2(pan_d(site.land, pts[i].x + 0.05, pts[i].z) - pan_d(site.land, pts[i].x - 0.05, pts[i].z), pan_d(site.land, pts[i].x, pts[i].z + 0.05) - pan_d(site.land, pts[i].x, pts[i].z - 0.05))
			if g.length() > 0.001:
				g = g.normalized() * (SEA_EDGE - d)
				pts[i] += Vector3(g.x, 0, g.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for p: Vector3 in pts:
		st.set_normal(Vector3.UP)
		st.add_vertex(p)
	var tri := func(a: int, b: int, c: int) -> void:
		if dry[a] + dry[b] + dry[c] < 3:
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
	for j: int in segs:
		tri.call(0, 1 + j, 1 + (j + 1) % segs)
	for i: int in range(1, rs.size() - 1):
		var b0: int = 1 + (i - 1) * segs
		var b1: int = 1 + i * segs
		for j: int in segs:
			var j1: int = (j + 1) % segs
			tri.call(b0 + j, b1 + j, b0 + j1)
			tri.call(b0 + j1, b1 + j, b1 + j1)
	var m: ArrayMesh = st.commit()
	m.custom_aabb = AABB(Vector3(-r_out, -2.0, -r_out), Vector3(r_out * 2.0, 4.0, r_out * 2.0))
	return m


## A point on the stilt yard's land between d0 and d1 metres outside the yard's outline whose
## ground is between y0 and y1, clear of the decks. Vector3.INF when the tries run out.
static func shore_spot(site: TideSite, rng: RandomNumberGenerator, d0: float, d1: float, y0: float, y1: float) -> Vector3:
	var c: Vector2 = site.land["c"]
	var half: Vector2 = site.land["half"]
	# The Museum stands on the west shore of the home yard once it is built: nothing goes there,
	# and no palm so near that its crown hangs over the roof.
	var hall := Museum.ground("tidewell").grow(4.5) if site.variant == "home" else Rect2()
	for k: int in 40:
		var p := Vector3(c.x + rng.randf_range(-1.0, 1.0) * (half.x + d1), 0, c.y + rng.randf_range(-1.0, 1.0) * (half.y + d1))
		var d: float = pan_d(site.land, p.x, p.z)
		if d < d0 or d > d1 or site._on_deck(p) or absf(p.x) < 13.0 and p.z < -10.0 or hall.has_point(Vector2(p.x, p.z)):
			continue
		p.y = bed(site, p.x, p.z).x
		if p.y >= y0 and p.y <= y1:
			return p
	return Vector3.INF


# --- Dressing ---------------------------------------------------------------------------------

static func dress(site: TideSite) -> void:
	match site.variant:
		"home":
			_salt_works(site)
		"hill":
			_hill(site)
		"quay":
			_quay(site)
		"ferry":
			_ferry(site)
		"pier":
			_pier(site)
		"far":
			_far_rig(site)
		"kelp":
			_kelp(site)
		"rocks":
			_rocks(site)
	if not site.hub.is_empty():
		_name_board(site)


static func restage(site: TideSite) -> void:
	if site._isle_mat and not site.land.is_empty():  # dune grass and the hill's green come back
		site._isle_mat.set_shader_parameter("restore", clampf(site.restore * 0.8 + site.stage * 0.2, 0.0, 1.0))
	for l: Node in site._groups["always"].get_children():
		if l is Label3D and l.has_meta("pale"):  # pale lettering weathers with the board
			(l as Label3D).modulate = Color(0.98, 0.95, 0.86) if site.stage > 0 else Color(0.74, 0.72, 0.66)


## The base's name on a painted board between two posts: beside the way out of the rocket berth,
## or on piles in the water where the prefab has none.
static func _name_board(site: TideSite) -> void:
	var text: String = TranslationServer.translate(str(site.hub.get("name", ""))).to_upper()
	if text == "":
		return
	var at: Vector3
	var yaw: float
	var pad: Dictionary = site.anchors()
	if pad.has("rocket_pad") and BOARD_BERTH.has(site.site_id):
		var bb: Array = BOARD_BERTH[site.site_id]
		yaw = pad["rocket_pad"][1]
		at = (pad["rocket_pad"][0] as Vector3) + Basis(Vector3.UP, yaw) * Vector3(float(bb[0]), 0, float(bb[1]))
		yaw += float(bb[2])
	elif BOARD_AT.has(site.site_id):
		at = BOARD_AT[site.site_id][0]
		yaw = BOARD_AT[site.site_id][1]
	else:
		return
	var paint: String = str((LOOKS.get(site.variant, {}) as Dictionary).get("board", BOARD_PLAIN.get(site.site_id, "#f1ead8")))
	var w: float = clampf(0.6 + text.length() * 0.2, 2.6, 4.4)
	var a := _b(site, "always", 11)
	var grn := _b(site, "green", 12)
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	var foot: float = -1.2 if not pad.has("rocket_pad") else 0.0
	for sd: float in [-1.0, 1.0]:
		var post := Vector3(sd * (w * 0.5 + 0.12), (2.75 + foot) * 0.5, 0)
		StreetDressing.view_panel(site._groups["always"], t.translated_local(post), Vector3(0.17, 2.75 - foot, 0.17))
		a.rod("wood:" + TideProps.TIMBER2, t * Vector3(sd * (w * 0.5 + 0.12), foot, 0), t * Vector3(sd * (w * 0.5 + 0.12), 2.75, 0), 0.085, 8)
		a.add("steel", KitMesh.bevel_cylinder(0.11, 0.05, 0.015, 8), t * Transform3D(Basis(), Vector3(sd * (w * 0.5 + 0.12), 2.75, 0)))
	a.box("wood:" + TideProps.TIMBER2, Vector3(w + 0.16, 0.86, 0.07), t * KitMesh.xf(Vector3(0, 2.1, 0)), 0.02)
	a.box("paint:" + paint, Vector3(w, 0.7, 0.1), t * KitMesh.xf(Vector3(0, 2.1, 0)), 0.02)
	a.box("wood:" + TideProps.TIMBER2, Vector3(w + 0.5, 0.06, 0.34), t * KitMesh.xf(Vector3(0, 2.62, 0), Vector3(0, 0, 0)), 0.015)  # a little rain cap
	# The berth board crosses the view from the other step-off, especially on the stilt yards.
	StreetDressing.view_panel(site._groups["always"], t.translated_local(Vector3(0, 2.18, 0)), Vector3(w + 0.5, 1.05, 0.34))
	if foot < 0.0:
		a.rod("wood:" + TideProps.TIMBER2, t * Vector3(-w * 0.5 - 0.12, 0.5, 0), t * Vector3(w * 0.5 + 0.12, 1.3, 0), 0.05, 6)
	grn.add("trim:warm", KitMesh.bevel_cylinder(0.05, w * 0.7, 0.01, 6), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-w * 0.35, 2.56, 0.12)))
	_flush(site, a, "always", "NameBoard")
	_flush(site, grn, "green", "NameBoardLamp", false)
	var dark: bool = Color(paint).get_luminance() > 0.55
	for side: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = UITheme.face("bold", 1)
		l.font_size = 96
		l.pixel_size = minf(0.0042, (w - 0.3) / maxf(1.0, text.length() * 62.0))
		l.outline_size = 0
		l.modulate = Color(0.13, 0.17, 0.2) if dark else Color(0.98, 0.95, 0.86)
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.transform = t * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 2.1, 0.056 * side))
		l.visibility_range_end = 70.0
		l.name = "NameBoardText%d" % int(side)
		if not dark:
			l.set_meta("pale", true)
		site._groups["always"].add_child(l)


## Saltpan Landing: a salt works on the apron east of the yard. Two crystalliser pans in timber
## kerbs, heaps of raked salt, a barrow run, sacks on pallets and a sluice gate in the bund.
static func _salt_works(site: TideSite) -> void:
	var a := _b(site, "always", 21)
	var ruin := _b(site, "ruin", 22)
	var grn := _b(site, "green", 23)
	var fut := _b(site, "future", 24)
	var rng := _rng(site, 5)
	var timber: String = "wood:" + TideProps.TIMBER
	var timber2: String = "wood:" + TideProps.TIMBER2
	var y0: float = BERM_H + 0.03  # on the apron: 6 cm under its crest the floors and planks lay buried
	# Crystalliser pans: a kerb of boards, a floor of crust (grey when ruined, white with a blush
	# of brine pink once the works run again).
	for k: int in 2:
		var c := Vector3(28.2, y0, -4.6 + k * 8.6)
		var t := Transform3D(Basis(Vector3.UP, 0.04 - k * 0.07), c)
		var sx: float = 6.2
		var sz: float = 6.6
		for sd: float in [-1.0, 1.0]:
			a.box(timber2, Vector3(sx + 0.3, 0.3, 0.16), t * KitMesh.xf(Vector3(0, 0.1, sd * sz * 0.5)), 0.03)
			a.box(timber2, Vector3(0.16, 0.3, sz + 0.3), t * KitMesh.xf(Vector3(sd * sx * 0.5, 0.1, 0)), 0.03)
		a.box(timber, Vector3(sx, 0.08, 0.14), t * KitMesh.xf(Vector3(0, 0.2, 0)), 0.02)
		for px: float in [-1.0, 0.0, 1.0]:
			for pz: float in [-1.0, 1.0]:
				a.rod(timber2, t * Vector3(px * sx * 0.5, -0.5, pz * sz * 0.5), t * Vector3(px * sx * 0.5, 0.42, pz * sz * 0.5), 0.09, 6)
		ruin.box("paint:#8f887a", Vector3(sx - 0.1, 0.06, sz - 0.1), t * KitMesh.xf(Vector3(0, 0.03, 0)), 0.01)
		grn.box("pad:#f4eee6" if k == 0 else "pad:#eed9d4", Vector3(sx - 0.1, 0.08, sz - 0.1), t * KitMesh.xf(Vector3(0, 0.04, 0)), 0.01)
		for j: int in 5:  # rake lines in the crust
			grn.box("pad:#ffffff", Vector3(sx - 0.8, 0.03, 0.2), t * KitMesh.xf(Vector3(0, 0.085, -2.4 + j * 1.2 + rng.randf_range(-0.1, 0.1))), 0.012)
		fut.box("trim:cool", Vector3(sx + 0.34, 0.03, 0.03), t * KitMesh.xf(Vector3(0, 0.27, sz * 0.5 + 0.09)), 0.005)
		site._decks.append(Vector3(c.x, c.z, 4.6))
	# Salt heaps on a board floor, a rake and shovel leaning on a rail.
	var cone := PackedVector3Array([Vector3(0, 0, 0), Vector3(1.0, 0, 1), Vector3(0.82, 0.22, 1), Vector3(0.3, 0.86, 1), Vector3(0.08, 1.0, 1), Vector3(0, 1.0, 0)])
	var heaps: Array = [Vector3(22.6, y0, -7.6), Vector3(22.3, y0, -4.0), Vector3(22.5, y0, 4.4), Vector3(22.9, y0, 7.6)]
	for k: int in heaps.size():
		var hp: Vector3 = heaps[k]
		var s: float = [1.5, 1.15, 1.35, 1.0][k]
		grn.add("pad:#f6f2ea", KitMesh.lathe(cone, 14), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(s, s * 0.95, s)), hp))
		ruin.add("paint:#9a9282", KitMesh.lathe(cone, 10), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(s * 1.1, s * 0.45, s * 1.1)), hp))
		a.box(timber2, Vector3(s * 2.5, 0.07, s * 2.5), Transform3D(Basis(Vector3.UP, k * 0.4), hp + Vector3(0, 0.02, 0)), 0.02)
		TideProps.solid_cyl(site._groups["always"], hp, Basis(), Vector3.ZERO, Vector3(0, 1.0, 0), s * 0.8)
	# The barrow run: planks from the pans to the heaps, a barrow, sacks on pallets.
	for k: int in 9:
		a.box(timber if k % 3 else timber2, Vector3(0.46, 0.06, 1.5), Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randf_range(-0.03, 0.03)), Vector3(21.4 + k * 0.5, y0 + 0.03, -0.3)), 0.015)
	var bt := Transform3D(Basis(Vector3.UP, 1.9), Vector3(23.2, y0 - 0.03, 0.7))
	a.box("paint:#6d7f86", Vector3(0.7, 0.34, 1.0), bt * KitMesh.xf(Vector3(0, 0.5, 0), Vector3(-8, 0, 0)), 0.05)
	a.add("rubber", KitMesh.bevel_cylinder(0.24, 0.1, 0.03, 12), bt * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.05, 0.24, -0.62)))
	for sd: float in [-1.0, 1.0]:
		a.rod(timber2, bt * Vector3(sd * 0.3, 0.5, 0.4), bt * Vector3(sd * 0.36, 0.62, 1.4), 0.03, 6)
		a.rod("steel", bt * Vector3(sd * 0.3, 0.0, 0.35), bt * Vector3(sd * 0.3, 0.4, 0.3), 0.025, 6)
	grn.add("pad:#f6f2ea", KitMesh.pebble(1), bt * Transform3D(Basis().scaled(Vector3(0.3, 0.16, 0.42)), Vector3(0, 0.68, 0)))
	for k: int in 2:
		var pt := Transform3D(Basis(Vector3.UP, 0.2 + k * 0.5), Vector3(21.6 + k * 0.5, bed(site, 21.8, 10.2 + k * 1.7).x, 10.2 + k * 1.7))
		a.box(timber2, Vector3(1.3, 0.12, 1.1), pt * KitMesh.xf(Vector3(0, 0.08, 0)), 0.02)
		for j: int in 5 - k * 2:
			@warning_ignore("integer_division")
			a.box("paint:#d8ccb0", Vector3(0.56, 0.2, 0.9), pt * KitMesh.xf(Vector3(-0.31 + (j % 2) * 0.62, 0.25 + (j / 2) * 0.21, 0), Vector3(0, rng.randf_range(-6, 6), 0)), 0.07)
	var rk := Vector3(21.0, y0, 1.6)
	for sd: float in [-0.8, 0.8]:
		a.rod(timber2, rk + Vector3(0, -0.3, sd), rk + Vector3(0, 1.1, sd), 0.06, 6)
	a.rod(timber2, rk + Vector3(0, 1.0, -0.9), rk + Vector3(0, 1.0, 0.9), 0.045, 6)
	a.rod(timber, rk + Vector3(0.5, 0.02, -0.3), rk + Vector3(0.04, 1.75, -0.35), 0.025, 6)
	a.box("steel", Vector3(0.05, 0.1, 0.62), Transform3D(Basis(), rk + Vector3(0.52, 0.06, -0.3)), 0.01)
	a.rod(timber, rk + Vector3(0.45, 0.02, 0.35), rk + Vector3(0.04, 1.5, 0.4), 0.025, 6)
	a.box("steel", Vector3(0.04, 0.3, 0.24), Transform3D(Basis(Vector3.BACK, 0.3), rk + Vector3(0.5, 0.14, 0.35)), 0.01)
	# The sluice: a timber gate frame over a cut in the south bund, a hand wheel on a spindle.
	var sl := Transform3D(Basis(Vector3.UP, 0.0), Vector3(12.5, 0, site.land["c"].y + site.land["half"].y + 1.1))
	for sd: float in [-1.0, 1.0]:
		a.rod(timber2, sl * Vector3(sd * 0.9, -0.4, 0), sl * Vector3(sd * 0.9, 1.9, 0), 0.1, 8)
	a.box(timber2, Vector3(2.2, 0.16, 0.24), sl * KitMesh.xf(Vector3(0, 1.9, 0)), 0.03)
	a.box(timber, Vector3(1.6, 0.9, 0.08), sl * KitMesh.xf(Vector3(0, 0.62, 0)), 0.02)
	a.rod("steel", sl * Vector3(0, 0.9, 0), sl * Vector3(0, 2.25, 0), 0.03, 6)
	a.add("steel", KitMesh.bevel_cylinder(0.26, 0.04, 0.012, 14), sl * Transform3D(Basis(), Vector3(0, 2.25, 0)))
	fut.box("trim:cool", Vector3(2.2, 0.03, 0.03), sl * KitMesh.xf(Vector3(0, 2.0, 0.13)), 0.005)
	# Ruin: a split sack, a broken kerb board, crusted drums. Restored: a lamp over the works.
	ruin.box("paint:#b9ad94", Vector3(0.56, 0.16, 0.9), KitMesh.xf(Vector3(24.0, y0 + 0.1, -1.6), Vector3(0, 40, 6)), 0.07)
	ruin.box(timber2, Vector3(2.4, 0.3, 0.16), KitMesh.xf(Vector3(31.0, y0 + 0.12, -8.4), Vector3(0, 24, 14)), 0.03)
	KitProps.barrel(ruin, KitMesh.xf(Vector3(24.4, bed(site, 24.4, 9.4).x, 9.4)), "paint:#6d7f86", true)
	KitProps.barrel(ruin, KitMesh.xf(Vector3(25.3, bed(site, 25.3, 9.9).x, 9.9), Vector3(0, 50, 0)), "paint:#6d7f86")
	KitProps.lamp_post(grn, KitMesh.xf(Vector3(24.6, y0, -0.3)), 3.8, "restored", "warm")
	grn.lights.append({"pos": Vector3(24.6, y0 + 3.6, -0.3), "color": KitMat.GLOW["warm"], "range": 9.0, "energy": 1.3})
	_flush(site, a, "always", "SaltWorks")
	_flush(site, ruin, "ruin", "SaltWorksRuin", false)
	_flush(site, grn, "green", "SaltWorksGreen", false)
	_flush(site, fut, "future", "SaltWorksFuture", false)


## Pim's Hill: a green hill east of the yard with a stepped path to a lookout bench and a flag
## pole on top, terraced beds on its yard side and a letter box at its foot.
static func _hill(site: TideSite) -> void:
	var a := _b(site, "always", 31)
	var ruin := _b(site, "ruin", 32)
	var grn := _b(site, "green", 33)
	var fut := _b(site, "future", 34)
	var rng := _rng(site, 6)
	var timber: String = "wood:" + TideProps.TIMBER
	var timber2: String = "wood:" + TideProps.TIMBER2
	var dn: Array = site.land["dunes"][0]
	var top := Vector3(float(dn[0]), 0, float(dn[1]))
	top.y = bed(site, top.x, top.z).x
	var foot := Vector3(top.x - float(dn[2]) + 1.5, 0, top.z + 1.0)
	# Path: log steps set into the slope from the bund to the top.
	var steps: int = 22
	for k: int in steps:
		var p: Vector3 = foot.lerp(top + Vector3(-1.6, 0, 0.4), (k + 0.5) / steps)
		p.z += sin(k * 0.45) * 1.1
		p.y = bed(site, p.x, p.z).x
		a.rod(timber2, p + Vector3(0, 0.02, -0.85), p + Vector3(0, 0.02, 0.85), 0.09, 6)
		if k % 4 == 1:
			a.rod(timber2, p + Vector3(0, -0.3, 0.95), p + Vector3(0, 0.75, 0.95), 0.05, 6)
	# The lookout: a bench facing the sea, a flag pole, a cairn of beach stones.
	var bt := Transform3D(Basis(Vector3.UP, -PI * 0.5), top + Vector3(0.6, 0.0, -0.6))
	for sd: float in [-0.75, 0.75]:
		a.box(timber2, Vector3(0.1, 0.44, 0.42), bt * KitMesh.xf(Vector3(sd, 0.22, 0)), 0.02)
		a.box(timber2, Vector3(0.08, 0.5, 0.08), bt * KitMesh.xf(Vector3(sd, 0.66, -0.2), Vector3(-10, 0, 0)), 0.02)
	for j: int in 3:
		a.box(timber, Vector3(1.8, 0.05, 0.13), bt * KitMesh.xf(Vector3(0, 0.46, -0.14 + j * 0.15)), 0.015)
	for j: int in 2:
		a.box(timber, Vector3(1.8, 0.12, 0.04), bt * KitMesh.xf(Vector3(0, 0.66 + j * 0.17, -0.24), Vector3(-10, 0, 0)), 0.012)
	var fp: Vector3 = top + Vector3(-0.8, 0, 2.2)
	fp.y = bed(site, fp.x, fp.z).x
	a.rod("paint:white", fp + Vector3(0, -0.4, 0), fp + Vector3(0, 6.2, 0), 0.06, 8)
	a.add("steel", KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3.ONE * 0.09), fp + Vector3(0, 6.25, 0)))
	grn.box("paint:#4c7d5e", Vector3(1.5, 0.85, 0.03), Transform3D(Basis(Vector3.UP, 0.5), fp + Vector3(0.68, 5.6, -0.36)), 0.01)
	ruin.box("paint:#7d7868", Vector3(0.7, 0.5, 0.03), Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.25), fp + Vector3(0.3, 5.55, -0.17)), 0.01)
	var cp: Vector3 = top + Vector3(2.0, 0, 2.6)
	cp.y = bed(site, cp.x, cp.z).x
	for j: int in 7:
		@warning_ignore("integer_division")
		var lay: int = j / 3
		a.add("concrete", KitMesh.pebble(j % 4), Transform3D(Basis(Vector3.UP, j * 1.9).scaled(Vector3(0.42, 0.26, 0.36) * (1.0 - lay * 0.22)), cp + Vector3(cos(j * 2.1) * 0.3 * (2 - lay) * 0.5, 0.12 + lay * 0.26, sin(j * 2.1) * 0.3 * (2 - lay) * 0.5)))
	TideProps.solid_cyl(site._groups["always"], cp, Basis(), Vector3.ZERO, Vector3(0, 0.8, 0), 0.55)
	# The letter box at the foot of the path.
	var lb: Vector3 = foot + Vector3(-1.2, 0, 1.8)
	lb.y = bed(site, lb.x, lb.z).x
	a.rod(timber2, lb + Vector3(0, -0.3, 0), lb + Vector3(0, 1.05, 0), 0.06, 6)
	a.box("paint:accent", Vector3(0.3, 0.26, 0.48), Transform3D(Basis(Vector3.UP, 0.3), lb + Vector3(0, 1.18, 0)), 0.06)
	a.box("paint:red", Vector3(0.02, 0.16, 0.1), Transform3D(Basis(Vector3.UP, 0.3), lb + Vector3(0.17, 1.26, 0.1)), 0.005)
	# Terraced beds on the yard side: board kerbs along the slope, bare soil when ruined, rows of
	# greens when restored.
	for k: int in 3:
		var tc: Vector3 = foot + Vector3(3.2 + k * 2.3, 0, -5.2 - k * 0.4)
		tc.y = bed(site, tc.x, tc.z).x
		var tt := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.12), tc)
		a.box(timber2, Vector3(5.4, 0.5, 0.14), tt * KitMesh.xf(Vector3(0, 0.05, -0.6)), 0.03)
		a.box("dirt", Vector3(5.2, 0.3, 1.1), tt * KitMesh.xf(Vector3(0, 0.02, 0.0)), 0.08)
		for j: int in 6:
			KitProps.bush(grn, tt * KitMesh.xf(Vector3(-2.2 + j * 0.88 + rng.randf_range(-0.1, 0.1), 0.2, 0.05)), rng.randf_range(0.26, 0.36))
		ruin.rod(timber2, tt * Vector3(-1.5 + k, 0.1, 0.0), tt * Vector3(-1.2 + k, 0.7, 0.2), 0.02, 5)
	# Wind-bent pines on the lee side (snags while ruined): PropBatch natural meshes.
	var nat_g := PropBatch.Batch.new()
	var nat_r := PropBatch.Batch.new()
	for k: int in 7:
		var ang: float = -0.9 + k * 0.42 + rng.randf_range(-0.1, 0.1)
		var rr: float = float(dn[2]) * rng.randf_range(0.42, 0.72)
		var p := Vector3(top.x + cos(ang) * rr, 0, top.z + sin(ang) * rr)
		p.y = bed(site, p.x, p.z).x - 0.1
		if p.y < 0.8:
			continue
		var h: float = rng.randf_range(2.6, 4.2)
		var lean := Vector3(-0.9, 0, 0.25) * h * 0.22
		var mid: Vector3 = p + Vector3(0, h * 0.55, 0) + lean * 0.4
		var tip: Vector3 = p + Vector3(0, h, 0) + lean
		nat_g.add(site._twig(), PropBatch._beam_xf(p, mid, 0.16), site._mat("trunk"))
		nat_g.add(site._twig(), PropBatch._beam_xf(mid, tip, 0.11), site._mat("trunk"))
		for j: int in 3:
			var s: float = h * (0.42 - j * 0.08)
			nat_g.add(site._crown((k + j) % 3), TidewellEnv._lxf(mid.lerp(tip, j * 0.5) + lean * 0.25 + Vector3(0, 0.3, 0), Vector3(0, rng.randf() * 360.0, 8), Vector3(s * 1.5, s * 0.42, s * 1.1)), site._mat("crown"))
		nat_r.add(site._twig(), PropBatch._beam_xf(p, mid + lean * 0.3, 0.13), site._mat("driftwood"))
		nat_r.add(site._twig(), PropBatch._beam_xf(mid, mid + lean * 0.8 + Vector3(0, 0.7, 0.5), 0.06), site._mat("driftwood"))
		TideProps.solid_cyl(site._groups["always"], p, Basis(), Vector3.ZERO, Vector3(0, 2.0, 0), 0.3)
	nat_g.flush(site._groups["green"])
	nat_r.flush(site._groups["ruin"])
	# Future: a slim light on the pole and a thin line along the bench.
	fut.add("trim:cool", KitMesh.bevel_cylinder(0.09, 0.22, 0.02, 10), Transform3D(Basis(), fp + Vector3(0, 6.3, 0)))
	fut.box("trim:cool", Vector3(1.8, 0.02, 0.02), bt * KitMesh.xf(Vector3(0, 0.41, 0.2)), 0.004)
	grn.lights.append({"pos": top + Vector3(0, 2.2, 0), "color": KitMat.GLOW["warm"], "range": 8.0, "energy": 0.9})
	_flush(site, a, "always", "PimsHill", false)
	_flush(site, ruin, "ruin", "PimsHillRuin", false)
	_flush(site, grn, "green", "PimsHillGreen", false)
	_flush(site, fut, "future", "PimsHillFuture", false)


## North Quay: a stone harbour wall west of the raft with two tall harbour houses, bollards and
## lamp posts on it, steps to the water, and the mangrove nursery someone left in its lee: stakes
## and dead seedlings while ruined, young mangroves once the water clears.
static func _quay(site: TideSite) -> void:
	var a := _b(site, "always", 41)
	var ruin := _b(site, "ruin", 42)
	var grn := _b(site, "green", 43)
	var fut := _b(site, "future", 44)
	var rng := _rng(site, 7)
	var o := Vector3(-33.0, 0, -3.0)
	var bs := Basis(Vector3.UP, 0.12)
	var top: float = 1.5
	var ln: float = 34.0
	var wd: float = 6.5
	# The wall: a concrete core, a face of dressed blocks in courses, a coping of pale stone.
	TideProps.box(a, o, bs, Vector3(0, top * 0.5 - 1.2, 0), Vector3(wd - 0.3, top + 2.4, ln - 0.3), "concrete", Vector3.ZERO, 0.1)
	for sd: float in [-1.0, 1.0]:
		for course: int in 3:
			var z: float = -ln * 0.5
			var off: float = 0.9 if course % 2 else 0.0
			while z < ln * 0.5 - 0.2:
				var bl: float = minf(rng.randf_range(1.5, 2.3) - off, ln * 0.5 - z)
				off = 0.0
				TideProps.box(a, o, bs, Vector3(sd * (wd * 0.5 - 0.02), top - 0.4 - course * 0.56, z + bl * 0.5), Vector3(0.22 + rng.randf_range(0.0, 0.05), 0.52, bl - 0.05), "paint:#8d8a80" if (course + int(z)) % 3 else "paint:#7c796f", Vector3.ZERO, 0.045)
				z += bl
	for z: float in [-ln * 0.5 + 0.1, ln * 0.5 - 0.1]:
		TideProps.box(a, o, bs, Vector3(0, top - 0.75, z), Vector3(wd - 0.1, 1.6, 0.22), "paint:#8d8a80", Vector3.ZERO, 0.05)
	TideProps.box(a, o, bs, Vector3(0, top, 0), Vector3(wd + 0.36, 0.2, ln + 0.36), "paint:#c9c4b6", Vector3.ZERO, 0.06)
	TideProps.solid_box(site._groups["always"], o, bs, Vector3(0, 0.3, 0), Vector3(wd + 0.3, 3.0, ln + 0.3))
	site._decks.append(Vector3(o.x, o.z - 9.0, 9.5))
	site._decks.append(Vector3(o.x, o.z + 9.0, 9.5))
	# Bollards and mooring rings on the harbour side, iron ladder, tyre fenders.
	for k: int in 6:
		var z: float = -14.0 + k * 5.6
		TideProps.pipe(a, o, bs, Vector3(wd * 0.5 - 0.55, top + 0.1, z), Vector3(wd * 0.5 - 0.55, top + 0.62, z), 0.17, "dark_steel", 10)
		TideProps.pipe(a, o, bs, Vector3(wd * 0.5 - 0.55, top + 0.56, z), Vector3(wd * 0.5 - 0.55, top + 0.7, z), 0.25, "dark_steel", 10)
		if k % 2 == 0:
			var ty := TorusMesh.new()
			ty.inner_radius = 0.24
			ty.outer_radius = 0.5
			TideProps.add_mesh(a, "rubber", ty, Transform3D(bs * Basis(Vector3.FORWARD, PI * 0.5), o + bs * Vector3(wd * 0.5 + 0.3, 0.55, z + 2.6)))
	TideProps.ladder(a, o, bs, Vector3(wd * 0.5 + 0.14, -0.4, 2.0), Vector3(wd * 0.5 + 0.14, top + 0.1, 2.0), 0.5, Vector3(1, 0, 0), "steel")
	# Harbour houses: tall and narrow, cream and navy, a store between them.
	TideProps.shack(site, a, grn, fut, o + bs * Vector3(-1.1, top + 0.1, -9.5), 0.12 + PI * 0.5, Vector3(5.2, 4.6, 3.6), "cream", "teal")
	TideProps.shack(site, a, grn, fut, o + bs * Vector3(-1.1, top + 0.1, -3.4), 0.12 + PI * 0.5, Vector3(4.4, 3.4, 3.4), "teal", "cream")
	TideProps.shack(site, a, grn, fut, o + bs * Vector3(-1.1, top + 0.1, 9.0), 0.12 + PI * 0.5, Vector3(5.6, 3.0, 3.6), "#b9bfc2", "teal")
	for z: float in [-14.5, 2.6, 14.5]:
		KitProps.lamp_post(a, Transform3D(bs, o + bs * Vector3(1.9, top + 0.1, z)), 4.2, a.state, "warm")
		grn.lights.append({"pos": o + bs * Vector3(1.9, top + 4.0, z), "color": KitMat.GLOW["warm"], "range": 9.0, "energy": 1.2})
		grn.add("trim:warm", KitMesh.bevel_cylinder(0.1, 0.16, 0.02, 8), Transform3D(bs, o + bs * Vector3(1.9, top + 3.98, z + 0.32)))
	# Fish boxes and a hand cart by the store.
	for k: int in 3:
		KitProps.crate_stack(a, Transform3D(bs * Basis(Vector3.UP, k * 0.7), o + bs * Vector3(1.6 - k * 0.3, top + 0.1, 4.6 + k * 1.3)), 2 + k % 2, a.state)
	# Steps down to the water at the south end.
	for k: int in 6:
		TideProps.box(a, o, bs, Vector3(1.2, top - 0.12 - k * 0.26, ln * 0.5 + 0.3 + k * 0.42), Vector3(2.6, 0.26, 0.46), "paint:#b8b3a5", Vector3.ZERO, 0.04)
	TideProps.solid_box(site._groups["always"], o, bs, Vector3(1.2, 0.1, ln * 0.5 + 1.4), Vector3(2.6, 1.6, 2.6))
	# The mangrove nursery in the quay's lee: rows of stakes; seedlings dead or grown.
	var nat_g := PropBatch.Batch.new()
	for row: int in 3:
		for k: int in 7:
			var p: Vector3 = o + bs * Vector3(wd * 0.5 + 2.2 + row * 1.9 + rng.randf_range(-0.2, 0.2), TidewellEnv.SEA_Y, -15.0 + k * 2.6 + row * 0.9)
			if site._on_deck(p) or Vector2(p.x, p.z).length() < 21.5 or absf(p.z - 3.0) < 2.2:
				continue
			a.rod("wood:" + TideProps.TIMBER2, p + Vector3(0, -1.0, 0), p + Vector3(rng.randf_range(-0.05, 0.05), 1.0, rng.randf_range(-0.05, 0.05)), 0.035, 5)
			ruin.rod("paint:#6a5f50", p + Vector3(0.12, -0.2, 0), p + Vector3(0.3, 0.55, 0.1), 0.02, 5)
			if (row + k) % 2 == 0:
				site._mangrove(nat_g, p + Vector3(0.2, -0.15, 0.1), rng.randf_range(0.5, 0.8), site._mat("trunk"))
			else:
				KitProps.bush(grn, KitMesh.xf(p + Vector3(0.15, 0.25, 0.0)), rng.randf_range(0.22, 0.32))
	nat_g.flush(site._groups["green"])
	# Ruin: a fallen coping stone, rubble at the wall's foot. Future: a light line under the coping.
	ruin.box("paint:#c9c4b6", Vector3(1.8, 0.2, 0.8), Transform3D(bs * Basis.from_euler(Vector3(0.5, 0.4, 0.2)), o + bs * Vector3(wd * 0.5 + 0.9, 0.2, -6.0)), 0.05)
	KitProps.debris(ruin, Transform3D(bs, o + bs * Vector3(2.0, top + 0.1, -0.4)), 2.4, 9)
	fut.box("trim:cool", Vector3(0.03, 0.03, ln - 1.0), Transform3D(bs, o + bs * Vector3(wd * 0.5 + 0.13, top - 0.16, 0)), 0.005)
	_flush(site, a, "always", "Quay")
	_flush(site, ruin, "ruin", "QuayRuin", false)
	_flush(site, grn, "green", "QuayGreen", false)
	_flush(site, fut, "future", "QuayFuture", false)


## Old Ferry Dock: the island ferry still tied up west of the raft, a double-ended car deck with
## a bridge across it and a striped funnel, its bow ramp down on a linkspan float; on the dock a
## gate with a barrier arm, lane lines, a shelter with a bench and life rings on the rail.
static func _ferry(site: TideSite) -> void:
	var a := _b(site, "always", 51)
	var ruin := _b(site, "ruin", 52)
	var grn := _b(site, "green", 53)
	var fut := _b(site, "future", 54)
	# The dock is the raft's west module; the ferry lies bow-on to its west edge (raft frame).
	var rb := Basis(Vector3.UP, 0.3)
	var edge: Vector3 = rb * Vector3(-17.5, 0, 3.0)
	var ln: float = 20.0
	var beam: float = 7.6
	var axis: Vector3 = rb * Vector3(1, 0, 0)  # stern to bow
	var o: Vector3 = edge - axis * (ln * 0.5 + 4.9) + Vector3(0, TidewellEnv.SEA_Y - 1.0, 0)
	var bs := Basis(Vector3.UP, atan2(axis.x, axis.z)) * Basis(Vector3.FORWARD, deg_to_rad(1.5))
	var dk: float = 2.3  # car deck above the keel
	var hull: ArrayMesh = TideProps.hull_mesh(ln, beam, dk, 1.0, 3.0, 0.2)
	TideProps.add_mesh(a, "paint:main", hull, Transform3D(bs, o), 0)
	TideProps.add_mesh(a, "paint:" + TideProps.ANTIFOUL, hull, Transform3D(bs, o), 1)
	TideProps.box(a, o, bs, Vector3(0, dk + 0.02, -1.0), Vector3(beam - 1.0, 0.08, ln - 6.0), "paint:#59626a", Vector3.ZERO, 0.02)
	for sd: float in [-1.0, 1.0]:
		# Bulwarks with a red sheer band and scuppers, a rubbing strake.
		TideProps.box(a, o, bs, Vector3(sd * (beam * 0.5 - 0.12), dk + 0.6, -1.5), Vector3(0.16, 1.2, ln - 7.5), "paint:main", Vector3.ZERO, 0.04)
		TideProps.box(a, o, bs, Vector3(sd * (beam * 0.5 - 0.03), dk + 1.05, -1.5), Vector3(0.08, 0.3, ln - 7.5), "paint:accent", Vector3.ZERO, 0.02)
		TideProps.box(a, o, bs, Vector3(sd * (beam * 0.5 + 0.02), dk - 0.3, -1.5), Vector3(0.16, 0.2, ln - 6.0), "dark_steel", Vector3.ZERO, 0.04)
		# Lane lines on the car deck.
		TideProps.box(a, o, bs, Vector3(sd * 1.3, dk + 0.065, -1.5), Vector3(0.12, 0.012, ln - 10.0), "paint:#d9d4c4", Vector3.ZERO, 0.004)
		# The bridge's legs.
		for z: float in [-3.4, -0.4]:
			TideProps.box(a, o, bs, Vector3(sd * (beam * 0.5 - 0.5), dk + 2.1, z), Vector3(0.5, 4.2, 0.5), "paint:main", Vector3.ZERO, 0.06)
	# The bridge across the deck: wheelhouse with a window band, wings, a striped funnel, a mast.
	var by: float = dk + 4.2
	TideProps.box(a, o, bs, Vector3(0, by + 0.12, -1.9), Vector3(beam + 0.6, 0.24, 4.2), "paint:main", Vector3.ZERO, 0.06)
	TideProps.box(a, o, bs, Vector3(0, by + 1.3, -1.9), Vector3(4.6, 2.2, 3.0), "paint:main", Vector3.ZERO, 0.12)
	TideProps.box(a, o, bs, Vector3(0, by + 1.55, -1.9), Vector3(4.66, 0.8, 3.06), "glass", Vector3.ZERO, 0.05)
	TideProps.box(grn, o, bs, Vector3(0, by + 1.55, -1.9), Vector3(4.7, 0.5, 3.1), "trim:warm", Vector3.ZERO, 0.05)
	TideProps.box(a, o, bs, Vector3(0, by + 2.46, -1.9), Vector3(5.0, 0.14, 3.4), "paint:accent", Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.rail(a, o, bs, [Vector3(sd * 2.4, by + 0.24, -3.9), Vector3(sd * (beam * 0.5 + 0.2), by + 0.24, -3.9), Vector3(sd * (beam * 0.5 + 0.2), by + 0.24, 0.1), Vector3(sd * 2.4, by + 0.24, 0.1)] as Array[Vector3], 1.0, "paint:main")
	TideProps.pipe(a, o, bs, Vector3(0, by + 2.5, -3.0), Vector3(0, by + 4.6, -3.2), 0.62, "paint:main", 14)
	TideProps.pipe(a, o, bs, Vector3(0, by + 3.5, -3.1), Vector3(0, by + 4.15, -3.16), 0.64, "paint:accent", 14)
	TideProps.pipe(a, o, bs, Vector3(0, by + 4.6, -3.2), Vector3(0, by + 4.75, -3.21), 0.66, "dark_steel", 14)
	TideProps.pipe(a, o, bs, Vector3(0, by + 2.5, -0.9), Vector3(0, by + 5.4, -0.9), 0.06, "paint:main", 8)
	TideProps.pipe(a, o, bs, Vector3(-0.9, by + 4.6, -0.9), Vector3(0.9, by + 4.6, -0.9), 0.035, "paint:main", 6)
	TideProps.box(grn, o, bs, Vector3(0, by + 5.45, -0.9), Vector3(0.14, 0.14, 0.14), "trim:warm", Vector3.ZERO, 0.03)
	TideProps.box(fut, o, bs, Vector3(0, by + 2.56, -1.9), Vector3(5.04, 0.03, 3.44), "trim:cool", Vector3.ZERO, 0.005)
	# Bow ramp down on the linkspan (toward the dock), stern ramp raised.
	var rz: float = ln * 0.5 - 2.6
	TideProps.box(a, o, bs, Vector3(0, dk - 0.28, rz + 2.6), Vector3(5.0, 0.16, 5.4), "paint:#59626a", Vector3(8, 0, 0), 0.03)
	TideProps.box(a, o, bs, Vector3(0, dk + 1.9, -ln * 0.5 + 1.2), Vector3(5.0, 3.8, 0.16), "paint:#59626a", Vector3(-12, 0, 0), 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, o, bs, Vector3(sd * 2.6, dk + 0.1, rz + 0.3), Vector3(sd * 2.6, dk + 3.3, rz + 0.3), 0.14, "paint:accent", 8)
		TideProps.pipe(a, o, bs, Vector3(sd * 2.6, dk + 3.2, rz + 0.3), Vector3(sd * 2.4, dk - 0.5, rz + 4.9), 0.02, "dark_steel", 4)
	var lk: Vector3 = Vector3(0, 1.0, ln * 0.5 + 2.55)
	TideProps.box(a, o, bs, lk + Vector3(0, 0.4, 0), Vector3(6.4, 0.3, 4.6), "wood:" + TideProps.TIMBER2, Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, o, bs, lk + Vector3(-3.0, -0.1, sd * 1.5), lk + Vector3(3.0, -0.1, sd * 1.5), 0.6, "paint:main", 14)
	# Life rings along the bulwark, a name plank, mooring lines to the dock.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.34
	for z: float in [-8.0, 4.5]:
		TideProps.add_mesh(a, "paint:accent", ring, Transform3D(bs * Basis(Vector3.FORWARD, PI * 0.5), o + bs * Vector3(beam * 0.5 + 0.06, dk + 0.62, z)))
	for sd: float in [-1.0, 1.0]:
		a.rod("paint:#8a7752", o + bs * Vector3(sd * (beam * 0.5 - 0.2), dk + 1.15, ln * 0.5 - 3.0), rb * Vector3(-17.2, 0.95, 3.0 - sd * 3.6), 0.03, 5)
	TideProps.solid_box(site._groups["always"], o, bs, Vector3(0, dk * 0.5 + 1.2, -0.5), Vector3(beam, dk + 2.6, ln - 1.0))
	TideProps.solid_box(site._groups["always"], o, bs, lk + Vector3(0, 0.0, 0), Vector3(6.4, 1.4, 4.6))
	for e: float in [-6.0, 0.0, 6.0, ln * 0.5 + 2.5]:
		site._decks.append(Vector3(o.x + axis.x * e, o.z + axis.z * e, 6.0))
	# On the dock (the raft's west module): the gate with its barrier arm, a shelter with a bench.
	var dy: float = 0.75
	var g := Vector3(-16.9, dy, 3.0)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, Vector3.ZERO, rb, g + Vector3(0, 0, sd * 1.5), g + Vector3(0, 1.15, sd * 1.5), 0.09, "paint:main", 8)
	TideProps.box(a, Vector3.ZERO, rb, g + Vector3(0, 1.05, 0.2), Vector3(0.1, 0.12, 3.2), "hazard", Vector3(6, 0, 0), 0.02)
	TideProps.box(a, Vector3.ZERO, rb, g + Vector3(0, 1.0, -1.72), Vector3(0.3, 0.34, 0.3), "paint:accent", Vector3.ZERO, 0.04)
	var sh: Vector3 = rb * Vector3(-11.5, dy, 5.4)
	var sbs: Basis = rb * Basis(Vector3.UP, -PI * 0.5)
	for cx: float in [-1.1, 1.1]:
		TideProps.pipe(a, sh, sbs, Vector3(cx, 0, 0.55), Vector3(cx, 2.2, 0.55), 0.05, "paint:main", 6)
		TideProps.pipe(a, sh, sbs, Vector3(cx, 0, -0.55), Vector3(cx, 2.0, -0.55), 0.05, "paint:main", 6)
	TideProps.box(a, sh, sbs, Vector3(0, 2.14, 0), Vector3(2.7, 0.07, 1.5), "paint:accent", Vector3(-10, 0, 0), 0.02)
	TideProps.box(a, sh, sbs, Vector3(0, 1.1, -0.55), Vector3(2.3, 1.6, 0.05), "paint:main", Vector3.ZERO, 0.015)
	TideProps.box(a, sh, sbs, Vector3(0, 0.45, -0.2), Vector3(2.0, 0.07, 0.42), "wood:" + TideProps.TIMBER, Vector3.ZERO, 0.02)
	for cx: float in [-0.8, 0.8]:
		TideProps.box(a, sh, sbs, Vector3(cx, 0.22, -0.2), Vector3(0.07, 0.42, 0.36), "steel", Vector3.ZERO, 0.015)
	TideProps.box(grn, sh, sbs, Vector3(0, 2.02, 0.1), Vector3(1.6, 0.04, 0.08), "trim:warm", Vector3.ZERO, 0.01)
	grn.lights.append({"pos": sh + Vector3(0, 1.9, 0), "color": KitMat.GLOW["warm"], "range": 6.0, "energy": 1.0})
	grn.lights.append({"pos": o + bs * Vector3(0, by + 1.4, 1.5), "color": KitMat.GLOW["warm"], "range": 10.0, "energy": 1.1})
	# Ruin: the barrier arm's broken end on the deck, flaked panels on the car deck.
	for k: int in 5:
		TideProps.box(ruin, o, bs, Vector3(-2.4 + k * 1.2, dk + 0.1, -7.0 + k * 2.6), Vector3(1.2, 0.04, 0.7), "paint:#8a8f92" if k % 2 else "paint:accent", Vector3(4, k * 37.0, 3), 0.015)
	KitProps.debris(ruin, Transform3D(bs, o + bs * Vector3(0, dk + 0.06, 4.0)), 2.6, 10)
	_flush(site, a, "always", "Ferry")
	_flush(site, ruin, "ruin", "FerryRuin", false)
	_flush(site, grn, "green", "FerryGreen", false)
	_flush(site, fut, "future", "FerryFuture", false)


## Sunk Pier: the cannery's pier runs off the sandbar and slides into the sea beside the wreck:
## sound bays, then bents that lean and drop, then bare piles. The cannery shed stands at its
## root with a boiler, a stack of can crates and net racks.
static func _pier(site: TideSite) -> void:
	var a := _b(site, "always", 61)
	var ruin := _b(site, "ruin", 62)
	var grn := _b(site, "green", 63)
	var fut := _b(site, "future", 64)
	var rng := _rng(site, 8)
	var timber: String = "wood:" + TideProps.TIMBER
	var timber2: String = "wood:" + TideProps.TIMBER2
	# Off the bar's dry crown and north along the wreck's port side, well clear of the yard.
	var p0 := Vector3(-25.5, 0, 13.5)
	var dirv := Vector3(0.25, 0, -0.97).normalized()
	var side := Vector3(-dirv.z, 0, dirv.x)
	var bays: int = 10
	var bay: float = 3.0
	var wd: float = 4.2
	var dk: float = 1.7
	for k: int in bays + 1:
		var sink: float = smoothstep(4.0, 10.0, float(k))  # 0 sound .. 1 gone under
		var c: Vector3 = p0 + dirv * (k * bay)
		var y: float = dk - sink * 2.3
		var roll: float = sink * 0.32
		var lean := Basis(dirv, roll) * Basis(side, -sink * 0.16)
		for sd: float in [-1.0, 1.0]:
			var ft: Vector3 = c + side * (sd * wd * 0.5) + Vector3(0, -2.4, 0)
			var hd: Vector3 = ft + lean * Vector3(0, y + 2.4 + (0.9 if k % 3 == 0 or sink > 0.6 else 0.0), 0)
			a.rod(timber2, ft, hd, 0.17, 8)
			a.add("steel", KitMesh.bevel_cylinder(0.2, 0.08, 0.02, 8), Transform3D(lean, hd))
		if sink < 0.95:
			var bc: Vector3 = c + lean * Vector3(0, y - 0.32, 0)
			a.box(timber2, Vector3(wd + 0.7, 0.3, 0.28), Transform3D(lean * Basis(Vector3.UP, atan2(dirv.x, dirv.z)), bc), 0.04)
			a.rod(timber2, c + side * (-wd * 0.5) + Vector3(0, -0.6, 0), c + side * (wd * 0.5) + lean * Vector3(0, y - 0.5, 0), 0.06, 6)
		if k < bays:
			var s1: float = smoothstep(4.0, 10.0, float(k) + 0.5)
			if s1 > 0.82:
				continue  # only piles left
			var mid: Vector3 = p0 + dirv * ((k + 0.5) * bay)
			var dkb := Basis(dirv, s1 * 0.32) * Basis(side, -s1 * 0.16 + (s1 * 0.25 if s1 > 0.0 else 0.0)) * Basis(Vector3.UP, atan2(dirv.x, dirv.z))
			var top: Vector3 = mid + Vector3(0, dk - s1 * 2.3, 0)
			var z: float = -bay * 0.5 + 0.2
			var i: int = 0
			while z < bay * 0.5 - 0.1:
				i += 1
				if s1 > 0.05 and rng.randf() < s1 * 0.75:
					z += 0.42
					continue  # boards gone
				a.box(timber if i % 3 else timber2, Vector3(wd - 0.1 - rng.randf_range(0.0, 0.12), 0.09, 0.38), Transform3D(dkb * Basis(Vector3.UP, rng.randf_range(-0.012, 0.012)), top + dkb * Vector3(0, -0.05, z + 0.19)), 0.02)
				z += 0.42
			for sd: float in [-1.0, 1.0]:
				a.box(timber2, Vector3(0.2, 0.24, bay + 0.1), Transform3D(dkb, top + dkb * Vector3(sd * (wd * 0.5 - 0.5), -0.22, 0)), 0.03)
			if s1 < 0.3:
				TideProps.solid_box(site._groups["always"], mid, Basis(Vector3.UP, atan2(dirv.x, dirv.z)), Vector3(0, dk * 0.5 - 0.4, 0), Vector3(wd, dk + 0.8, bay))
				if k % 2 == 0:
					for sd: float in [-1.0, 1.0]:
						KitProps.railing(a, Transform3D.IDENTITY, top + dkb * Vector3(sd * (wd * 0.5 - 0.1), 0, -bay * 0.5), top + dkb * Vector3(sd * (wd * 0.5 - 0.1), 0, bay * 0.5), 1.0, timber2, a.state)
		site._decks.append(Vector3(c.x, c.z, 3.4))
	# Lamp posts on the sound bays, bunting of net floats when restored.
	for k: int in [1, 3]:
		var lp: Vector3 = p0 + dirv * (k * bay) + side * (wd * 0.5 - 0.3) + Vector3(0, dk, 0)
		KitProps.lamp_post(a, Transform3D(Basis(), lp), 3.4, a.state, "warm")
		grn.add("trim:warm", KitMesh.bevel_cylinder(0.1, 0.16, 0.02, 8), Transform3D(Basis(), lp + Vector3(0, 3.22, 0.3)))
		grn.lights.append({"pos": lp + Vector3(0, 3.2, 0), "color": KitMat.GLOW["warm"], "range": 8.0, "energy": 1.2})
	# The cannery shed at the pier's root, on short piles over the bar: long, low, faded red, with
	# a loading door on the pier side, a boiler and its flue against the back wall.
	var sc: Vector3 = p0 - dirv * 5.2 + side * 0.6
	var syaw: float = atan2(dirv.x, dirv.z) + PI * 0.5
	var sb := Basis(Vector3.UP, syaw)
	TideProps.box(a, sc, sb, Vector3(0, dk - 0.16, 0), Vector3(11.4, 0.3, 7.4), timber2, Vector3.ZERO, 0.05)
	for px: float in [-5.0, -1.7, 1.7, 5.0]:
		for pz: float in [-3.2, 3.2]:
			TideProps.pipe(a, sc, sb, Vector3(px, -1.6, pz), Vector3(px, dk - 0.3, pz), 0.16, timber2, 8)
	TideProps.shack(site, a, grn, fut, sc + Vector3(0, dk, 0), syaw, Vector3(9.6, 3.4, 5.4), "teal", "cream")
	TideProps.solid_box(site._groups["always"], sc, sb, Vector3(0, dk * 0.5 + 1.0, 0), Vector3(11.4, dk + 3.6, 7.4))
	site._decks.append(Vector3(sc.x, sc.z, 7.5))
	KitProps.tank(a, Transform3D(sb, sc + sb * Vector3(-3.2, dk, -3.25)), 0.8, 2.6, "paint:#6d7f86", a.state)
	TideProps.pipe(a, sc, sb, Vector3(-3.2, dk + 2.6, -3.25), Vector3(-3.2, dk + 6.0, -3.25), 0.2, "dark_steel", 10)
	for k: int in 3:
		KitProps.crate_stack(a, Transform3D(sb * Basis(Vector3.UP, k * 0.5), sc + sb * Vector3(3.6 - k * 1.5, dk, 3.2)), 3 + k % 2, a.state)
	# Net racks on the first bay (nets hung to dry when restored, torn when ruined).
	var rk: Vector3 = p0 + dirv * 4.5 - side * (wd * 0.5 - 0.5) + Vector3(0, dk, 0)
	for e: float in [-1.6, 1.6]:
		a.rod(timber2, rk + dirv * e, rk + dirv * e + Vector3(0, 2.0, 0), 0.06, 6)
	a.rod(timber2, rk - dirv * 1.8 + Vector3(0, 1.95, 0), rk + dirv * 1.8 + Vector3(0, 1.95, 0), 0.045, 6)
	grn.box("paint:#a08a60", Vector3(0.04, 1.4, 3.0), Transform3D(Basis(Vector3.UP, atan2(dirv.x, dirv.z)), rk + Vector3(0, 1.2, 0)), 0.01)
	ruin.box("paint:#6f6753", Vector3(0.04, 0.8, 1.5), Transform3D(Basis(Vector3.UP, atan2(dirv.x, dirv.z)) * Basis(Vector3.FORWARD, 0.4), rk + dirv * 0.7 + Vector3(0, 1.4, 0)), 0.01)
	# Ruin: loose boards and tins on the leaning bays. Future: a light line along the sound deck.
	for k: int in 6:
		var lp2: Vector3 = p0 + dirv * (rng.randf_range(3.0, 6.0) * bay) + side * rng.randf_range(-1.6, 1.6)
		ruin.box(timber, Vector3(0.38, 0.08, rng.randf_range(1.4, 2.6)), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))), lp2 + Vector3(0, TidewellEnv.SEA_Y + 0.02, 0)), 0.02)
	KitProps.debris(ruin, Transform3D(Basis(), p0 + dirv * 6.0 + Vector3(0, dk, 0)), 1.8, 8)
	for sd: float in [-1.0, 1.0]:
		fut.box("trim:cool", Vector3(0.03, 0.03, bay * 4.0), Transform3D(Basis(Vector3.UP, atan2(dirv.x, dirv.z)), p0 + dirv * (bay * 2.0) + side * (sd * (wd * 0.5 - 0.02)) + Vector3(0, dk - 0.12, 0)), 0.005)
	_flush(site, a, "always", "SunkPier")
	_flush(site, ruin, "ruin", "SunkPierRuin", false)
	_flush(site, grn, "green", "SunkPierGreen", false)
	_flush(site, fut, "future", "SunkPierFuture", false)


## Far Rig: the last rig on the charts wears oxide red and bone white (prepare), flies a wind sock
## and stands inside a ring of cardinal marks, with a weather mast on a tripod of its own and a
## supply boat on a long line.
static func _far_rig(site: TideSite) -> void:
	var a := _b(site, "always", 71)
	var ruin := _b(site, "ruin", 72)
	var grn := _b(site, "green", 73)
	var fut := _b(site, "future", 74)
	var sea: float = TidewellEnv.SEA_Y
	# Cardinal marks: black and yellow pillar buoys with double-cone topmarks, one per quarter.
	for k: int in 4:
		var ang: float = PI * 0.25 + k * PI * 0.5
		var p := Vector3(cos(ang) * 35.0, sea - 0.4, sin(ang) * 35.0)
		var t := Transform3D(Basis(Vector3.UP, k * 1.1) * Basis(Vector3.FORWARD, 0.06 - k * 0.03), p)
		a.add("paint:#22262a" if k % 2 else "paint:#e8c531", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.9, -0.3, 1), Vector3(1.05, 0.4, 1), Vector3(0.7, 0.8, 1), Vector3(0.34, 1.0, 1), Vector3(0.3, 2.3, 1), Vector3(0, 2.3, 0)]), 14), t)
		a.add("paint:#e8c531" if k % 2 else "paint:#22262a", KitMesh.lathe(PackedVector3Array([Vector3(0, 2.3, 0), Vector3(0.3, 2.3, 1), Vector3(0.26, 3.9, 1), Vector3(0, 3.9, 0)]), 14), t)
		a.rod("paint:#22262a", t * Vector3(0, 3.8, 0), t * Vector3(0, 5.0, 0), 0.05, 6)  # the staff its topmarks sit on
		for j: int in 2:
			var up: bool = [[true, true], [false, true], [false, false], [true, false]][k][j]
			a.add("paint:#22262a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.36, 0, 1), Vector3(0, 0.5, 1)]) if up else PackedVector3Array([Vector3(0, 0, 0), Vector3(0.36, 0.5, 1), Vector3(0, 0.5, 0)]), 10), t * Transform3D(Basis(), Vector3(0, 4.0 + j * 0.6, 0)))
		grn.add("trim:warm", KitMesh.bevel_cylinder(0.11, 0.14, 0.02, 8), t * Transform3D(Basis(), Vector3(0, 3.86, 0)))
		fut.add("trim:cool", KitMesh.bevel_cylinder(0.34, 0.03, 0.01, 12), t * Transform3D(Basis(), Vector3(0, 2.32, 0)))
		TideProps.solid_cyl(site._groups["always"], p, Basis(), Vector3(0, -0.6, 0), Vector3(0, 1.6, 0), 1.1)
		site._decks.append(Vector3(p.x, p.z, 1.8))
	# The weather mast: a tripod jacket out of the water, a deck, a lattice mast with cups, a vane
	# and a wind sock, a red light at the top once it has power.
	var mo := Vector3(-27.0, 0, 20.0)
	var mb := Basis(Vector3.UP, 0.5)
	for k: int in 3:
		var ang2: float = TAU * k / 3.0
		TideProps.pipe(a, mo, mb, Vector3(cos(ang2) * 3.2, -2.4, sin(ang2) * 3.2), Vector3(cos(ang2) * 1.5, 2.6, sin(ang2) * 1.5), 0.22, "paint:#ddd6c6", 10)
		var a3: float = TAU * (k + 1) / 3.0
		TideProps.pipe(a, mo, mb, Vector3(cos(ang2) * 2.5, 0.4, sin(ang2) * 2.5), Vector3(cos(a3) * 1.7, 2.2, sin(a3) * 1.7), 0.09, "paint:#ddd6c6", 6)
	TideProps.box(a, mo, mb, Vector3(0, 2.75, 0), Vector3(4.2, 0.22, 4.2), "paint:#7c342b", Vector3.ZERO, 0.06)
	TideProps.rail(a, mo, mb, [Vector3(-2.0, 2.86, -2.0), Vector3(2.0, 2.86, -2.0), Vector3(2.0, 2.86, 2.0), Vector3(-2.0, 2.86, 2.0), Vector3(-2.0, 2.86, -0.8)] as Array[Vector3], 1.0, "paint:#ddd6c6")
	TideProps.tower(a, mo, mb, Vector3.ZERO, 2.86, 15.5, 0.75, 0.3, 3, "paint:#ddd6c6", 0.07, 2.1)
	TideProps.box(a, mo, mb, Vector3(1.1, 3.5, -1.1), Vector3(0.9, 1.2, 0.7), "paint:#ddd6c6", Vector3.ZERO, 0.06)
	KitProps.solar_panel(a, Transform3D(mb * Basis(Vector3.UP, 0.8), mo + mb * Vector3(-1.1, 2.86, 1.0)), Vector2(1.6, 1.0), a.state, 0.9)
	TideProps.pipe(a, mo, mb, Vector3(-1.4, 13.2, 0), Vector3(1.4, 13.2, 0), 0.03, "steel", 5)
	for sd: float in [-1.0, 1.0]:
		a.add("steel", KitMesh.pebble(2), Transform3D(mb.scaled(Vector3(0.16, 0.16, 0.16)), mo + mb * Vector3(sd * 1.4, 13.2, 0)))
	TideProps.pipe(a, mo, mb, Vector3(0, 15.5, 0), Vector3(0, 16.6, 0), 0.03, "steel", 5)
	TideProps.box(a, mo, mb, Vector3(0, 16.2, 0.35), Vector3(0.03, 0.3, 0.7), "paint:#7c342b", Vector3.ZERO, 0.008)
	# Wind sock: a hooped cone of striped cloth, limp and torn when ruined.
	var wk := Vector3(0.0, 11.0, 1.1)
	TideProps.pipe(a, mo, mb, Vector3(0, 11.0, 0.2), wk, 0.03, "steel", 5)
	for j: int in 4:
		var r0: float = 0.34 - j * 0.06
		var sock := PackedVector3Array([Vector3(0, 0, 0), Vector3(r0, 0, 1), Vector3(r0 - 0.06, 0.6, 1), Vector3(0, 0.6, 0)])
		grn.add("paint:#e06a2c" if j % 2 == 0 else "paint:white", KitMesh.lathe(sock, 10), Transform3D(mb * Basis(Vector3.RIGHT, PI * 0.5 - 0.12), mo + mb * (wk + Vector3(0, -0.02 - j * 0.07, 0.02 + j * 0.59))))
	ruin.add("paint:#9a6a4c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0, 1), Vector3(0.12, 1.3, 1), Vector3(0, 1.3, 0)]), 8), Transform3D(mb * Basis(Vector3.RIGHT, PI - 0.2), mo + mb * wk))
	grn.add("trim:red", KitMesh.bevel_cylinder(0.12, 0.2, 0.03, 10), Transform3D(Basis(), mo + mb * Vector3(0, 15.5, 0)))
	fut.add("trim:cool", KitMesh.bevel_cylinder(0.09, 1.0, 0.02, 8), Transform3D(Basis(), mo + mb * Vector3(0, 15.5, 0)))
	grn.lights.append({"pos": mo + Vector3(0, 4.6, 0), "color": KitMat.GLOW["warm"], "range": 7.0, "energy": 0.9})
	for k: int in 3:
		var ang3: float = TAU * k / 3.0
		TideProps.solid_cyl(site._groups["always"], mo, mb, Vector3(cos(ang3) * 2.6, -1.0, sin(ang3) * 2.6), Vector3(cos(ang3) * 1.8, 2.6, sin(ang3) * 1.8), 0.5)
	site._decks.append(Vector3(mo.x, mo.z, 4.6))
	# The supply boat on a long line from the east leg.
	var bo := Vector3(29.0, sea - 0.75, 8.0)
	var bb := Basis(Vector3.UP, -0.5) * Basis(Vector3.FORWARD, 0.05)
	var hull: ArrayMesh = TideProps.hull_mesh(10.5, 3.6, 1.7, 0.75, 3.2, 0.35)
	TideProps.add_mesh(a, "paint:#ddd6c6", hull, Transform3D(bb, bo), 0)
	TideProps.add_mesh(a, "paint:#7c342b", hull, Transform3D(bb, bo), 1)
	TideProps.box(a, bo, bb, Vector3(0, 1.72, -0.3), Vector3(3.0, 0.08, 8.6), "wood:" + TideProps.TIMBER, Vector3.ZERO, 0.02)
	TideProps.box(a, bo, bb, Vector3(0, 2.6, -2.6), Vector3(2.3, 1.8, 2.4), "paint:#ddd6c6", Vector3.ZERO, 0.1)
	TideProps.box(a, bo, bb, Vector3(0, 2.95, -2.6), Vector3(2.36, 0.6, 2.46), "glass", Vector3.ZERO, 0.04)
	TideProps.box(grn, bo, bb, Vector3(0, 2.95, -2.6), Vector3(2.4, 0.36, 2.5), "trim:warm", Vector3.ZERO, 0.04)
	TideProps.box(a, bo, bb, Vector3(0, 3.56, -2.6), Vector3(2.6, 0.1, 2.8), "paint:#7c342b", Vector3.ZERO, 0.04)
	for k: int in 3:
		KitProps.crate(a, Transform3D(bb * Basis(Vector3.UP, k * 0.4), bo + bb * Vector3(-0.5 + k * 0.6, 1.76, 1.2 + k * 0.9)), Vector3(0.9, 0.7, 0.9), "paint:#6d7f86")
	a.rod("paint:#8a7752", bo + bb * Vector3(0, 1.9, 4.9), Vector3(13.5, 4.0, -1.5), 0.03, 5)
	TideProps.solid_box(site._groups["always"], bo, bb, Vector3(0, 1.6, 0), Vector3(3.6, 3.4, 10.5))
	site._decks.append(Vector3(bo.x, bo.z, 5.6))
	# Ruin: a torn tarpaulin over the boat's crates.
	ruin.box("paint:#59626a", Vector3(2.4, 0.05, 3.2), Transform3D(bb * Basis.from_euler(Vector3(0.1, 0.2, -0.12)), bo + bb * Vector3(0, 2.5, 2.0)), 0.02)
	_flush(site, a, "always", "FarRig")
	_flush(site, ruin, "ruin", "FarRigRuin", false)
	_flush(site, grn, "green", "FarRigGreen", false)
	_flush(site, fut, "future", "FarRigFuture", false)


## Kelp Shallows: a kelp farm where the beds were dredged away. Longlines on rows of small floats;
## snapped and bare when ruined (grey holdfast stumps under them), hung with kelp when restored,
## its blades streaming on the surface. Two drying rafts with racks.
static func _kelp(site: TideSite) -> void:
	var a := _b(site, "always", 81)
	var ruin := _b(site, "ruin", 82)
	var grn := _b(site, "green", 83)
	var fut := _b(site, "future", 84)
	var rng := _rng(site, 9)
	var sea: float = TidewellEnv.SEA_Y
	var kelp: Array[String] = ["paint:#6b6a2a", "paint:#7d7226", "paint:#55602a", "paint:#8c7a2e"]
	var flt := PackedVector3Array([Vector3(0, -0.22, 0), Vector3(0.2, -0.16, 1), Vector3(0.27, 0.0, 1), Vector3(0.2, 0.16, 1), Vector3(0, 0.22, 0)])
	var rows: Array = [[Vector3(-34, 0, -17), Vector3(-14, 0, -27)], [Vector3(-36, 0, -8), Vector3(-15, 0, -18)], [Vector3(-36, 0, 2), Vector3(-16, 0, -6)],
		[Vector3(15, 0, 4), Vector3(36, 0, -4)], [Vector3(16, 0, -6), Vector3(36, 0, -14)], [Vector3(-30, 0, 16), Vector3(-13, 0, 24)], [Vector3(-27, 0, 25), Vector3(-9, 0, 33)]]
	for ri: int in rows.size():
		var p0: Vector3 = rows[ri][0]
		var p1: Vector3 = rows[ri][1]
		var n: int = int(p0.distance_to(p1) / 2.6)
		var along: Vector3 = (p1 - p0).normalized()
		var across := Vector3(-along.z, 0, along.x)
		var cut: int = 2 + ri % 3  # where the line parted
		for k: int in n + 1:
			var p: Vector3 = p0.lerp(p1, float(k) / n) + across * sin(k * 0.9 + ri) * 0.25
			p.y = sea
			var end: bool = k == 0 or k == n
			a.add("paint:#e06a2c" if end else ("paint:#d9d4c4" if (k + ri) % 4 else "paint:#2f6f73"), KitMesh.lathe(flt, 10), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3.ONE * (1.7 if end else 1.0)), p + Vector3(0, 0.05, 0)))
			if end:
				a.rod("steel", p + Vector3(0, 0.3, 0), p + Vector3(0, 1.5, 0), 0.025, 5)
				grn.add("trim:warm", KitMesh.bevel_cylinder(0.06, 0.1, 0.015, 8), Transform3D(Basis(), p + Vector3(0, 1.5, 0)))
				fut.add("trim:cool", KitMesh.bevel_cylinder(0.3, 0.025, 0.008, 12), Transform3D(Basis(), p + Vector3(0, 0.36, 0)))
			if k < n:
				var q: Vector3 = p0.lerp(p1, float(k + 1) / n) + across * sin((k + 1) * 0.9 + ri) * 0.25
				q.y = sea
				KitProps.cable(grn, Transform3D.IDENTITY, p + Vector3(0, 0.1, 0), q + Vector3(0, 0.1, 0), 0.12, 0.022)
				if k != cut and k != cut + 3:
					KitProps.cable(ruin, Transform3D.IDENTITY, p + Vector3(0, 0.1, 0), q + Vector3(0, 0.06, 0), 0.2, 0.022)
				else:
					ruin.rod("paint:#8a7752", p + Vector3(0, 0.1, 0), p + along * 1.1 + Vector3(0, -0.5, 0), 0.022, 5)
				# Restored: kelp hangs from the line and its blades lie along the surface with the drift.
				for j: int in 3:
					var hp: Vector3 = p.lerp(q, (j + 0.5) / 3.0)
					var drift: Vector3 = (Vector3(0.8, 0, 0.6) + across * rng.randf_range(-0.3, 0.3)).normalized()
					var bl: float = rng.randf_range(1.6, 3.0)
					var col: String = kelp[(k + j + ri) % kelp.size()]
					grn.box(col, Vector3(0.3, 0.02, bl), Transform3D(Basis.looking_at(drift, Vector3.UP) * Basis(Vector3.BACK, rng.randf_range(-0.15, 0.15)), hp + drift * bl * 0.5 + Vector3(0, 0.035, 0)), 0.008)
					grn.box(col, Vector3(0.24, 0.02, bl * 0.7), Transform3D(Basis.looking_at(drift.rotated(Vector3.UP, 0.35), Vector3.UP), hp + drift.rotated(Vector3.UP, 0.35) * bl * 0.35 + Vector3(0, 0.03, 0)), 0.008)
					grn.add("paint:#8c7a2e", KitMesh.pebble(j), Transform3D(Basis().scaled(Vector3(0.1, 0.07, 0.1)), hp + drift * 0.15 + Vector3(0, 0.05, 0)))
					grn.rod(col, hp + Vector3(0, 0.06, 0), hp + Vector3(0.05, -1.2, 0.05), 0.05, 5)
		# Ruined: what the dredge left under the line, grey stumps awash.
		for k: int in 4:
			var sp: Vector3 = p0.lerp(p1, rng.randf()) + across * rng.randf_range(-1.6, 1.6)
			ruin.add("paint:#7b776a", KitMesh.pebble(k), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.5, 0.22, 0.4)), Vector3(sp.x, sea - 0.02, sp.z)))
			ruin.rod("paint:#5f5a47", Vector3(sp.x, sea - 0.1, sp.z), Vector3(sp.x + 0.1, sea + 0.3, sp.z), 0.04, 5)
	# Drying rafts: a pontoon deck with an A-frame rack; kelp hung in rows when restored.
	for k: int in 2:
		var gp: Vector3 = [Vector3(25.0, sea, -25.0), Vector3(-22.0, sea, 7.5)][k]
		var t := Transform3D(Basis(Vector3.UP, 0.5 + k * 1.9), gp)
		site._decks.append(Vector3(gp.x, gp.z, 3.8))
		for sd: float in [-1.0, 1.0]:
			a.add("paint:#2f6f73", KitMesh.bevel_cylinder(0.42, 5.0, 0.1, 14), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-2.5, 0.05, sd * 1.3)))
		a.box("wood:" + TideProps.TIMBER, Vector3(5.4, 0.14, 3.4), t * KitMesh.xf(Vector3(0, 0.5, 0)), 0.04)
		for ex: float in [-2.2, 2.2]:
			for sd: float in [-1.0, 1.0]:
				a.rod("wood:" + TideProps.TIMBER2, t * Vector3(ex, 0.55, sd * 1.2), t * Vector3(ex, 2.5, 0), 0.06, 6)
		for hy: float in [2.5, 1.7]:
			var half: float = 0.0 if hy > 2.0 else 0.5
			for sd: float in ([0.0] if half == 0.0 else [-1.0, 1.0]):
				a.rod("wood:" + TideProps.TIMBER2, t * Vector3(-2.4, hy, sd * half), t * Vector3(2.4, hy, sd * half), 0.04, 6)
				for j: int in 9:
					var ln: float = rng.randf_range(0.7, 1.1)
					grn.box(kelp[j % kelp.size()], Vector3(0.34, ln, 0.025), t * KitMesh.xf(Vector3(-2.0 + j * 0.5, hy - ln * 0.5 - 0.03, sd * half), Vector3(rng.randf_range(-6, 6), rng.randf_range(-20, 20), 0)), 0.01)
		ruin.box("paint:#6f6753", Vector3(1.6, 0.05, 1.1), t * KitMesh.xf(Vector3(0.6, 0.6, 0.3), Vector3(0, 30, 0)), 0.02)
		KitProps.crate_stack(a, t * KitMesh.xf(Vector3(-1.7, 0.57, 1.0)), 2, a.state)
	grn.lights.append({"pos": Vector3(25.0, sea + 2.2, -25.0), "color": KitMat.GLOW["warm"], "range": 7.0, "energy": 0.9})
	_flush(site, a, "always", "KelpFarm", false)
	_flush(site, ruin, "ruin", "KelpFarmRuin", false)
	_flush(site, grn, "green", "KelpFarmGreen", false)
	_flush(site, fut, "future", "KelpFarmFuture", false)


## Tern Rocks: bare skerries among a few marks. Dark wet rock with pale tops and ledges; nets and
## wrack on them when ruined, cushions of thrift and driftwood nests with eggs when restored.
const SKERRIES: Array = [[-25.0, 4.0, 7.5, 4.6], [23.0, -6.0, 5.5, 3.4], [-19.0, -19.0, 4.5, 2.6], [27.0, 15.0, 6.5, 3.8], [-33.0, -12.0, 4.0, 2.0], [-12.0, 20.0, 3.6, 1.8], [14.0, 8.5, 3.0, 1.5]]


static func _rocks(site: TideSite) -> void:
	var rng := _rng(site, 10)
	var nat := PropBatch.Batch.new()
	var nat_r := PropBatch.Batch.new()
	var nat_g := PropBatch.Batch.new()
	var a := _b(site, "always", 91)
	var grn := _b(site, "green", 93)
	var fut := _b(site, "future", 94)
	var ruin := _b(site, "ruin", 92)
	var rock: StandardMaterial3D = site._mat("skerry")
	var wet: StandardMaterial3D = site._mat("skerry_wet")
	var pale: StandardMaterial3D = site._mat("skerry_pale")
	var sea: float = TidewellEnv.SEA_Y
	for si: int in SKERRIES.size():
		var sk: Array = SKERRIES[si]
		var c := Vector3(float(sk[0]), sea, float(sk[1]))
		var r: float = sk[2]
		var h: float = sk[3]
		site._decks.append(Vector3(c.x, c.z, r * 1.25))
		TideProps.solid_cyl(site._groups["always"], c, Basis(), Vector3(0, -1.0, 0), Vector3(0, h * 0.8, 0), r * 0.86)
		# The stone is wider and higher than that body: the camera keeps clear of all of it.
		var mass := Node3D.new()
		mass.name = "SkerryView%d" % si
		mass.position = c
		site._groups["always"].add_child(mass)
		YardArt.view_wall(mass, Vector3(r * 1.7, h * 1.2, r * 1.55), Vector3(0, h * 0.6, 0))
		# A wet skirt at the waterline, the main stack, two shoulders, a pale cap.
		nat.add(site._lumpy(si % 5, 0.3, 1.8), TidewellEnv._lxf(c + Vector3(0, -0.25, 0), Vector3(0, si * 70.0, 0), Vector3(r * 1.12, 0.75, r * 0.98)), wet)
		nat.add(site._lumpy((si + 1) % 5, 0.42, 1.7), TidewellEnv._lxf(c + Vector3(0, h * 0.34, 0), Vector3(4, si * 40.0, -3), Vector3(r * 0.82, h * 0.72, r * 0.74)), rock)
		for j: int in 2:
			var ang: float = si * 1.7 + j * 2.6
			var sp: Vector3 = c + Vector3(cos(ang) * r * 0.55, h * 0.16, sin(ang) * r * 0.5)
			nat.add(site._lumpy((si + j + 2) % 5, 0.4, 2.0), TidewellEnv._lxf(sp, Vector3(rng.randf_range(-8, 8), rng.randf() * 360.0, 0), Vector3(r * 0.5, h * 0.42, r * 0.46)), rock)
		nat.add(site._lumpy((si + 3) % 5, 0.3, 2.4), TidewellEnv._lxf(c + Vector3(0, h * 0.94, 0), Vector3(0, si * 55.0, 0), Vector3(r * 0.46, h * 0.16, r * 0.4)), pale)
		if h < 2.4:
			continue
		# Ledges: nests (a ring of driftwood twigs, two or three pale eggs) and thrift when restored;
		# wrack and a snagged net float when ruined.
		for j: int in 3:
			var ang2: float = si * 0.9 + j * 2.1
			var lp: Vector3 = c + Vector3(cos(ang2) * r * 0.3, h * 1.05, sin(ang2) * r * 0.26)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.13
			ring.outer_radius = 0.26
			ring.rings = 10
			ring.ring_segments = 6
			nat_g.add(ring, Transform3D(Basis(Vector3.UP, j * 1.0), lp + Vector3(0, 0.05, 0)), site._mat("driftwood"))
			for e: int in 2 + j % 2:
				grn.add("paint:#e9e4d4", KitMesh.pebble(e), Transform3D(Basis(Vector3.UP, e * 2.0).scaled(Vector3(0.055, 0.045, 0.07)), lp + Vector3(cos(e * 2.2) * 0.06, 0.09, sin(e * 2.2) * 0.06)))
			var tp: Vector3 = lp + Vector3(cos(ang2 + 1.2) * 0.5, -0.06, sin(ang2 + 1.2) * 0.5)
			nat_g.add(site._crown(j), TidewellEnv._lxf(tp, Vector3(0, j * 80.0, 0), Vector3(0.5, 0.2, 0.44)), site._mat("crown"))
			grn.add("paint:#d98aa6", KitMesh.pebble(j), Transform3D(Basis().scaled(Vector3(0.3, 0.05, 0.26)), tp + Vector3(0, 0.2, 0)))
			nat_r.add(site._lumpy(j, 0.5, 3.0), TidewellEnv._lxf(lp + Vector3(0.3, -0.05, 0.2), Vector3(0, j * 50.0, 0), Vector3(0.6, 0.1, 0.5)), site._mat("wrack"))
		ruin.add("paint:#e06a2c", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0.22, -0.1, 1), Vector3(0.22, 0.1, 1), Vector3(0, 0.2, 0)]), 8), Transform3D(Basis(Vector3.RIGHT, 0.6), c + Vector3(r * 0.5, h * 0.5, r * 0.3)))
		# A marker pole on the two tallest: a slim iron post with a lattice top, lit when restored.
		if h > 3.6:
			var mp: Vector3 = c + Vector3(-r * 0.12, h * 1.0, r * 0.1)
			a.rod("paint:#3c4650", mp + Vector3(0, -0.4, 0), mp + Vector3(0, 2.6, 0), 0.07, 8)
			a.box("paint:#3c4650", Vector3(0.5, 0.5, 0.5), Transform3D(Basis.from_euler(Vector3(0.62, 0.78, 0)), mp + Vector3(0, 2.9, 0)), 0.03)
			grn.add("trim:warm", KitMesh.bevel_cylinder(0.08, 0.14, 0.02, 8), Transform3D(Basis(), mp + Vector3(0, 2.52, 0)))
			fut.add("trim:cool", KitMesh.bevel_cylinder(0.05, 0.9, 0.01, 6), Transform3D(Basis(), mp + Vector3(0, 1.4, 0)))
			grn.lights.append({"pos": mp + Vector3(0, 2.4, 0), "color": KitMat.GLOW["warm"], "range": 7.0, "energy": 0.9})
	nat.flush(site._groups["always"])
	nat_r.flush(site._groups["ruin"])
	nat_g.flush(site._groups["green"])
	_flush(site, a, "always", "TernRocks", false)
	_flush(site, ruin, "ruin", "TernRocksRuin", false)
	_flush(site, grn, "green", "TernRocksGreen", false)
	_flush(site, fut, "future", "TernRocksFuture", false)


## Whether a buoy of the buoy field's 5 x 4 grid stays at Tern Rocks (the rest make room for rock).
static func keeps_buoy(site: TideSite, i: int, j: int, p: Vector3) -> bool:
	if site.variant != "rocks":
		return true
	if (i + j) % 2 == 1:
		return false
	for sk: Array in SKERRIES:
		if Vector2(p.x - float(sk[0]), p.z - float(sk[1])).length() < float(sk[2]) * 1.3 + 1.6:
			return false
	return true
