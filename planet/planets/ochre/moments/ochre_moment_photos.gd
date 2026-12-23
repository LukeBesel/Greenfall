extends OchreMoment
## Sam's photographs: in a tin box by the diner of Truck Stop OH-7 lie six pictures he took of the mine
## when it worked. Each was taken from one place at another base, where his old camera still stands.
## Looked through it, the old picture lies over the view and becomes the place as it is now
## (ochre_moment_photos_view.gd). A board beside the box fills with the pairs, then above, now below.
##
## What stands is what belongs to the base Lumi is at: the board and the box, or one camera.
## Saved: {"box": 1, "got": "010000" (one digit a picture), "now": the one he looks for}.

const Art: GDScript = preload("ochre_moment_photos_art.gd")
const View: GDScript = preload("ochre_moment_photos_view.gd")
const Card: GDScript = preload("ochre_moment_photos_card.gd")
const HOME: int = 5
const N: int = 6
## Each picture: its base, where its camera stands in the base's frame, what it looks at, and its angle.
const SHOTS: Array[Dictionary] = [
	{"kind": "silo", "site": 0, "at": Vector2(14.0, -52.2), "look": Vector3(17.0, 8.0, -18.0), "fov": 46.0},
	{"kind": "wheel", "site": 1, "at": Vector2(46.8, 27.0), "look": Vector3(36.2, 9.0, -15.4), "fov": 44.0},
	{"kind": "dome", "site": 2, "at": Vector2(-27.0, 46.8), "look": Vector3(-27.0, 5.0, 13.0), "fov": 44.0},
	{"kind": "pump", "site": 3, "at": Vector2(0.0, 54.0), "look": Vector3(13.9, 16.0, -42.7), "fov": 34.0},
	{"kind": "stack", "site": 6, "at": Vector2(6.0, -62.5), "look": Vector3(19.0, 17.0, -13.0), "fov": 50.0},
	{"kind": "mast", "site": 7, "at": Vector2(18.5, 50.7), "look": Vector3(-27.0, 16.0, 13.0), "fov": 42.0}]
const LENS := Vector3(0.0, 1.52, 0.34)     # in the camera's own frame
const BOARD_AT := Vector2(27.0, -21.9)     # beside the diner, facing the pumps (hubs.gd truck_stop)
const BOX_AT := Vector2(23.6, -25.3)
const YAW: float = OchreHubs.STOP_YAW
const CELL := Vector2(0.8, 0.5333)         # one picture on the board, metres
const GAP: float = 0.06
const TABLE_M: float = 0.86
const CARD_S: float = 45.0
const LARGE_S: float = 7.0

var _site: int = -1          # the base whose things stand now
var _spot: Node3D            # the place to press E at
var _things: Node3D          # the camera on its tripod
var _lid: Node3D
var _card: CanvasLayer
var _view: Node
var _shown_at: int = -1      # the base where the small picture came up last
var _xfs: Dictionary = {}    # picture -> where its camera stands


# --- What it knows ---------------------------------------------------------------------------------

func parts() -> int:
	return N


func _got(i: int) -> bool:
	return str(state().get("got", "")).rpad(N, "0")[i] == "1"


func _has_box() -> bool:
	return int(state().get("box", 0)) == 1


## The picture he looks for: -1 before he has the box and when all are done.
func _now() -> int:
	if not _has_box() or is_done():
		return -1
	var i: int = clampi(int(state().get("now", 0)), 0, N - 1)
	return i if not _got(i) else _nearest_open(all.land.hub_dirs[HOME])


func _nearest_open(from: Vector3) -> int:
	var best: int = -1
	for i: int in N:
		if not _got(i) and (best < 0 or _hub(i).angle_to(from) < _hub(best).angle_to(from)):
			best = i
	return best


func _hub(i: int) -> Vector3:
	return all.land.hub_dirs[int(SHOTS[i]["site"])]


static func _shot_at(site: int) -> int:
	for i: int in N:
		if int(SHOTS[i]["site"]) == site:
			return i
	return -1


func base() -> int:
	var i: int = _now()
	return HOME if i < 0 else int(SHOTS[i]["site"])


