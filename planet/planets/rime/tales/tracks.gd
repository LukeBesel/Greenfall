extends "res://planet/planets/rime/tales/tale.gd"
## The last tracks. On the day the shuttle took the crews away everybody walked to the pads, and one line
## of tracks went the other way. Trodden snow turned to ice and the wind took the loose snow round it, so
## the prints stand up today. Lumi reads them, from field to field, to the place where Inger left her
## fiddle, and to the two lines that go back from there.
##
## Who walked where and what can be read from it: tracks_plan.gd with tracks.json. The fields:
## tracks_field.gd. The looks: tracks_props.gd.
## Steps: rime_tracks_boots, rime_tracks_1 .. 6 (a field each: the right flag), rime_tracks_shelter.
## Which field is played follows from what the card has counted (now()).
## state: "turn" how each field lies (tracks_field.gd), "blown" {field: loose snow blown away,
## tracks_plan.gd pack()}, "tried" ["2:1"] wrong flags looked at, "along" how far he followed her line on
## this field, "said" what WREN has said about something found.

const Plan := preload("res://planet/planets/rime/tales/tracks_plan.gd")
const Field := preload("res://planet/planets/rime/tales/tracks_field.gd")
const Props := preload("res://planet/planets/rime/tales/tracks_props.gd")
const SITE: int = 3
const END: String = "end"
const SEE_FIELD_M: float = 170.0  # a field further off is put away: there are seven of them
const BLOW_M: float = 1.8
const NEAR_LINE_M: float = 2.4    # so near a print of hers he has followed her there
const HINT_S: float = 75.0
const HINT_PRINTS: int = 6
const PX: int = 2                 # pixels of the snow's mask a metre
const RACK := Vector2(1.6, 10.6)
const HUT := Vector2(-3.0, 10.6)
# The last scene's camera, [from, to] and what it looks at, [from, to], in the plan: in at the door, and
# along the two lines that go back.
const INTO: Array = [[Vector3(0.5, 1.45, 1.6), Vector3(0.05, 1.0, -3.3)], [Vector3(0, 0.5, -5.0), Vector3(0, 0.14, -5.5)]]
const BACK: Array = [[Vector3(3.2, 2.2, 5.8), Vector3(6.6, 3.3, 8.6)], [Vector3(6.0, 0.0, 2.6), Vector3(13.0, 0.0, 4.6)]]

var fields: Array = []

var _busy: bool = false
var _all_laid: bool = false       # the picture stage asks for any field
var _since: float = 0.0
var _now: int = -2
var _yards: Dictionary = {}       # field name -> {"n", "lines", "way", "nodes", "flags", "finds", "mask", ...}
var _glow: Array[int] = []        # [first, last] of her way that glow now
var _glow_k: float = 0.0
var _puff_wait: float = 0.0
var _search: Field.Search         # while the fields look for their places
var _shelter: Node3D
var _case: Node3D


func _init() -> void:
	fields = Plan.fields()


static func key_of(n: int) -> String:
	return "rime_tracks_%d" % (n + 1)


static func name_of(n: int) -> String:
	return "f%d" % n if n < Plan.fields().size() else END


func field_of(id: String) -> int:
	return fields.size() if id == END else int(id.trim_prefix("f"))


func plan_of(n: int) -> Dictionary:
	return fields[n] if n < fields.size() else Plan.data()["shelter"]


## The field to read now; -1 while the boots were not looked at, fields.size() for the shelter.
func now() -> int:
	if counted("rime_tracks_boots") < 1:
		return -1
	for n: int in fields.size():
		if counted(key_of(n)) < 1:
			return n
	return fields.size()


func _new_ice() -> Ice:
	return Field.new()


func _wake() -> void:
	state["turn"] = state.get("turn", {})
	state["blown"] = state.get("blown", {})
	state["tried"] = state.get("tried", [])
	state["said"] = state.get("said", [])
	state["along"] = int(state.get("along", 0))


func _tend() -> void:
	if (state["turn"] as Dictionary).is_empty():
		_string_out()
		return
	var n: int = now()
	if n != _now:
		if _now != -2:
			state["along"] = 0
			keep()
		_now = n
		_since = 0.0
		_glow.clear()
	if n > 0:
		Field.clear_way(self, "way%d" % n, place_of(name_of(n - 1)), place_of(name_of(n)))
	for k: int in range(fields.size() if _all_laid else maxi(n, 0), -1, -1):
		ice(name_of(k), SITE, float(plan_of(k)["r"]), SEE_FIELD_M)


