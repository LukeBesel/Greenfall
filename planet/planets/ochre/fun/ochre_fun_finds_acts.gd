extends RefCounted
## What eight of Ochre's odd finds do once in Lumi's hands (models: ochre_fun_finds_props.gd).
##   act(id, node) -> Tween   `node` is model(id), already in the tree. Null: it does nothing, or it already did.
##   after(id, node)          puts a fresh model as the act leaves it, where that is worth seeing in the crate
## Only the model's own parts move, never `node` itself, by one tween that hangs on `node`: free the node
## and it is over. No timers and no helper nodes. tween.custom_step(60.0) jumps to the end.

const DONE: StringName = &"odd_act_done"
const CARD_BACK: float = -0.11         # where the 0 hangs behind its board
const LID_OPEN: float = deg_to_rad(-110.0)


static func act(id: String, node: Node3D) -> Tween:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta(DONE):
		return null
	var play: Callable = _of(id)
	if not play.is_valid():
		return null
	node.set_meta(DONE, true)
	var t: Tween = node.create_tween()
	play.call(t, node)
	return t


static func after(id: String, node: Node3D) -> void:
	match id:
		"zero_days": (node.get_node("Card") as Node3D).position.z = CARD_BACK
		"egg_box": (node.get_node("Lid") as Node3D).rotation.x = LID_OPEN
		"card_house":
			var cards := _cards(node)
			for i: int in cards.size():
				cards[i].transform = Transform3D(Basis(_lying(i)), _fallen(i))


## The house of cards, the top storey first.
static func _cards(node: Node3D) -> Array[Node3D]:
	var cards: Array[Node3D] = []
	for c: Node in node.get_node("House").get_children():
		if str(c.name).begins_with("C"):
			cards.append(c as Node3D)
	cards.reverse()
	return cards


## Where card `i` ends up: they all stay on the plank, which Lumi is holding.
static func _fallen(i: int) -> Vector3:
	var r: float = 0.05 + 0.024 * i
	return Vector3(cos(i * 2.4) * r * 1.1, 0.17 + 0.006 * (i % 4), sin(i * 2.4) * r * 0.4)


static func _lying(i: int) -> Quaternion:
	return Quaternion(Vector3.UP, i * 2.4) * Quaternion(Vector3.RIGHT, PI * (0.5 if i % 3 > 0 else -0.5))


static func _of(id: String) -> Callable:
	match id:
		"zero_days": return _flip
		"egg_box": return _open
		"megaphone": return _squawk
		"alarm_clock": return _ring
		"teeth": return _walk
		"tape_roll": return _roll
		"swivel_chair": return _turn
		"card_house": return _topple
	return Callable()


static func _sound(t: Tween, node: Node3D, sound: String, pitch: float = 1.0, db: float = -10.0) -> void:
	t.tween_callback(func() -> void: Audio.play_at(sound, node.global_position, pitch, db))