## The base of ours that is nearest. The cameras stand there from when he has the pictures.
func _near(pos: Vector3) -> int:
	var best: int = HOME
	if _has_box():
		for s: Dictionary in SHOTS:
			if all.land.hub_dirs[int(s["site"])].angle_to(pos) < all.land.hub_dirs[best].angle_to(pos):
				best = int(s["site"])
	return best


func distance_m(pos: Vector3) -> float:
	return (all.land.hub_dirs[_near(pos)] * all.land.terrain.R).distance_to(pos)


func _stands(site: int) -> bool:
	var p: SitePrefab = all.sites().sm.prefab(site)
	return p != null and p.is_built and p.is_inside_tree()


func can_build() -> bool:
	return _stands(_near(all.land.focus.global_position))


func plan() -> void:
	keep_free("board", on_ground(BOARD_AT.x, BOARD_AT.y, YAW, HOME), Vector2(3.6, 2.4))
	keep_free("box", on_ground(BOX_AT.x, BOX_AT.y, YAW, HOME), Vector2(1.6, 2.2))
	for i: int in N:
		keep_free("camera_%d" % i, _camera_xf(i), Vector2(2.6, 2.6))
		var before: Transform3D = _camera_xf(i)  # and nothing high right before the lens
		keep_free("view_%d" % i, before.translated_local(Vector3(0, 0, 9.0)), Vector2(4.0, 7.0))


## Where a picture's camera stands, +Z to what it shows.
func _camera_xf(i: int) -> Transform3D:
	var at: Vector2 = SHOTS[i]["at"]
	var to: Vector3 = SHOTS[i]["look"]
	return on_ground(at.x, at.y, atan2(to.x - at.x, to.z - at.y), int(SHOTS[i]["site"]))


## The lens, -Z the way it looks.
func _eye(i: int) -> Transform3D:
	var stand: Transform3D = _xfs[i] if _xfs.has(i) else _camera_xf(i)
	return Transform3D(Basis(), stand * LENS).looking_at(site_xf(int(SHOTS[i]["site"])) * (SHOTS[i]["look"] as Vector3), stand.basis.y)


func _words(i: int) -> String:
	match str(SHOTS[i]["kind"]):
		"silo": return tr("The silo, full to the top.")
		"wheel": return tr("The big wheel. We heard it all night.")
		"dome": return tr("First green under the glass.")
		"pump": return tr("The wind pump. It gave us tea.")
		"stack": return tr("The stack, on a clear morning.")
	return tr("The mast. I climbed it once.")


# --- Building ---------------------------------------------------------------------------------------

func build() -> void:
	_site = _near(all.land.focus.global_position)
	if _site == HOME:
		_build_home()
	else:
		_build_camera(_shot_at(_site))


func clear() -> void:
	super()
	_site = -1
	_spot = null
	_things = null
	_lid = null
	_card = null


func tend(lumi: Vector3) -> void:
	if is_instance_valid(_view) or all.sites().hop.flying:
		_shown_at = -1
		_put_away()
		return
	var near: int = _near(lumi)
	if near != _site:
		if _stands(near):
			clear()
			build()
		return
	if lumi.distance_to(all.land.hub_dirs[_site] * all.land.terrain.R) > 170.0:
		_shown_at = -1
		_put_away()
		return
	var i: int = _shot_at(_site)
	if i < 0 or _got(i) or _shown_at == _site:
		return
	_shown_at = _site
	if _now() != i:  # he came by another way: this one then
		state()["now"] = i
	_show_card(i, true, CARD_S)


func _put_away() -> void:
	if is_instance_valid(_card):
		_card.call("put_away")


func _show_card(i: int, corner: bool, seconds: float) -> void:
	if not is_instance_valid(_card):
		_card = Card.new()
		_card.set("world", all.world)
		add_child(_card)
	_card.call("show_photo", str(SHOTS[i]["kind"]), _words(i), HubPlan.hub_name("ochre", int(SHOTS[i]["site"])), corner, seconds)


# --- The box and the board ---------------------------------------------------------------------------

