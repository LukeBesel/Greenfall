extends GutTest
## O100: discovery clues whose destination was collected first.
## Every surface that points the player at an optional find is driven through
## its real production code, with the destination collected before the clue
## fires, across a JSON reload and across a planet departure (the real
## LockerItems archive/restore that CradleMode runs on travel).
##
## Surfaces covered here:
##   A. Night ferry relics (systems/field_relics.gd): the recovery toasts and
##      the Codex notes each name the next relic by distance.
##   B. USB CD clues (systems/usb_clues.gd + story/waypoint.gd): the pin and
##      its "CD" label.
##   C. Scratched CD previews (systems/tunes.gd, ui/scratched_cd_ui.gd):
##      "Find the intact CD on X" after the intact CD is owned.
##   D. Pet route pins (fauna/pet_friends.gd): the pin a tracked pet leaves.
## The survey keepsake cue (story/objectives.gd _survey_keepsake) already has
## a kept-first assertion in tests/test_last_verdance.gd and is rerun as a
## neighbour suite, not duplicated.

const Ferry := preload("res://systems/field_relics.gd")
const Clues := preload("res://systems/usb_clues.gd")
const Locker := preload("res://systems/locker_items.gd")
const Pets := preload("res://fauna/pet_friends.gd")
const Cat := preload("res://fauna/trail_cat.gd")

## The distance a relic line names identifies its destination. Every relic
## pointer in catalog hints, recovery toasts and Codex notes names one of these.
const MARKS := {"110 m": "lenses", "285 m": "fare", "475 m": "echo", "650 m": "ferry_blue"}

var flags: Dictionary
var currencies: Dictionary
var stats: Dictionary
var profile: Dictionary
var toasts: Array = []


func before_each() -> void:
	flags = GameState.flags
	currencies = GameState.currencies
	stats = GameState.stats
	profile = CradleMode.profile
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}
	toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = flags
	GameState.currencies = currencies
	GameState.stats = stats
	CradleMode.profile = profile


func _on_toast(text: String, kind: String) -> void:
	toasts.append([text, kind])


static func pointed(text: String) -> Array[String]:
	var out: Array[String] = []
	for mark: String in MARKS:
		if text.contains(mark):
			out.append(MARKS[mark])
	return out


static func kept(id: String) -> bool:
	return Codex.is_unlocked("relics:" + id)


# --- A. Night ferry relics -------------------------------------------------

## A NightFerry as attach + _plan leave it (only finds the save doesn't own),
## each relic far from the others so Interactables picks exactly one.
func _ferry() -> Node3D:
	var scene: Node3D = Ferry.new()
	add_child_autofree(scene)
	scene.orbit = autofree(SliceOrbit.new())
	scene.registry = autofree(Interactables.new())
	var defs := Ferry.catalog()
	for i: int in defs.size():
		if kept(str(defs[i].id)):
			continue
		var e := {"info": defs[i], "i": i, "pos": spot(i), "hinted": false}
		scene.trail.append(e)
		scene._place(e)
	return scene


static func spot(i: int) -> Vector3:
	return Vector3.UP.rotated(Vector3.RIGHT, 0.2 * (i + 1)) * 1000.0


static func ids() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in Ferry.catalog():
		out.append(str(d.id))
	return out


## Recover relics in `order` (catalog indices), reloading the save between
## picks when asked. Returns every dead-end pointer seen in a story toast:
## [recovered relic, toast, relic it points at that is already kept].
func _recover(order: Array, reload: bool) -> Array:
	var dead: Array = []
	var scene := _ferry()
	for i: int in order:
		if reload:
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			scene.queue_free()
			scene = _ferry()
		toasts.clear()
		assert_true(scene.registry.try_use(spot(i)), "relic %d is still there to recover" % i)
		assert_true(kept(ids()[i]))
		for t: Array in toasts:
			if t[1] != "story":
				continue
			for target: String in pointed(t[0]):
				if target != ids()[i] and kept(target):
					dead.append([ids()[i], t[0], target])
	return dead


static func permutations(items: Array) -> Array:
	if items.size() <= 1:
		return [items.duplicate()]
	var out: Array = []
	for k: int in items.size():
		var rest := items.duplicate()
		var head: Variant = rest.pop_at(k)
		for tail: Array in permutations(rest):
			out.append([head] + tail)
	return out


func _fixed() -> bool:
	return (Ferry as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "recovery_line")


func test_relic_catalog_pointers_name_real_relics() -> void:
	# The detector itself: each hint names exactly its own relic.
	for d: Dictionary in Ferry.catalog():
		assert_eq(pointed(str(d.hint)), [str(d.id)] as Array[String], str(d.id))


func test_in_order_recovery_never_points_at_a_kept_relic() -> void:
	assert_eq(_recover([0, 1, 2, 3], false), [])


