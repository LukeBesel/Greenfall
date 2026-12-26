extends GutTest
## Start without a save, then attach a flat yard with no globe build or frame waits.

var _keep: Array
var _deck: Node


func before_each() -> void:
	_keep = [DevHooks.args, CradleMode.profile, CradleMode.persist, SaveManager.dev_dir,
		SaveManager.slot, Economy.planet, GameState.current_hub, GameState.world, GameState.districts,
		GameState.flags, GameState.stats, GameState.currencies, BuildBudget.busy]
	DevHooks.args = {"fresh": "1"}
	SaveManager.dev_dir = ""  # --fresh without --save-dir is entirely in memory
	CradleMode.persist = false
	Economy.planet = Economy.planet.duplicate()
	GameState.current_hub = 1
	GameState.world = {}
	GameState.districts = {1: GameState.world}
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}


func after_each() -> void:
	if _deck:
		_deck.name = "TunesDirector"
		_deck = null
	DevHooks.args = _keep[0]
	CradleMode.profile = _keep[1]
	CradleMode.persist = _keep[2]
	SaveManager.dev_dir = _keep[3]
	SaveManager.slot = _keep[4]
	Economy.planet = _keep[5]
	GameState.current_hub = _keep[6]
	GameState.world = _keep[7]
	GameState.districts = _keep[8]
	GameState.flags = _keep[9]
	GameState.stats = _keep[10]
	GameState.currencies = _keep[11]
	BuildBudget.busy = _keep[12]


func test_boot_replaces_a_stale_slot_before_the_first_world_opens() -> void:
	assert_gt(CradleBoot.get_index(), SaveManager.get_index())
	CradleMode.profile = {}
	SaveManager.slot = 7
	Economy.planet["name"] = "stale"
	# Applying the current world notes the absence of a save. Keep that note local too.
	var path := SaveManager.slot_path(0)
	var prior: Variant = SaveManager._known(path)
	CradleBoot._ready()
	SaveManager._seen_lock.lock()
	if prior == null:
		SaveManager._seen.erase(path)
	else:
		SaveManager._seen[path] = prior
	SaveManager._seen_lock.unlock()
	assert_eq(CradleMode.profile.get("current"), 0)
	assert_eq(SaveManager.slot, 0)
	assert_eq(Economy.planet.get("name"), "Verdance")
	assert_true(EventBus.game_loaded.is_connected(CradleMode.restore_locker))


func test_each_yard_can_find_its_own_keepsakes_and_releases_the_loader() -> void:
	var yard := Node3D.new()
	add_child_autofree(yard)
	var other: Node3D = autofree(Node3D.new())
	# The radio binds a persistent player by name. Leave existing playback alone.
	_deck = Tunes.director()
	if _deck:
		_deck.name = "HeldForYardTest"
	var busy := BuildBudget.busy
	var extras := ExtrasDirector.attach(yard)
	if _deck:
		_deck.name = "TunesDirector"
		_deck = null
	assert_same(ExtrasDirector.of(yard), extras)
	assert_null(ExtrasDirector.of(other))
	assert_eq(BuildBudget.busy, busy)
	assert_true(extras.radio != null and extras.radio.get_parent() == yard)
	assert_true(extras.nursery != null and extras.nursery.get_parent() == yard)
	assert_true(extras.album != null and extras.album.get_parent() == extras)
	assert_true(extras.panel != null and extras.panel.world == yard)
	assert_same(yard.get_node_or_null("ExtrasPanel"), extras.panel)