func _build_home() -> void:
	var at: Transform3D = on_ground(BOARD_AT.x, BOARD_AT.y, YAW, HOME)
	var b := KitMesh.Builder.new(5201, OchreSites.KIT_PALETTE, "repaired")
	_board(b)
	put(KitMesh.instance(b, "repaired", true), at)  # its lamps burn
	solid(at, Vector3(5.7, 2.7, 0.4))
	OchreLandmarks.marking(self, tr("SAM'S PHOTOGRAPHS"), Transform3D(Basis(), Vector3.ZERO), 0.2, Color(0.93, 0.86, 0.7), 60.0)
	(get_child(get_child_count() - 1) as Node3D).global_transform = at.translated_local(Vector3(0, 2.24, 0.08))
	_hang(at)
	var lamp := OmniLight3D.new()
	lamp.light_color = OchreLampLine.WARM.lerp(Color.WHITE, 0.45)
	lamp.light_energy = 1.3
	lamp.omni_range = 5.0
	put(lamp, at.translated_local(Vector3(-0.8, 2.45, 1.5)))
	var t: Transform3D = on_ground(BOX_AT.x, BOX_AT.y, YAW, HOME)
	put(kit(2, _table), t)
	solid(t, Vector3(1.3, TABLE_M, 0.7))
	_lid = put(kit(3, _box_lid), t.translated_local(Vector3(0.0, TABLE_M + 0.17, -0.17))) as Node3D
	_set_lid(1.0 if _has_box() else 0.0)
	_spot = use_at(t, _box_prompt, _open_box, 2.6)


func _box_prompt() -> String:
	if is_instance_valid(_view):
		return ""
	if not _has_box():
		return tr("%s   open the tin box") % "E"
	return "" if is_done() else tr("%s   look at the next photograph") % "E"


## The first time he takes the pictures. After that E turns to the next one still to be found, and that
## is where the card's marker leads.
func _open_box() -> void:
	var s: Dictionary = state()
	if not _has_box():
		s["box"] = 1
		s["got"] = str(s.get("got", "")).rpad(N, "0")
		s["now"] = _nearest_open(all.land.hub_dirs[HOME])
		if is_instance_valid(_lid):
			_lid.create_tween().tween_method(_set_lid, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		Audio.play("clank", 1.5, -12.0)
		say(tr("Sam took these. His cameras may still be standing where he left them."))
	elif not is_done():
		var i: int = _now()
		for k: int in range(1, N + 1):
			if not _got((i + k) % N):
				s["now"] = (i + k) % N
				break
		Audio.play("clink", 1.2, -12.0)
	if _now() >= 0:
		_show_card(_now(), false, LARGE_S)


func _set_lid(k: float) -> void:
	if is_instance_valid(_lid):
		_lid.global_basis = on_ground(BOX_AT.x, BOX_AT.y, YAW, HOME).basis * Basis(Vector3.RIGHT, -1.9 * k)


## The pictures found so far, in one mesh with one texture.
func _hang(at: Transform3D) -> void:
	var img: Image = _sheet()
	if img == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(N * (CELL.x + GAP), 2.0 * (CELL.y + GAP))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 0.75
	var mi := MeshInstance3D.new()
	mi.name = "Pictures"
	mi.mesh = quad
	mi.material_override = m
	put(mi, at.translated_local(Vector3(0, 1.48, 0.085)))


## Then above, now below, each with its white border. Null while there is none.
func _sheet() -> Image:
	if not str(state().get("got", "")).contains("1"):
		return null
	var cell := Vector2i((Vector2(CELL.x + GAP, CELL.y + GAP) * Art.SIZE.x / CELL.x).round())
	var out := Image.create(cell.x * N, cell.y * 2, false, Image.FORMAT_RGBA8)
	for i: int in N:
		if not _got(i):
			continue
		for row: int in 2:
			var img: Image = _print_of(str(SHOTS[i]["kind"]), row == 0)
			var at := Vector2i(cell.x * i, cell.y * row) + (cell - Art.SIZE) / 2
			out.fill_rect(Rect2i(at - Vector2i(6, 6), Art.SIZE + Vector2i(12, 12)), Color(0.92, 0.88, 0.79))
			out.blit_rect(img, Rect2i(Vector2i.ZERO, Art.SIZE), at)
	out.generate_mipmaps()
	return out


## The picture taken in the game, or its drawn stand-in when there is no such file.
func _print_of(kind: String, old: bool) -> Image:
	var path: String = View.file(kind, old)
	var img: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if img == null or img.is_empty():
		return Art.picture(kind, old)
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Art.SIZE:
		img.resize(Art.SIZE.x, Art.SIZE.y)
	return img


# --- The cameras --------------------------------------------------------------------------------------

func _build_camera(i: int) -> void:
	var xf: Transform3D = _camera_xf(i)
	_xfs[i] = xf
	solid(xf, Vector3(0.7, 1.7, 0.7))
	_things = Node3D.new()
	put(_things, xf)
	_things.add_child(kit(4, _tripod))
	var sand := MeshInstance3D.new()
	sand.name = "Sand"
	sand.mesh = OchreProps.boulder(8)
	sand.material_override = OchreHinterProps.sand_mat()
	sand.transform = Transform3D(Basis.from_scale(Vector3(1.0, 0.3, 0.8)), Vector3(0.1, -0.06, -0.1))
	_things.add_child(sand)
	var plant := MeshInstance3D.new()
	plant.name = "Plant"
	plant.mesh = OchreProps.agave(1 + i % 2)
	plant.transform = Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * 0.75), Vector3(0.95, 0.0, 0.15))
	_things.add_child(plant)
	_set_tidy(1.0 if _got(i) else 0.0)
	_spot = use_at(xf, _camera_prompt, _look.bind(i), 3.0)