## The places of all fields at once, so that the walk leads on from one to the next. _live() looks for them.
func _string_out() -> void:
	if _search != null or not land.call("is_settled"):
		return
	var specs: Array = []
	for n: int in fields.size() + 1:
		var turn: float = 0.0
		if n < fields.size():
			var out: Vector2 = Plan.v2(fields[n]["flags"][Plan.right_flag(fields[n])]["at"])
			turn = atan2(out.x, -out.y)
		specs.append([name_of(n), float(plan_of(n)["r"]), turn])
	_search = Field.Search.new(self, SITE, specs, _all_places())
	if world.get("orbit") == null:  # the picture stage and the tests: at once
		while not _search.step():
			pass
		_placed()


func _placed() -> void:
	var got: Dictionary = _search.result()
	_search = null
	state["ice"] = got["ice"]
	state["turn"] = got["turn"]
	keep()


# --- A field -------------------------------------------------------------------------------------------

func _dress(ice_: Ice, id: String) -> void:
	var f: Field = ice_ as Field
	var n: int = field_of(id)
	var plan: Dictionary = plan_of(n)
	var lines: Array = Plan.lines(plan)
	var y: Dictionary = {"n": n, "field": f, "plan": plan, "lines": lines, "nodes": [], "flags": [], "finds": {}, "round": [], "way": Plan.her_way(plan, lines) if plan.has("way") else []}
	_yards[id] = y
	_put(y, _clear_ends(f, plan, Props.dress(float(plan["r"]), 20 + n)), Vector2.ZERO)
	for i: int in lines.size():
		var prints: Node3D = _put(y, Props.prints(_turned(f, lines[i])), Vector2.ZERO)
		(y["nodes"] as Array).append(prints)
		for k: int in lines[i]["ties"]:
			if int(lines[i]["ties"][k]) > 0:
				Props.set_over(prints, k, 1.0)
		if Plan.data()["walkers"][lines[i]["who"]].get("stick", false):
			_put(y, Props.stick_holes(_stick(f, lines[i]["prints"])), Vector2.ZERO)
	for r: Dictionary in plan.get("runners", []):
		var pts := PackedVector2Array()
		for q: Vector2 in Plan.curve(r["path"]):
			pts.append(f.q(q))
		_put(y, Props.runners(pts), Vector2.ZERO)
	if plan.has("box"):
		_put(y, _box_mark(), Plan.v2(plan["box"]), deg_to_rad(float(plan["box"][2])))
	if not (plan.get("powder", []) as Array).is_empty():
		_lay_powder(y)
	if n == fields.size():
		_dress_end(y)
		return
	for i: int in (plan["flags"] as Array).size():
		var at: Vector2 = Plan.v2(plan["flags"][i]["at"])
		var up: bool = bool(plan["flags"][i].get("right", false)) and n < now()
		var pole: Node3D = _put(y, Props.flag_pole(up), at)
		(y["flags"] as Array).append(pole)
		usable(pole, 2.4, _flag_words.bind(n, i), _choose.bind(n, i), _may_choose.bind(n))
		if "%d:%d" % [n, i] in state["tried"]:
			_show_find(y, i, false)
	if n == 0:
		_put(y, Props.hut(), HUT, PI)
		var rack: Node3D = _put(y, Props.boot_rack(), RACK, PI)
		for k: int in (Plan.data()["boots"] as Array).size():
			var pair: Node3D = Props.boots(str(Plan.data()["walkers"][Plan.data()["boots"][k]["who"]]["sole"]), false)
			rack.add_child(pair)
			pair.transform = Props.rack_slots()[k]
			Props.set_tag(rack, k, str(Plan.data()["boots"][k]["who"]).to_upper())
			usable(pair, 1.9, tr("look at the soles"), _look_at_boots.bind(k), func() -> bool: return now() <= 0)
			(y["finds"] as Dictionary)["boots%d" % k] = pair