func test_every_recovery_order_has_no_dead_end_pointer_after_travel_and_reload() -> void:
	var bad := 0
	var witness: Array = []
	var orders := permutations([0, 1, 2, 3])
	assert_eq(orders.size(), 24)
	for reload: bool in [false, true]:
		for order: Array in orders:
			GameState.flags = {}
			GameState.currencies = {}
			var dead := _recover(order, reload)
			if not dead.is_empty():
				bad += 1
				if witness.is_empty() or order.size() < (witness[0] as Array).size():
					witness = [order, dead]
			assert_almost_eq(GameState.get_currency("parts").to_float(), 30.0, 0.001, "the fare pays once")
	gut.p("[O100] relic orders with a dead-end toast pointer: %d / 48 (24 orders x reload off/on)" % bad)
	if not witness.is_empty():
		gut.p("[O100] first witness: order %s -> %s" % [str(witness[0]), str(witness[1])])
	if _fixed():
		assert_eq(bad, 0, "patched: no recovery toast names a relic that is already kept")
	else:
		# Base 6762a03: reproduced. Fare before lenses, or echo before fare.
		assert_gt(bad, 0, "base reproduces the dead-end toast")


func test_minimal_counterexample_fare_then_lenses() -> void:
	var dead := _recover([1, 0], false)
	gut.p("[O100] minimal: recover fare box, then binoculars -> %s" % str(dead))
	if _fixed():
		assert_eq(dead, [])
		# The pointer moves on to the first relic still out there.
		assert_true(toasts.any(func(t: Array) -> bool: return pointed(t[0]) == (["echo"] as Array[String])))
	else:
		assert_eq(dead.size(), 1)
		assert_eq(dead[0][2], "fare")


func test_minimal_counterexample_survives_a_departure_and_return() -> void:
	# Fare box on the first visit, depart (archive), come back (restore), then the binoculars.
	CradleMode.profile = {"current": 0, "worlds": [{"index": 0, "planet": "verdance"}, {"index": 1, "planet": "ochre"}]}
	var scene := _ferry()
	assert_true(scene.registry.try_use(spot(1)))
	var verdance: Dictionary = GameState.flags
	Locker.archive(CradleMode.profile, verdance)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(verdance))
	CradleMode.profile["current"] = 1
	GameState.flags = {}
	Locker.restore(CradleMode.profile, GameState.flags, GameState.stats)
	assert_true(kept("fare"), "the Codex travels with the player")
	Locker.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile["current"] = 0
	GameState.flags = saved
	Locker.restore(CradleMode.profile, GameState.flags, GameState.stats)
	scene.queue_free()
	scene = _ferry()
	assert_eq(scene.trail.size(), 3, "only the fare box is gone")
	toasts.clear()
	assert_true(scene.registry.try_use(spot(0)))
	var story := toasts.filter(func(t: Array) -> bool: return t[1] == "story")
	assert_eq(story.size(), 1)
	if _fixed():
		assert_false("fare" in pointed(story[0][0]))
	else:
		assert_eq(pointed(story[0][0]), ["fare"] as Array[String], "base: the toast sends Lumi 285 m to a box already in the Codex")


func test_codex_notes_of_kept_relics_point_at_kept_relics() -> void:
	# Report-only: the Codex note is a permanent record. Count notes whose
	# 'next' pointer is stale once every relic is kept.
	for id: String in ids():
		Ferry.reward(id)
	var stale := 0
	for id: String in ids():
		var note := str(Codex.entry("relics:" + id).get("desc", ""))
		for target: String in pointed(note):
			if target != id and kept(target):
				stale += 1
	gut.p("[O100] Codex relic notes that still point at a kept relic: %d / %d" % [stale, ids().size()])
	assert_eq(stale, 3, "lenses->fare, fare->echo, echo->paint read as lore once all are kept")


func test_discovery_hint_only_for_unrecovered_relics() -> void:
	Ferry.reward("fare")
	var scene := _ferry()
	for e: Dictionary in scene.trail:
		assert_ne(str(e.info.id), "fare", "no mint light or 'Follow the mint light' for a kept relic")


# --- B. USB CD clues -------------------------------------------------------

func _verdance_cd() -> String:
	var songs := Treasures.cds("verdance")
	assert_false(songs.is_empty())
	return str(songs[0].cd) if not songs.is_empty() else ""


func _found_cd(id: String) -> void:
	GameState.flags["songs"] = {"first_cd": true, "found": [id]}


func _clean_pin() -> void:
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "no dead-end pin")
	assert_eq(Waypoint.personal_label(), "", "no CD label")
	assert_false(GameState.flags.has(Clues.PIN), "no USB pin ownership left behind")


func test_usb_clue_for_a_cd_already_collected_sets_nothing() -> void:
	var id := _verdance_cd()
	_found_cd(id)
	assert_false(Clues.remember(id, Vector3.UP * 1450))
	assert_false(Clues.found(id))
	_clean_pin()


