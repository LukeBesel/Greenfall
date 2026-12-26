extends FunPart
## Odd things the people of the foundry lost, thirty-two of them, one or two at every base
## (data/planets/anvil/fun/finds.json). Each lies in a hex that is still dirty and shows once that
## hex is clean, whoever cleaned it; it then waits, with a faint glint. The second one of a base is
## only laid out when a good part of the land is clean, so they keep turning up to the end.
## E: Lumi holds it over his head, its note is said, and it stands on the lost property rack at
## Cinder Gate from then on, to look at again (and some of them to use).
## Ten of them tell of the Red and the Blue shift; the tenth lies at Cinder Gate once the other nine
## are found, and then the last page of the shift book can be read. Models: finds_props.gd.
## Saved: {got: [ids], rack: [x, y, z, ax, ay, az], page: bool}; the spots in the director's "spots".
## Dev: play_through() also takes --finds-away=1 (cleans a hex while Lumi is at another base) and
## --finds-nine=1 (hands him nine of the ten shift finds at Cinder Gate).

const Props := preload("res://planet/planets/anvil/fun/finds_props.gd")
const GLINT: Shader = preload("res://planet/planets/anvil/fun/finds_glint.gdshader")
const USE_M: float = 2.4
const COLUMN_M: float = 1.5
const HOLD_UP_M: float = 1.25
const FARTHER_M: float = 170.0
const RACK_TRIES: int = 8
const RACK_APART: Array[String] = ["cart"]
const REMARK_S: float = 30.0  # a remark that could not be made by then is dropped

var _out: Dictionary = {}  # id -> {node, hex}: what lies at this base
var _none: Dictionary = {}  # id -> true: no spot for it on this visit
var _busy: bool = false
var _again: bool = false
var _all: bool = false  # dev: lays everything out, however little is clean
var _held: Node3D
var _rack: Node3D
var _rack_look: Node3D
var _cart: Node3D
var _turn: Dictionary = {}  # column -> the place read last
var _remark: Array = []
var _remark_t: float = 0.0
var _page_wait: float = 2.0


static func finds() -> Array:
	return AnvilFun.data("finds")["finds"]


static func got() -> Array:
	var st: Dictionary = AnvilFun.state("finds")
	if not st.get("got") is Array:
		st["got"] = []
	return st["got"]


static func shifts_found() -> int:
	var have: Array = got()
	return finds().filter(func(d: Dictionary) -> bool: return d.has("shift") and d["id"] in have).size()


## Whether a find is to lie at its base by now.
static func due(d: Dictionary, share: float) -> bool:
	if d["id"] in got() or int(d.get("shift", 0)) == 10 and shifts_found() < 9:
		return false
	return share >= float(d.get("after", 0.0))


func on_arrive(_i: int) -> void:
	_lay_out()


func on_share(_i: int, _share: float) -> void:
	_lay_out()


func on_leave(_i: int) -> void:
	_out.clear()
	_none.clear()
	_turn.clear()
	_remark = []
	_held = null
	_rack = null
	_rack_look = null
	_cart = null


# --- Laying them out ----------------------------------------------------------------------------

func _lay_out() -> void:
	if _busy:
		_again = true
		return
	_busy = true
	_again = true
	while _again:
		_again = false
		var i: int = fun.site
		if i < 0:
			break
		if i == 0 and _rack == null:
			await _set_up_rack()
		for d: Dictionary in finds():
			var id: String = d["id"]
			if fun.site != i:
				break
			if int(d["site"]) != i or _out.has(id) or _none.has(id) or not due(d, 1.0 if _all else fun.share(i)):
				continue
			var spot: Dictionary = await _spot_for(i, d)
			if fun.site != i or id in got():
				continue
			if spot.is_empty():
				_none[id] = true
				print("[finds] no spot for %s at %d" % [id, i])
			else:
				_put(d, spot)
	_busy = false