## The posts and shards round a field, without those where a line comes in or a flag stands: a bare post
## there would pass for a flag.
static func _clear_ends(f: Field, plan: Dictionary, edge: Node3D) -> Node3D:
	var ends: Array = (plan["flags"] if plan.has("flags") else []).map(func(d: Dictionary) -> Vector2: return f.q(Plan.v2(d["at"])))
	for l: Dictionary in plan["lines"]:
		for p: Array in [l["path"][0], l["path"][-1]]:
			ends.append(f.q(Plan.v2(p)))
	var solid: Array = edge.get_meta("solid", [])
	for c: Node in edge.get_children():
		var at := Vector2((c as Node3D).position.x, (c as Node3D).position.z)
		if at.length() > 1.0 and ends.any(func(e: Vector2) -> bool: return e.distance_to(at) < 3.6):
			solid = solid.filter(func(b: Array) -> bool: return Vector2(b[0].origin.x, b[0].origin.z).distance_to(at) > 0.1)
			c.free()
	edge.set_meta("solid", solid)
	return edge


func _undress(id: String) -> void:
	_yards.erase(id)
	if id == END:
		_shelter = null
		_case = null


## Something of the plan on its place in the yard; its colliders with it.
func _put(y: Dictionary, n: Node3D, at: Vector2, yaw: float = 0.0) -> Node3D:
	var f: Field = y["field"]
	f.yard.add_child(n)
	var q: Vector2 = f.q(at)
	n.position = Vector3(q.x, 0.0, q.y)
	n.rotation.y = -yaw if f.mirror else yaw
	var solid: Array = n.get_meta("solid", [])
	if solid.is_empty():
		return n
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for s: Array in solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[1]
		shape.shape = box
		shape.transform = s[0]
		body.add_child(shape)
		var mid: Vector3 = n.transform * (s[0] as Transform3D).origin
		var p: Vector2 = f.q(Vector2(mid.x, mid.z))
		(y["round"] as Array).append(Vector3(p.x, p.y, Vector2(s[1].x, s[1].z).length() * 0.5))
	n.add_child(body)
	return n


## A line's prints as the yard has them: a mirrored field has left and right changed as well.
static func _turned(f: Field, line: Dictionary) -> Array:
	var out: Array = []
	for k: int in (line["prints"] as Array).size():
		var p: Array = (line["prints"][k] as Array).duplicate()
		var at: Vector3 = p[0]
		if f.mirror:
			p[0] = Vector3(-at.x, at.y, -at.z)
			p[1] = not bool(p[1])
		out.append(p)
	return out


