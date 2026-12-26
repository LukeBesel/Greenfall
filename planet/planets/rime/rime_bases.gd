class_name RimeBases
extends RefCounted
## [rime-bases] Rime's own hub bases, built into a RimeHubSite (rime_site.gd) with its pieces
## (_cabin, _tank, _dome, _mast, _snowcat) and the TideProps / KitProps kit, batched per group:
##   always  the structures (kit wear follows restoration)
##   ruin    drifted junk, toppled bits, frozen-over things
##   green   restored: lit windows, lanterns, string lights, steam, green under glass
##   future  white cladding and thin light trims
## Every base is the same yard in the middle (anchors(): rocket pad north, bench + locker west,
## depot + bot bay east, the way in south; kept clear and flat) with its own feature round it,
## flattened ground under each structure (RimeHubSite._flat).
## opts.hub.variant 1 mirrors the yard, mirrors and turns the feature ring 32 degrees, and swaps
## paints and props, so a prefab used twice reads as two places.
##   hub_springs     Thaw Springs: bathhouse, boardwalk, pools (frozen, then steaming), spring tank
##   hub_derrick     Derrick Nine: a tall core-drill derrick frozen in, pipe racks, fuel sledges
##   hub_lake        Lantern Lake: ice-fishing huts on a cracked frozen lake, lantern strings, tower
##   hub_melt        Melt Works: melt tanks, pipes on trestles, a stack, fuel drums
##   hub_borehole    The Borehole: headframe over the shaft, winder house; mist, then warm glow
##   hub_glasshouse  Glasshouse Ridge: spring-warmed domes and a long glasshouse; first green
##   hub_depot       Snowcat Depot: a three-bay vehicle shed, snowcats, a fuel pump, ploughs
##   hub_relay       Relay Ridge: a big dish, a lattice mast, equipment hut, cable drums

const IDS: PackedStringArray = ["hub_springs", "hub_derrick", "hub_lake", "hub_melt", "hub_borehole", "hub_glasshouse", "hub_depot", "hub_relay",
	"hub_coldstore", "hub_mess", "hub_halt", "hub_shaft", "hub_ferry", "hub_weather", "hub_bend"]
## The seven bases that used to repeat a prefab have a place of their own (rime_more_bases.gd).
## Until data/planets.json names the new prefab, the hub's id picks it: {hub id: [old prefab, new]}.
const BY_HUB: Dictionary = {
	"cold_store": ["hub_melt", "hub_coldstore"],
	"mess_hall": ["hub_springs", "hub_mess"],
	"ice_road": ["hub_depot", "hub_halt"],
	"north_shaft": ["hub_borehole", "hub_shaft"],
	"ferry_cut": ["hub_lake", "hub_ferry"],
	"weather_hut": ["hub_relay", "hub_weather"],
	"pipe_bend": ["hub_derrick", "hub_bend"],
}
const MORE_PATH: String = "res://planet/planets/rime/rime_more_bases.gd"
const TURN: float = 32.0  # variant 1: the feature ring turns this many degrees (after mirroring)

## Flattened discs under each base's structures, in layout space ([x, z, r], before the variant).
const FLATS: Dictionary = {
	"hub_springs": [[-17.0, 6.0, 7.0], [-10.0, 17.0, 5.0], [15.0, -9.0, 6.5], [-15.0, -12.0, 4.0], [14.0, 13.0, 4.5], [-19.5, -6.0, 5.0]],
	"hub_derrick": [[-15.0, -16.0, 9.0], [16.0, -6.0, 5.0], [15.0, 9.0, 5.0], [-16.0, 9.0, 6.0], [-6.5, -19.5, 3.2], [14.5, -15.5, 4.0], [10.5, 14.5, 1.4]],
	"hub_lake": [[22.0, 3.0, 16.0], [9.5, -13.0, 2.6], [-15.0, -10.0, 5.0], [-14.0, 11.0, 4.5], [12.0, 17.5, 2.0]],
	"hub_melt": [[0.0, -21.0, 11.0], [17.0, -6.0, 6.0], [-17.0, 2.0, 5.0], [-13.0, 15.0, 5.0], [15.0, 12.0, 4.0], [-13.5, -16.0, 2.6], [14.0, 16.5, 3.0]],
	"hub_borehole": [[2.0, -23.0, 10.5], [-17.0, -6.0, 5.5], [15.0, 8.0, 5.0], [16.0, -9.0, 4.0], [-15.0, 6.5, 1.5], [-12.5, -14.5, 2.2]],
	"hub_glasshouse": [[-16.0, -9.0, 8.0], [3.0, -20.0, 6.0], [17.0, -5.0, 5.0], [-15.0, 12.0, 6.5], [14.0, 12.0, 4.5], [20.5, -9.5, 5.5], [16.5, 4.0, 2.4], [-18.5, 3.0, 2.8], [6.5, -20.0, 5.0], [-1.0, -20.0, 5.0]],
	"hub_depot": [[0.0, -21.0, 12.0], [17.0, 6.0, 5.0], [-16.0, 6.0, 5.5], [-12.0, 16.0, 4.0], [-19.5, 10.5, 2.8], [15.4, -9.8, 3.4], [-15.4, 11.9, 2.0]],
	"hub_relay": [[-16.0, -15.0, 8.0], [16.0, -11.0, 5.0], [16.0, 8.0, 5.0], [-15.0, 10.0, 5.0], [9.5, -14.5, 1.6], [12.0, -16.0, 1.4], [-9.0, 15.0, 1.7], [-13.5, 16.5, 2.2], [13.5, 15.0, 1.5]],
	# The seven newer bases: plain site space (x east, z south), the yard mirrored (variant 1).
	"hub_coldstore": [[-7.0, -22.0, 10.0], [7.0, -22.0, 10.0], [16.0, -17.5, 4.5], [17.0, 6.5, 6.5], [-17.0, 6.5, 6.5], [-14.0, 12.2, 2.3]],
	"hub_mess": [[-4.0, -21.5, 9.5], [4.0, -21.5, 9.5], [14.0, -15.5, 3.5], [17.5, 6.5, 6.5], [-17.0, 6.5, 6.5], [-12.5, 13.5, 1.8], [-15.1, 14.7, 1.8]],
	"hub_halt": [[-22.0, -23.0, 8.0], [-8.0, -22.0, 9.0], [8.0, -22.0, 9.0], [22.0, -23.0, 8.0], [15.0, -17.6, 5.5], [17.0, 6.5, 6.0], [-17.0, 6.5, 6.0], [14.2, 14.0, 1.6], [-15.5, 11.2, 2.8]],
	"hub_shaft": [[0.0, -23.0, 7.0], [-12.5, -21.5, 6.0], [12.0, -21.0, 7.0], [17.0, 6.5, 6.5], [-17.0, 6.5, 6.0], [22.4, -19.2, 3.4], [-13.5, 11.5, 1.4]],
	"hub_ferry": [[24.0, 3.0, 17.0], [-3.0, -19.5, 6.0], [9.0, -18.0, 4.0], [-17.0, 6.5, 6.0], [2.6, -15.2, 2.2], [-11.5, -15.8, 2.5], [-13.0, 13.8, 2.0]],
	"hub_weather": [[-5.0, -19.5, 6.5], [8.5, -21.0, 5.0], [-14.0, -17.5, 3.0], [17.5, 6.5, 7.5], [-17.0, 6.5, 6.0], [-14.6, 11.4, 1.6], [12.6, 14.6, 1.4]],
	"hub_bend": [[-8.0, -35.0, 6.0], [-5.0, -24.0, 9.0], [7.0, -19.5, 7.0], [17.0, -20.0, 7.0], [28.0, -21.0, 6.0], [17.0, 7.0, 6.5], [-17.0, 6.5, 6.0], [-14.2, 11.4, 2.4]],
}


static func has(id: String) -> bool:
	return id in IDS


## The site a hub's entry really gets: its own place when it still names the prefab it used to repeat.
static func resolve(site: String, hub: Dictionary) -> String:
	var own: Variant = BY_HUB.get(str(hub.get("id", "")))
	if own is Array and site == str((own as Array)[0]):
		return str((own as Array)[1])
	return site


static func is_more(id: String) -> bool:
	return IDS.find(id) >= 8


# --- Layout ---------------------------------------------------------------------------------

## Layout point (x, z) for the site's variant: mirrored and turned for variant 1. y = 0.
static func L(s: RimeHubSite, x: float, z: float) -> Vector3:
	if s.variant != 1 or s.layout_plain:
		return Vector3(x, 0, z)
	return Vector3(-x, 0, z).rotated(Vector3.UP, deg_to_rad(TURN))


## Layout yaw for the variant.
static func Y(s: RimeHubSite, yaw: float) -> float:
	return yaw if s.variant != 1 or s.layout_plain else -yaw + deg_to_rad(TURN)


## Layout point on the ground.
static func G(s: RimeHubSite, x: float, z: float) -> Vector3:
	var p: Vector3 = L(s, x, z)
	p.y = s.ground_y(p.x, p.z)
	return p


static func M(k: String) -> String:
	return TideProps.m(null, k)


## Paint for the variant: [variant 0, variant 1].
static func P(s: RimeHubSite, a: String, b: String) -> String:
	return a if s.variant != 1 else b


## The yard's spots (mirrored for variant 1) and the flattened discs; before the ground is built.
static func plan(s: RimeHubSite) -> void:
	var mx: float = -1.0 if s.variant == 1 else 1.0
	s.set_anchor("rocket_pad", Vector3(0, 0, -5.0), 0.0, 5.5)
	s.set_anchor("bench", Vector3(-7.5 * mx, 0, 3.0), PI * 0.5 * mx, 2.0)
	s.set_anchor("locker", Vector3(-7.5 * mx, 0, -1.2), PI * 0.5 * mx, 1.4)
	s.set_anchor("depot", Vector3(7.5 * mx, 0, 3.0), -PI * 0.5 * mx, 2.0)
	s.set_anchor("bot_bay", Vector3(7.0 * mx, 0, 7.2), -PI * 0.5 * mx, 1.8)
	s.set_anchor("door", Vector3(0, 0, 8.5), 0.0, 1.6)
	s.layout_plain = is_more(s.site_id)
	for f: Array in FLATS.get(s.site_id, []):
		var p: Vector3 = L(s, float(f[0]), float(f[1]))
		s._flat.append(Vector3(p.x, p.z, float(f[2])))
	s.layout_plain = false
	s._flat.append_array(YardGames.flats("rime", str(s.hub.get("id", ""))))
	for k: int in 2:  # the crate stacks _yard puts out: half of each stood in a drift
		var c: Vector3 = L(s, 12.5 - k * 25.0, -10.5 + k * 3.0)
		s._flat.append(Vector3(c.x, c.z, 1.8))


## The yard's steel deck plates laid as walks, not strewn: from the way in to the launch plate,
## and from the bench and the trash bin over to it (RimeHubSite._pad_dressing calls this).
static func yard_plates(s: RimeHubSite, a: KitMesh.Builder) -> void:
	var rp: Vector3 = s._anchor_d["rocket_pad"][0]
	for nm: String in ["door", "bench", "depot"]:
		var q: Vector3 = s._anchor_d[nm][0]
		var dir: Vector3 = (rp - q) * Vector3(1, 0, 1)
		var ln: float = dir.length() - 5.0  # stop at the launch plate's edge
		if ln < 1.0:
			continue
		dir = dir.normalized()
		var yaw: float = atan2(dir.x, dir.z)
		# The way in gets a full walk; the bench and the bin an apron of two plates.
		var n: int = int(ln / 1.45) if nm == "door" else 2
		for k: int in n:
			var p: Vector3 = q + dir * (1.2 + k * 1.45)
			p.y = s.ground_y(p.x, p.z) + 0.03
			TideProps.box(a, p, Basis(Vector3.UP, yaw), Vector3.ZERO, Vector3(1.4 if nm == "door" else 1.6, 0.08, 1.3), M("steel"), Vector3(s._rng.randf_range(-0.8, 0.8), s._rng.randf_range(-4.0, 4.0), s._rng.randf_range(-0.8, 0.8)), 0.03)


## Remembers a structure's footprint (junk and clutter keep off it).
static func foot(s: RimeHubSite, p: Vector3, r: float) -> void:
	s._decks.append(Vector3(p.x, p.z, r))


## With `later` the big meshes are not laid at once: each is a call in there.
static func build(s: RimeHubSite, later: Variant = null) -> void:
	var a := TideProps.builder(s, "always")
	var r := TideProps.builder(s, "ruin")
	var g := TideProps.builder(s, "green")
	var f := TideProps.builder(s, "future")
	match s.site_id:
		"hub_springs":
			_springs(s, a, r, g, f)
		"hub_derrick":
			_derrick(s, a, r, g, f)
		"hub_lake":
			_lake(s, a, r, g, f)
		"hub_melt":
			_melt(s, a, r, g, f)
		"hub_borehole":
			_borehole(s, a, r, g, f)
		"hub_glasshouse":
			_glasshouse(s, a, r, g, f)
		"hub_depot":
			_depot(s, a, r, g, f)
		"hub_relay":
			_relay(s, a, r, g, f)
		_:
			s.layout_plain = true
			(load(MORE_PATH) as GDScript).call("build", s, a, r, g, f)
			s.layout_plain = false
	_yard(s, a, r, g, f)
	(load("res://planet/sites/hub_landmarks_rime.gd") as GDScript).call("dress", s, a, r, g, f)
	for part: Array in [[a, "always"], [r, "ruin"], [g, "green"], [f, "future"]]:
		var lay: Callable = TideProps.flush.bind(s, part[0], part[1])
		if later is Array:
			(later as Array).append(lay)
		else:
			lay.call()


# --- The yard (every base) -------------------------------------------------------------------