## Under the trash if there is any left, else on clean ground.
func _spot_for(i: int, d: Dictionary) -> Dictionary:
	var near: float = float(d.get("near", 26.0))
	var far: float = float(d.get("far", 90.0))
	for want: Dictionary in [{"near": near, "far": far, "clean": false}, {"near": near, "far": FARTHER_M, "clean": false},
			{"near": near, "far": far}, {"near": 16.0, "far": FARTHER_M}]:
		var spot: Dictionary = await fun.find_spot(i, str(d["id"]), want)
		if not spot.is_empty() or fun.site != i:
			return spot
	return {}


func _put(d: Dictionary, spot: Dictionary) -> void:
	var id: String = d["id"]
	var node: Node3D = Props.make(id, d.get("signs", []))
	node.name = "Find_" + id
	keep(node, AnvilFun.stand(spot["pos"], fun.pad(fun.site)))
	node.visible = false
	node.add_child(_glint(id))
	_out[id] = {"node": node, "hex": int(spot["hex"])}
	on_use(node, USE_M, tr(str(AnvilFun.data("finds")["pick"]["prompt"])), _pick.bind(d))
	_reveal()


func _glint(id: String) -> MeshInstance3D:
	var star := MeshInstance3D.new()
	star.name = "Glint"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	star.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = GLINT
	m.set_shader_parameter("phase", float(absi(hash(id)) % 550) * 0.01)
	star.material_override = m
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	star.position = Vector3(0, 1.0, 0)
	star.visibility_range_end = float(AnvilFun.data("finds").get("glint_m", 25.0))
	return star


## Shows what no longer lies under trash.
func _reveal() -> void:
	for id: String in _out:
		var node: Node3D = _out[id]["node"]
		if node.visible or not fun.field().is_clean(int(_out[id]["hex"])):
			continue
		node.global_position = _ground(node.global_position)
		node.visible = true


## The ground to stand on here: a base's own ground may lie over the globe's.
func _ground(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var ray := PhysicsRayQueryParameters3D.create(at + up * 1.2, at - up * 1.0, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return at if hit.is_empty() else hit["position"]


func tick(dt: float) -> void:
	_reveal()
	if not _remark.is_empty():
		_remark_t -= dt
		if _remark_t <= 0.0 or _chat(_remark):
			_remark = []
	var st: Dictionary = AnvilFun.state("finds")
	if shifts_found() == 10 and not st.get("page", false) and _remark.is_empty() and not is_instance_valid(_held):
		_page_wait -= dt
		if _page_wait <= 0.0:
			st["page"] = true
			fun.read(AnvilFun.data("finds")["last_page"])


## As fun.chat(), but right after the note that it belongs to: that one keeps its gap to every line.
func _chat(beats: Array) -> bool:
	var banter: Banter = world.get_node_or_null("Banter") as Banter
	var bar: Subtitles = Subtitles.current
	if banter == null or not banter.playing.is_empty() or not banter.play_free():
		return false
	if not is_instance_valid(bar) or not bar.story_toast_ready() or Subtitles.chat_up:
		return false
	if Glim.is_found():
		banter.play({"id": "anvil_fun", "beats": beats})
	return true


# --- Picking one up -----------------------------------------------------------------------------

func _pick(d: Dictionary) -> void:
	var id: String = d["id"]
	if id in got() or not _out.has(id):
		return
	var node: Node3D = _out[id]["node"]
	_out.erase(id)
	got().append(id)
	AnvilFun.state("spots").erase("%d/%s" % [int(d["site"]), id])  # free again, for the rack too
	(world.get("interactables") as Interactables).unregister(node)
	node.get_node("Glint").queue_free()
	Audio.play("an_fun_find" if Audio.has_sound("an_fun_find") else "chime", 0.95, -8.0)
	_hold_up(node)
	fun.say(_note(d))
	_remark = _remark_for(d)
	_remark_t = REMARK_S
	if int(d.get("shift", 0)) == 10:
		_page_wait = 6.0
	print("[finds] found %s (%d of %d)" % [id, got().size(), finds().size()])
	if fun.site == 0 and _rack != null:
		_dress_rack()
	_lay_out()


func _note(d: Dictionary) -> String:
	return tr(str(AnvilFun.data("finds")["found"]["line"])) % [tr(str(d["name"])), tr(str(d["note"]))]


func _remark_for(d: Dictionary) -> Array:
	var all: Dictionary = AnvilFun.data("finds")
	var have: Array = got()
	if have.size() == 1:
		return all["first"]
	if d.has("shift") and shifts_found() == 9:
		return all["ninth"]
	if d.has("nella") and finds().all(func(o: Dictionary) -> bool: return not o.has("nella") or o["id"] in have):
		return all["nella"]
	return d.get("beats", [])


func _hold_up(node: Node3D) -> void:
	var lumi: Patch = fun.lumi()
	node.reparent(lumi)
	_held = node
	var t: Tween = node.create_tween()
	t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(node, "transform", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.8), Vector3(0, HOLD_UP_M, 0)), 0.45)
	t.tween_interval(float(AnvilFun.data("finds").get("hold_s", 2.6)))
	t.tween_property(node, "transform", Transform3D(Basis().scaled(Vector3.ONE * 0.08), Vector3(0, 0.7, 0)), 0.5)
	t.tween_callback(node.queue_free)