static func _stick(f: Field, prints: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in range(0, prints.size(), 2):
		var at: Vector3 = prints[k][0]
		out.append(f.q(Vector2(at.x, at.y) + Vector2(-cos(at.z), sin(at.z)) * 0.62 + Vector2(sin(at.z), cos(at.z)) * 0.3))
	return out


## What a heavy box leaves: its bottom, pressed into the snow, with the edges of its two feet.
static func _box_mark() -> Node3D:
	var g := Props.Geo.new()
	for b: Array in [[Vector2.ZERO, Vector2(0.8, 0.36), 0.07], [Vector2(-0.55, 0), Vector2(0.1, 0.42), 0.13], [Vector2(0.55, 0), Vector2(0.1, 0.42), 0.13]]:
		var c: Vector2 = b[0]
		var h: Vector2 = b[1]
		Props._pedestal(g, Props._ccw(PackedVector2Array([c + Vector2(-h.x, -h.y), c + Vector2(h.x, -h.y), c + h, c + Vector2(-h.x, h.y)])), b[2], 1.0, 3)
	var mi := MeshInstance3D.new()
	mi.name = "Box"
	mi.mesh = g.commit()
	mi.material_override = Props._ice_mat("bars", false)
	mi.set_instance_shader_parameter("heavy", 1.0)
	return mi


# --- The boots -----------------------------------------------------------------------------------------

func _look_at_boots(k: int) -> void:
	var pair: Dictionary = Plan.data()["boots"][k]
	_snd("thunk", 1.2, -14.0)
	_wren(str(pair["line"]))
	if pair["who"] == Plan.HER:
		count("rime_tracks_boots", 1)


func _wren(line: String) -> void:
	if world.get("wren") != null:
		world.get("wren").line_started.emit(tr(line), 2)
	else:
		Subtitles.say(tr(line), "wren")


func _snd(name_: String, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play(name_, pitch * randf_range(0.96, 1.04), db)


# --- The flags -----------------------------------------------------------------------------------------

func _may_choose(n: int) -> bool:
	return n == now() and not _busy


func _flag_words(n: int, i: int) -> String:
	return tr("look again") if "%d:%d" % [n, i] in state["tried"] else tr("she left this way")


func _choose(n: int, i: int) -> void:
	var y: Dictionary = _yards.get(name_of(n), {})
	if y.is_empty() or not _may_choose(n):
		return
	var flag: Dictionary = fields[n]["flags"][i]
	_snd("thunk", 0.85, -8.0)
	if bool(flag.get("right", false)):
		_raise(y["flags"][i])
		count(key_of(n), 1)
		return
	var id: String = "%d:%d" % [n, i]
	if not id in state["tried"]:
		(state["tried"] as Array).append(id)
		_since = minf(_since, HINT_S - 25.0)
		keep()
		_show_find(y, i, true)
	_wren(str(flag["line"]))


func _raise(pole: Node3D) -> void:
	var tw: Tween = pole.create_tween()
	tw.tween_method(_hoist.bind(pole), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)


static func _hoist(k: float, pole: Node3D) -> void:
	Props.set_flag(pole, k)


## The small thing that lies at a wrong flag. It was under the snow there until he asked.
func _show_find(y: Dictionary, i: int, fresh: bool) -> void:
	var flag: Dictionary = (y["plan"] as Dictionary)["flags"][i]
	var at: Vector2 = Plan.v2(flag["at"])
	var along: Vector2 = at.normalized().orthogonal()
	var f: Field = y["field"]
	var side: float = 1.0
	if fresh and f.to_plan(lumi().global_position).distance_to(at + along * 1.7) < 1.3:
		side = -1.0  # not under his feet
	var spot: Vector2 = at + along * 1.7 * side - at.normalized() * 0.5
	var find: Node3D = Props.finds(str(flag["find"]))
	find.set_meta("solid", [])
	_put(y, find, spot, atan2(-at.x, -at.y))
	(y["finds"] as Dictionary)[i] = find
	if fresh:
		_puff(f, spot)


# --- Loose snow ---------------------------------------------------------------------------------------

func _lay_powder(y: Dictionary) -> void:
	var plan: Dictionary = y["plan"]
	var n: int = Plan.side(plan)
	var start: PackedByteArray = Plan.powder(plan)
	y["blown"] = Plan.unpack(str((state["blown"] as Dictionary).get(str(y["n"]), "")), n * n)
	y["start"] = start
	y["spots"] = []
	var px: int = n * PX
	var img := Image.create(px, px, false, Image.FORMAT_L8)
	for j: int in px:
		for i: int in px:
			var v: float = _snow_at(y, _px_mid(y, i, j))
			img.set_pixel(i, j, Color(v, v, v))
	y["img"] = img
	y["mask"] = ImageTexture.create_from_image(img)
	y["powder"] = _put(y, Props.powder(float(plan["r"])), Vector2.ZERO)
	Props.set_powder(y["powder"], y["mask"])


## A pixel's middle in the plan. The mask lies in the yard, which may be mirrored.
static func _px_mid(y: Dictionary, i: int, j: int) -> Vector2:
	var half: float = Plan.side(y["plan"]) * 0.5
	return (y["field"] as Field).q(Vector2((i + 0.5) / PX - half, (j + 0.5) / PX - half))


## How much lies at a place: the four cells round it, softly.
static func _snow_at(y: Dictionary, q: Vector2) -> float:
	var v: float = 0.0
	var base: Vector2 = (q - Vector2(0.5, 0.5)).floor() + Vector2(0.5, 0.5)
	var t: Vector2 = q - base
	for k: int in 4:
		var c: int = Plan.cell_at(y["plan"], base + Vector2(k % 2, k >> 1))
		if c >= 0 and y["start"][c] != 0 and y["blown"][c] == 0:
			v += (t.x if k % 2 else 1.0 - t.x) * (t.y if k > 1 else 1.0 - t.y)
	return v


## Lumi's hover blows the loose snow aside where he goes. What is blown counts at once.
func _blow(y: Dictionary, at: Vector2, r: float) -> bool:
	var fresh: bool = false
	var plan: Dictionary = y["plan"]
	var reach: int = ceili(r)
	for dz: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var c: int = Plan.cell_at(plan, at + Vector2(dx, dz))
			if c >= 0 and y["start"][c] != 0 and y["blown"][c] == 0 and Plan.cell_mid(plan, c).distance_to(at) < r:
				y["blown"][c] = 1
				fresh = true
	if fresh:
		(state["blown"] as Dictionary)[str(y["n"])] = Plan.pack(y["blown"])
		(y["spots"] as Array).append(at)
	return fresh


## The picture follows: near each of y["spots"] the snow goes soft and thin, then it is gone. A spot is
## done when nothing changes round it any more; Lumi may be far off by then.
func _drift(y: Dictionary, delta: float) -> void:
	var img: Image = y["img"]
	var f: Field = y["field"]
	var half: float = Plan.side(y["plan"]) * 0.5
	var left: Array = []
	for at: Vector2 in y["spots"]:
		var l: Vector2 = (f.q(at) + Vector2(half, half)) * PX
		var moved: bool = false
		for j: int in range(maxi(0, int(l.y) - 6), mini(img.get_height(), int(l.y) + 7)):
			for i: int in range(maxi(0, int(l.x) - 6), mini(img.get_width(), int(l.x) + 7)):
				var had: float = img.get_pixel(i, j).r
				if had > 0.0:
					var v: float = move_toward(had, minf(had, _snow_at(y, _px_mid(y, i, j))), delta * 2.6)
					if had - v > 0.004:
						img.set_pixel(i, j, Color(v, v, v))
						moved = true
		if moved:
			left.append(at)
	y["spots"] = left
	(y["mask"] as ImageTexture).update(img)


func _puff(f: Field, at: Vector2) -> void:
	var p: Node3D = Props.puff()
	f.yard.add_child(p)
	var q: Vector2 = f.q(at)
	p.position = Vector3(q.x, 0.1, q.y)
	_snd("steam_breath", 1.5, -24.0)


# --- Every frame --------------------------------------------------------------------------------------

func _live(delta: float) -> void:
	if _search != null:
		if _search.step() or _search.step():
			_placed()
		return
	_puff_wait -= delta
	for id: String in _yards:
		var y: Dictionary = _yards[id]
		if y.has("img"):
			var f: Field = y["field"]
			if f.holds(lumi().global_position, -1.0):
				var at: Vector2 = f.to_plan(lumi().global_position)
				if _blow(y, at, BLOW_M):
					if _puff_wait <= 0.0:
						_puff_wait = 0.45
						_puff(f, at)
					_found(y)
			if not (y["spots"] as Array).is_empty():
				_drift(y, delta)
	var n: int = now()
	if n < 0 or n >= fields.size() or not _yards.has(name_of(n)):
		return
	_follow(_yards[name_of(n)], delta)


## Something under the snow that WREN has a word about.
func _found(y: Dictionary) -> void:
	var found: Dictionary = (y["plan"] as Dictionary).get("found", {})
	if found.is_empty() or int(y["n"]) in (state["said"] as Array).map(func(v: Variant) -> int: return int(v)):
		return
	var c: int = Plan.cell_at(y["plan"], Plan.v2(found["at"]))
	if y["blown"][c] != 0:
		(state["said"] as Array).append(int(y["n"]))
		_wren(str(found["line"]))


## How far he has followed her line, and the hint: after a while without progress the next few prints of
## hers glow softly, and the wind takes the loose snow off them.
func _follow(y: Dictionary, delta: float) -> void:
	var f: Field = y["field"]
	var way: Array = y["way"]
	if f.holds(lumi().global_position, -2.0):
		_since += delta
		var at: Vector2 = f.to_plan(lumi().global_position)
		for k: int in range(mini(int(state["along"]) + 10, way.size() - 1), int(state["along"]), -1):
			if (way[k][0] as Vector2).distance_to(at) < NEAR_LINE_M:
				state["along"] = k
				_since = 0.0
				break
	if _glow.is_empty():
		if _since > HINT_S:
			_start_hint(y)
		return
	var past: bool = int(state["along"]) >= _glow[1] and _glow[1] < way.size() - 1
	_glow_k = move_toward(_glow_k, 0.0 if past else 1.0, delta * 0.6)
	_set_glow(y, _glow_k * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.0016)))
	if past and _glow_k <= 0.0:
		_glow.clear()


