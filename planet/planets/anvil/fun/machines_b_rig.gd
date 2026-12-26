extends Node3D
## One woken machine and what it can do (machines_b.gd puts it up at the base Lumi is at). It lies in the
## base's own frame, so every place here is a place in that base's builder (anvil_hubs.gd, anvil_sites.gd).
## wake() is the show when the landmark is woken, play(n) what the n-th use of its stand does; both return
## how long they take. Everything moves on tweens of this node: they end with it, and nothing runs idle.

const Props := preload("res://planet/planets/anvil/fun/machines_b_props.gd")
const SCALE: Array[int] = [0, 2, 4, 5, 7, 9, 11, 12]  # one octave, do to do

var fun: AnvilFun
var site: int = -1
var stand: Node3D
var arm: Node3D
## More things to work besides the stand: [{node, reach, prompt, use, enabled}].
var handles: Array[Dictionary] = []
var busy: bool = false
## What the turntable was left at (saved by the engine).
var turned: float = 0.0

var _bits: Dictionary = {}
var _light: OmniLight3D


func setup(p_site: int, kind: String, at: Transform3D, fresh: bool) -> void:
	site = p_site
	set_process(false)  # both run only while something needs them
	set_physics_process(false)
	stand = Props.stand(kind)
	stand.name = "Stand"
	add_child(stand)
	stand.transform = at
	arm = stand.get_node("Arm") as Node3D
	var solid: StaticBody3D = PropColliders.body(self, "StandBody")
	solid.global_transform = global_transform
	if kind == "mallet":
		PropColliders.add_box(solid, at * Transform3D(Basis(), Vector3(0, 0.7, 0)), Vector3(9.4, 1.4, 0.4))
	else:
		PropColliders.add_cyl_at(solid, at * Transform3D(Basis(), Vector3(0, 0.6, 0)), 0.5, 1.2)
	if has_method("_set_%d" % site):
		call("_set_%d" % site, fresh)


func wake() -> float:
	return _run(call("_wake_%d" % site))


func play(n: int) -> float:
	_pull()
	return _run(call("_play_%d" % site, n))


func _run(sec: float) -> float:
	busy = true
	var t: Tween = create_tween()
	t.tween_interval(sec)
	t.tween_callback(func() -> void: busy = false)
	return sec


# --- Small tools ----------------------------------------------------------------------------------

func _later(sec: float, what: Callable) -> void:
	var t: Tween = create_tween()
	t.tween_interval(maxf(sec, 0.01))
	t.tween_callback(what)


