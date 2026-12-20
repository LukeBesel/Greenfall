extends GutTest
## [O242] Can a first-time player miss Start on Verdance's Bot Fabricator? (pinned 6762a034)
## A bought table arrives paused with a one-time intro (state.show_controls). Two things point at
## Start: Juno's line "Your builder is ready. Start it at the Bot Bay." (once per save, while
## BotFabricator.pending_intro) and the first Bot Bay visit, which opens on the Fabricator row.
## That first visit calls controls_seen() on open, before and without Start, so one look at the
## Bay ends both: the line stays paused and nothing outside the Bay's list says so again.

var _flags: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


## A table just bought: the same state BotFabricator.build() writes on Verdance.
func _bought() -> BotFabricator:
	GameState.flags.erase("fabricator")
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["mix"] = (BotFabricator.settings("verdance").default_mix as Dictionary).duplicate()
	st["paused"] = true
	st["protected"] = true
	st["show_controls"] = true
	var f := BotFabricator.new()
	f.name = "BotFabricator"
	f.planet_id = "verdance"
	f.set_process(false)
	f.cap = 6
	f.only_types = ["scoopie", "haulbug"]
	add_child_autofree(f)
	return f


func _visit_bay() -> UpgradesScreen:
	var bench := UpgradesScreen.new()
	bench.solo = "bots"
	bench.fleet = autofree(Fleet.new())
	bench.fleet.world = self
	add_child_autofree(bench)
	bench.open_screen()
	return bench


func test_a_bought_table_is_paused_and_waits_for_its_intro() -> void:
	var f := _bought()
	assert_true(f.paused())
	assert_true(is_same(BotFabricator.pending_intro(self), f), "Juno's builder_start line and the Bay intro both key on this")


func test_one_bay_visit_without_start_ends_every_pointer_to_start() -> void:
	GameState.flags["bench_tier"] = 4
	var f := _bought()
	var bench := _visit_bay()
	await wait_process_frames(3)
	var menu := bench._panel as ListDetail
	assert_eq(menu._sel, "fabricator", "the first visit opens on the paused builder")
	assert_true(f.paused(), "opening it does not start it (by design)")
	bench.close_screen()
	assert_null(BotFabricator.pending_intro(self), "base: the intro is spent by the visit alone")
	assert_true(f.paused(), "and the line is still off")
	var bench2 := _visit_bay()
	await wait_process_frames(3)
	assert_ne((bench2._panel as ListDetail)._sel, "fabricator", "base: the next visit no longer opens on it")
	GameState.currencies["cubes"] = BigNum.from_float(1e7)
	GameState.currencies["parts"] = BigNum.from_float(1e6)
	f.count_fn = func() -> int: return 0
	f.spawn_fn = func(_t: String, _tier: int) -> bool: return true
	for i: int in 30:
		f.tick(120.0)
	assert_eq(f.built_count(), 0, "an hour with money and room: nothing built")
	assert_eq(f.status, "Paused.")


func test_starting_is_what_should_end_the_intro() -> void:
	var f := _bought()
	f.set_paused(false)
	assert_null(BotFabricator.pending_intro(self), "Start clears the intro")
	assert_false(f.paused())