func _start_hint(y: Dictionary) -> void:
	var way: Array = y["way"]
	var from: int = clampi(int(state["along"]) + 1, 0, maxi(0, way.size() - HINT_PRINTS))
	var to: int = mini(from + HINT_PRINTS, way.size()) - 1
	while to < way.size() - 1 and (way[to][1] < 0 or way[maxi(from, to - 2)][1] < 0):
		to += 1  # where the sledge carried her there is no print to light: on to where they begin again
	_glow = [from, to]
	_glow_k = 0.0
	if y.has("img"):
		var gusts: Array = []
		for k: int in range(from, to + 1):
			if _blow(y, way[k][0], 1.3):
				gusts.append(way[k][0])
		if not gusts.is_empty():
			_puff(y["field"], gusts[0])
			_found(y)


func _set_glow(y: Dictionary, k: float) -> void:
	var spans: Dictionary = {}  # line -> [first print, last print]
	for i: int in range(_glow[0], _glow[1] + 1):
		var at: Array = y["way"][i]
		if int(at[1]) >= 0:
			var s: Array = spans.get_or_add(at[1], [at[2], at[2]])
			s[1] = at[2]
	for line: int in spans:
		Props.set_glow(y["nodes"][line], spans[line][0], spans[line][1], k)


# --- The shelter --------------------------------------------------------------------------------------