func _sound(nm: String, at: Vector3, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play_at(nm, global_transform * at, pitch, db, 0.0, "", 16.0)


## Our own sound once it is recorded, till then one that fits.
func _own(nm: String, or_else: String, at: Vector3, pitch: float = 1.0, or_pitch: float = 1.0, db: float = 0.0) -> void:
	if Audio.has_sound("an_fun_" + nm):
		_sound("an_fun_" + nm, at, pitch, db)
	else:
		_sound(or_else, at, pitch * or_pitch, db)


static func _step(k: int) -> float:
	return pow(2.0, (SCALE[posmod(k, 7)] + 12 * floori(k / 7.0)) / 12.0)


## Moves one number of a thing's shader. (Not tween_property: a run without a window knows no uniforms.)
static func _fade(t: Tween, on: GeometryInstance3D, what: String, from: float, to: float, sec: float) -> MethodTweener:
	var mat: ShaderMaterial = on.material_override as ShaderMaterial
	return t.tween_method(func(k: float) -> void: mat.set_shader_parameter(what, k), from, to, sec)


## Puffs that are gone after sec.
func _puff(from: Array[Vector3], sec: float, want: Dictionary) -> void:
	var m: MultiMeshInstance3D = Props.puffs(from, want)
	add_child(m)
	var t: Tween = create_tween()
	_fade(t, m, "age", 0.0, 1.0, sec)
	t.tween_callback(m.queue_free)


func _steam(at: Vector3, big: float, sec: float = 3.5) -> void:
	_puff([at], sec, {"per": 9, "life": 0.6, "drift": Vector3(0.6, 5.0, 0.3) * big, "spread": 1.1 * big, "sway": 0.3, "size_from": 0.7 * big, "size_to": 3.0 * big, "strength": 0.55})


## A ring of steam that opens as it rises.
func _smoke_ring(at: Vector3, r: float, rise: float, sec: float, tint := Color(0.93, 0.92, 0.9)) -> void:
	var from: Array[Vector3] = []
	for k: int in 26:
		from.append(at + Vector3(cos(TAU * k / 26.0), 0, sin(TAU * k / 26.0)) * r)
	_puff(from, sec, {"per": 1, "ring": true, "life": 1.0, "drift": Vector3(0, rise, 0), "spread": r * 1.1, "size_from": r * 0.5, "size_to": r * 0.95, "strength": 0.75, "ease": 0.8, "tint": tint})


## The stand's moving part, once there and back.
func _pull() -> void:
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	match site:
		17:
			t.tween_property(arm, "rotation:x", 0.65, 0.35)
			t.tween_property(arm, "rotation:x", -0.35, 0.8).set_delay(0.5)
			_sound("clunk", stand.position, 0.8, -3.0)
		18:
			t.tween_property(arm, "rotation:z", -TAU, 1.8).from(0.0)
			_sound("squeak", stand.position, 0.7, -8.0)
		14:
			t.tween_property(arm, "position:y", arm.position.y - 0.28, 0.25)
			t.tween_property(arm, "position:y", 2.42, 0.5).set_delay(0.3)
			_sound("clink", stand.position, 0.7, -5.0)
		15:
			t.tween_property(arm, "rotation:x", TAU * 2.0, 2.0).from(0.0)
			_sound("servo", stand.position, 0.7, -8.0)
		9:
			t.tween_property(arm, "rotation:x", -1.5, 0.25)
			t.tween_property(arm, "rotation:x", 0.0, 0.2).set_delay(0.5)
			_sound("clunk", stand.position, 1.3, -5.0)
		19:
			t.tween_property(arm, "scale", Vector3(1.5, 1.9, 1.5), 0.25)
			t.tween_property(arm, "scale", Vector3.ONE, 0.6)
		7:
			for k: int in 3:
				t.tween_property(arm, "scale:y", 0.35, 0.3)
				t.tween_property(arm, "scale:y", 1.0, 0.35)
			_sound("steam_breath", stand.position, 1.5, -10.0)
		8:
			for k: int in 2:
				t.tween_property(arm, "rotation:z", 0.75, 0.3)
				t.tween_property(arm, "rotation:z", 0.0, 0.35)
			_sound("squeak", stand.position, 0.9, -9.0)


func _lamp(at: Vector3, tint: Color, reach: float) -> OmniLight3D:
	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.omni_range = reach
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	_light.position = at
	return _light


## The rig's one light swells to this and dies away again.
func _swell(energy: float, up_s: float, hold_s: float, down_s: float) -> void:
	_light.visible = true
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(_light, "light_energy", energy, up_s)
	t.tween_property(_light, "light_energy", 0.0, down_s).set_delay(hold_s)
	t.tween_callback(func() -> void: _light.visible = false)


# --- 17 Roundhouse End: the turntable ------------------------------------------------------------
# The base's builder makes the roundhouse, the deck and the engine on it as one mesh. The deck and the
# engine are cut out of it here (_cut), with their part of the base's collider, so the real one turns.

const PIT := Vector3(0, 0, -22.5)
const PIT_R: float = 8.9
const DECK_YAW: float = PI * 0.5 + 0.5     # how it is built (_roundhouse_end)
const TRACK: float = PI * 17.0 / 180.0     # from one stall's track to the next
const FIRST: float = -0.055                # from how it is built to the nearest stall's track

var _deck: AnimatableBody3D
var _goal: float = 0.0
var _pace: float = 0.0      # rad/s now
var _top: float = 0.0


func _set_17(_fresh: bool) -> void:
	_deck = AnimatableBody3D.new()
	_deck.name = "Turntable"
	_deck.sync_to_physics = false
	_deck.collision_layer = PhysLayers.WORLD
	_deck.collision_mask = 0
	add_child(_deck)
	_deck.position = PIT
	var gear: Node3D = Props.deck_gear()
	gear.name = "Gear"
	gear.rotation.y = DECK_YAW
	_deck.add_child(gear)
	for s: float in [0.0, PI]:
		var shape := CollisionShape3D.new()
		shape.shape = PropColliders.box_shape(Vector3(1.5, 0.1, Props.PLANK[0].distance_to(Props.PLANK[1])))
		shape.transform = Transform3D(Basis(Vector3.UP, DECK_YAW + s), Vector3.ZERO) * Props.plank()
		_deck.add_child(shape)
	_goal = turned
	refit()
	handles.append({"node": gear.get_node("Arm"), "reach": 1.9, "prompt": "bell", "use": _ring_deck, "enabled": _aboard})


func _ring_deck() -> void:
	var bell: Node3D = _deck.get_node("Gear/Arm") as Node3D
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	for a: float in [0.5, -0.4, 0.25, -0.12, 0.0]:
		t.tween_property(bell, "rotation:x", a, 0.22)
	_own("deck_bell", "ding", PIT, 1.0, 1.15)


## The base's mesh changed (its level rose): cut the deck out of the new one. Does nothing elsewhere.
func refit() -> void:
	if site != 17 or fun == null:  # (none in the preview)
		return
	var prefab: SitePrefab = fun.purpose.sm.prefab(site)
	if prefab == null or prefab.content == null:
		return
	var house: MeshInstance3D = prefab.content.find_child("Roundhouse", true, false) as MeshInstance3D
	if house == null or house.has_meta("deck_cut"):
		return
	house.set_meta("deck_cut", true)
	var was: Mesh = house.mesh
	var rest := ArrayMesh.new()
	var deck := ArrayMesh.new()
	var rest_mats: Array[Material] = []
	var deck_mats: Array[Material] = []
	var kept: Array = []
	for s: int in was.get_surface_count():
		var a: Array = was.surface_get_arrays(s)
		var custom: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if a[Mesh.ARRAY_CUSTOM0] != null else 0
		var parts: Array[PackedInt32Array] = _cut(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
		if not parts[0].is_empty():
			a[Mesh.ARRAY_INDEX] = parts[0]
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, custom)
			rest.surface_set_name(rest.get_surface_count() - 1, (was as ArrayMesh).surface_get_name(s))
			rest_mats.append(house.get_active_material(s))
			kept.append(a.duplicate())
		if not parts[1].is_empty():
			deck.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, parts[1]), [], {}, custom)
			deck_mats.append(house.get_active_material(s))
	if deck.get_surface_count() == 0:
		return
	house.mesh = rest
	for s: int in rest_mats.size():
		house.set_surface_override_material(s, rest_mats[s])
	AutoLod.later(rest, kept)
	var old: Node = _deck.get_node_or_null("Deck")
	if old:
		old.free()
	var m := MeshInstance3D.new()
	m.name = "Deck"
	m.mesh = deck
	m.position = -PIT
	for s: int in deck_mats.size():
		m.set_surface_override_material(s, deck_mats[s])
	_deck.add_child(m)
	_cut_collider(prefab, was)
	_deck.rotation.y = turned


## Triangles that stay, and those that turn: all that stands on the pit's floor inside its kerb.
static func _cut(v: PackedVector3Array, idx: PackedInt32Array) -> Array[PackedInt32Array]:
	var stay := PackedInt32Array()
	var turn := PackedInt32Array()
	var i: int = 0
	while i < idx.size():
		var a: Vector3 = v[idx[i]]
		if _turns(a, v[idx[i + 1]], v[idx[i + 2]]):
			turn.append_array([idx[i], idx[i + 1], idx[i + 2]])
		else:
			stay.append_array([idx[i], idx[i + 1], idx[i + 2]])
		i += 3
	return [stay, turn]


static func _turns(a: Vector3, b: Vector3, c: Vector3) -> bool:
	if absf(a.x) > PIT_R or absf(a.z - PIT.z) > PIT_R:
		return false
	if maxf(a.y, maxf(b.y, c.y)) < 0.28:
		return false
	for p: Vector3 in [a, b, c]:
		if Vector2(p.x, p.z - PIT.z).length_squared() > PIT_R * PIT_R:
			return false
	return true