# --- The rack at Cinder Gate --------------------------------------------------------------------

## The rack stood here all along: it is on the first clean ground by the yard with room for it.
func _set_up_rack() -> void:
	var st: Dictionary = AnvilFun.state("finds")
	if not st.get("rack") is Array:
		var place: Transform3D = await _rack_place()
		if fun.site != 0 or place == Transform3D():
			return
		var ahead: Vector3 = place.basis.z
		st["rack"] = [place.origin.x, place.origin.y, place.origin.z, ahead.x, ahead.y, ahead.z]
	var v: Array = st["rack"]
	var at := Vector3(v[0], v[1], v[2])
	_rack = keep(Node3D.new(), AnvilFun.stand(at, at + Vector3(v[3], v[4], v[5]) * 10.0))
	_rack.name = "LostProperty"
	for x: float in [-3.0, 0.0, 3.0]:
		fun.make_room(_rack.global_transform * Vector3(x, 0, 0))
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	_rack.add_child(body)
	var half: float = Props.COLS * Props.COL_M * 0.5
	for block: Array in [[Vector3(half * 2.0 + 0.1, 2.4, 1.6), Vector3(0, 1.2, 0)], [Vector3(0.6, 1.0, 0.8), Vector3(half + 0.75, 0.5, 0)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = block[0]
		shape.position = block[1]
		body.add_child(shape)
	_dress_rack()
	for column: int in Props.COLS * 2:
		var foot := Node3D.new()
		_rack.add_child(foot)
		var there: Vector3 = Props.place(column * 2) * Vector3(0, 0, 0.9)
		foot.position = Vector3(there.x, 0, there.z)
		on_use(foot, COLUMN_M, _rack_prompt.bind(column), _look_at_one.bind(column), func() -> bool: return _next_in(column) >= 0)
	var desk := Node3D.new()
	_rack.add_child(desk)
	desk.position = Vector3(half + 1.1, 0, 0)
	on_use(desk, COLUMN_M, tr(str(AnvilFun.data("finds")["book"]["prompt"])), _read_book)


## Level, open ground for the whole length of it, Transform3D() when there is none yet.
func _rack_place() -> Transform3D:
	var want: Dictionary = AnvilFun.data("finds")["rack"]
	for n: int in RACK_TRIES:
		# Another near each time: the director's dice are thrown by it.
		var spot: Dictionary = await fun.find_spot(0, "finds_rack", {"near": float(want["near"]) + n * 0.25, "far": float(want["far"] if n < RACK_TRIES / 2.0 else want["farther"]), "clean": true})
		if spot.is_empty() or fun.site != 0:
			return Transform3D()
		var at: Vector3 = _ground(spot["pos"])
		var reach: TargetReach = TargetReach.for_world(world, true)
		var face: Transform3D = AnvilFun.stand(at, fun.pad(0))
		for turn: int in 4:
			var tried := Transform3D(face.basis * Basis(Vector3.UP, turn * PI * 0.25), at)
			if _has_room(reach, tried) and fun.lumi().global_position.distance_to(at) > 7.0:
				return tried
			await get_tree().process_frame
			if fun.site != 0:
				return Transform3D()
		AnvilFun.state("spots").erase("0/finds_rack")
	return Transform3D()


func _has_room(reach: TargetReach, at: Transform3D) -> bool:
	var low: float = INF
	var high: float = -INF
	for x: int in range(-5, 7):  # the desk's end is the longer one
		for z: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
			var dir: Vector3 = (at * Vector3(x, 0, z)).normalized()
			if not reach.is_free(dir):
				return false
			var h: float = fun.field().terrain.ground(dir).length()
			low = minf(low, h)
			high = maxf(high, h)
	return high - low < 0.55


func _dress_rack() -> void:
	if is_instance_valid(_rack_look):
		_rack_look.queue_free()
	var have: Array = got()
	_rack_look = Props.rack(finds(), have, shifts_found() == 10, str(AnvilFun.data("finds")["rack"]["title"]), RACK_APART)
	_rack.add_child(_rack_look)
	_cart = null
	for k: int in finds().size():
		if finds()[k]["id"] == "cart" and "cart" in have:
			_cart = Props.cart_on_rails(float(finds()[k]["shelf"]))
			_rack_look.add_child(_cart)
			_cart.transform = Props.place(k)


## The place in this column that E looks at next, -1 when both are empty: the two take turns.
func _next_in(column: int) -> int:
	var have: Array = got()
	var last: int = int(_turn.get(column, -1))
	var best: int = -1
	for k: int in [column * 2, column * 2 + 1]:
		if k < finds().size() and finds()[k]["id"] in have and (best < 0 or best == last):
			best = k
	return best


func _rack_prompt(column: int) -> String:
	var d: Dictionary = finds()[_next_in(column)]
	if d.has("prompt"):
		return tr(str(d["prompt"]))
	return tr(str(AnvilFun.data("finds")["look"]["prompt"])) % tr(str(d["name"]))


func _look_at_one(column: int) -> void:
	var k: int = _next_in(column)
	if k < 0:
		return
	_turn[column] = k
	var d: Dictionary = finds()[k]
	if d.has("sound"):
		Audio.play_at(str(d["sound"]), _rack.global_transform * Props.place(k).origin, float(d.get("pitch", 1.0)), -4.0)
	if d["id"] == "gloves":
		fun.read(AnvilFun.data("finds")["last_page"])
		return
	if d["id"] == "cart" and is_instance_valid(_cart):
		_run_cart()
	fun.say(tr(str(d["line"])) if d.has("line") else _note(d))


func _run_cart() -> void:
	var body: Node3D = _cart.get_node("Body")
	var t: Tween = body.create_tween().set_trans(Tween.TRANS_SINE)
	for x: float in [0.16, -0.16, 0.12, 0.0]:
		t.tween_property(body, "position:x", x, 0.7)


func _read_book() -> void:
	var book: Dictionary = AnvilFun.data("finds")["book"]
	fun.read({"kind": "log", "header": book["header"], "title": book["title"], "body": _book_text(book)})


func _book_text(book: Dictionary) -> String:
	var missing: Dictionary = {}
	for d: Dictionary in finds():
		if due(d, 1.0):
			missing[int(d["site"])] = int(missing.get(int(d["site"]), 0)) + 1
	if missing.is_empty():
		return tr(str(book["note"]))
	var lines: PackedStringArray = []
	var more: bool = false
	for entry: Dictionary in HubPlan.entries("anvil"):
		var i: int = int(entry["site"])
		if not missing.has(i):
			continue
		if not fun.awake(i):
			more = true
			continue
		var place: String = tr(str(entry["name"]))
		lines.append(tr(str(book["desc"])) % place if missing[i] == 1 else tr(str(book["text"])) % [place, str(missing[i])])
	if lines.is_empty():
		return tr(str(book["line"]))
	if more:
		lines.append(tr(str(book["line"])))
	return tr(str(book["body"])) % "\n".join(lines)


# --- Dev ----------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var out: Dictionary = {}
	var all: Array = []
	for d: Dictionary in finds():
		out[d["id"]] = Props.make(str(d["id"]), d.get("signs", []))
		all.append(d["id"])
	out["rack"] = Props.rack(finds(), all, true, str(AnvilFun.data("finds")["rack"]["title"]), [])
	out["rack_back"] = Node3D.new()
	var turned: Node3D = Props.rack(finds(), all, true, str(AnvilFun.data("finds")["rack"]["title"]), [])
	turned.rotation.y = PI
	(out["rack_back"] as Node3D).add_child(turned)
	return out


func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	print("[finds] site %d, share %.2f, had %s" % [i, fun.share(i), str(got())])
	if i == 0 and DevHooks.has("finds-nine"):
		for d: Dictionary in finds():
			if d.has("shift") and int(d["shift"]) < 10 and not d["id"] in got():
				got().append(d["id"])
	_all = true
	_lay_out()
	while _busy:
		await get_tree().process_frame
	var here: Array = finds().filter(func(d: Dictionary) -> bool: return int(d["site"]) == i and due(d, 1.0))
	for d: Dictionary in here:
		if not _out.has(d["id"]):
			bad.append("%s was not laid out" % d["id"])
	if DevHooks.has("finds-away"):
		bad.append_array(await _dev_away(i))
	for d: Dictionary in here:
		if _out.has(d["id"]):
			bad.append_array(await _dev_find(d, snap))
	if i == 0:
		bad.append_array(await _dev_rack(snap))
	return bad


func _dev_clean(hex: int) -> void:
	(load("res://planet/sites/life_dev.gd") as GDScript).call("clean_cells", fun.purpose.so, PackedInt32Array([hex]), 3)


func _dev_wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer.is_open:  # the last page came: it stops the clock until it is read
		print("[finds] a paper opened: " + viewer._title.text)
		viewer.close_doc()


func _dev_away(i: int) -> Array[String]:
	var hexes: Dictionary = {}
	for id: String in _out:
		hexes[id] = int(_out[id]["hex"])
	await fun.purpose.sites.hop_to(2 if i != 2 else 1)
	while fun.site == i or fun.site < 0:
		await _dev_wait(0.5)
	for id: String in hexes:
		_dev_clean(hexes[id])
	await fun.purpose.sites.hop_to(i)
	while fun.site != i or _busy:
		await _dev_wait(0.5)
	await _dev_wait(2.0)
	var bad: Array[String] = []
	for id: String in hexes:
		var there: bool = _out.has(id) and (_out[id]["node"] as Node3D).visible and int(_out[id]["hex"]) == hexes[id]
		print("[finds] %s cleaned while away: %s" % [id, "waits there" if there else "MISSING"])
		if not there:
			bad.append("%s is not there after its hex was cleaned from afar" % id)
	return bad


func _dev_find(d: Dictionary, snap: Callable) -> Array[String]:
	var id: String = d["id"]
	var node: Node3D = _out[id]["node"]
	var hex: int = _out[id]["hex"]
	var lumi: Patch = fun.lumi()
	var things: Interactables = world.get("interactables") as Interactables
	var bad: Array[String] = []
	var was_dirty: bool = not fun.field().is_clean(hex)
	print("[finds] %s at %.0f m from the pad, %s" % [id, node.global_position.distance_to(fun.pad(fun.site)), "under trash" if was_dirty else "on clean ground"])
	if was_dirty:
		if node.visible:
			bad.append(id + " shows through the trash")
		_dev_clean(hex)
	await _dev_wait(1.2)
	if not node.visible:
		return [id + " stays hidden on clean ground"]
	var up: Vector3 = node.global_position.normalized()
	lumi.global_position = node.global_transform * Vector3(0.9, 0.3, 0.9)
	var cam: Camera3D = _dev_cam(node.global_transform * Vector3(0.4, 1.5, 3.4), node.global_position + up * 0.5)
	await _dev_wait(0.8)
	await snap.call(id + "_lies")
	if not str(things.prompt(lumi.global_position)).contains(tr(str(AnvilFun.data("finds")["pick"]["prompt"]))):
		bad.append("%s: the prompt is '%s'" % [id, things.prompt(lumi.global_position)])
	things.try_use(lumi.global_position)
	await _dev_wait(1.4)
	if not id in got() or not is_instance_valid(_held) or _held.get_parent() != lumi:
		bad.append(id + " was not picked up")
	await snap.call(id + "_held")
	await _dev_wait(3.0)
	if is_instance_valid(_held):
		bad.append(id + " never came down")
	cam.queue_free()
	return bad


func _dev_cam(from: Vector3, to: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 55.0
	cam.look_at_from_position(from, to, to.normalized())
	cam.make_current()
	return cam


func _dev_rack(snap: Callable) -> Array[String]:
	if _rack == null:  # it needs clean ground: a little more than the finds' own hexes
		(load("res://planet/planets/anvil/fun/fun_play.gd") as GDScript).call("_clean", fun, 0, 0.12)
	for k: int in 40:
		if _rack != null:
			break
		_lay_out()
		await _dev_wait(0.5)
	if _rack == null:
		return ["no rack at Cinder Gate"]
	var bad: Array[String] = []
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if shifts_found() == 10:
		for k: int in 90:  # the last page comes on its own
			if AnvilFun.state("finds").get("page", false):
				break
			await _dev_wait(0.5)
		if not AnvilFun.state("finds").get("page", false):
			bad.append("the last page never came")
	var things: Interactables = world.get("interactables") as Interactables
	print("[finds] rack %.0f m from the pad, holds %d" % [_rack.global_position.distance_to(fun.pad(0)), got().size()])
	var t0: int = Time.get_ticks_usec()
	_dress_rack()
	print("[finds] the rack is dressed in %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001))
	var cam: Camera3D = _dev_cam(_rack.global_transform * Vector3(-1.5, 2.6, 7.5), _rack.global_transform * Vector3(0, 1.1, 0))
	fun.lumi().global_position = _rack.global_transform * Vector3(-2.0, 0.4, 2.0)
	await _dev_wait(1.0)
	await snap.call("rack_front")
	for column: int in Props.COLS * 2:
		for turn: int in 2:
			var k: int = _next_in(column)
			if k < 0:
				continue
			var stand: Vector3 = Props.place(column * 2) * Vector3(0, 0, 1.2)
			var at: Vector3 = _rack.global_transform * Vector3(stand.x, 0.0, stand.z)
			fun.lumi().global_position = at + at.normalized() * 0.3
			await _dev_wait(0.2)
			things.try_use(fun.lumi().global_position)
			if int(_turn.get(column, -1)) != k:
				bad.append("place %d of the rack does not answer" % k)
			if viewer.is_open:
				viewer.close_doc()
	cam.look_at_from_position(_rack.global_transform * Vector3(1.5, 2.6, -7.5), _rack.global_transform * Vector3(0, 1.1, 0), _rack.global_position.normalized())
	await snap.call("rack_back")
	fun.lumi().global_position = _rack.global_transform * Vector3(Props.COLS * Props.COL_M * 0.5 + 1.5, 0.3, 0.3)
	await _dev_wait(0.3)
	things.try_use(fun.lumi().global_position)
	if viewer.is_open:
		print("[finds] book: " + _book_text(AnvilFun.data("finds")["book"]).replace("\n", " / "))
		viewer.close_doc()
	else:
		bad.append("the book does not open")
	cam.queue_free()
	return bad