func _dress_end(y: Dictionary) -> void:
	_put_shelter(y, counted("rime_tracks_shelter") > 0)


func _put_shelter(y: Dictionary, open: bool) -> void:
	_shelter = _put(y, Props.shelter(open), Plan.v2((y["plan"] as Dictionary)["at"]))
	_case = Props.fiddle_case(open)
	_shelter.add_child(_case)
	_case.position = Vector3(0.0, 0.0, 0.5)
	_case.visible = open
	var door := Node3D.new()
	_shelter.add_child(door)
	door.position.z = 3.2
	usable(door, 2.4, _shelter_words, _use_shelter, func() -> bool: return not _busy and now() >= fields.size())


func _shelter_words() -> String:
	return tr("read her note") if counted("rime_tracks_shelter") > 0 else tr("look inside")


func _use_shelter() -> void:
	if counted("rime_tracks_shelter") > 0:
		_note()
	else:
		_look_inside()


func _note() -> void:
	var note: Dictionary = Plan.data()["shelter"]["note"]
	read(tr("A NOTE IN THE FIDDLE CASE"), tr(str(note["title"])), tr(str(note["body"])))


## The last scene: the case in the shelter, the two lines that go back, then her note. The step counts
## when it ends or is skipped; a game closed in it asks for the shelter again.
func _look_inside() -> void:
	_busy = true
	var f: Field = _yards[END]["field"]
	var lines: Array = PlanetFiles.read("rime", "story.json").get("tracks", [])
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	_open_shelter()
	_set_lumi(f, Vector2(-1.9, 1.4), Vector2(1.6, -3.4))
	_shot(film.cam, f, INTO[0], INTO[1], 9.0, 52.0)
	film.fade_to(0.0, 1.0)
	await film.hold(1.6)
	if lines.size() > 0:
		film.wren(tr(str(lines[0])))
	if not await film.hold(6.2):
		film.fade_to(1.0, 0.5)
		await film.hold(0.6)
		_shot(film.cam, f, BACK[0], BACK[1], 15.0, 56.0)
		film.fade_to(0.0, 0.8)
		await film.hold(0.8)
		for i: int in range(1, lines.size()):
			film.wren(tr(str(lines[i])))
			if await film.hold(6.4):
				break
	count("rime_tracks_shelter", 1)
	film.fade_to(1.0, 0.6)
	await get_tree().create_timer(0.7).timeout
	_set_lumi(f, Vector2(0.0, 0.4), Vector2(0.0, -1.0))
	await film.end()
	await StoryScene.screen_free(self, world)  # Esc twice, and the pause menu is up by now
	_busy = false
	_note()


## The blocks that close it are taken out, and the case in it stands open. It is the whole shelter anew, with
## its colliders and the place to read her note at: on a hidden one nobody can press E.
func _open_shelter() -> void:
	_shelter.hide()
	_shelter.queue_free()
	_put_shelter(_yards[END], true)


func _set_lumi(f: Field, at: Vector2, look: Vector2) -> void:
	if lumi().has_method("place_on_sphere"):
		lumi().call("place_on_sphere", f.from_plan(at, 0.1), (f.from_plan(at + look) - f.from_plan(at)).normalized())