## The same arrays with only the corners these triangles use.
static func _only(a: Array, idx: PackedInt32Array) -> Array:
	var at: Dictionary = {}
	var order := PackedInt32Array()
	var out_idx := PackedInt32Array()
	for i: int in idx:
		if not at.has(i):
			at[i] = order.size()
			order.append(i)
		out_idx.append(at[i])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for slot: int in Mesh.ARRAY_MAX:
		if a[slot] == null or slot == Mesh.ARRAY_INDEX:
			continue
		@warning_ignore("integer_division")
		var per: int = a[slot].size() / n
		var pick: Variant = a[slot].duplicate()
		pick.resize(order.size() * per)
		for k: int in order.size():
			for q: int in per:
				pick[k * per + q] = a[slot][order[k] * per + q]
		out[slot] = pick
	out[Mesh.ARRAY_INDEX] = out_idx
	return out


func _cut_collider(prefab: SitePrefab, was: Mesh) -> void:
	if prefab.body == null:
		return
	var size: AABB = was.get_aabb()
	for child: Node in prefab.body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		var solid: ConcavePolygonShape3D = shape.shape as ConcavePolygonShape3D if shape else null
		if solid == null:
			continue
		var faces: PackedVector3Array = solid.get_faces()
		var box := AABB(faces[0], Vector3.ZERO)
		for p: Vector3 in faces:
			box = box.expand(p)
		if not box.is_equal_approx(size) and (box.position - size.position).length() + (box.size - size.size).length() > 0.05:
			continue
		var stay := PackedVector3Array()
		var turn := PackedVector3Array()
		for i: int in range(0, faces.size(), 3):
			(turn if _turns(faces[i], faces[i + 1], faces[i + 2]) else stay).append_array([faces[i], faces[i + 1], faces[i + 2]])
		var rest := ConcavePolygonShape3D.new()
		rest.set_faces(stay)
		shape.shape = rest
		var old: Node = _deck.get_node_or_null("DeckShape")
		if old:
			old.free()
		var moving := CollisionShape3D.new()
		moving.name = "DeckShape"
		var deck := ConcavePolygonShape3D.new()
		deck.set_faces(turn)
		moving.shape = deck
		moving.position = -PIT
		_deck.add_child(moving)
		return


## Turns the deck this far (rad), at most this fast (rad/s).
func _turn(by: float, top: float) -> void:
	_goal += by
	_top = top
	set_physics_process(true)
	_own("turntable", "groan", PIT, 1.0, 0.75, -6.0)


func _turn_time(by: float, top: float) -> float:
	return absf(by) / top + 1.6


## Lumi's place on the deck: the deck's own frame, x along it.
func _on_deck() -> Vector3:
	var him: Patch = fun.lumi() if fun != null else null
	return Basis(Vector3.UP, DECK_YAW).inverse() * (_deck.to_local(him.global_position)) if him else Vector3.INF


func _aboard() -> bool:
	var p: Vector3 = _on_deck()
	return absf(p.x) < 8.6 and absf(p.z) < 1.5 and p.y > 0.75 and p.y < 5.0


## In the pit beside the deck: it waits till he is out of the way.
func _in_the_way() -> bool:
	var p: Vector3 = _on_deck()
	return Vector2(p.x, p.z).length() < 9.3 and p.y < 5.0 and not _aboard()


func _physics_process(delta: float) -> void:
	var left: float = _goal - turned
	var want: float = minf(_top, sqrt(absf(left) * 2.0 * 0.16) + 0.012) if not _in_the_way() else 0.0
	_pace = move_toward(_pace, want, delta * (0.16 if want > 0.0 else 1.6))
	var by: float = clampf(_pace * delta, 0.0, absf(left)) * signf(left)
	var aboard: bool = _aboard()
	turned += by
	_deck.rotation.y = turned
	if aboard and by != 0.0:
		_carry(by)
	if absf(_goal - turned) < 0.0005:
		turned = _goal
		_pace = 0.0
		set_physics_process(false)
		_sound("clunk", PIT, 0.55, -2.0)


## Lumi goes round with the deck he stands on. His own steps, the camera and his keys are left alone.
func _carry(by: float) -> void:
	var him: Patch = fun.lumi() if fun != null else null
	var up: Vector3 = global_basis.y.normalized()
	var mid: Vector3 = _deck.global_position
	him.global_position = mid + (him.global_position - mid).rotated(up, by)
	if him.sphere_motor:
		him.sphere_motor.fwd = him.sphere_motor.fwd.rotated(up, by)


## The engine on the deck lets off a little steam. (Its stack is 2.4 m behind its middle.)
func _toot(pitch: float) -> void:
	var stack: Vector3 = PIT + Basis(Vector3.UP, turned + DECK_YAW) * Vector3(-1.9, 5.3, 0)
	_steam(stack, 0.55, 2.4)
	_own("engine_toot", "steam_breath", stack, pitch, 1.3, -4.0)


func _wake_17() -> float:
	_toot(0.8)
	_later(1.0, func() -> void: _turn(TAU + FIRST, 0.95))
	_later(8.2, func() -> void: _toot(1.0))
	return 9.6


func _play_17(n: int) -> float:
	match n % 3:
		0:  # on to another stall
			_turn(TRACK * 3.0, 0.3)
			_later(3.6, func() -> void: _toot(1.0))
			return _turn_time(TRACK * 3.0, 0.3)
		1:  # once round, slowly enough to climb on
			_later(0.6, func() -> void: _toot(0.9))
			_turn(TAU, 0.55)
			return _turn_time(TAU, 0.55) + 1.5
	# It can't make up its mind.
	var at: float = 0.0
	for hop: Array in [[2.0, 0.4], [-1.0, 0.3], [1.0, 0.3], [-2.0, 0.4]]:
		var by: float = TRACK * float(hop[0])
		_later(at + 0.05, func() -> void: _turn(by, float(hop[1])))
		at += _turn_time(by, float(hop[1])) + 0.5
	_later(at - 0.8, func() -> void: _toot(1.6))
	_later(at - 0.3, func() -> void: _toot(0.6))
	return at + 1.0


# --- 16 Blackglass Cut: a row of glass to play ---------------------------------------------------

const TUNE: int = 5
var _tune: Array[int] = []
var _mallet: Tween


func _set_16(_fresh: bool) -> void:
	_bits["light"] = Props.face_light()
	add_child(_bits["light"])
	for k: int in 8:
		var piece: MeshInstance3D = Props.shard(k)
		stand.add_child(piece)
		piece.position = Vector3(-4.2 + k * 1.2, 0.45, 0)
		piece.rotation.y = k * 1.3
		handles.append({"node": piece, "reach": 1.7, "prompt": "", "use": _strike.bind(k), "enabled": Callable()})