## 0: as Sam left it, leaning in the sand. 1: straight again, with something green beside it.
func _set_tidy(k: float) -> void:
	if not is_instance_valid(_things):
		return
	(_things.get_child(0) as Node3D).transform = Transform3D(Basis(Vector3(0.6, 0, 1.0).normalized(), 0.13 * (1.0 - k)), Vector3(0, -0.14 * (1.0 - k), 0))
	var sand: Node3D = _things.get_node("Sand")
	sand.visible = k < 0.99
	sand.scale = Vector3(1.0, 0.3 * maxf(1.0 - k, 0.01), 0.8)
	var plant: Node3D = _things.get_node("Plant")
	plant.visible = k > 0.01
	plant.scale = Vector3.ONE * 0.75 * maxf(k, 0.01)


func _camera_prompt() -> String:
	return "" if is_instance_valid(_view) else tr("%s   look through Sam's camera") % "E"


func _look(i: int) -> void:
	if is_instance_valid(_view) or StoryScene.busy(all.world):
		return
	_put_away()
	var stand: Transform3D = _xfs[i]
	_view = View.new()
	_view.set("world", all.world)
	all.add_child(_view)  # not in this node: a view going on is not cut off by clear()
	await _view.call("play", str(SHOTS[i]["kind"]), _eye(i), float(SHOTS[i]["fov"]), _words(i), stand.translated_local(Vector3(0, 0, -1.7)))
	_view = null
	_found(i)