func _shot(cam: Camera3D, f: Field, eye: Array, look: Array, seconds: float, fov: float) -> void:
	var up: Vector3 = f.global_basis.y
	var go := func(k: float) -> void:
		var e: Vector3 = (eye[0] as Vector3).lerp(eye[1], k)
		var l: Vector3 = (look[0] as Vector3).lerp(look[1], k)
		cam.look_at_from_position(f.from_plan(Vector2(e.x, e.z), e.y), f.from_plan(Vector2(l.x, l.z), l.y), up)
	cam.fov = fov
	go.call(0.0)
	cam.create_tween().tween_method(go, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# --- The card and the test player ----------------------------------------------------------------------

## The marker stands at the boots, where her line comes onto a field, and at the shelter.
func _mark(_def: Dictionary) -> Variant:
	var n: int = now()
	var y: Dictionary = _yards.get(name_of(maxi(n, 0)), {})
	if y.is_empty():
		var there: Variant = place_of(name_of(maxi(n, 0)))
		return there if there != null else terrain.ground(hubs[SITE])  # a moment, while the fields look for their places
	var f: Field = y["field"]
	if n < 0:
		return f.from_plan(RACK + Vector2(0.0, -1.2))
	if n >= fields.size():
		return f.from_plan(Plan.v2(y["plan"]["at"]) + Vector2(0.0, 4.4))
	return f.from_plan(y["way"][0][0])


func trail_bot(_def: Dictionary) -> Dictionary:
	var n: int = now()
	var y: Dictionary = _yards.get(name_of(maxi(n, 0)), {})
	if y.is_empty():
		var to: Variant = place_of(name_of(maxi(n, 0)))
		return {"pos": to, "near": 8.0, "press": false} if to is Vector3 else {}
	if _busy:
		return {}
	var f: Field = y["field"]
	if n < 0:
		var k: int = (Plan.data()["boots"] as Array).find_custom(func(b: Dictionary) -> bool: return b["who"] == Plan.HER)
		return _round_things(y, f.to_plan((y["finds"]["boots%d" % k] as Node3D).global_position) + Vector2(0.0, -1.1), 0.45, true)
	if n >= fields.size():
		return _round_things(y, Plan.v2(y["plan"]["at"]) + Vector2(0.0, 4.4), 0.6, true)
	var along: int = int(state["along"])
	var way: Array = y["way"]
	if along < way.size() - 2:  # along her line, as somebody does who looks at it
		return _round_things(y, way[mini(along + 3, way.size() - 1)][0], 0.5, false)
	return _round_things(y, Plan.v2(y["plan"]["flags"][Plan.right_flag(y["plan"])]["at"]), 1.9, true)


## A straight line may lead into the hut: first to a place beside it.
func _round_things(y: Dictionary, to: Vector2, near: float, press: bool) -> Dictionary:
	var f: Field = y["field"]
	var from: Vector2 = f.to_plan(lumi().global_position)
	for r: Vector3 in y["round"]:
		var c := Vector2(r.x, r.y)
		var close: Vector2 = Geometry2D.get_closest_point_to_segment(c, from, to)
		if close.distance_to(c) < r.z + 0.6 and close.distance_to(to) > 0.3 and close.distance_to(from) > 0.05 and c.distance_to(to) > r.z + 0.6:
			var side: Vector2 = (to - from).normalized().orthogonal()
			side *= 1.0 if (close - c).dot(side) >= 0.0 else -1.0
			return {"pos": f.from_plan(c + side * (r.z + 1.2)), "near": 0.4, "press": false}
	return {"pos": f.from_plan(to), "near": near, "press": press}


# --- The picture stage ---------------------------------------------------------------------------------

## Field n as a player finds it. blow: true takes all the loose snow off. The shot's places are in the plan.
func _stage_at(shot: Dictionary, n: int, blow: bool = false) -> void:
	GameState.stats["rime_tracks_boots"] = 1
	for k: int in fields.size():
		GameState.stats[key_of(k)] = 1 if k < n else 0
	var y: Dictionary = _yards[name_of(n)]
	var f: Field = y["field"]
	if y.has("img") and blow:
		for c: int in (y["start"] as PackedByteArray).size():
			y["blown"][c] = 1
		(y["img"] as Image).fill(Color.BLACK)
		(y["mask"] as ImageTexture).update(y["img"])
	var into: Transform3D = f.global_transform.affine_inverse()
	for part: String in ["eye", "look"]:
		var p: Vector3 = shot["plan_" + part]
		shot[part] = into * f.from_plan(Vector2(p.x, p.z), p.y)
	if shot.has("open") and not _case.visible:
		_open_shelter()
	if shot.has("finds"):
		for i: int in 3:
			if i != Plan.right_flag(y["plan"]) and not (y["finds"] as Dictionary).has(i):
				_show_find(y, i, false)
	if shot.has("glow"):
		_start_hint(y)
	if shot.has("plan_lumi"):
		lumi().global_position = f.from_plan(shot["plan_lumi"])


func _take(name_: String, n: int, eye: Vector3, look: Vector3, more: Dictionary = {}) -> Dictionary:
	var shot: Dictionary = {"name": name_, "ice": name_of(n), "plan_eye": eye, "plan_look": look, "eye": eye, "look": look, "plan_lumi": Vector2(look.x, look.z).lerp(Vector2(eye.x, eye.z), 0.35)}
	shot.merge(more, true)
	shot["set"] = _stage_at.bind(shot, n, bool(more.get("blow", false)))
	return shot


func stage_shots() -> Array:
	_all_laid = true
	var out: Array = []
	for n: int in fields.size() + 1:
		var r: float = plan_of(n)["r"]
		out.append(_take("over_%d" % (n + 1), n, Vector3(0, r * 1.25, r * 1.2), Vector3(0, 0, 1.5), {"blow": true, "plan_lumi": Vector2(0, r - 1.5)}))
	# as the player's camera sees it: 8.6 m behind Lumi, 3 m up
	for v: Array in [["boots", 0, Vector2(-0.6, 7.2), 160.0], ["soles", 0, Vector2(-2.6, 3.2), 0.0], ["crowd", 2, Vector2(0, 6.5), 0.0], ["crowd_exit", 2, Vector2(7, -9), 40.0], ["load", 3, Vector2(1.5, 7.5), 0.0],
			["crossing", 5, Vector2(3, 4.5), 0.0], ["box", 3, Vector2(1.6, 1.2), 0.0], ["sledge", 4, Vector2(-1, 14.5), -20.0], ["sledge_off", 4, Vector2(6.5, -1.6), 20.0], ["cross", 5, Vector2(6.8, 10.5), -40.0], ["cross_2", 5, Vector2(-6, -2.5), -50.0], ["looked_back", 1, Vector2(1.5, 2.5), 0.0]]:
		for hour: String in ["", "_day"]:
			out.append(_play_shot(v[0] + hour, v[1], v[2], deg_to_rad(v[3]), {"blow": true, "day": hour != ""}))
	out.append(_play_shot("powder", 1, Vector2(-3, 10), 0.0, {}))
	out.append(_play_shot("glow", 2, Vector2(-1, 17), 0.0, {"glow": true, "wait": 2.5}))
	out.append(_play_shot("shelter", fields.size(), Vector2(1.5, 3.5), deg_to_rad(-15.0), {}))
	out.append(_play_shot("two_lines", fields.size(), Vector2(3.5, 1), deg_to_rad(110.0), {}))
	for k: int in 2:
		out.append(_take("film_in_%d" % k, fields.size(), INTO[0][k], INTO[1][k], {"open": true, "plan_lumi": Vector2(-1.9, 1.4)}))
		out.append(_take("film_back_%d" % k, fields.size(), BACK[0][k], BACK[1][k], {"open": true, "plan_lumi": Vector2(-1.9, 1.4)}))
	out.append(_take("film_day", fields.size(), INTO[0][1], INTO[1][1], {"open": true, "day": true, "plan_lumi": Vector2(-1.9, 1.4)}))
	out.append(_take("finds", 1, Vector3(-7.5, 2.0, -10.5), Vector3(-11.5, 0.2, -15.0), {"finds": true}))
	return out


## ahead: which way he looks, 0 the far side, to the right.
func _play_shot(name_: String, n: int, at: Vector2, ahead: float, more: Dictionary) -> Dictionary:
	var d := Vector2(sin(ahead), -cos(ahead))
	var eye: Vector2 = at - d * 8.1
	return _take(name_, n, Vector3(eye.x, 3.2, eye.y), Vector3(at.x + d.x * 2.0, 0.6, at.y + d.y * 2.0), {"plan_lumi": at}.merged(more))