func _glass(head: float, power: float) -> void:
	var m: ShaderMaterial = (_bits["light"] as MeshInstance3D).material_override as ShaderMaterial
	m.set_shader_parameter("head", head)
	m.set_shader_parameter("power", power)


func _note(k: int, at: Vector3, db: float = 0.0, octave: float = 1.0) -> void:
	_own("glass_note", "chime", at, _step(k) * octave, 0.75, db)


func _wake_16() -> float:
	var face: MeshInstance3D = _bits["light"]
	face.visible = true
	var mat: ShaderMaterial = face.material_override as ShaderMaterial
	mat.set_shader_parameter("tail", 16.0)
	mat.set_shader_parameter("width", 5.0)
	var t: Tween = create_tween()
	t.tween_method(func(x: float) -> void: _glass(x, 1.2), -38.0, 34.0, 6.0)
	_fade(t, face, "power", 1.2, 0.0, 2.2)
	t.tween_callback(face.hide)
	for k: int in 11:
		_later(0.6 + k * 0.5, _note.bind(k, Vector3(-28.0 + k * 5.6, 6.0, -31.0), -3.0, 0.5))
	return 8.2


func _strike(k: int) -> void:
	var piece: MeshInstance3D = stand.get_node("Shard%d" % k) as MeshInstance3D
	_note(k, stand.position)
	_ring_shard(piece)
	if _mallet:
		_mallet.kill()
	arm.position = piece.position + Vector3(-0.42, 0.05, 0.34)
	_mallet = create_tween()
	_mallet.tween_property(arm, "rotation:z", -0.32, 0.09).from(0.45)
	_mallet.tween_property(arm, "rotation:z", 0.35, 0.3)
	_tune.append(k)


func _ring_shard(piece: MeshInstance3D) -> void:
	var t: Tween = create_tween()
	t.tween_property(piece.material_override, "emission_energy_multiplier", 0.0, 1.1).from(1.3)
	var sway: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	for a: float in [0.05, -0.035, 0.02, 0.0]:
		sway.tween_property(piece, "rotation:z", a, 0.09)


func tune_full() -> bool:
	return _tune.size() >= TUNE


## The wall gives the last notes back: as they were, then an octave down and slower, then the wrong way round.
func _play_16(n: int) -> float:
	var notes: Array[int] = _tune.duplicate()
	_tune.clear()
	var gap: float = 0.42
	var octave: float = 1.0
	match n % 3:
		1:
			gap = 0.75
			octave = 0.5
		2:
			notes.reverse()
	var face: MeshInstance3D = _bits["light"]
	face.visible = true
	var mat: ShaderMaterial = face.material_override as ShaderMaterial
	mat.set_shader_parameter("tail", 0.6)
	mat.set_shader_parameter("width", 3.4)
	var t: Tween = create_tween()
	t.tween_interval(1.0)
	for k: int in notes:
		var x: float = -26.0 + k * 7.4
		t.tween_callback(_note.bind(k, Vector3(x, 6.0, -31.0), -2.0, octave))
		t.tween_method(func(p: float) -> void: _glass(x, p), 1.6, 0.15, gap)
	_fade(t, face, "power", 0.15, 0.0, 0.8)
	t.tween_callback(face.hide)
	return 1.0 + gap * notes.size() + 1.0


# --- 18 Pipe Orchard: the Manifold Tree's own weather --------------------------------------------

const TREE := Vector3(0, 0, -24)
var _tins: Array[Vector3] = []


func _set_18(_fresh: bool) -> void:
	for a: float in [20.0, 42.0, 63.0, 117.0, 138.0, 160.0]:
		_tins.append(TREE + Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * 6.5)
	add_child(Props.tins(_tins))
	_bits["bow"] = Props.rainbow(6.5)
	add_child(_bits["bow"])
	(_bits["bow"] as Node3D).position = TREE + Vector3(0, 1.2, 7.2)
	(_bits["bow"] as Node3D).visible = false


## The open ends of the branches (anvil_hubs.gd manifold_tree at 21.5 m).
static func branch_ends() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h: float = 21.5
	var s: float = h / 13.5
	var tiers: Array = [[h * 0.4, 5.2 * s, 6], [h * 0.64, 4.0 * s, 6], [h * 0.86, 2.8 * s, 5]]
	for ti: int in 3:
		for k: int in int(tiers[ti][2]):
			var a: float = TAU * k / float(tiers[ti][2]) + ti * 0.5
			out.append(TREE + Vector3(cos(a) * tiers[ti][1], float(tiers[ti][0]) + 0.8 + (1.6 - ti * 0.3) * s, sin(a) * tiers[ti][1]))
	return out


func _mist(sec: float, per: int) -> void:
	_puff(branch_ends(), sec, {"per": per, "life": 0.55, "drift": Vector3(0.8, -8.5, 0.6), "spread": 1.6, "sway": 0.8, "size_from": 0.8, "size_to": 3.6, "strength": 0.3, "ease": 1.15, "tint": Color(0.88, 0.94, 0.96)})
	_own("mist", "steam_breath", TREE + Vector3(0, 9, 0), 1.0, 0.7, -6.0)


func _bow(wait: float, hold: float) -> void:
	var bow: MeshInstance3D = _bits["bow"]
	bow.visible = true
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	_fade(t, bow, "strength", 0.0, 0.34, 1.6).set_delay(wait)
	_fade(t, bow, "strength", 0.34, 0.0, 1.8).set_delay(hold)
	t.tween_callback(bow.hide)


func _wake_18() -> float:
	_own("pipes_knock", "clunk", TREE, 1.0, 0.7, -5.0)
	_later(0.7, func() -> void: _own("pipes_knock", "clunk", TREE + Vector3(0, 9, 0), 1.0, 0.95, -6.0))
	_later(1.3, _mist.bind(8.0, 4))
	_bow(3.2, 1.8)
	return 9.6