## The launch plate's painted ring, four lamp posts round the yard with lantern strings between
## them (lit when restored), a site board by the way in, and the junk: drifted heaps of screens,
## boxes, tyres and cans when ruined; tidy crates, chairs and drums when restored.
static func _yard(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var rp: Vector3 = (s._anchor_d["rocket_pad"][0] as Vector3)
	# Launch plate: a dark round deck with a hazard ring and four tie-down eyes.
	TideProps.pipe(a, rp, Basis(), Vector3(0, 0.0, 0), Vector3(0, 0.12, 0), 4.3, M("dark"), 32)
	for k: int in 24:
		var ang: float = TAU * (k + 0.5) / 24.0
		if k % 2 == 0:
			TideProps.box(a, rp, Basis(), Vector3(cos(ang), 0, sin(ang)) * 3.9 + Vector3(0, 0.13, 0), Vector3(0.35, 0.03, 0.95), "hazard", Vector3(0, -rad_to_deg(ang), 0), 0.01)
	# Welded from eight plates round a middle one: seams with a row of bolts, so it reads as a made deck.
	for k: int in 8:
		var ang: float = TAU * k / 8.0
		var out := Vector3(cos(ang), 0, sin(ang))
		TideProps.box(a, rp, Basis(Vector3.UP, -ang), Vector3(2.6, 0.122, 0), Vector3(2.7, 0.012, 0.1), M("steel"), Vector3.ZERO, 0.004)
		var next := Vector3(cos(ang + TAU / 8.0), 0, sin(ang + TAU / 8.0))
		var chord: Vector3 = (next - out) * 1.25
		TideProps.box(a, rp, Basis(Vector3.UP, atan2(-chord.z, chord.x)), Basis(Vector3.UP, atan2(-chord.z, chord.x)).inverse() * ((out + next) * 0.625 + Vector3(0, 0.122, 0)), Vector3(chord.length() + 0.04, 0.012, 0.1), M("steel"), Vector3.ZERO, 0.004)
		for j: int in 5:
			for sd: float in [-0.16, 0.16]:
				a.add(M("steel"), KitMesh.bolt(0.03, 0.02), Transform3D(Basis(), rp + out * (1.55 + j * 0.55) + Vector3(-out.z, 0, out.x) * sd + Vector3(0, 0.12, 0)))
	for k: int in 4:
		var ang: float = TAU * k / 4.0 + PI * 0.25
		TideProps.pipe(a, rp, Basis(), Vector3(cos(ang), 0, sin(ang)) * 3.3 + Vector3(0, 0.12, 0), Vector3(cos(ang), 0, sin(ang)) * 3.3 + Vector3(0, 0.2, 0), 0.12, M("steel"), 8)
	# Future: a thin cool line round the plate's rim (it was a full disc that hid the plate under a
	# white glare).
	for k: int in 40:
		var ang: float = TAU * k / 40.0
		TideProps.box(f, rp, Basis(), Vector3(cos(ang), 0, sin(ang)) * 4.36 + Vector3(0, 0.09, 0), Vector3(0.09, 0.09, 0.7), M("lamp_cool"), Vector3(0, -rad_to_deg(ang), 0), 0.0)
	# Lamp posts on the yard's corners and the lantern strings between them.
	var posts: Array[Vector3] = []
	for k: int in 4:
		var ang: float = TAU * k / 4.0 + PI * 0.25 + (0.12 if s.variant == 1 else 0.0)
		var p := Vector3(cos(ang), 0, sin(ang)) * 11.0
		p.y = s.ground_y(p.x, p.z)
		posts.append(p)
		TideProps.pipe(a, p, Basis(), Vector3(0, -0.2, 0), Vector3(0, 3.8, 0), 0.08, M("steel"), 8)
		TideProps.box(a, p, Basis(), Vector3(0, 0.25, 0), Vector3(0.45, 0.5, 0.45), M("concrete"), Vector3(0, 30, 0), 0.06)
		TideProps.lamp(a, g, p, Basis(), Vector3(0, 3.7, 0), -p.normalized() * Vector3(1, 0, 1), M("steel"), M("lamp_warm"))
		s.settled.lamp(p, Basis(), Vector3(0, 3.7, 0), -p.normalized() * Vector3(1, 0, 1))
		s.settled.disc(p + Vector3(0, 3.8, 0), 0.1, 0.09)
		TideProps.solid_cyl(s._groups["always"], p, Basis(), Vector3.ZERO, Vector3(0, 3.8, 0), 0.15)
	for i: int in posts.size():
		if i == 3:
			continue  # the north-east side stays open over the launch plate
		_string(s, a, g, posts[i] + Vector3(0, 3.6, 0), posts[(i + 1) % posts.size()] + Vector3(0, 3.6, 0), 12, 0.8)
	# Site board by the way in: two posts, a weathered sign panel, a lamp over it.
	var sb: Vector3 = L(s, 3.2, 12.5)
	sb.y = s.ground_y(sb.x, sb.z)
	var sbs := Basis(Vector3.UP, Y(s, 0.0))
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, sb, sbs, Vector3(sd * 1.1, -0.2, 0), Vector3(sd * 1.1, 2.6, 0), 0.07, M("timber2"), 6)
	TideProps.box(a, sb, sbs, Vector3(0, 2.0, 0.05), Vector3(2.8, 0.9, 0.1), M(P(s, "navy", "teal")), Vector3.ZERO, 0.03)
	TideProps.box(a, sb, sbs, Vector3(0, 2.0, 0.11), Vector3(2.5, 0.12, 0.02), M("cream"), Vector3.ZERO, 0.005)
	TideProps.decal(a, sb, sbs, Vector3(-0.9, 2.0, 0.12), Vector3(0, 0, 1), 0.6, 0.6, "logo")
	TideProps.lamp(a, g, sb, sbs, Vector3(0, 2.65, 0.1), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
	s.settled.lamp(sb, sbs, Vector3(0, 2.65, 0.1), Vector3(0, 0, 1))
	s.settled.top(sb, sbs, Vector3(0, 2.45, 0.05), Vector2(2.8, 0.12), 0.09)
	# Junk. Ruined: drifted heaps all round the yard edge and the structures; restored: tidy.
	# Heaps, not a sprinkle: six or seven drifts of junk round the yard edge, each a tight pile
	# (big things low, small things on top), so the ruin reads as heaps from the play camera.
	var heap: Array[Transform3D] = []
	var centres: Array[Vector3] = []
	for k: int in 40:
		if centres.size() >= 7:
			break
		var ang: float = s._rng.randf() * TAU
		var d: float = s._rng.randf_range(6.5, s.pad_r + 6.0)
		var c := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if s._on_deck(c) or s.in_keep(c, 2.0):
			continue
		var near: bool = false
		for o: Vector3 in centres:
			if o.distance_to(c) < 7.0:
				near = true
		if not near:
			centres.append(c)
	for c: Vector3 in centres:
		var n: int = 0
		for k: int in 14:
			if n >= 7:
				break
			var ang: float = s._rng.randf() * TAU
			var p: Vector3 = c + Vector3(cos(ang), 0, sin(ang)) * sqrt(s._rng.randf()) * 2.2
			if s._on_deck(p) or s.in_keep(p, 0.6):
				continue
			p.y = s.ground_y(p.x, p.z) - 0.08
			heap.append(Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU).rotated(Vector3.RIGHT, s._rng.randf_range(-0.35, 0.35)), p))
			n += 1
	var junk: Array = ["cardboard_box_01", "Barrel_01", "Television_01", "old_tyre", "can_rusted", "trashbag", "plastic_crate_01", "metal_jerrycan"]
	if s.variant == 1:
		junk = ["wooden_crate_02", "vintage_microwave", "old_tyre", "Barrel_01", "trashbag", "russian_food_cans_01", "rusted_wheel_rim_01", "cardboard_box_01"]
	s._scatter_models(junk, heap, s._groups["ruin"], 200.0)
	# Snow banked against each heap, a sheet of painted metal half buried in it.
	for k: int in centres.size():
		var c: Vector3 = centres[k]
		var p: Vector3 = c + Vector3(s._rng.randf_range(-0.5, 0.5), 0, s._rng.randf_range(-0.5, 0.5))
		p.y = s.ground_y(p.x, p.z) - 0.2
		s.bank_snow("ruin", s._lumpy(k % 5, 0.35, 1.6), TidewellEnv._lxf(p, Vector3(0, s._rng.randf() * 360.0, 0), Vector3(s._rng.randf_range(1.8, 2.4), 0.42, s._rng.randf_range(1.3, 1.8))))
		TideProps.box(r, p, Basis(), Vector3(0.9, 0.3, 0), Vector3(s._rng.randf_range(1.2, 1.8), 0.05, s._rng.randf_range(0.7, 1.0)), M(["red", "slate", "orange", "teal"][k % 4]), Vector3(s._rng.randf_range(-24, 24), s._rng.randf() * 360.0, s._rng.randf_range(-18, 18)), 0.02)
	# Loose drums and bottles leave with the abandoned equipment.
	var keep: Array[Transform3D] = []
	for k: int in 24:
		if keep.size() >= 10:
			break
		var ang: float = s._rng.randf() * TAU
		var d: float = s._rng.randf_range(9.0, 22.0)
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		if s._on_deck(p) or s.in_keep(p, 0.8):
			continue
		p.y = s.ground_y(p.x, p.z)
		keep.append(Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU), p))
	s._scatter_models(["propane_tank", "Barrel_01", "metal_toolbox", "small_lpg_tank"] if s.variant != 1 else ["barrel_03", "industrial_pastic_container", "portable_generator", "propane_tank"], keep, s._groups["ruin"], 200.0)
	# Restored: chairs round a brazier, crate stacks, a planter or two by the bench.
	var br: Vector3 = L(s, -9.5, 9.5)
	if is_more(s.site_id):
		br = Vector3(-6.2, 0, 12.8)  # the newer bases build where the mirrored yard put its fire
	br.y = s.ground_y(br.x, br.z)
	TideProps.pipe(g, br, Basis(), Vector3(0, 0, 0), Vector3(0, 0.7, 0), 0.38, M("dark"), 12)
	TideProps.pipe(g, br, Basis(), Vector3(0, 0.7, 0), Vector3(0, 0.78, 0), 0.3, M("lamp_warm"), 12)
	_light(g, br + Vector3(0, 1.2, 0), 6.0, 1.6)
	var chairs: Array[Transform3D] = []
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.4
		var cp: Vector3 = br + Vector3(cos(ang), 0, sin(ang)) * 1.6
		cp.y = s.ground_y(cp.x, cp.z)
		chairs.append(Transform3D(Basis(Vector3.UP, -ang - PI * 0.5), cp))
	s._scatter_models(["plastic_monobloc_chair_01"], chairs, s._groups["green"], 120.0)
	for k: int in 2:
		var cp: Vector3 = L(s, 12.5 - k * 25.0, -10.5 + k * 3.0)
		if s._on_deck(cp):
			continue
		cp.y = s.ground_y(cp.x, cp.z)
		KitProps.crate_stack(g, Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU), cp), 5, "restored")
	var pl: Vector3 = L(s, -10.2, 4.0)
	pl.y = s.ground_y(pl.x, pl.z)
	KitProps.planter(g, Transform3D(Basis(Vector3.UP, Y(s, PI * 0.5)), pl), 2.2, "restored")


## A warm point light (site-local p) for the restored group (TideProps.flush makes it).
static func _light(g: KitMesh.Builder, p: Vector3, rng: float, energy: float) -> void:
	g.lights.push_front({"pos": p, "color": KitMat.GLOW["warm"], "range": rng, "energy": energy})


## A lantern string from p0 to p1 (sagging): a thin dark wire always, warm bulbs when restored.
static func _string(s: RimeHubSite, a: KitMesh.Builder, g: KitMesh.Builder, p0: Vector3, p1: Vector3, n: int, sag: float) -> void:
	var prev: Vector3 = p0
	for k: int in n + 1:
		var t: float = float(k) / n
		var q: Vector3 = p0.lerp(p1, t) - Vector3(0, sin(t * PI) * sag, 0)
		if k > 0:
			a.rod(M("dark"), prev, q, 0.012, 4)
		prev = q
		if k > 0 and k < n:
			TideProps.hung_bulb(s, g, q)


## A cabin (RimeHubSite._cabin) at a layout point, footprint remembered.
static func _cab(s: RimeHubSite, a: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder, x: float, z: float, yaw: float, size: Vector3, paint: String) -> void:
	var p: Vector3 = L(s, x, z)
	s._cabin(a, g, f, p, Y(s, yaw), size, paint)


## A pitched-roof shed (TideProps.shack) at a layout point on the ground.
static func _shed(s: RimeHubSite, a: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder, x: float, z: float, yaw: float, size: Vector3, paint: String, trim: String) -> void:
	var p: Vector3 = G(s, x, z)
	TideProps.shack(s, a, g, f, p, Y(s, yaw), size, paint, trim)
	TideProps.add_mesh(a, M("snow"), s._lumpy(3, 0.25, 1.4), Transform3D(Basis(Vector3.UP, Y(s, yaw)) * Basis.from_scale(Vector3(size.x * 0.4, 0.3, size.z * 0.35)), p + Vector3(0, size.y + 0.55, 0)))
	foot(s, p, maxf(size.x, size.z) * 0.6)


## A vertical tank (KitProps.tank) with a ladder and collider.
static func _vtank(s: RimeHubSite, a: KitMesh.Builder, x: float, z: float, rad: float, h: float, paint: String) -> Vector3:
	var p: Vector3 = G(s, x, z)
	KitProps.tank(a, Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU), p), rad, h, M(paint), a.state)
	TideProps.ladder(a, p, Basis(), Vector3(0, 0.5, rad + 0.1), Vector3(0, h + 0.3, rad + 0.1), 0.5, Vector3(0, 0, 1), M("steel"))
	s._ice_add("always", s._lumpy(1, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(rad * 0.8, 0.3, rad * 0.8)), p + Vector3(0, h + 0.15, 0)), s._ice_mat("frost"))
	TideProps.solid_cyl(s._groups["always"], p, Basis(), Vector3.ZERO, Vector3(0, h + 0.5, 0), rad + 0.1)
	foot(s, p, rad + 0.8)
	return p


## A pallet of oil drums (some tipped when ruined).
static func _drums(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, x: float, z: float, n: int, paint: String) -> void:
	var p: Vector3 = G(s, x, z)
	var bs := Basis(Vector3.UP, s._rng.randf() * TAU)
	TideProps.box(a, p, bs, Vector3(0, 0.07, 0), Vector3(1.6, 0.14, 1.6), M("timber"), Vector3.ZERO, 0.02)
	for k: int in n:
		var q: Vector3 = Vector3((k % 2) * 0.7 - 0.35, 0.14, (k / 2) * 0.7 - 0.35)
		KitProps.barrel(a, Transform3D(bs, p + bs * q), M(paint if k % 3 else "slate"))
		s.settled.disc(p + bs * q + Vector3(0, 0.9, 0), 0.29, 0.13)
	KitProps.barrel(r, Transform3D(bs * Basis(Vector3.UP, 0.7), p + bs * Vector3(1.4, 0, 0.6)), M(paint), true)
	foot(s, p, 1.4)


## A sledge: two runners with upturned noses, a deck, a load.
static func _sledge(s: RimeHubSite, a: KitMesh.Builder, x: float, z: float, yaw: float, ln: float, load: String) -> void:
	var p: Vector3 = G(s, x, z)
	var bs := Basis(Vector3.UP, Y(s, yaw))
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, p, bs, Vector3(sd * 0.8, 0.12, 0), Vector3(0.14, 0.18, ln), M("steel"), Vector3.ZERO, 0.04)
		TideProps.box(a, p, bs, Vector3(sd * 0.8, 0.3, ln * 0.5 + 0.2), Vector3(0.14, 0.14, 0.6), M("steel"), Vector3(-40, 0, 0), 0.04)
		for k: int in 3:
			TideProps.box(a, p, bs, Vector3(sd * 0.8, 0.35, -ln * 0.35 + k * ln * 0.35), Vector3(0.1, 0.35, 0.1), M("steel"), Vector3.ZERO, 0.02)
	TideProps.box(a, p, bs, Vector3(0, 0.55, 0), Vector3(1.9, 0.12, ln), M("timber"), Vector3.ZERO, 0.03)
	match load:
		"fuel":
			TideProps.pipe(a, p, bs, Vector3(0, 1.3, -ln * 0.42), Vector3(0, 1.3, ln * 0.42), 0.72, M("red"), 18)
			TideProps.pipe(a, p, bs, Vector3(0, 1.3, -ln * 0.1), Vector3(0, 1.3, ln * 0.0), 0.75, "hazard", 18)
			TideProps.pipe(a, p, bs, Vector3(0, 2.0, 0.3), Vector3(0, 2.2, 0.3), 0.2, M("steel"), 10)
			TideProps.decal(a, p, bs, Vector3(0.74, 1.3, -ln * 0.25), Vector3(1, 0, 0), 0.6, 0.6, "warn")
			TideProps.add_mesh(a, M("snow"), s._lumpy(2, 0.3, 1.4), Transform3D(bs * Basis.from_scale(Vector3(0.5, 0.18, ln * 0.3)), p + Vector3(0, 2.0, 0)))
		"drums":
			for k: int in 4:
				KitProps.barrel(a, Transform3D(bs, p + bs * Vector3((k % 2) * 0.7 - 0.35, 0.61, (k / 2) * 0.8 - 0.4)), M(["ledger", "red", "slate", "teal"][k]))
				s.settled.disc(p + bs * Vector3((k % 2) * 0.7 - 0.35, 1.51, (k / 2) * 0.8 - 0.4), 0.29, 0.13)
		"pipe":
			for k: int in 6:
				TideProps.pipe(a, p, bs, Vector3(-0.55 + (k % 3) * 0.55, 0.75 + (k / 3) * 0.3, -ln * 0.5), Vector3(-0.55 + (k % 3) * 0.55, 0.75 + (k / 3) * 0.3, ln * 0.5), 0.13, M("steel" if k % 2 else "orange"), 8)
		_:
			KitProps.crate_stack(a, Transform3D(bs, p + bs * Vector3(0, 0.61, 0)), 3, a.state)
	TideProps.solid_box(s._groups["always"], p, bs, Vector3(0, 0.9, 0), Vector3(2.0, 1.8, ln))
	foot(s, p, ln * 0.55)


## Pipe run on A-frame trestles through layout points (at height h above the ground).
static func _trestle_run(s: RimeHubSite, a: KitMesh.Builder, pts: Array, h: float, rad: float, paint: String) -> void:
	var prev := Vector3.INF
	for i: int in pts.size():
		var p: Vector3 = G(s, float(pts[i][0]), float(pts[i][1]))
		var q: Vector3 = p + Vector3(0, h, 0)
		if prev != Vector3.INF:
			TideProps.pipe(a, Vector3.ZERO, Basis(), prev, q, rad, M(paint), 12)
			var n: int = int(prev.distance_to(q) / 4.5)
			for k: int in range(1, n + 1):
				var t: float = float(k) / (n + 1)
				var m: Vector3 = prev.lerp(q, t)
				var gy: float = s.ground_y(m.x, m.z)
				var dir: Vector3 = (q - prev).normalized()
				var side: Vector3 = dir.cross(Vector3.UP).normalized() * 0.7
				for sd: float in [-1.0, 1.0]:
					TideProps.pipe(a, Vector3.ZERO, Basis(), Vector3(m.x, gy - 0.2, m.z) + side * sd, Vector3(m.x, m.y - rad - 0.05, m.z), 0.06, M("steel"), 6)
				TideProps.box(a, Vector3(m.x, m.y - rad - 0.05, m.z), Basis(), Vector3.ZERO, Vector3(0.3, 0.12, 0.3), M("steel"), Vector3.ZERO, 0.02)
		# A support at each bend, banded at the joint.
		TideProps.pipe(a, Vector3.ZERO, Basis(), p + Vector3(0, -0.2, 0), q - Vector3(0, rad, 0), 0.12, M("steel"), 8)
		TideProps.pipe(a, Vector3.ZERO, Basis(), q - Vector3(0, rad + 0.05, 0), q + Vector3(0, rad + 0.05, 0), rad + 0.06, M("slate"), 12)
		prev = q