## A look at the 0, then it turns up over the board and hangs behind it. A 1 was under it all along.
static func _flip(t: Tween, node: Node3D) -> void:
	var card: Node3D = node.get_node("Card") as Node3D
	t.tween_interval(0.9)
	t.tween_property(card, "rotation:x", -0.35, 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(card, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.25)
	t.tween_property(card, "rotation:x", -PI, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(card, "position:z", CARD_BACK, 0.05)
	t.tween_property(card, "rotation:x", -TAU, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sound(t, node, "clunk", 1.2)


static func _open(t: Tween, node: Node3D) -> void:
	var lid: Node3D = node.get_node("Lid") as Node3D
	t.tween_interval(0.6)
	_sound(t, node, "click", 0.9)
	t.tween_property(lid, "rotation:x", -0.12, 0.12)
	t.tween_interval(0.35)
	t.tween_property(lid, "rotation:x", deg_to_rad(-112.0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sound(t, node, "thunk", 1.3, -14.0)
	t.tween_property(lid, "rotation:x", deg_to_rad(-104.0), 0.14).set_trans(Tween.TRANS_SINE)
	t.tween_property(lid, "rotation:x", LID_OPEN, 0.16).set_trans(Tween.TRANS_SINE)


## Three words nobody can make out. It hops a little at each.
static func _squawk(t: Tween, node: Node3D) -> void:
	var horn: Node3D = node.get_node("Horn") as Node3D
	t.tween_interval(0.7)
	for i: int in 3:
		_sound(t, node, "radio", 0.75 + 0.12 * (i % 2), -8.0)
		t.tween_property(horn, "position:y", 0.05, 0.07).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(horn, "rotation:z", 0.07 if i % 2 == 0 else -0.07, 0.07)
		t.tween_property(horn, "position:y", 0.0, 0.1).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(horn, "rotation:z", 0.0, 0.14)
		t.tween_interval(0.16 if i == 0 else 0.42)
	t.tween_property(horn, "rotation:y", 0.35, 0.5).set_trans(Tween.TRANS_SINE)  # as if it looked for an answer


## Rings, waits for somebody to be late, one more half-hearted stroke.
static func _ring(t: Tween, node: Node3D) -> void:
	var clock: Node3D = node.get_node("Clock") as Node3D
	var hammer: Node3D = clock.get_node("Hammer") as Node3D
	t.tween_interval(0.6)
	_sound(t, node, "ding", 1.5, -10.0)
	for i: int in 22:
		var s: float = 1.0 if i % 2 == 0 else -1.0
		t.tween_property(hammer, "rotation:z", 0.5 * s, 0.05)
		t.parallel().tween_property(clock, "rotation:z", 0.045 * s, 0.05)
		t.parallel().tween_property(clock, "position", Vector3(0.012 * s, 0.018 if i % 4 < 2 else 0.0, 0.0), 0.05)
	t.tween_property(clock, "position", Vector3.ZERO, 0.08)
	t.parallel().tween_property(clock, "rotation:z", 0.0, 0.08)
	t.parallel().tween_property(hammer, "rotation:z", 0.0, 0.08)
	t.tween_interval(1.1)
	t.tween_property(hammer, "rotation:z", 0.5, 0.09)
	_sound(t, node, "ding", 1.3, -16.0)
	t.tween_property(hammer, "rotation:z", 0.0, 0.3)


## Two steps, chattering. Then the spring has run down and the jaw drops open.
static func _walk(t: Tween, node: Node3D) -> void:
	var toy: Node3D = node.get_node("Toy") as Node3D
	var top: Node3D = toy.get_node("Top") as Node3D
	var key: Node3D = toy.get_node("Key") as Node3D
	t.tween_interval(0.7)
	for step: int in 2:
		var foot: Node3D = toy.get_node("FootL" if step == 0 else "FootR") as Node3D
		for half: int in 2:
			_sound(t, node, "tick", 1.2 - 0.1 * half, -10.0)
			t.tween_property(top, "rotation:x", -0.5, 0.11)
			t.parallel().tween_property(foot, "position", Vector3(foot.position.x, 0.09 if half == 0 else 0.03, 0.09 if half == 0 else 0.12), 0.11)
			t.parallel().tween_property(toy, "rotation:z", 0.07 if step == 0 else -0.07, 0.11)
			t.parallel().tween_property(key, "rotation:x", -0.8 * (step * 2 + half + 1), 0.2)
			t.tween_property(top, "rotation:x", 0.0, 0.09)
		t.tween_property(foot, "position", Vector3(foot.position.x, 0.0, 0.0), 0.16)  # the rest catches up
		t.parallel().tween_property(toy, "position:z", 0.17 * (step + 1), 0.16)
		t.parallel().tween_property(toy, "rotation:z", 0.0, 0.16)
		t.tween_interval(0.25)
	t.tween_property(top, "rotation:x", -0.45, 0.7).set_trans(Tween.TRANS_SINE)


## Rolls off, laying its tape, and falls over when it is satisfied.
static func _roll(t: Tween, node: Node3D) -> void:
	var roll: Node3D = node.get_node("Roll") as Node3D
	var strip: Node3D = node.get_node("Strip") as Node3D
	var way: float = 1.3
	t.tween_interval(0.6)
	_sound(t, node, "servo", 0.8, -16.0)
	t.tween_property(roll, "position:x", roll.position.x + way, 1.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(roll, "rotation:z", -way / 0.25, 1.9).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(strip, "scale:x", 0.27 + way / 1.5, 1.9).set_trans(Tween.TRANS_SINE)
	t.tween_property(roll, "rotation:x", -0.2, 0.3).set_trans(Tween.TRANS_SINE)
	t.tween_property(roll, "rotation:x", 0.25, 0.4).set_trans(Tween.TRANS_SINE)
	t.tween_property(roll, "rotation:x", PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(roll, "position", Vector3(roll.position.x + way, 0.115, 0.2), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sound(t, node, "thud", 1.5, -18.0)


static func _turn(t: Tween, node: Node3D) -> void:
	var seat: Node3D = node.get_node("Seat") as Node3D
	t.tween_interval(0.6)
	_sound(t, node, "groan", 1.7, -18.0)
	t.tween_property(seat, "rotation:y", TAU * 0.96, 3.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(seat, "rotation:y", TAU, 0.7).set_trans(Tween.TRANS_SINE)  # it was one full turn. It counts.


## Nothing, for long enough to hope. Then the top storey slides, and the rest follows.
static func _topple(t: Tween, node: Node3D) -> void:
	var cards := _cards(node)
	t.tween_interval(1.2)
	t.tween_property(cards[0], "rotation:z", cards[0].rotation.z - 0.06, 0.3)
	t.tween_interval(0.5)
	_sound(t, node, "whoosh", 1.6, -16.0)
	t.tween_interval(0.01)
	for i: int in cards.size():
		var wait: float = 0.05 * i
		t.parallel().tween_property(cards[i], "position", _fallen(i), 0.55).set_delay(wait).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(cards[i], "quaternion", _lying(i), 0.55).set_delay(wait)
