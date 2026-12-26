extends "res://planet/planets/tidewell/marks/boot_mark.gd"
## 2%, Saltpan Landing: a lost boot upside down on a post at the front of the deck, where its owner can see it from
## the water. The first of the story. At 100% its other half comes, and the two stand next to it (tw_boot_home).

const HIGH: float = 1.45

var _top: Node3D   # the boot turns round the post with it
var _use: Node3D
var _spin: Tween


func plan() -> void:
	place = on_deck(6.2, 4.4)
	keep_free("post", place, Vector2(1.0, 1.0))


func stand() -> void:
	build(_parts)
	solid(place, Vector3(0.3, HIGH, 0.3))
	if seen("tw_boot_home"):
		return
	_top = pivot(Vector3.UP * HIGH)
	_top.rotation.y = _turned()
	hang(Boots.node(true, Boots.YELLOW), _top, Boots.over_peg())
	_use = toy(tr("%s   turn the boot"), _turn)


func _parts(b: KitMesh.Builder) -> void:
	Boots.post(b, Vector3.ZERO, HIGH)
	b.box_on(Boots.WOOD, Vector3(0.5, 0.08, 0.5), Vector3.ZERO)
	for yaw: float in [45.0, 135.0]:
		b.box(Boots.WOOD, Vector3(0.44, 0.07, 0.07), KitMesh.xf(Vector3(0, 0.22, 0), Vector3(0, yaw, 0)), 0.01)


func play() -> void:
	if _top == null:
		return
	busy = true
	await fall(_top, 1.3, 0.6)
	sound("squeak", 0.85)
	drip(Vector3(0, HIGH - 0.6, 0), 4)
	busy = false


func _turned() -> float:
	return int(state().get("turn", 0)) * TAU / 8.0


func _turn() -> void:
	var was: float = _top.rotation.y
	state()["turn"] = (int(state().get("turn", 0)) + 1) % 8
	sound("squeak", randf_range(0.85, 1.1))
	drip(Vector3(0, HIGH - 0.6, 0), 2)
	_spin = create_tween()
	_spin.tween_property(_top, "rotation:y", was + TAU + TAU / 8.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await wait(1.0)
	if is_instance_valid(_top):
		_top.rotation.y = _turned()


## Its other half is there: the boot leaves the post.
func give_boot() -> void:
	if _top != null:
		# The pair can arrive in the middle of a turn. Keep the post in place.
		if _spin != null and _spin.is_valid():
			_spin.kill()
		busy = false
		_top.get_parent().queue_free()
		_top = null
		drop_use(_use)
		_use.queue_free()
		_use = null