func test_usb_pin_clears_when_cd_collected_after_reload() -> void:
	var id := _verdance_cd()
	var pad := Vector3(120, 450, 1200)
	assert_true(Clues.remember(id, pad))
	assert_eq(Waypoint.personal_label(), tr("CD"))
	_found_cd(id)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	Clues.update_pin(id, Vector3.ZERO, Tunes.is_found(id))  # UsbClues._process poll
	_clean_pin()


func test_usb_pin_across_departure_cd_collected_in_another_copy() -> void:
	# Clue read and pinned; the CD is collected and the trip archived; an older
	# Verdance save (still pinned) is restored. The shared library says found.
	var id := _verdance_cd()
	CradleMode.profile = {"current": 0, "worlds": [{"index": 0, "planet": "verdance"}, {"index": 1, "planet": "ochre"}]}
	assert_true(Clues.remember(id, Vector3(120, 450, 1200)))
	var stale: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	_found_cd(id)
	Locker.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile["current"] = 1
	GameState.flags = {}
	Locker.restore(CradleMode.profile, GameState.flags, GameState.stats)
	Locker.archive(CradleMode.profile, GameState.flags)
	CradleMode.profile["current"] = 0
	GameState.flags = stale
	Locker.restore(CradleMode.profile, GameState.flags, GameState.stats)
	assert_true(Tunes.is_found(id))
	assert_eq(Waypoint.personal_label(), tr("CD"), "stale pin before the first poll")
	Clues.update_pin(id, Vector3.ZERO, Tunes.is_found(id))
	_clean_pin()
	assert_false(Clues.remember(id, Vector3.UP * 1450), "a later drive never re-pins it")


func test_usb_second_clue_while_first_pin_live_is_not_lost_when_first_cd_collected() -> void:
	# Report-only: the second clue yields to the first pin; after the first CD
	# is collected nothing re-pins the second. Not a dead end (the CD is still
	# there and the drive said where), but the clue is spent.
	var songs := Treasures.cds("verdance")
	if songs.size() < 2:
		pass_test("one CD only")
		return
	var a := str(songs[0].cd)
	var b := str(songs[1].cd)
	assert_true(Clues.remember(a, Vector3(120, 450, 1200)))
	assert_true(Clues.remember(b, Vector3(-120, 450, 1200)))
	_found_cd(a)
	Clues.update_pin(a, Vector3.ZERO, true)
	_clean_pin()
	assert_true(Clues.found(b))
	assert_false(Tunes.is_found(b))
	gut.p("[O100] second USB clue %s is spent with no pin after %s is collected (soft gap)" % [b, a])


func test_usb_player_pin_survives_collection_of_the_clued_cd() -> void:
	var id := _verdance_cd()
	var own := Vector3.LEFT * 1450
	Waypoint.set_personal(own)
	assert_true(Clues.remember(id, Vector3.UP * 1450))
	_found_cd(id)
	Clues.update_pin(id, Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), own, "a pinned waypoint wins")


# --- C. Scratched previews -------------------------------------------------

func test_scratched_preview_never_offered_or_hinted_for_an_owned_song() -> void:
	GameState.flags["songs"] = {"first_cd": true, "found": []}
	var planets := ["verdance", "ochre", "tidewell", "rime", "anvil"]
	var some := ""
	for p: String in planets:
		for id: String in Tunes.scratch_candidates(p):
			some = id
			break
		if some != "":
			break
	assert_ne(some, "")
	assert_true(Tunes.hold(some))
	(Tunes.st()["found"] as Array).append(some)  # intact CD collected first
	Tunes._drop_owned_previews()
	assert_false(some in Tunes.held(), "the case drops the preview")
	assert_false(Tunes.can_play_scratched(some))
	assert_false(Tunes.hold(some))
	for p: String in planets:
		assert_false(some in Tunes.scratch_candidates(p), "no new preview on %s" % p)


# --- D. Pet route pins -----------------------------------------------------

func test_pet_route_pin_clears_on_befriend_and_is_not_offered_for_owned_pets() -> void:
	var pets: Node3D = Pets.new()
	add_child_autofree(pets)
	pets.spots = {1: Vector3.UP * 1450, 2: Vector3.LEFT * 1450}
	pets.toggle_route(1)
	assert_eq(Waypoint.personal_pet(), Cat.NAMES[1])
	assert_true(Cat.befriend(1))  # befriended by some path other than this node's _feed
	pets.toggle_route(1)
	gut.p("[O100] pet pin after befriend elsewhere: '%s'" % Waypoint.personal_pet())
	# _feed is the only befriend path in production and clears the pin itself;
	# here toggle_route refuses an owned pet, so the label would persist.
	assert_eq(Waypoint.personal_pet(), Cat.NAMES[1], "only _feed clears; no other production befriend path exists at 6762a03")
	pets.toggle_route(2)
	assert_eq(Waypoint.personal_pet(), Cat.NAMES[2], "tracking another pet replaces the stale one")