## A lattice derrick on a drill floor (the old Ledger core drill), height h, at a layout point.
static func _derrick_tower(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder, x: float, z: float, yaw: float, h: float) -> Vector3:
	var o: Vector3 = G(s, x, z)
	var bs := Basis(Vector3.UP, Y(s, yaw)) * Basis(Vector3.FORWARD, deg_to_rad(2.5))
	TideProps.box(a, o, bs, Vector3(0, 1.0, 0), Vector3(8.0, 2.0, 8.0), M("navy"))
	TideProps.box(a, o, bs, Vector3(0, 2.1, 0), Vector3(8.6, 0.25, 8.6), M("steel"))
	TideProps.box(a, o, bs, Vector3(0, 0.15, 0), Vector3(8.2, 0.3, 8.2), "hazard", Vector3.ZERO, 0.06)
	TideProps.rail(a, o, bs, [Vector3(-4.1, 2.2, -4.1), Vector3(4.1, 2.2, -4.1), Vector3(4.1, 2.2, 4.1), Vector3(-4.1, 2.2, 4.1)] as Array[Vector3], 1.0, M("ledger"))
	TideProps.tower(a, o, bs, Vector3.ZERO, 2.2, h, 3.0, 0.9, 4, M(P(s, "orange", "red")), 0.2, 2.8, PI * 0.25)
	TideProps.box(a, o, bs, Vector3(0, h + 0.8, 0), Vector3(2.4, 1.6, 2.4), M("ledger"))
	TideProps.box(a, o, bs, Vector3(0, h * 0.6, 0), Vector3(3.4, 0.2, 3.4), M("steel"))
	TideProps.rail(a, o, bs, [Vector3(-1.7, h * 0.6, -1.7), Vector3(1.7, h * 0.6, -1.7), Vector3(1.7, h * 0.6, 1.7)] as Array[Vector3], 0.9, M("ledger"))
	TideProps.pipe(a, o, bs, Vector3(0, -2.0, 0), Vector3(0, h - 1.0, 0), 0.2, M("steel"), 10)
	TideProps.pipe(a, o, bs, Vector3(0, h * 0.35, 0), Vector3(0, h * 0.35 + 2.0, 0), 0.6, M("ledger"), 12)
	TideProps.ladder(a, o, bs, Vector3(1.4, 2.2, 1.6), Vector3(1.4, h * 0.6, 1.6), 0.5, Vector3(0, 0, 1), M("steel"))
	# Doghouse on the drill floor's edge, lit when restored.
	TideProps.box(a, o, bs, Vector3(-2.6, 3.5, 2.6), Vector3(2.6, 2.4, 2.4), M(P(s, "teal", "cream")), Vector3.ZERO, 0.12)
	TideProps.box(a, o, bs, Vector3(-2.6, 3.8, 3.82), Vector3(1.4, 0.7, 0.06), M("glass"), Vector3.ZERO, 0.01)
	TideProps.box(g, o, bs, Vector3(-2.6, 3.8, 3.86), Vector3(1.3, 0.6, 0.03), M("glass_lit"), Vector3.ZERO, 0.01)
	TideProps.lamp(a, g, o, bs, Vector3(2.0, h * 0.6 + 0.2, 1.7), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
	# Icicles off the girts (ruin), ice gripping the drill floor.
	for k: int in 3:
		var y: float = 6.0 + k * (h - 8.0) / 3.0
		var rr: float = lerpf(3.0, 0.9, (y - 2.2) / (h - 2.2))
		for c: int in 4:
			var ang: float = TAU * c / 4.0 + PI * 0.25
			var q := Vector3(cos(ang) * rr, y, sin(ang) * rr)
			var ic := CylinderMesh.new()
			ic.top_radius = s._rng.randf_range(0.1, 0.2)
			ic.bottom_radius = 0.0
			ic.height = s._rng.randf_range(0.8, 2.4)
			ic.radial_segments = 5
			s._ice_add("ruin", ic, Transform3D(bs, o + bs * (q + Vector3(0, -ic.height * 0.5 - 0.15, 0))), s._ice_mat("clear"))
	s._ice_add("ruin", s._lumpy(3, 0.35, 1.6), Transform3D(bs * Basis.from_scale(Vector3(6.0, 2.4, 5.6)), o + Vector3(0, -0.9, 0)), s._ice_mat("ice"))
	TideProps.pipe(g, o, bs, Vector3(0, 2.3, 0), Vector3(0, 2.45, 0), 1.1, M("lamp_warm"), 18)
	TideProps.pipe(f, o, bs, Vector3(0, h + 1.6, 0), Vector3(0, h + 3.6, 0), 1.3, M("white"), 18)
	for c: int in 2:
		var ang: float = PI * c + PI * 0.25
		TideProps.pipe(f, o, bs, Vector3(cos(ang) * 3.05, 2.3, sin(ang) * 3.05), Vector3(cos(ang) * 0.95, h - 0.5, sin(ang) * 0.95), 0.04, M("lamp_cool"), 4)
	TideProps.pipe(g, o, bs, Vector3(0, h + 1.6, 0), Vector3(0, h + 1.85, 0), 0.16, M("lamp_red"), 8)
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 1.5, 0), Vector3(8.6, 3.0, 8.6))
	TideProps.solid_cyl(s._groups["always"], o, Basis(), Vector3(0, 3.0, 0), Vector3(0, h, 0), 1.6)
	foot(s, o, 6.0)
	return o


## A pipe rack with drill pipe on it.
static func _pipe_rack(s: RimeHubSite, a: KitMesh.Builder, x: float, z: float, yaw: float, ln: float) -> void:
	var rk: Vector3 = G(s, x, z)
	var bs := Basis(Vector3.UP, Y(s, yaw))
	for xx: float in [-ln * 0.33, 0.0, ln * 0.33]:
		TideProps.box(a, rk, bs, Vector3(xx, 0.5, 0), Vector3(0.3, 1.0, 3.0), M("steel"))
		for sd: float in [-1.0, 1.0]:
			TideProps.box(a, rk, bs, Vector3(xx, 1.5, sd * 1.4), Vector3(0.16, 1.2, 0.16), M("ledger"), Vector3.ZERO, 0.03)
	for k: int in 12:
		var row: int = k / 4
		TideProps.pipe(a, rk, bs, Vector3(-ln * 0.5, 1.15 + row * 0.24, -0.9 + (k % 4) * 0.5 + row * 0.12), Vector3(ln * 0.5, 1.15 + row * 0.24, -0.9 + (k % 4) * 0.5 + row * 0.12), 0.11, M(["steel", "red", "steel", "slate"][k % 4]), 8)
	TideProps.add_mesh(a, M("snow"), s._lumpy(4, 0.25, 1.4), Transform3D(bs * Basis.from_scale(Vector3(ln * 0.42, 0.22, 0.9)), rk + bs * Vector3(0, 1.9, 0)))
	TideProps.solid_box(s._groups["always"], rk, bs, Vector3(0, 1.0, 0), Vector3(ln, 2.0, 3.0))
	foot(s, rk, ln * 0.55)


## A cable drum (wooden spool) standing on its rim.
static func _spool(s: RimeHubSite, a: KitMesh.Builder, x: float, z: float, yaw: float, rad: float, paint: String) -> void:
	var p: Vector3 = G(s, x, z)
	var bs := Basis(Vector3.UP, Y(s, yaw))
	var w: float = rad * 0.9
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, p, bs, Vector3(sd * w * 0.5, rad, 0), Vector3(sd * (w * 0.5 + 0.08), rad, 0), rad, M("timber"), 18)
	TideProps.pipe(a, p, bs, Vector3(-w * 0.5, rad, 0), Vector3(w * 0.5, rad, 0), rad * 0.72, M(paint), 18)
	TideProps.pipe(a, p, bs, Vector3(-w * 0.5 - 0.15, rad, 0), Vector3(w * 0.5 + 0.15, rad, 0), rad * 0.18, M("steel"), 10)
	TideProps.solid_cyl(s._groups["always"], p, bs, Vector3(-w * 0.5, rad, 0), Vector3(w * 0.5, rad, 0), rad)
	foot(s, p, rad + 0.4)


## A boardwalk of planks on posts through layout points.
static func _boardwalk(s: RimeHubSite, a: KitMesh.Builder, pts: Array, w: float) -> void:
	for i: int in pts.size() - 1:
		var p0: Vector3 = L(s, float(pts[i][0]), float(pts[i][1]))
		var p1: Vector3 = L(s, float(pts[i + 1][0]), float(pts[i + 1][1]))
		var n: int = int(p0.distance_to(p1) / 0.42)
		var yaw: float = atan2(p1.x - p0.x, p1.z - p0.z)
		for k: int in n:
			var p: Vector3 = p0.lerp(p1, (k + 0.5) / n)
			p.y = s.ground_y(p.x, p.z) + 0.32
			TideProps.box(a, p, Basis(Vector3.UP, yaw), Vector3.ZERO, Vector3(w, 0.09, 0.36), M("timber" if (k * 7 + i) % 5 else "timber2"), Vector3(0, s._rng.randf_range(-2, 2), s._rng.randf_range(-1.5, 1.5)), 0.03)
			if k % 5 == 0:
				for sd: float in [-0.5, 0.5]:
					TideProps.pipe(a, p, Basis(Vector3.UP, yaw), Vector3(sd * w, -0.7, 0), Vector3(sd * w, -0.04, 0), 0.07, M("timber2"), 6)
		for sd: float in [-0.5, 0.5]:
			var side: Vector3 = Vector3(cos(yaw), 0, -sin(yaw)) * sd * w
			var q0: Vector3 = p0 + side
			var q1: Vector3 = p1 + side
			q0.y = s.ground_y(q0.x, q0.z) + 0.24
			q1.y = s.ground_y(q1.x, q1.z) + 0.24
			TideProps.pipe(a, Vector3.ZERO, Basis(), q0, q1, 0.06, M("timber2"), 6)


## A lantern on a timber post (lit when restored).
static func _lantern_post(s: RimeHubSite, a: KitMesh.Builder, g: KitMesh.Builder, p: Vector3, h: float) -> void:
	p.y = s.ground_y(p.x, p.z)
	TideProps.pipe(a, p, Basis(), Vector3(0, -0.2, 0), Vector3(0, h, 0), 0.07, M("timber2"), 6)
	TideProps.pipe(a, p, Basis(), Vector3(0, h - 0.1, 0), Vector3(0.45, h - 0.1, 0), 0.03, M("dark"), 4)
	TideProps.box(a, p, Basis(), Vector3(0.45, h - 0.42, 0), Vector3(0.28, 0.38, 0.28), M("dark"), Vector3(0, 45, 0), 0.04)
	s.settled.top(p, Basis(Vector3.UP, PI * 0.25), Basis(Vector3.UP, -PI * 0.25) * Vector3(0.45, h - 0.23, 0), Vector2(0.28, 0.28), 0.09)
	s.settled.disc(p + Vector3(0, h, 0), 0.08, 0.07)
	TideProps.box(g, p, Basis(), Vector3(0.45, h - 0.42, 0), Vector3(0.2, 0.3, 0.32), M("lamp_warm"), Vector3(0, 45, 0), 0.02)


# --- Thaw Springs ----------------------------------------------------------------------------

## A geothermal bathhouse: a long pitched-roof bathhouse, three pools in sinter rims (frozen
## over, then steaming turquoise), a boardwalk with lanterns, the spring tank on legs feeding the
## pools through a lagged pipe, a changing hut, towel racks.
## The springs' and the glasshouse's landmark: a lagged water tank up on a braced steel tower, a
## railed gallery round it, the riser and its valve between the legs, a level gauge facing the
## yard. Tall with a pointed roof at the springs (the Spring Tank steams when the water runs);
## squat and wide with a flat railed top on the ridge (the Ridge Tank, the glasshouses' header).
## Ruin: icicles off the gallery, rime on the roof and the windward legs. Restored: lamps under
## the gallery, the gauge lit, a red lamp on top.
static func _water_tank(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder, x: float, z: float, paint: String, squat: bool) -> Vector3:
	var tk: Vector3 = G(s, x, z)
	var bs := Basis()
	var mb: GDScript = load(MORE_PATH)
	var leg_h: float = 5.0 if squat else 7.4  # the drum's underside
	var rad: float = 2.7 if squat else 2.05
	var dh: float = 2.7 if squat else 4.0
	var frame: String = M("#4d5a63")
	var band: String = M("#3d5a73" if paint == "cream" else "cream")
	var fb := Basis(Vector3.UP, atan2(-tk.x, -tk.z))  # its front faces the yard
	TideProps.box(a, tk, bs, Vector3(0, 0.0, 0), Vector3(rad * 2.0 + 2.0, 0.6, rad * 2.0 + 2.0), M("concrete"), Vector3.ZERO, 0.07)
	TideProps.tower(a, tk, bs, Vector3.ZERO, 0.3, leg_h, rad + 0.75, rad * 0.86, 4, frame, 0.14, 2.0, PI * 0.25)
	TideProps.pipe(a, tk, bs, Vector3(0, leg_h - 0.05, 0), Vector3(0, leg_h + 0.22, 0), rad + 0.2, frame, 20)
	# The gallery and its rail.
	var gy: float = leg_h + 0.22
	TideProps.pipe(a, tk, bs, Vector3(0, gy, 0), Vector3(0, gy + 0.1, 0), rad + 1.05, M("steel"), 20)
	var gp: Array[Vector3] = []
	for k: int in 17:
		gp.append(Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * (rad + 0.98) + Vector3(0, gy + 0.1, 0))
	TideProps.rail(a, tk, bs, gp, 0.95, M("steel"))
	for k: int in 8:
		var ang: float = TAU * (k + 0.5) / 8.0
		a.rod(frame, tk + Vector3(cos(ang), 0, sin(ang)) * (rad + 0.95) + Vector3(0, gy, 0), tk + Vector3(cos(ang), 0, sin(ang)) * (rad * 0.9) + Vector3(0, gy - 1.0, 0), 0.05, 4)
	# The drum: lagging in the base's paint, a contrast band, straps.
	var y0: float = gy + 0.1
	TideProps.pipe(a, tk, bs, Vector3(0, y0, 0), Vector3(0, y0 + dh, 0), rad, M(paint), 24)
	TideProps.pipe(a, tk, bs, Vector3(0, y0 + dh * 0.56, 0), Vector3(0, y0 + dh * 0.56 + 0.62, 0), rad + 0.025, band, 24)
	for hy: float in [0.12, 0.5, 0.9]:
		TideProps.pipe(a, tk, bs, Vector3(0, y0 + dh * hy, 0), Vector3(0, y0 + dh * hy + 0.07, 0), rad + 0.05, M("steel"), 24)
	var top: float = y0 + dh
	if squat:
		# A flat top with a low kerb, a railed hatch platform and a float-valve housing.
		TideProps.pipe(a, tk, bs, Vector3(0, top, 0), Vector3(0, top + 0.16, 0), rad + 0.12, frame, 24)
		TideProps.pipe(a, tk, bs, Vector3(0, top + 0.16, 0), Vector3(0, top + 0.5, 0), rad * 0.42, M("steel"), 16)
		TideProps.pipe(a, tk, bs, Vector3(0, top + 0.5, 0), Vector3(0, top + 0.62, 0), rad * 0.5, frame, 16)
		var tp: Array[Vector3] = []
		for k: int in 13:
			tp.append(Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * (rad - 0.05) + Vector3(0, top + 0.16, 0))
		TideProps.rail(a, tk, bs, tp, 0.8, M("steel"))
		top += 0.62
	else:
		TideProps.pipe(a, tk, bs, Vector3(0, top, 0), Vector3(0, top + 0.14, 0), rad + 0.22, frame, 24)
		TideProps.add_mesh(a, frame, mb.call("_unit", s, "cone"), Transform3D(Basis.from_scale(Vector3(rad + 0.2, 1.7, rad + 0.2)), tk + Vector3(0, top + 0.14 + 0.85, 0)))
		top += 1.84
	TideProps.pipe(a, tk, bs, Vector3(0, top - 0.1, 0), Vector3(0, top + 0.7, 0), 0.09, M("steel"), 6)
	TideProps.pipe(a, tk, bs, Vector3(0, top + 0.7, 0), Vector3(0, top + 0.78, 0), 0.2, M("steel"), 8)
	TideProps.pipe(g, tk, bs, Vector3(0, top + 0.78, 0), Vector3(0, top + 1.02, 0), 0.14, M("lamp_red"), 8)
	top += 1.0
	# The riser between the legs: lagged, flanged, a handwheel valve at working height.
	TideProps.pipe(a, tk, bs, Vector3(0, -0.2, 0), Vector3(0, leg_h, 0), 0.3, M("#b7c1c7"), 12)
	for fy: float in [0.5, 2.3, leg_h - 0.5]:
		TideProps.pipe(a, tk, bs, Vector3(0, fy, 0), Vector3(0, fy + 0.12, 0), 0.42, M("#8c3b2e"), 12)
	TideProps.box(a, tk, fb, Vector3(0, 1.4, 0), Vector3(0.8, 0.7, 0.8), M("#8c3b2e"), Vector3.ZERO, 0.1)
	TideProps.pipe(a, tk, fb, Vector3(0, 1.4, 0.4), Vector3(0, 1.4, 0.8), 0.05, M("steel"), 6)
	mb.call("_ring", a, M("red"), tk + fb * Vector3(0, 1.4, 0.8), fb * Vector3.BACK, 0.42, 0.04, 12, 4)
	# The level gauge on the front: a white board, the float's red mark (low when frozen).
	TideProps.box(a, tk, fb, Vector3(0, y0 + dh * 0.5, rad + 0.03), Vector3(0.5, dh * 0.8, 0.06), M("#eef1f1"), Vector3.ZERO, 0.01)
	for k: int in 7:
		TideProps.box(a, tk, fb, Vector3(-0.12, y0 + dh * (0.16 + k * 0.113), rad + 0.065), Vector3(0.2, 0.03, 0.01), M("dark"), Vector3.ZERO, 0.0)
	TideProps.box(r, tk, fb, Vector3(0.1, y0 + dh * 0.2, rad + 0.07), Vector3(0.2, 0.16, 0.03), M("red"), Vector3.ZERO, 0.0)
	TideProps.box(g, tk, fb, Vector3(0.1, y0 + dh * 0.78, rad + 0.07), Vector3(0.2, 0.16, 0.03), M("red"), Vector3.ZERO, 0.0)
	TideProps.lamp(a, g, tk, fb, Vector3(0, y0 + dh * 0.95, rad + 0.05), Vector3.BACK, M("steel"), M("lamp_warm"))
	TideProps.ladder(a, tk, fb, Vector3(1.2, 0.3, rad + 1.02), Vector3(1.2, gy + 0.1, rad + 1.02), 0.5, Vector3(0, 0, 1), M("steel"))
	TideProps.ladder(a, tk, fb, Vector3(-1.1, y0, rad + 0.06), Vector3(-1.1, y0 + dh + 0.2, rad + 0.06), 0.5, Vector3(0, 0, 1), M("steel"))
	# Restored: four lamps under the gallery. Future: a cool line round its rim.
	for k: int in 4:
		var ang: float = TAU * (k + 0.5) / 4.0
		TideProps.pipe(g, tk, bs, Vector3(cos(ang), 0, sin(ang)) * (rad + 0.6) + Vector3(0, gy - 0.12, 0), Vector3(cos(ang), 0, sin(ang)) * (rad + 0.6) + Vector3(0, gy - 0.02, 0), 0.13, M("lamp_warm"), 8)
	mb.call("_ring", f, M("lamp_cool"), tk + Vector3(0, gy + 0.05, 0), Vector3.UP, rad + 1.08, 0.035, 24)
	_light(g, tk + fb * Vector3(0, 3.0, rad + 2.0), 9.0, 1.4)
	# Ruin: icicles round the gallery, a rime cap, rime up two legs.
	for k: int in 4:
		var a0: float = TAU * k / 4.0 + 0.3
		var a1: float = a0 + 1.1
		mb.call("_icicles", s, "ruin", tk + Vector3(cos(a0), 0, sin(a0)) * (rad + 1.0) + Vector3(0, gy, 0), tk + Vector3(cos(a1), 0, sin(a1)) * (rad + 1.0) + Vector3(0, gy, 0), 6, 0.5, 2.1)
	mb.call("_frost", s, "ruin", tk + Vector3(-0.3, top - (1.4 if not squat else 0.9), 0.2), Vector3(rad * 0.7, 0.5, rad * 0.65), 2)
	mb.call("_frost", s, "ruin", tk + Vector3(-rad - 0.3, 2.6, -rad * 0.3), Vector3(0.45, 1.5, 0.5), 3)
	mb.call("_frost", s, "ruin", tk + Vector3(-rad * 0.6, y0 + dh * 0.5, -rad * 0.75), Vector3(0.9, dh * 0.4, 0.5), 1)
	TideProps.solid_cyl(s._groups["always"], tk, Basis(), Vector3.ZERO, Vector3(0, top, 0), rad + 0.8)
	foot(s, tk, rad + 1.9)
	s.mark_landmark("water_tower", tk, top, rad + 3.0)
	if not squat:
		s._steam_at(tk + Vector3(0, top, 0), 0.4)
	return tk