func _play_18(n: int) -> float:
	match n % 3:
		0:
			_mist(6.0, 3)
			_bow(1.6, 1.4)
			return 6.6
		1:  # the drips play the tins
			for k: int in 12:
				_later(0.5 + k * 0.42, _drip.bind([5, 3, 4, 2, 3, 1, 0, 1, 2, 4, 3, 5][k]))
			return 6.6
	# Hiccups.
	for k: int in 3:
		var big: float = [0.8, 0.55, 1.5][k]
		_later([0.5, 2.0, 4.2][k], func() -> void:
			_smoke_ring(TREE + Vector3(0, 24.0, 0), 1.2 * big, 6.0, 3.6)
			_smoke_ring(stand.position + Vector3(0, 1.6, -0.6), 0.25 * big, 2.2, 1.8)
			_own("hiccup", "rubber_duck", stand.position, 1.2 - 0.3 * big, 0.55, -5.0)
			var t: Tween = create_tween().set_trans(Tween.TRANS_BACK)
			t.tween_property(arm, "scale", Vector3.ONE * (1.0 + 0.16 * big), 0.08)
			t.tween_property(arm, "scale", Vector3.ONE, 0.3))
	return 7.8


func _drip(k: int) -> void:
	var at: Vector3 = _tins[k]
	var d: MeshInstance3D = Props.drop()
	add_child(d)
	d.position = at + Vector3(0, 9.5, 0)
	var t: Tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(d, "position:y", 0.5, 0.75)
	t.tween_callback(func() -> void:
		d.queue_free()
		_own("tin_note", "clink", at, _step([0, 1, 2, 4, 5, 7][k]), 0.7)
		_puff([at + Vector3(0, 0.5, 0)], 0.5, {"per": 6, "life": 0.9, "drift": Vector3(0, 0.35, 0), "spread": 0.45, "size_from": 0.12, "size_to": 0.06, "strength": 0.8, "tint": Color(0.8, 0.92, 0.95)}))


# --- 14 Twin Flues: one asks, the other answers --------------------------------------------------

const FLUE_X: float = 9.5
const FLUE_Z: float = -35.5


func _set_14(fresh: bool) -> void:
	# A row of small lamps along the bridge's front rail. They light from both ends and meet in the middle.
	var at: Array[Transform3D] = []
	var tint: Array[Color] = []
	var order := PackedFloat32Array()
	for k: int in 14:
		var x: float = lerpf(-6.0, 6.0, k / 13.0)
		at.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.24), Vector3(x, 28.0, FLUE_Z + 0.95)))
		tint.append(Color(1.0, 0.74, 0.4))
		order.append((6.0 - absf(x)) / 6.0 * 0.92)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 6
	_bits["lamps"] = Props.row(ball, at, tint, order, 1.5)
	add_child(_bits["lamps"])
	_lamps(0.0 if fresh else 1.0)