func _found(i: int) -> void:
	if _got(i):
		return
	var s: Dictionary = state()
	var bits: String = str(s.get("got", "")).rpad(N, "0")
	bits[i] = "1"
	s["got"] = bits
	s["now"] = maxi(_nearest_open(_hub(i)), 0)
	var n: int = bits.count("1")
	did_part(n, (_xfs[i] as Transform3D) * Vector3(0, 1.2, 0), tr("Sam's photographs hang at the truck stop."))
	if is_instance_valid(_things):
		_things.create_tween().tween_method(_set_tidy, 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	if n == 3:
		say(tr("Half of the board is full. Sam had a good eye."))
	elif n == N:
		say(tr("Then and now, side by side. I like now."))


# --- What the marker and the test player ask -------------------------------------------------------

func target() -> Variant:
	if is_done() or not built or _site != base() or not is_instance_valid(_spot):
		return null
	return _spot.global_position


func wants_press() -> bool:
	return target() != null


func finish_all() -> void:
	state()["box"] = 1
	state()["got"] = "1".repeat(N)
	super()


## The test player flies to each base, looks at the small picture and through the camera.
func demo(p: Node) -> void:
	for turn: int in N + 1:
		var want: int = base()
		if _site != want:
			p.check("the marker leads to the rocket", target() == null)
			all.sites().hop_to(want)
			for i: int in 120:
				await p.wait(1.0)
				if _site == want and not all.sites().hop.flying:
					break
			await p.wait(3.0)
		p.check("its things stand at %s" % HubPlan.hub_name("ochre", want), _site == want and target() is Vector3)
		if not target() is Vector3:
			return
		await p.go(target())
		var words: String = (all.world.get("interactables") as Interactables).prompt(p.lumi.global_position)
		p.check("a prompt there: %s" % words, words != "")
		await p.wait(1.5)
		_snap("%d_a" % turn)
		var before: int = count()
		await p.press()
		if turn == 0:
			await p.wait(2.0)
			_snap("0_b")
			p.check("he has the pictures", _has_box())
			continue
		await p.wait(1.0)
		p.check("the view opens", is_instance_valid(_view))
		await p.wait(4.8)
		_snap("%d_b" % turn)
		await p.wait(3.2)
		_snap("%d_c" % turn)
		await p.wait(6.2)
		_snap("%d_d" % turn)
		for i: int in 60:
			if not is_instance_valid(_view):
				break
			await p.wait(0.5)
		await p.wait(1.0)
		p.check("picture %d is found" % turn, count() == before + 1)
		p.check("the controls are back", ((all.world.get("patch") as Patch).input as PlayerInput).enabled)
	all.sites().hop_to(HOME)
	for i: int in 120:
		await p.wait(1.0)
		if _site == HOME and not all.sites().hop.flying:
			break
	p.check("six pairs hang on the board", get_node_or_null("Pictures") != null)


func _snap(what: String) -> void:
	var dir: String = DevHooks.get_s("ochre-moment-shots", "")
	if dir.begins_with("/") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/photos_%s.jpg" % [dir, what])


# --- Looks -------------------------------------------------------------------------------------------

## Two posts, six planks and a little tin roof. The planks' face is at z = 0.08.
static func _board(b: KitMesh.Builder) -> void:
	var wood: String = OchreHinterProps.TIMBER
	for x: float in [-2.76, 2.76]:
		b.box(wood, Vector3(0.16, 3.1, 0.16), KitMesh.xf(Vector3(x, 1.2, 0)), 0.02)
		b.box("dark_steel", Vector3(0.24, 0.3, 0.24), KitMesh.xf(Vector3(x, 0.02, 0)), 0.02)
		b.rod("dark_steel", Vector3(x, 1.6, -0.06), Vector3(x, -0.2, -0.95), 0.03, 6)
	for k: int in 7:
		b.box("paint:#6f4f35" if k % 2 == 0 else "paint:#65472f", Vector3(5.42, 0.235, 0.06), KitMesh.xf(Vector3(0.02 * (k % 3 - 1), 0.75 + k * 0.245, 0.045)), 0.012)
	b.box("paint:accent", Vector3(6.1, 0.05, 0.75), KitMesh.xf(Vector3(0, 2.74, 0.1), Vector3(9.0, 0, 0)), 0.015)
	for k: int in 9:
		b.box("paint:accent", Vector3(0.07, 0.05, 0.75), KitMesh.xf(Vector3(-2.9 + k * 0.725, 2.78, 0.1), Vector3(9.0, 0, 0)), 0.012)
	for x: float in [-1.5, 1.5]:  # two lamps under the roof
		b.rod("dark_steel", Vector3(x, 2.66, 0.1), Vector3(x, 2.58, 0.4), 0.018, 6)
		b.cyl("dark_steel", 0.09, 0.07, KitMesh.xf(Vector3(x, 2.57, 0.42)), 0.02, 12)
		b.cyl("trim:warm", 0.06, 0.03, KitMesh.xf(Vector3(x, 2.525, 0.42)), 0.01, 10)
	for i: int in N:  # a nail for each picture
		for row: int in 2:
			b.cyl("steel", 0.013, 0.05, KitMesh.xf(Vector3((i - 2.5) * (CELL.x + GAP), 1.48 + (0.5 - row) * (CELL.y + GAP) + CELL.y * 0.5 - 0.02, 0.09), Vector3(90, 0, 0)), 0.003, 6)


## A steel table with a timber top, and the tin box on it, its back edge at z = -0.17.
static func _table(b: KitMesh.Builder) -> void:
	for x: float in [-0.55, 0.55]:
		for z: float in [-0.26, 0.26]:
			b.box("dark_steel", Vector3(0.06, TABLE_M + 0.15, 0.06), KitMesh.xf(Vector3(x, TABLE_M * 0.5 - 0.1, z)), 0.01)
		b.box("dark_steel", Vector3(0.05, 0.05, 0.5), KitMesh.xf(Vector3(x, 0.24, 0)), 0.01)
	for k: int in 3:
		b.box(OchreHinterProps.TIMBER, Vector3(1.32, 0.05, 0.215), KitMesh.xf(Vector3(0, TABLE_M - 0.03, -0.22 + k * 0.22)), 0.01)
	var tin: String = "paint:#3f6f6a"
	var y: float = TABLE_M + 0.085
	b.box("dark_steel", Vector3(0.5, 0.02, 0.34), KitMesh.xf(Vector3(0, TABLE_M + 0.01, 0)), 0.005)
	for z: float in [-0.165, 0.165]:
		b.box(tin, Vector3(0.52, 0.17, 0.014), KitMesh.xf(Vector3(0, y, z)), 0.004)
	for x: float in [-0.255, 0.255]:
		b.box(tin, Vector3(0.014, 0.17, 0.33), KitMesh.xf(Vector3(x, y, 0)), 0.004)
	for k: int in 3:  # what is in it
		b.box("paint:#e6dcc4", Vector3(0.27, 0.012, 0.19), KitMesh.xf(Vector3(-0.05 + 0.04 * k, TABLE_M + 0.09 + 0.012 * k, 0.01), Vector3(0, -12.0 + 11.0 * k, 0)), 0.002)
	b.cyl("paint:#d8d2c4", 0.045, 0.1, KitMesh.xf(Vector3(0.46, TABLE_M + 0.045, 0.12)), 0.008, 12)  # his mug


## Its hinge is the origin.
static func _box_lid(b: KitMesh.Builder) -> void:
	b.box("paint:#3f6f6a", Vector3(0.54, 0.03, 0.36), KitMesh.xf(Vector3(0, 0.012, 0.17)), 0.008)
	b.box("paint:#e6dcc4", Vector3(0.24, 0.004, 0.12), KitMesh.xf(Vector3(0, 0.029, 0.17)), 0.001)
	b.box("steel", Vector3(0.06, 0.06, 0.012), KitMesh.xf(Vector3(0, -0.01, 0.352)), 0.003)


## A field camera on three wooden legs, its lens to +Z at LENS height.
static func _tripod(b: KitMesh.Builder) -> void:
	var wood: String = OchreHinterProps.TIMBER
	var top := Vector3(0, 1.3, 0)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI * 0.5
		var foot := Vector3(cos(a) * 0.52, -0.06, sin(a) * 0.52)
		var knee: Vector3 = top.lerp(foot, 0.52)
		b.rod(wood, top, knee, 0.03, 6)
		b.rod("dark_steel", knee.lerp(top, 0.08), foot, 0.016, 6)
		b.cyl("steel", 0.036, 0.05, Transform3D(Basis(), knee), 0.006, 8)
	b.cyl("dark_steel", 0.11, 0.05, KitMesh.xf(top), 0.01, 12)
	b.box(wood, Vector3(0.3, 0.03, 0.46), KitMesh.xf(Vector3(0, 1.345, 0.02)), 0.006)
	b.box(wood, Vector3(0.34, 0.32, 0.13), KitMesh.xf(Vector3(0, 1.52, -0.12)), 0.015)
	b.box("dark_steel", Vector3(0.27, 0.25, 0.02), KitMesh.xf(Vector3(0, 1.52, -0.19)), 0.004)
	for k: int in 4:  # the bellows
		var s: float = 0.27 - 0.026 * k
		b.box("rubber", Vector3(s, s, 0.034), KitMesh.xf(Vector3(0, 1.52, -0.036 + 0.042 * k)), 0.012)
	b.box(wood, Vector3(0.21, 0.24, 0.03), KitMesh.xf(Vector3(0, 1.51, 0.14)), 0.008)
	b.cyl("paint:#b98a3a", 0.062, 0.09, KitMesh.xf(Vector3(0, 1.52, 0.19), Vector3(90, 0, 0)), 0.01, 14)
	b.cyl("glass", 0.048, 0.012, KitMesh.xf(Vector3(0, 1.52, 0.236), Vector3(90, 0, 0)), 0.003, 14)