static func _springs(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var pm := ShaderMaterial.new()
	pm.shader = RimeHubSite.POOL_SHADER
	# Frozen over, a pool is veined blue ice like the lake's: the plain pale sheet blew out to white by day.
	pm.set_shader_parameter("lake_ice", true)
	pm.set_shader_parameter("ice", Color(0.36, 0.54, 0.67))
	pm.set_shader_parameter("frost_from", 0.6)
	pm.set_shader_parameter("frozen_rough", 0.29)
	pm.set_shader_parameter("frozen_spec", 0.2)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 1.0
	disc.radial_segments = 32
	disc.rings = 1
	var pools: Array = [[-17.0, 6.0, 5.2], [-10.0, 17.0, 3.4], [14.0, 13.0, 3.0]]
	for pd: Array in pools:
		var c: Vector3 = G(s, float(pd[0]), float(pd[1]))
		var rr: float = float(pd[2])
		var mi := MeshInstance3D.new()
		mi.mesh = disc
		mi.material_override = pm
		mi.position = c + Vector3(0, 0.1, 0)
		mi.scale = Vector3(rr * 2.0, 0.08, rr * 1.75)
		mi.rotation.y = s._rng.randf() * TAU
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s._groups["always"].add_child(mi)
		s._pools_mi.append(mi)
		# Sinter rim: cream-and-rust stones, a couple of steps down in, a stone bench.
		var n: int = int(rr * 6.0)
		for k: int in n:
			var ang: float = TAU * k / n + s._rng.randf_range(-0.08, 0.08)
			var q: Vector3 = c + Basis(Vector3.UP, mi.rotation.y) * Vector3(cos(ang) * rr * 1.02, 0, sin(ang) * rr * 0.9)
			var sc: float = s._rng.randf_range(0.28, 0.5)
			TideProps.add_mesh(a, M("ore" if k % 4 == 1 else "concrete"), s._lumpy(k % 5, 0.4, 1.8), TidewellEnv._lxf(q + Vector3(0, 0.04, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(sc * 1.3, sc * 0.72, sc)))
			if k % 3 == 0:
				s.bank_snow("ruin", s._lumpy(k % 4, 0.3, 1.5), TidewellEnv._lxf(q + Vector3(0, 0.09, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(0.7, 0.22, 0.5)))
		s._steam_at(c + Vector3(0, 0.4, 0), rr * 0.6)
		foot(s, c, rr + 0.6)
	# The bathhouse: long, timber, red roof, lit windows, a porch to the boardwalk.
	_shed(s, a, g, f, 15.0, -9.0, -0.5, Vector3(9.0, 3.2, 5.0), P(s, "#7a5038", "#5d6b78"), P(s, "cream", "ledger"))
	_shed(s, a, g, f, -15.0, -12.0, 0.6, Vector3(3.6, 2.6, 3.0), P(s, "teal", "#8a3b2e"), "cream")  # changing hut
	_boardwalk(s, a, [[-6.5, 4.5], [-12.0, 6.5], [-12.5, 12.5], [-10.0, 13.6]], 1.5)
	_boardwalk(s, a, [[6.0, -4.5], [11.0, -5.5]], 1.6)
	_boardwalk(s, a, [[6.5, 8.0], [11.5, 11.0]], 1.4)
	for k: int in 5:
		var q: Vector3 = L(s, [-9.0, -13.4, -13.6, 9.0, 9.5][k], [5.8, 8.0, 11.5, -6.6, 10.4][k])
		_lantern_post(s, a, g, q, 2.0)
	# Spring tank on legs by the changing hut, lagged pipe to the big pool.
	_water_tank(s, a, r, g, f, -19.5, -6.0, P(s, "cream", "orange"), false)
	_trestle_run(s, a, [[-19.5, -5.6], [-20.0, 1.5], [-18.5, 4.0]], 0.7, 0.18, P(s, "red", "ledger"))
	# Towel racks and a bench by the pools (restored), frozen-in junk at the rims (ruin).
	for k: int in 3:
		var q: Vector3 = G(s, -11.0 + k * 1.4, 1.8 + k * 0.3)
		if s._on_deck(q):
			continue
		for sd: float in [-0.6, 0.6]:
			TideProps.pipe(g, q, Basis(Vector3.UP, Y(s, 0.3)), Vector3(sd, 0, 0), Vector3(sd, 1.1, 0), 0.03, M("timber2"), 4)
		TideProps.box(g, q, Basis(Vector3.UP, Y(s, 0.3)), Vector3(0, 0.95, 0), Vector3(1.3, 0.5, 0.06), M(["red", "cream", "teal"][k]), Vector3.ZERO, 0.02)
	var hp: Array[Transform3D] = []
	for pd: Array in pools:
		var c: Vector3 = G(s, float(pd[0]), float(pd[1]))
		for k: int in 3:
			var ang: float = s._rng.randf() * TAU
			var q: Vector3 = c + Vector3(cos(ang), 0, sin(ang)) * float(pd[2]) * 0.6
			hp.append(Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU).rotated(Vector3.RIGHT, 0.4), q + Vector3(0, 0.05, 0)))
	s._scatter_models(["plastic_bottle_gallon", "metal_jerrycan", "old_tyre"], hp, s._groups["ruin"], 160.0)
	# Future: white pool decks with cool edge light.
	TideProps.box(f, G(s, 15.0, -9.0), Basis(Vector3.UP, Y(s, -0.5)), Vector3(0, 0.05, 3.6), Vector3(9.0, 0.1, 1.6), M("white"), Vector3.ZERO, 0.03)


# --- Derrick Nine ----------------------------------------------------------------------------

## The tallest thing on the base: a 30 m core-drill derrick frozen into the ice north-west of the
## yard, its drawworks shed, two drill-pipe racks, fuel sledges lined up, a mud tank.
static func _derrick(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = _derrick_tower(s, a, r, g, f, -15.0, -16.0, 0.4, 30.0)
	s.mark_landmark("crane", o, 30.0, 6.5)
	_cab(s, a, g, f, -6.5, -19.5, 0.1, Vector3(5.5, 2.7, 3.2), P(s, "orange", "teal"))  # drawworks shed
	TideProps.pipe(a, Vector3.ZERO, Basis(), L(s, -8.5, -18.5) + Vector3(0, s.ground_y(L(s, -8.5, -18.5).x, L(s, -8.5, -18.5).z) + 3.0, 0), o + Vector3(0, 30.5, 0), 0.04, M("dark"), 4)
	_pipe_rack(s, a, 16.0, -6.0, 1.2, 8.0)
	_pipe_rack(s, a, -16.5, 2.5, 0.2, 7.0)
	_sledge(s, a, 13.0, 9.0, 0.3, 4.6, "fuel")
	_sledge(s, a, 16.5, 10.5, 0.25, 4.6, "fuel")
	_sledge(s, a, -16.0, 10.0, -0.4, 4.0, "pipe")
	_tank(s, a, -18.0, 9.5, 1.3, 5.0, 1.0, P(s, "ledger", "cream"))
	_cab(s, a, g, f, 14.5, -15.5, -0.6, Vector3(7.0, 2.8, 3.4), P(s, "red", "cream"))  # crew cabin
	_drums(s, a, r, -9.0, -11.5, 4, "ledger")
	_drums(s, a, r, 10.5, 14.5, 3, "red")
	# The fallen crown block and a snapped girt in the snow (ruin).
	TideProps.box(r, o, Basis(), Vector3(5.5, 0.8, 5.5), Vector3(2.4, 1.6, 2.4), M("ledger"), Vector3(20, 35, 40))
	TideProps.pipe(r, o, Basis(), Vector3(4.0, 0.3, -3.0), Vector3(9.0, 0.8, -5.0), 0.16, M(P(s, "orange", "red")), 6)


## Horizontal tank at a layout point (RimeHubSite._tank).
static func _tank(s: RimeHubSite, a: KitMesh.Builder, x: float, z: float, yaw: float, ln: float, rad: float, paint: String) -> void:
	var p: Vector3 = L(s, x, z)
	s._tank(a, p, Y(s, yaw), ln, rad, paint)
	foot(s, p, ln * 0.55)


# --- Lantern Lake ----------------------------------------------------------------------------

## A frozen lake east of the yard: a glassy ice sheet with pressure cracks and snow patches,
## four ice-fishing huts in different paints with their holes, sleds and stools; strings of
## lanterns on poles across the ice; a little timber lantern tower at the shore.
static func _lake(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var lc: Vector3 = G(s, 22.0, 3.0)
	lc.y = 0.0  # the ice keeps its own height over the globe: a hand above the snow it would hide feet
	var lr: float = 14.0
	# The ice sheet: the pool surface frozen over (thaw stays 0: the lake never opens), big and
	# flat just proud of the snow, with a frosted, snow-banked rim.
	var pm := ShaderMaterial.new()
	pm.shader = RimeHubSite.POOL_SHADER
	pm.set_shader_parameter("ice", Color(0.24, 0.4, 0.54))
	pm.set_shader_parameter("frost_from", 0.72)
	pm.set_shader_parameter("lake_ice", true)
	pm.set_shader_parameter("frozen_rough", 0.29)
	pm.set_shader_parameter("frozen_spec", 0.2)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 1.0
	disc.radial_segments = 48
	disc.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = pm
	mi.name = "LanternIce"
	mi.rotation.y = Y(s, 0.0)
	foot(s, lc, lr)  # No scattered barrels or junk heaps on the fishing surface.
	const SURFACE := 0.045
	mi.position = lc + Vector3.UP * (SURFACE - 0.05)
	mi.scale = Vector3(lr * 2.0, 0.1, lr * 1.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._groups["always"].add_child(mi)
	for k: int in 34:
		var ang: float = TAU * k / 34.0
		var q: Vector3 = lc + L(s, cos(ang) * lr * 0.98, sin(ang) * lr * 0.83)
		var sc: float = s._rng.randf_range(0.6, 1.3)
		s.bank_snow("always", s._lumpy(k % 5, 0.35, 1.6), TidewellEnv._lxf(q + Vector3(0, -0.15, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(sc * 2.0, sc * 0.4, sc)))
	# Fishing huts on the ice, each with a hole, a stool and a rod.
	var huts: Array = [[17.0, -3.0, 0.3, "red"], [25.0, -4.0, -0.4, "ledger"], [20.0, 9.0, 0.9, "teal"], [29.0, 6.0, 1.6, "cream"]]
	var paints1: Array = ["sky", "orange", "plum", "olive"]
	for i: int in huts.size():
		var h: Array = huts[i]
		var hp: Vector3 = L(s, float(h[0]), float(h[1]))
		hp.y = lc.y + SURFACE
		var yaw: float = Y(s, float(h[2]))
		TideProps.shack(s, a, g, f, hp, yaw, Vector3(2.6, 2.1, 2.2), str(h[3]) if s.variant != 1 else str(paints1[i]), "cream" if i % 2 else "navy")
		# Follow the two 20-degree roof panels and leave the ridge cap visible.
		for side: float in [-1.0, 1.0]:
			var slope := Basis(Vector3.RIGHT, side * deg_to_rad(20.0))
			var frame := Basis(Vector3.UP, yaw)
			var centre := hp + frame * Vector3(0, 2.72, side * 0.8)
			a.add(M("snow"), RimeHubSite._roof_drift(1.7, 0.85, i + side), Transform3D(frame * slope * Basis.from_scale(Vector3(1, 0.64, 1)), centre))
		var hole: Vector3 = hp + Basis(Vector3.UP, yaw) * Vector3(0.4, 0, 2.3)
		TideProps.pipe(a, hole, Basis(), Vector3(0, -0.03, 0), Vector3(0, 0.012, 0), 0.38, M("#0c1a26"), 20)
		TideProps.add_mesh(a, M("snow"), s._lumpy(i + 1, 0.3, 1.5), TidewellEnv._lxf(hole + Vector3(0.6, 0.0, 0.2), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(0.5, 0.18, 0.4)))
		TideProps.pipe(a, hole + Vector3(-0.7, 0, 0.3), Basis(), Vector3(0, 0, 0), Vector3(0, 0.45, 0), 0.18, M(P(s, "timber", "slate")), 8)
		a.rod(M("dark"), hole + Vector3(-0.5, 0.5, 0.3), hole + Vector3(0.1, 1.3, 0), 0.015, 3)
		TideProps.lamp(a, g, hp, Basis(Vector3.UP, yaw), Vector3(-0.6, 2.2, 1.12), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
		foot(s, hp, 2.3)
	# Lantern strings across the ice between timber poles.
	var poles: Array[Vector3] = []
	for pd: Array in [[12.5, -6.0], [21.0, 3.0], [31.0, 0.5], [14.0, 11.0], [23.0, 14.0]]:
		var q: Vector3 = L(s, float(pd[0]), float(pd[1]))
		q.y = maxf(s.ground_y(q.x, q.z), 0.03)
		poles.append(q)
		TideProps.pipe(a, q, Basis(), Vector3(0, -0.2, 0), Vector3(0, 4.2, 0), 0.08, M("timber2"), 6)
		TideProps.solid_cyl(s._groups["always"], q, Basis(), Vector3.ZERO, Vector3(0, 4.2, 0), 0.15)
		foot(s, q, 0.6)
	for pr: Array in [[0, 1], [1, 2], [3, 1], [1, 4], [0, 3]]:
		_string(s, a, g, poles[pr[0]] + Vector3(0, 4.0, 0), poles[pr[1]] + Vector3(0, 4.0, 0), 14, 0.9)
	# The lantern tower: four timber legs, cross braces, a platform with a lantern room.
	var tw: Vector3 = G(s, 9.5, -13.0)
	var th: float = 11.6
	for c: int in 4:
		var ang: float = TAU * c / 4.0 + PI * 0.25
		TideProps.pipe(a, tw, Basis(), Vector3(cos(ang), 0, sin(ang)) * 1.6 + Vector3(0, -0.3, 0), Vector3(cos(ang), 0, sin(ang)) * 0.9 + Vector3(0, th, 0), 0.14, M("timber2"), 6)
		TideProps.box(a, tw + Vector3(cos(ang), 0, sin(ang)) * 1.62, Basis(Vector3.UP, -ang), Vector3(0, 0.1, 0), Vector3(0.7, 0.5, 0.7), M("concrete"), Vector3.ZERO, 0.05)
	for k: int in 4:
		var y0: float = 1.0 + k * 2.6
		var y1: float = y0 + 2.6
		for c: int in 4:
			var a0: float = TAU * c / 4.0 + PI * 0.25
			var a1: float = TAU * (c + 1) / 4.0 + PI * 0.25
			var r0: float = lerpf(1.6, 0.9, y0 / th)
			var r1: float = lerpf(1.6, 0.9, y1 / th)
			TideProps.pipe(a, tw, Basis(), Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r1, y1, sin(a1) * r1), 0.05, M("timber"), 4)
	TideProps.box(a, tw, Basis(), Vector3(0, th, 0), Vector3(2.6, 0.2, 2.6), M("timber"), Vector3.ZERO, 0.04)
	TideProps.rail(a, tw, Basis(), [Vector3(-1.3, th + 0.1, -1.3), Vector3(1.3, th + 0.1, -1.3), Vector3(1.3, th + 0.1, 1.3), Vector3(-1.3, th + 0.1, 1.3), Vector3(-1.3, th + 0.1, -1.3)] as Array[Vector3], 0.8, M("timber2"))
	# The lantern room: an eight-sided glazed room with a big lamp, glazing bars, a pointed cap in
	# the base's colour and a finial. The lamp shows through the glass when the lake is lit again.
	var mbl: GDScript = load(MORE_PATH)
	TideProps.pipe(a, tw, Basis(), Vector3(0, th + 0.1, 0), Vector3(0, th + 0.55, 0), 1.0, M("timber2"), 8)
	TideProps.pipe(a, tw, Basis(), Vector3(0, th + 0.55, 0), Vector3(0, th + 2.05, 0), 0.92, M("glass"), 8)
	TideProps.pipe(a, tw, Basis(), Vector3(0, th + 0.55, 0), Vector3(0, th + 1.5, 0), 0.3, M("dark"), 8)
	TideProps.pipe(g, tw, Basis(), Vector3(0, th + 0.62, 0), Vector3(0, th + 1.98, 0), 0.935, M("lamp_warm"), 8)
	for k: int in 8:
		var ang: float = TAU * k / 8.0
		TideProps.pipe(a, tw, Basis(), Vector3(cos(ang), 0, sin(ang)) * 0.95 + Vector3(0, th + 0.55, 0), Vector3(cos(ang), 0, sin(ang)) * 0.95 + Vector3(0, th + 2.05, 0), 0.04, M("dark"), 4)
	TideProps.pipe(a, tw, Basis(), Vector3(0, th + 2.05, 0), Vector3(0, th + 2.2, 0), 1.15, M("dark"), 8)
	TideProps.add_mesh(a, M(P(s, "red", "teal")), mbl.call("_unit", s, "cone"), Transform3D(Basis.from_scale(Vector3(1.2, 1.1, 1.2)), tw + Vector3(0, th + 2.2 + 0.55, 0)))
	TideProps.pipe(a, tw, Basis(), Vector3(0, th + 3.2, 0), Vector3(0, th + 3.8, 0), 0.05, M("steel"), 5)
	mbl.call("_ring", f, M("lamp_cool"), tw + Vector3(0, th + 2.14, 0), Vector3.UP, 1.2, 0.03, 16)
	mbl.call("_frost", s, "ruin", tw + Vector3(-0.3, th + 2.9, 0.1), Vector3(0.8, 0.5, 0.75), 2)
	mbl.call("_icicles", s, "ruin", tw + Vector3(-1.3, th - 0.1, 1.3), tw + Vector3(1.3, th - 0.1, 1.3), 7, 0.5, 2.0)
	mbl.call("_icicles", s, "ruin", tw + Vector3(-1.3, th - 0.1, -1.3), tw + Vector3(-1.3, th - 0.1, 1.3), 6, 0.5, 1.8)
	_light(g, tw + Vector3(0, th + 0.9, 0), 14.0, 2.0)
	TideProps.ladder(a, tw, Basis(), Vector3(0, 0, 1.4), Vector3(0, th, 1.0), 0.5, Vector3(0, 0, 1), M("timber2"))
	TideProps.solid_cyl(s._groups["always"], tw, Basis(), Vector3.ZERO, Vector3(0, th + 2.0, 0), 1.5)
	s.mark_landmark("lighthouse", tw, th + 3.3, 3.2)
	foot(s, tw, 2.2)
	# Shore camp: a gear cabin, an auger sled, a fish-drying rack.
	_cab(s, a, g, f, -15.0, -10.0, 0.5, Vector3(6.0, 2.6, 3.4), P(s, "teal", "red"))
	_sledge(s, a, -14.0, 11.0, -0.8, 3.6, "drums")
	var rk: Vector3 = G(s, 12.0, 17.5)
	for sd: float in [-1.6, 1.6]:
		TideProps.pipe(a, rk, Basis(Vector3.UP, Y(s, 0.5)), Vector3(sd, -0.2, 0), Vector3(sd, 1.9, 0), 0.06, M("timber2"), 6)
	TideProps.pipe(a, rk, Basis(Vector3.UP, Y(s, 0.5)), Vector3(-1.8, 1.85, 0), Vector3(1.8, 1.85, 0), 0.05, M("timber"), 6)
	for k: int in 6:
		TideProps.box(g, rk, Basis(Vector3.UP, Y(s, 0.5)), Vector3(-1.3 + k * 0.52, 1.55, 0), Vector3(0.12, 0.55, 0.05), M("#9aa8b0"), Vector3(0, 0, 4), 0.02)
	foot(s, rk, 2.0)
	# Ruin: drifts over the ice, a hut's roof torn off lying on the ice.
	for k: int in 6:
		var ang: float = s._rng.randf() * TAU
		var q: Vector3 = lc + Vector3(cos(ang), 0, sin(ang)) * s._rng.randf_range(2.0, lr * 0.7)
		s.bank_snow("ruin", s._lumpy(k % 5, 0.3, 1.5), TidewellEnv._lxf(q, Vector3(0, s._rng.randf() * 360.0, 0), Vector3(s._rng.randf_range(1.5, 3.0), 0.35, s._rng.randf_range(1.0, 2.0))))


# --- Melt Works ------------------------------------------------------------------------------

## The ice-melting plant north of the yard: three tall melt tanks on a concrete plinth with an
## ice hopper and conveyor feeding them, a pipe gallery on trestles to a boiler house with a
## guyed stack, fuel drums and a pumped fuel tank (Rime's ice made rocket fuel).
static func _melt(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var pl: Vector3 = G(s, 0.0, -21.0)
	var bs := Basis(Vector3.UP, Y(s, 0.0))
	TideProps.box(a, pl, bs, Vector3(0, 0.25, 0), Vector3(19.0, 0.6, 6.5), M("concrete"), Vector3.ZERO, 0.1)
	TideProps.box(a, pl, bs, Vector3(0, 0.56, 3.3), Vector3(19.0, 0.06, 0.25), "hazard", Vector3.ZERO, 0.01)
	foot(s, pl, 10.0)
	var cols: Array = [P(s, "#71838b", "#847c73"), P(s, "orange", "teal"), P(s, "#71838b", "#847c73")]
	for i: int in 3:
		var tp: Vector3 = pl + L(s, -6.0 + i * 6.0, 0.0) + Vector3.UP * 0.55
		KitProps.tank(a, Transform3D(bs, tp), 2.4, 7.5, M(cols[i]), a.state)
		TideProps.ladder(a, tp, bs, Vector3(0.82, 0.0, 2.45), Vector3(0.82, 8.29, 2.45), 0.5, Vector3(0, 0, 1), M("steel"))
		TideProps.solid_cyl(s._groups["always"], tp, Basis(), Vector3.ZERO, Vector3(0, 8.2, 0), 2.5)
		s._ice_add("always", s._lumpy(i, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(1.6, 0.4, 1.6)), tp + Vector3(0, 7.9, 0)), s._ice_mat("frost"))
		TideProps.lamp(a, g, tp, bs, Vector3(-0.7, 3.2, 2.32), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
		for side: float in [-1.0, 1.0]:
			TideProps.box(a, tp, bs, Vector3(side * 0.62, 7.99, 0), Vector3(0.16, 0.42, 0.8), M("steel"))
			for y in [1.25, 6.2]:
				var bracket := Vector3(0.82 + side * 0.22, y, 2.29)
				TideProps.box(a, tp, bs, bracket, Vector3(0.07, 0.1, 0.38), M("steel"))
		TideProps.box(a, tp, bs, Vector3(0.82, 8.22, 1.45), Vector3(0.78, 0.14, 1.92), M("steel"))
		# Recessed inspection cover with a dark gasket and locking tabs.
		TideProps.pipe(a, tp, bs, Vector3(0, 1.87, 2.26), Vector3(0, 1.87, 2.48), 0.47, M("dark"), 16)
		TideProps.pipe(a, tp, bs, Vector3(0, 1.87, 2.47), Vector3(0, 1.87, 2.53), 0.39, M("steel"), 16)
		for k in 6:
			var angle := TAU * k / 6
			TideProps.box(a, tp, bs, Vector3(cos(angle) * 0.35, 1.87 + sin(angle) * 0.35, 2.55), Vector3(0.07, 0.07, 0.06), M("dark"), Vector3.ZERO, 0.0)
		var vent := Vector3(0, 0, -1.12)
		TideProps.pipe(a, tp, bs, vent + Vector3.UP * 7.66, vent + Vector3.UP * 8.59, 0.16, M("steel"), 10)
		s._steam_at(tp + bs * vent + Vector3.UP * 8.6, 0.32)
	# Catwalk across the tank tops.
	TideProps.box(a, pl, bs, Vector3(0, 8.77, 0), Vector3(14.6, 0.14, 1.0), M("steel"), Vector3.ZERO, 0.03)
	TideProps.rail(a, pl, bs, [Vector3(-7.3, 8.84, -0.5), Vector3(7.3, 8.84, -0.5)] as Array[Vector3], 0.9, M("ledger"))
	for x in [-6.0, 0.0, 6.0]:
		TideProps.rail(a, pl, bs, [Vector3(maxf(-7.3, x - 4.78), 8.84, 0.5), Vector3(x + 0.43, 8.84, 0.5)] as Array[Vector3], 0.9, M("ledger"))
	# Ice hopper and inclined conveyor from the ice heap to the first tank.
	var hp: Vector3 = G(s, -13.5, -16.0)
	var hbs := Basis(Vector3.UP, Y(s, 0.5))
	for c: int in 4:
		var q := Vector3(1.0 if c % 2 else -1.0, 0, 1.0 if c >= 2 else -1.0) * 1.1
		TideProps.pipe(a, hp, hbs, q + Vector3(0, -0.2, 0), q + Vector3(0, 2.4, 0), 0.1, M("steel"), 6)
	TideProps.box(a, hp, hbs, Vector3(0, 3.0, 0), Vector3(2.8, 1.4, 2.8), M(P(s, "ledger", "orange")), Vector3.ZERO, 0.06)
	s._ice_add("always", s._lumpy(2, 0.35, 1.6), Transform3D(hbs * Basis.from_scale(Vector3(1.2, 0.5, 1.2)), hp + Vector3(0, 3.7, 0)), s._ice_mat("clear"))
	var top: Vector3 = pl + L(s, -7.8, 0.0) + Vector3.UP * 7.5
	# Guide rails and cleats follow the incline with the belt facing up.
	var start := hp + Vector3.UP * 3.0
	var belt := top - start
	var along := belt.normalized()
	var across := along.cross(Vector3.UP).normalized()
	var cb := Transform3D(Basis(across, along, across.cross(along)), start.lerp(top, 0.5))
	a.box(M("dark_rubber"), Vector3(1.0, belt.length(), 0.16), cb)
	for side: float in [-1.0, 1.0]:
		a.box(M("steel"), Vector3(0.12, belt.length(), 0.35), cb.translated_local(Vector3(side * 0.53, 0, 0)))
	for i in range(1, 15):
		a.box(M("steel"), Vector3(0.88, 0.06, 0.09), cb.translated_local(Vector3(0, belt.length() * (i / 15.0 - 0.5), 0.1)), 0.0)
	TideProps.solid_box(s._groups["always"], hp, hbs, Vector3(0, 1.8, 0), Vector3(2.8, 3.6, 2.8))
	foot(s, hp, 2.4)
	# Ice heap the hopper eats from.
	for k: int in 6:
		var q: Vector3 = hp + Vector3(s._rng.randf_range(-3.5, -1.5), -0.3, s._rng.randf_range(-2.0, 2.0))
		s.lay_ice(s._lumpy(k % 5, 0.4, 1.8), TidewellEnv._lxf(q, Vector3(0, s._rng.randf() * 360.0, 0), Vector3(1.2, 0.9, 1.0)), s._ice_mat("clear" if k % 2 else "ice"), true)
	# Boiler house with a guyed stack, pipe gallery on trestles to the tanks.
	_shed(s, a, g, f, 17.0, -6.0, -1.2, Vector3(6.5, 3.6, 4.5), P(s, "#6d7d86", "#7a5038"), P(s, "orange", "cream"))
	var st: Vector3 = G(s, 20.5, -9.5)
	TideProps.box(a, st, Basis(), Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 2.4), M("concrete"), Vector3.ZERO, 0.08)
	TideProps.pipe(a, st, Basis(), Vector3(0, 0.9, 0), Vector3(0, 17.0, 0), 0.65, M("dark"), 16)
	for k: int in 4:
		TideProps.pipe(a, st, Basis(), Vector3(0, 3.0 + k * 3.6, 0), Vector3(0, 3.35 + k * 3.6, 0), 0.72, M(P(s, "orange", "ledger") if k == 3 else "slate"), 16)
	TideProps.pipe(a, st, Basis(), Vector3(0, 17.0, 0), Vector3(0, 17.4, 0), 0.8, M("dark"), 16)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.5
		var gp := Vector3(cos(ang), 0, sin(ang)) * 7.0
		gp.y = s.ground_y(st.x + gp.x, st.z + gp.z) - st.y
		TideProps.pipe(a, st, Basis(), Vector3(0, 13.0, 0), gp, 0.015, M("dark"), 4)
		TideProps.box(a, st, Basis(), gp + Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.5), M("concrete"))
	TideProps.pipe(g, st, Basis(), Vector3(0, 17.4, 0), Vector3(0, 17.6, 0), 0.14, M("lamp_red"), 8)
	s._steam_at(st + Vector3(0, 18.0, 0), 0.5)
	TideProps.solid_cyl(s._groups["always"], st, Basis(), Vector3.ZERO, Vector3(0, 17.0, 0), 1.3)
	foot(s, st, 1.6)
	s.mark_landmark("smokestack", st, 17.5, 3.2)
	_trestle_run(s, a, [[14.5, -8.0], [12.0, -14.0], [6.5, -17.0], [6.5, -18.8]], 2.6, 0.26, P(s, "red", "orange"))
	_trestle_run(s, a, [[15.0, -7.0], [12.5, -13.2], [7.0, -16.2], [7.4, -19.2]], 2.0, 0.18, "cream")
	# Fuel: a horizontal fuel tank, a drum yard, a fuel sledge.
	_tank(s, a, -17.0, 2.0, 1.5, 6.5, 1.25, P(s, "red", "orange"))
	_drums(s, a, r, -13.0, 14.0, 4, "red")
	_drums(s, a, r, -11.0, 16.5, 4, "ledger")
	_drums(s, a, r, 15.5, 12.0, 3, "teal")
	_sledge(s, a, -15.5, 15.0, 0.9, 4.4, "fuel")
	_cab(s, a, g, f, 14.0, 16.5, -2.6, Vector3(6.0, 2.6, 3.2), P(s, "teal", "red"))
	# Future: white cladding on the tanks with cool bands.
	for i: int in 3:
		var tp: Vector3 = pl + bs * Vector3(-6.0 + i * 6.0, 0.55, 0)
		TideProps.pipe(f, tp, Basis(), Vector3(0, 1.0, 0), Vector3(0, 7.0, 0), 2.48, M("white"), 24)
		TideProps.pipe(f, tp, Basis(), Vector3(0, 4.0, 0), Vector3(0, 4.12, 0), 2.52, M("lamp_cool"), 24)


# --- The Borehole ----------------------------------------------------------------------------

## The deep shaft north of the yard under a two-legged headframe with sheave wheels, a winder
## house with its rope run, a cage at the collar; cold mist out of the hole when ruined, a warm
## glow up the shaft when restored.
static func _borehole(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = L(s, 2.0, -23.0)
	var bs := Basis(Vector3.UP, Y(s, 0.0))
	var rr: float = 5.5
	var segs: int = 18
	for k: int in segs:
		var ang: float = TAU * (k + 0.5) / segs
		var p := Vector3(cos(ang), 0, sin(ang)) * (rr + 1.1)
		TideProps.box(a, o, bs, p + Vector3(0, 0.4, 0), Vector3(1.8, 1.2, TAU * (rr + 1.1) / segs + 0.05), M("concrete"), Vector3(0, -rad_to_deg(ang), 0), 0.12)
		TideProps.box(a, o, bs, p + Vector3(0, 1.05, 0) - Vector3(cos(ang), 0, sin(ang)) * 0.7, Vector3(0.4, 0.14, TAU * (rr + 0.4) / segs), "hazard", Vector3(0, -rad_to_deg(ang), 0), 0.03)
	var rp: Array[Vector3] = []
	for k: int in 25:
		var ang: float = TAU * k / 24.0
		rp.append(Vector3(cos(ang), 0, sin(ang)) * (rr + 1.9) + Vector3(0, 1.0, 0))
	TideProps.rail(a, o, bs, rp, 1.0, M("ledger"))
	TideProps.pipe(a, o, bs, Vector3(0, -12.0, 0), Vector3(0, -12.2, 0), rr + 0.2, M("dark"), 28)
	for k: int in 5:
		var y: float = -0.5 - k * 2.2
		for j: int in 20:
			var am: float = TAU * (j + 0.5) / 20.0
			TideProps.box(a, o, bs, Vector3(cos(am), 0, sin(am)) * (rr + 0.1) + Vector3(0, y - 1.0, 0), Vector3(0.3, 2.2, TAU * rr / 20.0 + 0.05), M("concrete" if k < 2 else "dark"), Vector3(0, -rad_to_deg(am), 0), 0.04)
	# Headframe: two A-frame trusses, a sheave deck with two wheels, ropes down the hole.
	var wh: Vector3 = G(s, -17.0, -6.0)
	# Aim the sheave planes at the winder even on mirrored sites.
	var toward := wh - o
	bs = Basis(Vector3.UP, atan2(toward.x, toward.z))
	var ht: float = 17.0
	s.mark_landmark("crane", o, ht + 4.0, 9.6)
	var steel := M("steel")
	var paint := M(P(s, "#a5692f", "#913933"))
	for sd: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(sd * 6.1, 1.0, side * 2.6)
			TideProps.box(a, o, bs, foot, Vector3(1.5, 0.32, 1.35), steel)
			TideProps.truss(a, o, bs, foot, Vector3(sd * 1.4, ht, 0), 1.3, 1.1, paint, 0.16)
	TideProps.box(a, o, bs, Vector3(0, ht + 0.4, 0), Vector3(4.6, 0.8, 2.6), M(P(s, "#683932", "navy")))
	for level: float in [0.06, 0.74]:
		TideProps.box(a, o, bs, Vector3(0, ht + level, 0), Vector3(4.72, 0.13, 2.72), steel)
	for side: float in [-1.0, 1.0]:
		for x: float in [-2.1, -1.45, 0.0, 1.45, 2.1]:
			TideProps.box(a, o, bs, Vector3(x, ht + 0.4, side * 1.31), Vector3(0.11, 0.57, 0.10), steel)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 1.4
	wheel.outer_radius = 1.65
	wheel.rings = 32
	wheel.ring_segments = 8
	var axle_y := ht + 2.65
	TideProps.pipe(a, o, bs, Vector3(-2, axle_y, 0), Vector3(2, axle_y, 0), 0.14, steel, 12)
	for sd: float in [-1.0, 1.0]:
		var hub := Vector3(sd * 1.1, axle_y, 0)
		TideProps.add_mesh(a, M("steel_plain"), wheel, Transform3D(bs * Basis(Vector3.BACK, PI * 0.5), o + bs * hub))
		for spoke: int in 5:
			var ray := Vector3.UP.rotated(Vector3.RIGHT, PI * spoke / 5.0) * 1.48
			TideProps.pipe(a, o, bs, hub - ray, hub + ray, 0.065, paint, 6)
		TideProps.pipe(a, o, bs, hub - Vector3.RIGHT * 0.25, hub + Vector3.RIGHT * 0.25, 0.31, steel, 12)
		var bearing := Vector3(sd * 1.8, axle_y, 0)
		for side: float in [-1.0, 1.0]:
			TideProps.pipe(a, o, bs, Vector3(bearing.x, ht + 0.75, side), bearing, 0.15, steel, 8)
		TideProps.box(a, o, bs, bearing, Vector3(0.34, 0.48, 0.57), paint, Vector3.ZERO, 0.05)
		var drop := hub + Vector3.FORWARD * wheel.outer_radius
		TideProps.pipe(a, o, bs, drop, Vector3(drop.x, -5.0, drop.z), 0.045, M("dark"), 6)
		var roof := Vector3(hub.x, toward.y + 4.1, Vector2(toward.x, toward.z).length())
		var delta := roof - hub
		var angle := atan2(delta.z, delta.y) - acos(wheel.outer_radius / delta.length())
		var tangent := hub + Vector3.UP.rotated(Vector3.RIGHT, angle) * wheel.outer_radius
		TideProps.pipe(a, o, bs, roof, tangent, 0.045, M("dark"), 6)
	TideProps.box(a, o, bs, Vector3(1.0, -3.5, 0), Vector3(1.6, 2.4, 1.6), M("ledger"))
	TideProps.pipe(g, o, bs, Vector3(0, ht + 0.8, 0), Vector3(0, ht + 1.0, 0), 0.2, M("lamp_red"), 8)
	TideProps.lamp(a, g, o, bs, Vector3(0, ht + 0.34, 1.27), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
	# Winder house with a rope run up to the sheaves, a transformer, a tank.
	_shed(s, a, g, f, -17.0, -6.0, 1.0, Vector3(7.0, 4.0, 5.0), P(s, "#6b3a2c", "#4f6470"), P(s, "cream", "ledger"))
	_cab(s, a, g, f, 15.0, 8.0, -1.4, Vector3(6.5, 2.7, 3.4), P(s, "orange", "cream"))
	_tank(s, a, 16.0, -9.0, -0.5, 5.0, 1.0, P(s, "red", "teal"))
	_drums(s, a, r, -15.0, 6.5, 4, "slate")
	_sledge(s, a, -12.5, -14.5, 0.6, 3.8, "crates")
	# Glow up the shaft (restored), mist out of it (always: emits when restored, so the cold
	# mist is a frost cap instead when ruined).
	TideProps.pipe(g, o, bs, Vector3(0, -11.0, 0), Vector3(0, -10.8, 0), rr - 0.5, M("lamp_warm"), 28)
	_light(g, o + Vector3(0, 1.5, 0), 12.0, 2.2)
	s._steam_at(o + Vector3(0, 0.5, 0), rr * 0.6)
	s._ice_add("ruin", s._blob_slab(1, 0.1, 1.0), Transform3D(Basis.from_scale(Vector3(rr * 0.9, 0.3, rr * 0.9)), o + Vector3(0, -1.2, 0)), s._ice_mat("frost"))
	for k: int in 5:
		var ang: float = s._rng.randf() * TAU
		var p := Vector3(cos(ang), 0, sin(ang)) * (rr + 3.8)
		TideProps.box(r, o, Basis(), p + Vector3(0, 0.3, 0), Vector3(1.8, 0.6, 1.4), M("concrete"), Vector3(s._rng.randf_range(-20, 20), s._rng.randf() * 360.0, s._rng.randf_range(-20, 20)), 0.1)
	TideProps.pipe(f, o, bs, Vector3(0, 1.15, 0), Vector3(0, 1.2, 0), rr + 0.45, M("lamp_cool"), 32)
	for k: int in 12:
		var ang: float = TAU * k / 12.0
		TideProps.solid_box(s._groups["always"], o, bs, Vector3(cos(ang), 0, sin(ang)) * (rr + 1.5), Vector3(2.4, 3.0, TAU * (rr + 1.5) / 12.0 + 0.2), Vector3(0, -rad_to_deg(ang), 0))
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 0.5, 0), Vector3(rr * 1.6, 1.0, rr * 1.6), Vector3.ZERO, PhysLayers.WORLD)
	foot(s, o, rr + 3.0)


# --- Glasshouse Ridge ------------------------------------------------------------------------

## One curved, folded blade shared by the restored hotbeds and the domes.
static var _blade: Array = []


static func _leaf_blade() -> Array:
	if not _blade.is_empty():
		return _blade
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for side: float in [1.0, -1.0]:
		var base := vertices.size()
		for row: int in 6:
			var t := row / 5.0
			var width := 0.008 + 0.19 * sin(PI * t)
			var slope := 1.65 - 2.4 * t
			for col: int in 3:
				var x := float(col - 1)
				vertices.append(Vector3(width * x, t * (1.65 - 1.2 * t) + absf(x) * width * 0.38, t))
				normals.append(Vector3(-x * 0.38, 1, -slope).normalized() * side)
				colors.append(Color(0, 0.42 + t * 0.58, 0.5, 0))
				uv.append(Vector2(col * 0.5, t))
				if row > 0 and col > 0:
					var i := base + row * 3 + col
					for tri: Array in [[i - 4, i - 1, i], [i - 4, i, i - 3]]:
						var u: int = tri[0]
						var v: int = tri[1]
						var w: int = tri[2]
						KitMesh._emit_tri(indices, u, v, w, vertices[u], vertices[v], vertices[w], normals[i])
	_blade = [vertices, normals, colors, uv, indices]
	return _blade


static func hotbed_plant(g: KitMesh.Builder, at: Vector3, size: float, phase: float) -> void:
	for i: int in 11:
		var tier := float(i) / 10.0
		var spin := Basis(Vector3.UP, phase + i * 2.4)
		var angle := -0.08 - 0.99 * tier
		var scale := size * (1.0 - 0.22 * tier)
		var blade := spin * Basis(Vector3.RIGHT, angle) * Basis.from_scale(Vector3(scale, scale, scale))
		g.add(M("#325937" if i < 5 else "#659744" if i < 9 else "#9bba62"), _leaf_blade(), Transform3D(blade, at))


## Greenhouse domes kept warm by a spring: a big dome and two small ones on the ridge, a long
## arched glasshouse, the heat main from a wellhead, potting shed, planters. Ruined the panes are
## mostly gone and snow lies inside; restored it is the first green on Rime, warmly lit.
static func _glasshouse(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	s._dome(a, r, g, L(s, -16.0, -9.0), 6.5)
	foot(s, L(s, -16.0, -9.0), 7.0)
	s._dome(a, r, g, L(s, -15.0, 12.0), 4.2)
	foot(s, L(s, -15.0, 12.0), 4.6)
	s._dome(a, r, g, L(s, 14.0, 12.0), 3.4)
	foot(s, L(s, 14.0, 12.0), 3.8)
	# The long glasshouse: arched cream ribs, glazing, a brick-red end wall with a door.
	var gh: Vector3 = G(s, 3.0, -20.0)
	var bs := Basis(Vector3.UP, Y(s, PI if s.variant == 1 else 0.0))
	var ln: float = 14.0
	var w: float = 3.2
	TideProps.box(a, gh, bs, Vector3(0, 0.25, 0), Vector3(ln + 0.6, 0.5, w * 2.0 + 0.6), M("concrete"), Vector3.ZERO, 0.08)
	var n: int = 9
	for k: int in n:
		var x: float = -ln * 0.5 + k * ln / (n - 1)
		var prev := Vector3(x, 0.5, -w)
		for j: int in range(1, 9):
			var t: float = PI * float(j) / 8.0
			var q := Vector3(x, 0.5 + sin(t) * w * 1.05, -cos(t) * w)
			TideProps.pipe(a, gh, bs, prev, q, 0.08, M("cream"), 6)
			prev = q
	TideProps.pipe(a, gh, bs, Vector3(-ln * 0.5, 0.5 + w * 1.05, 0), Vector3(ln * 0.5, 0.5 + w * 1.05, 0), 0.08, M("cream"), 6)
	# Single-sided panes between ribs, with matching longitudinal seals.
	var from := Vector3(0, 0.5, -w)
	var end := ln * 0.5
	var pane_color := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	var pane_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.UP])
	for j: int in range(1, 9):
		var t := PI * j / 8.0
		var to := Vector3(0, 0.5 + sin(t) * w * 1.05, -cos(t) * w)
		var along := from.direction_to(to)
		var panel := Basis(Vector3.RIGHT, along, Vector3.RIGHT.cross(along))
		g.add("glasshouse", KitMesh.quad(Vector2(ln, from.distance_to(to))), Transform3D(bs * panel, gh + bs * from.lerp(to, 0.5)))
		# Close both gables behind the insulated panels, including the corners.
		for side: float in [-1.0, 1.0]:
			var face := Vector3.RIGHT * side
			var corners := PackedVector3Array([Vector3(0, 0.5, 0), from, to])
			var normals := PackedVector3Array([face, face, face])
			var indices := PackedInt32Array()
			KitMesh._emit_tri(indices, 0, 1, 2, corners[0], from, to, face)
			g.add("glasshouse", [corners, normals, pane_color, pane_uv, indices], Transform3D(bs, gh + bs * face * (end - 0.08)))
		if j != 5:
			TideProps.pipe(a, gh, bs, from - Vector3.RIGHT * end, from + Vector3.RIGHT * end, 0.042, M("steel"), 6)
		from = to
	for k: int in 2:
		TideProps.box(g, gh, bs, Vector3(0, 0.62, -1.4 + k * 2.8), Vector3(ln - 1.0, 0.25, 1.4), M("timber"), Vector3.ZERO, 0.03)
		TideProps.box(g, gh, bs, Vector3(0, 0.75, -1.4 + k * 2.8), Vector3(ln - 1.2, 0.08, 1.23), M("soil"))
		for j: int in 10:
			var sc: float = s._rng.randf_range(0.4, 0.75)
			hotbed_plant(g, gh + bs * Vector3(-ln * 0.45 + j * ln * 0.1, 0.78, -1.4 + k * 2.8), sc * 1.66, j + k * 0.6)
	for k: int in 4:
		TideProps.box(r, gh, bs, Vector3(s._rng.randf_range(-ln * 0.4, ln * 0.4), 0.5 + w * 0.8, s._rng.randf_range(-1.5, 1.5)), Vector3(1.4, 0.04, 1.1), "glasshouse", Vector3(s._rng.randf_range(-30, 30), 0, s._rng.randf_range(-30, 30)), 0.01)
		TideProps.add_mesh(r, M("snow"), s._lumpy(k, 0.3, 1.5), TidewellEnv._lxf(gh + bs * Vector3(-ln * 0.35 + k * ln * 0.22, 0.5, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(1.8, 0.5, 1.6)))
	var steel := M("steel")
	var frame := M(P(s, "#863f30", "#465463"))
	# Stepped infill follows the arch. Leave the outer bays glazed.
	for side: float in [-1.0, 1.0]:
		for k: int in range(-5, 6):
			var z := k * 0.4
			var h := w * 1.05 * sqrt(1.0 - pow((absf(z) + 0.18) / w, 2.0)) - 0.05
			TideProps.box(a, gh, bs, Vector3(side * (end + 0.035), 0.49 + h * 0.5, z), Vector3(0.18, h, 0.399), frame, Vector3.ZERO, 0.012)
		for edge: float in [-1.0, 1.0]:
			TideProps.box(a, gh, bs, Vector3(side * end, 1.65, edge * 2.19), Vector3(0.22, 2.32, 0.09), steel)
	TideProps.box(a, gh, bs, Vector3(end + 0.18, 1.62, 0), Vector3(0.17, 2.28, 1.5), steel)
	TideProps.box(a, gh, bs, Vector3(end + 0.27, 1.61, 0), Vector3(0.09, 2.17, 1.28), M("navy"))
	TideProps.box(a, gh, bs, Vector3(end + 0.32, 2.05, 0), Vector3(0.05, 0.72, 0.94), M("dark"))
	TideProps.box(g, gh, bs, Vector3(end + 0.36, 2.05, 0), Vector3(0.04, 0.59, 0.81), M("lamp_warm"))
	TideProps.box(a, gh, bs, Vector3(end + 0.36, 1.48, 0.48), Vector3(0.08, 0.34, 0.05), M("steel"))
	TideProps.box(a, gh, bs, Vector3(end + 0.39, 2.05, 0), Vector3(0.05, 0.59, 0.045), steel)
	for k: int in 3:
		TideProps.box(a, gh, bs, Vector3(end + 0.43 + k * 0.28, 0.44 - 0.16 * k, 0), Vector3(0.3, 0.12, 1.7), steel, Vector3.ZERO, 0.015)
	for side: float in [-1.0, 1.0]:
		TideProps.pipe(a, gh, bs, Vector3(end + 0.3, 0.38, side * 0.72), Vector3(end + 1.1, 0.0, side * 0.72), 0.075, steel, 6)
		TideProps.box(a, gh, bs, Vector3(end + 0.15, 1.66, side * 1.44), Vector3(0.1, 1.3, 0.97), steel)
		for k: int in 7:
			TideProps.box(a, gh, bs, Vector3(end + 0.23, 1.15 + k * 0.16, side * 1.44), Vector3(0.13, 0.06, 0.86), M("cream"), Vector3(0, 0, -18), 0.01)
	TideProps.lamp(a, g, gh, bs, Vector3(end + 0.1, 2.93, 0), Vector3.RIGHT, steel, M("lamp_warm"))
	# Grow lamps over both beds: at night the house glows from inside, not only from the moon.
	for sd: float in [-1.0, 1.0]:
		TideProps.box(g, gh, bs, Vector3(0, 2.62, sd * 1.4), Vector3(ln - 2.0, 0.07, 0.16), M("lamp_warm"), Vector3.ZERO, 0.02)
	_light(g, gh + Vector3(0, 2.2, 0), 12.0, 4.0)
	TideProps.solid_box(s._groups["always"], gh, bs, Vector3(0, w * 0.5 + 0.5, 0), Vector3(ln + 0.6, w + 1.0, w * 2.0))
	foot(s, gh, ln * 0.55)
	# Spring wellhead and its lagged heat main to the domes, on trestles.
	var wh: Vector3 = G(s, 17.0, -5.0)
	TideProps.box(a, wh, Basis(), Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 2.2), M("concrete"))
	TideProps.flanged_pipe(a, wh, Basis(), Vector3(0, 0.8, 0), Vector3(0, 2.6, 0), 0.32, M(P(s, "red", "teal")))
	TideProps.pipe(a, wh, Basis(), Vector3(0, 2.6, 0), Vector3(0, 2.75, 0), 0.5, M("ledger"), 14)
	TideProps.solid_box(s._groups["always"], wh, Basis(), Vector3(0, 1.3, 0), Vector3(2.2, 2.6, 2.2))
	foot(s, wh, 1.8)
	s._steam_at(wh + Vector3(0, 3.0, 0), 0.4)
	_water_tank(s, a, r, g, f, 20.5, -9.5, P(s, "teal", "cream"), true)
	_trestle_run(s, a, [[16.0, -6.5], [13.0, -14.0], [10.5, -18.0]], 1.2, 0.2, "cream")
	_trestle_run(s, a, [[-3.5, -21.0], [-9.5, -15.5], [-11.0, -12.0]], 1.2, 0.2, "cream")
	_shed(s, a, g, f, 16.5, 4.0, -1.6, Vector3(4.0, 2.6, 3.2), P(s, "olive", "plum"), "cream")  # potting shed
	_cab(s, a, g, f, -18.5, 3.0, 1.4, Vector3(6.0, 2.6, 3.2), P(s, "cream", "teal"))
	for k: int in 3:
		var q: Vector3 = G(s, -4.0 + k * 3.0, -13.5)
		if not s._on_deck(q):
			KitProps.planter(g, Transform3D(bs, q), 2.4, "restored")
			KitProps.planter(r, Transform3D(bs, q), 2.4, "broken")
	var cr: Array[Transform3D] = []
	for k: int in 6:
		var q: Vector3 = G(s, 12.0 + s._rng.randf_range(-2.0, 2.0), 6.5 + s._rng.randf_range(-1.5, 1.5))
		cr.append(Transform3D(Basis(Vector3.UP, s._rng.randf() * TAU), q))
	s._scatter_models(["seeding_tray_01", "watering_can_metal_01", "compost_bag_02"], cr, s._groups["green"], 120.0)


# --- Snowcat Depot ---------------------------------------------------------------------------

## The Last Snowcat: the depot's one cat that still ran, left up on the inspection ramp (two
## track beams on legs, a drive-up ramp at one end), under the depot's tall pennant mast with its
## number plate and lamp. The mast is what shows from across the ice; the cat on the ramp is
## what it marks.
static func _last_snowcat(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder, x: float, z: float) -> void:
	var lc: Vector3 = G(s, x, z)
	var cb := Basis(Vector3.UP, Y(s, 0.0))
	var mb: GDScript = load(MORE_PATH)
	var dk: float = 1.55  # the track beams' top
	var ln: float = 5.0
	var frame: String = M("#c9a227")
	TideProps.box(a, lc, cb, Vector3(0, 0.02, 0.9), Vector3(4.6, 0.3, ln + 4.4), M("concrete"), Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		# A track beam, its three legs, the drive-up ramp, a wheel stop.
		TideProps.box(a, lc, cb, Vector3(sd * 1.15, dk - 0.13, 0), Vector3(0.95, 0.26, ln), frame, Vector3.ZERO, 0.04)
		TideProps.box(a, lc, cb, Vector3(sd * 1.15, dk + 0.01, 0), Vector3(0.8, 0.03, ln - 0.1), M("steel"), Vector3.ZERO, 0.0)
		TideProps.box(a, lc, cb, Vector3(sd * 1.64, dk - 0.13, 0), Vector3(0.03, 0.2, ln), "hazard", Vector3.ZERO, 0.0)
		for k: int in 3:
			var lz: float = (k - 1) * (ln * 0.5 - 0.3)
			TideProps.box(a, lc, cb, Vector3(sd * 1.15, (dk - 0.26) * 0.5 + 0.1, lz), Vector3(0.28, dk - 0.3, 0.28), frame, Vector3.ZERO, 0.03)
			TideProps.box(a, lc, cb, Vector3(sd * 1.15, 0.2, lz), Vector3(0.6, 0.08, 0.6), M("steel"), Vector3.ZERO, 0.01)
		a.rod(frame, lc + cb * Vector3(sd * 1.15, 0.3, -ln * 0.5 + 0.3), lc + cb * Vector3(sd * 1.15, dk - 0.3, 0), 0.06, 5)
		var rl: float = 3.6
		var tilt: float = rad_to_deg(atan2(dk - 0.2, rl))
		TideProps.box(a, lc, cb, Vector3(sd * 1.15, (dk + 0.2) * 0.5 - 0.1, ln * 0.5 + rl * 0.5 - 0.05), Vector3(0.95, 0.16, rl + 0.25), frame, Vector3(tilt, 0, 0), 0.03)
		for k: int in 6:
			TideProps.box(a, lc, cb, Vector3(sd * 1.15, dk - 0.08 - (k + 0.5) * (dk - 0.2) / 6.0 + 0.1, ln * 0.5 + (k + 0.5) * rl / 6.0), Vector3(0.9, 0.05, 0.08), M("steel"), Vector3(tilt, 0, 0), 0.0)
		TideProps.box(a, lc, cb, Vector3(sd * 1.15, dk + 0.14, -ln * 0.5 + 0.12), Vector3(0.9, 0.26, 0.2), M("red"), Vector3.ZERO, 0.04)
		TideProps.box(g, lc, cb, Vector3(sd * 0.66, dk - 0.2, 0), Vector3(0.04, 0.05, ln - 0.6), M("lamp_warm"), Vector3.ZERO, 0.0)
		TideProps.box(f, lc, cb, Vector3(sd * 1.66, dk - 0.26, 0), Vector3(0.03, 0.04, ln), M("lamp_cool"), Vector3.ZERO, 0.0)
		mb.call("_icicles", s, "ruin", lc + cb * Vector3(sd * 1.6, dk - 0.26, -ln * 0.5 + 0.2), lc + cb * Vector3(sd * 1.6, dk - 0.26, ln * 0.5 - 0.2), 9, 0.3, 1.1)
	for cz: float in [-ln * 0.5 + 0.3, ln * 0.5 - 0.3]:
		TideProps.box(a, lc, cb, Vector3(0, dk - 0.36, cz), Vector3(2.3, 0.14, 0.2), frame, Vector3.ZERO, 0.02)
	# A drip tray and a trolley jack left in the pit between the beams.
	TideProps.box(a, lc, cb, Vector3(0, 0.22, 0.4), Vector3(1.1, 0.1, 1.6), M("dark"), Vector3.ZERO, 0.02)
	TideProps.box(a, lc, cb, Vector3(0.1, 0.36, -1.3), Vector3(0.5, 0.3, 1.0), M("red"), Vector3(0, 12.0, 0), 0.05)
	s._snowcat(a, g, Vector3(lc.x, dk + 0.03, lc.z), Y(s, PI), P(s, "ledger", "teal"))
	TideProps.box(g, lc, cb, Vector3(0, dk + 2.08, 0.6 + 1.03), Vector3(1.7, 0.6, 0.03), M("glass_lit"), Vector3.ZERO, 0.0)
	TideProps.add_mesh(r, M("snow"), s._lumpy(2, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(1.1, 0.32, 1.1)), lc + cb * Vector3(0.1, dk + 2.75, 0.6)))
	TideProps.add_mesh(r, M("snow"), s._lumpy(4, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(0.9, 0.26, 0.8)), lc + cb * Vector3(-0.2, dk + 1.6, -1.2)))
	TideProps.solid_box(s._groups["always"], lc, cb, Vector3(0, dk * 0.5, 0), Vector3(3.3, dk, ln))
	TideProps.solid_box(s._groups["always"], lc, cb, Vector3(0, dk * 0.5, ln * 0.5 + 1.8), Vector3(3.3, dk, 3.6))
	foot(s, lc + cb * Vector3(0, 0, 0.9), 4.8)
	# The pennant mast at the ramp's yard-side corner: a banded tube on a concrete block, the
	# depot's round number plate, a long pennant, a lamp.
	var mp: Vector3 = lc + cb * Vector3(-2.9, 0, -2.6)
	mp.y = s.ground_y(mp.x, mp.z)
	var mh: float = 12.0
	TideProps.box(a, mp, cb, Vector3(0, 0.3, 0), Vector3(1.3, 1.0, 1.3), M("concrete"), Vector3.ZERO, 0.08)
	for k: int in 6:
		var ya: float = 0.8 + k * (mh - 0.8) / 6.0
		var yb: float = 0.8 + (k + 1) * (mh - 0.8) / 6.0
		TideProps.pipe(a, mp, cb, Vector3(0, ya, 0), Vector3(0, yb, 0), lerpf(0.2, 0.11, (k + 0.5) / 6.0), M(P(s, "ledger", "teal")) if k % 2 == 0 else M("#eef1f1"), 10)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.6
		var gd := Vector3(cos(ang), 0, sin(ang)) * 3.4
		gd.y = s.ground_y(mp.x + gd.x, mp.z + gd.z) - mp.y + 0.1
		a.rod(M("dark"), mp + Vector3(0, mh * 0.7, 0), mp + gd, 0.016, 3)
	var pb := Basis(Vector3.UP, atan2(-mp.x, -mp.z))  # the plate faces the yard
	TideProps.pipe(a, mp, pb, Vector3(0, mh - 3.4, 0.14), Vector3(0, mh - 3.4, 0.24), 1.15, M("#eef1f1"), 24)
	TideProps.pipe(a, mp, pb, Vector3(0, mh - 3.4, 0.16), Vector3(0, mh - 3.4, 0.22), 1.27, M(P(s, "ledger", "teal")), 24)
	TideProps.decal(a, mp, pb, Vector3(0, mh - 3.4, 0.25), Vector3.BACK, 1.3, 1.3, "num_03")
	TideProps.pipe(a, mp, pb, Vector3(0, mh - 3.4, -0.14), Vector3(0, mh - 3.4, -0.24), 1.15, M("#eef1f1"), 24)
	# The pennant: stiff with ice and hanging when ruined, flying when restored.
	for k: int in 4:
		g.rod(M("#c9772e" if k % 2 == 0 else "#eef1f1"), mp + pb * Vector3(0.15 + k * 0.6, mh - 0.6 - k * 0.05, 0), mp + pb * Vector3(0.75 + k * 0.6, mh - 0.65 - k * 0.05, 0), 0.3 - k * 0.06, 8)
		r.rod(M("#c9772e" if k % 2 == 0 else "#eef1f1"), mp + pb * Vector3(0.2 + k * 0.04, mh - 0.6 - k * 0.55, 0), mp + pb * Vector3(0.24 + k * 0.04, mh - 1.15 - k * 0.55, 0), 0.26 - k * 0.05, 8)
	TideProps.pipe(a, mp, cb, Vector3(0, mh, 0), Vector3(0, mh + 0.3, 0), 0.16, M("dark"), 8)
	TideProps.pipe(g, mp, cb, Vector3(0, mh + 0.3, 0), Vector3(0, mh + 0.62, 0), 0.2, M("lamp_warm"), 10)
	TideProps.pipe(a, mp, cb, Vector3(0, mh + 0.62, 0), Vector3(0, mh + 0.7, 0), 0.26, M("red"), 10)
	mb.call("_ring", f, M("lamp_cool"), mp + Vector3(0, mh - 3.4, 0) + pb * Vector3(0, 0, 0.26), pb * Vector3.BACK, 1.3, 0.03, 24)
	mb.call("_frost", s, "ruin", mp + pb * Vector3(-0.5, mh - 3.0, 0.2), Vector3(0.6, 0.7, 0.35), 2)
	mb.call("_icicles", s, "ruin", mp + pb * Vector3(-1.0, mh - 4.4, 0.2), mp + pb * Vector3(1.0, mh - 4.4, 0.2), 6, 0.4, 1.4)
	_light(g, mp + Vector3(0, 4.5, 0) + pb * Vector3(0, 0, 1.5), 10.0, 1.6)
	TideProps.solid_cyl(s._groups["always"], mp, Basis(), Vector3.ZERO, Vector3(0, mh, 0), 0.7)
	foot(s, mp, 1.5)
	s.mark_landmark("old_bus", mp, mh + 0.7, 2.4)

## A three-bay vehicle shed north of the yard (corrugated walls, roller doors, one bay open with
## a snowcat inside), more snowcats parked, a fuel pump island with a canopy, plough blades,
## spare tracks, a tyre stack and a workbench.
static func _depot(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = G(s, 0.0, -22.0)
	var bs := Basis(Vector3.UP, Y(s, 0.0))
	var w: float = 21.0
	var d: float = 9.0
	var h: float = 6.0
	var wall: String = M(P(s, "#7b8a94", "#9a6a4c"))
	TideProps.box(a, o, bs, Vector3(0, 0.1, 0), Vector3(w + 0.6, 0.2, d + 0.6), M("concrete"), Vector3.ZERO, 0.05)
	TideProps.side_wall(a, o, bs, Vector3(0, 0.2, -d * 0.5), Vector3(0, 0, -1), w, h, wall, {"panel": Vector2(0.6, h - 0.2)})
	for sd: float in [-1.0, 1.0]:
		TideProps.side_wall(a, o, bs, Vector3(sd * w * 0.5, 0.2, 0), Vector3(sd, 0, 0), d, h, wall, {"panel": Vector2(0.6, h - 0.2)})
	# A recessed service lane between the two closed bays. Guard rails
	# on either side of the plough mark the edge of the solid workshop.
	var bw: float = w / 3.0
	var steel := M("steel")
	var oxide := M(P(s, "#a64c28", "#96412d"))
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(sd * bw, 3.1, -0.1), Vector3(bw, 5.8, d - 0.5), M("dark"))
		for z: float in [-3.8, -0.8, 2.2]:
			TideProps.box(a, o, bs, Vector3(sd * 3.36, 3.1, z), Vector3(0.25, 5.8, 0.2), steel)
			TideProps.box(g, o, bs, Vector3(sd * 3.2, 3.2, z), Vector3(0.07, 1.25, 0.1), M("lamp_warm"))
		for x: float in [1.9, 3.1]:
			TideProps.pipe(a, o, bs, Vector3(sd * x, 0.2, 4.35), Vector3(sd * x, 1.23, 4.35), 0.065, steel, 8)
		for y: float in [0.65, 1.22]:
			TideProps.pipe(a, o, bs, Vector3(sd * 1.9, y, 4.35), Vector3(sd * 3.1, y, 4.35), 0.055, M("orange"), 8)
	_light(g, o + bs * Vector3(0, 3.25, 3.4), 5.0, 1.35)
	for k: int in 4:
		var post_x := -w * 0.5 + k * bw
		TideProps.box(a, o, bs, Vector3(post_x, 3.2, 4.5), Vector3(0.5, h, 0.5), oxide, Vector3.ZERO, 0.06)
		TideProps.box(a, o, bs, Vector3(post_x, 0.64, 4.5), Vector3(0.57, 0.88, 0.57), steel, Vector3.ZERO, 0.03)
	for k: int in 3:
		var x: float = (k - 1) * bw
		var sill := 3.6 if k == 1 else 0.2
		TideProps.side_wall(a, o, bs, Vector3(x, sill, 4.35), Vector3.BACK, bw - 0.5, 5.2 - sill, M("#88969a"), {"panel": Vector2(bw - 0.5, 0.3)})
		TideProps.box(a, o, bs, Vector3(x, sill, 4.35), Vector3(bw - 0.5, 0.13, 0.24), steel)
		TideProps.box(a, o, bs, Vector3(x, 5.7, 4.5), Vector3(bw - 0.5, 1.0, 0.5), M("#38444c"))
		TideProps.decal(a, o, bs, Vector3(x, 5.65, 4.77), Vector3.BACK, 0.7, 0.7, "num_0%d" % (k + 1))
		TideProps.lamp(a, g, o, bs, Vector3(x - 2.65, 5.65, 4.75), Vector3.BACK, steel, M("lamp_warm"))
	TideProps.box(a, o, bs, Vector3(0, 6.14, 0), Vector3(w, 0.16, d), steel)
	for sd: float in [-1.0, 1.0]:
		var pitch := Vector3(sd * 9.0, 0, 0)
		TideProps.box(a, o, bs, Vector3(0, 6.55, sd * 2.34), Vector3(w + 1.0, 0.2, 5.04), oxide, pitch, 0.05)
		TideProps.box(a, o, bs, Vector3(0, 6.75, sd * 2.27), Vector3(w + 0.88, 0.24, 4.82), M("snow"), pitch, 0.1)
	TideProps.pipe(a, o, bs, Vector3(-6.3, 6.2, -2.7), Vector3(-6.3, 8.4, -2.7), 0.18, steel, 12)
	TideProps.pipe(a, o, bs, Vector3(-6.3, 8.38, -2.7), Vector3(-6.3, 8.5, -2.7), 0.32, steel, 12)
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, h * 0.5, -0.3), Vector3(w, h + 0.4, d - 0.6))
	foot(s, o, 11.0)
	# The open bay's snowcat (half in) and two parked out front / to the side.
	var parked := o + bs * Vector3(0, 0, 2.6)
	# _snowcat adds local terrain height. Seat the tracks on the level slab.
	parked.y += 0.2 - s.ground_y(parked.x, parked.z)
	s._snowcat(a, g, parked, Y(s, 0.0), P(s, "orange", "red"))
	_last_snowcat(s, a, r, g, f, 16.5, 4.5)
	s._snowcat(a, g, L(s, -14.5, 14.0), Y(s, -0.6), P(s, "red", "ledger"))
	foot(s, L(s, -14.5, 14.0), 2.6)
	# Fuel island: a concrete plinth, two pumps, a canopy on posts, a hose.
	var fi: Vector3 = G(s, -16.0, 5.0)
	var fbs := Basis(Vector3.UP, Y(s, 1.2))
	TideProps.box(a, fi, fbs, Vector3(0, 0.15, 0), Vector3(5.0, 0.3, 2.0), M("concrete"), Vector3.ZERO, 0.06)
	TideProps.box(a, fi, fbs, Vector3(0, 0.31, 0), Vector3(5.0, 0.03, 0.2), "hazard", Vector3.ZERO, 0.01)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, fi, fbs, Vector3(sd * 1.2, 1.15, 0), Vector3(0.8, 1.7, 0.55), M(P(s, "red", "teal")), Vector3.ZERO, 0.08)
		TideProps.box(a, fi, fbs, Vector3(sd * 1.2, 1.5, 0.29), Vector3(0.5, 0.35, 0.03), M("glass"), Vector3.ZERO, 0.01)
		TideProps.box(g, fi, fbs, Vector3(sd * 1.2, 1.5, 0.31), Vector3(0.45, 0.3, 0.02), M("lamp_warm"), Vector3.ZERO, 0.005)
		a.rod(M("dark"), fi + fbs * Vector3(sd * 1.2 + 0.35, 1.3, 0.2), fi + fbs * Vector3(sd * 1.2 + 0.5, 0.35, 0.8), 0.03, 4)
		for z: float in [-0.8, 0.8]:
			TideProps.pipe(a, fi, fbs, Vector3(sd * 2.2, 0.3, z), Vector3(sd * 2.2, 3.6, z), 0.08, M("steel"), 6)
	TideProps.box(a, fi, fbs, Vector3(0, 3.75, 0), Vector3(5.6, 0.3, 2.8), M(P(s, "cream", "ledger")), Vector3.ZERO, 0.06)
	TideProps.add_mesh(a, M("snow"), s._lumpy(1, 0.2, 1.2), Transform3D(fbs * Basis.from_scale(Vector3(2.4, 0.2, 1.1)), fi + Vector3(0, 3.95, 0)))
	TideProps.lamp(a, g, fi, fbs, Vector3(0, 3.55, 1.2), Vector3(0, 0, 1), M("steel"), M("lamp_warm"))
	TideProps.solid_box(s._groups["always"], fi, fbs, Vector3(0, 1.0, 0), Vector3(5.0, 2.0, 1.2))
	foot(s, fi, 3.0)
	_tank(s, a, -19.5, 10.5, 0.4, 5.5, 1.1, P(s, "ledger", "red"))
	# Plough blades leaning and lying, spare tracks, tyres, a workbench.
	for k: int in 3:
		var q: Vector3 = G(s, 13.0 + k * 2.4, -9.0 - k * 0.8)
		TideProps.box(a, q, Basis(Vector3.UP, Y(s, 0.4 + k * 0.2)), Vector3(0, 0.55, 0), Vector3(3.0, 1.0, 0.2), M(["ledger", "orange", "ledger"][k]), Vector3(-25.0 + k * 10.0, 0, 0), 0.06)
		TideProps.box(a, q, Basis(Vector3.UP, Y(s, 0.4 + k * 0.2)), Vector3(0, 0.1, 0.3), Vector3(3.0, 0.12, 0.3), M("steel"), Vector3.ZERO, 0.03)
	foot(s, G(s, 15.4, -9.8), 3.6)
	for k: int in 2:
		var q: Vector3 = G(s, -12.0 + k * 1.2, -11.0)
		TideProps.box(a, q, Basis(Vector3.UP, Y(s, 0.2)), Vector3(0, 0.1 + k * 0.2, 0), Vector3(0.8, 0.18, 4.2), M("dark"), Vector3.ZERO, 0.06)
	var tyres: Array[Transform3D] = []
	for k: int in 5:
		var q: Vector3 = G(s, 11.0, 16.0) + Vector3(0, k * 0.28, 0)
		tyres.append(Transform3D(Basis(Vector3.UP, k * 0.6), q))
	s._scatter_models(["old_tyre"], tyres, s._groups["always"], 160.0)
	var wb: Vector3 = G(s, 8.0, -15.0)
	TideProps.box(a, wb, bs, Vector3(0, 0.9, 0), Vector3(2.6, 0.1, 0.9), M("timber"), Vector3.ZERO, 0.02)
	for sx: float in [-1.15, 1.15]:
		TideProps.box(a, wb, bs, Vector3(sx, 0.45, 0), Vector3(0.1, 0.9, 0.8), M("steel"))
	var tools: Array[Transform3D] = [Transform3D(bs, wb + Vector3(0, 0.95, 0)), Transform3D(bs, wb + bs * Vector3(1.5, 0, 0.4))]
	s._scatter_models(["metal_toolbox", "tire_pump"], tools, s._groups["always"], 120.0)
	foot(s, wb, 1.6)
	# Future: white shed front with a cool strip.
	TideProps.box(f, o, bs, Vector3(0, h + 0.05, d * 0.5 + 0.3), Vector3(w + 0.4, 0.5, 0.2), M("white"), Vector3.ZERO, 0.05)
	TideProps.box(f, o, bs, Vector3(0, h - 0.1, d * 0.5 + 0.42), Vector3(w + 0.3, 0.05, 0.03), M("lamp_cool"), Vector3.ZERO, 0.01)