func _lamps(k: float) -> void:
	((_bits["lamps"] as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("grow", k)


## One flue has its say: from its mouth, and from the vent on its side of the boiler house, near enough to see.
func _hoot(side: float, pitch: float, big: float = 1.0) -> void:
	_steam(Vector3(side * FLUE_X, 46.4, FLUE_Z), 1.5 * big, 4.5)
	_steam(Vector3(side * 9.0, 12.4, -24.5), 0.7 * big, 2.6)
	_own("flue_hoot", "roar", Vector3(side * FLUE_X, 14.0, -26.0), pitch, 1.6, -9.0)


func _wake_14() -> float:
	_hoot(-1.0, 0.7)
	_later(1.6, _hoot.bind(1.0, 0.94))
	_later(3.2, func() -> void:
		_hoot(-1.0, 0.7, 1.3)
		_hoot(1.0, 0.94, 1.3))
	var t: Tween = create_tween()
	t.tween_method(_lamps, 0.0, 1.0, 3.2).set_delay(3.6)
	for k: int in 7:
		_later(3.7 + k * 0.45, func() -> void: _sound("tick", Vector3(0, 12, -20), 0.9 + 0.06 * k, -6.0))
	_later(7.0, func() -> void: _sound("ding", Vector3(0, 12, -20), 0.8, -6.0))
	return 8.0


func _play_14(n: int) -> float:
	match n % 3:
		0:
			for k: int in 3:
				_later(0.4 + k * 2.2, _hoot.bind(-1.0, [0.7, 0.79, 0.7][k]))
				_later(1.4 + k * 2.2, _hoot.bind(1.0, [0.94, 1.05, 1.18][k]))
			return 7.4
		1:  # the lamps go out from the middle and come back
			var t: Tween = create_tween()
			t.tween_method(_lamps, 1.0, 0.0, 1.8).set_delay(0.4)
			t.tween_method(_lamps, 0.0, 1.0, 2.6).set_delay(0.7)
			for k: int in 12:
				_later(0.5 + k * 0.42, func() -> void: _sound("tick", stand.position, 1.5 - 0.07 * mini(k, 11 - k), -7.0))
			return 5.8
	# The right one answers before it is asked. The left one lets it finish.
	for k: int in 5:
		_later(0.4 + k * 0.6, _hoot.bind(1.0, 0.94 + 0.08 * k, 0.6))
	_later(5.2, _hoot.bind(-1.0, 0.5, 1.7))
	_later(7.6, _hoot.bind(1.0, 1.4, 0.4))
	return 8.6


# --- 15 Ribbon Mill: the last strip --------------------------------------------------------------

const RIBBON_L: float = 19.0


func _set_15(fresh: bool) -> void:
	var r: MeshInstance3D = Props.ribbon(RIBBON_L)
	add_child(r)
	r.position = Vector3(13.0, 28.6, -29.0 + 3.35)
	_bits["ribbon"] = r
	_strip("down", 0.02 if fresh else 1.0)


func _strip(what: String, k: float) -> void:
	((_bits["ribbon"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(what, k)


func _strip_to(what: String, from: float, to: float, sec: float, wait: float = 0.0) -> void:
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(func(k: float) -> void: _strip(what, k), from, to, sec).set_delay(wait)


func _wake_15() -> float:
	var top := Vector3(13, 18, -26)
	_own("rolls", "servo", top, 1.0, 0.5, -5.0)
	_strip_to("down", 0.02, 1.0, 4.2, 0.8)
	_later(1.0, func() -> void: _own("strip_run", "hull_flex", top, 1.0, 1.3, -5.0))
	_later(5.0, func() -> void: _own("strip_wave", "whoosh", top, 1.0, 0.6, -5.0))
	_strip_to("ripple", 0.12, 0.42, 0.7, 5.0)
	_strip_to("ripple", 0.42, 0.12, 2.6, 5.8)
	return 8.6


func _play_15(n: int) -> float:
	var top := Vector3(13, 14, -24)
	match n % 3:
		0:
			_strip_to("ripple", 0.12, 0.5, 0.8, 0.8)
			_strip_to("ripple", 0.5, 0.12, 3.0, 2.0)
			_later(0.8, func() -> void: _own("strip_wave", "whoosh", top, 1.0, 0.6, -4.0))
			_later(2.0, func() -> void: _own("strip_wave", "whoosh", top, 0.9, 0.7, -7.0))
			return 5.2
		1:
			_strip_to("down", 1.0, 0.03, 2.4, 0.3)
			_later(0.4, func() -> void: _own("strip_run", "hull_flex", top, 1.2, 1.3, -5.0))
			_strip_to("down", 0.03, 1.0, 0.9, 3.4)
			_later(3.5, func() -> void: _own("strip_wave", "whoosh", top, 1.2, 0.8, -3.0))
			_strip_to("ripple", 0.12, 0.34, 0.3, 4.2)
			_strip_to("ripple", 0.34, 0.12, 2.0, 4.6)
			return 6.8
	# Two hundred tons of mill, and it ties a bow.
	_strip_to("bow", 0.0, 1.0, 2.2, 0.8)
	_later(1.0, func() -> void: _own("strip_run", "hull_flex", top, 1.4, 1.5, -5.0))
	_later(3.0, func() -> void: _sound("sparkle", top, 0.8, -6.0))
	_strip_to("bow", 1.0, 0.0, 1.8, 6.6)
	_later(6.6, func() -> void: _own("strip_wave", "whoosh", top, 1.0, 0.7, -5.0))
	return 9.0


# --- 9 Tallstack: a long way up ------------------------------------------------------------------

const TOWER_H: float = 118.0


func _set_9(_fresh: bool) -> void:
	for k: int in 3:
		var ring: MeshInstance3D = Props.band(7.15, 0.9 - 0.2 * k)
		ring.visible = false
		add_child(ring)
		_bits["band%d" % k] = ring


## Bands of light run up the stack from the plinth, each a little behind the last, and out of sight.
func _climb(sec: float, back: bool = false) -> void:
	for k: int in 3:
		var ring: MeshInstance3D = _bits["band%d" % k]
		var t: Tween = create_tween()
		t.tween_interval(0.05 + k * 0.45)
		t.tween_callback(ring.show)
		var move := func(f: float) -> void:
			ring.position = Vector3(0, 5.0 + f * (TOWER_H - 4.0), 0)
			ring.scale = Vector3(1.0 - 0.2 * f, 1.0 + 1.6 * f, 1.0 - 0.2 * f)
		t.tween_method(move, 0.0, 1.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if back:
			t.tween_method(move, 1.0, 0.0, sec * 0.8).set_delay(1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_callback(ring.hide)
	for k: int in 9:
		_later(0.2 + sec * sqrt(k / 9.0), func() -> void: _own("tower_note", "chime", Vector3(8, 4.0 + k * 3.0, 4), _step(k), 0.5, -4.0 - k))


func _bell_up_there(wait: float) -> void:
	_later(wait, func() -> void: _own("tower_bell", "tidewell_bell", Vector3(0, 30, 0), 1.0, 0.6, -5.0))


func _wake_9() -> float:
	_climb(4.6)
	_bell_up_there(5.6)
	# One sheet of paper comes down from the top. It has been up there a while.
	_later(5.4, func() -> void: _float_down(Props.sheet(), stand.position + Vector3(1.6, 0.05, 0.8), 16.0, 4.2, 1.5, 5.0))
	return 9.8


## Brings a thing down out of the air to a point, swinging, and takes it away again after stay seconds.
func _float_down(what: Node3D, to: Vector3, from_h: float, sec: float, swing: float, stay: float) -> void:
	add_child(what)
	var t: Tween = create_tween()
	t.tween_method(func(f: float) -> void:
		var up: float = 1.0 - f
		what.position = to + Vector3(sin(up * 11.0) * swing * minf(up * 3.0, 1.0), up * from_h, cos(up * 8.0) * swing * 0.6 * minf(up * 3.0, 1.0))
		what.rotation = Vector3(cos(up * 11.0) * 0.3 * minf(up * 4.0, 1.0), up * 3.0, sin(up * 11.0) * 0.3 * minf(up * 4.0, 1.0)), 0.0, 1.0, sec)
	t.tween_callback(func() -> void: _sound("tick", to, 0.7, -6.0))
	t.tween_interval(stay)
	t.tween_property(what, "scale", Vector3.ONE * 0.01, 0.4)
	t.tween_callback(what.queue_free)


func _send_can(k: int) -> void:
	_later(0.4, func() -> void: _own("tube_send", "thunk", stand.position, 1.0, 1.2))
	for q: int in 6:  # it rattles away upward
		_later(0.7 + q * 0.22, func() -> void: _sound("clink", Vector3(8, 3.0 + q * 5.0, 3), 0.7 + 0.1 * q + 0.03 * k, -6.0 - q * 2.5))


func _play_9(n: int) -> float:
	var land: Vector3 = stand.position + stand.basis * Vector3(1.0, 0.02, 0.9)
	match n % 3:
		0:
			_send_can(0)
			_bell_up_there(2.8)
			_later(3.4, func() -> void: _float_down(Props.can(0, true), land, 15.0, 3.8, 1.0, 1.6))
			return 9.2
		1:
			_climb(3.2, true)
			return 8.4
	# One goes up. Four come down.
	_send_can(1)
	_bell_up_there(2.8)
	for k: int in 4:
		var at: Vector3 = stand.position + stand.basis * [Vector3(1.0, 0.02, 0.9), Vector3(-1.2, 0.02, 0.6), Vector3(1.7, 0.02, 1.9), Vector3(-0.8, 0.02, 2.0)][k]
		_later(3.4 + k * 0.8, func() -> void: _float_down(Props.can(k, true), at, 15.0, 3.6, 1.0, 1.6))
	return 11.4


# --- 19 Lantern Court: paper lanterns -------------------------------------------------------------

const LAMP := Vector3(15.5, 0, -15.0)


func _set_19(_fresh: bool) -> void:
	_lamp(LAMP + Vector3(-3.4, 9.0, 3.4), Color(1.0, 0.68, 0.36), 16.0)


## A lantern leaves this point and rises, swaying, till it is small and gone.
func _let_go(from: Vector3, k: int, rise: float = 26.0, sec: float = 9.0) -> void:
	var l: MeshInstance3D = Props.paper_lantern(k)
	add_child(l)
	l.position = from
	l.scale = Vector3.ONE * 0.1
	var a: float = k * 2.4
	var grow: Tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(l, "scale", Vector3.ONE, 0.6)
	var t: Tween = create_tween()
	t.tween_interval(0.35)
	t.tween_method(func(f: float) -> void:
		l.position = from + Vector3(sin(f * 5.0 + a) - sin(a) + f * 2.5, f * f * rise * 0.55 + f * rise * 0.45, cos(f * 4.0 + a) - cos(a) + f * 1.5)
		l.rotation = Vector3(sin(f * 13.0 + a) * 0.07, f * 1.2, cos(f * 11.0 + a) * 0.07), 0.0, 1.0, sec)
	t.parallel().tween_property(l, "scale", Vector3.ONE * 0.02, 1.4).set_delay(sec - 1.4)
	t.tween_callback(l.queue_free)
	_own("lantern_lift", "whoosh", from, 1.0 + 0.05 * (k % 4), 1.4, -14.0)


func _wake_19() -> float:
	_swell(3.0, 2.5, 2.5, 3.0)
	_sound("tidewell_lamps", LAMP, 1.0, -4.0)
	for k: int in 10:
		var a: float = TAU * k / 10.0 + 0.3
		_later(0.3 + k * 0.42, _let_go.bind(LAMP + Vector3(cos(a), 0, sin(a)) * (6.0 + (k % 3) * 0.5) + Vector3(0, 0.4, 0), k, 24.0, 7.0))
	return 10.0


func _play_19(n: int) -> float:
	var from: Vector3 = stand.position + stand.basis * Vector3(0.1, 1.05, 0)
	match n % 3:
		0:
			_later(0.3, _let_go.bind(from, n))
			return 3.0
		1:
			for k: int in 5:
				_later(0.3 + k * 0.7, _let_go.bind(from, k))
			return 5.5
	# This one would rather not.
	var l: MeshInstance3D = Props.paper_lantern(2)
	add_child(l)
	l.position = from
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_property(l, "position:y", from.y + 1.3, 1.6)
	t.tween_property(l, "rotation:z", 0.35, 0.4)
	t.tween_property(l, "position:y", from.y - 0.15, 1.8)
	t.tween_property(l, "rotation:z", 0.0, 0.3)
	t.tween_property(l, "scale", Vector3(1.12, 0.8, 1.12), 0.35).set_delay(0.7)
	t.tween_callback(func() -> void: _sound("steam_breath", from, 2.0, -12.0))
	t.tween_property(l, "scale", Vector3.ONE, 0.2)
	t.tween_property(l, "position:y", from.y + 30.0, 3.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(l.queue_free)
	return 9.0


# --- 7 The Pour: small fire. The furnace, its crane and its ladle are left alone ------------------

## The three hot-blast stoves' caps (anvil_sites.gd _forge_works), well behind the furnace.
const STOVES: Array[Vector3] = [Vector3(-24, 25.6, -23), Vector3(-18, 28.1, -32.5), Vector3(-7, 30.6, -37)]


func _set_7(_fresh: bool) -> void:
	var glow: MeshInstance3D = Props.coals()
	stand.add_child(glow)
	glow.position = Vector3(0.55, 0.68, 0)
	_bits["coals"] = glow
	_lamp(stand.position + stand.basis * Vector3(0.55, 1.3, 0), Color(1.0, 0.45, 0.16), 5.0)


func _sigh(k: int, big: float = 1.0) -> void:
	_steam(STOVES[k], 1.6 * big, 4.5)
	_own("stove_sigh", "steam_breath", STOVES[k] * Vector3(1, 0.4, 0.8), 0.9 - 0.12 * k, 0.6, -4.0)


func _wake_7() -> float:
	for k: int in 3:
		_later(0.4 + k * 1.7, _sigh.bind(k, 1.0 + 0.15 * k))
	_later(5.6, _flare.bind(1.6, 2.0))
	return 8.6


func _flare(energy: float, hold: float) -> void:
	var dish: MeshInstance3D = _bits["coals"]
	var t: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	_fade(t, dish, "energy", 0.35, 1.7, 0.6)
	_fade(t, dish, "energy", 1.7, 0.35, 2.2).set_delay(hold)
	_swell(energy, 0.6, hold, 2.0)
	_puff([stand.position + stand.basis * Vector3(0.55, 0.85, 0)], 2.6, {"per": 14, "life": 0.45, "drift": Vector3(0.2, 1.9, 0.1), "spread": 0.4, "sway": 0.12, "size_from": 0.05, "size_to": 0.02, "strength": 1.0, "glow": 1.6, "tint": Color(1.0, 0.55, 0.2)})


func _play_7(n: int) -> float:
	var dish: Vector3 = stand.position + stand.basis * Vector3(0.55, 0.9, 0)
	_later(0.5, _flare.bind(1.5, 1.6))
	match n % 3:
		0:  # the big stoves breathe along
			_later(1.6, _sigh.bind(n % 9 / 3, 0.7))
			return 5.0
		1:  # chestnuts
			for k: int in 5:
				_later(1.2 + k * 0.55 + 0.2 * (k % 2), _pop_nut.bind(dish, k))
			return 5.4
	# The bellows have been saving this up.
	_later(1.8, func() -> void:
		var out: Vector3 = stand.position + stand.basis * Vector3(-0.9, 0.9, 0.2)
		_puff([out], 3.4, {"per": 12, "life": 0.7, "drift": stand.basis * Vector3(-0.9, 1.0, 1.3), "spread": 0.7, "sway": 0.2, "size_from": 0.3, "size_to": 1.5, "strength": 0.8, "ease": 0.35, "tint": Color(0.12, 0.1, 0.1)})
		_own("bellows_sneeze", "air_out", out, 1.0, 1.5, -3.0)
		var t: Tween = create_tween().set_trans(Tween.TRANS_BACK)
		t.tween_property(arm, "scale:y", 1.6, 0.12)
		t.tween_property(arm, "scale:y", 1.0, 0.5))
	return 5.6


func _pop_nut(from: Vector3, k: int) -> void:
	var nut: MeshInstance3D = Props.chestnut()
	add_child(nut)
	_sound("pop", from, 1.0 + 0.12 * k, -4.0)
	var t: Tween = create_tween()
	t.tween_method(func(f: float) -> void:
		nut.position = from + Vector3(sin(k * 2.1) * 0.16 * sin(f * PI), 4.0 * f * (1.0 - f) * (0.7 + 0.12 * k), 0)
		nut.rotation = Vector3(f * 9.0, f * 5.0, 0), 0.0, 1.0, 0.85)
	t.tween_callback(func() -> void:
		_sound("clink", from, 0.8, -12.0)
		nut.queue_free())


# --- 8 Old Smelt: the frame that grows ------------------------------------------------------------

const HALL := Vector3(0, 0, -24.5)
var _face_left: float = 0.0


func _set_8(fresh: bool) -> void:
	_vines()
	_grow(0.0 if fresh else 1.0)
	var pot: Node3D = Props.flower()
	stand.add_child(pot)
	pot.position = Vector3(1.55, 0, 0.1)
	_bits["head"] = pot.get_node("Head")


## Leaves up the eight columns on the yard's side (anvil_sites.gd _ruined_smelter), flowers last.
func _vines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var at: Array[Transform3D] = []
	var tint: Array[Color] = []
	var order := PackedFloat32Array()
	var hall := Basis(Vector3.UP, -0.1)
	for c: int in 8:
		var foot: Vector3 = hall * Vector3(-17.5 + c * 5.0, 0, 10.0) + HALL
		var tall: float = 9.0 + 2.5 * sin(c * 2.0)
		var from: float = (7 - c) * 0.055  # the column nearest the console first
		for k: int in 58:
			var f: float = k / 58.0
			var a: float = f * 15.0 + c
			var out := Vector3(cos(a), 0, sin(a))
			var p: Vector3 = foot + Vector3(0, 0.7 + f * tall, 0) + out * 0.5
			var lay := Basis(Vector3.UP, -a + PI * 0.5 + rng.randf_range(-0.7, 0.7)) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 1.5))
			at.append(Transform3D(lay * Basis.from_scale(Vector3.ONE * rng.randf_range(0.45, 0.8)), p))
			tint.append([Color(0.29, 0.5, 0.17), Color(0.38, 0.58, 0.22), Color(0.22, 0.42, 0.18)][rng.randi() % 3])
			order.append(from + f * 0.42)
			if k % 9 == 5:
				var bloom: Color = [Color(0.95, 0.8, 0.5), Color(0.92, 0.55, 0.42), Color(0.9, 0.88, 0.95)][(c + k) % 3]
				for q: int in 5:
					var petal := Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.BACK, TAU * q / 5.0) * Basis(Vector3.RIGHT, 0.5)
					at.append(Transform3D(petal * Basis.from_scale(Vector3.ONE * 0.3), p + out * 0.3))
					tint.append(bloom)
					order.append(0.84 + 0.013 * c)
	_bits["vines"] = Props.row(Props.leaf_mesh(), at, tint, order)
	add_child(_bits["vines"])


func _grow(k: float) -> void:
	((_bits["vines"] as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("grow", k)


func _petals(sec: float, per: int) -> void:
	var from: Array[Vector3] = []
	var hall := Basis(Vector3.UP, -0.1)
	for c: int in 8:
		from.append(hall * Vector3(-17.5 + c * 5.0, 0, 10.6) + HALL + Vector3(0, 9.5, 0))
	_puff(from, sec, {"per": per, "life": 0.6, "drift": Vector3(1.0, -9.2, 4.0), "spread": 2.4, "sway": 0.8, "size_from": 0.26, "size_to": 0.26, "petal": 1.0, "strength": 1.0, "ease": 1.0, "tint": Color(0.95, 0.74, 0.5)})


func _wake_8() -> float:
	var t: Tween = create_tween()
	t.tween_method(_grow, 0.0, 1.0, 7.2).set_delay(0.4)
	_sound("anvil_shoots", Vector3(6, 3, -15), 1.0, -2.0)
	for k: int in 5:
		_later(6.0 + k * 0.28, func() -> void: _sound("sparkle", Vector3(12.0 - k * 5.0, 6, -15), 0.7 + 0.08 * k, -10.0))
	_later(7.2, _petals.bind(4.0, 3))
	return 9.6


func _play_8(n: int) -> float:
	var head: Node3D = _bits["head"]
	match n % 3:
		0:  # a good shake
			var t: Tween = create_tween()
			_fade(t, _bits["vines"], "shake", 0.0, 0.07, 0.4).set_delay(0.7)
			_fade(t, _bits["vines"], "shake", 0.07, 0.0, 1.6)
			_later(0.8, func() -> void: _own("leaves", "sweep", Vector3(6, 4, -15), 1.0, 0.8, -4.0))
			_later(1.0, _petals.bind(5.0, 4))
			return 6.0
		1:  # it watches him
			_face_left = 9.0
			set_process(true)
			return 3.0
	# Ah, ah.
	var s: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	for lean: float in [-0.25, -0.1, -0.5, -0.35, -0.85]:
		s.tween_property(head, "rotation:x", lean, 0.4)
	s.tween_property(head, "rotation:x", 0.7, 0.1)
	s.tween_callback(func() -> void:
		var at: Vector3 = global_transform.affine_inverse() * head.global_position
		_puff([at], 3.0, {"per": 16, "life": 0.8, "drift": stand.basis * Vector3(0, -0.4, 2.4), "spread": 0.9, "sway": 0.3, "size_from": 0.12, "size_to": 0.7, "strength": 0.75, "ease": 0.3, "tint": Color(0.98, 0.82, 0.3)})
		_own("flower_sneeze", "air_out", at, 1.0, 2.2, -4.0))
	s.tween_property(head, "rotation:x", 0.0, 1.2).set_delay(0.5)
	return 5.2


## Only while the flower follows Lumi.
func _process(delta: float) -> void:
	_face_left -= delta
	var head: Node3D = _bits.get("head") as Node3D
	var him: Patch = fun.lumi() if fun != null else null
	if head == null or him == null or _face_left <= -1.5:
		set_process(false)
		return
	var to: Vector3 = (head.get_parent() as Node3D).to_local(him.global_position)
	var yaw: float = atan2(to.x, to.z) if _face_left > 0.0 else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, yaw, minf(delta * 4.0, 1.0))