# --- Relay Ridge -----------------------------------------------------------------------------

## The radio relay on its ridge: a big dish on a plinth up on a raised ice knoll, a tall guyed
## lattice mast with a beacon, the equipment hut with racks and an aircon box, cable drums and a
## cable trench, solar panels when restored.
static func _relay(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	# The knoll: a terraced concrete plinth under the dish, ice boulders banked round it.
	var dk: Vector3 = G(s, -16.0, -15.0)
	TideProps.box(a, dk, Basis(Vector3.UP, Y(s, 0.3)), Vector3(0, 0.6, 0), Vector3(9.0, 1.4, 9.0), M("concrete"), Vector3.ZERO, 0.15)
	TideProps.box(a, dk, Basis(Vector3.UP, Y(s, 0.3)), Vector3(0, 1.5, 0), Vector3(6.0, 0.6, 6.0), M("concrete"), Vector3.ZERO, 0.1)
	TideProps.add_mesh(a, M("snow"), s._lumpy(4, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(4.5, 0.5, 3.5)), dk + Vector3(-1.5, 1.2, 1.0)))
	for k: int in 9:
		var ang: float = TAU * k / 9.0 + s._rng.randf_range(-0.2, 0.2)
		var q: Vector3 = dk + Vector3(cos(ang), 0, sin(ang)) * s._rng.randf_range(5.8, 7.0)
		var sc: float = s._rng.randf_range(1.0, 2.0)
		s.lay_ice(s._lumpy(k % 5, 0.4, 1.8), TidewellEnv._lxf(q + Vector3(0, -0.3, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(sc * 1.3, sc * 0.8, sc)), s._ice_mat("frost" if k % 2 else "ice"), true)
	var dt := Transform3D(Basis(Vector3.UP, Y(s, 2.4)), dk + Vector3(0, 1.8, 0))
	KitProps.dish(a, dt, 4.2, "repaired", true)
	var deck := Basis(Vector3.UP, Y(s, 0.3))
	TideProps.pipe(a, dk, deck, Vector3(2.8, 1.7, 2.8), Vector3(2.8, 2.68, 2.8), 0.07, M("steel"), 8)
	TideProps.lamp(a, g, dk, Basis(Vector3.UP, Y(s, 0.3)), Vector3(2.8, 2.6, 2.8), Vector3(0.7, 0, 0.7), M("steel"), M("lamp_warm"))
	TideProps.solid_box(s._groups["always"], dk, Basis(Vector3.UP, Y(s, 0.3)), Vector3(0, 1.0, 0), Vector3(9.0, 2.2, 9.0))
	TideProps.solid_cyl(s._groups["always"], dk, Basis(), Vector3(0, 1.8, 0), Vector3(0, 8.0, 0), 2.2)
	foot(s, dk, 7.0)
	# Tall lattice mast with a beacon; a second small antenna on the hut.
	var mp: Vector3 = L(s, 16.0, -11.0)
	s._mast(a, g, mp, 24.0)
	# What makes it the Relay Mast: three white relay drums at different heights looking out
	# over the ice, a work platform under each, a red marker lamp beside each (restored).
	var mo: Vector3 = G(s, 16.0, -11.0)
	for k: int in 3:
		var ry: float = [10.0, 15.0, 19.6][k]
		var ang: float = Y(s, [0.7, 2.8, 4.6][k])
		var dir := Vector3(cos(ang), 0, sin(ang))
		var rr: float = lerpf(0.72, 0.36, ry / 24.0) + 0.12
		var dr: float = 1.15 - k * 0.18
		TideProps.pipe(a, mo, Basis(), Vector3(0, ry - dr - 0.2, 0), Vector3(0, ry - dr - 0.12, 0), rr + 1.0, M("steel"), 12)
		TideProps.pipe(a, mo, Basis(), dir * rr + Vector3(0, ry, 0), dir * (rr + 0.3) + Vector3(0, ry, 0), 0.1, M("steel"), 6)
		TideProps.pipe(a, mo, Basis(), dir * (rr + 0.3) + Vector3(0, ry, 0), dir * (rr + 0.85) + Vector3(0, ry, 0), dr, M("#eef1f1"), 20)
		TideProps.pipe(a, mo, Basis(), dir * (rr + 0.85) + Vector3(0, ry, 0), dir * (rr + 0.9) + Vector3(0, ry, 0), dr + 0.05, M("#8794a0"), 20)
		TideProps.pipe(g, mo, Basis(), dir * -rr + Vector3(0, ry + 0.2, 0), dir * -rr + Vector3(0, ry + 0.4, 0), 0.09, M("lamp_red"), 6)
		TideProps.pipe(f, mo, Basis(), dir * (rr + 0.9) + Vector3(0, ry, 0), dir * (rr + 0.93) + Vector3(0, ry, 0), dr * 0.35, M("lamp_cool"), 12)
		s._ice_add("ruin", s._lumpy(k, 0.3, 1.5), Transform3D(Basis.from_scale(Vector3(dr * 0.8, 0.3, dr * 0.6)), mo + dir * (rr + 0.55) + Vector3(0, ry + dr, 0)), s._ice_mat("frost"))
	s.mark_landmark("radio_mast", mp, 24.0, 2.5)
	foot(s, mp, 2.0)
	# Equipment hut: cabin with an aircon box, cable trays to the dish and mast.
	_cab(s, a, g, f, 16.0, 8.0, -1.3, Vector3(6.5, 2.8, 3.6), P(s, "cream", "orange"))
	_cab(s, a, g, f, -15.0, 10.0, 1.7, Vector3(5.0, 2.6, 3.2), P(s, "teal", "navy"))
	var ac: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, Y(s, -1.3)), G(s, 19.2, 5.5))]
	s._scatter_models(["exterior_aircon_unit"], ac, s._groups["always"], 160.0)
	_trestle_run(s, a, [[14.0, 5.5], [15.5, -8.5]], 0.9, 0.12, "dark")
	_trestle_run(s, a, [[-13.0, 7.5], [-12.5, -9.0]], 0.9, 0.12, "dark")
	# Cable drums, a reel trailer, a generator.
	_spool(s, a, 9.5, -14.5, 0.4, 1.1, "dark")
	_spool(s, a, 12.0, -16.0, 0.9, 0.9, "red")
	_spool(s, a, -9.0, 15.0, -0.3, 1.2, "dark")
	_sledge(s, a, -13.5, 16.5, 0.5, 3.6, "drums")
	_drums(s, a, r, 13.5, 15.0, 3, "ledger")
	var gn: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, Y(s, 0.6)), G(s, 12.0, 12.0))]
	s._scatter_models(["portable_generator"], gn, s._groups["always"], 160.0)
	# Solar row (restored) and a fallen antenna section (ruin).
	for k: int in 4:
		var q: Vector3 = G(s, -6.0 + k * 2.6, -17.5)
		if not s._on_deck(q):
			KitProps.solar_panel(g, Transform3D(Basis(Vector3.UP, Y(s, PI)), q), Vector2(2.2, 1.2), "restored", 1.0)
	TideProps.tower(r, G(s, -6.0, 18.0), Basis(Vector3.UP, Y(s, 1.2)) * Basis(Vector3.FORWARD, PI * 0.47), Vector3.ZERO, 0.0, 7.0, 0.5, 0.35, 3, M("red"), 0.07, 1.4)
